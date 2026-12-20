# Sync stack, gap snapshots, and historical backfill

> Governing plan: [docs/port-geth/plan.md](plan.md) (the single normative source). This file records only the task checklist for this unit (tasks, titles, contents, notes); if there is a conflict with the plan, the plan prevails. Global tasks are implemented in `U01→U16` numerical order, and tasks within a unit are also implemented in increasing task-number order (all prerequisite task numbers are smaller than the current task number; for task-level dependencies and unit-level prerequisites, see `tasks.md`).
>
> Unit floor constraints: the gap list is anchored from `(N - N%Epoch - 2*Epoch)`/GapTrigger and covers the two epochs before pivot; snapshot generation failure must fail fast and must not persist empty/partial snapshots; snapshot results must be semantically consistent with `BuildSnapshotFromState`; reorg is restricted above committed/final tip; fall back to full sync when there is no snap peer; first build a minimal sync test chain/vectors, and extract gap rules into an independently testable package.

## Task U12-010

- Title: `feat(eth/downloader): port gapPivotNumbers, syncGapPivots and snapshot durability`
- Content: Per ADR-0003's `GapTrigger` semantics, compute the gap list for the two epochs before pivot from `(N - N%Epoch - 2*Epoch)`/`GapTrigger`, synchronize gap pivot states (per decision 5.2.3 via snap root-wise: call the snap state syncer one by one for each gap root with its corresponding header, without depending on legacy NodeData clients), and snapshot generation, fail-fast, and `downloader_gappivot_test.go`;
  - port `096a9c949e`'s `core/blockchain.go` `writeHeadBlock` same-batch write of head/canonical markers and next-epoch snapshot, publishing engine cache only after batch success, and `core/blockchain_head_snapshot_test.go` base cases (same-batch writes, derivation/probe error fail-fast, reorg derive/reuse and tip snapshot written once);
  - `RepairGapSnapshots` startup/reorg wiring and the empty/candidate-less snapshot rebuild cases belong to U12-080.
  - Also port XDC-26 (`2cc4cfdbec`) reorg log publication and tx-lookup lock contract: reorg collects only rewritten blocks, `adoptHead` persists the head/canonical marker/tx-lookup batch and takes the `txLookupLock` write lock before decoding per block and publishing removed/reborn logs (removed first, at most 512 logs per batch across blocks, no publication on failure/abort);
  - `BlockChain.ReadTransaction` (or the equivalent interface in the new tree) takes the `txLookupLock` read lock for transaction/receipt reads, and adapt existing transaction/receipt read paths in `eth/api_backend.go`/`internal/ethapi` (the new XDC-specific proof RPC wiring belongs to U16-030);
  - port `core/blockchain_reorg_logs_test.go`/`core/blockchain_reorg_test.go` regressions (publication order, no logs on failure, batch capacity, read-lock blocking, and covering head write);
  - also adapt `03d9c9d22e`'s receipt batch lookup batch boundaries, stored side block inert lookup, `InsertHeaderChain`/`SetHead` `txLookupLock`, and stored body without receipts fix, plus `core/blockchain_import_receipt_test.go` regressions.
  - Also cover `c4a0b56fcc` (drop dead gap-cut conjuncts after the config bound).
- Notes: Snapshots must not be persisted separately before head, nor enter the cache before batch success; reorg logs must not be published before index/head writes are persisted, and the read side must be mutually exclusive with the `txLookupLock` write lock.

## Task U12-020

- Title: `feat(eth/downloader): port reward gap snapshots and below-pivot handling`
- Content: `#3229` reward gap snapshots, below-pivot state/snapshot reads, and regression tests. Also cover `a9105b5eaf` (reward gap snapshots below the fast-sync pivot).
- Notes: None.

## Task U12-030

- Title: `feat(eth/downloader): port pivot commit, reorg clamp and fastsync pivot CLI`
- Content: `SetPivotBlock`/`commitPivotBlock` (adapted to snap pivot override and `SnapSyncComplete`), committed-tip reorg clamp, `fastsyncpivotnumber/hash/root` CLI (mapped to snap pivot override, not legacy fast sync), and tests; the committed-tip lower bound reuses U10-080's committed block marker/`latestCommittedBlock` (C-048/C-061 merged item).
- Notes: The committed marker takes effect only for XDC; non-XDC preserves upstream snapshot/sync semantics.

## Task U12-040

- Title: `feat(eth,eth/protocols/snap): port snap server and snap/1–2 gating`
- Content: Snap server/pathdb snapshot backend: register `snap` only when `SnapshotCache>0`;
  - `snap/2` advertisement per geth `advertiseV2 := dl.SnapSyncVersion() == snap.SNAP2 || dl.ConfigSyncMode() != ethconfig.SnapSync` evaluated once at startup registration: startup full-sync or snap/2-selected nodes advertise snap/1+snap/2, snap/1-selected snap-sync nodes advertise snap/1 only;
  - runtime sticky-latch fallback changes effective `ConfigSyncMode()` but does not re-register or change the registered protocol list (no snap/2 serving/renegotiation until restart;
  - `Ethereum.Protocols()` remains geth's registration-time expression without caching), with parameterized tests for startup full/snap+snap1/snap+snap2 modes and `SnapshotCache=0` under XDC172 protocol registration;
  - assert XDC172 eth protocols and snap/1–2 capabilities coexist in `Ethereum.Protocols()`;
  - service protocol and tests;
  - directly export the existing internal snap BAL errors `errAccessListPeersExhausted`/`errAccessListUnavailable` as `snap.ErrAccessListPeersExhausted`/`snap.ErrAccessListUnavailable` in `eth/protocols/snap/syncv2.go` (return the exported variables themselves, no wrapper/alias, update internal references/tests so `errors.Is` matches all return paths);
  - per ADR-0010, adapt `eth/handler.go`'s `resolveSnapV2` and `--snap-v2` (alias `--snap.v2`, written to `ethconfig.Config.SnapV2 *bool`): keep one-time selection at startup and do not switch syncers at runtime;
  - XDC block-number config does not read `AmsterdamTime`;
  - auto (`nil`) selects snap/2 only when `IsXDC()`, `AmsterdamBlock != nil`, local canonical head ≥ `AmsterdamBlock + fsMinFullBlocks(64)` (ensuring pivot ≥ `AmsterdamBlock`), and there is no unfinished snap/1 progress (`HasLegacySyncProgress`), otherwise snap/1 (XDC-only completion cleanup per ADR-0010: the downloader deletes `SnapshotSyncStatus` only when a complete XDC snap/1 cycle succeeds—all gap roots, pivot commit and writes succeeded—not on failure, cancellation, incomplete roots or incomplete healing and not by parsing empty `Tasks` or on a single root's `Sync` early-complete return;
  - `trie.Sync` commits a parent node only after all child/code dependencies complete, so a stored root proves that root's healer subtree complete and a missing root resumes healing with `Pending() > 0`;
  - an existing completed bare-JSON status with stored roots clears at the full-cycle success boundary of one extra snap/1 run;
  - non-XDC keeps upstream persistence);
  - `SnapV2=false` forces snap/1;
  - `SnapV2=true` warns and falls back to snap/1 until the block-height threshold is met (`AmsterdamBlock != nil`, local canonical head ≥ `AmsterdamBlock + fsMinFullBlocks(64)`;
  - `resolveSnapV2` does not probe runtime BAL availability), and once the threshold is met can override unfinished snap/1 progress to pause it;
  - after Amsterdam takes effect, a restart is required to automatically switch to snap/2 (document it);
  - non-XDC preserves upstream `AmsterdamTime + 1h` delay semantics.
  - Test both spellings and three states, threshold boundaries (`AmsterdamBlock + 63/64`), unfinished snap/1 deferral, XDC-only snap/1 status cleanup/retention (complete cycle deletes, failure/cancel/empty-`Tasks`-missing-root/incomplete-healing retains and resumes healing, single-root early-complete does not delete while another root or pivot commit is incomplete, legacy completed status with stored roots clears at the full-cycle success boundary of one extra run, non-XDC persistence unchanged), explicit `true` before/after threshold, restart switching to snap/2 after first snap/1, original non-XDC semantics, and fixed startup advertisement (sticky latch to FullSync changes `ConfigSyncMode()` only;
  - registered protocol list unchanged;
  - startup full-sync/snap-2/snap-1-selected matrix;
  - no assertion on calling `Protocols()` after latch).
  - Adopted upgrade-adaptation references `8de98326a`/`cbf13a769` are informational only (`eth/downloader/item_b_wiring_xdc_test.go` is an informational forward reference landed later by U12-050);
  - U12-040's exit tests are self-contained and do not depend on that file.
- Notes: Do not activate the Amsterdam time fork for XDC to enable snap/2; do not switch syncers at runtime or start snap/2 when local head has not reached the threshold.

## Task U12-050

- Title: `feat(eth/downloader): port snap sync XDC gap snapshot integration and fallback`
- Content: Snap sync + XDC gap snapshot integration (`stateSync` extended to multi-root scheduling, each gap root calling `snapSyncer.Sync(gapHeader, cancel)`, server-side historical gap-root range serving: default XDC nodes serve `GetAccountRange`/`GetStorageRanges`/`GetByteCodes` per `req.Root` for gap roots in the sync window (pivot down at least `2*Epoch + Gap`), including roots more than `maxDiffLayers=128` layers below head, reading pathdb state/trie history via geth historical state/trie readers (with U11-010's XDC history indexing;
  - live `AccountIterator`/`StorageIterator` alone are insufficient), returning an explicit unavailable/fallback result for roots outside retained history rather than an empty range, with tests for >128-layer gap roots, default-node mode and restart), snap pivot/healing, fallback to full sync when there is no snap peer, and tests;
  - at the XDC snap/1 cycle success boundary (after all gap roots and pivot commit succeed, before later block import/backfill;
  - failure, cancellation, incomplete healing/missing-root and single-root early-complete do not delete the shared status) delete `SnapshotSyncStatus` via `rawdb.DeleteSnapshotSyncStatus(d.stateDB)`, gated by `d.blockchain.Config().IsXDC()` and snap/1 version, without modifying the generic `eth/protocols/snap` save path;
  - cover XDC snap/1-only, snap/2-only, mixed negotiation, snap/1 healing nodes not advertising snap/2, and download/healing paths after snap/2 is selected;
  - implement the XDC fallback path (upstream geth has no existing no-snap-peer fallback): before starting a snap cycle, check connected eth peers for a peer supporting the selected syncer version and if none use FullSync and latch;
  - at runtime detect directly exported `snap.ErrAccessListUnavailable`/`snap.ErrAccessListPeersExhausted` via `errors.Is` or a stall with zero usable peers for the selected syncer version for an internal adjustable timeout (default 30s, no new user flag), log a warning, disable snap mode via a process-lifetime sticky latch in `eth/downloader/syncModer` (`get()` checks it before `LastPivotNumber`/`HasState` re-election and returns `FullSync`;
  - upstream `disableSnap()` semantics unchanged), classify the fallback as a local condition (no peer backoff/failure), and let the single-flight sync loop schedule the next FullSync cycle (no snap/2→snap/1 peer protocol renegotiation);
  - stall detection runs in the downloader's XDC snap cycle (`eth/downloader` `synchronise`/`syncToHead` or XDC cycle wrapper) only while effective mode is SnapSync and not committed, monitors usable peers using the existing version-filtered `d.snapPeers` counter maintained by `RegisterSnapPeer`/`UnregisterSnapPeer` (downloader-internal;
  - no `peerSet.snapLen` call), resets on usable peer or snap progress, and stops on cycle exit/user `Cancel()`/`Terminate()`;
  - timeout sets a dedicated stall marker, calls internal `d.cancel()`, and maps resulting `errCanceled` to the internal downloader sentinel `errSnapStallNoPeers`, while user/shutdown cancellation returns ordinary `errCanceled` without sticky latch/fallback;
  - the driver logs WARN on sentinel, sets sticky latch, classifies local, and schedules next FullSync cycle;
  - pre-cycle no-snap-peer check runs in the `eth` package using the existing `peerSet.snapLen(selected syncer version)` method (`eth/peerset.go`, no new method) and remains immediate;
  - XDC `syncModer` distinguishes configured and effective modes: configured `FullSync` (including default) stays `FullSync` in both `newSyncModer` and `get()` (no snap-progress/missing-state promotion and no `LastPivotNumber`/`HasState` re-election), configured `SnapSync` keeps upstream `newSyncModer` initial resolution (stays `SnapSync` without head state;
  - demotes to `FullSync` when `head > 0` and `HasState(head.Root)`, reason `snap-sync complete`), `get()` returns `SnapSync` directly while `mode == SnapSync`, and only after that demotion, unless the sticky latch is set, can upstream `get()` re-election return `SnapSync` on rewind/stateless recovery, the sticky latch is checked first in `get()` so `get()`/`ConfigSyncMode()` always returns `FullSync` once set, `disableSnap()` keeps upstream semantics unchanged, and advertised snap capability is fixed at startup registration (evaluate `advertiseV2` once from the startup effective mode;
  - runtime sticky-latch fallback to full sync does not re-register or change the registered protocol list, so a snap/1-selected snap-sync node keeps advertising snap/1 only and serves no snap/2 or renegotiates existing peers until restart;
  - `Ethereum.Protocols()` remains geth's registration-time expression without caching);
  - add regressions for continuous cycles, restart re-evaluation, no-snap peers, XDC-only status cleanup at the all-gap-roots+pivot-commit success boundary with retention on failure/cancel/incomplete-healing/empty-`Tasks`-missing-root and no deletion on single-root early-complete, the legacy completed-status path clearing at full-cycle success after one extra snap/1 run, non-XDC status persistence unchanged, `snap` exported sentinel errors matched via `errors.Is` (including wrapped paths), versioned `RegisterSnapPeer`/`UnregisterSnapPeer` filtering with symmetric `d.snapPeers` accounting and `warnNoSnapPeers` sharing the same signal, a separate `peerSet.snapLen(selected syncer version)` immediate pre-cycle fallback regression, stall timeout (no usable peer persists to timeout → cancel with `errSnapStallNoPeers` → sticky latch → next cycle FullSync without peer drop/backoff;
  - peer before timeout → no cancel;
  - user Cancel/Terminate → ordinary `errCanceled` without latch;
  - timer cleanup on cycle exit), local-condition classification, and the XDC full/snap mode matrix including non-XDC upstream behavior unchanged.
  - Adopted behavior-only anchor `7c714e129` (snap pivot peer live-head selection and epoch-switch header seeding for verifyQC;
  - no dev-upgrade equivalent);
  - implement on new stack without copying xga `snap_pivot.go`/`sync_xdc.go` code.
  - Adopted upgrade-adaptation references `8de98326a`/`cbf13a769`;
  - this task lands `eth/downloader/item_b_wiring_xdc_test.go`.
  - Adopted xdc-geth-audit `2c7f58d40`: Apothem snap sync uses a fork-guarded tip (heads above the pinned post-rewind block, Apothem 84,000,000, accepted only from a peer serving that pinned block, verdict cached per peer), takes the anchor from the head's peer, and keeps progress across re-pivots.
- Notes: Downloader state syncer selection must be consistent with `resolveSnapV2`, not just capability advertisement; BAL unavailability must not hang or require a restart to continue syncing. Cover the XDC `syncModer` matrix in regressions: configured `SnapSync` stays `SnapSync` without head state and demotes to `FullSync` when `head > 0 && HasState(head.Root)`; `get()` returns `SnapSync` directly while `mode == SnapSync`; only after demotion can `get()` re-elect `SnapSync` on pivot rewind/missing state unless the sticky latch is set; configured `FullSync` never promotes/re-elects.

## Task U12-060

- Title: `feat(eth/sync,core): port post-snap history backfill (new-xdc requirement)`
- Content: New-xdc requirement (no dev-upgrade commit anchor): dev-upgrade has no snap sync and no post-snap history backfill (its legacy NodeData fast sync is excluded per §5.5.6), so there is no dev-upgrade history-backfill implementation to port.
  - After a snap sync (or the path-scheme fast sync of U12-110) reaches its pivot, backfill the missing history below the pivot from genesis (headers, bodies, receipts, tx lookups and full state history) from eth peers, re-executing/committing blocks to build full state history and tx lookups;
  - log index is never fetched from peers: default XDC keeps `LogNoHistory=true` (no log index built), and only when log indexing is explicitly enabled (`--history-logs-disable=false`/`LogNoHistory=false`) U12-060 builds/rebuilds log index locally from the backfilled blocks/receipts via geth filtermaps (reset/rebuild the filtermaps index if needed so coverage spans 0..head, and verify `eth_getLogs` across genesis..head and restart recovery);
  - validate every header hash and the header's `TxHash`/`UncleHash`/`WithdrawalsHash`/`ReceiptHash` plus the receipt root before writing body/receipts, do not write on mismatch and taint the peer;
  - resume from a persisted progress key across restarts, rotate peers and ignore stale header replies during backfill, and keep higher block-number tx-lookup entries preferred when replacing a placeholder body.
  - History cutoff/tail fixes and completeness tests: post-snap history tail fix, backfill lost-tail fix, batch receipt/history serving peer selection.
  - For XDC fast/snap gap-fill's 0x00 placeholder fix per xdc-geth-audit r18/work #2393 (fixes #2392, incorporated into §5.3.4): `initializeHistoryPruning` accepts nil or single-byte `0x00` bodies/receipts;
  - a synced DB with all placeholders below `min(frozen, target.BlockNumber)` advances/truncates the history tail in one step (`TruncateTail`), while real history still requires `prune-history`;
  - check the placeholder range in batches via `AncientRange` (100,000 per batch) and log progress every 8s, prohibiting per-block `Ancient` that causes minute-level startup;
  - at backfill end move the tail to `min(frozen, cutoff)`;
  - add XDC/non-XDC regressions and large-range performance tests;
  - adapt semantics of C-035 (`aa8f95f8f`) and C-055 (`0e94ca80e`) into the new tree (complete-block determination must validate receipt root, recovering receipt type/bloom before computing `DeriveSha` if necessary, rather than count;
  - when replacing a placeholder body synchronously write tx lookup);
  - when there are no receipts retain the placeholder for anchor-gap repair;
  - do not copy xdc-geth-audit `sync_xdc`/`PrimeAncestorBodies` code.
  - Adopted xdc-geth-audit behaviour references only (not implementation): `619e08a83` (post-snap history backfill), `c2cf53e50` history backfill prefers history-serving peers (per-run peer table, backoff for useless peers, legacy three-peer path as historical peer source reference), batches receipts and logs progress every 30s;
  - `6380cdb65`;
  - behavior-only anchors `63ab7b2c7` (post-snap history backfill), `3bb5d4d14` (pipelined backfill), `ee827ea33` (stale header reply validation), and `e92a644d3` (history cutoff/tail placeholder repair), none with a dev-upgrade equivalent;
  - implement these on the new stack without copying xga `sync_xdc` code (U12-060 zero-anchor owner).
- Notes: Acceptance: on a fresh datadir a complete snap sync to pivot leaves headers, bodies, receipts, tx lookups and full state history available and state roots reproducible for every block from genesis to head, and when log indexing is explicitly enabled (`--history-logs-disable=false`/`LogNoHistory=false`) also log index coverage for every block genesis..head built locally by U12-060 (default `LogNoHistory=true` mode does not build a log index; `eth_getLogs` verified in the enabled mode and across restart); backfill resumes after restart; invalid bodies/receipts are rejected without writing and blame the peer; replacing a placeholder body writes the tx lookup synchronously; `initializeHistoryPruning` tail truncation for nil/`0x00` placeholders plus 100,000-block batch checks with 8s progress logs; non-XDC behaviour unchanged. C-035/C-055 body/receipt root validation and complete-block semantics are invariants of the new tree's XDC sync/backfill and must not be lost just because xga-specific sync implementations are not ported.

## Task U12-070

- Title: `fix(eth,core): apply scan sync triage hardening`
- Content: A/B/C items and tests for backfill batch receipt/history serving peer selection/stale header ignoring, log index pause, complete-state root mismatch, not canonizing missing trie nodes, below-pivot epoch switch, QC anchor rules, snap/2 healing gating, etc.
  - Per decision 5.2.3 and 5.5.6, do not retain legacy NodeData fast sync mode (gap state switches to snap root-wise, see U12-050): XDC-16 (`e33b72dbc9`) oversized NodeData response limit validation/dropping misbehaving peers/connected-attempt counting and `eth/downloader/statesync_oversized_test.go` are recorded as not applicable per category B (document in the U01 change log, do not introduce pseudo-tasks;
  - retain only protocol compatibility of the server-side legacy NodeData handler and pathdb serving restriction notes);
  - incorporate related fixes: `fd51ef0f50` (adapt `InsertReceiptChain` fast-sync-head TD handling: resolve `CurrentSnapBlock` with nil-safety and return `ErrLocalInsertCondition` when its TD record is missing (local error: receipts through the batch head are written, fast-sync head stays unchanged, peer not blamed);
  - leave the batch head's own missing-TD skip path unchanged;
  - add `blockchain_import_receipt_snaphead_test.go` with `TestInsertReceiptChainReportsAMissingSnapHeadRecord` asserting `errors.Is(err, ErrLocalInsertCondition)` and `IsLocalInsertError(err)` in the missing-record case and success in the control case;
  - do not extend this into `xdcTDBackfill` or fake-TD behavior), `2c04edf1c5` (#2633, `writeBlockWithState` logs errors instead of silently dropping DB-rejected trie/trading/lending flushes), and `cc38e2a9c5` (#2548, `UpdateBlocksHashCache` deduplicates per height, adding known-block regressions);
  - header-seeded gap snapshot vs contract-pool design tradeoffs (rebuild only header-seeded gap snapshots below pivot, do not reject epoch switch below pivot due to missing gap state, locally derive epoch-switch validator sets, validate backfilled QCs against their own epochs, QC validation rules above/below fast-sync anchor);
  - pause log indexing during bulk sync;
  - snap pivot skips peers still syncing, snap/1 healing nodes do not advertise snap/2, auto-checkpoint-pivot becomes opt-in and compiled checkpoints without verifiable QC reject automatic pinning, anchor placeholders are not treated as complete blocks, goroutine and gap repair cleanup on sync exit/shutdown;
  - fast-sync gap fill freezer/BAL placeholders.
  - Adopted xdc-geth-audit `f8be78007`: backfilled QCs are validated against their own epoch.
  - Adopted xdc-geth-audit `24dd8ffcd`: snap completion seeds each gap below the pivot from its real epoch switch (switch located by scanning `[gap+Gap, gap+Gap+Epoch)` and verifying the derived gap);
  - `verifyHeader` under `fullVerify` accepts an epoch switch whose gap snapshot is unavailable only through the anchor-scoped exemption owned by U12-120 (`aae7934629`, header on the pinned fast-sync pivot chain), not through an xga bulk-sync fallback;
  - `getSnapshot` refuses to seed a gap from a switch whose derived gap differs instead of using a stale set.
  - Adopted xdc-geth-audit historical reference `fc0015d08` (wired `SetFastSyncAnchorFn` on the clean fast path and widened the checkpoint catch-up window to `[0, anchor+2*Epoch]`): the final rule per `1c437ee02`/`e91162e24` is that `verifyHeader` skips `verifyQC` only in `inAnchorBackfill` (header at or below the anchor on the anchor's parent-hash chain, bounded to 4096 headers);
  - headers above the anchor must verify QC and `verifyRoundSkip` uses the same condition;
  - the wider `[0, anchor+2*Epoch]` window remains only for paths that do not accept headers (anchor snapshot fallback/commit rules).
  - Adopted xdc-geth-audit `781bb043b`.
  - Adopted xdc-geth-audit `f9a17739d`.
  - Adopted xdc-geth-audit `2bfb4e071`: `ReadCanonicalHash` treats an all-zero freezer hash (snap gap-fill placeholder) as missing and falls back to the key-value canonical hash stored by history backfill.
  - Adopted xdc-geth-audit `5d31c7666`.
  - Adopted xdc-geth-audit `dd23befca`.
  - Adopted xdc-geth-audit `fab69d04a`.
  - Adopted xdc-geth-audit `cdfd31989`.
  - `6380cdb65` reuses the U12-060 placeholder-range batching/progress implementation;
  - this task covers the shared regression.
  - Adopted xdc-geth-audit `0eb008890`: `ReadHeaderRange` treats a one-byte `0x00` ancient header (freezer gap placeholder) as missing, serves the backfilled header from the key-value store and truncates the range at the first missing item.
- Notes: Do not retain legacy NodeData fast sync mode (gap state goes via snap root-wise), and non-XDC upstream sync paths are unaffected; C-035/C-055 root validation and complete-block semantics are implemented per U12-060, without copying xdc-geth-audit sync files.

## Task U12-080

- Title: `fix(eth/downloader,core): port gap snapshot validation and fast-sync resume fixes`
- Content: Port `3c6936d5a8`, `1ad18f6330`, `98e54d463e`, `e8ce2b0c8c`, `653431afe1`: startup repairs missing V2 gap snapshots, rejects empty gap-pivot masternode snapshots/empty gap snapshots and rebuilds on startup/reorg, syncs gap snapshots below auto pivot, and resume sync reads gap pivot from the local chain (corresponding to dev-upgrade fast-sync pivot semantics, adapted per snap pivot);
  - port `936aa5024b` (#3277): persist the V2 masternode snapshot for the fast-sync pivot block itself when it lands directly on a V2 gap block (`generatePivotGapSnapshot`/`storeGapSnapshot`, `downloader_gappivot_test.go`).
  - `3c6936d5a8` adds `GapStateReader` and `(*XDPoS_v2).RepairGapSnapshots`, called from `engine_v2.Initial` (`consensus/XDPoS/engines/engine_v2/engine.go:329`) rather than `core/blockchain.go`;
  - `98e54d463e` adds the reorg rebuild plus the empty/candidate-less rebuild and load-error cases in `core/blockchain_head_snapshot_test.go`.
  - Adopted xdc-geth-audit `82edabec6` with target-tree adaptation: introduce `consensus.ErrV2SnapshotMissing` in `consensus/errors.go` (semantics aligned with `82edabec6`: returned to non-signer callers when a gap snapshot is only header-seeded/elected-set and its gap is below the snap pivot) and classify it as `insertErrClass{local: true}` (not retryable) alongside `ErrMissingCanonicalGapHeader`/`ErrGapSnapshotUnavailable` in `core/blockchain_insert_err.go` (no bad-block record or peer blame), leaving the existing two sentinels and their classification tests unchanged, rather than reusing `ErrGapSnapshotUnavailable`;
  - since dev-upgrade `getSnapshot(chain, number, isGapNumber)` has no `forSigning` parameter or pivot check, add the signing/non-signing caller distinction and header-seeded path so non-signer penalty/verification callers get `ErrV2SnapshotMissing` for gap < pivot and follow the existing below-pivot/deferred-recheck logic, while signing callers keep the elected set and the existing `ErrGapSnapshotUnavailable`/`ErrMissingCanonicalGapHeader` paths stay unchanged.
- Notes: Gap snapshots fail fast and do not persist empty/partial snapshots; reorg is restricted above the committed tip; fall back to full sync when there is no snap peer; regress header-seeded below-pivot `ErrV2SnapshotMissing` behavior for non-signer vs signing callers and its local-error classification (no bad-block record).

## Task U12-090

- Title: `fix(eth/downloader,eth): port sync timeout, ancestor search and peer handling hardening`
- Content: Port `5d080472c8`, `06a19d1ceb`, `da1bb2045b`, `f13dc618fd`, `1daf46fbe2`, `436a229c14`: limit common ancestor search to local head, reorg protection header delay prevents infinite loops, peer timeout/lagging head determination, idempotent peer removal, tx broadcaster drain after error; incorporate dev-upgrade basis commits `71f70ce6ce`/`221e4e69c7`: `syncStatusLogger`/`reportSyncStatus`/`computeSyncStatus` logs sync progress at WARN every 10 minutes and exits correctly when sync ends/shuts down, `IsPlausibleAnnouncement` announcement filtering, peer `SetTipNumber`/`HighestTipNumber` high-water mark recording and corresponding `eth/sync_test.go`/`block_fetcher_test.go` regressions; acceptance requires the status line to be emitted at WARN once per 10-minute cycle both during a bulk sync and while caught up via the block fetcher (`current`/`highest`/`behind`/`peers`), and the logger to exit cleanly without a goroutine leak when sync ends or the node shuts down. Also cover `c4c1ca2d4b` (pre-process response hashes on the reader thread): the `eth/downloader/**` side on baseline-existing files (`downloader.go`/`fetchers.go`/`fetchers_concurrent_bodies.go`/`fetchers_concurrent_receipts.go`/`peer.go`/`queue.go`/`types.go` and `downloader_test.go`/`queue_test.go`) plus the new `queue_bench_test.go` added by `c4c1ca2d4b`, applying only the `c4c1ca2d4b` hunks; exclude `fetchers_concurrent_headers.go` and `fetchers_concurrent_test.go` (created later by `72f6345f0f`; U13-010 owns them together with `72f6345f0f` and their `c4c1ca2d4b` changes), and the concurrent fetcher implementation and the downloader-side changes of `93899befe6`/`8b7de97f13`/`72f6345f0f` likewise belong to U13-010; the `eth/protocols/eth` side (`dispatcher.go`/`handlers.go`/`protocol.go` and their tests) is U13-010's.
- Notes: Do not retain legacy NodeData fast sync mode (gap state goes via snap root-wise); must not affect geth native sync/timeouts/peer lifecycle.

## Task U12-100

- Title: `fix(core,eth): port import, reorg and peer-blame error classification hardening`
- Content: Port `fb8c37e672`, `a014fc4001`, `63637adcd9`, `20e3373fbd`, `ec5c229efe`, `be9b224d5d`, `6cbbdb0449`, `6bd107702b`, `d86bf5cdf7`, `37d42ff636`, `3e6707ef4a`, `7e523ccdeb`, `98e4662a46`, `ff64d22263`, `ceeb5c724f`, `2908ad29a2`, `c7d7ceb687`, `b25052b3be`, `cbfaaf4e68`, `95474ac4fa`, `92792fb1d9`, `50a7ce116e`, `0b55822885`, `70f21c164e`, `dc3b00ceb0`, `964ba87fb9`, `67c31af00b`, `22a40a58f2`, `18224da1ba`, `b3d445c395`, and `e7bbefc426` (XDC-22 pruned-state replay ancestor walk nil-check/local error classification, adding missing-ancestor-body regressions): import/checkpoint signal, gap chunking, executed/known block adoption and local failure/ancestor/peer-blame classification (TD absence is not an import error; committed-branch preference plus TD-free block-number rule per §5.3.6/ADR-0011), reorg notification and log/state commit error handling fixes; `core/blockchain_insert_err.go` error classification regressions; add `core/blockchain.go`'s `FirstMissingImportedBlock` and local importer batch suffix determination, plus `core/blockchain_genesis_known_test.go`/`core/blockchain_knownblock_executed_test.go` regressions (consistent with U11-060's determination; prohibit judging executed solely by body/parseable root). The insertion-error classification scaffold (`99ff98ece1`) is ported by `U06-055`; this task keeps only the classification hardening commits listed.
- Notes: Adapt per geth native known/re-execute semantics, without depending on executed markers; local conditions must not mistakenly drop peers; HeaderChain 73c4 restore's missing ancestor uses §5.3.6/U11-060/ADR-0011 local-condition classification; TD absence does not block restore and is left to backfill.

## Task U12-110

- Title: `feat(eth,eth/downloader,cmd/utils): port XDC sync driver, downloader handoff and verification splitting`
- Content: Port the same-process XDC sync driver (`eth/handler.go:455-488` `Start` and the `eth/sync.go` sync loop;
  - `Start`/`Stop` also start and wait for U10-160's inbound BFT dispatcher via `bftDispatch.start(pm.quitSync)`/`bftDispatch.wait()`): `forceSyncCycle`/`minDesiredPeerCount`, `syncBackoff`/`handleSyncResult`/`BackoffOnError`, single-flight `requestSync` (`syncReqCh`), `BestPeerExcluding`, `drainBFTQueue`, and the downloader sync entry point (equivalent to dev-upgrade `downloader.Synchronise(id, head, td, mode)`;
  - upstream v1.17.11 has no such exported method, and XDC has no beacon chain, so do not depend on catalyst `BeaconSync`/`eth/syncer`);
  - in sync result handling, per ADR-0010 detect directly exported `snap.ErrAccessListUnavailable`/`snap.ErrAccessListPeersExhausted` via `errors.Is` or the internal downloader stall sentinel `errSnapStallNoPeers` emitted when the downloader XDC snap cycle sees `d.snapPeers.Load()==0` for the selected syncer version for the internal timeout (default 30s, adjustable for tests, no user flag;
  - timer in downloader `synchronise`/`syncToHead` or XDC cycle wrapper, reset on usable peer/progress, stopped on cycle exit/user `Cancel()`/`Terminate()`;
  - timeout sets a dedicated marker, calls internal `d.cancel()`, and maps `errCanceled` to the sentinel;
  - user/shutdown cancellation stays ordinary `errCanceled` without latch), log a warning, latch snap disabled for the process (`eth/downloader/syncModer` sticky flag), classify as a local condition (no peer backoff/failure), and schedule the next FullSync cycle through the single-flight sync loop;
  - also apply the pre-cycle no-snap-peer check in the `eth` package using existing `peerSet.snapLen(selected syncer version)` (`eth/peerset.go`, no new method) with a separate `peerSet.snapLen`-driven immediate pre-cycle fallback regression and XDC `syncModer` gating (configured FullSync never promotes/re-elects to SnapSync in `newSyncModer`/`get()`;
  - configured SnapSync keeps upstream `newSyncModer` initial resolution (stays `SnapSync` without head state;
  - demotes to `FullSync` when `head > 0` and `HasState(head.Root)`, reason `snap-sync complete`), `get()` returns `SnapSync` directly while `mode == SnapSync`, and only after that demotion can `get()` re-elect `SnapSync` on pivot rewind/missing state unless the sticky latch is set;
  - sticky latch checked first in `get()`;
  - `disableSnap()` unchanged;
  - `ConfigSyncMode()` reflects runtime effective mode while `advertiseV2`/registered advertisement stays fixed from startup registration), with added regressions;
  - cover end-to-end XDC snap/1 completion cleanup and restart re-evaluation (successful complete snap cycle with all gap roots and pivot commit clears the status, failure/cancel/missing-root retains it and resumes healing, single-root early-complete does not delete while another root or pivot commit is incomplete, legacy completed status with stored roots clears at the full-cycle success boundary of one extra run, non-XDC unchanged);
  - retain legacy initial transaction sync (`txsync`/`txsyncLoop64`/`SendTransactions64` for peers <XDC165) and XDC165+ announcement branches;
  - port downloader-side proposed-block handoff: add a `handleProposedBlock proposeBlockHandlerFn` parameter to `downloader.New` (injected at `eth/handler.go:253`), field `:146`, and `handoffProposedBlock(before)` (`:2392`;
  - hand head to the engine only when head moves relative to batch start, skip if head did not move, parked future tail does not advance QC/vote, nil-safe), plus `eth/downloader/downloader_proposedhandler_test.go` (including the `20e3373fbd`, `8fde52c512` ports);
  - port verification batch splitting `splitBlocksForVerification` (`:2432`) and `flushAtBoundary` (`:2163`): per ADR-0003 `GapTrigger`/`IsGapBlock`, split after each gap block and before each epoch-switch block to ensure dependent state is executed during validation (including the downloader parts of `8afdcb4c36`/`7e523ccdeb`/`20e3373fbd`/`c4a0b56fcc`/`23a249dcb3` and `eth/downloader/split_blocks_test.go`);
  - add `eth/sync_test.go` and sync driver/batch-splitting regression tests.
  - Also cover `9ae9a024b6` (extract reorg-protection cut decision).
  - Adopted xdc-geth-audit `439c21439`: geth's snap-sync pivot commit already registers the synced state on path-scheme (PBSS) databases — `Downloader.commitPivotBlock` calls `BlockChain.SnapSyncComplete` (`core/blockchain.go:1249`), which calls `triedb.Enable(root)` for snap/1 and `triedb.AdoptSyncedState(root)` for snap/2 before `HasState` (with `SnapSyncStart` disabling on entry);
  - verify and retain this behavior and its tests rather than adding a new call;
  - XDC gap blocks below the pivot use the embedded-header V2 gap snapshot, and the history backfill also runs when snap sync completes.
  - Adopted xdc-geth-audit `e43b0aa94`: every database-touching syncer goroutine runs under a WaitGroup;
  - `stop()` refuses new spawns and waits up to 15s before the database closes.
- Notes: XDC has no beacon chain; sync must only be triggered from this driver's handler loop/downloader entry; `handleProposedBlock` must not trigger QC/vote advancement when head has not moved or when only parking future blocks; batch splitting must not change valid block order or drop any block; legacy txsync is enabled only for peers <XDC165, while XDC165+ keeps the announcement path. Tests must cover the XDC `syncModer` initial-resolution and `get()` mode matrix: configured `SnapSync` demotion to `FullSync` when head state exists vs staying `SnapSync` without head state, direct `get()` return while `mode == SnapSync`, post-demotion pivot/stateless re-election unless the sticky latch is set, and configured `FullSync` never promoting/re-electing.

## Task U12-120

- Title: `fix(consensus,core,eth): bind fast-sync epoch-switch validator lists to a pinned pivot (XDC-10)`
- Content: Port `aae7934629` (XDC-10, `#3176`): `consensus/XDPoS/engines/engine_v2/fastsync_anchor.go` and `engine.go`/`verifyHeader.go` anchor-gated epoch-switch validation (`TrustFastSyncPivot`, `HeaderOnFastSyncAnchor`; the gate tolerates only `snapshotUnavailable` errors — `ErrGapSnapshotUnavailable`/`ErrMissingCanonicalGapHeader` — under `fullVerify` (`verifyHeader.go:170`) and on the execution-time `CheckEpochSwitchMasternodes` path (`:315`), never a missing penalty ancestor or another `calcMasternodes` failure; the reduced `!fullVerify` path `verifyEpochSwitchCandidates` (`:280`) tolerates `snapshotUnavailable` on any header); `core/blockchain.go` `TrustFastSyncPivot`, `guardUnanchoredEpochSwitches`/`gapOffCanonical` ancestry checks over the batch and database; `core/rawdb/accessors_chain.go`/`schema.go` fast-sync epoch anchor key and accessors; downloader `RefuseUnanchoredFastSync`/`AnyFastSyncPivot`, `pivotHashMismatch`, stored-pivot verification and unanchored refusal before choosing fast sync; `eth/handler.go`/`eth/sync.go` sync-mode refusal handling and `cmd/utils/flags.go` fastsyncpivothash usage/docs requiring the hash together with number/root for XDPoS fast sync (`ErrFastSyncUntrustedEpochSwitch`); tests `consensus/tests/engine_v2_tests/{fastsync_anchor,fastsync_pinned_pivot,reduced_epoch_switch,bootstrap_snapshot_poison}_test.go`, `core/blockchain_epochswitch_guard_test.go`, `eth/downloader/{downloader_epochswitch,downloader_gappivot,downloader}_test.go`, `eth/sync_test.go`. Adapt the pivot requirements to the snap-based XDC sync path per §5.2.3/U12-050; do not restore legacy NodeData fast sync.
- Notes: A pinned pivot hash binds pre-pivot epoch-switch validator lists wherever the pivot sits relative to the v2 switch; a zero pivot is exempt; unanchored fast sync is refused rather than trusting peer-supplied validator lists; non-XDC keeps upstream behavior.

## Task U12-130

- Title: `fix(eth/downloader,core): check fast-sync epoch-switch validator order before pivot commit`
- Content: Port `8750b6639b` (`#3344`): `core/blockchain.go` `VerifyFastSyncEpochSwitch` runs strict epoch-switch verification (derived validator list, penalties, validator order) for fast-sync headers and separates header verdicts from local conditions; `core/headerchain.go` `RejectEpochSwitch`/`RejectedEpochSwitchAncestor`/`forgetRejectedEpochSwitchesAbove` record rejected epoch switches in memory and rawdb (`core/rawdb/accessors_xdc.go`/`schema.go`) until a rewind below them or `TIPValidatorOrder` moving above; `core/ancestry_reader.go`; `checkFastSyncPenaltyBodies` reports missing local penalty bodies as local conditions; downloader requests the full check on epoch switches whose gap snapshot is available before pivot commit, rolls back headers on rejection, skips v1 gap blocks and records rejected switches; tests `consensus/tests/engine_v2_tests/verify_header_test.go`, `core/ancestry_reader_test.go`, `core/headerchain_rejected_test.go`, `core/rawdb/accessors_xdc_test.go`, `eth/downloader/{downloader_epochswitch,downloader}_test.go`.
- Notes: Only a verdict on the header blames the serving peer; local ancestry/snapshot/penalty/future-timestamp failures are local conditions; rejected records keep the header chain refusing the header across restart until rewound or `TIPValidatorOrder` moves above it; non-XDC behavior unchanged.

## Pre-start dev-upgrade basis commits

Commits from the complete dev-upgrade history that `dev-upgrade-ledger.md` classifies under this unit's tasks (`A:U12-xxx`) but that are not cited in a task section above. These are ledger candidate anchors only: pre-start rows are rubric-derived and not individually reviewed; the code and tests ported by the tasks, not this list, are the source of truth (per-commit mapping in the ledger):

- `U12-050`: `53d2facea9d60f8bf4281a084a7eefaab96ea065`, `af40f2e19494e84d4917f8a1c3e2efb1c216f2df`, `76ab0b5115139252f1f70b2bf5fe082480529bc6`, `bd3e2600fdfebdbdfc1762e63d90641c3b931693`, `da336f53b1edd16f63ec5aac2cd6c66cc95e2e7e`, `00c46851a2bc772b3b6f6e3188aea5175f678ab1`, `9087c0852b2a8f837247fd064b576ec53b30e730`, `579adf1c8e25958c1d8d0dbf87c3eb6552b48ba7`, `6adb7c1d68aee1bbfda29d801f32e7d8711d187a`, `b32dca7f64e0ef0c6642f2eef4c5f01c91edae52`
