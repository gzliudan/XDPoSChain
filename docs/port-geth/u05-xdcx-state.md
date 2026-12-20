# XDCx/tradingstate and XDCxlending/lendingstate

> Governing plan: [docs/port-geth/plan.md](plan.md) (the single normative source). This file records only the task checklist for this unit (tasks, titles, contents, notes); if there is a conflict with the plan, the plan prevails. Global tasks are implemented in `U01→U16` numerical order, and tasks within a unit are also implemented in increasing task-number order (all prerequisite task numbers are smaller than the current task number; for task-level dependencies and unit-level prerequisites, see `tasks.md`).
>
> Do not use empty stubs for XDCx/lending; trie key encoding/order/lending processing match dev-upgrade; prerequisite state packages must not depend on `consensus/XDPoS`.

## Task U05-010

- Title: `feat(XDCx): port trading state package`
- Content: `XDCx/tradingstate/**` and tests; on the new `triedb.Database`/trie, complete the extended iteration and root compatibility adaptation required by the dev-upgrade order book/lending book (`TryGetBestLeftKeyAndValue`/`TryGetAllLeftKeyAndValue`/`TryGetBestRightKeyAndValue`, `TryGet`/`TryUpdate`/`TryDelete`, `Commit` callbacks and corresponding semantics of the old `trie.Database`), and add order-book/deterministic-left-right iteration and trie root golden tests; adapt `XDCXTrie`/`cachingDB` to geth `trie.New(..., database.NodeDatabase)` and `*triedb.Database` (do not port dev-upgrade `trie/preimages.go`; reuse geth `triedb/preimages.go`): constructor accepts `*triedb.Config`/preimages setting (default disabled), `GetKey` checks its `secKeyCache` then `triedb.Preimage(common.BytesToHash(shaKey))`, `Commit` converts `secKeyCache` to `map[common.Hash][]byte` using `common.BytesToHash([]byte(hk))` and calls `triedb.InsertPreimage` before forwarding nodes through `triedb.Update(..., nil)` (no `UpdateDb`/`triestate`), cache recording/querying is enabled only when `triedb.PreimageEnabled()` is true, and `TryDelete` drops the cached preimage entry; add enabled/disabled `GetKey`/commit/delete/persistence tests.
- Notes: This unit is merged before U06 (`consensus/XDPoS/utils/types.go` references `tradingstate`; depends on U04-030's `core/state` XDC methods); the complete trie extension adaptation is delivered with this commit and does not wait for U11-040; reuse geth `triedb.Database` preimage API instead of adding `trie/preimages.go`; when preimages are enabled, `GetKey` returns cached/committed/restarted preimages and when disabled returns `nil` without writing `secure-key-` records; U08-110/U16-070 wire the resolved `--cache.preimages` setting and U11-040 verifies pathdb persistence.

## Task U05-020

- Title: `feat(XDCxlending): port lending state package`
- Content: `XDCxlending/lendingstate/**`, reusing/extending U05-010's trie compatibility adaptation and covering range/extremum iteration of the lending book and root consistency tests, without waiting for U11-040; apply the same `XDCXTrie`/`cachingDB` `*triedb.Database` preimage forwarding (`Preimage`/`InsertPreimage`/`PreimageEnabled`, `GetKey`, `Commit` cache conversion, enabled/disabled tests) and do not add `trie/preimages.go` or old `triestate`/`UpdateDb` dependencies.
- Notes: This unit is merged before U06 (depends on U05-010 `XDCx/tradingstate` and U04-030 `core/state` XDC methods); preimage behavior matches U05-010 and geth `triedb.Database` semantics.

## Pre-start dev-upgrade basis commits

Commits from the complete dev-upgrade history that `dev-upgrade-ledger.md` classifies under this unit's tasks (`A:U05-xxx`) but that are not cited in a task section above. These are ledger candidate anchors only: pre-start rows are rubric-derived and not individually reviewed; the code and tests ported by the tasks, not this list, are the source of truth (per-commit mapping in the ledger):

- `U05-010`: `66e96b507c2514468bc6df4a49fca8c8dd4a3517`, `181b23a767eba1f15d7f7365bbf5cdcb04a423c0`, `95e108c3e9e0823d23693084bb807608d0e66d49`
- `U05-020`: `398d9b693d15610a765f3e13c7ff912c84eb533a`, `0c96e76992a48fa0357d09f14f6c83624fce7498`, `6b20f9ad8873f48453055d78a1b4b96d2fbc64c5`, `0be5580b9883947c6b74d74875685b57e1153b1c`, `18d2dbad89a04107aa487390c8d26d6f84d92085`, `ebb2c3b2ea29238510960c8d4b4b25a89f524c53`, `89c51c5e6911d814b7370b10a2c6a1cb7d79e560`, `fbecb8c5a566c74248fa9fede461ea037c8e623f`, `8d1aa25de502555d3640419c5db4bfc410b9b416`, `9bb8c8cfd4370ea4454809356f00526b3fd15f4f`, `f4154d0479b3eb47aa7cdf819bdaa5dec773c9da`
