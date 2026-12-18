---
status: accepted
---

# Use geth's genesis and chain configuration flow and replace `XDPoS_getConfig` with `eth_config`

## Context

The dev-upgrade startup flow carries backfill, override markers, built-in drift adoption, legacy same-hash migration, custom startup/recovery layers and automatic repairs, and exposes a node-specific `XDPoS_getConfig` RPC view.

## Decision

Port geth's genesis and chain-configuration flow (`SetupGenesisBlockWithOverride`, `LoadChainConfig`, `Genesis.Commit`, `chainConfigOrDefault`, `CheckConfigForkOrder`, `CheckCompatible`) and remove dev-upgrade backfill, override markers, built-in drift adoption, legacy same-hash migration, custom startup/recovery layers and automatic repairs. Keep only the XDC consensus rules: full fork-switch ordering, mandatory XDC fields and system-contract addresses, sequence-trio/Petersburg and special-case dependencies, Gas2500x/EIP-1559 windows, the resolved-value `TIPBaseFeeBurnBlock` declaration check (the dev-upgrade `CheckBaseFeeBurnConfigDeclaration` is re-expressed over resolved values once presence tracking is removed), XDPoS schedule/V2 history checks, and the XDC `CheckCompatible` fields (including the head-round view). Validation uses a static Go ordered table in `params`. `LoadChainConfig` returns a stored or supplied config without calling `CheckConfigForkOrder` upstream, so the port adds the same `CheckConfigForkOrder`/`checkXDPoSSchedule` gate (`core/xdpos_schedule.go`) there for read-only resolvers.

A supplied genesis matching a built-in genesis hash must carry exactly the corresponding built-in `params.*ChainConfig` (`ChainConfig.Equal`); any difference is rejected. `--allow-builtin-config-override` remains parse-only deprecated syntax whose flag warns and does not affect validation, and the `AllowBuiltInCustomRecovery` TOML field in `ethconfig.Config` remains parse-only deprecated too. Decoding uses standard `encoding/json` tags: missing fields fail validation; only `foudationWalletAddr`, V2 `SwitchEpoch` and `tipUpgradeRewardBlock` (mapped to `TIPFixedRewardBlock`) remain readable while writes use canonical names for those three aliases; other keys keep their existing JSON names (`XDPoS`, `SkipV1Validation`). Keep `genesis/{mainnet,testnet,devnet}.json` and Go `core/genesis_alloc_*.go` as two default-genesis sources with consistency tests; add XDC `params/chainspecs/*.json` and check it against both; delete unused `genesis/XDCxnet.json`. Keep `XDC init mainnet|xinfin|testnet|apothem|devnet|<file>` (the `xinfin`/`apothem` aliases match the dev-upgrade init switch; a custom file must be complete geth `Genesis` JSON), `--chain-config-mismatch-policy` (four values, default `exit`, thin layer over geth `compatErr`), and direct `--set-head` (explicit flag clears `XDPoSV2HighestVotedRound`, other rewind paths do not). Remove `--delete-all-bad-blocks`, `DeleteAllBadBlocks` and its deletion path. Old datadirs, incomplete configurations and broken state fail with a resync hint; nothing repairs or backfills them.

Remove `XDPoS_getConfig`, `params/chainconfigview` and the web3ext `getConfig` mapping. Port EIP-7910 `eth_config` in the `eth` namespace, returning `current`/`next`/`last` entries with geth's `activationTime` (0 on XDC), `blobSchedule` (null on XDC), `chainId`, `forkId`, `precompiles` and `systemContracts`, plus `activationBlock` on XDC only (snapshot block; omitted on non-XDC so upstream EIP-7910 response/golden fixtures stay unchanged); omit `activeForks`. Select XDC snapshots from `GatherForks()` (the dev-upgrade helper at `params/config.go:1105`, ported with the XDC chain config; current at head, next at next configured fork, last at final fork; null when there is no next) and use XDC block semantics for precompiles/system contracts; non-XDC keeps geth's time-based `LatestFork`/`Timestamp` semantics. Record the removal/addition as the confirmed RPC difference from dev-upgrade.

## Considered options

- **Keep backfill, override markers, drift adoption and automatic recovery.** Rejected: they are the main source of complexity and drift, and old datadirs are rejected by the DB-version gate anyway.
- **Port `eth_config` unchanged, keep `XDPoS_getConfig`, or add `activeForks`.** Rejected: geth's time-based `LatestFork(t)` yields null snapshots on XDC's block forks; keeping the old method duplicates the view; `activeForks` adds a fork-name list to maintain.
- **Make `genesis/*.json` the single default-genesis source.** Rejected: keep the Go allocation constants and JSON files as two guarded sources, plus XDC chainspec consistency tests.
- **Keep `--delete-all-bad-blocks` as a no-op or allow same-hash overrides.** Rejected: geth has no bad-block deletion feature, and stored overrides need the removed marker/drift machinery.

## Consequences

- Existing incomplete configs, same-hash overrides and old/damaged datadirs fail at `init` or startup with a resync/migration hint; operators must supply complete configs or resync.
- `--chain-config-mismatch-policy` and `--set-head` still work on the simplified geth flow.
- Remove the generated backfill table/generator, `core/startup`, `params/config_compat.go`, `core/chainconfig_equal.go` and rawdb override-marker code; update fork-order rules together with any new XDC fork field.
- `XDPoS_getConfig` clients must switch to `eth_config`; both changes stay listed in the RPC diff whitelist and tests.
- `--allow-builtin-config-override` still parses but only warns, and `AllowBuiltInCustomRecovery` stays parse-only deprecated; `--delete-all-bad-blocks` and `DeleteAllBadBlocks` no longer exist. Embedded genesis/chainspec consistency tests remain a gate.
- `docs/upgrade.md` and RPC docs must describe the removed behaviour/flags and the `XDPoS_getConfig` → `eth_config` replacement.
