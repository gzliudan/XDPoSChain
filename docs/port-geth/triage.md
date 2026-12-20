<!-- markdownlint-disable MD013 -->
# xdc-geth-audit Commit Triage and Placement Register

## 1. Inputs

- Remote URL: <https://github.com/XDCIndia/xdc-geth-audit.git>
- Local path: `/home/me/xdc-geth-audit`
- Branch: `main`
- Triage coverage head at this revision: `58dd0603abc51ede38a8a0772a3cb5647561cff9` (tracks live `main` dynamically; resolve the live head with `git -C /home/me/xdc-geth-audit rev-parse --verify main^{commit}`; comparisons/citations at this revision use the recorded head and never the worktree HEAD)
- Expected commit set (all 384 triage entries): `git rev-list 8f1cb1550562e2066276b9b815af025758e03926..main` in this repository (384 commits at coverage head `58dd0603a`), i.e. the 378 commits up to and including the earlier triage baseline row `5bf928f14` (377 before + the baseline row) (2026-12-16, uplift-r15) plus the 6 incremental non-geth commits in `5bf928f14..58dd0603a` (r16–r20; that range also carries 102 upstream geth commits pulled by the r16 uplift)

### 1.1 Reference Resolution Conventions

- Row-type meaning: `A:XDC` rows are adopted xdc-geth-audit behaviors; each row's short hash must be cited in `plan.md` or a unit doc (enforced by `check-ledgers.sh`). `A:DEV` rows whose hash appears only in this ledger are topic pointers to dev-upgrade's equivalent implementation (their `Unit NN` or `Uxx-xxx` text names the carrying unit); they are not per-commit review records.
- Every commit in the 384 entries below must resolve as a commit reachable from the live local `/home/me/xdc-geth-audit` `main` head (recorded triage coverage head at this revision `58dd0603abc51ede38a8a0772a3cb5647561cff9`).
- Work-repository references (`a59ef771b`, `ee58b1636`, `cad5b9fc244847f4f0c16913f5f0487524c4bf14`) are external work PR/branch commit identifiers and are **not** present in the local `xdc-geth-audit` history (`git cat-file -e` fails locally). They appear only in rationale/placement notes to document provenance and are excluded from local commit-resolution validation.
- Block heights and fork activation heights (for example `17579700`, `1782900`) are numbers, not commit hashes, and are excluded from commit resolution validation.
- Uplift source references (`29c771d2e2fa`, `0e0ab8a14056`, `d791d00f8d3a`, `c9091acea`, `50169c4608`) are XDCIndia/go-ethereum commits cited in the uplift rows; that repository is not checked out locally, so they are excluded from commit-resolution validation. Patch-ids (for example `a15e8c14008917aa32ffff4af798e4aeff4c8679`, shared by `248117d3a`/`37e83c361`) identify a patch, not a commit. Commits present in the local xdc-geth-audit object database only on fetched remote work branches outside `main` (for example `74cf39655` on `hacken/f-2026-19459-r2-empty-route-reinclusion`) are locally resolvable work-branch references classified under `plan.md` §7.1 class (2), not external work-repository references.
- Work PR/commit to local squash mapping (update this table whenever a new work reference is added):

| Work reference | Local squash commit in baseline | Disposition |
| :--- | :--- | :--- |
| work #2391 | `991b4716c` (r17) | `A:XDC` — Unit 16-110 |
| work #2393/#2392 | `6380cdb65` (r18) | `A:XDC` — Units 12-060/12-070 |
| work #2394 `a59ef771b` | squashed into `6480bc9a8` (r19) | Adopted (TD backfill anchor fallback); Units 03-050/11-060/16-070 |
| work #2395 `ee58b1636` | squashed into `6480bc9a8` (r19) | Adopted (no-`-` XDC network name rename; the ERA read-back test was not squashed locally and is delivered as a new-xdc test in U16-070); Units 03-050/16-070 |
| work PR #2396 (`cad5b9fc244847f4f0c16913f5f0487524c4bf14`) | squashed into `6480bc9a8` (r19); work commit absent locally | Candidate C-065, reviewed as not implemented and recorded (§3, §5.4.3) |
| work main r20 | `58dd0603a` | `M:META` audit-only uplift |

## 2. Classification Criteria

- Master plan: [plan.md](plan.md)
- Reference `xdc-geth-audit/{AUDIT.md,REMEDIATION.md}`
- "Approval item NNN" and candidate `C-NNN` use the same numbering; see the index in [§3 Individual Approval Item Index](#3-individual-approval-item-index).

### 2.1 Classification and Rationale Codes

All 384 commit records use the uniform four-part format `- MM-DD`, hash, `classification:rationale code`, and `— rationale and placement notes` (see the ledger below).

| Classification | Meaning                                                                                                                                                |
| :------------- | :----------------------------------------------------------------------------------------------------------------------------------------------------- |
| A              | Adopt/port: required for implementation in the new tree, accepted by an existing plan decision, or already covered by a task                           |
| B              | Do not port: behavior or mechanism does not enter the new tree                                                                                         |
| C              | Candidate for separate approval: pending approval, already merged into candidates awaiting approval, or reviewed and not implemented                   |
| M              | Non-implementation: metadata such as CI, uplift, merge, audit documents, baseline records, or already included in upstream geth; no new implementation |

| Rationale code | Applicable classification | Meaning                                                                                                                                    |
| :------------- | :------------------------ | :----------------------------------------------------------------------------------------------------------------------------------------- |
| DEV            | A                         | dev-upgrade already has an equivalent implementation/test, or dev-upgrade is the source of truth for behavior                              |
| XDC            | A                         | XDC-specific adaptation, dual-track isolation, new-stack sync/log index hardening, or a decided compatibility behavior                     |
| XGA            | B                         | xdc-geth-audit-specific mechanism, or semantics inconsistent with dev-upgrade/geth and therefore not ported                                |
| STACK          | B                         | Not applicable to the new-stack architecture (e.g., legacy NodeData fast sync)                                                             |
| POLICY         | B                         | Explicitly not ported by scope/policy (privacy removal, generic non-XDC changes, legacy freezer compatibility, default snap choices, etc.) |
| CAND           | C                         | Candidate pending approval, or a contemporaneous/duplicate commit already merged into candidates awaiting approval                         |
| REJECT         | C                         | Candidate reviewed and not implemented (e.g., C-020/C-033)                                                                                 |
| UPSTREAM       | M                         | Already included or satisfied in upstream geth v1.17.11                                                                                    |
| META           | M                         | Metadata such as repository maintenance, CI, uplift, merge, audit-only, baseline records                                                   |

Mixed commits are classified by their primary disposition: when a commit contains adopted/actionable parts plus candidate/not-ported sub-items, it is classified as A and the sub-items are noted in the description (`80ebf6ca5` XDC-HUNT-39 and XDC-HUNT-41, and `6480bc9a8` work #2394/#2395 are classified as `A:XDC`; their related candidates C-066/C-065 appear in §3; work-reference to local-squash mapping is recorded in §1.1). Among the current 384 entries, `C:REJECT` has 3 (`eab5fd9c9`/`8866a463e`/`703f25818`, corresponding to candidates C-020/C-033 reviewed as not applicable), and `C:CAND` has 0; C-065 in §3 is recorded as "Not implemented" with no local commit line and therefore has no `C:REJECT` entry.

Classification totals (at coverage head `58dd0603a`, 2026-12-20, checked line by line against the 384 entries): `A:DEV` 134, `A:XDC` 87, `B:XGA` 93, `B:POLICY` 18, `B:STACK` 3, `C:REJECT` 3, `C:CAND` 0, `M:META` 45, `M:UPSTREAM` 1 (total 384).

Validation rules (run from the plan branch worktree root; the shared script covers triage together with ledger and task-dependency checks):

```bash
docs/port-geth/check-ledgers.sh
```

The script checks that the recorded triage coverage head equals the live `/home/me/xdc-geth-audit` `main` head, derives the expected commit set as `git rev-list <geth v1.17.11 baseline>..main` (384 commits at this coverage head), verifies set equality with the classified entries, recomputes and checks the classification totals line, checks that zero triage entries are unclassified (ledger classification format and totals are checked separately by the ledger section of the script), that all classified commits resolve in the local audit repository, and that the hashes in the §3 candidate table resolve too (the documented external work-PR commit `cad5b9fc244847f4f0c16913f5f0487524c4bf14` excepted). The same script also checks author dates, same-as/same-patch-id/same-policy resolution, task-ID existence for C-table and triage Unit/Uxx-xxx references, A:XDC hash citations in plan.md and unit docs, plan §6.3.2 explicit anchors, rationale and upstream-anchor assertions, the docs/adr/README.md index/gaps, the GLOSSARY.md link note, and CJK/full-width characters in English deliverables.

When `main` advances, append and hand-triage every new non-geth commit in `<previous coverage head>..main`, update the coverage head/counts, and rerun `docs/port-geth/check-ledgers.sh` before any plan revision, U# start, U# merge into `new-xdc`, or milestone acceptance; there is no pinned xdc-geth-audit snapshot to keep beyond the recorded coverage head at this revision.

- 07-27 `47a07c6d6` M:META — Do not port: xdc-geth-audit repository CI cleanup; do not port. Project workflows are adapted from dev-upgrade's own versions as the source (Unit 01)
- 07-27 `8d88c9f15` M:META — Do not port: xdc-geth-audit repository CI cleanup; do not port. Project workflows are adapted from dev-upgrade's own versions as the source (Unit 01)
- 07-27 `991c3c7f1` M:META — Do not port: xdc-geth-audit repository CI cleanup; do not port. Project workflows are adapted from dev-upgrade's own versions as the source (Unit 01)
- 07-28 `02ae4294b` A:DEV — dev-upgrade already has equivalent block type/header/parameters; port in Unit 02 and Unit 03
- 07-28 `099cc9575` A:DEV — dev-upgrade already has equivalent miner/node/CLI; port in Unit 10 and Unit 16
- 07-28 `16073720e` A:DEV — dev-upgrade already has equivalent genesis/XDCx stub; port in Unit 07 and Unit 08
- 07-28 `1822042df` A:DEV — dev-upgrade already has equivalent miner/node/CLI; port in Unit 10 and Unit 16
- 07-28 `1ab015a88` A:DEV — dev-upgrade already has corresponding engine tests; port in Unit 06
- 07-28 `25e5a9b8b` A:DEV — dev-upgrade already has equivalent genesis/XDCx stub; port in Unit 07 and Unit 08
- 07-28 `2fa0e1844` A:DEV — dev-upgrade already has equivalent contract bindings; port in Unit 08
- 07-28 `2fe997409` A:DEV — dev-upgrade already has equivalent XDCx/lending services and integration tests; port in Unit 08 and Unit 09
- 07-28 `32c27083c` A:DEV — dev-upgrade already has equivalent XDPoS V1/V2 engine implementation; port in Unit 06
- 07-28 `3a85819ef` M:META — No implementation
- 07-28 `3dbe224d5` A:DEV — dev-upgrade already has equivalent system contract wrappers; port in Unit 08
- 07-28 `476ddaecf` A:DEV — dev-upgrade already has equivalent miner/node/CLI; port in Unit 10 and Unit 16
- 07-28 `48d524014` A:DEV — dev-upgrade already has equivalent XDCx/lending services and integration tests; port in Unit 08 and Unit 09
- 07-28 `4cc6d77d2` A:DEV — dev-upgrade already has equivalent genesis/XDCx stub; port in Unit 07 and Unit 08
- 07-28 `51fcc5f91` A:DEV — dev-upgrade already has equivalent core integration; port in Unit 07 and Unit 09
- 07-28 `52ba8de17` M:META — No implementation
- 07-28 `592bf2da4` A:DEV — dev-upgrade already has equivalent XDPoS V1/V2 engine implementation; port in Unit 06
- 07-28 `60f2a1872` A:DEV — XDC-specific sync/legacy protocol behavior is implemented in Units 12 and 13 according to dev-upgrade; do not copy xdc-geth-audit's own syncer implementation; port in Unit 12 and Unit 13
- 07-28 `66d9c2420` A:DEV — dev-upgrade already has equivalent XDPoS V1/V2 engine implementation; port in Unit 06
- 07-28 `696526d61` A:DEV — dev-upgrade already has equivalent contract bindings; port in Unit 08
- 07-28 `6cfba6933` A:DEV — dev-upgrade already has equivalent XDCx/lending services and integration tests; port in Unit 08 and Unit 09
- 07-28 `7104488b0` A:DEV — dev-upgrade already has equivalent system contract wrappers; port in Unit 08
- 07-28 `726750336` M:META — No implementation
- 07-28 `7417f7427` M:META — No implementation
- 07-28 `8876e8c54` A:DEV — XDC-specific sync/legacy protocol behavior is implemented in Units 12 and 13 according to dev-upgrade; do not copy xdc-geth-audit's own syncer implementation; port in Unit 12 and Unit 13
- 07-28 `9d47e2ed6` M:META — No implementation
- 07-28 `a6fa36881` M:META — No implementation
- 07-28 `aedce7298` A:DEV — dev-upgrade already has equivalent block type/header/parameters; port in Unit 02 and Unit 03
- 07-28 `b5cd88858` A:DEV — XDC-specific sync/legacy protocol behavior is implemented in Units 12 and 13 according to dev-upgrade; do not copy xdc-geth-audit's own syncer implementation; port in Unit 12 and Unit 13
- 07-28 `c19abc923` A:DEV — dev-upgrade already has corresponding engine tests; port in Unit 06
- 07-28 `d38fe384a` A:DEV — dev-upgrade already has equivalent core integration; port in Unit 07 and Unit 09
- 07-28 `d80da3786` A:DEV — dev-upgrade already has equivalent contract bindings; port in Unit 08
- 07-28 `e6f2700eb` A:DEV — dev-upgrade already has equivalent system contract wrappers; port in Unit 08
- 07-28 `ebe5778b9` A:DEV — dev-upgrade already has corresponding engine tests; port in Unit 06
- 07-28 `f452568c6` A:XDC — xdc-geth-audit structural reference adopted for block types/header extra fields/parameters (behavior follows dev-upgrade); port in Units 02 and 03 Note: the xdc-geth-audit-only `XDCBlockGasLimit = 420,000,000` is not ported; dev-upgrade truth is `XDCGenesisGasLimit = 42,000,000` (anchors U02-030/U03-010/U03-110).
- 07-28 `f7818de69` M:META — No implementation
- 07-28 `fb80395b7` A:DEV — dev-upgrade already has equivalent core integration; port in Unit 07 and Unit 09
- 09-09 `45e2b6ee2` M:META — No implementation
- 09-09 `8de98326a` A:XDC — xdc-geth-audit upgrade adaptation reference (structural reference; behavior follows dev-upgrade): call sites of `core/eip2780_test.go`/`eip8037_test.go`/`eip8038_test.go` and `gate6_merge_1175_test.go` (EIP-2028 suppression, `Rules.IsXDC/IsEIP3860/IsEIP1559`, signing tx zero-fee receipt; the Rules field structure originates from xdc-geth-audit `f452568c6`, and the dev-upgrade baseline lacks these Rules fields and this test file) are ported in Units 09-020, 09-030, and 09-040 via the dual-track adaptation per plan §5.2.7; `eth/downloader/item_b_wiring_xdc_test.go` is an informational forward reference in Unit 12-040 and is landed later by Unit 12-050; `eth/protocols/eth/protocol_xdc_versions_test.go` is an informational forward reference in Unit 14-070 and is landed later by Unit 14-100
- 09-09 `9027e5004` M:META — No implementation
- 09-09 `cbf13a769` A:XDC — xdc-geth-audit upgrade adaptation reference (structural reference; behavior follows dev-upgrade): call sites of `core/eip2780_test.go`/`eip8037_test.go`/`eip8038_test.go` and `gate6_merge_1175_test.go` (EIP-2028 suppression, `Rules.IsXDC/IsEIP3860/IsEIP1559`, signing tx zero-fee receipt; the Rules field structure originates from xdc-geth-audit `f452568c6`, and the dev-upgrade baseline lacks these Rules fields and this test file) are ported in Units 09-020, 09-030, and 09-040 via the dual-track adaptation per plan §5.2.7; `eth/downloader/item_b_wiring_xdc_test.go` is an informational forward reference in Unit 12-040 and is landed later by Unit 12-050; `eth/protocols/eth/protocol_xdc_versions_test.go` is an informational forward reference in Unit 14-070 and is landed later by Unit 14-100
- 10-13 `9a4c3183a` A:DEV — dev already has canonical admission/miner semantics; port in Units 15-010 and 15-020
- 10-14 `6342ea5e9` A:DEV — dev-upgrade already has equivalent upgrade adaptations; port separately by topic: `consensus/XDPoS` blank_tc/standbynodes and BFT tests in Units 06-120 and 06-140; EIP-1559 Gas2500x and `params/config_apothem_v2_test.go` in Units 03-050, 03-080, and 09-030; equivalent implementation and tests for `core/state/trc21_reader.go`/`params/xdc_trc21.go` in Unit 04-030; `state_transition` TRC21/fee tests in Units 09-030 and 09-040; `core/txpool/legacypool/list.go` and special list tests in Units 15-010 and 15-140; `core/vm/contracts_xdc.go`/`eips_xdc_basefee_test.go` in Units 09-020 and 03-070; `eth/hooks/signing_tx_miss_path_test.go` in Units 09-040, 10-020, and 10-030; `miner/xdpos_mint_coinbase_test.go` in Units 10-090 and 10-100; do not copy the fork-specific file `params/xdc_gas.go` (use the equivalent implementation in `params/gas.go` per Units 03-070 and 03-080)
- 10-14 `db6595813` A:XDC — Adopted (U09-040): the XDC parallel-execution disable guard in `core/state_processor_parallel.go` (`supportsParallelExecution`/`sequentialExecutionReason` return false for `IsXDC()`, keeping the 6 `AmsterdamBlock=0` test configs on the sequential processor while non-XDC parallel execution stays geth-unchanged); the `newStateTransition` adaptation in `core/gas_tracing_test.go` is not needed in new-xdc because geth v1.17.11 and dev-upgrade share the three-argument signature
- 10-14 `f4bad1e8a` M:META — No implementation
- 10-15 `08d4ec587` A:DEV — canonical behavior; port in Units 06-070, 10-020, and 10-030
- 10-15 `0a831773d` A:DEV — dev already has the ApplyEmptyTransaction path; port in Unit 09-060
- 10-15 `1e73ee008` A:DEV — F-2026-19638: XDC V2/V1 validator/signer list RPC semantics follow dev-upgrade (Unit 16-030); do not copy the xdc-geth-audit api_xdc implementation; port in Unit 16-030
- 10-15 `27fe11ef7` A:DEV — F-2026-19463: removes xdc-geth-audit's skipped-leader-cache relaxation to align with canonical dev-upgrade `engines/engine_v2/verifyHeader.go:206-220` (unconditional leader check, `verifiedHeaders` only after `fullVerify`); ported in U06-130 with `verifyheader_leaderturn_test.go` regressions in U06-140
- 10-15 `2936ef8ee` A:DEV — dev-upgrade already has denylist handling; port in Unit 09 and Unit 10-090
- 10-15 `312752499` A:DEV — dev-upgrade already has RecoverUniqueSigners/hasLowS address deduplication and low-S validation; port in Unit 06
- 10-15 `322af2f93` A:XDC — Adopted (F-2026-19601, assigned to U06-105/U06-140): reject unsealed geth optional header fields on imported XDC headers (before V1/V2 dispatch and in the V1 bulk-sync path) and gate miner-set optional fields on `IsXDC()`; it contains no `sigHash` change — the conditional V1/V2 `BlockAccessListHash` `sigHash` binding is implemented in U06-105 for the retained geth header shape (dev-upgrade's Header stops at BaseFee), not by this commit
- 10-15 `424c6285a` A:DEV — dev-upgrade already has the committed-block reorg guard; port in Unit 09 and Unit 10
- 10-15 `42f2db823` M:META — No implementation
- 10-15 `4a38cf842` A:DEV — canonical epoch convention; port in Unit 16-020
- 10-15 `5658b3984` B:XGA — Do not port: xdc-geth-audit bulk-sync relaxation path; dev has no counterpart
- 10-15 `5943fad6f` A:DEV — F-2026-19466/19468: removes nil-HookPenalty, missing-snapshot and superset-validator `fullVerify` tolerances to match dev-upgrade exact validator/penalty matching (`verifyHeader.go:164-177,233-259`; the later anchor-scoped `snapshotUnavailable` exemption at `:170`/`:315`, `aae7934629`, is owned by U12-120); ported in U06-130 with `verifyheader_epochswitch_test.go` regressions in U06-140
- 10-15 `59ca7901d` M:UPSTREAM — No implementation: upstream geth already registers only via --ethstats and has no built-in secret; keep geth's generic behavior and do not port xdc-geth-audit auto-registration/cleanup (Unit 16-070 only performs regression verification)
- 10-15 `5fbbf8d38` A:DEV — canonical behavior; port in Units 06-070, 10-020, and 10-030
- 10-15 `61847faeb` A:DEV — BFT known-message cache and quit-aware enqueue semantics follow dev-upgrade `eth/bft`/`eth/handler` (Unit 10 already includes known-message cache and non-blocking broadcast); do not copy the internal xga handler implementation; port in Unit 10
- 10-15 `67f0fdc1e` M:META — No implementation
- 10-15 `696d6315a` B:XGA — Do not port: xdc-geth-audit-specific forensics analysis processor; the dev-upgrade forensics analysis path is disabled
- 10-15 `69edf1238` B:XGA — Do not port: dev-upgrade `667995157f` (#3159) already persists the highest voted round per XDC-14; the new highest self-mined round and local BFT lock/QC safety-state persistence in this commit are xga-specific hardening and are not ported per Unit 06 constraints
- 10-15 `7088fdb47` A:DEV — dev-upgrade eth/hooks already has logic to recompute checkpoint validators from 0x90 state; port in Unit 10
- 10-15 `7194b901f` A:DEV — dev-upgrade already has canonical CheckpointCh/UpdateParams timeout parameter updates; port in Unit 06
- 10-15 `71a502fa5` A:DEV — canonical behavior; port in Unit 06-070
- 10-15 `736c67919` A:DEV — dev-upgrade `667995157f` (#3159) persists and latches the voted round before signing (before voteHandler) per XDC-14; xga's currentRound latch defect does not exist. Semantics follow dev-upgrade; do not copy the xga implementation; port in Unit 06-100
- 10-15 `7b4c8aa89` A:DEV — dev TIPValidatorOrderBlock already has correct configuration semantics; port in Units 03-010 and 10-150
- 10-15 `81050a7e2` A:DEV — dev-upgrade already has the canonical post-upgrade penalty comeback path; port in Unit 10
- 10-15 `9384370a1` A:DEV — XDC reward file storage/RPC data return follow dev-upgrade (Units 10-140 and 16-020); do not copy the xdc-geth-audit implementation; port in Units 10-140 and 16-020
- 10-15 `9a1c11225` A:DEV — dev-upgrade already has canonical per-signer deduplicated pool behavior; port in Unit 06
- 10-15 `9e43c84ae` A:DEV — dev-upgrade already has the no-canonize/validation path (no state-error masking, unlike xga `canMaskMissingState`); no-canonize/state-root-mismatch regression in U09-080
- 10-15 `ab1b7b90c` A:DEV — dev-upgrade already has canonical V1 double validation; port in Unit 06
- 10-15 `b7d201b26` B:XGA — Do not port: xdc-geth-audit sync_xdc path; dev has no counterpart
- 10-15 `bdd0fdc0a` A:DEV — dev-upgrade already has canonical special tx ordering semantics; port in Unit 15
- 10-15 `c2541e1cc` B:XGA — Do not port: xdc-geth-audit bulk-sync relaxation path; dev has no counterpart
- 10-15 `c5e7c37de` M:META — No implementation
- 10-15 `cd3cd000c` A:DEV — dev already has canonical admission/miner semantics; port in Units 15-010 and 15-020
- 10-15 `d7bc331f0` B:XGA — Do not port: xdc-geth-audit bulk-sync path; dev has no counterpart
- 10-15 `e68ce155c` B:XGA — Do not port: auto-checkpoint-pivot is an xdc-geth-audit sync mechanism; do not port
- 10-15 `eb4caa2b1` A:DEV — dev-upgrade already has canonical TC signer set/epoch validation; port in Unit 06
- 10-15 `fbdd70fd0` A:DEV — dev-upgrade already has canonical miner-side signing tx boundary checks; port in Unit 15
- 10-15 `fbed27649` A:DEV — dev-upgrade already has canonical self-mined block single-signature behavior; port in Unit 15
- 10-19 `920dcac30` M:META — No implementation: uplift to XDCIndia/go-ethereum `29c771d2e2fa` (v1.17.8-xdc.15 + opt-in Glamsterdam `amsterdamBlock` gate); non-implementation baseline record (58 non-test Go files, including Apothem Prague 87,633,000/EIP-2028 calldata pricing, `eth_simulateV1` auth-list gasPrice rejection, V2 in-batch epoch-switch bulk-sync check, real cumulative TD handshake/NewBlock with backfill, full-verify fast paths); XDC behavior remains dev-upgrade
- 10-20 `0a5f6bddf` M:META — No implementation: uplift to XDCIndia/go-ethereum `0e0ab8a14056` (12 non-test Go files: EIP-3529/EIP-3541 gated on EIP-1559 for XDC, XDCx precompiles restored from Byzantium through TIPXDCXMinerDisable, mainnet/Apothem `amsterdamBlock=99,999,999,999` placeholder, V2 bulk-sync uncommitted epoch-switch lookup, UBT disabled with BAL retained in `WithBody`, test-vector updates); XDC behavior remains dev-upgrade
- 10-20 `53613a7e0` M:META — No implementation
- 10-22 `03650a9ac` A:DEV — dev-upgrade already includes XDC-26 (`2cc4cfdbec`, ledger `A:U12-010`); port in U12-010
- 10-22 `0761f4800` A:XDC — sidechain child block count cap implemented per Unit 09 triage hardening work (sidechain children cap); port in Unit 09
- 10-22 `2c8ac2b3e` M:META — No implementation: uplift to XDCIndia/go-ethereum `d791d00f8d3a` (v1.17.8-xdc.18 + Hacken round-2 fixes; 25 non-test Go files: all Hacken round-2 residual fixes, Apothem v2.9 Prague 84,333,000 and epoch-switch parent-link fix for TIPUpgradePenalty walk, V2 masternode liveness fixes in xdcSyncer, reward storage/RPC fixes); XDC behavior remains dev-upgrade
- 10-22 `46cc36757` B:XGA — Do not port: xdc-geth-audit txpool-side reset decoupling (CertiK XDC-15); new-xdc adopts dev-upgrade's filter-side XDC-15 isolation (`7cdcf2d43c`, U16-110) which removes the slow remote pending-tx subscriber stall, and keeps dev-upgrade's synchronous `txFeed.Send` ordering for internal subscribers
- 10-22 `4bf670468` B:XGA — Do not port the uplift's F-2026-19459 producer-side empty-route re-inclusion guard (underlying work `74cf39655` on `hacken/f-2026-19459-r2-empty-route-reinclusion`): the miner skips empty-route txs (0x91-0x94) already in the canonical chain and the pool drops them on inclusion. dev-upgrade is the behavior source, and canonical `ApplyEmptyTransaction` performs no nonce check/increment and no state change, allowing repeated identical payloads; this hash dedup is audit-specific and inconsistent with dev-upgrade (see U09-060/U15-010 notes)
- 10-22 `53be39b1e` A:DEV — dev-upgrade already includes XDC-36; port in Unit 15
- 10-22 `5caa4f0d4` B:XGA — Do not port: eth/handler_xdc.go is an xdc-geth-audit-specific broadcast implementation; dev-upgrade has no counterpart
- 10-22 `61591fb24` A:XDC — insertSideChain pruned-ancestor loop nil-check implemented per Unit 09 triage hardening work; port in Unit 09
- 10-22 `62cdaf957` A:DEV — dev-upgrade already includes XDC-07 restricting BFT pool entries by signer; port in Unit 06
- 10-22 `698fdd910` A:XDC — immediately re-seed from bootnodes when the discovery table is emptied, and include in Unit 13 discovery strategy work; do not copy generic xga implementation details; port in Unit 13
- 10-22 `84cf44b40` A:DEV — dev-upgrade already includes XDC-31; port in Unit 15
- 10-22 `87a97c84d` A:DEV — dev-upgrade already includes XDC-30; port in Unit 06 and Unit 16
- 10-22 `a2dd99f5c` A:XDC — Approved (C-006, assigned to U06-120): QC/TC recovery stops early at the first non-masternode signer, using bounded workers and byte deduplication, without changing the acceptable certificate set
- 10-22 `abc445c35` B:STACK — Do not port: XDC-16 legacy NodeData fast sync is not retained (5.5.6)
- 10-22 `b86bdf45c` A:DEV — dev-upgrade ENR/EIP-868 test equivalent adaptation; port in Unit 13
- 10-22 `c4614d3f0` A:DEV — dev-upgrade already includes XDC-35; port in Unit 12
- 10-23 `00c5bc51e` B:XGA — Do not port: XDPOS2 protocol; dev has no counterpart (§5.5.12)
- 10-23 `04b465a97` B:XGA — Do not port: xdc-geth-audit cleanup of unused default penalty hook function; dev-upgrade has no corresponding cleanup need
- 10-23 `06682e257` B:XGA — Do not port: new SigningTxBoundBlock consensus fork and new rules; dev-upgrade has no such fork
- 10-23 `0b08f0a0c` B:POLICY — Do not port: privacy/ring-signature precompile has been removed from dev-upgrade
- 10-23 `16075b94d` B:XGA — Do not port: eth/sync_xdc.go is an xdc-geth-audit-specific sync path; dev-upgrade has no counterpart
- 10-23 `1e184824c` B:POLICY — Do not port: privacy/ring-signature precompile has been removed from dev-upgrade
- 10-23 `20869c5fb` A:XDC — Approved (C-007, assigned to U06-100): highestSelfMinedRound write occurs inside the engine lock; lock-only fix, does not restore the BFT local safety-state persistence from 69edf1238
- 10-23 `27398e6e6` A:DEV — XDC networkInformation chainId/response fields follow dev-upgrade (Unit 16-020); port in Unit 16-020
- 10-23 `2e928aa3c` B:XGA — Do not port: xdc-geth-audit snap/sync cleanup; do not copy
- 10-23 `380b31362` A:XDC — Approved (C-008, assigned to U06-100): V2 CalcDifficulty directly returns 1, removing the unlocked signer read
- 10-23 `3fdd7fa2d` B:POLICY — Do not port: privacy/ring-signature precompile has been removed from dev-upgrade
- 10-23 `433b43bf4` B:POLICY — Do not port: privacy/ring-signature precompile has been removed from dev-upgrade
- 10-23 `4aca0fe79` B:POLICY — Do not port: privacy/ring-signature precompile has been removed from dev-upgrade
- 10-23 `5d4c25f4c` A:DEV — dev-upgrade `GetEpochNumbersBetween` already has a 50,000-block range cap (stricter than xga's 1000 epoch); semantics follow dev-upgrade; do not copy the xga threshold; port in Unit 16-020
- 10-23 `5e558f2ff` A:XDC — Approved (C-010, assigned to U06-100/U06-120): VerifySyncInfoMessage snapshots the highest QC/TC round under RLock
- 10-23 `6069f19c4` B:XGA — Do not port: xdc-geth-audit refactor deleting engine_v1; dev-upgrade retains engine_v1/engine_v2 (decision 5.4.1)
- 10-23 `615127b3d` A:DEV — dev-upgrade already holds `pool.reserver` before the special-tx fast path (`core/txpool/legacypool/legacypool.go:760-782`), so this xga reserver hold/release fix is equivalent behavior carried in U15-010/U15-100
- 10-23 `626cf89a5` A:DEV — dev-upgrade already has canonical computation of V1 reward using pre-tx state; port in Unit 06
- 10-23 `6304ec35e` A:DEV — dev-upgrade `promoteSpecialTx` advances pendingNonces only when old==nil, equivalent to not lowering existing nonces; Unit 15 already includes stale signing-tx replacement regression; do not copy the xga `setIfHigher` implementation; port in Unit 15
- 10-23 `652fc37f7` A:DEV — dev-upgrade already has canonical error-return behavior when parent header is missing; port in Unit 10
- 10-23 `653b3076f` B:XGA — Do not port: required-block challenge/XDPOS2 is xdc-geth-audit-specific (§5.5.12)
- 10-23 `69532baf0` B:XGA — Do not port: xga-specific redundant rawdb accessor cleanup; dev-upgrade `accessors_xdc.go` has none of these old prefixes/`votePrefix` conflicts; Units 04 and 11 implement per the dev-upgrade key table
- 10-23 `6cef6a2b0` B:XGA — Do not port: xdc-geth-audit-specific file cleanup; dev has no counterpart
- 10-23 `6f4050685` A:XDC — Approved (C-013, assigned to U10-030): reward-signers/checkpoint errors are propagated upward instead of exiting via log.Crit
- 10-23 `7c714e129` A:XDC — xga-only snap pivot peer live-head selection and epoch-switch header seeding for verifyQC; no dev-upgrade equivalent (dev-upgrade has no snap sync); implement on new stack without copying xga snap_pivot/sync_xdc code; port in U12-050
- 10-23 `856ed6d30` B:XGA — Do not port: xdc-geth-audit-added CertiK rule block placeholder; dev has no corresponding fork
- 10-23 `87a6715b5` A:XDC — delayed future-block handling must be cancelled when the handler exits; future-timestamped block waiting and exit cleanup are merged into Unit 15 work; port in Unit 15
- 10-23 `88384097c` A:DEV — dev-upgrade `ensureInitialised` already runs `initial` under the write lock (Unit 06 already includes the initialization race fix); semantics follow dev-upgrade; do not copy the xga `YourTurn` lock adjustment; port in Unit 06
- 10-23 `8b2d44e7e` A:XDC — Approved (C-016, assigned to U06-070): V1 prepare/CalcDifficulty snapshots the signer inside the lock
- 10-23 `8eae3c321` B:XGA — Do not port: forensics ancestor-qc walk is an xdc-geth-audit-specific analysis path; not enabled in dev-upgrade
- 10-23 `8ebc2c487` B:XGA — Do not port: ProcessForensics is an xdc-geth-audit-specific analysis path; not enabled in dev-upgrade
- 10-23 `928f94ff3` A:DEV — dev-upgrade already includes XDC-21/27/28 startup cleanup; port in Unit 11
- 10-23 `99a2237e9` B:XGA — Do not port: xdc-geth-audit unwired health/event API; dev has no counterpart
- 10-23 `99e5a5edd` B:XGA — Do not port: xdc-geth-audit bulk-sync path; dev has no counterpart
- 10-23 `9cc49eb82` B:XGA — Do not port: xdc-geth-audit sync_xdc path; dev has no counterpart
- 10-23 `9f2ee11d3` B:XGA — Do not port: single-parent xdc-geth-audit feature commit adding `ParoleDedupBlock`/`IsParoleDedup` placeholder and hook dedup; excluded by plan §5.5.12
- 10-23 `a07044690` B:XGA — Do not port: xdc-geth-audit-added CertiK rule block placeholder; dev has no corresponding fork
- 10-23 `a1bf13195` B:POLICY — Do not port: xdc-geth-audit's own ethstats NodeSyncInfo gateway extension is not XDC-specific; keep upstream geth ethstats and do not port
- 10-23 `a5d34bc9d` B:XGA — Do not port: eth/sync_xdc.go rollback window is an xdc-geth-audit-specific implementation
- 10-23 `b5418e61d` A:DEV — XDC miner key unlock failure startup error (dev-upgrade behavior), implemented and regression-tested along the cmd/XDC startup path following the geth CLI structure; port in Unit 16-100
- 10-23 `c064ee73c` B:XGA — Do not port: xdc-geth-audit bulk-sync lenient fault-tolerance path; dev has no counterpart
- 10-23 `c47ebb0dc` B:POLICY — Do not port: privacy/ring-signature precompile has been removed from dev-upgrade
- 10-23 `c52cf1c50` B:XGA — Do not port: xdc-geth-audit xdcsyncer path; dev has no counterpart
- 10-23 `cf0dbb99f` M:META — No implementation: merge of origin/main review round-2 fixes into the v1.17.9 uplift branch (source XDCIndia/go-ethereum `50169c4608`) — uplift-side
- 10-23 `d3261741d` A:DEV — dev-upgrade already has canonical masternode-based ROI calculation behavior; port in Unit 16
- 10-23 `d3ca548f5` B:XGA — Do not port: eth/handler_xdc.go minted block broadcast is an xdc-geth-audit-specific implementation
- 10-23 `d5340e2e0` B:XGA — Do not port: xdc-geth-audit-specific authenticated write methods XDPoS_propose/discard; dev has no such RPC
- 10-23 `e26a9f0c3` A:XDC — Approved (C-018, assigned to U06-100): vote/timeout verification snapshots currentRound under RLock
- 10-23 `e4d7dfcf4` A:DEV — dev-upgrade `getRewardFileNamesInRange` already has a 1,500,000-block range cap; semantics follow dev-upgrade; do not copy the xga 1000 epoch threshold; port in Unit 16-020
- 10-23 `e6959b860` B:XGA — Do not port: xdc-geth-audit's `api_xdc.go` placement of `proofPairList` is not used; dev-upgrade has an equivalent `proofPairList` in `internal/ethapi/trie_proof.go` (`2d70c0c3a1`, `A:U16-050`), whose `Delete` keeps the dev-upgrade panic
- 10-23 `eab5fd9c9` C:REJECT — Candidate C-020 reviewed as not applicable: targets fetchHeaderByHash in xdc-geth-audit-specific eth/sync_xdc.go; the new tree does not port that sync implementation per §5.5.12
- 10-23 `eaea959ef` B:XGA — Do not port: single-parent xdc-geth-audit feature commit adding `ValidatorOrderBlock`/`IsValidatorOrder` placeholder and verifyHeader rejection; excluded by plan §5.5.12 (canonical `TIPValidatorOrderBlock` is already in U03-010/U10-150)
- 10-23 `f8be78007` A:XDC — XDC backfilled QC validated against its own epoch (Unit 12-070); do not copy xdc-geth-audit sync_xdc implementation; port in Unit 12-070
- 10-23 `f9dc20e26` A:DEV — dev-upgrade forensics already includes committed-QC mutual exclusion protection; port in Unit 06
- 10-24 `0076aa0dd` M:META — No implementation: merge upstream geth v1.17.10 with XDC decisions (snap.v2 auto-enable gated off on XDPoS chains unless `--snap.v2` set; version 1.17.10-xdc.20; header RLP not regenerated) — upstream part in v1.17.11 baseline, XDC snap/2 choice superseded by ADR-0010
- 10-24 `08d60e390` M:META — No implementation
- 10-24 `0ae2b0ee2` B:XGA — Do not port: XDPOS2 version 101 protocol; dev has no counterpart (§5.5.12)
- 10-24 `1192a7250` B:XGA — Do not port: required-block challenge is xdc-geth-audit-specific (§5.5.12)
- 10-24 `24dd8ffcd` A:XDC — snap/fast gap snapshot for the first epoch switch after pivot is XDC sync behavior, assigned to Unit 12; do not copy xdc-geth-audit sync_xdc; port in Unit 12
- 10-24 `439c21439` A:XDC — XDC fast-sync behavior of path-scheme snap state+header gap snapshot is assigned to Unit 12; do not copy xdc-geth-audit sync_xdc; port in Unit 12
- 10-24 `63ab7b2c7` A:XDC — xga-only post-snap history backfill (`eth/sync_xdc.go`); no dev-upgrade equivalent (dev-upgrade has no snap sync or post-snap backfill); reimplement on new stack without copying xga sync_xdc code; port in U12-060
- 10-24 `71a581f00` B:XGA — Do not port: xdc-geth-audit sync_xdc path; dev has no counterpart
- 10-24 `acbbd68f7` B:XGA — Do not port: xdc-geth-audit syncer skeleton path; dev has no counterpart
- 10-24 `c4688cbad` B:XGA — Do not port: XDPOS2 protocol; dev has no counterpart (§5.5.12)
- 10-24 `d4ab57afb` B:XGA — Do not port: xdc-geth-audit sync_xdc path; dev has no counterpart
- 10-24 `fc0015d08` A:XDC — XDC fast-sync backfilled headers below the anchor skip QC validation (Unit 12-070); port in Unit 12-070
- 10-25 `07defb3cd` B:XGA — Do not port: xdc-geth-audit bulk-sync mechanism; dev has no counterpart
- 10-25 `0b7f63669` A:DEV — dev-upgrade already has canonical V1 snapshot walk-back consuming the matched parent; port in Unit 06
- 10-25 `1d21b439f` B:POLICY — Do not port: generic path-scheme archive history index change, not XDC-specific; keep geth behavior and do not port the xdc-geth-audit change
- 10-25 `283c7c180` B:XGA — Do not port: xdc-geth-audit eth_syncing extension; do not port (5.5.12)
- 10-25 `2c7f58d40` A:XDC — XDC Apothem snap sync tip/anchor/re-pivot behavior is assigned to Unit 12; do not copy xdc-geth-audit sync_xdc; port in Unit 12
- 10-25 `320f8e451` B:XGA — Do not port: XDPOS2 version 101 protocol; dev has no counterpart (§5.5.12)
- 10-25 `65f377504` B:XGA — Do not port: xdc-geth-audit bulk-sync mechanism; dev has no counterpart
- 10-25 `66ab40aec` B:XGA — Do not port: XDPOS2 protocol; dev has no counterpart (§5.5.12)
- 10-25 `73ba0ff60` B:XGA — Do not port: XDPOS2 protocol; dev has no counterpart (§5.5.12)
- 10-25 `7520ece16` A:DEV — dev-upgrade already has canonical RPC response; port in Unit 16
- 10-25 `781bb043b` A:XDC — snap pivot skipping peers still syncing is XDC sync adaptation, assigned to Unit 12; do not copy xdc-geth-audit sync_xdc; port in Unit 12
- 10-25 `8990c1812` B:XGA — Do not port: xdc-geth-audit sync_xdc path; dev has no counterpart
- 10-25 `928ec1057` A:XDC — XDC TD backfill canonical gap backoff (legacy XDC P2P adaptation, §5.3.6/Unit 11-060); implemented following geth structure; port in Unit 11-060
- 10-25 `9ce73cad1` B:XGA — Do not port: xdc-geth-audit contract-pool gap snapshot scheme not adopted; Unit 12-070 implements the header-seeded below-pivot scheme
- 10-25 `a8d2b97c9` B:XGA — Do not port: xdc-geth-audit sync_xdc path; dev has no counterpart
- 10-25 `c989d10bb` M:META — No implementation
- 10-25 `db4d7934d` A:XDC — Required test adaptation: after the U02-030 XDC Header RLP restore, upstream sepolia era1 fixtures lack XDC header fields and cannot be decoded via `BlockAndReceipts()`, so port the raw-RLP `convertEra1ToEre` conversion; port in U02-030
- 10-25 `e43b0aa94` A:XDC — sync exit waiting for background goroutines is XDC sync adaptation, assigned to Unit 12; do not copy xdc-geth-audit sync_xdc; port in Unit 12
- 10-25 `e80a43d2b` A:DEV — dev-upgrade already has complete fork configuration; port in Unit 03
- 10-25 `f9a17739d` A:XDC — XDC fast-sync gap fill freezer/BAL placeholder (§5.3.4/Unit 12-070); port in Unit 12-070
- 10-26 `2bfb4e071` A:XDC — canonical hash read for backfill under XDC freezer placeholder (§5.3.4/Unit 12-070); port in Unit 12-070
- 10-26 `2eb1332f3` M:META — No implementation
- 10-26 `5280c04cd` B:POLICY — Do not port: txpool reset scope optimization is a generic geth performance change, not XDC-specific; keep geth behavior and do not port
- 10-26 `5d31c7666` A:XDC — header-seeded gap snapshot fix below pivot is assigned to Unit 12; do not copy xdc-geth-audit sync_xdc; port in Unit 12
- 10-26 `6ea6fb61d` A:DEV — Finalize must be compatible with tracing hooked state and must not silently skip V2/reward; dev-upgrade directly uses the vm.StateDB interface, semantics follow dev-upgrade, merged into Unit 06 Finalize adaptation; port in Unit 06
- 10-26 `7324162d7` B:POLICY — Do not port: txpool runReorg opening state outside the lock is a generic performance change, not XDC-specific; keep geth behavior and do not port
- 10-26 `7f8ecf807` B:XGA — Do not port: xdc-geth-audit xdcSyncer bulk-mode implementation; dev has no counterpart
- 10-26 `93997f84f` A:XDC — Approved (C-025, assigned to U06-100/U06-120): vote pool accepts lookahead votes from currentRound through currentRound+5; thresholds/QC/block validation unchanged
- 10-26 `c2cf53e50` A:XDC — snap backfill history-peer preference/batched receipts/progress logs are assigned to Unit 12; do not copy xdc-geth-audit sync_xdc; port in Unit 12
- 10-26 `ce185d309` B:XGA — Do not port: xdc-geth-audit xdc bulk-sync path; dev has no counterpart
- 10-27 `619e08a83` A:XDC — no dev-upgrade equivalent (dev-upgrade has no snap sync or post-snap history backfill; legacy NodeData fast sync excluded per §5.5.6): new-xdc post-snap history backfill requirement (new-stack sync hardening); port in U12-060 as a new-xdc requirement, do not copy xga `sync_xdc`
- 10-27 `82edabec6` A:XDC — header-seeded gap snapshot below pivot not rejected by the penalty check is assigned to Unit 12; do not copy xdc-geth-audit sync_xdc; port in Unit 12
- 10-27 `966eba64d` A:DEV — dev-upgrade `initial` already reads switch/gap headers in O(1) by block number, with no O(chain) parent-chain traversal; semantics follow dev-upgrade, merged into Unit 06 initialization regression; port in Unit 06
- 10-27 `dd23befca` A:XDC — missing gap state below pivot does not reject epoch switch (Unit 12-070); port in Unit 12-070
- 10-27 `fab69d04a` A:XDC — snap/1 healing nodes do not advertise snap/2 (Unit 12-070); port in Unit 12-070
- 10-27 `fefbca182` A:DEV — dev-upgrade already has canonical XDC gossiped tx handling behavior; port in Unit 15
- 10-28 `14eb294ba` A:DEV — dev-upgrade already has the TIPProportionalReward 84,733,000 schedule; port in Unit 03 and Unit 06
- 10-28 `6dc4de620` M:META — No implementation
- 10-28 `e92a644d3` A:XDC — xga-only history cutoff/tail placeholder repair (`xdcGapFillPlaceholder`/`xdcIsPlaceholderRange`/`initializeHistoryPruning`); no dev-upgrade equivalent; reimplement on new stack; port in U12-060
- 11-18 `1a9cf44ac` M:META — No implementation
- 11-18 `1a9d68d05` B:XGA — Do not port: xdc-geth-audit eth_syncing/FAST_SYNC_PENDING extension; do not port (5.5.12)
- 11-18 `3bb5d4d14` A:XDC — xga-only pipelined history backfill (`eth/sync_xdc.go`); no dev-upgrade equivalent; reimplement on new stack without copying xga sync_xdc code; port in U12-060
- 11-18 `6349b78de` M:META — No implementation
- 11-18 `83d6aefdd` B:XGA — Do not port: XDPOS2 protocol; dev has no counterpart (§5.5.12)
- 11-18 `ca36b84d7` B:POLICY — Do not port: xdc-geth-audit default snap sync is inconsistent with dev-upgrade default full sync; do not port
- 11-18 `ee827ea33` A:XDC — xga-only stale header reply validation in pipelined backfill (`eth/sync_xdc.go`); no dev-upgrade equivalent; reimplement on new stack without copying xga sync_xdc code; port in U12-060
- 11-19 `23a5bb5bb` M:META — No implementation
- 11-22 `0049213c8` A:DEV — F-2026-19638: XDC V2 proposer/signer RPC recovery semantics follow dev-upgrade (Unit 16-030); do not copy the xdc-geth-audit api_xdc implementation; port in Unit 16-030
- 11-22 `192a617a9` A:DEV — dev TIPValidatorOrderBlock already has correct configuration semantics; port in Units 03-010 and 10-150
- 11-22 `1cb5ddddb` A:DEV — dev-upgrade already includes XDC-07 one vote/timeout per signer per round; port in Unit 06
- 11-22 `21cbf1a71` B:XGA — Do not port: cross-restart recovery of persisted vote lock/QC is xga-specific BFT persistence; not ported per Unit 06 constraints (only the XDC-14 highest voted round is retained)
- 11-22 `22062c33b` A:DEV — dev-upgrade `GetStandbynodes` already returns snapshot read errors rather than an empty protector pool; hook error propagation follows Unit 10, semantics follow dev-upgrade; port in Unit 06 and Unit 10
- 11-22 `248117d3a` A:DEV — F-2026-19468: removes the SYNC-11 snap-pivot and `ErrPenaltyAncestorMissing` `fullVerify` relaxations so a missing snapshot/penalty ancestor is fatal, matching dev-upgrade `verifyHeader.go:164-177` outside the anchor-scoped `snapshotUnavailable` exemption that `aae7934629` (U12-120) adds; ported in U06-130 with `verifyheader_epochswitch_19468_test.go` regressions in U06-140 (same patch-id `a15e8c14008917aa32ffff4af798e4aeff4c8679` as `37e83c361`)
- 11-22 `2795e0ae3` A:XDC — initial sets timeout parameters for the current round before the first countdown; merged into Unit 06 BFT hardening work; port in Unit 06
- 11-22 `3b145b3be` B:XGA — Do not port: forensics reporting dual timeout is an xdc-geth-audit-specific analysis path; not enabled in dev-upgrade
- 11-22 `3f22c16d0` A:XDC — save certificate epoch only after verifyQC passes; merged into Unit 06 work (save certificate epoch and regression after verifyQC passes); port in Unit 06
- 11-22 `409803b6f` A:DEV — canonical epoch convention; port in Unit 16-020
- 11-22 `4426cbc46` A:XDC — non-zero-cost signing tx admission/pool promotion rejection; merged into Unit 15 triage hardening work; port in Unit 15
- 11-22 `489de49bc` A:DEV — quit-aware semantics for own BFT message sending follow dev-upgrade `engine_v2.broadcastToBftChannel` and `eth/bft` enqueue (already in Units 06 and 10); do not copy the xga `broadcastQuit`/Stopper implementation; port in Unit 06 and Unit 10
- 11-22 `4e6c35b90` B:XGA — Do not port: V1 validator replay in F-2026-19462 is a new xdc-geth-audit validation path; dev-upgrade uses canonical hooks behavior
- 11-22 `500db5575` A:DEV — dev already has IsDenylist; port in Unit 10-090
- 11-22 `5067335b8` B:XGA — Do not port: required-block challenge is xdc-geth-audit-specific (§5.5.12)
- 11-22 `56436982f` M:META — No implementation
- 11-22 `633e6df0a` A:DEV — XDC signer/holder reward separation and file reading follow dev-upgrade (Units 10-140 and 16-020); do not copy the xdc-geth-audit implementation; port in Units 10-140 and 16-020
- 11-22 `6febe087a` B:XGA — Do not port: xdc-geth-audit-specific sync state marker (CheckpointSyncNoStateActive)
- 11-22 `75c149452` A:XDC — Approved (C-032, assigned to U13-020): add response count and item-count validation to the retained legacy XDC100/165 bare BlockBodies path; XDC172 continues to use upstream checkBodyItemCounts, without introducing an XDPOS2=100 branch
- 11-22 `78328eb4e` B:POLICY — Do not port: privacy/ring-signature precompile has been removed from dev-upgrade
- 11-22 `8866a463e` C:REJECT — Candidate C-033 reviewed as not applicable: patches the xdc-geth-audit bulk-sync light path; the new tree's dev-upgrade fullVerify (A:DEV ab1b7b90c) already rejects unassigned M2 and does not adopt bulk-sync relaxation
- 11-22 `892ad214b` A:XDC — per-peer BFT send queue cap and disconnect on full queue are BFT broadcast hardening, merged into Unit 06 and Unit 10 work; do not copy the xga `handler_xdc.go` implementation; port in Unit 06 and Unit 10
- 11-22 `8e72af187` A:XDC — timeout/TC gap must match the epoch of that round; merged into Unit 06 BFT hardening work; port in Unit 06
- 11-22 `8ed39e02f` B:XGA — Do not port: eth/sync_xdc.go header-race winner is an xdc-geth-audit-specific sync implementation
- 11-22 `9f3b5f20a` A:DEV — canonical behavior; port in Units 06-070, 10-020, and 10-030
- 11-22 `a8fc1afec` A:DEV — canonical behavior; port in Unit 06-070
- 11-22 `aa8f95f8f` A:XDC — Approved (C-035, assigned to U12-060/U12-070): new tree XDC sync/backfill prefetch/anchor-gap validates against the header root before writing bodies/receipts; on mismatch, do not write and taint the peer; do not copy the sync_xdc implementation
- 11-22 `b0b52302d` A:DEV — canonical behavior; port in Units 06-070, 10-020, and 10-030
- 11-22 `b0feb28ea` A:DEV — dev-upgrade `verifyMsgSignature`/`RecoverUniqueSigners` already validate low-S and reject malleated signatures; semantics follow dev-upgrade, merged into Unit 06 BFT signature regression; port in Unit 06
- 11-22 `cbe108bcb` A:XDC — stale signing-tx nonce returns ErrNonceTooLow; merged into Unit 15 validation work; port in Unit 15
- 11-22 `cdfd31989` A:XDC — XDC fast-sync anchor placeholder is not treated as a completed block (Unit 12-070); port in Unit 12-070
- 11-22 `d2d3543ab` A:XDC — Adopted (F-2026-19601, assigned to U06-105/U06-140; duplicate patch-id of `5e55c63da`): bind `BlockAccessListHash` into the proposer seal — adapted to both V1 and V2 `sigHash` whenever the field is non-nil without introducing the audit-only `V2.BALSealBlock`/`IsBALSeal` config gate (the 6 `AmsterdamBlock=0` test configs are the only BAL carriers); the config-fork part is not ported
- 11-22 `d7058d6da` A:DEV — dev-upgrade already has TRC21 fee-capacity semantics; port in Unit 15-020
- 11-22 `f74c44a4a` B:XGA — Do not port: eth/sync_xdc fork-guard test/path is an xdc-geth-audit-specific implementation
- 11-22 `f7fa344c3` A:DEV — dev-upgrade already has canonical per-transaction fee owner reading rules; port in Unit 09
- 11-22 `9f2afcc1e` A:DEV — same patch as `489de49bc`; quit-awareness of own BFT message sending follows dev-upgrade (already in Units 06 and 10); do not copy the xga implementation; port in Unit 06 and Unit 10
- 11-22 `826c72dab` B:XGA — Do not port: xdc-geth-audit-specific sync state marker
- 11-22 `513c1bcac` A:DEV — XDC V2 proposer/signer RPC recovery semantics follow dev-upgrade (Unit 16-030); do not copy the xdc-geth-audit api_xdc implementation; port in Unit 16-030
- 11-22 `5e55c63da` A:XDC — Adopted (F-2026-19601, assigned to U06-105/U06-140; duplicate patch-id of `d2d3543ab`): bind `BlockAccessListHash` into the proposer seal — adapted to both V1 and V2 `sigHash` whenever the field is non-nil without introducing the audit-only `V2.BALSealBlock`/`IsBALSeal` config gate (the 6 `AmsterdamBlock=0` test configs are the only BAL carriers); the config-fork part is not ported
- 11-22 `37e83c361` A:DEV — F-2026-19468: same patch-id `a15e8c14008917aa32ffff4af798e4aeff4c8679` as `248117d3a`, removing the same `fullVerify` relaxations to align with dev-upgrade `verifyHeader.go:164-177` outside the anchor-scoped `snapshotUnavailable` exemption (`aae7934629`, U12-120); covered by U06-130/U06-140
- 11-22 `5347b09b4` A:XDC — setNewRound/UpdateParams/initial timeout parameters and mine period dispatch merged into Unit 06 BFT hardening work (no goroutine race); port in Unit 06
- 11-22 `39b3636c8` A:XDC — timeout/TC gap must match the epoch of that round; merged into Unit 06 BFT hardening work; port in Unit 06
- 11-22 `bd9f4a045` A:DEV — dev `miner/worker.go` already has `IsDenylist`; port in Unit 10-090
- 11-22 `ef6e3df14` B:XGA — Do not port: forensics dual timeout reporting is an xdc-geth-audit-specific analysis path; not enabled in dev-upgrade
- 11-22 `eaa87eb7b` A:DEV — same patch as `22062c33b`; dev-upgrade `GetStandbynodes` already returns snapshot read errors, semantics follow dev-upgrade; port in Unit 06 and Unit 10
- 11-22 `703f25818` C:REJECT — same patch as 8866a463e (patch-id d1afd18d…), follows candidate C-033 review as not applicable
- 11-22 `94afbe1cd` B:XGA — Do not port: same patch as `4e6c35b90`; xga's V1 validator delayed replay path is already strictly rejected by dev-upgrade canonical hooks; do not port
- 11-22 `1ba94ccc2` B:XGA — Do not port: XDPOS2 protocol, not ported per §5.5.12
- 11-22 `70933fc7e` B:XGA — Do not port: XDC-INT-03 XDPOS2 header request block-0 anchor matching and cancel queue-entry drop; distinct change from `1ba94ccc2`'s reply validation; xdc-geth-audit-specific protocol adaptation not in dev-upgrade/geth
- 11-22 `530bfd537` A:XDC — Approved (C-043, assigned to U16-070/U16-110): resolve block tags before range cap checks and cover log subscriptions; XDC default RangeLimit uses dev-upgrade 5000 (via applyXDCDefaults), non-XDC keeps upstream 0; do not globally modify ethconfig.Defaults
- 11-22 `f3b5679d8` B:POLICY — Do not port: generic p2p/discover revalidation loop fix, not XDC-specific and not in geth; align with generic geth behavior and do not port
- 11-22 `d1920aaf1` A:DEV — dev `TIPValidatorOrderBlock` already has correct configuration semantics; port in Units 03-010 and 10-150
- 11-22 `c87a5f616` A:DEV — canonical behavior; port in Units 06-070, 10-020, and 10-030
- 11-22 `3513a81d6` A:DEV — canonical behavior; port in Units 06-070, 10-020, and 10-030
- 11-22 `017314439` A:DEV — canonical behavior; port in Unit 06-070
- 11-22 `e8b34c0fb` A:XDC — not canonizing covered by the U09-080 regression; snap heal part is not ported; port in U09-080
- 11-22 `20a726152` B:XGA — Do not port: gate not enabled, no canonical counterpart; no dev encoding
- 11-22 `f09d44675` A:XDC — mine period dispatch removes per-round goroutine in favor of non-blocking notification; merged into Unit 06 BFT hardening work; port in Unit 06
- 11-22 `0a48b0990` A:XDC — Adopted (F-2026-19609, U06-100): lock votes to the certified block — `processQC` sets `lockQuorumCert = incomingQuorumCert` instead of the certified block header's embedded parent certificate (in-memory voting state only, no stored lock); the XDC-HUNT-37/XDC-HUNT-54 recovery parts (`raiseHighestQCFromLock`, `ReinitBFT` retention) are not adopted here
- 11-22 `89a6c937d` B:POLICY — Do not port: dev has already removed privacy precompiles
- 11-22 `8fd612a79` B:POLICY — Do not port: privacy precompiles removed from dev-upgrade, same policy as `89a6c937d`
- 11-22 `584eafc1c` A:XDC — Approved (C-063, ancestor of 7f13136cd): early NewBlock bounds iteration already merged into the final implementation
- 11-22 `65a9f2075` B:XGA — Do not port: forensics goroutine panic/signature skip is an xdc-geth-audit-specific analysis path; not enabled in dev-upgrade
- 11-22 `310347fd4` A:DEV — canonical already has the guard; port in U06-120
- 11-22 `3a09b39eb` B:POLICY — Do not port: privacy removed
- 11-22 `3c4e654f9` A:DEV — canonical lacks this check; port in Unit 09-060
- 11-22 `c098d52dd` A:DEV — dev-upgrade already has `Initial` from the local head (`XDPoS.Initial` dispatches V2 heads to `EngineV2.Initial`, called fatally in `eth.New` before hooks); port in Units 06-105, 06-100, and 10-110; xdc-geth-audit's non-fatal deferral and checkpoint-sync missing-gap-header branch are not ported
- 11-22 `c346283ba` A:DEV — dev-upgrade Finalize interface takes parentState directly from the caller, with no global pre-transaction state cache; pre-tx state semantics follow dev-upgrade; do not copy the xga global map fix; port in Unit 06 and Unit 09
- 11-22 `fab7ead53` B:XGA — Do not port: xdc-geth-audit's uint256 Balance + BigBalance dual-track implementation is specific; this plan follows dev-upgrade big-integer balances using *big.Int directly, with no such field/logic; do not port
- 11-22 `825658c02` B:XGA — Do not port: `SNAP_RUNNING` is not in v1.17.11/dev, xdc-geth-audit-specific
- 11-22 `432c9ce87` B:XGA — Do not port: xdc-geth-audit snapshot version mechanism
- 11-22 `b698bfe38` A:DEV — canonical pool semantics; port in Unit 06-030
- 11-22 `b91f9f42d` A:DEV — canonical binary search; port in Unit 06-100
- 11-22 `397c58077` A:XDC — own BFT message priority/non-blocking send is BFT broadcast hardening, merged into Unit 10 work; do not copy the xga queue implementation; port in Unit 10
- 11-22 `b45ef04b6` A:DEV — canonical `HookVerifyMNs`; port in Units 10-020 and 10-030
- 11-22 `a5ce2f19d` B:XGA — Do not port: canonical only persists the highest voted round before signing (`667995157f`), with no vote lock/QC persistence; xdc-geth-audit-specific
- 11-22 `0eb008890` A:XDC — XDC freezer gap placeholder is not served from ReadHeaderRange (§5.3.4/Unit 12-070); port in Unit 12-070
- 11-22 `f6da44298` B:STACK — Do not port: `faststatesync` specific; legacy NodeData not retained
- 11-22 `f921ff7e6` A:XDC — Approved (C-048, including merged C-061 eb76546fc, assigned to U10-080/U07-045/U12-030): persist committed block marker, startup loading and DB fallback, SetHead/SetHeadWithTimestamp/startup rewind guards, cache cleanup, and reorg new-chain hash check
- 11-22 `d2d1aec42` A:DEV — canonical only reads existing snapshot; port in Unit 06-100
- 11-22 `4fa34f002` A:XDC — Approved (C-049, assigned to U06-105/U06-100/U06-140): write round-to-epoch-block cache only after header acceptance; single-entry cache hit validates canonical chain; GetV2BlockByHeader only resolves locally available headers; record poisoned-cache conservative difference and pre-deployment soak
- 11-22 `64149df70` B:XGA — Do not port: xdc-geth-audit open empty-tx chains check sender nonce before Finalise; no canonical source, canonical routeEmpty has no nonce check/increment and ChainID 5151/5050/5551 special-casing is not adopted (issue §3.9)
- 11-22 `da19abc4b` A:DEV — dev already has canonical admission/miner semantics; port in Units 15-010 and 15-020
- 11-22 `ceeae97a4` B:STACK — Do not port: XDPOS2/NodeData
- 11-22 `b9de97ac3` A:DEV — canonical once per head; port in Unit 15-020
- 11-22 `44415c26b` B:XGA — Do not port: XDPOS2
- 11-22 `c63780328` A:XDC — Approved (C-051, assigned to U15-100): when the demoteUnexecutables queue rejects a tx, synchronously remove the lookup and price heap orphan entries
- 11-22 `fc2673f6a` A:DEV — canonical has a cap; port in Units 02-040 and 06-020
- 11-22 `69ad1626b` A:XDC — Approved (C-052, assigned to U16-030): change eth_getMasternodes to take an rpc.BlockNumber parameter and fix the shared dev-upgrade/canonical defect; four internal calls use an unexported helper
- 11-22 `c67f26627` B:XGA — Do not port: xdc-geth-audit bulk-sync
- 11-22 `ef0fedcaa` A:XDC — geth `eth_simulateV1` header-only reader/simulated V2 header must not panic in Finalize; reward step skips on non-epoch-switch; new-stack interface adaptation is assigned to Units 09-060 and 16-080; port in Units 09-060 and 16-080
- 11-22 `ba7901222` A:DEV — canonical `VerifyEip1559Header`; port in Unit 06-070
- 11-22 `aa266d6c1` A:DEV — dev already has this file and rules, already covered by the task; port in Unit 09-060
- 11-22 `8264c1f13` A:DEV — new baseline must keep dev's rejection of type 3; port in U09-050 via `ValidateBody` rejecting type-3 blob transactions on IsXDC (all tx routes) with `hunt14_blob_tx_xdc_test.go`
- 11-22 `02e858f4e` A:DEV — canonical has no such relaxation; port in Units 09-050 and 12-070
- 11-22 `80ebf6ca5` A:XDC — XDC-HUNT-39 read-only canonical reward file follows dev-upgrade, port in Unit 16-020 (getRewardByAccount canonical header-hash file selection; U10-050 covers reward calculation only); XDC-HUNT-41 atomic reward file writes approved (C-066, assigned to U10-140/U16-020): V1/V2 reward files are atomically written via a same-directory temporary file + fsync + rename
- 11-22 `986efeccf` A:XDC — Approved (C-060, landed merged with d9378e385): the early iteration where a missing block body must not count as zero signing tx has already been merged into the final implementation
- 11-22 `00a46a583` A:XDC — XDC fork compatibility validation (`CheckXDCCompatible`); scope limited to dev-upgrade fields (passed XDC fork blocks, epoch/gap, V2 switch, passed-round V2 config), excluding xdc-geth-audit-only `V2.BALSealBlock`/`V2.RoundSkipTCBlock` config fields (`d2d3543ab`/`5e55c63da` are A:XDC with their seal-binding mechanism adapted by U06-105 but their `V2.BALSealBlock` config field not introduced; `5966fb533`/`20a726152` are B:XGA); port in Unit 03-060
- 11-22 `2deb1221c` B:XGA — Do not port: `sync_xdc` snap, §5.5.12
- 11-22 `a74a574ed` B:XGA — Do not port: `sync_xdc`
- 11-27 `0978257f3` A:DEV — dev already has canonical admission/miner semantics; port in Units 15-010 and 15-020
- 11-27 `0e94ca80e` A:XDC — Approved (C-055, assigned to U12-060/U12-070): new tree complete-block determination must match by receipt root (DeriveSha after restoring receipt type/bloom); replacing a placeholder writes tx lookup, and without receipts the placeholder is kept; do not copy the sync_xdc implementation
- 11-27 `0f441d738` B:XGA — Do not port: xdc-geth-audit sync_xdc bulk-sync path; dev has no counterpart
- 11-27 `132e4f975` B:XGA — Do not port: canonical has no stored lock (only the highest voted round from `667995157f`); xdc-geth-audit BFT persistence is specific
- 11-27 `1c437ee02` A:XDC — QC validation rules above/below the XDC fast-sync anchor (Unit 12-070); port in Unit 12-070
- 11-27 `213bd0ef5` A:XDC — Adopted (F-2026-19609, U06-100): lock votes to the certified block — same `processQC` lock-target fix as `0a48b0990`, with an adapted `lock_certified_19609_test.go` regression (sibling rejected, child extending the certified block voted, older certificate does not lower the lock); the `rawdb.WriteBFTLockQC` persistence hunk (F-2026-19774) is not adopted (dev-upgrade persists only the highest voted round per `667995157f`)
- 11-27 `221fab689` A:DEV — canonical epoch convention; port in Unit 16-020
- 11-27 `2eaf10f70` A:XDC — Adopted import-path-only portions (U16-030): `ImportChain` checkpoint batch splitting and `MakeChain` `AttachConsensusV1Hooks` plus `cmd/utils/import_gap_test.go` (`TestImportChainStartsABatchAtEachCheckpoint`/`TestImportCheckpointEpoch`/`TestAttachXDPoSV1Hooks`); do not port xga-only poisoned gap-snapshot seeding or strict deferred V1 recheck internals (F-2026-19602/F-2026-19462 xga internals excluded)
- 11-27 `4752879f5` B:POLICY — Do not port: privacy/ring-signature precompile has been removed from dev-upgrade
- 11-27 `4de16802a` B:XGA — Do not port: required-block challenge is xdc-geth-audit-specific (§5.5.12)
- 11-27 `5966fb533` B:XGA — Do not port: xdc-geth-audit gate not enabled, no canonical counterpart; no dev encoding
- 11-27 `5b554306a` B:XGA — Do not port: xdc-geth-audit open empty-tx chains check and increment sender nonce (ChainIDs 5151/5050/5551 only); no canonical source, 5050/5551 configs are not ported, and canonical routeEmpty has no nonce check/increment (issue §3.9)
- 11-27 `662cbe065` A:DEV — dev-upgrade already has canonical verifyTC candidate/active signer set semantics; port in Unit 06
- 11-27 `6d174ded2` A:XDC — dev-upgrade reads the fee owner per transaction unconditionally; canonical pre-TIPUpgradePenalty reads it once per block; port the TIPUpgradePenalty gate (core.Process/ApplyTransactionWithEVM and miner/worker parity, tracing stays per-tx) in Unit 09
- 11-27 `935596439` B:XGA — Do not port: xdc-geth-audit gate not enabled, no canonical counterpart; no dev encoding
- 11-27 `9419c4bbf` A:DEV — dev-upgrade Localnet configuration is consistent; port in Unit 03
- 11-27 `b054a3002` M:META — No implementation
- 11-27 `b1c823e75` B:XGA — Do not port: eth/sync_xdc.go header-race winner is an xdc-geth-audit-specific sync implementation
- 11-27 `b7ecdb1b2` M:META — No implementation
- 11-27 `bfb5f3bfc` A:XDC — Approved (C-063, parallel baseline iteration landed via PR #106): parking logic matches 7f13136cd apart from XDC-HUNT comment wording
- 11-27 `c6bbae16e` A:XDC — TC gap validated against the round epoch before loading the snapshot; merged into Unit 06 BFT hardening work; port in Unit 06
- 11-27 `ca4042205` B:XGA — Do not port: auto-checkpoint-pivot is an xdc-geth-audit sync mechanism; do not port
- 11-27 `d5863b945` A:XDC — setNewRound/UpdateParams/initial mine period dispatch has no goroutine race; merged into Unit 06 BFT hardening work; port in Unit 06
- 11-27 `d84346d7e` B:XGA — Do not port: CheckpointSyncNoStateActive specific; dev has no no-state leader relaxation
- 11-27 `d9378e385` A:XDC — Approved (C-060, assigned to U10-030): penalty hook and the single GetSigningTxCount reward walk return an error (adapted to existing consensus.ErrMissingPenaltyBlock instead of audit ErrPenaltyDataUnavailable) instead of 0 signing tx when the block body is missing within the window; the Apothem epoch-switch replay test is retained gated by optional environment
- 11-27 `dbde1f023` B:XGA — Do not port: gap proof/bulk-sync, §5.5.12 explicitly says not ported
- 11-27 `e1c3605ef` M:META — No implementation
- 11-27 `e422971ec` M:META — No implementation
- 11-27 `e6b0308d4` B:XGA — Do not port: xdc-geth-audit sync_xdc path; dev has no counterpart
- 11-27 `ea523d947` A:DEV — XDC reward RPC returning credited reward follows dev-upgrade (Unit 16-020); do not copy the xdc-geth-audit implementation; port in Unit 16-020
- 11-27 `ea621dc76` A:DEV — dev-upgrade already has the no-canonize/validation path (no state-error masking, unlike xga `canMaskMissingState`); no-canonize/state-root-mismatch regression in U09-080
- 11-27 `eb76546fc` A:XDC — Approved (C-048 merged item, originally C-061): committed marker persistence/startup loading and reorg new-chain hash check merged into C-048 implementation
- 11-27 `b1be9743f` A:XDC — minePeriodCh non-blocking send avoids blocking non-miner nodes/goroutine leaks; merged into Unit 06 BFT hardening work; port in Unit 06
- 11-27 `7f13136cd` A:XDC — Approved (C-063, assigned to U14-090 (U15-110 explicitly leaves this future-NewBlock handler to U14-090)): future NewBlock parking count/byte/known-parent/dedupe/known-block early return, plus verify-first and 5-strike disconnect of invalid peers; subsumes earlier NewBlock parking iterations 584eafc1c/bfb5f3bfc (584eafc1c is an ancestor; bfb5f3bfc is a parallel commit on another branch landed via PR #106; both are in the baseline and their parking logic in eth/handler_eth.go matches apart from XDC-HUNT comment wording)
- 11-27 `b6fe87262` B:XGA — Do not port: `sync_xdc` bulk-sync
- 11-27 `e91162e24` A:XDC — QC validation rules above the XDC fast-sync anchor (Unit 12-070); port in Unit 12-070
- 11-27 `517b1deec` B:XGA — Do not port: gap proof/bulk-sync, §5.5.12 explicitly says not ported
- 11-27 `28918f6ab` B:XGA — Do not port: CheckpointSyncNoStateActive specific
- 11-27 `b35ff7b87` B:XGA — Do not port: `core/txpool/txorder` is a geth v1.17.11 upstream package absent from dev-upgrade; this commit keys the fee-cap exemption on `KnownSpecialCall`, inconsistent with dev-upgrade's `IsSpecialTransaction` approach; decision 5.4.2
- 11-27 `0d2a6fb08` A:DEV — XDC reward RPC returning credited reward follows dev-upgrade (Unit 16-020); do not copy the xdc-geth-audit implementation; port in Unit 16-020
- 11-27 `5224d9f14` A:DEV — canonical checkpoint convention; port in Unit 16-020
- 11-27 `bc581847b` A:XDC — Adopted import-path-only portions (U16-030): `ImportChain` checkpoint batch splitting and `MakeChain` `AttachConsensusV1Hooks` plus tests (same work as `2eaf10f70`); do not port xga-only poisoned gap-snapshot seeding or strict deferred V1 recheck internals
- 11-27 `0a3ab0e4d` M:META — No implementation
- 11-28 `152c50329` M:META — No implementation: merge main into hacken/r3-other-findings; resolution keeps xga-branch additions (forensics panic recovery, missing-trie-node handling, rollback-branch verification in `eth/sync_xdc.go`, XDPOS2 header-reply dispatcher) — xga-only, not ported per §5.5.12
- 12-16 `ec5fc0032` M:META — No implementation
- 12-16 `2817de0b0` A:DEV — dev `pendingMinTipForHeader` default; port in Unit 10-100
- 12-16 `46a253745` A:XDC — task already lists `setFeeDefaults`; port in Unit 16-080
- 12-16 `5657cfd39` A:DEV — XDC XDPoS web3ext module case/method names follow dev-upgrade (Unit 16-060); dev has no xdc module so it is not ported; port in Unit 16-060
- 12-16 `1b47e8a1c` A:XDC — V1/V2 dispatch for the four XDPoS snapshot methods present in dev-upgrade (`GetSnapshot`/`GetSnapshotAtHash`/`GetSigners`/`GetSignersAtHash`) in U06-105 with RPC regressions in U16-020; audit `consensus/XDPoS.API.GetCandidates`/`XDPoS_getCandidates` is xga-only and not ported (canonical dev-upgrade `eth_getCandidates` stays on `internal/ethapi.BlockChainAPI` and is ported in U16-030)
- 12-16 `97dc2c7f0` A:DEV — dev uses 5/6/7; port in Unit 13-040
- 12-16 `2adc47bba` A:DEV — XDC networkInformation/getRewardByAccount response fields follow dev-upgrade (Unit 16-020); do not copy the xdc-geth-audit extra shape; port in Unit 16-020
- 12-16 `6bd3d4cf5` B:XGA — Do not port: `xdc_sync_opts`/`sync_xdc`
- 12-16 `debef19d4` A:XDC — signing tx checks sender/nonce before finalise to avoid the Amsterdam BAL fork; merged into Units 09-060 and Unit 15 triage hardening work; port in Unit 09-060
- 12-16 `b6abb5858` M:META — No implementation
- 12-16 `4e27a8115` B:XGA — Do not port: xdc-geth-audit bulk-sync
- 12-16 `1a8b3ef95` B:POLICY — Do not port: generic freezer fix for the legacy xdc-geth-audit import path leaving empty blocks missing receipts; keep upstream geth freezer and do not port (XDC new-stack import writes complete receipts; if actual testing requires it, handle separately via the individual approval process)
- 12-16 `9822e8699` M:META — No implementation
- 12-16 `a6d7b9b39` M:META — No implementation
- 12-16 `418c23d6a` M:META — No implementation: r15 repository uplift to XDCIndia/go-ethereum `c9091acea` without the 28 PQ lab commits (chains 5051-5061), copied with the r13/r14 filter (41 non-test Go files: four revert conflicts resolved to keep #2381 V2 snapshot and #2339 timeout gap path, `go mod tidy` drops cloudflare/circl, five edited test files stay audit-form and duplicate F-2026-20610 test removed); XDC behavior remains dev-upgrade
- 12-16 `5bf928f14` M:META — No implementation (old triage baseline)
- 12-17 `57b53ccee` M:META — No implementation: r16 reference uplift: genuinely merge upstream geth (`8f1cb1550`) and drop 28 PQ lab commits; non-implementation, XDC behavior still follows dev-upgrade
- 12-17 `a3a4adf7e` M:META — No implementation: PR #109 merge
- 12-17 `991b4716c` A:XDC — r17 (work #2391): XDC log index `HistoryWindowStart` indexes from the history window start + 1-minute retry for missing receipts; see §5.5.9/Unit 16-110; port in Unit 16-110
- 12-17 `6380cdb65` A:XDC — r18 (work #2393/#2392): history tail placeholder range batch check (100k/batch) and progress logs; see §5.3.4/Unit 12-060; port in Units 12-060 and 12-070
- 12-17 `6480bc9a8` A:XDC — r19 (squashed work #2394/#2395/#2396; work-to-local mapping see §1.1): work #2394 `a59ef771b` (TD backfill anchor missing fallback to seed genesis/wait retry) and work #2395 `ee58b1636` (no-`-` XDC network name rename; the ERA read-back test was not squashed locally) are **adopted**, merged into §5.3.6/§5.3.2 and Units 03-050, 11-060, 16-070 (the ERA read-back test is delivered as a new-xdc test in U16-070); work PR #2396 (fixes #2349, no local work commit `cad5b9fc244847f4f0c16913f5f0487524c4bf14`) devnet V2 higher QC round shorter-branch fork choice is listed as candidate C-065, **reviewed as not implemented and recorded** (§3 C-065, §5.4.3)
- 12-18 `58dd0603a` M:META — No implementation: r20 (audit-only): remove the `XDPoS_getPqSchedule` console entry that does not exist in the audit tree (work main keeps PQ); new-xdc does not port PQ methods/entries, Unit 16-060 keeps the dev-upgrade 12 method table

## 3. Individual Approval Item Index

The table below corresponds one-to-one with the main-text "Approval item NNN"/candidates `C-NNN`. Review results as of 2026-12-20: 23 candidates reviewed — 20 candidates approved (merged into the corresponding U tasks by "placement", of which `C-061` merged into `C-048`; `C-066` retains only XDC-HUNT-41 atomic writes, and XDC-HUNT-39 was adopted as A:XDC); `C-020` and `C-033` were reviewed as not applicable (not implemented); `C-065` was reviewed as not implemented and recorded. Approved items are implemented according to the inline "approved" notes and the commit/adaptation notes in the U tasks. For merged entries, the "Commit" column lists all relevant commits and the final implementation; additionally (work-to-local mapping see §1.1): work #2394 `a59ef771b` (TD backfill anchor nil guard) and work #2395 `ee58b1636` (no-`-` XDC network name) within r19 `6480bc9a8` are **adopted** (assigned to U03-050, U11-060, U16-070), not candidates and do not occupy C numbers.

| ID    | Commit                                                                                     | Date  | Placement                                                                   | Commit subject                                                                                                                                                                |
| :---- | :----------------------------------------------------------------------------------------- | :---- | :-------------------------------------------------------------------------- | :---------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| C-006 | `a2dd99f5c`                                                                                | 10-22 | U06-120 (approved)                                                          | consensus/XDPoS: stop qc/tc recovery at the first non-masternode signer (CertiK P3)                                                                                           |
| C-007 | `20869c5fb`                                                                                | 10-23 | U06-100 (approved, lock fix only, no persistence restore)                   | consensus/XDPoS: write highestselfminedround under the engine lock in seal (review R4-W02)                                                                                    |
| C-008 | `380b31362`                                                                                | 10-23 | U06-100 (approved)                                                          | consensus/XDPoS: drop the unlocked signer read in the v2 calcdifficulty (review R2-W03)                                                                                       |
| C-010 | `5e558f2ff`                                                                                | 10-23 | U06-100/U06-120 (approved)                                                  | consensus/XDPoS: read the highest qc and tc under the lock in syncinfo verification (review R1-A03)                                                                           |
| C-013 | `6f4050685`                                                                                | 10-23 | U10-030 (approved)                                                          | eth/hooks: return the reward-signers error instead of exiting (review R1-F01)                                                                                                 |
| C-016 | `8b2d44e7e`                                                                                | 10-23 | U06-070 (approved)                                                          | consensus/XDPoS: read c.signer under c.lock in prepare and calcdifficulty (review R2-W01)                                                                                     |
| C-018 | `e26a9f0c3`                                                                                | 10-23 | U06-100 (approved)                                                          | consensus/XDPoS: read currentround under the lock in vote and timeout verification (review R1-A02)                                                                            |
| C-020 | `eab5fd9c9`                                                                                | 10-23 | Not implemented (not applicable; target sync_xdc not ported)                                            | eth: check the returned hash in fetchheaderbyhash (review R3-S01)                                                                                 |
| C-025 | `93997f84f`                                                                                | 10-26 | U06-100/U06-120 (approved)                                                  | consensus/XDPoS: pool votes up to 5 rounds ahead                                                                                                                              |
| C-032 | `75c149452`                                                                                | 11-22 | U13-020 (approved, legacy path adaptation)                                  | F-2026-20596: run checkBodyItemCounts on version-100 bodies before hashing                                                                                                    |
| C-033 | `8866a463e` (same as `703f25818`)                                                          | 11-22 | Not implemented (not applicable; dev-upgrade fullVerify already has A:DEV ab1b7b90c) | F-2026-19614: reject an unassigned M2 on the light path after TIPRandomize                                                                                                    |
| C-035 | `aa8f95f8f`                                                                                | 11-22 | U12-060/U12-070 (approved, semantic adaptation)                             | F-2026-20637, F-2026-20613: check prefetched bodies and receipts against the header before the write                                                                          |
| C-043 | `530bfd537`                                                                                | 11-22 | U16-070/U16-110 (approved, XDC default 5000, non-XDC 0)                     | XDC-INT-04, XDC-INT-06: cap eth_getLogs block spans by default, after resolving block tags                                                                                    |
| C-048 | `f921ff7e6` (including merged C-061 `eb76546fc`)                                           | 11-22 | U10-080/U07-045/U12-030 (approved)                                          | F-2026-19773, XDC-INT-01, XDC-HUNT-29: keep the committed block marker across a restart and guard rewinds with it |
| C-049 | `4fa34f002`                                                                                | 11-22 | U06-105/U06-100/U06-140 (approved)                                  | XDC-HUNT-20: write the round-to-epoch-block cache only for an accepted header                                                                                                 |
| C-051 | `c63780328`                                                                                | 11-22 | U15-100 (approved)                                                          | XDC-HUNT-47: drop a demoted tx from the lookup when the queue refuses it                                                                                                      |
| C-052 | `69ad1626b`                                                                                | 11-22 | U16-030 (approved, dev-upgrade bug fix)                                     | XDC-HUNT-42: make eth_getMasternodes take a block number                                                                                                                      |
| C-055 | `0e94ca80e`                                                                                | 11-27 | U12-060/U12-070 (approved, semantic adaptation)                             | F-2026-20610: require the receipt root for a non-empty block to count as complete, and write tx lookups and receipts when PrimeAncestorBodies replaces a placeholder                             |
| C-060 | `d9378e385` (including `986efeccf`)                                                        | 11-27 | U10-030 (approved)                                                  | F-2026-19637: do not count a missing block body as zero signing transactions, and add the Apothem epoch-switch replay test                                       |
| C-061 | `eb76546fc`                                                                                | 11-27 | U10-080/U07-045/U12-030 (approved; merged into C-048 `f921ff7e6`)                      | F-2026-19773: keep the committed block marker across a restart, and refuse a reorg that replaces the committed block hash |
| C-063 | `7f13136cd` (subsumes ancestor `584eafc1c` and parallel `bfb5f3bfc`; both in `xdc-geth-audit` `main`)                                           | 11-27 | U14-090 (approved; U15-110 explicitly leaves C-063 to U14-090)                                                  | F-2026-20605: park future NewBlocks within a byte bound, require a known parent, drop known blocks before import                                         |
| C-065 | work PR #2396 (`6480bc9a8` squash; local lacks `cad5b9fc244847f4f0c16913f5f0487524c4bf14`; mapping see §1.1) | 12-17 | Not implemented (work PR #2396 fixes #2349; devnet V2 higher-QC-round shorter-branch fork choice; see §5.4.3) | audit: TD backfill nil guard, hyphen-free XDC network names, devnet V2 fork choice (r19) (#112) |
| C-066 | `80ebf6ca5`                                                                                | 11-22 | XDC-HUNT-39: U16-020 (read canonical reward file, adopted as A:XDC); XDC-HUNT-41: U10-140/U16-020 (approved)                  | XDC-HUNT-39, XDC-HUNT-41: read only the canonical reward file and write reward files atomically                                                                  |
