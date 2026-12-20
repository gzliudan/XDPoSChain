# Baseline import and engineering files

> Governing plan: [docs/port-geth/plan.md](plan.md) (the single normative source). This file records only the task checklist for this unit (tasks, titles, contents, notes); if there is a conflict with the plan, the plan prevails. Global tasks are implemented in `U01→U16` numerical order, and tasks within a unit are also implemented in increasing task-number order (all prerequisite task numbers are smaller than the current task number; for task-level dependencies and unit-level prerequisites, see `tasks.md`).
>
> Unit floor constraints: do not commit build artifacts; preserve upstream non-XDC files from being overwritten; when merging new geth tags later, follow the same import/tool-directory/engineering-file adaptation flow; Makefile/ci.go/internal-build APIs stay aligned, and checklist targets are not lost.
>
> Engineering acceptance gates: `make all` artifacts match the cmd list in decision 4.2 (no `cmd/geth`/`cmd/p2psim`, includes `XDC`/`bootnode`/`puppeth` and retained upstream tools); `make XDC` succeeds; `make generate`/`make tidy`/`make lint`/`make quick-test`/`make test` actually pass at U01 granularity; the `race-test` series and `make check-shards` are consistent locally and in `.github/workflows/ci.yml`; commands/paths in `AGENTS.md` (including the added `make lint` step), `README.md`, and `docs/develop.md` are tested one by one; `.pre-commit-config.yaml` hooks are executable (record if pre-commit is not installed locally).

## Task U01-010

- Title: `feat(build): import geth baseline tree`
- Content: Import the geth tree, rewrite module/imports to `github.com/XinFinOrg/XDPoSChain`, change the package name of the root package `interfaces.go` from upstream `package ethereum` to `package XDPoSChain`, and rewrite all repository-root package references `ethereum.*` to `XDPoSChain.*` (including `ethereum.SyncProgress` at `eth/downloader/downloader.go:285,302`, rewritten to `XDPoSChain.SyncProgress`; the `XDCx/token.go` `XDPoSChain.CallMsg` reference belongs to the later U08-110 XDCx port); set `version/version.go` to `4.0.0-alpha`; base `go.mod`/`go.sum` on geth and keep the tracked status of the already-tracked `go.sum`, do not wholesale overwrite with dev-upgrade old dependencies, add dependencies required by ported code such as XDC contract bindings and verify by running `make tidy`; check that `go 1.25.0` is consistent with the `tool` directive/`build/checksums.txt`, and establish a `make all` baseline.
- Notes: Do not commit build artifacts; keep module/version consistent with path rewrites.

## Task U01-020

- Title: `chore(build): port XDC Makefile and build toolchain`
- Content: Base `Makefile` on the geth v1.17.11 Makefile, maintain compatibility and port all existing commands/targets from the dev-upgrade Makefile, and preserve target semantics for `XDC`/`bootnode`/`puppeth`/`all`/`test`/`quick-test`/`race-test`/`race-test-full` (including bulk/group/groups/rpc)/`check-shards`/`lint`/`tidy`/`generate`/`baddeps`/`fmt`/`devtools`/`help`/`clean`, update `RACE_HEAVY`/package lists (`core`, `cmd/XDC`;
  - keep `consensus/tests/engine_v2_tests` out of `RACE_HEAVY` and CI heavy-group lanes until U10-170 ports that package and adds its entries) and Go 1.25, remove the `XDC-devnet-local` target that references the nonexistent `cicd/devnet` and document it in the change log (do not add the missing scripts);
  - base `build/ci.go` on the dev-upgrade version (558 lines, `install`/`test`/`lint`/`tidy`/`generate`/`baddeps`), adapt it to the `internal/build`/`internal/download` APIs, and preserve checklist target semantics;
  - retain upstream packaging commands `check_generate`/`check_baddeps`/`archive`/`debsrc`/`rpmsrc`/`nsis`/`keeper` etc.
  - only when they do not conflict with or alter the existing Makefile/CI, otherwise document their removal;
  - update `allToolsArchiveFiles` according to the cmd list (remove `geth`, retain `XDC`, etc.);
  - port `build/shard.sh`, `build/env.sh`, `build/checksums.txt`, `build/deb/completions/*` from dev-upgrade, align `build/checksums.txt`, the `Makefile` `devtools` target and the `go.mod` `tool` directive using the dev-upgrade baseline versions recorded in `build/checksums.txt` (`golang 1.25.14`, `golangci 2.15.0`, `protoc 27.1`, `protoc-gen-go 1.34.2`), and make `build/shard.sh`'s `RACE_SHARDS`/`check-shards` consistent with `.github/workflows/ci.yml`;
  - prepare tool archives under `build/cache/` with filenames matching the `build/checksums.txt` entries for the host platform and verify each archive's sha256 against `build/checksums.txt` (a worktree may reuse already-verified `build/cache/` archives);
  - get `make all/generate/tidy/quick-test/test` passing.
  - Also cover `f5492a96a7` (make fmt robust and align format checks).
- Notes: Keep `consensus/tests/engine_v2_tests` out of `RACE_HEAVY`, CI heavy-group lanes and shard checks until U10-170 creates that package; U10-170 adds those entries and lanes in the same change.

## Task U01-030

- Title: `chore(ci): port XDC GitHub workflows and container files`
- Content: Port `.github/workflows/ci.yml` from dev-upgrade and adapt it to the new tree (`go run build/ci.go generate`, `make check-shards`, the race shard matrix, `go run build/ci.go lint` aligned with the Makefile/ci.go; update branches/triggers for `new-xdc`) as well as `.github/workflows/{cache-cleanup,pr-notify-slack,publish-demo-image}.yml` and `.github/{no-response,stale}.yml`, checking referenced paths/image names; replace/delete conflicting upstream `.github/` files (`freebsd.yml`, `go.yml`, `validate_pr.yml`, `dependabot.yml`, `ISSUE_TEMPLATE/*`) with the dev-upgrade set; process each of upstream `.gitea/**`, root `Dockerfile`/`Dockerfile.alltools`, `oss-fuzz.sh`, `SECURITY.md`, `AUTHORS`, `.mailmap`, `.gitmodules`, `build/bot`, `build/nsis*`, `build/rpm`, `build/deb/ethereum`, `build/completions`, etc. item by item and record them in the U01 change log (`graphql/` is imported by `cmd/utils/flags.go`; `signer/` is imported by `accounts/external/backend.go` and `cmd/abidump/main.go`; retaining these files retains the corresponding upstream packages and `--graphql.*` flags, and deleting them requires synchronously removing references; replace or delete items that conflict with dev-upgrade CI/containers/build, keep harmless upstream generic files, delete items that cannot retain their upstream dependencies and record them); port and adapt `cicd/**` (`Dockerfile`, `.dockerignore`, `entry.sh`, `local/README.md`, `local/start.sh`, `puppeth.sh`, `README.md`), make `cicd/Dockerfile` run `make puppeth && make` and copy `build/bin/puppeth` and `build/bin/XDC` adjusted per the cmd list in decision 4.2 (explicitly `make XDC`, confirm `puppeth` is retained), and align the Docker Go version to go.mod 1.25.0 (do not adopt upstream 1.27).
- Notes: CI/cicd must be consistent with Makefile/shard/check-shards parameters; do not add heavy-group lanes for `consensus/tests/engine_v2_tests` until U10-170 creates that package and adds the `RACE_HEAVY` entry together with the CI lanes.

## Task U01-040

- Title: `chore(lint,repo): port lint, pre-commit, coderabbit and ignore config`
- Content: Port `.golangci.yml` from dev-upgrade (`allow-serial-runners: true`, formatters enable `gofmt`+`goimports`, `gofmt.simplify: true`, generated file/path exclusions), verify paths such as `core/genesis_alloc.go` exist in the new tree, and ensure `make lint` reports zero issues; port `.pre-commit-config.yaml` from dev-upgrade (conventional-pre-commit, Go hooks, `cmd/devp2p/internal/ethtest/testdata/` large-file exclusions), verify paths, and verify `.pre-commit-config.yaml` hooks are executable (record if `pre-commit` is not installed locally); adapt `.coderabbit.yaml` to the `new-xdc` branch regex, generated files and XDC generated bindings/`contracts/` exclusion paths; merge dev-upgrade and geth ignore entries in `.gitignore`, retaining `/.worktrees/`, `/build/_workspace/`, `/build/cache/`, `/build/bin/`, `cicd/devnet/tmp`, removing geth binary artifact names and adapting XDC cmd artifacts (do not carry dev-upgrade's `go.sum` ignore entry; `go.sum` stays tracked per U01-010); align `.dockerignore` (including dev-upgrade's `.git` exclusion and `build/_workspace`, test file exclusions); get the `make lint` baseline passing.
- Notes: Lint rules follow dev-upgrade; `make lint` reports zero issues.

## Task U01-050

- Title: `docs(repo): port AGENTS, docs, assets and agent config`
- Content: Adopt the dev-upgrade `AGENTS.md` (Pre-Commit Checklist with Formatting/Build All Commands/Tests/Tidy/Lint (`make lint`, corresponding to `build/ci.go lint`/`.golangci.yml`)/Generated Code, Conventional Commits/PR title format);
  - do not add a duplicate `Linting` section — adopting the dev-upgrade `AGENTS.md` replaces baseline's `4. Linting` (`go run ./build/ci.go lint`) with the adopted `5. Lint` entry aligned with new-xdc's `make lint`, and if baseline's `Dependency Hygiene` checklist item is retained, append it in sequence after `Generated Code`;
  - actually test each `new-xdc` command/path (`cmd/XDC`, `docs/agents/*`, `make race-test-full`, `make lint`);
  - port `.github/{copilot-instructions.md,pull_request_template.md,CONTRIBUTING.md,CODEOWNERS}` and update branch strategy/component names (`dev-upgrade` staging, `new-xdc` integration);
  - port `docs/agents/{domain,issue-tracker,triage-labels}.md`;
  - retain `GLOSSARY.md` and check the existing `new-xdc` revision (do not overwrite from dev-upgrade), check `new-xdc`/`XDC172` terminology, confirm the already-deleted `executed marker` entry and the ADR-0001 `_See_` references for `state window`/`fork ancestry`, and remove `_See_` links for ADR-0004/0005 that were not carried;
  - port `.agents/skills/use-modern-go/**` with the Agent system;
  - update the root `README.md` build/run instructions and port `assets/images/xinfin-logo.png`;
  - port and check `docs/{README,develop,solidity}.md`;
  - for `docs/upgrade.md`, remove backfill/override and switch to the geth mainline flow plus error-and-resync for old databases/missing config, with U16 adding new state-stack and migration notes;
  - port all of `docs/xdc/**` (U16 updates differences such as `eth_protocolVersion=172`);
  - retain `docs/adr/0002`, `0003`, `0006`, `0007` and check the existing new-xdc versions (do not overwrite from dev-upgrade;
  - `0006/0007` are already `accepted`), retain the existing new-xdc ADR-0008/0009/0010/0011/0012/0013 and check their `_See_`/links (including ADR-0013 references in plan/GLOSSARY/U03/U09), do not port ADR-0001, `0004`, `0005` and record them (`0004` is not ported because geth #21482's `eth/protocols/eth` split already exists in the geth v1.17.11 baseline and live `dev-upgrade` — dev-upgrade commit `6920f07082` is recorded `M:UPSTREAM` in `docs/port-geth/dev-upgrade-ledger.md` — so there is no layout refactor to port and only the ADR text is left out;
  - ADR-0004's "Snap stays out" was a scope boundary for that refactor, not a snap conflict;
  - U13/U14 apply the XDC wire adaptations directly in that package;
  - `0005` remains only in `dev-upgrade` history;
  - see `docs/adr/README.md` for the canonical gap dispositions);
  - delete conflicting upstream `docs/audits/*` and `docs/postmortems/*` and record it;
  - keep `.gitattributes` as is.
- Notes: `AGENTS.md` keeps the adopted `5. Lint` entry (`make lint`), and documentation commands are tested one by one; ADR-0008, ADR-0009 and the revised `GLOSSARY.md` are not overwritten from `dev-upgrade`; `.codebuddy/` is a local machine rules directory and is not committed; `docs/plans/` and `docs/reviews/` are already ignored by the global gitignore and are not committed.

## Task U01-060

- Title: `feat(cmd): add cmd/XDC entry and port cmd inventory`
- Content: Add the `cmd/XDC` entry skeleton, delete `cmd/geth`, fully port `cmd/bootnode` (including `--netrestrict`, v4/v5, glog initialization, and explicit XDC discv4 layout selection for its v4 listener per ADR-0012; `--v5` uses discv5 and is unaffected), retain upstream tools and restore the `puppeth` skeleton (full `puppeth` implementation is in U16-140), delete `cmd/blsync` (XDC has no beacon chain, so do not retain the beacon light client tool; keep the `beacon/` library package), do not reintroduce `cmd/p2psim`, `p2p/simulations` and `tests/fuzzers/abi` (absent from geth v1.17.11; document deletion reasons in the U01 change log); update Makefile/ci.go/cicd/Dockerfile references synchronously so `make all` artifacts match decision 4.2; retain upstream tool entry points; their XDC network support adaptation and tests are follow-up deliverables in U03-050/U16-070 (informational handoff, not a U01-060 exit prerequisite; the final deliverable must not retain ETH-only default paths).
- Notes: XDC has no beacon chain, so do not retain `cmd/blsync`; `cmd/XDC` does not retain `beacon.*` flags and does not wire catalyst/Engine API; keep the `beacon/` and `eth/catalyst` library packages and do not delete them; `cmd/utils`'s `Beacon*Flag`/`Blsync*Flag`/`MakeBeaconLightConfig` and `internal/flags.BeaconCategory` are deleted along with blsync. Verify `make XDC` succeeds after adding `cmd/XDC` (unit acceptance gate).

## Task U01-070

- Title: `test(internal,repo): port internal test helpers and test fixtures`
- Content: Port dev-upgrade `internal/testshort/short.go` (`Skip`, imported by 22 test files, including 11 `consensus/tests/engine_v2_tests/*`, `core/txpool/legacypool/legacypool_test.go`, `eth/protocol_test.go`, `ethclient/simulated/rollback_test.go`) and `internal/testutil/stack.go` (`CountStackFrames`/`WaitForStackFrames`, imported by `engine_v2/engine_close_test.go`, `eth/engine_close_test.go`, `ethclient/simulated/close_test.go`; introduced by `#3211` `553ea86178`); add self-tests; merge dev-upgrade XDC tests/generators and geth tests in `tests/`, retain `tests/testdata` etc., and verify `gen_*.go` matches `make generate`; port XDC protocol test-chain fixtures (including the 519 KiB `chain.rlp`, matching the `.pre-commit-config.yaml` large-file exclusion) and ethtest cases in `cmd/devp2p/internal/ethtest/testdata/`; do not port dev-upgrade old `p2p/simulations` and `tests/fuzzers/abi` (no longer in geth and unused by XDC); `p2p/rlpx/rlpx_test.go`/`p2p/transport_test.go` adopt upstream `p2p/pipes` dependency and retain dev-upgrade extra cases; verify `assets/`, `contracts/` generated binding exclusions are configured in `.coderabbit.yaml`.
- Notes: geth `internal/` does not have these two packages; port only the minimal baseline implementation and do not introduce other test helper packages.

## Task U01-080

- Title: `chore(build): upgrade golangci-lint to v2.16.0`
- Content: Upgrade the golangci section of `build/checksums.txt` from dev-upgrade's `2.15.0` to the latest `v2.16.0` (released 2026-12-09): update the `# version:golangci 2.16.0` line and the download URL line (`https://github.com/golangci/golangci-lint/releases/download/v2.16.0`), download the official `golangci-lint-2.16.0-checksums.txt` and replace the original identically named archive/package entries from it (entry set and per-platform archive names must come from that file; do not introduce `-source.tar.gz` or `.sbom.json`); synchronize the local cache `build/cache/golangci-lint-2.16.0-linux-amd64.tar.gz` and verify its sha256 matches the official `golangci-lint-2.16.0-checksums.txt` entry (the download and checksum verification are required U01-080 exit criteria; place the archive under `build/cache/` with the filename from `build/checksums.txt` and verify its sha256 against the matching `build/checksums.txt` entry, optionally reusing an already-verified `build/cache/` archive); rerun `make lint` and address new diagnostics from 2.16.0 relative to 2.15.0 while keeping 0 issues.
- Notes: `.golangci.yml` (`version: '2'`) format is unchanged in v2.16.0, so no config change is needed; upstream go.mod is `go 1.26.0` (required to build golangci-lint itself), and the precompiled binary is used for this repo's `go 1.25.0` module; the CI cache key includes the `build/checksums.txt` hash and will invalidate automatically; if the new version reports diagnostics on baseline code, handle them per the U01-040 lint configuration/fixes rather than rolling back the version.

## Pre-start dev-upgrade basis commits

Commits from the complete dev-upgrade history that `dev-upgrade-ledger.md` classifies under this unit's tasks (`A:U01-xxx`) but that are not cited in a task section above. These are ledger candidate anchors only: pre-start rows are rubric-derived and not individually reviewed; the code and tests ported by the tasks, not this list, are the source of truth (per-commit mapping in the ledger):

- `U01-020`: `30811ee58c94fe1b4d0093957ad106b126ade084`, `16f2bf33e13b3021c65fde3acaeda1cea0666301`
- `U01-050`: `5388c670455a747544d768b29c6d0d6d7a18d900`
