---
status: accepted
---

# Enforce `0 < gap < epoch` in `params` and `core`

> Ported from `dev-upgrade`; remaining references to deleted backfill, hydration, startup paths, old fixture names, PR/issue references and unmarked line references record the original change. Line numbers marked "as of dev-upgrade `<sha>`" are a snapshot of the live `dev-upgrade` head at that revision. In `new-xdc`, ADR-0008 defines the geth startup flow and static validation table.

## Context

`params.XDPoSConfig` carries the two fields every XDPoS engine derives its checkpoint and snapshot heights from - `Epoch` and `Gap` (`params/config_xdpos.go:46,49`). `params` itself enforced no relation between them. `CheckConfigForkOrder`'s only `Epoch`-related check was the inline `SwitchBlock % Epoch` alignment, skipped when `Epoch == 0` (`params/config.go:783` before this change; it now lives in `CheckSwitchBlockAlignment`, declared in `params/config_xdpos_schedule.go:201` and called at `params/config.go:846`; line numbers as of dev-upgrade `f731b1da0e`). At the time of this decision both engine constructors papered over a missing `epoch`: `consensus/XDPoS/XDPoS.go:86-88` rewrote `Epoch == 0` to `900` in place, mutating the caller's config, and `consensus/XDPoS/engines/engine_v1/engine.go:94-97` did the same on a copy. Both rewrites are gone now; see "The single judgement" below.

A schedule outside the range the engines were written for reaches runtime and changes what a historical block verifies against. Core's two gap predicates disagreed on `Gap == Epoch`: `isGapBlockNumber` accepted it (`num%Epoch == Epoch-Gap`, which is zero there) while `isNextEpochGapBlock` refused it (`Gap >= Epoch`). They are merged now, and `Gap == Epoch` designates no gap block (`params.XDPoSConfig.IsGapBlock`, `params/config_xdpos_schedule.go:117`); `isNextEpochGapBlock` no longer exists. For `Gap > Epoch`, `Epoch-Gap` wraps to a value the modulo cannot reach, so `isGapBlockNumber` reports no gap block at all, while the v1 engine still walks `Gap` blocks back from an epoch checkpoint (`consensus/XDPoS/engines/engine_v1/engine.go:1076-1081`, inside `getSignersFromContract`) and looks for a snapshot at a height core no longer reports. Inside the bound the two predicates could not disagree: for `0 < Gap < Epoch`, `(number+Gap)%Epoch == 0` holds exactly when `number%Epoch == Epoch-Gap`, which is why the `gap != 0` and `gap <= epoch` conjuncts core's predicates carried before this change could not have matched a schedule a node can hold. Line numbers in this paragraph are as of dev-upgrade `f731b1da0e`.

#2822 put a core-side gate in front of the four places a config enters a chain. `params` owns the fields the bound talks about, so the rule is declared there as well: `CheckConfigForkOrder` now validates the schedule, which reaches every caller of that function, while core keeps its earlier gate for the paths that see `Epoch == 0` before `XDPoS.New` judges it.

## Decision

A chain config that declares an XDPoS section must satisfy

```
0 < gap < epoch
```

rejecting `Gap == 0`, `Gap == Epoch`, `Gap > Epoch` and `Epoch == 0` alike. `Epoch == 0` is subsumed: no `gap` satisfies `0 < gap < 0`.

The rule is one method, `(*XDPoSConfig).CheckSchedule()` in `params`, called at the end of the `XDPoS` block of `ChainConfig.CheckConfigForkOrder` just before the `SwitchBlock % Epoch` alignment check. The order is load-bearing: the bound proves `Epoch >= 2`, so the alignment check divides by an epoch that cannot be zero and drops the `Epoch != 0` short-circuit it used to carry. The trade is precedence - the `ErrMissingForkSwitch` checks for the `V2` section still run first, but a config that is both out of bound and misaligned now reports the schedule instead of `ErrWrongForkSwitchOrder`. A nil receiver is a config without an XDPoS section, which is not an XDPoS chain, and is accepted.

### Enforcement points

Under the new-xdc geth flow (ADR-0008):

- `CheckConfigForkOrder` in `params` calls `CheckSchedule` at the end of the XDPoS block before the switch-block alignment check; every caller inherits the judgement.
- `Genesis.Commit` (`core/genesis.go`) calls `CheckConfigForkOrder` and then the core `checkXDPoSSchedule` gate (`core/xdpos_schedule.go`); this covers `Genesis.Commit`/`MustCommit`, the empty-database path of `SetupGenesisBlockWithOverride`, and `XDC init`.
- `SetupGenesisBlockWithOverride` and `LoadChainConfig` (`core/genesis.go`) validate the stored/resolved config as part of the new-xdc adaptation. Upstream v1.17.11 validates only `SetupGenesisBlockWithOverride` (line 397); `LoadChainConfig` returns the stored config without calling `CheckConfigForkOrder`, so the port must add the gate there for read-only resolvers.
- XDC opens through `NewBlockChainResolved` fed by the single `SetupGenesisBlockWithOverride`/`LoadChainConfig` resolution and so inherits that gate, while non-XDC default `NewBlockChain` keeps the upstream Setup call; upstream v1.17.11 has no `NewBlockChain*Resolved`, dev-upgrade adds `NewBlockChainResolved`.
- `XDPoS.New` (`consensus/XDPoS/XDPoS.go`) calls `CheckConfigForkOrder` without repairing a missing epoch; `XDPoS.NewFaker` does not validate, by decision (`#2743`).
- The removed dev-upgrade `setupGenesisBlock`, `loadChainConfigInternal` and backfill paths are not gates in new-xdc (ADR-0008). The rule remains a startup invariant: a violating config fails startup rather than being served.

The rule is a startup invariant, not a runtime guard: a violating config is not warned about and then served, it does not start.

### The single judgement

The rule is consumed through five methods on `(*params.XDPoSConfig)`:

- `GapTrigger()` returns the height inside the epoch at which the gap block falls (`Epoch - Gap`) and whether the schedule designates one at all. It is the GLOSSARY's **gap trigger**; the config field `Gap` remains the **gap offset**, the distance from the gap block to the epoch switch.
- `GapBlockNumber(number)` returns the gap block that governs the epoch containing `number`. It steps back from the epoch start, so the height lies in the previous epoch; an epoch that starts no farther than `Gap` into the chain answers `(0, true)`, the chain-start fallback.
- `IsGapBlock(number)`, `IsSameEpoch(first, second)` and `IsLendingLiquidationBlock(number)` answer the three height questions block production and block import share.

Every predicate is total over a config that never passed a gate: an out-of-bound schedule answers false or `ok=false` instead of dividing or wrapping, and `CheckSchedule` remains the only judgement that rejects. `Gap == Epoch` is the one shape whose verdict the predicates changed - it now designates no gap block, so `isGapBlockNumber` and `isNextEpochGapBlock` became the same predicate and the second was deleted - and the guard that used to be written at each call site (an `Epoch == 0` check, a `Gap >= Epoch` check, a wrapped `epoch-gap`) is written once, in `GapTrigger`. `repairGapCandidates` keeps its own guard: its offset drives the startup snapshot repair rather than a height predicate, and `#2743` asked for it to stay.

### Error contract

`params.ErrInvalidEpochGap = errors.New("invalid XDPoS schedule")` is declared next to `CheckSchedule`, which returns it; `core.ErrInvalidEpochGap` is an alias of the same value. Every message starts with the sentinel text and then names the shape it found, because the rejected shapes need different answers - an unset epoch has to be supplied, an epoch of one cannot satisfy `1 <= gap < epoch` at all, and `Gap == Epoch` is the only rejected shape whose trigger still matches a height:

```
invalid XDPoS schedule: XDPoS.Epoch is unset, so no gap block fits (want 1 <= Gap < Epoch)
invalid XDPoS schedule: XDPoS.Epoch 1 leaves no gap block (want Epoch >= 2 so that 1 <= Gap < Epoch is satisfiable)
invalid XDPoS schedule: XDPoS.Gap 900 puts the gap trigger on the epoch switch block, which would have to consume the candidate set it samples (want 1 <= Gap < Epoch)
invalid XDPoS schedule: XDPoS.Gap 901 designates no gap block inside XDPoS.Epoch 900 (want 1 <= Gap < Epoch)
```

This is a deliberate departure from the single generic message `#2742` proposed (`ErrInvalidEpochGap = errors.New("invalid epoch/gap")`, one message printing both values): the four shapes need four different operator answers, and knowing which shape was hit is worth more than one sentence. The sentinel value itself is unchanged from what `#2822` put in `core`, so this change widens where it is produced rather than renaming it.
Callers and tests match with `errors.Is`; each tier's string is asserted in `params`, so the tiers cannot collapse back into one message unnoticed. `cmd/utils.FormatChainConfigError` appends the operator-facing recovery hint to this error, so the fatal messages at startup point at the same remedy as the Migration section below, whichever gate produced it.

### What stays outside the gates

`consensus` used to be untouched by decision; that half is implemented now. A few callers still keep their own handling outside the gates:

- `consensus` now does what `#2743` decided. Both epoch rewrites are gone (`consensus/XDPoS/XDPoS.go` no longer mutates the caller's config, `engine_v1/engine.go` no longer mutates its copy), `XDPoS.NewFaker` no longer calls `CheckConfigForkOrder`, `getSnapshot` refuses an unset epoch with a plain error instead of dividing, and `repairGapCandidates` keeps the guards `#2743` told it to keep. `engine_v1`'s `% Epoch` family is still `#2744`. Only a caller that builds `engine_v1.New` directly, without the wrapper, or the faker path (`XDPoS.NewFaker`'s `engine_v2.NewFaker`), skips validation; `engine_v2.New` judges the schedule through `CheckSchedule`.
- Core's gap judgement is one predicate now: `isGapBlockNumber` delegates to `params.XDPoSConfig.IsGapBlock`, `isNextEpochGapBlock` is deleted, and `Gap == Epoch` is no longer accepted by either. The delegated predicate answers false for every out-of-bound shape, so the guards the old expressions carried (`Epoch != 0` before the modulo, `Gap >= Epoch` before the subtraction) live in one place and the two callers cannot drift apart.
- `cmd/puppeth` judges the gap bound and the switch-block rule through `CheckSchedule` and `CheckSwitchBlockAlignment` and returns their errors verbatim, so a node starting on the generated genesis reports the same message for those two rules. The prompt keeps its own floors only where the bound cannot be judged yet: a negative gap, which has no uint64 spelling, and an epoch below 2, which has to be refused before a gap is chosen because the template's gap is still in place. A typed zero is read as unspecified and replaced with the epoch's default (`interactiveGapDefault`), so the interactive path never hands the bound a zero gap: that shape is reported only for a config built elsewhere. `CheckSwitchBlockAlignment` is the one statement of the v2 switch-block rule - `CheckConfigForkOrder` reaches it too - which is what lets the wizard judge the answer at the prompt instead of after the genesis contracts have been deployed. The wizard refuses a negative switch block as well: `V2.SwitchEpoch` is a uint64 and `SwitchEpochFor` cannot represent the derived epoch, so that spelling survives only in a hand-written genesis, where the alignment rule judges the block by its absolute value. Nothing validates that pair - `CheckConfigForkOrder` aligns the block to the epoch and compares no switch epoch - so the wizard stores the quotient `SwitchEpochFor` derives from the final switch block rather than a second copy of the division: a block typed at the prompt and the epoch that has to divide it cannot describe different schedules, and a hand-written `switchEpoch` that disagrees is corrected rather than refused.
- `eth/downloader`'s gap-block cut (`splitBlocksForVerification`) takes its trigger from `GapTrigger`; its `Epoch == 0` early return stays, because the two `% Epoch` uses below depend on it. A schedule that designates no gap block - `Gap == Epoch` included, which used to cut after every epoch switch - produces no gap cut; the epoch-switch cut still applies to every schedule.
- `eth/downloader`'s `gapPivotNumbers` (`eth/downloader/downloader.go:354`) asks `GapTrigger` (`:359`), so `Epoch == 0` is one of the shapes that return nil rather than the only one; the height formula is unchanged. `#2743` recorded that site as unguarded, which the code contradicts.
- `eth/downloader`'s `processFullSyncContent` (`eth/downloader/downloader.go:2171`) batches through `flushAtBoundary` (`:2163`): an unset epoch imports the batch whole instead of reading a modulo by zero, an epoch that is set keeps its epoch boundaries whether a gap block exists, and the gap boundary is added only when `GapTrigger` designates one.
- `setHeadBeyondRoot`'s warning (`core/blockchain.go:1106`, warning at `:1117-1122`) fires for exactly the schedules the gap predicate cannot match - an unset epoch, `Gap == 0`, and `Gap >= Epoch` (`Gap == Epoch` included, which used to match every epoch switch) - because in all of them the rewind deletes no snapshot and the leftovers leak. All of them are refused at startup, so only a config installed after startup reaches the warning; the leftovers are keyed by block hash, so they are never loaded again - a leak, not a wrong answer. Line numbers in the three bullets above are as of dev-upgrade `f731b1da0e`.

Node startup paths that open a chain (`cmd/utils.MakeChain`, `eth.New`) resolve the config before building the engine and reach the gates there.

## Consequences

### Migration

A chain config that violates the bound - including a non-Localnet custom chain that declares `XDPoS` but omits `epoch`/`gap` and keeps `0/0` - now fails at startup instead of having `epoch` defaulted to `900`. The rejection comes from whichever gate runs first: core's earlier one on the chain-open paths, the `params` one inside `CheckConfigForkOrder` everywhere else.

`XDPoS.New` no longer repairs anything: it calls `CheckConfigForkOrder`, and a config with an unset `Epoch`, whether `Gap` is zero, is refused there with `ErrInvalidEpochGap` (`ErrMissingForkSwitch` when `XDPoS.V2` is missing too, which is judged first). `engine_v1.New` still does not call `CheckConfigForkOrder` and stays unaffected; `NewFaker` no longer validates either.

A stored config is validated again on the next start: an already-running non-compliant private chain keeps running until then, and then refuses to start. With a head above genesis, the setup path runs the always-refuse `CheckXDCCompatible` pre-check (U03-060, adopting audit `00a46a583`) before geth `CheckCompatible` when `head.Number != 0`: it returns a plain error with no `ConfigCompatError`, no rewind and no routing through the four-value `--chain-config-mismatch-policy` when a passed XDC fork block in its comparison table changes (the XDC fork fields and block-number fields it covers), when a stored non-zero `XDPoS.Epoch` or `Gap` changes, when the XDPoS V2 switch block changes, or when a V2 config of an already-passed round (`round <= head - SwitchBlock`) changes; only fields set (non-nil or non-zero) in the stored config are compared, and the audit-only `V2.BALSealBlock`/`V2.RoundSkipTCBlock` fields are not introduced. A stored non-zero non-compliant `Epoch`/`Gap` (for example `Gap >= Epoch` or `Epoch == 1`) therefore cannot be repaired in place by the mismatch policy: `update-config-only`, `rewind-and-update`, `ignore-mismatch` and `exit` never run, `XDC init` fails on the pre-check plain error, and the node must be re-initialised from genesis with the corrected config in a fresh datadir.

A stored `Epoch`/`Gap` of zero or absent (the `0/0` omitted shape) is skipped by `CheckXDCCompatible` because only stored non-zero values are compared. Such drift reaches geth `CheckCompatible`'s `XDPoS.Epoch`/`Gap` `ConfigCompatError` and enters the four-value policy: `XDC init` fails immediately on `compatErr` without entering policy branches; on a writable start with the corrected config, `--chain-config-mismatch-policy=update-config-only` persists the corrected config without moving the head, `exit` (the default) fails before write/rewind, and `rewind-and-update` rewinds to the compatibility error's `RewindToBlock`/`RewindToTime` target (the geth `ConfigCompatError` fields; dev-upgrade's type carries a single `RewindTo`) before writing the corrected config. `ignore-mismatch` warns and uses the new config in memory without writing or rewinding. `docs/upgrade.md` must document the policies in full.

Read-only commands hit the same gates: the read-only resolvers call `CheckXDCCompatible` and `CheckCompatible` as well, so an `XDC db`-style tool refuses a database whose stored schedule is refused by the pre-check or reports a compatibility error instead of opening it. The policy path for stored zero `Epoch`/`Gap` is a writable operation - supply the corrected config and start a node once, after which the read-only tools work again; stored non-zero non-compliant values require the fresh-datadir resync above.

### Test fixtures

The fixtures this change had to migrate are synthetic setups whose subject is not the schedule:

- `core/blockchain_epochswitch_test.go`, `core/blockchain_reorg_checkpoint_test.go`, `core/blockchain_knownblock_test.go`: `Epoch=3, Gap=1`, shared through one fixture, so the config is inside the bound from construction to teardown - the faker, the genesis and the chain are all built from it and nothing is rewritten afterwards. The short epoch puts the epoch switch blocks inside the chain, which puts gap blocks there too, so the genesis seeds the voting contract with the fixture's masternode set: the refresh a gap block owes then runs on that set instead of stopping the node on an empty one.

The fixtures the bound also touched were migrated by #2822 (`a333026be4`) and are unchanged here: `eth/api_backend_test.go` and `ethclient/simulated/backend_finalized_test.go` open their chain on `Epoch=2, Gap=1, SwitchBlock=-2` (`-2` is a multiple of `2`, and the alignment check takes the remainder on the `big.Int`, so the sign does not matter; block 0 is still above the switch), `miner/worker_test.go` declares `900/450`, and `core/genesis_load_test.go` / `core/genesis_compat_test.go` use `Epoch=2, Gap=1` with `V2.SwitchEpoch` keeping the `SwitchBlock / Epoch` relation. The ethclient file also installs `Epoch=10, Gap=5, SwitchBlock=-1` through `SetChainConfig` in one test; that path does not reject: `SetChainConfig` runs `CheckSchedule` only to log an error, and does not check the switch-block alignment, so neither the bound nor the alignment rejects it.

## Considered options

- **Enforce in `params.CheckConfigForkOrder`.** Rejected then, adopted now. The original objection was that `params` also evaluated candidate configs during backfill and droppable-slot checks, and that `XDPoS.New` repaired `Epoch == 0` before calling it. Both the backfill mechanism (ADR-0008) and the droppable-slot repair-hint machinery (including its `skipXDPoSSchedule` probe; plan §5.5.4) are removed in new-xdc, `XDPoS.New` no longer repairs the epoch, and core's gate rejects `Epoch == 0` before the constructor runs, so the `params` rule is a second gate rather than the only one; the removed paths no longer affect diagnostics.
- **Enforce in `newBlockChain` only.** Rejected: every node startup path builds the engine first, so the bound would only see the rewritten `900`.
- **Warn and continue.** Rejected: the schedule is consensus-critical, and a chain with `Gap == Epoch` cannot verify its history consistently.
- **`0 < gap <= epoch` (admit `Gap == Epoch`).** Rejected: `Gap == Epoch` puts the gap trigger on the epoch switch block, which would have to consume the candidate set it samples. Core's predicates now agree on calling it "no gap block", but the schedule is still one the engines cannot serve.
- **Add a test-only bypass instead of migrating fixtures.** Rejected: it would leave a production field that exists only for tests.

## Supersedes PR #2560

Branch `reject-invalid-gap-schedule` = PR #2560 (closed unmerged, 2026-09-13) implemented "reject an unusable gap schedule at every entry point" in `params`, with `CheckConfigForkOrderWithEpochDefault(defaultEpoch)` validating a filled-in clone. This change keeps the hard-reject answer but places the gate in `params` and `core`, where it runs both inside `CheckConfigForkOrder` and before the engine is built. The predicate family is absorbed from that branch (`GapOffset` is now `GapTrigger`; `GapBlockNumber`, `IsGapBlock`, `IsSameEpoch` and `IsLendingLiquidationBlock` landed under their own names), while the default-epoch architecture (`DefaultXDPoSEpoch`, `EpochFilledByEngine`) is not adopted.

## Out of scope

- `engine_v1`'s unguarded `% Epoch` sites, tracked in `#2744`.
- Comparing `XDPoS.V2.SwitchEpoch` with `SwitchBlock / Epoch` on the node side (A5). The puppeth wizard derives the pair with `SwitchEpochFor` into the genesis it writes, and `CheckSwitchBlockAlignment` now refuses a positive block whose quotient no uint64 can hold, but nothing verifies a stored `SwitchEpoch` that a hand-written genesis or a template replacing `SwitchBlock` left stale.
- A `NewFakerWithError` variant that reports why a faker could not be built instead of returning nil (A6). The faker itself no longer validates.

The deferred items above and the per-site keep/delete table `#2743` asked for are covered by the pull request that carried this change; the table is reproduced in its description, and `#2940` closes with it.

`XDPoS.New` rejects every out-of-bound schedule - `Gap == 0`, `Gap == Epoch`, `Gap > Epoch` and an unset `Epoch` - and repairs nothing. `XDPoS.NewFaker` does not validate, by decision (`#2743`); `engine_v1.New` does not call `CheckConfigForkOrder` and stays outside both gates.
