# State database (triedb/pathdb, full history and legacy database rejection)

> Governing plan: [docs/port-geth/plan.md](plan.md) (the single normative source). This file records only the task checklist for this unit (tasks, titles, contents, notes); if there is a conflict with the plan, the plan prevails. Global tasks are implemented in `U01→U16` numerical order, and tasks within a unit are also implemented in increasing task-number order (all prerequisite task numbers are smaller than the current task number; for task-level dependencies and unit-level prerequisites, see `tasks.md`).
>
> Unit baseline constraints: full-history configuration items (`StateHistory=0`/`TrienodeHistory=0`/`TransactionHistory=0`/`LogHistory=0`/`LogNoHistory=true`; `TxLookupLimit` is a deprecated derived field, and `HistoryMode` upstream default is already KeepAll, neither is overridden separately) apply only to XDC networks; the new branch raises `core.BlockChainVersion` to 10, and explicit rejection of legacy DB versions 7/9 applies only to XDC networks (non-XDC retains upstream automatic upgrade of lower versions) with no in-place migration; pathdb+snapshot is the new state stack for the main state trie; XDCx/lending auxiliary tries use the hash-scheme triedb over the separate `<datadir>/XDCx` side database with arbitrary historical roots (ADR-0014).

## Task U11-010

- Title: `feat(core,eth): wire pathdb/snapshot state store`
- Content: Wire v1.17.11 `triedb/pathdb` + `core/state` + snapshot, handle XDC state database open/close paths and tests; enable pathdb state/trie history indexing for XDC even outside archive mode (`EnableStateIndexing` mapped for XDC when `StateHistory=0`/`TrienodeHistory=0` full-history defaults are active, while non-XDC keeps geth's archive-gated behavior) so historical gap roots remain readable via `HistoricReader`/`HistoricNodeReader` for snap serving (U12-050), and add historical-root read/restart regressions; per decision 5.3.3 do not introduce the dev-upgrade `executed marker` (do not add `HasExecutedBlock`/marker rawdb key or archive eviction logic), and keep geth-native `HasBlockAndState` and snap/pivot/known-block/reorg re-execution paths for known/executed determination.
- Notes: Add regressions for snap sync receipt chain, pruned ancestor re-execution, and sidechain re-import.

## Task U11-020

- Title: `feat(core,eth): configure XDC full-history defaults and full sync`
- Content: `StateHistory=0`, `TrienodeHistory=0` (upstream `StateHistory` default 90,000, `TrienodeHistory` default -1=disabled, must be explicitly set to 0 in XDC config;
  - non-XDC keeps upstream defaults;
  - XDC enables pathdb state/trie history indexing via U11-010 so these full-history defaults are readable for historical gap-root serving), `TransactionHistory=0`, `LogHistory=0`, `LogNoHistory=true` (XDC log indexing opt-in, default unindexed scan), default full sync, effective only for XDC networks, with tests;
  - these defaults are written by U03-120's `applyXDCDefaults` with per-field precedence explicit CLI (`ctx.IsSet`) > explicit TOML (lightweight pointer shadow decoding presence) > XDC defaults > upstream defaults, and explicit TOML values must be preserved even if equal to upstream defaults (such as `LogNoHistory=false`, `StateHistory=90000`);
  - `SetEthConfig` first completes network/genesis selection before applying defaults, then performs CLI flag overrides, and `setTransactionHistory`'s `explicit` uses presence/`ctx.IsSet` determination rather than `!= ethconfig.Defaults.TransactionHistory`;
  - `ethconfig.Defaults` keeps upstream values and non-XDC does not apply XDC defaults;
  - `TxLookupLimit` is a deprecated placeholder derived from `TransactionHistory` (0=entire chain, not configured separately, preserving geth compatibility and included in presence);
  - `HistoryMode` upstream default is already KeepAll (not an XDC difference);
  - `core/history/historymode.go` defines XDC's own named prune points for built-in XDC networks (mainnet/Apothem/devnet;
  - add constants for XDC named modes `posteip1559`/`postcancun`/`postv2` before `KeepCustom` while keeping `KeepCustom` last, and reuse `postprague`/`postosaka` without mapping `postmerge`;
  - update `IsValid` (`m <= KeepCustom`), `String`/`MarshalText`/`UnmarshalText`/`HistoryModeNames`/`ChainHistoryNames`/error text, `Resolve`, and `staticPrunePoints` in sync;
  - map `posteip1559`→`EIP1559Block`, `postcancun`→`CancunBlock`, `postv2`→first V2 block `SwitchBlock+1`, `postprague`→`PragueBlock`, `postosaka`→`OsakaBlock`;
  - only non-nil and >0 forks get entries keyed by XDC mainnet/Apothem/devnet genesis hashes (mainnet: postv2 80370001, posteip1559 98800200, postcancun 98802000;
  - Apothem: postv2 56828701, posteip1559 71550000, postcancun 71551800, postprague 84333000;
  - devnet: postv2 2701, posteip1559 25000, postcancun 25000, postprague 50000, postosaka 1218600), Localnet is excluded (no fixed genesis hash and forks at 0;
  - named modes return unavailable, only `all`/custom), unset/0 forks return the existing unavailable error;
  - each point stores an explicit fixed `number:hash` constant whose canonical hash provenance is a one-time read from dev-upgrade canonical DB (`GetCanonicalHash`) on a synced dev-upgrade node/datadir, committed as U11-020 test vectors with network/block/source recorded (tests run offline and never query the network);
  - must not use ETH mainnet/Sepolia/Hoodi values;
  - `HistoryPolicy.Resolve`/`--history.chain` can resolve the XDC genesis hash and execute `prune-history`, covered by tests);
  - and assert non-XDC configs do not change upstream defaults.
- Notes: The default values and explicit-config priority implementation consume U03-120's `applyXDCDefaults`, must not guess whether TOML was explicitly configured by value comparison; add regressions that explicit TOML set to upstream default values still takes effect, and confirm non-XDC keeps upstream defaults; test XDC named-mode constants/names/parsing/`HistoryModeNames`/`ChainHistoryNames`/`Resolve`/`PrunePoint.String`/`ParsePrunePoint`, the committed offline number:hash vectors, and Localnet/non-XDC negative behavior.

## Task U11-030

- Title: `feat(core/rawdb,eth): reject legacy XDC datadir versions`
- Content: Raise the new branch's `core.BlockChainVersion` to 10 (avoiding collision with upstream v1.17.11 and xdc-geth-audit, both at 9); at the startup version check, gate by XDC network (determined by XDC chain config / XDC genesis hash, such as `XDCMainnetChainConfig`/`TestnetChainConfig`/`DevnetChainConfig` or `XDCMainnetGenesisHash` etc.): XDC networks explicitly reject DB version 7 (dev-upgrade) and 9 (upstream v1.17.11 and xdc-geth-audit), and change upstream "automatic upgrade write for lower versions" into rejection/error with migration/resync guidance; non-XDC configs keep upstream `eth/backend.go` lower-version automatic upgrade write logic. Add startup tests for XDC rejection (v7/v9) and non-XDC automatic upgrade (v9→10), plus version gate tests.
- Notes: Version rejection/migration guidance applies only to XDC networks; non-XDC path behavior matches upstream v1.17.11.

## Task U11-040

- Title: `feat(core): map XDCx/lending auxiliary tries to hash-scheme triedb`
- Content: Verify and close out the XDCx/lending trie compatibility adaptation delivered by U05-010/U05-020, landing its persistence layer on the hash-scheme `triedb.Database` (`PathDB == nil`, `HashDB` defaults) over the separate `<datadir>/XDCx` side database, retaining arbitrary historical roots, not on `triedb/pathdb` (ADR-0014);
  - do not add `trie/preimages.go` or duplicate geth `triedb/preimages.go` (dev-upgrade `trie/preimages.go` duplicates geth `triedb/preimages.go` and defines a name-conflicting concrete `preimageStore` struct, while geth `trie/secure_trie.go:30` already defines the `preimageStore` interface used by `StateTrie`);
  - verify both `XDCXTrie` adapters use `triedb.Database.Preimage`/`InsertPreimage`/`PreimageEnabled` with upstream `StateTrie` semantics (cache/preimages only when enabled, `GetKey` nil when disabled, `TryDelete` drops cached key, the cache uses `common.Hash(hk)` keys, `GetKey` uses `common.BytesToHash(shaKey)`, and `Commit` passes the cache to `InsertPreimage` directly (dev-upgrade's `map[string][]byte` conversion, if kept, is adapter-side only), `WritePreimages`/`Close` flushes and restart reopens persistent preimages;
  - no `secure-key-` records when disabled);
  - resolved preimage settings per U16-070: `--cache-preimages`/`--cache.preimages` are equivalent, XDC node defaults to false while `MakeChain`/read-only paths keep dev-upgrade default true and archive/NoPruning forces true, and add tests for `Preimage`/`InsertPreimage` persistence under the new hash-scheme `triedb` over the XDCx side database (XDCx/lending are never pathdb-backed), flush error propagation (`writeBlockWithState` records trie/trading/lending flush errors), and historical reads;
  - switch `core/state`'s origin change sets to upstream `triedb.StateSet` (do not port `trie/triestate`), commit XDCx/lending trie via `triedb.Update(root, types.EmptyRootHash, 0, trienode.NewWithNodeSet(nodes), nil)` on the hash-scheme `triedb.Database` (hashdb ignores `states` and needs no pathdb parent layer/StateSet;
  - do not retain old `UpdateDb`/`triestate` dependencies);
  - verify arbitrary historical roots remain readable after reopen and after main-state pathdb layer capping/pruning, and that trading/lending use separate hash-scheme `triedb.Database` wrappers over the shared side database rather than the main chain `triedb`;
  - this commit does not introduce the orderbook/lending-book extension iteration API for the first time.
- Notes: `XDCx/tradingstate` and `XDCxlending/lendingstate` tests cover enabled/disabled `GetKey` before/after `Commit` and after database reopen, `TryDelete` cache removal, wrapped/error paths from flush, and root consistency; constructor-level preimage config is covered here, while CLI `--cache-preimages`/`--cache.preimages` wiring, node-default-false vs `MakeChain`/read-only-default-true and archive-forced-true behavior belong to U08-110/U08-120/U16-070; assert no `trie/preimages.go` and no `trie/triestate`/`UpdateDb` dependency remain, while geth's `trie/secure_trie.go` `preimageStore` interface remains; assert both auxiliary tries use the hash-scheme `triedb.Database` over `<datadir>/XDCx` (`PathDB == nil`, no pathdb backend) and historical roots stay readable across reopen and main-state layer capping.

## Task U11-050

- Title: `test(core): add XDC state-root and history replay vectors`
- Content: XDC state root, full-history replay, and XDCx/lending trie root vector tests, including ADR-0013 historical ranges Apothem `[61,290,000, 71,550,000)`, Mainnet `[76,321,000, 98,800,200)`, Devnet `[0, 25,000)` and U03-110 rule activation boundaries.
- Notes: Vectors come from fixed blocks/roots in dev-upgrade.

## Task U11-060

- Title: `fix(core,core/rawdb): port startup canonical cleanup and state-memory hardening`
- Content: Port `73c4f71753`: on startup clean canonical mappings above head (XDC-21/27/28);
  - do not port `ac2f09f169`'s legacy hash-scheme state memory/CLI cache default tuning (keep geth v1.17.11's `state.TriesInMemory=128`, `pathdb.maxDiffLayers=128`, and upstream cache flag/ethconfig defaults;
  - XDC does not set a 1024-layer memory special case;
  - does not affect U11-020's `StateHistory=0` and other full-history defaults);
  - per decision 5.3.3 do not port the executed marker;
  - implement `e125d839d5`'s imported batch determination on the new stack with geth-native known-block/state-presence semantics: `HasBlockAndState` is the geth-native block-present plus state-root-available check (not an executed-marker oracle), reusing geth's snap/pivot/known-block/reorg re-execution paths without depending on `HasExecutedBlock`;
  - add geth-native regressions for empty root/shared root/body-only/resync-after-execution and record their outcomes as expected geth-native `HasBlockAndState`/known-block behavior rather than executed-equivalence failures;
  - port `421743b190` (#2604) `core/rawdb.DeleteDanglingHashes` returning iterator errors before `batch.Write` (add `TestDeleteDanglingHashesIteratorError`/`TestDeleteDanglingHashesCleanWalk`) and `df7a47c08d` (#3221, Refs #3123) `common/range.go` endpoint overflow checks, `SetLast` upper-bound rejection, and `core/rawdb/table.go`/`ethdb` unbounded `DeleteRange` table namespace upper bound `tableUpperBound` and batch replay boundary;
  - per §5.3.6/ADR-0011 add TD only as a wire-compatibility cache: `core/blockchain.go`'s `GetTd`/`GetTdByHash`, best-effort TD writes in genesis commit/`writeBlockWithState` block batch/`HeaderChain.WriteHeaders` (including known headers, skip when starting parent TD is missing)/`InsertReceiptChain` `writeLive`, and `NewBlockChain` background `xdcTDBackfill` only on XDC (O(1) memory, batched writes, resumable progress, canonical gap 10ms→1min exponential backoff, interruptible on stop, reruns on reorg;
  - when anchor TD is missing fall back to reseeding genesis or waiting to retry, no nil panic, r19 `6480bc9a8`/work #2394 #2351), non-XDC keeps upstream no-TD behavior;
  - TD is never used for fork choice/RPC/ethstats;
  - XDC head selection is a TD-free committed-branch preference plus block-number rule applied at `writeBlockAndSetHead`/`writeKnownBlock` and the pruned-segment rebuild helpers (`committedBranchBeatsHead`/`prunedSegmentCanTakeHead` from XDC-08, ported by U10-080;
  - adopt a block extending the committed block over a head off it, otherwise adopt iff block number > head number, equal/lower keeps head;
  - `writeBlockWithState` signature unchanged, write block/state/TD first then return `SideStatTy` without head move on loss;
  - `SetCanonical`/`InsertBlockWithoutSetHead` unchanged;
  - minimal known-block `error` signature without dev-upgrade stored-block/promoted/cache/checkpoint semantics);
  - adapt `73c4f71753`'s canonical sweep/restore to the geth `WriteHeaders`+`Reorg` model (rawdb swept hash/bound records, add `sweptTo`, startup sweep generic for writable chains, exact restore point matching by swept records and restore via existing canonical/Reorg paths, errors classified with the local-condition classifier ported in U06-055, do not restore single-header `WriteHeader`/TD head selection entry;
  - TD absence never blocks restore and is left to backfill;
  - TD is a wire-only derived cache removed next major version per ADR-0011).
  - Adopted xdc-geth-audit `928ec1057`.
- Notes: Cleanup must not damage valid head/rollback data; do not port `ac2f09f169`'s `TriesInMemory=1024` and old cache flag defaults (3072/17/5/34); `state.TriesInMemory`/pathdb `maxDiffLayers` and upstream cache defaults keep 128/upstream values, with no XDC memory-layer special case; execution-state determination must not switch to the legacy marker; legacy DB v7/v9 are still rejected; XDC TD backfill must not block startup and must be interruptible/resumable, non-XDC does not write TD and does not start backfill; HeaderChain/73c4 adaptation follows §5.3.6/ADR-0011, do not restore single-header `WriteHeader`/TD head selection, TD absence must not block restore/import, and restore ancestor local-condition errors must not drop peers; add block-number head-rule regressions (V1/V2 same-height sibling/lower branch keep head, higher block on sibling branch reorgs/adopts, non-XDC unchanged).

## Pre-start dev-upgrade basis commits

Commits from the complete dev-upgrade history that `dev-upgrade-ledger.md` classifies under this unit's tasks (`A:U11-xxx`) but that are not cited in a task section above. These are ledger candidate anchors only: pre-start rows are rubric-derived and not individually reviewed; the code and tests ported by the tasks, not this list, are the source of truth (per-commit mapping in the ledger):

- `U11-010`: `6450d5bbb921511cdf5775359fce7e7bc06df481`, `7d5a03a46ee17f595e3bd8b0b3f77d027ee7f52e`, `a75fa97f56013769289a56607dee78d85546e8a1`, `8750881da29224f29115ef1f7f6daa927f16154a`, `655f975bbb13c8767dce7a4dc5cbc08b2ef37b99`, `f272ce112335f568d4ee632b9fbd02b343dca006`, `4c5d1bd95e8ad10dc63ba7dd8daec1c7d667f40e`, `ea459d68a36ef261bea2576d7f6397e9afcd639c`, `c4a98d2ddb0230c68b46c47add798f90a9b7efef`, `5b071d1b0df06aa03aed149dc4ab5f38eaef700a`, `b94b29b8d0764c98b8c3cebba59892d3614dff71`, `7198179c2a5f4a01ef950eb1195d12c18a500478`, `ff7bcf8d159674ccddc25661a8cf6d7b54d0ab79`, `693190e5b95a9c5914268199c02ad67e0e11ab9e`, `4178a9756078ee80b9625d02cb1c84db09b8099c`, `06b280aa0db3d1aa76abfbfba3c61592c8c7fb8b`, `8edb76f08d2cc65587d0de79556ca9ec531da550`, `0114ecabd06e4cdadf8a084f5932635d0b631166`, `bbe08ac6e6da32408e15d738cd34b43ca8e9a505`, `349f71db7baf6544bb5fadfccf5f37520d4cd948`, `02158d06d9ec9d019385bef19a2c4fe70d58c6f4`, `cca2a7d213e26e8bf92b48c9e7c8b3d28bf988ae`, `a1e6ae4152be490ffdba695a4b348286e7889cad`, `22b1e3a2b536a3fd451483dc24ee19c0244e317a`, `2ee661d950e04659e18cd1e7c4b6cbc3be18cb6f`, `1b13b3a305f5ef4f4feb4c679db085aa5d6ffccc`, `56e1251a947670bacea19fd27536241bade20c81`
- `U11-030`: `70755237e7f85ce1106b35bd356f232a30755d82`, `bc5794cdf57d178806938b7c396e631e5eb292ef`, `e3efe5e0bbaff013f49af1fe900d60f25cd096ad`, `d8fb27b9879eb5d2abeb93538aa9cc04b2310b83`
- `U11-040`: `677f9231259b6187d5fecdb17fcf1e2f670f4a60`, `9cf795c908a703c9c4ec8ab70b470757fac7df64`, `6d4670a4ec56383b35779bfc3e884c8dbe070228`, `28a4f25166728531570650cf3b9e28c1cc722e8e`, `6c5c8c13debfa829e7425f25b5e39fa0105353db`, `3fed9ebeb8e50a002d9ac9318be9510245f9901d`, `cb888541c5c3aae0a0fa24aeff04e5573248c5ac`, `3fd025e8149479e04ae2f4ae1ec8c81b9254414d`
- `U11-060`: `3d194d4303851a5dd6105a1db8c1c5eabb05c0c0`, `07328dcec4aa90f7812fdd5fc5596fed1247867f`, `aca2149f1269fc2dfbe3505eb68db7223356473a`, `d52bfaa5ca2924c168badbf1ced955adf54b509f`, `a9b9f53701590a851e1fd8926d3c7d854a0f5565`, `a294c2080dd2e90c2d362b101fde44c908ff8b4f`
