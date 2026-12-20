---
status: accepted
---

# Keep XDC total difficulty as a wire-only derived cache

## Context

Upstream go-ethereum v1.17.11 removed cumulative total difficulty (`39638c81c5`, `all: nuke total difficulty (#30744)`): blocks, the header chain, rawdb, status handshakes and RPC responses no longer carry or store it. XDC still needs to interoperate with dev-upgrade legacy peers (`eth/100/165/166`): they send and read `StatusPacket`/`StatusPacket100` and `NewBlockPacket` TD fields and gate sync on `peerTD > ownTD`.

TD is deterministic from the header chain: `TD(block) = TD(parent) + block.Difficulty()`. A stored TD value is therefore a rebuildable cache and wire-compatibility projection, not independent consensus state. dev-upgrade used stored TD for fork choice (`forkChoiceBeatsHead`: higher TD wins, equal TD compares block number) and also prefers a block extending the committed block over a head on another branch (`committedBranchBeatsHead`, XDC-08 `3367208219`/#3175). This port preserves the committed-branch preference without TD: TD is transitional wire-compatibility data only and will be removed completely in the next major version after this port. Fork choice must therefore be TD-free from the start so that removing TD requires no fork-choice change.

## Decision

Keep total difficulty only for XDC configurations (`ChainConfig.IsXDC()`), as a derived wire-compatibility cache described by `docs/port-geth/plan.md` §5.3.6:

- **Fork choice is TD-free**: XDC uses a committed-branch preference plus a block-number head rule, applied at `writeBlockAndSetHead` and `writeKnownBlock` and by the pruned-segment rebuild decisions in `insertSideChain`/`reimportPrunedAncestors`/`getResultBlockWithTracing`: adopt a block when it extends the committed block and the current head does not (`committedBranchBeatsHead` semantics); otherwise adopt a block only when its block number is greater than the current head's number, and an equal or lower block number keeps the current head. V1 and V2 blocks use the same rule, and C-065's devnet higher-QC-round shorter-branch rule is not implemented. `writeBlockWithState` keeps geth's signature/behavior and writes block, receipts, state and best-effort TD in geth's existing order; `writeBlockAndSetHead` checks the head rule after that write and returns `SideStatTy` without reorg, head write, `chainFeed`/logs or head event when the block does not win. `writeKnownBlock` keeps geth's `error` signature with the guard at the top; do not restore dev-upgrade's TD comparison (`td.Cmp(headTd)`), TD+number head selection, pre-write TD decision/atomicity, `headTd`/`blockTd` local-error classification, or the full dev-upgrade known-block stored-block/promoted/cache/checkpoint semantics. `SetCanonical` keeps its explicit-set semantics and `InsertBlockWithoutSetHead` only writes block/state/TD without head selection. Engine-side committed-block safety (refusing conflicting QCs, rewinding/recovering the commit and restart restore) is ported per XDC-08 in U10-080.
- **Storage and API**: rawdb exposes the legacy key format `"h" + number(8-byte big-endian) + hash + "t"` plus the resumable backfill progress key. `HeaderChain.GetTd`/`GetTdByHash` and `BlockChain.GetTd`/`GetTdByHash` read stored TD only for XDC and return nil for non-XDC. TD reads are used only by legacy `eth/100/165/166` handshake/NewBlock wire conversion and never by fork choice, RPC or ethstats; TD is never exposed as a block/RPC field. The ethstats payload keeps geth's upstream `totalDifficulty: "0"` constant placeholder (not read from or exposing TD), matching U16-130.
- **Write paths**: XDC genesis commit, block writes (including side/known blocks and bulk imports, including `InsertReceiptChain`'s `writeLive`) and `HeaderChain.WriteHeaders` persist TD best-effort in the same batch as the header/block when the parent TD is available. `WriteHeaders` accumulates a running TD across the batch and writes it even for already-known headers; if the parent TD is missing, the batch skips TD writes and leaves the gap to the backfill. Missing parent TD never fails the block/header/receipt import and never writes a fake TD.
- **Backfill**: `NewBlockChain` starts `xdcTDBackfill` only for XDC in the background. It walks the canonical chain with O(1) memory, batch-writes TD and progress, resumes after restart, stops on shutdown, restarts after reorg, backs off on canonical gaps (10ms to 1min, gap logged once at INFO), and re-seeds genesis when the anchor TD is missing (no nil dereference).
- **Canonical cleanup adaptation**: `73c4f71753`'s startup canonical sweep/restore is ported onto geth v1.17.11's batch `WriteHeaders`/`Reorg` model. The rawdb sweep records/bound and the `sweptTo` exact-match restore logic are preserved; the old single-header `WriteHeader` and TD fork-choice entry points are not restored. Missing ancestors during restore use the U12-100 local insert-condition classification, not peer errors; TD absence never blocks restore and is left to backfill.
- **Missing TD on the wire**: fresh XDC write paths persist TD best-effort. If legacy `eth/100/165/166` handshake data still lacks head TD (for example while backfill is incomplete), the handshake returns a local insert-condition error and the peer retries; no fake TD is sent and the node does not block startup or handshake on the backfill. If a legacy `NewBlock` broadcast lacks the parent TD, the TD-bearing broadcast is skipped (hash-only announcement may still be sent); `block.Difficulty()` or a block number is never substituted as TD. Non-XDC paths remain TD-free.
- **Isolation**: TD storage, backfill, restore guards and wire conversion live behind explicit XDC helpers/boundaries and refer to `IsXDC()`. No non-XDC path writes or reads TD.

## Future removal

TD is transitional wire-compatibility data, not a permanent XDC feature and not fork-choice state. The next major version after this port removes it completely:

1. **Retire the legacy TD-bearing protocols.** Stop supporting `eth/100/165/166`'s TD-bearing status/NewBlock sync semantics or complete the legacy peer migration window.
2. **Delete persistence and backfill.** Remove the rawdb TD/progress accessors, `xdcTDBackfill`, header/block TD writes, restore guards and handshake/NewBlock TD conversion. Because TD is derived from headers, no data migration is required: old keys can be ignored or lazily deleted, and a rollback to a TD-using binary can rebuild them through `xdcTDBackfill`. Bump the storage version if a hard barrier to older readers is required.

Fork choice already does not depend on TD, so deletion requires no consensus or fork-choice change.

## Considered options

- **Drop TD with geth immediately.** Rejected while legacy `eth/100/165/166` interoperability remains required; it would prevent legacy peers from syncing from the node.
- **Keep dev-upgrade's TD+number fork choice.** Rejected: TD is transitional wire-compatibility data only and will be removed in the next major version; coupling consensus/head selection to it would make deletion harder. The committed-branch preference is preserved separately from TD, so committed-block safety does not depend on TD. The TD-free number fallback also changes the ordering of competing V1 blocks at equal block number where dev-upgrade compared differing difficulties (V1 difficulty varies by signer turn): V1 and V2 chains use the same committed-branch-plus-number rule, and this explicit V1 competing-branch behavior change is accepted because TD is removed and V1 historical fork choice cannot be reproduced without it.
- **Fabricate TD when missing** (block number for handshake, `block.Difficulty()` for `NewBlock`, as the xdc-geth-audit fallback does). Rejected: it sends wrong TD on V1 ranges and can mislead legacy sync gates. Fail/skip and retry after backfill is observable and bounded.
- **Block startup or handshakes until backfill completes.** Rejected: backfill must not block startup and a full historical walk can exceed the p2p handshake timeout.
- **Keep TD permanently as a consensus datum.** Rejected: TD is reproducible from headers and only exists to preserve legacy wire compatibility until the next major version removes it.

## Consequences

- Non-XDC execution remains identical to geth v1.17.11: no TD is written, read, broadcast or exposed.
- XDC fork choice is TD-free: a block extending the committed block wins over a head on another branch; otherwise higher block number wins and equal or lower block number keeps the current head (V1 and V2 alike). V1 regression fixtures that expect a same-height higher-difficulty block to replace the head are adapted to this rule.
- XDC keeps a small XDC-only wire-compatibility layer (legacy TD keys, progress key, backfill, header/block writes, handshake/NewBlock conversion). There is no user-visible `totalDifficulty` RPC field.
- Next-major deletion is a code removal plus protocol sunset, not a datadir migration, and requires no fork-choice change.
