# Node integration, hooks, BFT and miner

> Governing plan: [docs/port-geth/plan.md](plan.md) (the single normative source). This file records only the task checklist for this unit (tasks, titles, contents, notes); if there is a conflict with the plan, the plan prevails. Global tasks are implemented in `U01→U16` numerical order, and tasks within a unit are also implemented in increasing task-number order (all prerequisite task numbers are smaller than the current task number; for task-level dependencies and unit-level prerequisites, see `tasks.md`).
>
> Unit baseline constraints: `eth/hooks`/`miner` import `contracts` directly, and `eth/backend` imports `contracts`/`XDCx`/`XDCxlending` directly, so wiring must happen after all prerequisite units are complete; the single XDPoS engine construction in `XDPoS.New`/`CreateConsensusEngine` builds `engine_v1`/`engine_v2` and owns the V2 channels; V2 hooks are attached after blockchain creation and hook/startup order must be equivalent to dev-upgrade; xdc-geth-audit's `XdcWorker`/`BlockVoteGasCap` are not introduced; BFT queue/broadcast rate limiting, #3172/#3087 and committed reorg behavior follow dev-upgrade.

## Task U10-010

- Title: `feat(eth/ethconfig): wire XDPoS engine factory selection`
- Content: In `eth/ethconfig/config.go`, branch to `XDPoS.New(config, db)` when `config.XDPoS != nil` before geth's `TerminalTotalDifficulty == nil` error guard and before the post-merge beacon/clique/ethash engine paths; XDC built-in/custom configs keep `TerminalTotalDifficulty` nil (not set in params/chainspecs), while non-XDC retains upstream nil-TTD error and beacon/clique/ethash paths; add factory tests for XDC built-in/custom nil-TTD success and non-XDC nil-TTD error.
- Notes: XDPoS branch runs before geth's `TerminalTotalDifficulty == nil` guard (XDC configs leave TTD nil); the non-XDC upstream error/beacon/clique/ethash paths are retained.

## Task U10-015

- Title: `feat(eth/util): port XDC reward inflation and halving helpers`
- Content: `eth/util/util.go`'s `RewardInflation` (no longer halving after `TIPNoHalvingMNRewardBlock`; otherwise decays in 1/2, 1/4 steps per `blockPerYear`) and `RewardHalving` (geometric series, supply boundary, zero supply returns 0, epochSinceHalving computation), `FloatPower`, and unit tests. Pre-start hand-triaged anchor: `4211d56ad028a9341b37bd10d47450db6e102467`.
- Notes: Halving/proportional reward values must match dev-upgrade wei for wei; `TIPNoHalvingMNRewardBlock`/`TIPEpochHalvingBlock` boundaries (nil/inactive/active) must be covered; do not carry over xdc-geth-audit's omission behavior; this task must land before U10-020/U10-030/U10-110 consume `util.RewardInflation`/`RewardHalving`.

## Task U10-020

- Title: `feat(eth/hooks): port hook framework and engine_v1 hooks`
- Content: `eth/hooks/engine_v1_hooks.go` (baseline has no `eth/hooks/hooks.go`) (rewards/penalties/parole/checkpoint; including the `TIP2019` `MergeSignRange` sign-slot sampling at `:55`, the `IsTIPRandomize` branch at `:198`, `RewardCheckpoint` at `:294`, `util.RewardInflation` at `:306`) and tests.
- Notes: None.

## Task U10-030

- Title: `feat(eth/hooks): port engine_v2 hooks, reward checkpoints and penalties`
- Content: V2 rewards, checkpoints, penalties and tests in `eth/hooks/engine_v2_hooks.go`;
  - covering V2Config's `LimitPenaltyEpoch`/`MinimumMinerBlockPerEpoch`/`MinimumSigningTx`, tiered reward (`IsTIPTieredReward`'s fixed/proportional branches), `util.RewardInflation`/`RewardHalving` integration and `TIPNoHalvingMNRewardBlock`/`TIPEpochHalvingBlock` gating;
  - total minted/burned system state recording (`PutPostMinted`/`GetPostMinted`/`IncrementMintedRecordNonce`, `#1026` `e13265a7d7`, `#1769` `1089f0b4fe`) and state root assertions;
  - port C-013 (`6f4050685`) reward-signers/checkpoint errors returned upward instead of exiting via `log.Crit`, and adapt C-060 (`d9378e385`) to dev-upgrade's single `GetSigningTxCount` (covers fixed and tiered paths;
  - no separate `GetSigningTxCountTiered`), and port `38e4d8a436` (#3280): add `consensus.ErrMissingHistoryBlock` and classify it as local in `core/blockchain_insert_err.go` alongside `ErrMissingPenaltyBlock` (not retryable;
  - no bad-block record or peer blame);
  - `GetPreviousPenaltyByHash` returns an error when a walked header cannot be read and both penalty hooks propagate it, while an epoch-switch search completing without a switch returns an empty list (skipped epoch or parent is previous switch);
  - `GetSigningTxCount` wraps missing headers and missing block bodies with `ErrMissingHistoryBlock` instead of returning a plain error or skipping/undercounting the block;
  - `GetRewardForCheckpoint` returns `ErrMissingHistoryBlock` on nil header/block instead of panicking and V1 `HookReward` returns the error instead of `log.Crit`;
  - cover package-local `eth/hooks` regressions equivalent to `penalty_missing_history_test.go` and `adaptor_test.go`, plus `engine_v2_hooks_test.go`, `contracts/utils_test.go` and `core/blockchain_insert_err_test.go` (the full `consensus/tests/engine_v2_tests/penalty_missing_history_test.go` and `adaptor_test.go` suites are ported by U10-170) (`Apothem epoch-switch replay` test retained gated by optional environment).
  - Pre-start hand-triaged anchor: `968fb0124bc6a99d02179a4ce6f285284a8043d3`.
  - Adopted xdc-geth-audit anchor `986efeccf` (C-060).
- Notes: Fixed reward/proportional reward must be tested at the Apothem 83600000/84733000 boundary.

## Task U10-040

- Title: `feat(eth/hooks): port foundation wallet rotation and XDC-12 hooks`
- Content: Foundation wallet rotation via `FoundationWalletAddrAt`/`GetVotersRewards`, XDC-12 `6e529a3d90` `(signer, signed-block-hash)` deduplication and tests. Also cover `e5018c86af` (`TIPFoundationWalletBlock` foundation wallet rotation).
- Notes: V2 hooks attach after blockchain creation in dev-upgrade order; rewards/penalties/parole/foundation/XDC-12 match dev-upgrade.

## Task U10-050

- Title: `feat(consensus/XDPoS): port reward calculation logic`
- Content: `consensus/XDPoS/reward.go` does not exist in the current reference snapshot (must not be listed as a file); reward calculation logic is ported with `eth/hooks/{engine_v1,engine_v2}_hooks.go`, `contracts/utils.go` (`CalculateRewardForSigner`/`CalculateRewardForHolders`), `consensus/XDPoS/utils` and `core/state`, and this commit adds reward/standby regression tests (retaining the V1 cache-first signer path). Pre-start hand-triaged anchor: `76153eea4ade70638a8af52d6ca897ccbf8b32a4`.
- Notes: None.

## Task U10-060

- Title: `feat(eth/bft): port BFT handler and message queues`
- Content: `eth/bft/` handler/queues/BFT message integration and tests; including `bftQueue`/`newBFTQueue` in `eth/bft_queue.go`, plus the `eth/bft/bft_handler.go`/`eth/handler_eth.go` nil guards from `523d0e1ad6` (the commit's engine_v2 chain-start gap test/comment is owned by U06-100); port `15b06147a2` (#3358): `Bfter.Stop` tracks and waits on a `sync.WaitGroup` for the BFT loop and in-flight broadcasts, `handler.Start` tracks the syncer in `handler.wg`, `handler.Stop` waits for `Bfter.Stop` before node close, with `eth/bft/bft_handler_test.go`/`eth/bft_dispatch_test.go` shutdown race regressions.
- Notes: None.

## Task U10-070

- Title: `feat(eth/bft): port future timeout buffer and relay deduplication`
- Content: `#3172` (`8d893ead39`) future timeout buffer, bounded signer/round/scope relay deduplication, known-message cache, etc., and tests.
- Notes: None.

## Task U10-080

- Title: `feat(eth/bft,core): port side-block finality and committed reorg guards`
- Content: `#3087` (`44e5fa0428`) side block finality rejection, committed block reorg guard and tests; approved merged item C-048 (`f921ff7e6`, including merged C-061 `eb76546fc`): consume U07-045's XDC-only committed block marker accessors, `latestCommittedBlock` fallback/startup loading, SetHead/`SetHeadWithTimestamp` lower-bound and config-rewind guards; this task adds engine_v2 persistence at 3-chain commit and startup restoration, exposes a nil-safe `HookCommitBlock func(header *types.Header)` field on `XDPoS_v2` fired whenever `highestCommitBlock` advances (3-chain commit and startup restoration), reorg new-chain hash check (retaining legitimate reorgs where the new chain has not yet reached that height), sidechain/lookup fallback, and BFT integration/restart/reorg regressions; port XDC-08 `3367208219` (#3175, including #3313): engine_v2 `conflictsWithCommittedBlock` and proven-descendant cache refuse QCs above the committed round that do not descend from the committed block, `RewindCommittedBlock`/`restoreCommittedBlock`/`raiseToRestoredCommit` recover commit/QC/lock after rewind and restart, commit hold across reorgs handles pending publish/restore and timeout rearming, and core/blockchain adds `committedBranchBeatsHead`, committed-branch preference in fork choice and `prunedSegmentCanTakeHead` rebuilds in `insertSideChain`/`reimportPrunedAncestors`/`getResultBlockWithTracing` with `errCommittedReorg`/refuse-committed-reorg guard and tests `commit_test.go`/`proven_descendants_test.go`/`restore_commit_test.go`/`rewind_commit_test.go`/`core/blockchain_commit_reorg_test.go`; XDC-08 fork choice follows ADR-0011/§5.3.6 (committed-branch preference first, otherwise TD-free higher block number; preserve XDC-08 committed-branch safety without restoring TD fork choice); non-XDC unchanged.
- Notes: Core marker primitives and SetHead/config-rewind lower-bound guards come from U07-045; do not duplicate them here; the committed marker takes effect only for XDC, and non-XDC fully retains upstream; after `--set-head` rolls back successfully it still clears the highest voted round per U07-060/XDC-14, and when below the committed block it errors directly without clearing; do not restore `69edf1238`'s remaining local safety-state persistence for BFT lock/QC/highestSelfMined; V1 and V2 fork choice both use the committed-branch preference plus block-number fallback (ADR-0011/§5.3.6), so adapt dev-upgrade's V1 race-condition expectation that a same-height higher-difficulty block replaces the head (the V1 difficulty/TD tie-break is not preserved).

## Task U10-090

- Title: `feat(miner): port XDC worker, ordering and unconfirmed block logic`
- Content: Use geth `miner/miner.go` API as the trunk (`New(eth Backend, config Config, engine consensus.Engine) *Miner` three parameters, `Config` passed by value, `Pending() (*types.Block, types.Receipts, *state.StateDB)` three return values, `BuildPayload`, `SetPrioAddresses`/`SetGasCeil`/`SetGasTip`, where XDC `Miner.SetGasTip(tip)`/`worker.setGasTip` validates nil/negative/> `maxGasTip` (50,000 gwei) and returns an error without updating the tip while non-XDC keeps geth's set-and-return-nil behavior);
  - adapt `eth.New`'s `Miner.GasPrice`/`Miner.GasCeil` startup sanitize for XDC (after resolving `chainConfig` so `IsXDC()` is known) to dev-upgrade semantics: `GasPrice` only when `nil || Sign() < 0` so explicit `--miner.gasprice 0`/TOML 0 is preserved with XDC 1 wei fallback (not shared 1e6 wei), and `GasCeil == 0` logs warning and resets to XDC `params.XDCGenesisGasLimit` 42,000,000 (not shared 60,000,000);
  - non-XDC keeps geth's `GasPrice nil || <= 0` fallback 1e6 wei and no extra GasCeil reset;
  - add `--miner-gasprice 0`/negative/nil and `--miner-gaslimit 0`/`--targetgaslimit 0`/TOML `Miner.GasCeil=0` XDC and non-XDC regressions, without overwriting the upstream file wholesale;
  - port block-production cycle/round/V1-V2 mining/ordering from `miner/{worker,ordering,unconfirmed}*.go`, with block assembly going through `core.AssembleBlock`/XDC `FinalizeAndAssemble` equivalent paths while retaining `Finalize` error semantics;
  - add `IsXDC()` gating to the XDC block-production path: compute the XDC `header.BaseFee` for the header being built via `CalcBaseFee(config, header)`/`CalcBaseFeeForBlockNumber`/`BaseFeeForBlock` (not `CalcBaseFee(..., parent)`), do not write geth optional Header fields (Cancun's `BlobGasUsed`/`ExcessBlobGas`/`ParentBeaconRoot`, Prague's `RequestsHash`, Amsterdam's `SlotNumber`;
  - only the 6 XDC Amsterdam test configs write `BlockAccessListHash` per BAL semantics), and disable XDC's EIP-7685 request collection/empty withdrawals fields;
  - `CpuAgent`/`RemoteAgent` serve only as internal worker scheduling adapters (do not restore the removed public `Register`/`Unregister`;
  - provide internal agent binding/registration entry points for U16-030 `NewMinerAPI`, document in the U10 changelog, and add `api_miner` regression);
  - add `GetXDCX()`/`OrderPool()`/`LendingPool()`/`GetXDCXLending()` to `miner.Backend` (used by `miner/worker.go:720,960`) and update the actual geth v1.17.11 call sites: `eth/backend.go` (`miner.New`), `eth/api_backend.go` and `eth/api_debug.go` (`miner.Pending`), `eth/gasprice/feehistory.go` (pending-provider interface);
  - `eth/catalyst` only uses `eth.Miner()` for `BuildPayload` and `TxPool().Pending`, with no `miner.New`/`miner.Pending`/`PendingBlock` call sites, and `eth/api_miner.go` only uses the `Miner()` accessor (`SetExtra`/`SetGasTip`/`SetGasCeil`, no `miner.New`/`Pending`), with its `SetGasPrice` adaptation owned by U16-030;
  - add a static/compile check that these call sites stay updated and `eth/catalyst` compiles under the interface changes;
  - also adapt all `miner.Backend` implementations in tests (`miner/miner_test.go` `mockBackend`, `miner/payload_building_test.go` `testWorkerBackend`) to implement the four XDC accessors (returning nil or test doubles in non-XDC tests), and require `go test ./miner` plus a static check that no `miner.Backend` implementation is missing the methods;
  - port `0b47621d05` (#2049 non-XDPoS engine avoids the XDPoS-only path);
  - cover `TIP2019` `MergeSignRange` sign-slot sampling (`worker.go:626`) and the `IsDenylist` miner check (`worker.go:1133,1288`);
  - use the `IsLendingLiquidationBlock`/`IsGapBlock` predicates per ADR-0003 (`worker.go:985` etc.), with out-of-range/unvalidated configs returning false without division by zero;
  - add the internal pass-through field `AnnounceTxs` to `miner.Config` (tag `toml:"-"`, not part of `[Eth.Miner]` TOML), have the worker store `announceTxs bool` and when true wire it fully per dev-upgrade semantics: `newWorker` subscribes to `eth.TxPool().SubscribeTransactions(worker.txsCh, true)`;
  - `update` handles `NewTxsEvent`, and when not mining adds transactions and updates the pending block/state/snapshot, and when mining and `XDPoS != nil && XDPoS.Period == 0` triggers `commitNewWork`;
  - `checkPreCommit` uses the `!w.announceTxs && mining == 0` early-return gate;
  - cancel the subscription on exit;
  - add tests for pending updates, subscription, Period==0, exit cleanup in both false/true modes, and non-XDC default isolation.
- Notes: XDC block-production/ordering/unconfirmed behavior is consistent;
  - XDC `Miner.SetGasTip`/`worker.setGasTip` validation (nil/negative/>`maxGasTip` returns error without updating;
  - non-XDC keeps geth set-and-return-nil) must be tested at the Go API layer (direct `Miner.SetGasTip`/`txPool.SetGasTip` calls and `miner_start` error propagation);
  - at the RPC layer `miner_setGasPrice`/`MinerAPI.SetGasPrice` reaches the handler only for valid `hexutil.Big` arguments (`>maxGasTip` returns `false` with no `gasPrice`/txpool update), while `null`/negative inputs fail JSON argument decoding with invalid-params before the handler, with void `TxPool.SetGasTip` called only after `Miner.SetGasTip` succeeds;
  - retain the v1.17.11 miner constructor (three-parameter `New(eth Backend, config Config, engine consensus.Engine)`) and `Pending` return signature, and do not break non-XDC paths or upstream callers;
  - verify all actual `miner.New`/`Pending` call sites (`eth/backend.go`, `eth/api_backend.go`, `eth/api_debug.go`, `eth/gasprice/feehistory.go`) stay updated and `eth/catalyst` (which only uses `eth.Miner()`/`BuildPayload` and `TxPool().Pending`) compiles under the interface changes, without adding nonexistent catalyst `PendingBlock` calls (`eth/api_miner.go` only uses the `Miner()` accessor, no `miner.New`/`Pending`);
  - adapt test doubles `miner/miner_test.go` `mockBackend` and `miner/payload_building_test.go` `testWorkerBackend` to the expanded `miner.Backend` interface (four XDC accessors) and verify `go test ./miner` with a static check over all `miner.Backend` implementations;
  - test `TIP2019`/`IsDenylist` fork boundaries and that XDC optional Header fields are not written (except the 6 `AmsterdamBlock=0` test configs fill geth-RLP placeholders before `BlockAccessListHash`);
  - XDC miner uses the same `PreExecution`/`ApplyBlockLevelHooks` and `PostExecution` gating as block import (TIPSigning/Multicall3/EIP-7997/XDC ProcessParentBlockHash once, no EIP-4788/EIP-7685/withdrawals);
  - `announceTxs` semantics follow dev-upgrade `worker.go` (false does not subscribe to txpool, `checkPreCommit` keeps the `mining == 0` early return).

## Task U10-100

- Title: `feat(miner): port special transaction injection, gas defaults and pending tip filter`
- Content: Special transaction injection (signing/XDCx/lending match/state root tx), `DynamicGasLimitBlock`, `pendingMinTipForHeader`/`pendingFilterForHeader`, gas limit/price defaults and tests; wire `ValidateXDCZApplyTransaction`/`ValidateXDCXApplyTransaction` at `miner/worker.go:1148-1161,1305-1318` (`IsXDCZApplyTransaction`/`IsXDCXApplyTransaction` gating, failed transactions skipped and logged; the function bodies come from U09-050); XDC network defaults `GasPrice=1 wei` (not xdc-geth-audit `1e6 wei`) and `GasCeil=42,000,000`, applied by U03-120's `applyXDCDefaults` per `IsXDC()`; shared `miner.DefaultConfig` retains upstream `60M`/`1e6 wei`, non-XDC unchanged; regress `worker_test.go`.
- Notes: Special tx injection, DynamicGasLimitBlock, pendingMinTip/pendingFilter and defaults are consistent.

## Task U10-110

- Title: `feat(eth): wire backend hooks and XDPoS engine lifecycle`
- Content: Full wiring order in `eth/backend.go`: resolve the final `chainConfig` once (ADR-0008/U07) → reject `compatErr != nil && policy == exit` before `CreateConsensusEngine` (non-`exit` policies proceed with the same resolved `chainConfig`/`genesisHash`/`compatErr`/`policy`) → `CreateConsensusEngine` (`XDPoS.New` constructs the single `engine_v1`/`engine_v2` instance and allocates/owns `minePeriodCh`/`newRoundCh`;
  - no `SetEngineV2`, no second `engine_v2.New`) → `NewBlockChainResolved` (applies non-`exit` mismatch policy actions with the resolved inputs;
  - no second Setup) → explicit `--set-head` rollback and `ResetHighestVotedRound` (flag parsing/SetHead cleanup in U07-060;
  - this task owns the `eth.New` rollback block at dev-upgrade `eth/backend.go:291-316`) → `engine.Initial(eth.blockchain, eth.blockchain.CurrentHeader())` before hooks with fatal error propagation (dev-upgrade `eth/backend.go:319-322`) → txpool/handler setup → wire the U10-080 engine_v2 `HookCommitBlock` callback to `eth.blockchain.SetFinalized(header)` and seed `SetFinalized` from the restored `GetLatestCommittedBlockInfo()` canonical header when it is ahead of `CurrentFinalBlock()` (so geth-native filtermaps target/checkpoint export, txtracker finalization and debug finalized lookups track XDC 3-chain commits;
  - XDC finalized RPC still resolves through `GetLatestCommittedBlockInfo` per dev-upgrade and U16) → per-handler/backend hooks in dev-upgrade order: blockFetcher `SetSignHook`/`SetAppendM2HeaderHook` (`:454-455`), `AttachConsensusV1Hooks` then `AttachConsensusV2Hooks` (`:460-461`), `HookSyncing` (`:466-468`), `signerChecks`/`eth.signerStatus = status` (`:470-473`, the `eth.txPool.SetSigner(admit)` line at `:474` is deferred to U15-010), `SetSignerGate` (`:477`);
  - startup/shutdown lifecycle and integration tests (including `553ea86178`'s `eth/backend.go` engine `Close` integration in `Ethereum.Stop` and `eth/engine_close_test.go` using `bootSetHeadNode`);
  - `eth/backend.go:389-478`'s `signHook` (`TIP2019` sign-slot sampling, `eth.canSign`, `signerStatus`, `proposedBlockStateReady`, `contracts.CreateTransactionSign`, `ErrSignatureSkipped` metrics), `appendM2HeaderHook` (`RecoverSigner`→`GetValidator`→local M2 `SignHash` writes `header.Validator`), `SetSignHook`/`SetAppendM2HeaderHook`/`SetSignerGate` closures constructed and stored by this commit on `Ethereum`/handler and `EngineV2.HookSyncing` (do not create blockFetcher early;
  - U15-110 binds these stored hooks when it constructs the blockFetcher — informational handoff, not a U10-110 exit prerequisite);
  - `proposedBlockStateReady` uses geth native `HasBlockAndState`/state-availability semantics (do not restore executed marker);
  - `eth/api_backend.go:545,571`'s `RewardCheckpoint`/`util.RewardInflation` wiring;
  - port `Ethereum.Etherbase`/`SetEtherbase`/`IsStaking`/`ValidateMasternode`/`StartStaking`/`StopStaking` and `EthAPIBackend` delegation (`eth/backend.go:660-736`;
  - `Etherbase` retains the fallback wallet first-account logic, `StartStaking` signing callback keeps `*keystore.KeyStore.SignHash`), implement the `(authorised, known)` three-state semantics of `signerChecks`/`signerStatusFor`/`signerGateFor`: #3057 requires that a syncing node still allow txpool to accept special transactions from authorised candidates, but treats local signing/staking as unknown and skips;
  - construct `admit, status := signerChecks(...)` and store `eth.signerStatus = status` for `canSign`/local signing and staking gating, deferring the `eth.txPool.SetSigner(admit)` wiring and txpool syncing-state admission integration regression to U15-010 (txpool interfaces and `LegacyPool` fast-lane check are added there);
  - port `eth/signer_gate_test.go` and add regressions for no staking enablement in syncing state, `signHook`/`appendM2HeaderHook`/`HookSyncing`, commit hook/finalized tip propagation (`CurrentFinalBlock`/filtermaps/txtracker) including startup seeding from the restored committed block, and fatal `Initial` startup error propagation;
  - provide `signerGateFor` to U15-110 and `signerChecks` to U15-010;
  - add `AnnounceTxs bool` (tag `toml:",omitempty"`) to `node.Config` in `node/config.go` (field definition owned here so U10 compiles without waiting for U16-070), then extend `eth/backend.go` so that on the XDC block-production path it computes the effective value as `config.IsXDC() && stack.Config().AnnounceTxs` and fills `config.Miner.AnnounceTxs`, then calls `miner.New(eth, config.Miner, eth.engine)` keeping the three-parameter signature (non-XDC forces false, preserving geth upstream behavior);
  - `eth.New(stack, config, XDCXServ *XDCx.XDCX, lendingServ *XDCxlending.Lending)` four-parameter signature, `eth.Ethereum` adds `orderPool`/`lendingPool` fields and the `GetXDCX()`/`OrderPool()`/`GetXDCXLending()`/`LendingPool()` accessors, using the `XDCX`/`Lending` fields already added by U09-020, injecting `c.GetXDCXService`/`c.GetLendingService` when `chainConfig.XDPoS != nil` (`eth/backend.go:244-249`);
  - update all `eth.New` call sites to four parameters: the dev-upgrade call sites — `RegisterEthService` in `cmd/utils/flags.go`, `console/console_test.go`, `ethclient/ethclient_test.go`, `ethclient/gethclient/gethclient_test.go` (dev-upgrade `:1826`/`:113`/`:160`/`:100`;
  - geth v1.17.11 `:2262`/`:105`/`:108`/`:66`) and `ethclient/simulated/backend.go` — and the geth v1.17.11 call sites in `cmd/devp2p/internal/ethtest/suite_test.go`, `eth/catalyst/api_test.go`, `eth/catalyst/simulated_beacon_test.go`, `graphql/graphql_test.go`, `miner/stress/main.go`;
  - for any path deliberately removed or rewritten by another task, remove or adapt its call in the same commit and record it (for example the ethtest suite replacement in U14-100 or the graphql deletion decision in U01-030);
  - add a static check that no retained two-argument `eth.New(` call remains;
  - per XDC-14 call `EngineV2.ResetHighestVotedRound` after a successful `--set-head` rollback (see U07-060), and do not call it on automatic rollback paths;
  - own `eth/backend_voted_round_test.go` (including `TestSetHeadClearsTheHighestVotedRound`) and the `eth/backend_startup_test.go` helpers/tests (`bootSetHeadNode`/`newSetHeadGenesis`) as part of the four-argument `eth.New` test adaptation.
  - Also cover `bdc6f696d8` (#3057 syncing nodes admit special transactions while keeping local signing/staking gated).
- Notes: Backend hook order and startup/shutdown cleanup are equivalent to dev-upgrade;
  - the four-parameter `eth.New` signature change must update all `eth.New` call sites (including `cmd/utils/flags.go`, `console/console_test.go`, `ethclient/ethclient_test.go`, `ethclient/gethclient/gethclient_test.go`, `ethclient/simulated/backend.go`, `cmd/devp2p/internal/ethtest/suite_test.go`, `eth/catalyst/api_test.go`, `eth/catalyst/simulated_beacon_test.go`, `graphql/graphql_test.go`, `miner/stress/main.go`), deleting/adapting removed or rewritten paths and adding a static check that no retained two-argument `eth.New(` call remains;
  - `eth.Ethereum`'s `XDCX`/`Lending` fields are added by U09-020, while this task adds the pool fields/accessors and performs the injection;
  - `eth/backend_startup_test.go` (`bootSetHeadNode`/`newSetHeadGenesis`) and `eth/backend_voted_round_test.go` (`TestSetHeadClearsTheHighestVotedRound`) are owned here with the four-argument `eth.New`/`XDCx` wiring;
  - with `GetXDCX*`/`OrderPool`/`LendingPool` accessors injected by `XDCx`/`XDCxlending`;
  - `AnnounceTxs` from `node.Config` is passed to the miner only when `IsXDC()`, not enabled for non-XDC;
  - an unknown local signer state must not be treated as "not a signer" to change persistent state;
  - construct `admit`/`signerStatus` from `signerChecks` and store `eth.signerStatus` locally, while `eth.txPool.SetSigner(admit)` wiring and the syncing-state txpool admission regression are deferred to U15-010;
  - verify local signing/staking remains gated while syncing;
  - fatal `Initial` before hooks (dev-upgrade order) and `SetFinalized` wiring from the U10-080 `HookCommitBlock` callback (plus startup seed from restored `GetLatestCommittedBlockInfo`) must be tested;
  - `Ethereum.Stop` engine close and `eth/engine_close_test.go` are covered here;
  - this commit does not pre-implement U15's blockFetcher parked logic;
  - synchronously complete `Ethereum`/`EthAPIBackend`'s `Etherbase`/`SetEtherbase`/`IsStaking` and internal miner agent binding (for U16-030).

## Task U10-120

- Title: `feat(eth): register XDPoS RPC namespace`
- Content: The backend explicitly registers `xdposEng.APIs(...)` and the `XDPoS` namespace (the complete method/response structure implementation of `consensus/XDPoS/api.go` is handled by U16-010/U16-020; this commit only verifies registration, casing, and namespace against the U06-105 skeleton/test double, without copying U16 deliverables); dev-upgrade has no `propose`/`discard` authenticated write methods, so do not register them.
- Notes: Explicitly register xdposEng.APIs, with correct `XDPoS` casing and namespace; do not introduce `xdc_*` RPC namespaces or `propose`/`discard`, and do not introduce an XDCx/lending RPC namespace (neither dev-upgrade nor xdc-geth-audit exposes one); this commit must not require U16 methods to be complete.

## Task U10-130

- Title: `test(eth/util,eth/hooks,eth): add TIPEpochHalvingBlock and reward wiring regressions`
- Content: Add `TIPEpochHalvingBlock` configuration/boundary tests and integration regressions for `eth/util` `RewardInflation`/`RewardHalving` wiring in V1/V2 hooks, `eth/api_backend.go:571`, and reward calculation paths (implementation and unit tests are in U10-015); verify halving/proportional reward values match dev-upgrade wei for wei across `TIPNoHalvingMNRewardBlock`/`TIPEpochHalvingBlock` (nil/inactive/active) and do not carry over xdc-geth-audit's omission behavior.
- Notes: `eth/util/util.go` implementation and unit tests live in U10-015; this task verifies hook/API wiring and epoch-halving boundary behavior after hooks/API exist.

## Task U10-140

- Title: `feat(eth/hooks,params,consensus/XDPoS): port reward 2.0, consecutive penalty and checkpoint fixes`
- Content: Port `c36e4d54c0`, `6bac06b1e7`, `6a38aa00aa`, `4ec4a5390f`, `001bd7ef3b`, `94cfef6c57`, `8afdcb4c36`, `5f9c4b3a25`, `8ca51b6ee4`, `dd07787281`, `3cea40cf9d`: reward 2.0/per-capita fixed/float calculation, consecutive penalty, checkpoint parent-state randomize validation, historical epoch snapshot derived standby, V1 checkpoint state parsing, Seal saving reward files/file-name validation/format, owner=foundation same-address reward; and port C-066 (the XDC-HUNT-41 part of `80ebf6ca5`): V1/V2 reward files are written atomically via a same-directory temporary file (starting with `.` to avoid misreading by reward file scanning) + fsync + rename, with the existing semantics of returning an error on corrupt JSON unchanged.
- Notes: Reward calculation matches dev-upgrade wei for wei; `LimitPenaltyEpoch`/`MinimumMinerBlockPerEpoch`/`MinimumSigningTx` and Apothem boundaries must be covered; reward file paths and `--store-reward` behavior match; C-066 does not change reward file read/parse error semantics.

## Task U10-150

- Title: `feat(params,consensus/XDPoS,eth/hooks): port TIPBaseFeeBurn, TIPValidatorOrder and TIPFoundationWallet forks`
- Content: Port `0914a79ffe`, `3dcad2de18`: `TIPBaseFeeBurnBlock` fee burn rules and `TIPValidatorOrderBlock` epoch-switch leader order enforcement wired into hooks/validation/RPC; devnet `TIPBaseFeeBurnBlock=1,782,900` and Apothem `87,065,000` scheduling/config are delivered by U03-050 (`f0e859803c`, `28567b9313`) and `TIPFoundationWalletBlock` foundation wallet rotation is delivered by U10-040 (`e5018c86af`), so U10-150 only integrates/verifies those prior deliverables rather than re-porting or modifying them.
- Notes: Fork fields default to nil/not active on unscheduled networks; config validation covers `TIPBaseFeeBurnBlock` schedule prerequisites via the mandatory XDC fork-field non-nil checks (`TIPTRC21FeeBlock`/`Gas50xBlock`, explicit 0 allowed), 4 system-contract address non-zero checks, and the `EIP1559Block` non-nil plus `EIP1559Block`/`TIPTRC21FeeBlock`/`Gas50xBlock` at-or-before ordering checks (no separate declaration check); do not copy xdc-geth-audit placeholder implementations.

## Task U10-160

- Title: `fix(eth/bft): port BFT sync queue, broadcast and announcement hardening`
- Content: Port `ebee318699`, `f4b976faa3`, `1294d2f817`, `e4abe6dd52`, `bd28bf4dd6`: BFT message queuing during sync and failed sync per-peer backoff, non-blocking broadcast on shutdown, BFT broadcast only to xdpos2+ peers;
  - `bd28bf4dd6` bounds inbound BFT work with wire-size-limited `bftDispatcher` vote/syncInfo lanes (`maxPendingBFTBytes`, `maxPendingBFTBytesPerPeer`, `maxPendingSyncInfosPerPeer`, `replaySlots` for replayed sync messages without crowding live traffic), `CheckSignatureFormat`/`wellFormedCertSignatures` early format validation (`ErrUnrecoverableSignature` vs `ErrInvalidSignature`, recovery IDs 4–7 allowed), `SigFaultLog`/`isBFTPeerFault` peer-vs-local log levels, `certSignatureCap` and gap-number checks in `VerifySyncInfoMessage`/`VerifyVoteMessage`/`VerifyTimeoutMessage` (the 9 `consensus/` verification files—`certSignatureCap`, `CheckSignatureFormat`, `SigFaultLog` and the `VerifySyncInfoMessage`/`VerifyVoteMessage`/`VerifyTimeoutMessage` gap checks—are delivered by U06-120 (the 3 `consensus/tests/engine_v2_tests` files land with U10-170);
  - this task owns the 14 `eth/` dispatcher/queue/wire-cap files and consumes those helpers), and connection-scoped peer removal (`removePeerIfCurrent` now takes a `func(*peer) bool` connection predicate instead of `downloader.Peer`, wrapped by a `dropPeer` closure at `eth/handler.go:250-252` passed to `downloader.New` so a reconnect cannot remove the active connection);
  - `bd28bf4dd6` also caps inbound BFT frames before RLP decode (`maxBFTMsgFrameSize=1024`, `maxSyncInfoFrameSize=256*1024`, `admitBFTMsg`), rate-limits per peer via `inboundBudget` buckets (`maxBFTMsgRate=128`/`maxBFTMsgBurst=512`, `maxSyncInfoRate=8`/`maxSyncInfoBurst=32`, generalized from `announceTokens`/`announceRefill` with `ConnID()` for connection-scoped identity), and starts/waits the BFT dispatcher from `handler.Start`/`handler.Stop` (`bftDispatch.start(pm.quitSync)`, `bftDispatch.wait()`) so in-flight verification finishes before DB close.
  - Adopted xdc-geth-audit `892ad214b`: one fixed-length per-peer BFT send queue served by one goroutine, drop when full, disconnect a peer whose queue stays full (do not copy xga `handler_xdc.go`).
  - Adopted xdc-geth-audit `397c58077`: own BFT messages (votes, timeouts, syncInfo, blocks) use a second per-peer priority queue of 8 entries served before the shared queue.
  - `ebee318699` (#3080) is ported first in this task: it caps inbound `NewBlockHashes` announcements before RLP decode (`maxBlockHashesAnnounce=1024`, `maxAnnounceFrameSize`, `maxAnnounceRate=256`, `maxAnnounceBurst=1024`), adds per-peer `spendAnnounceBudget` in `eth/protocols/eth/peer.go`, the `propHashInRejectedMeter` metric and `handler_test.go` regressions, before `bd28bf4dd6` generalizes the token bucket into `inboundBudget`.
- Notes: Consumes U06-120's consensus-side verification helpers; consistent with U10-070 BFT queue deduplication/rate limiting/persistence semantics; the non-XDC path does not enable XDPoS BFT filtering; do not port the reverted syncinfo pool (`db9c3de1dc`/`bc7e213b96`, deleted by `b54b2b824f` in dev-upgrade) or its skip-condition fix.

## Task U10-170

- Title: `test(consensus): port consensus integration test suites`
- Content: Port dev-upgrade `consensus/tests/api_test.go`, `consensus/tests/engine_v1_tests/**` (all 10 entries) and `consensus/tests/engine_v2_tests/**` (all 37 entries, including `helper.go`, `api_test.go`, `vote_restart_test.go`, `adaptor_test.go` and `penalty_missing_history_test.go`) onto the new stack, updating imports and test setup for the new APIs while keeping `consensus/tests/xdpos_test_utils/candidate_cap.go` under U06-140; add `consensus/tests/engine_v2_tests` back to `RACE_HEAVY` and the CI heavy-group lanes and update `build/shard.sh`/`check-shards` lane checks in the same change. Also port `49848bc803` (#3365): close the faker XDPoS engines through `t.Cleanup(engine.Close)` in `restartEngine` (`consensus/tests/engine_v2_tests/restore_commit_test.go`) and `newShortEpochXDPoSChain` (`core/blockchain_testfixture_test.go`).
- Notes: Requires U08 `contracts`/`contracts/validator/contract`/`accounts/abi/bind/backends`, U10-020/U10-030 `eth/hooks` and U10-110 backend wiring (same-unit numeric order plus the U10-110 dependency); owns the full `engine_v1_tests`/`engine_v2_tests` suites deferred from U06-100/U10-030 and keeps `RACE_HEAVY`/CI heavy-group entries and the package present together; keep non-XDC upstream tests unchanged.

## Pre-start dev-upgrade basis commits

Commits from the complete dev-upgrade history that `dev-upgrade-ledger.md` classifies under this unit's tasks (`A:U10-xxx`) but that are not cited in a task section above. These are ledger candidate anchors only: pre-start rows are rubric-derived and not individually reviewed; the code and tests ported by the tasks, not this list, are the source of truth (per-commit mapping in the ledger):

- `U10-010`: `b15a8ac67e387540edca975814ba2fa21dad1d3f`, `f74eacd2cddf92288ddb03057a95ed5a60ac6620`
- `U10-020`: `08432b8a0f4a9d89562fa4bf7fff017436360343`, `e2359d9b8cbf80baa382cd5e78adbeca4d874ce9`, `3c21125da5c1a2a61aabd9d7c901607270bc27b1`
- `U10-030`: `627d77ae24cc15f063e522f77e593c9c9110fec7`, `12668feab8bc29b2317a7cdd6b2defa5c44390a4`, `b8e5baa97861634a4fbad1a179c57e12c9c93a3e`, `78331172f325c5e843f0558ab147caa662055655`, `a8560300a420a1869830fc02ea9e125d2e63fbeb`, `a67b347ba8d3d821edd48e4b98d1d933d054f6f2`, `a75c315eb5d797dafed7359791518691bb279e1c`, `765d962d8bad81c88e0a5711e4f31194b9c63c28`, `5fffa0cd43985dc9c82068fe0842e9306215bf00`
- `U10-050`: `76cf272df191b788594720966fd5675aa147f52d`, `6235de71bad0a0bba4bf356fdbec5671e035b6bc`, `6c67be797bb142e9c84b42319d547b0194a1ca98`
- `U10-090`: `959265a6f53e793222f101653edfde3d35de0582`, `e8dfa610b9ca281dc996a1f40e2ca090b8bc6dc2`, `3a505d50b08cc71c28c82a84f4ab0792aaede597`, `ae6da0583ff6286551fcd56a186fa5da6622dac2`, `51b99e40a84c1de38aeaa91f6f7ec1579a52b81c`, `adcc0d3652da203b663c72db4bb390f157f444dc`, `ca9e69c92432fc2a849cd58d6d33639ed10804a7`, `44b7ea80810a9bfd657456bc1104d666bd42adbe`, `d319102837c21860de038cb30e4d7fa89045d8b5`, `815995e9e0188798a8aee671412e9db3f35e14ad`, `0677ab40a22d955ec7209a6d95e15c10ee338e16`, `3cab0036edba3e5bbc91e0490cf9b8e46e4d1c88`, `76aa15b7d0e85077ed41dc938646546c7a3a087b`, `f90a12d9f7dda5aa35802e82c41c315fee7976ff`, `a5e68b9c525e8b5cc06315811fe090ac14b42a69`, `240757a1cea7dc70d0eeb4ed8f8e28c13fc373be`, `89256cb2c25271191ba80507e42ce02e09dd5e54`, `1b2d023da2e9f64cd31da0bca450fc56d954b7e5`, `f8d6e064dc18bc09e6025a44da215f2518369755`, `4be4f2eeb154dfffac164546d71e0a02e4156637`, `28480b1a6171b0989d4a0590b1137ee93ff86139`, `a41658640fb5aebd7f23294fa293941b564e2580`, `7e491a582b7881d5dda3e17023c3b79a56b78944`, `ef94c38a68658a691038814b448e436b6d5f053b`, `41ba2c6b331560af7f0ede5904d1ab00d7ea9bb4`, `c3c32ce11357f70402a3fb8718934148d5e77cae`, `1861c13bcdddc6010438c57bf3dfe55484e7c8d0`, `6adee64867beb5a4ae05dcbe9dfd249c94ab649e`, `d5101dc3ed69e96d4b36eb0f8656c36943802929`, `29cb1de084215e3ceb37e82cc7e40e4ccdbb4cfa`, `315c400748f1bdc49e7df8d429e30c24d2c81ec4`, `7ef8da4feef9d9eecd2000bbe65ae1173a612d2d`, `6d3bcd918fe0517bf8c8b48dedac007f124dd50d`, `549b08d9530b56602823b23462331a475ab6ff3a`, `bd61027260f1732e797b75321cbf58ed8e1cc982`, `01583f354898632c47890895a9d641694d8f852d`, `f5e8c999a2b557b681e328ef777a2db658005b34`, `e2e75095ea94ba8b5bdcfdf3c3bfd9391025620d`, `6ad335097c989ff1e22129a3a2e0d73f0e16fb49`, `9f36d37558bd0e795f7f34a67452eb8dac6b85b7`, `146e73a6e9f5c72bbdeb21957e9a36b46c6ddc20`, `abd494055b1de0ad93ee4a7237634ae6189d209d`, `8562d53da01da765cfbbcc61e2870165f270dc12`, `2a4d8db5da4acb8f52a882094506c9f1fd979076`, `f586154a8e6ba370e47181316ab3ce02abb5c5e5`, `25f010b5abc52485d37eb548672f1bd0a3c60afc`, `5ebc19f70a76f60c7b4d32a46a71a758c038f8f3`, `2e505d6e990446b5563964b99d319121f4143a38`, `03c07f37b4e6d5716555451853a6cec3bdeb3bc8`, `f0761106f49b82a234ca17de8fcfbeadf3bfd9e8`, `7ebdbeed6491a7afcd9ac74a5c546e7e2e49399b`, `38d7c2c707454af2885b21b493db0782b4280c05`, `b41dcb301f25e5873aa7d9a063e68f40ed5b1a41`, `b8cb19732f725154b2ed1e2345d57e49d6c2f2e8`, `a8c2a15886311d621bf90abddd1072653fe7e7a0`, `c9ad5cedb2b131f3ba7b89db10c2a66ff4ed8885`, `77bf4b18e1d1e7d8b20a73fd578d70b08c28a11a`, `af02783e8e3bcf04e3428820b75cbe92b54f6a41`, `7a7abd4f75ecda42df4fa0024b9fbbf313de315b`, `bdf9dd8802d9027c4728e363957704426bb273f9`, `7adecc32d35747632f8a70ceceb75c7b25603267`, `f319f5c1df3b5ce92656523d02b5e513e403afbd`, `f814908442ac927737c70fb2d28582b423e32325`, `9f5cba7dc7bc713b6a72e2424d3af07f2f5427ba`, `3584bcfa5f0cdf58f1bb49c2d88b1d8959978862`, `f0b6c70a8ee5efcdd27041123bc375f19d999cdd`, `78787916b00f9acbfce3c6c3926adbb7575da4e2`, `d7f57b92e336c4d9995b9d9291d7326756a2a483`, `1e59069d3a391ab8d647954831152ce123f53e33`, `2fb2d7404d645c6789dfba65dae0adc752930011`, `91aa7c65ef596c69e18fe586155df16ed0707a48`
- `U10-110`: `dea156fc6e521dc061407516f59b627a586a3cbf`, `829ba4fca91748240fb629917ba529a8fa0fce9e`, `9eb90bca0e68537f8bcfe1b989f261eaa7b960bb`, `c922f26d0cbc2b09022d60ca6510aca36d273970`, `e1772ce08a2b69000bc9851cbd64f6b475664c60`, `230a2f09baee87bfd02447c0f54288bb56063434`, `2a2711ad644332a958d66b715ab4335c28b00386`, `97c50f97bb1edc79d3f5dc60e5bed52ccffa79b9`, `b5c7bd5cbaccd0c4eea4075e6e64e6ec796a19b4`, `ebb9a631076048567bc01151a813a1291069c148`, `30d7958a6f353824936556ba087c4d5dd84cd976`, `55d994690a6bb8366dc397a9f7afda14b6310781`, `f98d513f88081daff94465735a216698dccc06bc`, `35b964fc16122f36da645e335a6d9b3bbf8966ce`, `2d25b896101b81dbfb72146098a3d71027670a34`, `ca336f6029bf3f3c504b40a1718e943e2751f7f0`, `a3d5d82722287f66c3e1502753fed2b7dedfae2b`, `7fca1a627aa22232a70f93ef71e65ebc94fd5748`, `76724b06d7f6fc462793a3d8e569c0fed0ffa414`, `72fb654a13ad49fe3c9eeeeb22f827914d8c411d`, `969f18b06c50c5a27823c65515465b597a5d48e6`, `5709546dfdd62e291c51402277d516afc322876b`, `bbadba469bf0436ae5d018c63884964b916a48c0`, `161053b3456c885f946dab10d0c8316b937ee4f5`, `f39fe02a9cbe8c8202ee64170bdb28ae515a676f`, `a7deff5891e8a7c8e764e8140a499ff59741bf11`, `bbd132c1a3f7e9cbc80bf9735c842827433522af`, `831626de231adb2a2d610e2916dd0349701e32e6`, `6e4c9d938761fe8003d01c76dde87e9424963e22`, `2cde3e9fe8f23eaa2b88a8afb54ebf221615174e`, `2a089900f5df4292b4e82cd49d1b922c2638594c`, `0cb82cf94f25702cdc5a970bfb51279dfa6880c6`
- `U10-120`: `67a6e34188312528e414e3b9fc6720717cea1c06`, `d3c023ed37f260950938acb494bad69cdce3268a`
- `U10-130`: `48be4e4ca7757c28b7fa11ef075d67c7fd14dc50`
