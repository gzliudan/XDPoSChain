---
status: accepted
---

# Store XDCx/lending auxiliary tries on the hash-scheme triedb over the XDCx side database

## Context

dev-upgrade persists two auxiliary state tries outside the main chain state: the `XDCx/tradingstate` order-book trie and the `XDCxlending/lendingstate` lending-book trie. Both live in the separate `<datadir>/XDCx` LevelDB (`XDCx/tradingstate/database.go`, `XDCx/XDCx.go:96`, `XDCxlending/XDCxlending.go:46`), not in the main chain database. Their roots are carried by special transactions in block data rather than by the header state root, and `GetTradingState` opens the root of any block so historical execution and RPC (`internal/ethapi/api.go:1134,1772`) can read the order book at that block. The old `trie.Database` backing them retains every node it commits; there is no path-style state window or snapshot generation for these tries.

geth v1.17.11's `triedb.Database` supports two backends (`triedb/database.go:85-113`):

- **pathdb** (`triedb.Config.PathDB != nil`) is the main state stack: linear diff layers over one disk layer (`maxDiffLayers = 128`, `triedb/pathdb/config.go:70`), a non-nil `triedb.StateSetWithOrigin` for every update (`triedb/pathdb/difflayer.go` `newDiffLayer` dereferences `states.size`), parent layers that must still exist in the layer tree, and state-history indexing gated by archive mode (`core/blockchain.go:301`, `triedb/pathdb/reader.go:217-220`). It cannot open an arbitrary historical trie root outside the live layer tree and does not accept a commit without a state set.
- **hashdb** (`PathDB == nil`, `HashDB: hashdb.Defaults`, `triedb.HashDefaults`) stores trie nodes by hash. `triedb.Database.Update` routes to `hashdb.Database.Update`, which ignores the `states` argument (`triedb/database.go:153-161`, `triedb/hashdb/database.go:537`), accepts arbitrary roots and retains them until explicitly deleted. `Preimage`/`InsertPreimage`/`PreimageEnabled` work identically through `triedb.Database` regardless of backend.

The plan originally directed `XDCXTrie.Commit` to call `triedb.Update(..., nil)` and U11-040 to land the auxiliary trie persistence layer on `triedb/pathdb`. On pathdb that is invalid: a nil `*StateSet` becomes a nil `*StateSetWithOrigin` and panics in `newDiffLayer` (`states.size`), and reusing `types.EmptyRootHash` as `parentRoot` has no matching layer once the disk layer moves past the empty root. The auxiliary tries are not part of the main state transition, snapshots or snap state history, so applying the main-state pathdb decision to them is a storage-model mismatch rather than a missing argument.

## Decision

1. Keep geth v1.17.11's `triedb/pathdb` + snapshot stack scoped to the **main state trie** (the account/storage trie rooted in the block header, snapshot generation and snap sync state history). The pathdb layer window, `StateHistory`/`TrienodeHistory` settings and state-history indexer do not govern the auxiliary tries.
2. Store the XDCx and lending **auxiliary tries** in the separate `<datadir>/XDCx` side database on geth's hash-scheme `triedb.Database`: `PathDB == nil` with `HashDB: hashdb.Defaults` (`triedb.HashDefaults`), preimages enabled only by the resolved `--cache-preimages` setting (default disabled for XDC nodes). Never back these tries with `triedb/pathdb` and never share the main chain `trie`/`pathdb` database or layer tree.
3. Trading and lending share the physical XDCx side database as in dev-upgrade, each with its own hash-scheme `triedb.Database` wrapper over that database (or an equivalent shared wrapper); the node lifecycle tracks and closes the side database once. `XDCx/tradingstate` and `XDCxlending/lendingstate` constructors accept the resolved hash-scheme `*triedb.Config`/preimage setting and open tries through geth `trie.New(..., database.NodeDatabase)` on the hash-scheme `triedb.Database`.
4. `XDCXTrie.Commit` calls `triedb.InsertPreimage` when enabled and forwards nodes through `triedb.Update(root, types.EmptyRootHash, 0, trienode.NewWithNodeSet(nodes), nil)` on the hash-scheme database. The `states` argument is nil because hashdb does not use state sets; `types.EmptyRootHash` as `parentRoot` avoids hashdb's missing-parent warning and does not require tracking a layer chain. All committed roots remain readable across commits, reorgs, `set-head` and restarts for as long as the side database is kept, matching dev-upgrade's historical-root behavior.
5. U05-010/U05-020, U08-110/U08-120, U11-040 and the persistence gates in `plan.md` cover the hash-scheme side-database wiring, preimage on/off persistence, arbitrary historical-root reads after restart and after main-state pathdb layer capping/pruning, and assert that auxiliary tries have no pathdb backend, no `StateSet`/layer-tree requirement and no main-state `triedb` sharing. Main-state pathdb tests remain unchanged.

## Considered options

- **Back XDCx/lending tries with `triedb/pathdb`.** Rejected: `triedb.Update(..., nil)` panics on `states.size`, pathdb requires a connected parent layer chain and a state set, its 128-layer window drops arbitrary historical roots needed by historical execution/RPC, and its state-history indexer models flat main-state accounts/storage rather than generic auxiliary trie keys.
- **Move auxiliary tries into the main chain `triedb`/pathdb.** Rejected: it would collide with the main state layer namespace, tie auxiliary trie retention to main-state pruning, require a datadir migration, and discard dev-upgrade's separate XDCx side database and datadir flags.
- **Introduce a custom auxiliary node store outside geth `triedb`.** Rejected: the hash-scheme `triedb.Database` already provides the trie node reader/writer and preimage APIs the adapters need, retains arbitrary roots, and needs no new storage format.
- **Keep pathdb for the main state only without documenting the split.** Rejected: without an explicit scope and ADR, U05/U11 would again route auxiliary tries through `triedb.Update(..., nil)` on pathdb and reintroduce the crash and historical-root loss.

## Consequences

- The main state keeps geth v1.17.11's pathdb + snapshot stack, snapshot/history defaults, snap/2 BAL support and archive/state-history indexing unchanged.
- XDCx/lending commits never panic on an empty state set, never depend on a pathdb parent layer, and remain readable at arbitrary historical roots across restart and main-state pruning points.
- Auxiliary trie nodes accumulate without path-style pruning, matching dev-upgrade's separate XDCx side database behavior; disk usage belongs to the XDCx side database and is independent of the main chain database.
- U05-010/U05-020, U08-110/U08-120, U11-040 and the plan's persistence gates must test the hash-scheme backend and side-database wiring; `pathdb` is not a valid backend for XDCx/lending tries.
