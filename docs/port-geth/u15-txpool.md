# txpool, miner/txpool hardening, and fetcher

> Governing plan: [docs/port-geth/plan.md](plan.md) (the single normative source). This file records only the task checklist for this unit (tasks, titles, contents, notes); if there is a conflict with the plan, the plan prevails. Global tasks are implemented in `U01→U16` numerical order, and tasks within a unit are also implemented in increasing task-number order (all prerequisite task numbers are smaller than the current task number; for task-level dependencies and unit-level prerequisites, see `tasks.md`).
>
> Unit floor constraints: Gas2500x floor sweep/tracker hold-back/miner minTip/exemption scope/RPC limits/block-number semantics follow the dev-upgrade commit chain, and must not copy xdc-geth-audit's ungated behaviour (`KnownSpecialCall`, parent-semantics `CalcBaseFee`, and keeping geth v1.17.11 upstream defaults `DefaultMaxPrice=500 gwei`/`RPCTxFeeCap=1`/`PriceLimit=1` active on XDC networks instead of raising them; those values stay as non-XDC upstream defaults, while XDC uses 25,000 gwei/50/0); special tx exemption is `IsSpecialTransaction()` for any transaction sent to `BlockSignersBinary`/`RandomizeSMCBinary`; special tx defaults and exemptions follow dev-upgrade with clear A/B/C triage; all XDC floor/tip/tracker/miner/GPO changes are gated by `IsXDC()`, and non-XDC preserves the upstream path (see §5.4.9).
>
> Gas2500x basis commits (dev-upgrade ancestors; behavior and test criteria in decision 5.4.2):
>
> - `68695806b5` (#2532) sweep underpriced on gas tier forks
> - `06582401a2` (#2541) local tracker floor consistency
> - `aad30815a9` (#2684), `1be8912e53` (#2685) tip ceiling
> - `e8dfa610b9` (#2230) miner pending min tip
> - `d78d79add0` (#1879), `1dd09427ed` (#1880), `1a9935625f` (#1878)
> - `c81009c925` (#3060) EVM-routed special tx gas checks

## Task U15-010

- Title: `feat(core/txpool): port special transaction fast lane, far-future nonce queue and validation`
- Content: `promoteSpecialTx`, special transaction classification/validation/zero-price exemptions, and tests;
  - adapt `legacypool` `pendingBaseFee` to `CalcBaseFeeForBlockNumber(pool.chainconfig, nextNumber)` (reset head+1, not `CalcBaseFee(..., reset.newHead)`) per U03-080 caller matrix and add a next-block base-fee regression;
  - evolve the `SubPool`/`LegacyPool` interfaces per v1.17.11 `core/txpool/subpool.go` (`FilterType`, `GetRLP`, `GetMetadata`, two-value `Pending(filter) (map[...][]*LazyTransaction, int)`, error-free `SetGasTip`, `TxMetadata`, and `Clear`;
  - adopt geth v1.17.11's `PendingFilter`/`TxMetadata` unchanged (geth's `PendingFilter` already contains dev-upgrade's `MinTip`/`BaseFee`/`GasLimitCap` alongside `BlobFee *uint256.Int`, `BlobTxs bool`, `PartialCells bool`, `BlobVersion byte`, and its `TxMetadata` is `{Type, Size, SizeWithoutBlob}`;
  - the blob-only fields are retained for the non-XDC `BlobPool`/ETH72 paths);
  - XDC has no blob transactions and never consumes blob-only fields—it rejects type 3 with `ErrTxTypeNotSupported` and leaves the blob fields unused—while non-XDC `BlobPool`/`blobpool` cache, `eth/sync.go`, `eth/api_backend.go`, `eth/catalyst/simulated_beacon.go` and related callers remain adapted) while retaining dev-upgrade's signer gate methods `SetSigner(f func(common.Address) bool)`/`IsSigner(addr common.Address) bool` on `SubPool` and `TxPool` (with no-op/false implementations on non-XDC `BlobPool`), evolve the `txpool.TxPool` coordinator facade to the geth v1.17.11 shared signatures/methods (`SetGasTip(tip)` error-free, two-value `Pending(filter) (map[...][]*LazyTransaction, int)`, `FilterType(kind)`, `GetMetadata(hash) *TxMetadata`, `Clear()`) while retaining XDC additions (`SetSigner`/`IsSigner`, `MinGasPrice()` and related helpers), and adapt all retained geth v1.17.11 baseline callers (geth baseline line anchors, not dev-upgrade line anchors: `eth/handler.go:244` `FilterType`, `eth/protocols/eth/broadcast.go:122` `GetMetadata`, `eth/api_backend.go:384`, `eth/sync.go:28`, `eth/catalyst/simulated_beacon.go:380,394`, `eth/api_debug.go:546`, `eth/api_miner.go:49`;
  - while preserving U16-030's `miner_start` `SetGasTip` error-propagation requirement—XDC validation/errors live in U10-090 `Miner.SetGasTip`/`worker.setGasTip`, not in void `TxPool.SetGasTip`, and `miner_start` must check `Miner.SetGasTip` before calling void `TxPool.SetGasTip`) and tests/mocks;
  - extend the `eth/backend.go` combination to preserve both non-XDC `blobpool` and XDC `legacypool` (do not delete the upstream blobpool path;
  - use ADR-0013/U03-110 mapping: XDC rejects type 3 blob transactions with `ErrTxTypeNotSupported`, accepts only `LegacyTxType` before EIP1559, types 1/2 from EIP1559 and type 4 from Prague, while non-XDC keeps geth blobpool/blob support), and add non-XDC blob/legacy combination, XDC filtering and fork-boundary transaction-type admission regressions, including assertions that blob-only `PendingFilter`/`TxMetadata` fields are exercised only by non-XDC `BlobPool`/ETH72 paths and XDC rejects type 3 without consuming them;
  - keep/implement `TxPool.Clear()` (`Sync()` then each subpool's `Clear()`) with `LegacyPool.Clear()`/`BlobPool.Clear()`, and retain the `eth/api_debug.go:546` (`DebugAPI.ClearTxpool`) and `eth/catalyst/simulated_beacon.go:373` (`SimulatedBeacon.Rollback`) `TxPool().Clear()` callers with compile/regression checks;
  - `LegacyPool` implements the signer gate (`isSigner` + `SetSigner`/`IsSigner`) and its special-transaction fast lane checks `tx.IsSpecialTransaction() && pool.IsSigner(from)`;
  - add signer/non-signer fast-lane and syncing-admission regressions;
  - in `eth/backend.go`, wire `admit, _ := signerChecks(...)` from U10-110 into `eth.txPool.SetSigner(admit)` after the pool combination (U10-110 keeps `signerStatus`/local signing gating and the helper), with syncing-state authorised special-transaction admission regressions;
  - port `8d66d2dd9b` (#3072): legacypool enqueues far-future nonce transactions far beyond pending nonce instead of rejecting them (removing the XDC-only `PendingNonce` 10-nonce window check), with `promoteSpecialTx` returning replaced=true only when an actual replacement occurs and marking the account dirty so queue successors promote immediately;
  - add regressions such as `TestFutureNonceQueued`/`TestOutOfOrderDeliveryPromotesAll`.
- Notes: Reuse the XDC txpool error variables defined by U13-090 (`txpool.ErrZeroGasPrice`, `txpool.ErrUnderMinGasPrice`, `txpool.ErrMinDeploySMC`) without redefining them;
  - far-future nonces are still bounded by AccountQueue/GlobalQueue limits;
  - the `txpool.TxPool` coordinator must expose the geth shared signatures (`SetGasTip` void, two-value `Pending`, `FilterType`, `GetMetadata`, `Clear`) while keeping XDC signer/min-gas-tip extensions, and all retained geth callers listed in Content (including `eth/api_miner.go` with `miner_start` `SetGasTip` error propagation per U16-030) must compile and be regression-tested;
  - `TxPool.SetGasTip` stays void and does not validate;
  - XDC nil/negative/>`maxGasTip` validation belongs to U10-090 `Miner.SetGasTip`/`worker.setGasTip`, and `miner_start` must check that first before calling void `TxPool.SetGasTip`;
  - XDC has no blob transaction type, so `PendingFilter` blob fields (`BlobFee`/`BlobTxs`/`PartialCells`/`BlobVersion`) and `TxMetadata.SizeWithoutBlob` exist only for retained non-XDC `BlobPool`/ETH72 compatibility;
  - XDC rejects type 3 with `ErrTxTypeNotSupported` and ignores blob-only fields;
  - legacy-only pre-EIP1559, type 1/2 from EIP1559 and type 4 from Prague follow ADR-0013/U03-110, while non-XDC keeps geth blobpool and type admission;
  - retain the signer gate methods on `SubPool`/`TxPool`/`LegacyPool` with no-op/false implementations for non-XDC `BlobPool`, add `Clear()` to `SubPool`/`TxPool` and keep `LegacyPool`/`BlobPool` implementations plus `eth/api_debug.go` and `eth/catalyst/simulated_beacon.go` callers compiling, adapt dev-upgrade test subpool doubles (`failingSubPool`, `testSubPool`, `blockingResetPool`) with `SetSigner`/`IsSigner` and `Clear`, install `admit` from U10-110 `signerChecks` via `eth.txPool.SetSigner(admit)` in `eth/backend.go`, and verify authorized special transactions can enter the fast lane even while a node is syncing;
  - U10-110 owns `signerChecks`/`signerStatusFor` and the local signing/staking gate.
  - The F-2026-19459 producer-side empty-route re-inclusion guard (underlying work `74cf39655`, uplifted in xdc-geth-audit `4bf670468`, triage B:XGA) is not adopted: `miner/worker.go` and legacypool must not skip or drop empty-route txs (0x91-0x94) merely because the same hash is already included, matching canonical dev-upgrade behavior.

## Task U15-020

- Title: `feat(core/txpool): port TRC21 balance and fee-capacity admission checks`
- Content: TRC21 balance/fee-capacity validation and tests; wire in `core/txpool/legacypool/legacypool.go`'s `ValidateXDCZApplyTransaction` call site (dev-upgrade `:650-658`) (minFee slot)/`ValidateXDCXApplyTransaction` (balance slot, token decimal) validation (gated by `IsXDCZApplyTransaction`/`IsXDCXApplyTransaction`, using a state copy; the function bodies come from U09-050, add invalid slot/decimal rejection cases); port XDC-06 (`d29559aec0`, partially): the TRC21 sponsor's fee capacity pays only gas, and the transaction value must be covered by the sender's own balance — txpool admission validates that the sender's balance covers value, and the legacypool list filter evicts sponsored transactions whose sender balance has fallen below value; add miner failed-transaction GasPool snapshot/restore regressions (`core/txpool/legacypool/list.go`, `list_test.go`, `legacypool_test.go`, `miner/worker_test.go`); `core/txpool/validation_mingasprice_test.go` regressions (signing-tx stale-nonce handling lives in `core/state_processor.go` per U09-060, `cbe108bcb`).
- Notes: Do not mistakenly use issuer fee capacity for transaction value or leave insufficient-balance sponsored transactions in the pool to retry repeatedly.

## Task U15-030

- Title: `feat(core/txpool): port Gas2500x floor and underpriced sweep`
- Content: `raisedGasPriceFloor`→`sweepUnderpriced`, `TxPool.MinGasPrice()`, next-block floor, and tests.
- Notes: None.

## Task U15-040

- Title: `feat(core/txpool): port local tracker floor hold-back and journal replacement rules`
- Content: `TxTracker.recheck` below-floor hold-back/`numBelowFloor`, TrackAll replacement, journal rotation/load, and tests; `core/txpool/locals/tx_tracker.go`, `core/txpool/locals/errors.go`, `core/txpool/locals/tx_tracker_test.go`, `core/txpool/locals/errors_test.go`.
- Notes: None.

## Task U15-050

- Title: `feat(core/txpool): port Gas2500x tip ceiling and zero-tip admission`
- Content: The XDC branch (`IsXDC()`) enables `defaultMaxTip=50,000 gwei` and `PriceLimit=0` (the shared `legacypool.DefaultConfig.PriceLimit` remains upstream 1; non-XDC does not enable this ceiling; XDC network defaults are written by U03-120's `applyXDCDefaults`), change `legacypool.Config.sanitize` to accept the XDC decision (e.g. `sanitize(isXDC bool)` or `sanitizeFor(cfg *params.ChainConfig)`), called from `legacypool.New(config, chain)` using `chain.Config().IsXDC()`; allow and preserve `PriceLimit=0` under XDC (non-XDC keeps upstream `<1` fallback-to-1 validation); `sanitize`/`Init` clamp only the XDC configured initial `PriceLimit`/`gasTip` (including `--txpool-pricelimit`) to the `defaultMaxTip` ceiling, while void `TxPool.SetGasTip`/`LegacyPool.SetGasTip` do not validate and never clamp (they apply only values already validated by `Miner.SetGasTip`/`worker.setGasTip` and must not silently accept over-ceiling tips); add regressions that XDC `PriceLimit` stays 0, non-XDC `PriceLimit<1` resets to 1 after `legacypool.New`, XDC `Init`/`--txpool-pricelimit` over-ceiling clamps, and direct `TxPool.SetGasTip`/`LegacyPool.SetGasTip` do not clamp over-ceiling values (upper-layer Miner rejects them), and zero-tip/`GasTipCapIntCmp` semantics and tests. Add a `legacypool.New` XDC/non-XDC sanitize regression for PriceLimit; adapt `pendingBaseFee` to next-block `CalcBaseFeeForBlockNumber` on XDC with a tier/EIP-1559 boundary regression.
- Notes: `Config.sanitize` needs the `chain.Config().IsXDC()` decision from `New(config, chain)`; do not remove the non-XDC `<1 → 1` validation or rely on post-sanitize restoration; test XDC `PriceLimit=0` preservation and non-XDC fallback after `legacypool.New`.

## Task U15-060

- Title: `feat(core/txpool,core): port EVM-routed special transaction gas checks`
- Content: Special tx intrinsic/calldata floor checks (skip only for `TIPSigning` sign route), empty authorization list set-code rejection, and tests.
- Notes: None.

## Task U15-070

- Title: `feat(core/txpool): port order pool, journal and tx list`
- Content: Order pool/journal/tx list and tests (`core/txpool/legacypool/{order_pool,order_tx_journal,order_tx_list,journal_shared}.go`, including `OrderTxPreEvent` in `core/events.go`).
- Notes: Extend the minimal `core/txpool/legacypool/order_pool.go` created by U13-090; keep its `legacypool.ErrPendingNonceTooLow` definition unchanged and fill in the rest of the dev-upgrade file.

## Task U15-080

- Title: `feat(core/txpool): port lending pool, journal and tx list`
- Content: Lending pool/journal/tx list and tests (including `LendingTxPreEvent` in `core/events.go`).
- Notes: None.

## Task U15-090

- Title: `feat(core/txpool,eth): port pooled metadata and version-family transaction broadcasts`
- Content: `XDC172` pooled announcement metadata, Order/Lending extended broadcasts, legacy packet compatibility, and tests.
- Notes: Use `TxMetadata` (`Type`/`Size`/`SizeWithoutBlob`) from U15-010; XDC has no blob transactions so blob-only fields are not populated for XDC announcements, while non-XDC ETH72 pooled metadata retains geth blob fields.

## Task U15-100

- Title: `fix(core/txpool): port admission, queue and event hardening`
- Content: Port `5ac7291d97`, `953b669cd2`, `bd355d7b3f`, `e6a6a56714`, `d8284d18cb`, `664c35ec38`, `0e2568efdc`, `b9b97f6b3e`, `c254b08443`, `43b005c479`: future-queue overflow admission rejection, batch admission processes in ascending nonce order within each sender (preserving input order for equal nonces) and uses `batch.go`'s `batchOrder`/`batchResults` to account for transactions removed by trim/global eviction after insertion in this batch (including replacement predecessors, removing projection-only helpers), `trimFutureQueue` clears only gapped entries and protects replacements, add `batch_test.go`/`queue_admission_test.go`/`legacypool_test.go` targeted and randomized differential/eviction-ledger regressions, uint256 overflow panic fix, overflow tx value rejection, unreserve idempotency, resubmit known local tx, Osaka gas-cap discard pool head determination, special tx event delivery outside lock, pending special tx limit fix; port C-051 (`c63780328`): `requeueDemoted` synchronously removes orphan entries from `pool.all` and the price heap when `enqueueTx` rejects (`priced.Removed(1)`), with added special-tx same-nonce contention regressions.
- Notes: Batch admission results are governed by `errs` accounting (nil means the transaction is still in the pool at batch end; eviction during promotion still returns nil); do not restore projection/post-hoc withdrawal mechanisms; stay consistent with Gas2500x/special tx defaults and exemptions, without breaking pool reset/known tx lifecycle.

## Task U15-110

- Title: `feat(eth/fetcher,core,eth): port block fetcher, PrepareBlock precomputation and parking`
- Content: Full baseline port of `eth/fetcher/block_fetcher.go` (deleted in geth): `NewBlockFetcher`, header/body download and validation, broadcasting, peer drop, announce/reservation/backoff/timeout, `Notify`/`Enqueue`/`Start`/`Stop`, and tests;
  - wire construction where the block-fetcher manager is built in `eth/handler.go` (`:285`), `Notify`/`Enqueue` in `eth/handler_eth.go` (dev-upgrade `:151,161`, loop block `:148-163`), start/stop in `eth/sync.go` (dev-upgrade `:176,179`, function block `:174-182`);
  - port dev-upgrade's `PrepareBlock` block precomputation mechanism: `core/blockchain.go`'s `PrepareBlock`/`getResultBlock` (only `PrepareBlock` passes true to `publishResult`, avoiding the insertion path handing results to a second insertion), `resultProcess`/`calculatingBlock`/`downloadingBlock` (`downloadingBlockLimit = 2*prunedAncestorsImportChunk`), `eth/handler.go`'s `prepare` callback (snapSync gating) and `newFetcherProposedBlockHandler` (snapSync/executed-state gating and nil protection, definition at `:327`), plus #3117 (`b352089e6a`) cache retirement semantics: `CalculatedBlock.done` flag, pointer-identity-based `common/lru.RemoveIf` (`common/lru` lacks this method upstream so it must be added with the port), publish successful results before retirement;
  - add `core/blockchain_getresultblock_head_event_test.go`, `core/blockchain_knownblock_fastpath_test.go`, `core/blockchain_downloadingblock_test.go` regressions (covering re-proposal of failed computed blocks not silently skipped, concurrent new entries not deleted by old computations, result publication handshake);
  - port related fixes: `a825fa27e2` (#2701, `CalculatedBlock.stop` changed to `atomic.Bool` with stop-polling regression), `5679508532` (#2574, prepared block cache keyed by `HashNoValidator()`, re-stamping by block when reusing results on insertion), and `1d7ebe2047` (#2782, `core/chain_makers.go`'s `GenerateChain` checks `Engine.Finalize` returned errors, adding `chain_makers_test.go`);
  - parking/announce/reservation/backoff and parked tests, wiring U10-110's `signerGateFor`/`canSign`/`SetSignHook`/`SetAppendM2HeaderHook` into parked gating and downloaded block acceptance paths, ensuring no parked entries are built while local signer state is unknown during sync and first checkpoint recovery after sync;
  - add tests for no parking in sync state, no parking when unauthorized/no etherbase, and normal parking with authorized signer in steady state.
  - Also cover `2845dd9d9b` (do not sign unimported/non-canonical blocks;
  - parked signature gates and tests) and `47486da20e` (idempotent fetcher Stop and tester cleanup).
- Notes: Parking gating must not inversely affect txpool admission of candidate special transactions during sync; `PrepareBlock` is a dev-upgrade-only mechanism (upstream v1.17.11 has no `PrepareBlock`/`resultProcess`/`calculatingBlock`/`block_fetcher` and `common/lru` has no `RemoveIf`), and must be implemented per #3117 semantics rather than as a degraded cache; `PrepareBlock` reaches the engine through the U06-105 bridge and explicitly passes `fullVerify=false`; both `fetcher`'s `prepare` callback and `newFetcherProposedBlockHandler` gating must be retained; future-timestamp NewBlock handler C-063 bounds/early-exit/validation ordering is handled by U14-090 and is not reimplemented here.

## Task U15-120

- Title: `fix(miner,eth/fetcher): port parked signatures, future-block and miner liveness fixes`
- Content: Port `4001230017`, `6a45531a15`, `81c64bdc8b`, `36d14ba3fd`, `1b89654663`, `8556473e69`, `70a3e886cc`: parked signatures bound/gate/keep, bounded waiting for future-timestamped blocks, miner timer handshake deadlock, same-parent re-propose on timeout, round channel/waiting and mine period reset timing fixes; check that new head state is opened before `pool.mu` and the pool reset/txFeed ordering (scan inspection surface regression). Adopted xdc-geth-audit `87a6715b5`: cancel delayed future-block handling when the handler exits (`quitSync` select).
- Notes: Align with U10-110/U15-110 signer gate/parked tests; timeout-round re-proposal must interoperate with U06-150's `0a50eb3e45` proposed-block gate (do not duplicate or modify `consensus/proposed_block.go` here; add miner+engine integration regressions only); fully reproducing timeout re-proposal is a required regression gate.

## Task U15-130

- Title: `feat(eth/fetcher): port XDC block completion and announce cap behavior`
- Content: completing/announce cap/announce suite-related logic and regressions; explicitly cover XDC-32 (`23fe712995`): each peer's announce slot/counter is released only once (not repeatedly decremented on fetch expiry/known header/forgetHash), completing body requests for unqueued blocks expire and are cleaned up after `fetchTimeout`, while queued blocks are retained for import, adding `eth/fetcher/block_fetcher_announce_cap_test.go` and `block_fetcher_completing_test.go`; explicitly cover `5ae8f5e6f1` (#3227, close #3222): retain delivery allowance DOS rejection, but only when the refused delivery matches the current active completing request (`attempt`), reschedule the announcement with a new arrival time (`scheduleAnnounce`/`retryAnnounce`, `fetchTimer`, `maxAnnounceRetries=3`), bounded by the announce cap and retry limit, and retain incomplete body requests for refused broadcasts, adding `eth/fetcher/block_fetcher_allowance_retry_test.go` regressions; eth/fetcher XDC skip-refused-batch-sleep adaptation.
- Notes: Announce counts must not become negative or wrongly release origins due to expiry paths; retries after delivery allowance rejection must not bypass the per-peer announce cap or retry cap, nor mistakenly clear/corrupt incomplete body requests.

## Task U15-140

- Title: `fix(core/txpool,miner,core): apply dev-upgrade txpool audit and scan triage hardening`
- Content: A/B/C items and tests for special tx slot cap/signer, non-zero-cost sign tx, stale nonce, self-sealed/future/malformed sign tx, `0x91–0x94` routing/nonce, 5151 receiver disable, fee owner, TRC21 scoped reset, pool reset ordering/locks, denylist, etc.; explicitly cover XDC-31 (`89203006a7`): `runReorg` announces only transactions still in `pool.all` (transactions removed by truncatePending/Osaka cap discard/gas sweep etc. must not be announced, preventing peers from recording the hash and never forwarding re-submissions); explicitly cover XDC-36 (`3bc138b020`): `reset` returns whether head moved to the requested head, and on aborted reset such as missing/unopenable state skips head post-processing and queued event pruning, but still completes promote according to the head/state where the pool actually stays; retain/port related `legacypool_test.go` regressions (including replacement announcement retention); special tx submitted before price heap, demote/promote restricted by new block senders, expired signing-tx replacement not lowering pending nonce, miner denylist aligned with state_processor, special tx extraction order and local tracker fallback. Adopted xdc-geth-audit `4426cbc46`: new-xdc-only txpool admission hardening rejecting a special/signing transaction whose `Value()`, `GasFeeCap()` or `GasTipCap()` is non-zero (`ErrSpecialTxNonZeroCost`); admission-only, block validity and execution stay dev-upgrade (historical non-zero-cost special transactions in blocks remain valid and are charged per the existing fee rules); `promoteSpecialTx` only keeps `list.totalcost` in step when inserting or replacing, so import cannot underflow. `debef19d4`'s signing-tx sender/nonce pre-finalise guard is implemented in U09-060 (`core/state_processor.go`); cover the worker/txpool-side regression here.
- Notes: Pool event cleanup must be consistent with whether reset actually moved head.

## Pre-start dev-upgrade basis commits

Commits from the complete dev-upgrade history that `dev-upgrade-ledger.md` classifies under this unit's tasks (`A:U15-xxx`) but that are not cited in a task section above. These are ledger candidate anchors only: pre-start rows are rubric-derived and not individually reviewed; the code and tests ported by the tasks, not this list, are the source of truth (per-commit mapping in the ledger):

- `U15-010`: `aad30815a94a1b0dff931d8de0181877b7be5c96`, `b3d354a897625fe4e21e78aa495b9eea611fc566`, `1886219894078a139b7c35eb8a0cf69b0f2249b6`, `292c0506c0378ac895d173b539018261a41b7c51`, `835579e3041c9cef2ed76e3380fa77a3fe634467`, `d78d79add00851ec88de6f056fb0a1296c2bc6b2`, `1dd09427eda0fcf2a10dea71cf87a9490825f036`, `e974d96977f13742c28f9eb69e8d539bf36e4551`, `f2f20444705bdaf38ee7c3e658e39548e19104d2`, `8b2e8d9b3a221156f77cf3898307c493ad2d2aba`, `edce9ccb27a82996ab4c9a3eb6d0bd8e57b403ad`, `3ac908be8d9285a6a59fc08cc9ac19cd3272a3e7`, `51113642152515af972a27489e0dbdabbc0157a8`, `de7c60ed4905a1f3b2bbfec1abd85f69f839492c`, `3268d372a00f5b6b3d16b3f3c812e0e8980797d2`, `01a3ec9a47a5318d01f967a52c031e7ddadd1d4a`, `1175d8e1b177079d939718b0d3d3ebf6217e8f6e`, `07b4be1284b9a4b07b99b0bfe37964cd895a97c4`, `89d931299f5e5f83753f3c8034109421bcf1f338`, `8b71594e11706bfef89ea2c7c9dbf46c5b3800ce`, `a88d49b1a80b0d20d8ff1dfdefd1eb519b1f5bfc`
- `U15-020`: `1be8912e53050790d47ac0f2d29ea80b69f72af4`, `68695806b5dac032969f33633d29f58fc0f5d75e`, `939225bd87378f57dcc9fa95d68621da45fcf82a`, `426d4a7a9f1357b5daaf01b786c5de64946cbcc7`, `b60396a233a10009aa2b0c0086ee36617be95558`
- `U15-040`: `06582401a2c880d771f9fc7da756589784fee1c7`, `176b51f1f82039b8340fbbfc39febfefa2860739`, `53e39d77acd5d18e7b27ad887f9867f074b634e8`
- `U15-060`: `c81009c92508e344a7b1781363437880db0cca05`
- `U15-110`: `ec08863ba08519961c1d7b4433f42d1217a92ebe`, `39e9d8f94def2a5e3eaaaf0ebf487614d15c3ca2`, `c9ee3240fbde969e17ddfc8ee4c40edb15eea327`
