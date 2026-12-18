# The issues of xdc-geth-audit repository

- Baseline audited: xdc-geth-audit
  - Repository: https://github.com/XDCIndia/xdc-geth-audit
  - Remote: `origin` (https://github.com/XDCIndia/xdc-geth-audit.git)
  - Local path: /home/me/xdc-geth-audit
  - Branch: main
  - HEAD: 58dd0603abc51ede38a8a0772a3cb5647561cff9 (r20, audit-only removal of
    the `XDPoS_getPqSchedule` console entry; other findings unaffected)
- Compared against: XDPoSChain
  - Repository: https://github.com/XinFinOrg/XDPoSChain
  - Remote: `xdc` (git@github.com:XinFinOrg/XDPoSChain.git)
  - Local path: /home/me/XDPoSChain
  - Branch: dev-upgrade
  - HEAD: 5ae8f5e6f1af0f50bff8d3594086685b95d215bf

This register lists issues found in the xdc-geth-audit repository, plus items
that could not be verified statically.

## 1. Consensus and BFT

### 1.1 V2 dispatch silently falls back to V1 when the V2 engine is nil (High)

V2 dispatch silently falls back to V1 when the V2 engine is nil.

The expected behavior is to return an explicit error for any V2 header when the V2
engine or chain interface is unavailable.

Only `verifyHeaderV2` in `consensus/XDPoS/xdpos.go` errors when `EngineV2` is nil past the
switch block. `Author`, `Prepare`, `Finalize`, `FinalizeAndAssemble`, `Seal`, `SealHash`,
and `CalcDifficulty` in the same file check `EngineV2 != nil`
(or a `ChainReader` cast) and otherwise run the V1 path.

### 1.2 No signature-count cap before `verifyQC` recovery (High)

There is no signature-count cap before `verifyQC` recovery.

The expected behavior is to bound QC signature count before ecrecover (same 150 cap
for peer intake and an equivalent bound for header-carried QCs).

`verifyQC` in `consensus/XDPoS/engines/engine_v2/utils.go` passes `quorumCert.Signatures`
directly to `recoverUniqueSigners`. `verifyTCAt` in `consensus/XDPoS/engines/engine_v2/timeout.go`
(called by `verifyTC`) has a `4 * len(NextEpochCandidates)` signature cap;
`VerifySyncInfoMessage` in `consensus/XDPoS/engines/engine_v2/utils.go` has
`maxPeerSigCap = 150`; QC verification from
header/tip paths has no cap.

### 1.3 QC gap-number mismatch accepted when a matching snapshot exists (High)

QC gap-number mismatch accepted when a matching snapshot exists.

The expected behavior is to reject the QC unless the canonical mismatch exception
is explicitly documented and tested.

`verifyQC` in `consensus/XDPoS/engines/engine_v2/utils.go` logs a warning and accepts when the computed gap differs
but `QC.GapNumber` indexes a snapshot whose active set equals the verified signer
set.

### 1.4 Gap snapshots can be seeded from unverified headers (High)

Gap snapshots can be seeded from unverified headers.

The expected behavior is to gate seeding on completed header verification (seal,
leader, QC).

`getSnapshot` in `consensus/XDPoS/engines/engine_v2/engine.go` seeds from epoch-switch/checkpoint headers found
by height without checking `verifiedHeaders`, seal, or leader. `SetGapFallbackFn` in `eth/handler.go`
seeds from any header where `IsEpochSwitch` is true. `seedSnapPivotGapSnapshots` in `eth/sync_xdc.go`
seeds from local DB headers or `fetchVerifiedHeaderRange`, which only checks sequence/continuity,
not seal/QC. `GetMasternodesFromEpochSwitchHeader` in `consensus/XDPoS/engines/engine_v2/engine.go`
parses `header.Validators` as addresses without
verifying the header. The header-path seed hook (`sync11SeedGap` at `verifyHeader.go:254-255`)
is currently unreachable: `seedGapFromSwitch` is never assigned `true` and `sync11ShouldRelax`
has no callers. `verifyHeader` in `consensus/XDPoS/engines/engine_v2/verifyHeader.go:569` does
tolerate a leader mismatch while `XdcBulkSyncMode` is set (`!localList` and at/below the
checkpoint anchor) and still returns `retErr == nil`; `VerifyHeaderWithParents` is only a thin
wrapper in `consensus/XDPoS/engines/engine_v2/engine.go`.

### 1.5 Pivot compatibility guard skipped for signing callers (High)

Pivot compatibility guard skipped for signing callers.

The expected behavior is to enforce the pivot guard for signing callers too, or document
and test the exception.

`getSnapshot` in `consensus/XDPoS/engines/engine_v2/engine.go` applies the cache and DB
path pivot/version guards only when `!forSigning`. Legacy snapshot acceptance is broad:
the cache path accepts any version except the switch-block and V1-candidate-count
heuristics (versions 0/1/2/3 are the v2.6.8 legacy versions noted by FIX #385); the DB
path ignores snapshots of any version at the switch block, accepts `version >= 4`, and
rejects `version < 4` only when the candidate count is in `(0, 20]` (count 0 or > 20 is
accepted).
Confirm against canonical compatibility paths and add tests.

### 1.6 Startup `Initial` skipped when local head is at/before switch block (Medium)

Startup `Initial` skipped when local head is at/before switch block.

The expected behavior is to delegate to `v2.Initial` for the switch block and earlier
heads.

`XDPoS.Initial` in `consensus/XDPoS/xdpos_api.go` returns `nil` when `!c.IsV2Block(header)`, so
`v2.Initial` (including the switch-block round-0 QC path) is never called from the startup
`Initial` call in `eth/backend.go`.
`miner/xdpos_worker.go` only calls `EngineV2.Initial` directly from `XdcWorker`; `eth/sync_xdc.go`
`triggerReinitBFT` calls `ReinitBFT`, not `Initial`.

### 1.7 `ApplyRewards` fallback ignores empty foundation wallet (Medium)

When `HookReward` is not installed, `ApplyRewards` ignores an empty foundation wallet.

The expected behavior is to return an error from `ApplyRewards` when the foundation
address is empty.

`XDPoS.ApplyRewards` in `consensus/XDPoS/reward.go` logs and returns `rewards, nil`.
On built-in networks, `AttachConsensusV2Hooks` installs the unified `HookReward`, which
errors in `eth/hooks/engine_v2_hooks.go` before this fallback is reached; canonical V1
`HookReward` in `XDPoSChain/eth/hooks/engine_v1_hooks.go` also errors. The issue
therefore affects V1-only configurations without a `HookReward` or direct `ApplyRewards`
callers.

### 1.8 V1-only configs leave `HookReward` unwired and skip V1 checkpoint reward files (Medium)

V1-only configurations without a V2 config never install `HookReward`, so V1 checkpoint
reward files are not written.

The expected behavior is to wire the V1 reward hook or make the reward-file write
unconditional on the V1 checkpoint path.

`AttachConsensusV1Hooks` in `eth/hooks/hooks.go` never sets `HookReward`. In
`eth/backend.go`, `AttachConsensusV2Hooks` runs only when `XDPoS.V2 != nil`, so
`HookReward` remains nil on V1-only configs; `XDPoS.Finalize` then falls back to
`ApplyRewards` (`consensus/XDPoS/xdpos.go`), and `FinalizeAndAssemble` writes a reward
file only when `HookReward != nil`. All built-in XDC configs define V2, so they install
the unified `HookReward` through `AttachConsensusV2Hooks` and do not hit this gap.

### 1.9 Randomize offsets 800/850 have no producer path (Medium)

Randomize offsets 800/850 have no producer path.

The expected behavior is to port the secret/opening transaction path or document
why it is not needed.

`EpocBlockSecret`, `EpocBlockOpening`, and `EpocBlockRandomize` exist in
`consensus/XDPoS/constants.go`, but offsets 800 and 850 are
unused outside tests; `BuildTxSecretRandomize` and `BuildTxOpeningRandomize` in
`contracts/utils.go`
have no callers. Offset 900 is used in V1 verification. Canonical sends these transactions
from `CreateTransactionSign` in `XDPoSChain/contracts/utils.go`.

### 1.10 Signer-check ignore list gated by chain ID instead of global (Medium)

Signer-check ignore list gated by chain ID instead of global.

The expected behavior is to apply the shared list on all XDC networks, or confirm
the narrower rule is intentional and document it.

Block numbers match `IgnoreSignerCheckBlocksMainnet`/`IgnoreSignerCheckBlocksApothem` in
`consensus/XDPoS/constants.go`, but the lookup gates
on chain ID 50/51 in `IsIgnoreSignerCheckBlock`; canonical uses one shared list for all
networks (`IsIgnoreSignerCheckBlock` / `ignoreSignerCheckBlockArray` in
`XDPoSChain/common/constants.shared.go`).

### 1.11 V1 seal digest omits post-Amsterdam unsealed fields (Medium)

V1 seal digest omits post-Amsterdam unsealed fields.

The expected behavior is to bind all fields that V1 validation treats as sealed,
or verify V1 headers can never reach Amsterdam heights.

`verifyNoUnsealedFields` in `consensus/XDPoS/xdpos.go` requires `RequestsHash`
and `BlockAccessListHash` on Amsterdam blocks, but `encodeSigHeader` / `SealHash` in
`consensus/XDPoS/xdpos.go`
does not bind them. (`SlotNumber` is forbidden on Amsterdam blocks by the same check
in `verifyNoUnsealedFields`, so it does not need binding).

### 1.12 TIPSigning wipe can execute at genesis block 0 (Medium)

TIPSigning wipe can execute at genesis block 0.

The expected behavior is to guard with `number > 0`, or ensure configs use a sentinel
for disabled.

`ApplyTIPSigningHardFork` in `core/state_processor.go` only checks equality with the effective fork block;
networks with `TIPSigningBlock = 0` (e.g. `XDCDevnet551ChainConfig.TIPSigningBlock` in `params/config.go`) match at block
0. The only callers are `Process` in `core/state_processor.go` and the `XdcWorker` path in
`miner/xdpos_worker.go`;
genesis is normally not processed through them, so the impact is confined to replay/test
paths that execute block 0.

### 1.13 `verifyTC` ignores non-member signatures instead of rejecting the certificate (Medium)

`verifyTC` ignores non-member signatures instead of rejecting the certificate.

The expected behavior is to reject TC certificates containing any non-member signature,
or document and test a deliberate, documented exception.

`verifyTC` in `consensus/XDPoS/engines/engine_v2/timeout.go` recovers every TC signature
with `allowed=nil` and then filters them through `activeSignatures`,
so signatures from addresses outside the active set are silently dropped instead
of failing verification. Canonical XDPoSChain recovers the signatures and verifies
every one against the round epoch's masternodes (`verifyTC` in
`XDPoSChain/consensus/XDPoS/engines/engine_v2/timeout.go`);
`verifyMsgSignature` returns false for a non-member and the whole certificate is
rejected (`haveError != nil`).

### 1.14 Apothem post-`TIPUpgradePenalty` parole counting omits deduplication (High)

Apothem post-`TIPUpgradePenalty` parole counting omits deduplication.

The expected behavior is to align post-`TIPUpgradePenalty` counting with canonical
(enable dedup at the matching height or coordinate a dedup fork height), and add
epoch-switch vector tests for the affected Apothem heights.

`HookPenalty` in `eth/hooks/engine_v2_hooks.go` requires both `IsTIPUpgradePenalty(number)`
and `IsParoleDedup(number)` before deduplicating `(signer, signed-block-hash)` pairs.
`ParoleDedupBlock` is still the placeholder `99,999,999,999` on mainnet (`XDCMainnetChainConfig` in `params/config.go`)
and Apothem (`XDCApothemChainConfig`), while Apothem has `TIPUpgradePenaltyBlock = 83,600,000`
(`XDCApothemChainConfig`). Canonical XDPoSChain deduplicates inside the post-`TIPUpgradePenaltyBlock`
branch without a separate dedup fork (`HookPenalty` in `XDPoSChain/eth/hooks/engine_v2_hooks.go`).
Canonical and this port can compute different `Penalties` lists at Apothem epoch
switches after `86,337,900` and reject each other's headers.

### 1.15 Pre-EIP-1559 V2 header validation accepts non-nil `BaseFee` (High)

Pre-EIP-1559 V2 header validation accepts non-nil `BaseFee`.

The expected behavior is to treat this as a coordinated consensus-rule change and
add validation/vector tests for pre-EIP-1559 V2 headers with non-nil `BaseFee`.

V1 headers now enforce `verifyV1BaseFee` in `consensus/XDPoS/xdpos.go`,
but the V2 path only calls `eip1559.VerifyEIP1559Header` when `IsEIP1559(header.Number)`
is true (`verifyHeader` in `consensus/XDPoS/engines/engine_v2/verifyHeader.go`, reached through
the `VerifyHeaderWithParents` wrapper in `consensus/XDPoS/engines/engine_v2/engine.go`). The helper's
pre-fork rejection in `consensus/misc/eip1559/eip1559.go` is therefore never reached
for V2. Canonical calls it unconditionally for both V1 and V2 headers (`verifyCascadingFields`
in `XDPoSChain/consensus/XDPoS/engines/engine_v1/engine.go`,
`verifyHeader` in `XDPoSChain/consensus/XDPoS/engines/engine_v2/verifyHeader.go`). Affected
canonical windows are mainnet `80,370,001`–`98,800,199` and Apothem `56,828,701`–`71,549,999`.

### 1.16 Bulk-sync validation relaxation and automatic `checkpointSyncNoState` mode (High)

Bulk-sync validation relaxation and automatic `checkpointSyncNoState` mode.

The expected behavior is to define and enforce operator-visible trust assumptions
for relaxed bulk sync, ensure strict validation before archive/validator operation,
and add negative tests for headers tolerated only during bulk sync.

`xdcFullVerify` in `consensus/XDPoS/xdpos.go` disables `fullVerify` while either `XdcBulkSyncMode`
or `CheckpointSyncNoStateActive` is set; V2 validator-set and penalty tolerances remain
in `verifyHeader` (`consensus/XDPoS/engines/engine_v2/verifyHeader.go`) while either flag is
active, but the leader tolerance (`:569`) applies only under `XdcBulkSyncMode` (with
`!localList` and at/below the checkpoint anchor), not under `CheckpointSyncNoStateActive`
alone. The `canMaskMissingState`
and checkpointSyncNoState auto-enable path in `core/blockchain.go` enables
`checkpointSyncNoState` when parent state is missing during bulk sync, with exclusions
only for archive nodes, block producers, and `XDC_FORCE_FULL_VERIFY`.
Canonical regular imports verify strictly (side-chain paths and Apothem V1 have documented
`fullVerify=false` exceptions). A stale or malicious peer can feed headers tolerated
during bulk sync that strict canonical import rejects and can poison gap-snapshot
seeds.

### 1.17 `TIPBaseFeeBurnBlock` fee-burn fork and accounting missing (High)

`TIPBaseFeeBurnBlock` fee-burn fork and accounting missing.

The expected behavior is to implement the fork/rule, startup declaration checks,
burn accounting, and matching RPC, or explicitly forbid scheduling (`ErrBaseFeeBurnScheduled`
equivalent) until implemented.

No `TIPBaseFeeBurnBlock` field, fork rule, config declaration check, or base-fee
burn split exists in this port (`params/config.go`, `core/state_transition.go`).
After `TIPTRC21FeeBlock`, the owner-credit branch in `stateTransition.execute`
(`core/state_transition.go`) credits the full `gasUsed * gasPrice`; canonical credits
`gasUsed * max(gasPrice - baseFee, 0)`
from `max(TIPBaseFeeBurnBlock, TIPTRC21FeeBlock + 1)` and exposes burned accounting
through `eth_getTokenStats` `v2.burned`. The pre-EIP-1559 coinbase edge also gates
tip subtraction on `IsLondon && BaseFee != nil` (`stateTransition.execute`) instead of `IsEIP1559`.
The canonical fork is currently nil on mainnet/Apothem and scheduled only on devnet
(`1,782,900`), so once scheduled on any shared network the owner balances and state
roots diverge from the first affected block.

### 1.18 Foundation-wallet rotation fork (`TIPFoundationWalletBlock` / `NewFoundationWalletAddr`) missing (High)

Foundation-wallet rotation fork (`TIPFoundationWalletBlock` / `NewFoundationWalletAddr`) missing.

The expected behavior is to implement the fork fields, address selector, startup
validation, config round-trip, and reward-hook selection, with tests around the first
checkpoint at/after activation.

`ChainConfig`/`XDPoSConfig` lack `TIPFoundationWalletBlock`, `NewFoundationWalletAddr`,
`IsTIPFoundationWallet`, and `FoundationWalletAddrAt`; reward hooks read `FoudationWalletAddr`
directly (`HookReward` in `eth/hooks/engine_v2_hooks.go`, `ApplyRewards` in `consensus/XDPoS/reward.go`). Canonical
has the fork rule and hooks call `FoundationWalletAddrAt` (currently nil on mainnet/Apothem).
Scheduling the fork on a custom or shared network would make this port keep paying
the old address at checkpoints at/after activation. Config-key handling for `newFoundationWalletAddr`
is also incomplete, and the runtime rule itself is absent.

### 1.19 Historical XDCx/lending state-root validation absent (High)

Historical XDCx/lending state-root validation absent.

The expected behavior is to port the trading/lending tries and root checks (or explicitly
scope archival/full-history support), with historical root vectors.

This port has no trading/lending state tries or root validation; `RouteTransaction` in
`core/state_processor.go`
sends 0x91–0x94 transactions through the empty route and `ProcessXDCxTrade`/`ProcessLendingTrade` in
`core/state_processor_xdc.go`
are stubs. Canonical validates trading and lending roots while `TIPXDCXReceiver`
is active (`processTradingAndLendingStates` in `XDPoSChain/core/blockchain.go`). Historical windows are mainnet
`[38,383,838, 80,370,900)` and Apothem `[23,779,191,66,825,000)`; both gates are
closed at current heights, so this affects full-history sync and archival validation
rather than current block production.

### 1.20 EIP-1559 consensus/header/state-transition gating and helper semantics differ (High)

EIP-1559 consensus/header/state-transition gating and helper semantics differ.

The expected behavior is to align fee-market activation gates, header checks, helper
contracts, and genesis defaults with canonical (or explicitly fork them with vectors).

`stateTransition.preCheck` in `core/state_transition.go` gates fee-cap checks on
`IsLondon`; canonical gates on `IsEIP1559`. `TransactionToMessage` in
`core/state_transition.go` rejects >256-bit fee fields unconditionally; canonical
checks only in the `IsEIP1559` branch. Access-list rejection
is gated on `IsBerlin` (`stateTransition.preCheck`) instead of canonical pre-EIP-1559, and effective-tip
subtraction uses `IsLondon && BaseFee != nil` (`stateTransition.execute`) instead of `IsEIP1559`. `VerifyEIP1559Header`
on XDC returns before canonical's parent-nil `BaseFee` check, and its gas-limit verification
differs (no elasticity doubling; V1 does not check gas limit separately). `eip1559.CalcBaseFee`
computes `XDCBaseFeeForBlock(parent.Number + 1)` without an `IsEIP1559` guard, returning
non-nil pre-fork; `params.InitialBaseFee` is `1e9` vs canonical `12.5e9`/`XDCBaseFee`
helpers; custom genesis default BaseFee uses `params.InitialBaseFee` (1 gwei) rather
than `BaseFeeForBlock(config, 0)`; the Go field is `Eip1559Block` vs canonical `EIP1559Block`.

### 1.21 Future-timeout buffering and bounded relay deduplication missing (#3172) (Medium)

Future-timeout buffering and bounded relay deduplication missing (#3172).

The expected behavior is to port both mechanisms or document/test the liveness deviation.

`eth/bft/handler.go` has `tryForward`/`fwdQueue` forwarding and `consensus/XDPoS/utils/pool.go`
has per-signer vote/timeout pool dedup, but there is no bounded `relaySeen` window
and no future-timeout buffer as in canonical XDPoSChain #3172. In mixed Apothem validator
sets this can cause missed rounds or slower catch-up relative to canonical peers
(liveness only, not block validity).

### 1.22 V2 deferred switch rechecks are silently dropped when the pending queue is full (Medium)

V2 deferred switch rechecks are silently dropped when the pending queue is full.

The expected behavior is to make a full queue fail closed or surface eviction, and add a
full-queue test.

The V1 path fails closed: `eth/hooks/hooks.go` bounds deferred validator checks at
`maxDeferredSigners = 32` and returns an error when the queue is full and no entry is at or
below the head (`eth/hooks/hooks.go:136-150`), covered by
`eth/hooks/v1_deferred_full_2084_test.go`. The V2 path does not: `pendingSwitchRechecks` is
an LRU capped at `deferredSwitchRecheckCap = 2048`
(`consensus/XDPoS/engines/engine_v2/engine.go:53,254`) whose `Add` return value (evicted) is
ignored at `consensus/XDPoS/engines/engine_v2/verifyHeader.go:357/423/502`; `Add` evicts the
oldest entry at capacity (`common/lru/basiclru.go`), so the dropped switch header is never
rechecked by `recheck_deferred_switches.go` and no test covers a full queue.

## 2. Chain configuration and genesis

### 2.1 Unknown-key whitelist misses three existing ChainConfig fields (Medium)

Unknown-key whitelist misses three existing ChainConfig fields.

The expected behavior is to add the keys and validate nested XDPoS/V2 config objects.

`getKnownChainConfigKeys` in `params/config.go` omits `paroleDedupBlock`,
`validatorOrderBlock`, and `signingTxBoundBlock` (fields of `ChainConfig` in `params/config.go`).
Genesis files declaring those fields fail with "unknown chain config key". The check
also does not recurse into `xdpos` or `v2` sub-objects.

### 2.2 `MaxMasternodesV2` unset in mainnet/apothem XDPoSConfig (Low)

`MaxMasternodesV2` unset in mainnet/apothem XDPoSConfig.

The expected behavior is to set the field in the network configs or make all readers
use the resolved constant.

Mainnet `XDCMainnetChainConfig.XDPoS` and Apothem `XDCApothemChainConfig.XDPoS` in `params/config.go`
leave `MaxMasternodesV2`
at 0; runtime falls back to `mainnetConstants.MaxMasternodesV2`/`apothemConstants.MaxMasternodesV2`
in `consensus/XDPoS/network_constants.go` (correct
values). However `checkSigningTxBound` in `core/block_validator.go` computes
`2 * cfg.XDPoS.MaxMasternodesV2`
= 0 on these chains (currently gated by the far-future `SigningTxBoundBlock` sentinel),
and `maxSigningTxsPerBlock` in `miner/worker.go` falls back to 256 (the `216` comment
is only the comment's 2 × 108 expectation).

### 2.3 Foundation wallet key precedence reversed and two canonical keys missing (Low)

Foundation wallet key precedence reversed and two canonical keys missing.

The expected behavior is to align precedence and add the missing keys.

`XDPoSConfig.UnmarshalJSON` in `params/config.go` lets the typo key win
when both exist; canonical `XDPoSConfig.UnmarshalJSON` prefers `foundationWalletAddr`.
Canonical keys `newFoundationWalletAddr` and `SkipV1Validation` (fields of `XDPoSConfig` in
`XDPoSChain/params/config_xdpos.go`)
are not implemented.

### 2.4 Per-round V2 map entries omit `SwitchRound` (Low)

Per-round V2 map entries omit `SwitchRound`.

The expected behavior is to populate the fields for struct parity (and for callers
that read `Config.SwitchRound`).

`MainnetV2Configs`, `ApothemV2Configs`, and `Devnet551V2Configs` in `params/config.go`
leave `SwitchRound` at zero for most entries; canonical
sets it explicitly. Port code selects by map key only, so behavior is currently unaffected.

### 2.5 Network fork tables diverge from canonical values (Medium)

Network fork tables diverge from canonical values.

The expected behavior is to reconcile with canonical tables; document intentional
deviations.

Mainnet `ConstantinopleBlock`/`PetersburgBlock`/`IstanbulBlock` in `params/config.go` are 76,321,000;
canonical `XDCMainnetChainConfig` in `XDPoSChain/params/config_networks.go` uses 38,383,838. devnet551:
`XDCDevnet551ChainConfig.Gas2500xBlock = 1385100` vs canonical `DevnetChainConfig.Gas2500xBlock`
= `50000`; `XDCDevnet551ChainConfig.TIPFixedRewardBlock = 50000` vs canonical `nil`;
`XDCDevnet551ChainConfig.TIPProportionalRewardBlock` is unset vs canonical `50000`.
Sentinel inconsistency: `9999999999`, `math.MaxInt64`, and `99_999_999_999` are mixed
across `network_constants.go` / `constants.go` / `common/types.go` / `params/config.go`.

### 2.6 `V2.Config(round)` returns shared pointer and depends on index build (Low)

`V2.Config(round)` returns shared pointer and depends on index build.

The expected behavior is to lazy-build the index and return a copy (or document immutability).

`V2.Config` in `params/config.go` returns `CurrentConfig` when the index is not built,
and returns shared pointers; canonical falls back to `AllConfigs[0]` and returns
a copy (`V2.Config` in `XDPoSChain/params/config_xdpos.go`).

### 2.7 No built-in Localnet (5151) config/network name mapping (Low)

Chain ID 5151/Localnet has no built-in config or network-name mapping.

The expected behavior is to add Localnet (5151) config and `NetworkNames` mapping, or
document its exclusion.

Canonical `XDPoSChain/params/config_networks.go` defines `LocalnetChainConfig` for
chain ID 5151. R19 maps 50=`xdc`, 51=`apothem`, 5551=`xdcdevnet`, 551=`xdcdevnet551`
in `NetworkNames` (`params/config.go`), but xdc-geth-audit has no `LocalnetChainConfig`
and chain ID 5151 has no mapping, so `ChainConfig.Description()` and ERA network naming
fall back to `unknown` for a custom 5151 config.

### 2.8 XDC chain configs bypass the chainspec JSON path (Low)

XDC chain configs bypass the chainspec JSON path.

The expected behavior is to expose XDC configs through chainspec JSON or document/validate
the Go-literal path and add consistency tests.

`params/chainspecs/` contains only mainnet, sepolia, hoodi, and bloatnet JSON; XDC
configs remain Go literals in `params/config.go`. Generic chainspec enumeration/tools
and validation do not see XDC, and future upstream lifts risk drift between the two
mechanisms.

### 2.9 Disabled-fork sentinel convention differs from canonical `nil` (Info)

The disabled-fork sentinel convention differs from canonical.

The expected behavior is to pick one convention (or `nil`) and document how fork-compat,
JSON, and log checks treat it.

This port uses `99_999_999_999` in `params/config.go` (for example `ParoleDedupBlock`,
`SigningTxBoundBlock`), `9999999999` in `consensus/XDPoS/constants.go` and
`common/types.go`, and mixes `9999999999` with `math.MaxInt64` in
`consensus/XDPoS/network_constants.go`. Canonical `dev-upgrade` uses `nil` for disabled
forks and has no `9999999999` sentinel anywhere in its Go sources; the only occurrence is
a leftover upstream geth EIP-1559 placeholder in canonical tag `v2.6.8`
(`XDPoSChain/core/types/transaction_signing.go:65`, compared against
`common.Eip1559Block`).

## 3. Core execution and blockchain

### 3.1 Special-tx receipts use `gp.Used()` instead of `gp.CumulativeUsed()` (Medium)

Special-tx receipts use `gp.Used()` instead of `gp.CumulativeUsed()`.

The expected behavior is to pass `gp.CumulativeUsed()`.

`Process` in `core/state_processor.go` passes `gp.Used()` to `ApplySigningTransaction` /
`ApplyEmptyTransaction`. Canonical passes `gp.CumulativeUsed()` in `ApplyTransactionWithEVM`
(called by `ApplyTransaction`, `XDPoSChain/core/state_processor.go`). After EIP-8037 `GasPool.Used()` is
`max(execution, state)` and can differ from cumulative gas; the `ApplySigningTransaction`
comment in `core/state_processor.go` already says `CumulativeUsed()`.

### 3.2 `ApplySigningTransaction` / `ApplyEmptyTransaction` nonce +1 has no overflow check (Medium)

`ApplySigningTransaction` / `ApplyEmptyTransaction` nonce +1 has no overflow check.

The expected behavior is to reject nonce overflow consistently with normal transaction
handling.

`ApplySigningTransaction` and `ApplyEmptyTransaction` in `core/state_processor.go`
set `nonce+1` directly; `MaxUint64` wraps to zero.

### 3.3 Special-tx Finalise order differs from canonical (Low, intentional?)

Special-tx Finalise order differs from canonical.

The expected behavior is to confirm with vector tests against canonical receipts/state
roots; keep and document if the deviation is required for modern geth.

`ApplySigningTransaction` in `core/state_processor.go` checks nonce first, then calls
`Finalise`; canonical `ApplySignTransaction` finalises first. The port
comment documents an intentional deviation for net2040 BAL consistency.

### 3.4 TRC21 token overflow silently dropped (Medium)

TRC21 token overflow silently dropped.

The expected behavior is to return an error on overflow.

`ApplyTRC21TokenFee` in `core/state_processor.go` discards the bool from `uint256.FromBig`;
`UpdateTRC21Fee` in `core/state/trc21_reader.go` does the same for `totalFeeUsed`.
Token length/shape checks exist in `ValidateTRC21Tx` (`core/state/trc21_reader.go`).

### 3.5 Stale canonical sweep deletes tx-lookup entries (High)

Stale canonical sweep deletes tx-lookup entries.

The expected behavior is to port the swept-canonical bookkeeping (or justify deletion
in the documentation).

`sweepStaleCanonicals` in `core/blockchain.go` calls `DeleteTxLookupEntries` and
`DeleteCanonicalHash` without recording swept heights. Canonical keeps tx lookups
and writes `SweptCanonicalHash`/`SweptCanonicalBound` for header replay (startup canonical
sweep in `XDPoSChain/core/blockchain.go`; `WriteSweptCanonicalHash` / `ReadSweptCanonicalHash` /
`WriteSweptCanonicalBound` in `XDPoSChain/core/rawdb/accessors_chain.go`).

### 3.6 No side-chain-below-finality rejection (Medium)

There is no side-chain-below-finality rejection.

The expected behavior is to reject side chains below the committed block.

Reorg guard exists (`latestCommittedBlock` and the committed-block reorg guard in
`core/blockchain.go`), and `SetHead` already checks `latestCommittedBlock`, but canonical's
`errSideChainBelowFinality` / `canonicalCommittedNumber` rejection in `insertSideChain`
(`XDPoSChain/core/blockchain.go`) is missing. Canonical's `SetHead` has no such check either.

### 3.7 Arbitrary-precision account balances only partially supported (High)

Arbitrary-precision account balances only partially supported.

The expected behavior is to replace the hybrid with full arbitrary-precision balance
semantics across state, consensus execution, RPC/tracers, txpool, gas estimation,
genesis, and BAL, or document and test exact compatible overflow behavior.

Accounts keep wrapped `Balance *uint256.Int` plus optional `BigBalance *big.Int`
(`StateAccount`/`SlimAccount` in `core/types/state_account.go`). Most callers use only
`GetBalance()` (wrapped low 256 bits): `opSelfdestruct`/`opSelfdestruct6780` transfer
`GetBalance(this)` (`core/vm/instructions.go`); `StateDB.SetBalance` and `SetStorage`
object recreation discard `BigBalance` (`core/state/statedb.go`); genesis allocations
and reward crediting use `uint256.MustFromBig` (`hashAlloc`/`flushAlloc` in
`core/genesis.go` and `HookReward` in `eth/hooks/engine_v2_hooks.go`); EIP-7928 BAL recording/application
use `uint256` (`ConstructionAccountAccess.BalanceChanges` in `core/types/bal/bal.go`,
`recordAccessListChanges` in `core/state/statedb.go`, and `syncerV2.applyAccessList` in
`eth/protocols/snap/bal_apply.go`).
The earlier `empty()` overflow guard is present, but tests cover only empty-account/commit-reopen
cases (`core/state/state_object_bigbalance_test.go`), not transfers, `SELFDESTRUCT`,
RPC/tracers, txpool, gas estimation, genesis, or BAL. RPC (`eth_getBalance`, `eth_getProof`,
`GetAccountInfo`, prestate), txpool balance validation and gas estimation still observe
the wrapped value.

### 3.8 Miner gas-limit and default gas-price policy diverge (Medium)

Miner gas-limit and default gas-price policy diverge.

The expected behavior is to align defaults/flag handling or explicitly configure/document
mixed deployments and add miner/txpool policy tests for mainnet, Apothem, and `DynamicGasLimitBlock`
transitions.

`miner/xdpos_worker.go` `xdcGasLimit` on mainnet (`DynamicGasLimitBlock == nil`)
forces the 420M plateau, ignores `--miner.gaslimit`, and holds an existing parent
above 420M rather than honing down; on Apothem it maps zero/default `GasCeil` (60M)
to 420M and honors an explicit non-default `--miner.gaslimit`. Canonical repo defaults
are `XDCGenesisGasLimit = 42,000,000` and `GasCeil = 42,000,000` with operators expected
to pass `--targetgaslimit 420000000`. Default miner gas price is `GWei/1000` (1e6
wei) and txpool `PriceLimit = 1`, vs canonical 1 wei and 0. Mixed validator sets
can oscillate gas limits and differ in low-priced tx admission/mining. `BlockVoteGasCap`/`XdcWorker`
are additional port-specific options.

### 3.9 Empty-route nonce bump applies to chains 5151/5050/5551 without canonical source (Low)

The empty-route nonce bump applies to chains 5151/5050/5551 without a canonical source.

The expected behavior is to align with canonical (no nonce check or bump on the empty
route) or document the devnet-only rule with the oracle evidence that requires it.

Canonical `ApplyEmptyTransaction` in `XDPoSChain/core/state_processor.go` states and
implements "no EVM execution, no nonce check, no nonce increment and no state change" for
every chain; the route is selected by `IsTIPXDCXReceiver` (fork window) only. In this port,
`ApplyEmptyTransaction` checks the sender nonce and bumps it via `emptyRouteTracksNonce`
(`core/state_processor.go:1011,1068`), which returns true only for chain IDs 5151, 5050 and
5551; `core/empty_nonce_19459_test.go` asserts the bump on 5551 and no change on 50.
Canonical built-in networks: mainnet 38,383,838–80,370,899, Apothem 23,779,191–66,824,999;
551 and 5151 set `TIPXDCXBlock=0` and `TIPXDCXReceiverDisableBlock=0`, so the route is never
active; the 1337 test configs (`TIPXDCXBlock=0`, disable `nil`) have it active from genesis
and canonical bumps no nonce there. In this port `common/types.go` `CopyXDCConstants` also
disables the route on 551 and 5151, while 5050 and 5551 set `TIPXDCXReceiverDisable = 1e17`
so the route stays open; on those two chains every empty-route tx bumps the sender nonce
and a repeat is rejected with `ErrNonceTooLow`, unlike canonical.

## 4. Transaction pool

### 4.1 `promoteSpecialTx` deviates from canonical heap/eviction accounting (Medium)

`promoteSpecialTx` deviates from canonical heap/eviction accounting.

The expected behavior is to align with canonical accounting or add tests proving
heap/eviction and reset/reorg invariants hold.

In `LegacyPool.promoteSpecialTx` (`core/txpool/legacypool/legacypool.go`), special tx is inserted into
`pool.priced.Put(tx)` (canonical deliberately only does
`all.Add`); function always returns `true` (canonical returns `old != nil`), so account
dirty tracking in `LegacyPool.addTxsLocked` never runs; pending gauges and `pool.queue.bump`
are not updated; queue entries with the same nonce are not cleaned; canonical `sweepUnderpriced`
exempts special txs; port has no equivalent. `pendingNonces.setIfHigher` is unconditional
(canonical calls `pendingNonces.set` only when `old == nil`).

### 4.2 Gas-price tier floor maintenance and special-tx exemption gaps (Medium)

Gas-price tier floor maintenance and special-tx exemption gaps.

The expected behavior is to port floor-rise sweeping, `MinGasPrice`, tracker hold-back,
and the canonical address-only exemption scope; add tests for tier transitions, journal
reload, reorg, and below-floor behavior.

Pool admission exempts only `KnownSpecialCall()` (`ValidateTransactionWithState` in
`core/txpool/validation.go`, which requires exact selector/length in `Transaction.KnownSpecialCall`,
`core/types/transaction.go`), while
canonical exempts any transaction addressed to `BlockSignersBinary`/`RandomizeSMCBinary`.
There is no head-reset floor sweep (`raisedGasPriceFloor`/`sweepUnderpriced`) and
no `TxPool.MinGasPrice()`; `TxTracker.recheck` has no below-floor hold-back (`core/txpool/locals/tx_tracker.go`,
where r16 only added empty-sender pruning), so tracked below-floor transactions are
re-offered and rejected repeatedly. Pending selection/miner filtering also use `KnownSpecialCall()`
(`LegacyPool.Pending` in `core/txpool/legacypool/legacypool.go`, `splitSpecialTxs` in `miner/worker.go`).

## 5. Network protocol and sync

### 5.1 `ETH63` advertised without a protocol handler (Medium)

`ETH63` advertised without a protocol handler.

The expected behavior is to register an ETH63 handler table or stop advertising it.

`ProtocolVersions` in `eth/protocols/eth/protocol.go` advertises `ETH63`, but `handleMessage`
in `eth/protocols/eth/handler.go`
has no `ETH63` case and returns "unknown eth protocol version" for any message on
that version; `MakeProtocols` only registers the generic `p2p.Protocol` shell for it, with no
message handler table.

### 5.2 XDC handler tables do not register `StatusMsg` (Low)

XDC handler tables do not register `StatusMsg`.

The expected behavior is to match canonical table or document why Status is handshake-only.

`xdpos2`/`xdpos2rid` handler tables in `eth/protocols/eth/handler.go` omit `StatusMsg`;
canonical `eth100` handler table in `XDPoSChain/eth/protocols/eth/handlers.go` registers
`handleStatus`.
A post-handshake Status message hits `errInvalidMsgCode`.

### 5.3 Status TD falls back to head block number (Medium)

Status TD falls back to head block number.

The expected behavior is to compute/backfill TD before sending, or confirm fallback
matches canonical.

`xdcHandshakeTD` in `eth/protocols/eth/handshake.go` uses `GetTd(head)` and falls back to
the block number; `StatusPacket62` in `eth/protocols/eth/protocol.go` still documents
it as a block-number placeholder.

### 5.4 Fast-sync pivot QC verification is deferred (Low)

Fast-sync pivot QC verification is deferred.

The expected behavior is to verify QC at pivot where the data is available, or clarify
the exception.

QC verification only as fallback in `SelectSnapPivot` / `tryPivotCandidate`
(`consensus/XDPoS/engines/engine_v2/snap_pivot.go`); fast sync uses multi-peer header
confirmation (`snapSelectOnce` / `confirmPivot` in `eth/sync_xdc.go`) and the comment
in `eth/downloader/pivot_verify_xdc.go` states QC verification is deferred.

### 5.5 Bulk-sync log-index bound is only the generic pause (Low)

Bulk-sync log-index bound is only the generic pause.

The expected behavior is to confirm canonical behavior and add a regression test.

The filterMaps updater in `eth/backend.go` sets `SetBlockProcessing(true)` while
`XdcBulkSyncMode` is set; the index target uses generic `SetTarget` (`setHead` in
`eth/backend.go`) with no XDC-specific bound.

### 5.6 ForkID mismatch and ENR discovery filtering (Medium)

ForkID mismatch and ENR discovery filtering.

The expected behavior is to align `gatherForks`/fork configuration with canonical,
test ForkID at current mainnet/Apothem heights, and document/add discovery guidance.

`gatherForks` in `core/forkid/forkid.go` reflects only top-level `ChainConfig`
fields and omits nested `XDPoS.V2.SwitchBlock`; the ChainConfig fork field set differs,
so ForkIDs differ on mainnet and Apothem at height 100,000,000: mainnet `0x8ad33642`
vs `0x44f52682`, Apothem `0x74a32537` vs `0xb5ec3389`). `eth/protocols/eth/discovery.go`
`NewNodeFilter` accepts ENR-less peers but filters full ENR records with a mismatched
ForkID; the DHT discovery filter in `eth/backend.go` also keeps nodes when `RequestENR`
fails. Discv4
EIP-868 numbering (`5=PingXdc,6=ENRRequest,7=ENRResponse`) matches canonical, but
discovery can still lose canonical peers and mixed deployments need static peers.

### 5.7 Mixed-network protocol capability, `eth_protocolVersion`, and legacy XDCx gossip gaps (Medium)

Mixed-network protocol capability, `eth_protocolVersion`, and legacy XDCx gossip gaps.

The expected behavior is to decide/document mixed capability support, add or align
`eth_protocolVersion`, and either handle/relay legacy 0x08/0x09 and peer announcements
or document the protocol exclusion; add tests.

This port advertises `eth/101,100,70,69,63` vs canonical `eth/166,165,164,100`, so
only `eth/100` is common; `eth/63` has no message handler. The `eth_protocolVersion`
RPC is missing in this port (`internal/ethapi` lacks it) while canonical exposes
it returning 166. Inbound 0x08/0x09 are routed to `handleXDCTradingTxNoop` without
relaying (`xdpos2`/`xdpos2rid` table entries in `eth/protocols/eth/handler.go`), and no
`NewPooledTransactionHashes` is sent to `eth/100`/`eth/101` peers
(`Peer.sendPooledTransactionHashes` in `eth/protocols/eth/peer.go`); historical
XDCx order/lending gossip therefore cannot traverse this port.

### 5.8 XDC sync/history/datadir defaults and required-block asymmetry differ (Medium)

XDC sync/history/datadir defaults and required-block asymmetry differ.

The expected behavior is to document operational/migration constraints and align
defaults, required-block/gap-rpc behavior, and history retention where canonical
parity is required; add flag/fallback tests.

Default sync is `SnapSync` (`Defaults` in `eth/ethconfig/config.go`) while canonical defaults
to full sync; canonical serves no `snap`, so a node needs snap-capable port peers
or waits then permanently falls back to full sync (`snapSelectOnce` in `eth/sync_xdc.go`).
Defaults use `HistoryMode=KeepAll`, `TransactionHistory=2,350,000`, `LogHistory=2,350,000`,
and `StateHistory=pathdb.Defaults.StateHistory`, differing from canonical retention.
`TrustedSyncCheckpoints` are present; `--apothem` injects hard-coded required block
`83,665,617` hash `0x2432...9c3f` (Apothem setup in `setEthConfig`, `cmd/utils/flags.go`)
with no canonical
equivalent, causing asymmetric peer behavior. Built-in `--snap.gap-rpc` defaults
are supplied only for XDC mainnet (`setSnapGapRPC`), so Apothem below-pivot proof
fails without explicit endpoints (`proveGap` in `eth/gap_proof_xdc.go`). Database version
is 9 vs canonical 7 (`BlockChainVersion` in `core/blockchain.go` vs `XDPoSChain/core/blockchain.go`);
XDPoSChain refuses v9 and a port node upgrades older dbs, while TD/freezer layout
changes, path-state/history retention, and missing XDCx/lending state prevent a safe
in-place round trip, so datadirs are not interchangeable.

### 5.9 `--xdcmainnet` is required or the node falls back to Ethereum mainnet genesis (Low)

`--xdcmainnet` is required or the node falls back to Ethereum mainnet genesis.

Document/guard the network selection and test the fallback behavior.

Without `--xdcmainnet` (or equivalent genesis/network-id 50 config), `ethconfig.Defaults.NetworkId=0`
auto-derives from the default Ethereum mainnet genesis/chain ID 1, so XDC peers reject
the handshake.

### 5.10 XDC filtermaps checkpoints missing and default `localBase` blocks checkpoint export (Medium)

XDC filtermaps checkpoints missing and default `localBase` blocks checkpoint export.

The expected behavior is to generate/embed XDC filtermaps checkpoints, provide XDC
log-index defaults/opt-in (`LogNoHistory`) if desired, and harden checkpoint export.

`core/filtermaps/checkpoints.go` embeds only ETH mainnet/Sepolia/Hoodi checkpoints;
there are no XDC checkpoints. r17 added `HistoryWindowStart` (filterMaps config in
`eth/backend.go`, `FilterMaps.init` in `core/filtermaps/filtermaps.go`), so a fresh XDC
node now starts at `head - LogHistory` (about 2.35M blocks) instead of genesis, with
`localBase=true`; `FilterMaps.exportCheckpoints` returns early for `localBase`, and
still uses non-atomic `os.Create`. Default `LogHistory=2,350,000`/`LogNoHistory=false`
keeps indexing enabled;
logs remain unindexed until the window builds (`--history.logs=0` still starts at
genesis). r17 retry-missing-receipts and r18 batched tail scans are mitigations.

### 5.11 No XDC named history-pruning points (Low)

There are no XDC named history-pruning points.

The expected behavior is to add XDC prune points or document the limitation and test
behavior.

`core/history/historymode.go` `staticPrunePoints` contains only Mainnet/Sepolia/Hoodi
genesis hashes. Named `--history.chain` modes (`postmerge`/`postprague`/`postosaka`)
fail `HistoryPolicy.Resolve` for XDC genesis hashes; only `all` or custom `<block>:<hash>`
works.

### 5.12 No XDC DNS discovery tree (Low)

There is no XDC DNS discovery tree.

The expected behavior is to add XDC DNS discovery URLs/trees or document the lower-resilience
design and guard against accidental ETH DNS fallback.

`KnownDNSNetwork` in `params/bootnodes.go` returns `""` for XDC genesis hashes
(`XDC doesn't use DNS-based discovery`), and `cmd/utils/flags.go` only calls `SetDNSDiscoveryDefaults`
for Ethereum Mainnet/Sepolia/Hoodi. XDC discovery relies on built-in bootnodes/static
peers.

## 6. RPC

### 6.1 `XDPoS_getLatestPoolStatus` is a zero-value stub (Medium)

`XDPoS_getLatestPoolStatus` is a zero-value stub.

The expected behavior is to wire the V2 vote/timeout pools and align the schema.

`API.GetLatestPoolStatus` in `consensus/XDPoS/api_extended.go` returns hardcoded zeros
(`TODO: integrate with v2 engine`); canonical `API.GetLatestPoolStatus` in
`XDPoSChain/consensus/XDPoS/api.go` returns live `MessageStatus`.
The port type is a struct with `votePool`/`timeoutPool` ints vs canonical map of
signer lists.

### 6.2 `MasternodesStatus.Error` serializes as `{}` on failure (Medium)

`MasternodesStatus.Error` serializes as `{}` on failure.

The expected behavior is to use `string` (and preserve canonical error text).

`MasternodesStatus.Error` in `consensus/XDPoS/api_extended.go` is declared as `error`;
on failure `json.Marshal` emits `{}`
instead of a string, and on success it emits `"Error":null`. Canonical uses `Error string`
with `json:",omitempty"` (`MasternodesStatus` in `XDPoSChain/consensus/XDPoS/api.go`),
so the key is
omitted on success.

### 6.3 `getMasternodesByNumber` mainnet branch returns legacy shape (Info)

`getMasternodesByNumber` mainnet branch returns legacy shape.

The expected behavior is to decide against live/support-matrix canonical behavior
and document.

`API.GetMasternodesByNumber` and `mainnetMasternodesStatus` in
`consensus/XDPoS/api_extended.go` return the legacy shape (no `Epoch`, no
protector/observer tiers) on chain ID 50. The code comment says this matches XDPoSChain
v2.6.8 mainnet nodes, while canonical `dev-upgrade` `API.GetMasternodesByNumber`
(`XDPoSChain/consensus/XDPoS/api.go`)
returns the full `MasternodesStatus`. A live mainnet query
(`XDPoS_getMasternodesByNumber` with `latest` on `rpc1.xinfin.network`, block 110,489,659)
returns the legacy key set `Number`, `Round`, `MasternodesLen`, `Masternodes`,
`PenaltyLen`, `Penalty`, `StandbynodesLen`, `Standbynodes`, `Error` with no `Epoch` or
tier fields, so the legacy branch matches production.

### 6.4 Missing-header RPC methods return `(nil, nil)` (Medium)

Missing-header RPC methods return `(nil, nil)`.

The expected behavior is to return canonical errors.

`API.GetEpochNumbersBetween` and `API.GetMissedRoundsInEpochByBlockNum` in
`consensus/XDPoS/api_extended.go` return `nil, nil` when the header is absent; canonical
`GetEpochNumbersBetween` and `GetMissedRoundsInEpochByBlockNum` in
`XDPoSChain/consensus/XDPoS/api.go` return errors.

### 6.5 `getHeaderFromApiBlockNum` lacks finalized and negative handling (Medium)

`getHeaderFromApiBlockNum` lacks finalized and negative handling.

The expected behavior is to align block-number resolution.

`API.getHeaderFromApiBlockNum` in `consensus/XDPoS/api_extended.go` only handles nil/latest
and casts `number.Int64()` to uint64;
it does not handle `rpc.FinalizedBlockNumber` or reject negative numbers (`FinalizedBlockNumber`
becomes a huge number). Canonical `getHeaderFromApiBlockNum` (`XDPoSChain/consensus/XDPoS/api.go`)
handles both.

### 6.6 RPC range limits differ and `begin > end` is not rejected (Low)

RPC range limits differ and `begin > end` is not rejected.

The expected behavior is to align limits and add `begin <= end` validation.

`API.GetEpochNumbersBetween` and `API.GetRewardByAccount` in `consensus/XDPoS/api_extended.go`
use `1000 * epoch` blocks; canonical `GetEpochNumbersBetween` in
`XDPoSChain/consensus/XDPoS/api.go` uses 50,000 blocks, `getRewardFileNamesInRange`
uses 1,500,000 for rewards, and both reject `begin > end`. Port only checks `endNum > beginNum`.

### 6.7 Reward file decode error returns partial `Rewards` with an error while canonical returns empty (Low)

On a malformed reward file, the port returns partial results with an error, whereas
canonical returns an empty response with an error.

The expected behavior is to decide whether partial-result responses should be kept and
add a test for the malformed-file path.

`API.GetRewardByAccount` in `consensus/XDPoS/api_extended.go` logs the decode failure
and returns the accumulated `Rewards` together with the error. Canonical
`GetRewardByAccount` / `getEpochReward` in `XDPoSChain/consensus/XDPoS/api.go` returns
`AccountRewardResponse{}` with an error on decode failure; both abort the query.

### 6.8 `V2BlockInfo` is missing canonical fields (Medium)

`V2BlockInfo` is missing canonical fields.

The expected behavior is to add missing fields.

`V2BlockInfo` in `consensus/XDPoS/api_extended.go` has only `Hash`, `Number`, `Round`,
`Masternodes`, `EncodedQC`, and `Error`; canonical `V2BlockInfo` in
`XDPoSChain/consensus/XDPoS/api.go` also has `ParentHash`, `Committed`, `Miner`,
`Timestamp`, and `EncodedRLP`.

### 6.9 `XDPoS_getCandidates` returns signers (Medium)

`XDPoS_getCandidates` returns signers.

The expected behavior is to return the validator-contract candidate set or align
the API surface with canonical.

`API.GetCandidates` in `consensus/XDPoS/api.go` returns `snap.GetSigners()`; canonical
candidates come from state through `BlockChainAPI.GetCandidates` in
`XDPoSChain/internal/ethapi/api.go`, exposed under the `eth` namespace (canonical has no
`xdc` namespace; the `xdc` namespace and `xdc_getCandidates` exist only in this port).

### 6.10 Known RPC gaps are still open (Low)

Known RPC gaps are still open.

The expected behavior is to implement the missing methods and mappings.

`XDPoS_getConfig` and `getSigningTxCountByEpoch` are still absent (canonical has
`API.GetConfig` and `API.GetSigningTxCountByEpoch` in `XDPoSChain/consensus/XDPoS/api.go`,
plus web3ext mappings).

### 6.11 EIP-1559 RPC and gas-price query semantics diverge (Medium)

EIP-1559 RPC and gas-price query semantics diverge.

The expected behavior is to align RPC/gas-price behavior or document intentional
deviations; add tests for London→EIP-1559 windows and tier-fork transitions.

`eth_baseFee` exists only in this port and returns non-nil pre-fork via `IsLondon`
+ `CalcBaseFee`; `eth_gasPrice` adds `head.BaseFee` rather than canonical `BaseFeeForBlock(head + 1)`;
`eth_feeHistory` gates `nextBaseFee` on `IsLondon` (`processBlock` in `eth/gasprice/feehistory.go`);
pending-transaction baseFee uses `CalcBaseFee(config, current)` (`NewRPCPendingTransaction`
in `internal/ethapi/api.go`); `setFeeDefaults` gates on `IsLondon && head.BaseFee != nil`
and uses `head.BaseFee` (`setFeeDefaults` / `setLondonFeeDefaults` in
`internal/ethapi/transaction_args.go`, reached through `setDefaults`, not `CallDefaults`); `eth_simulateV1` gates on `IsLondon` and
`CalcBaseFee(config, parent)` (`simulator.processBlock` in `internal/ethapi/simulate.go`);
the gas-price oracle has no `GetMinGasPrice` clamp when `head.BaseFee == nil`; and
`params.TRC21GasPriceForBlock` never errors when `TIPTRC21FeeBlock` is nil
(`params/xdc_trc21.go`) whereas
canonical `GetGasPriceForTRC21` errors.

### 6.12 Network/reward RPC responses include extra legacy keys (Info)

Network/reward RPC responses include extra legacy keys.

The expected behavior is to document the compatibility schema or gate/remove legacy
keys per API compatibility decision; add response tests.

`NetworkInfo` carries legacy lowercase `networkId`, `xdcValidators`, `epoch`, `v2SwitchBlock`
in addition to canonical fields (`NetworkInfo` in `consensus/XDPoS/api_extended.go`),
and `AccountRewardResponse` carries legacy `rewards` in addition to `EpochRewards`/`Total`
(`API.GetRewardByAccount` in `consensus/XDPoS/api_extended.go`).
Canonical fields are present and `XDPoS_getSnapshot` matches at V2 heights, but strict
schema-equality checks and `--store-reward` consumers see extra keys. Field sets are
compared statically; runtime response values for V1 and V2 were not compared against a
live node.

### 6.13 V1 epoch-number RPC behavior diverges from canonical (Low)

V1 epoch-number RPC behavior diverges from canonical.

The expected behavior is to match canonical's error/result contract for V1 blocks and
cover the boundaries with vector tests.

`GetMissedRoundsInEpochByBlockNum` in `consensus/XDPoS/api_extended.go` synthesizes
metadata from `num - num%Epoch` for V1 blocks, while canonical
(`API.GetMissedRoundsInEpochByBlockNum` -> `XDPoS.CalculateMissingRounds` in
`XDPoSChain/consensus/XDPoS/XDPoS.go`) returns `not supported in the v1 consensus`.
`GetEpochNumbersBetween` returns the same error for any range starting at or before the
V2 switch, while canonical computes the switches for V1 ranges too (with its own 50,000
block limit and `begin > end` rejection, see 6.6). `GetBlockInfoByEpochNum` on V1 uses
the checkpoint formula `0` below epoch 2 else `Epoch*(epoch-1)` (matching canonical
`GetCheckpointFromEpoch` in `XDPoSChain/internal/ethapi/api.go`), whereas canonical
`GetBlockInfoByEpochNum`/`CalculateBlockInfoByV1EpochNum` uses `epoch*Epoch+1` and errors
for epochs not yet reached. `consensus/XDPoS/api_epoch_v1_19639_test.go` covers only the
checkpoint formula for epochs {0, 1, 2, 5}.

## 7. Security, tooling, and tests

### 7.1 Missing regression tests for RPC auth, web3ext, and XDPoS JSON keys (Low)

Missing regression tests for RPC auth, web3ext, and XDPoS JSON keys.

The expected behavior is to add tests.

No test covers `XDPoS_propose`/`AdminAPI` endpoint authentication; no `internal/web3ext`
mapping test. Top-level unknown-chain-config-key tests exist (`core/genesis_fork_keys_new_api_test.go`,
`params/genesis_fork_keys_test.go`), but there are no tests for nested `xdpos`/`v2`
unknown keys or the `foundationWalletAddr`/`foudationWalletAddr`/`tipUpgradeRewardBlock`
aliases; `params/config_xdc_compat_test.go` only exercises `CheckXDCCompatible`.

### 7.2 Miner TIPUpgradePenalty cadence is not implemented (Medium)

Miner TIPUpgradePenalty cadence is not implemented.

The expected behavior is to implement the cadence before claiming parity on Apothem/devnet.

`miner/xdpos_worker.go` has `TODO(#922)` at the `XdcWorker.broadcastSigningTx` call for
`MinimumSigningTx`/`LimitPenaltyEpoch` cadence. The fork is not future on registered
networks: mainnet leaves `TIPUpgradePenaltyBlock` unset (nil), while Apothem
(`83,600,000`, `XDCApothemChainConfig`) and devnet/devnet551 (`50,000`,
`XDCDevnetChainConfig`/`XDCDevnet551ChainConfig`) already activate it.

### 7.3 XDCx/XDCxlending services are stubs (Medium)

XDCx/XDCxlending services are stubs.

The expected behavior is to port the services or track explicitly as an excluded
feature.

`XDCx` in `XDCx/XDCx.go` and `XDCxlending` in `XDCxlending/XDCxlending.go` are stubs
returning nil;
no service integration tests exist.

### 7.4 `consensus/XDPoS/engines/engine_v1` package is absent and V1 logic is inlined (Info)

`consensus/XDPoS/engines/engine_v1` package is absent and V1 logic is inlined.

The expected behavior is to provide a compatibility package/shim or document the
divergence and ensure V1 parity tests cover the inlined paths.

This port has only `consensus/XDPoS/engines/engine_v2` (plus `common.go`); V1 logic
is inlined in `consensus/XDPoS/xdpos.go`, `eth/hooks/engine_v2_hooks.go`, `consensus/XDPoS/double_validation.go`,
and `consensus/XDPoS/reward.go`. External tools/tests importing `engine_v1` fail
to build, and future canonical V1 fixes require manual porting.

### 7.5 ERA archival tooling is not adapted for XDC (Medium)

ERA archival tooling is not adapted for XDC.

The expected behavior is to add XDC ERA checksums/network presets and `cmd/era` chain-config
support, with round-trip tests.

`internal/era/eradl` embeds only `checksums_mainnet.txt` and `checksums_sepolia.txt`;
`cmd/geth` `downloadEra` recognizes only Mainnet/Sepolia (Hoodi is unsupported),
`importHistory` preset
switch only maps ETH networks, and the block-rendering path in `cmd/era/main.go` hardcodes
`params.MainnetChainConfig`.
r19 made XDC network names hyphen-free (`xdc`, `apothem`, `xdcdevnet`, `xdcdevnet551`),
so ERA filename parsing works again, but XDC checksums/presets and full download/import/verify
support remain missing.

### 7.6 Retained upstream tools are not XDC-aware (Low)

Retained upstream tools are not XDC-aware.

The expected behavior is to add XDC network mappings or mark these tools unsupported
for XDC and add guards/documentation.

`ethFilter` in `cmd/devp2p/nodesetcmd.go` builds static ForkID filters only for ETH
Mainnet/Sepolia/Hoodi; `parseBootnodes` in `cmd/devp2p/discv4cmd.go` defaults to
`params.MainnetBootnodes`; `getChainConfig` in `cmd/keeper/chainconfig.go` maps only ETH
chain IDs; workload setup in `cmd/workload/testsuite.go` resolves ETH history policies;
`cmd/era/main.go` hardcodes mainnet config. `cmd/geth` has XDC flags,
but these retained tools inherit ETH defaults.

### 7.7 Beacon/blsync configuration remains ETH-only without an explicit XDC guard (Info)

Beacon/blsync configuration remains ETH-only without an explicit XDC guard.

The expected behavior is to document beacon/blsync as non-XDC and add an explicit
guard where feasible.

`beacon/params/networks.go` defines only Mainnet/Sepolia/Hoodi light configs and
checkpoints; XDC has no beacon chain/`LightConfig`, and beacon/ `blsync` paths do
not explicitly reject or document XDC genesis. Normal XDC nodes are unaffected, but
invoking beacon light sync on XDC fails or misconfigures.

### 7.8 No committed full-history replay evidence for mainnet/Apothem (Medium)

There is no committed full-history replay evidence for mainnet or Apothem.

The expected behavior is to run and commit a full `--syncmode full` genesis replay
covering the V1→V2 switch, pre-EIP-1559 V2 ranges, XDCx/lending historical windows, and
XDC-12 epoch switches.

`consensus/XDPoS/state_root_vectors_test.go` holds only sparse mainnet vectors and the
Apothem genesis; `TestStateRootVectors_Live` is a TODO gated on `XDC_CHAIN_DB`.
`TestCrossClientVectors_Remote` in `consensus/XDPoS/cross_client_vectors_test.go` is a
TODO stub that only logs. `cmd/xdc-replay/main.go` reports
"CI mode not yet implemented - fixture system pending". `core/xdc_sync_opts.go:74`
references `scripts/replay-parity.sh`, but no `scripts/` directory exists. The only
replay record is the private-test-network gap-repair run in `REMEDIATION.md`, and
`AUDIT.md` defers a full replay until a mainnet fork-boundary replay passes.

## 8. Items needing runtime confirmation or canonical reference

These are not fully settled by static inspection; each needs a test run,
fuzz/race run, live-node sampling, or a defined baseline.

### 8.1 Historical header RLP/hash byte compatibility

The local encoding tests pass (`TestHeaderTimeRLPCompatibility`,
`TestHeaderHashWithTime`, `TestXDC978HeaderJSONRoundTrip`), but the cross-client vector
suite cannot prove compatibility: `TestCrossClientVectors_ExtractAddresses` passes, the
`TestCrossClientVectors_VoteSigHash` vectors have empty expected values
("expected sigHash not yet populated — run reference node to fill"), and
`TestCrossClientVectors_Remote` is a TODO stub that logs and sends no RPC even when
`CROSS_CLIENT_RPC` is set. Prove byte/hash parity against a real canonical node or
populate the vectors.

### 8.2 Post-backfill tx-lookup completeness

`InsertReceiptChain` in `core/blockchain.go` does not write tx lookups; its comment says
indexes are created once sync finishes. `newTxIndexer` (`core/txindexer.go`) resumes from
`ReadTxIndexTail`, skips XDC snapshot gap placeholders with `xdcGapSkipTail`, and has a
repair path covered by `core/txindexer_test.go` (`TestTxIndexer`, `TestTxIndexerRepair`,
`TestTxIndexerReport`, ethash simulation only). No test covers an XDC snap/fast
backfill followed by crash/restart; verify with an integration run.

### 8.3 Data-race freedom

`x.lock`/`x.signLock` exist on the V2 engine, but no full `-race` audit of
round/lock/pool/cache/signer paths was run; run `go test -race` on the full suite or the
relevant packages.

### 8.4 Stale test expectations copied from older geth versions

Not decidable as written: it needs a defined baseline (for example `/home/me/geth`
master or a canonical version) and a rule for what makes an expectation stale; then test
vectors can be diffed against canonical data.
