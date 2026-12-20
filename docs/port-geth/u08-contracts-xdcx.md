# contracts and XDCx/lending services

> Governing plan: [docs/port-geth/plan.md](plan.md) (the single normative source). This file records only the task checklist for this unit (tasks, titles, contents, notes); if there is a conflict with the plan, the plan prevails. Global tasks are implemented in `U01→U16` numerical order, and tasks within a unit are also implemented in increasing task-number order (all prerequisite task numbers are smaller than the current task number; for task-level dependencies and unit-level prerequisites, see `tasks.md`).
>
> `.sol` files are historical deployment records and remain as is: do not bump pragma and do not recompile with modern solc; `.json` ABI/bytecode and known differences are retained per `contracts/README.md`; the 12 `go:generate` entries must be reproducible; XDCx/lending do not use empty stubs; trie key encoding/order/lending processing match dev-upgrade.

## Task U08-010

- Title: `feat(contracts): port blocksigner wrapper, sources and binding`
- Content: `contracts/blocksigner/**` (wrapper, unit tests, `.sol`/`.json`/generated bindings/`generate.go`).
- Notes: None.

## Task U08-020

- Title: `feat(contracts): port multisigwallet wrapper and binding`
- Content: `contracts/multisigwallet/**`.
- Notes: None.

## Task U08-030

- Title: `feat(contracts): port randomize wrapper, sources and binding`
- Content: `contracts/randomize/**` (including random number tests and statedb helper tests).
- Notes: None.

## Task U08-040

- Title: `feat(contracts): port trc21issuer wrappers, bindings and simulation`
- Content: `contracts/trc21issuer/**` and tests.
- Notes: None.

## Task U08-050

- Title: `feat(contracts): port validator wrapper, sources and binding`
- Content: `contracts/validator/**` and tests.
- Notes: None.

## Task U08-060

- Title: `feat(contracts): port contract fixture, solidity 0.6 samples and README`
- Content: `contracts/tests/**`, `contracts/solidity_0.6/**`, `contracts/README.md`.
- Notes: None.

## Task U08-070

- Title: `feat(contracts): port shared contract utilities and tests`
- Content: `contracts/utils.go`, `contracts/utils_test.go` (validator/signer/randomness reading and system contract interaction); port `4f81f6ebdc` (#3070 sign tx uses on-chain nonce so stuck sign tx can be replaced) and `8d93eb6e3d` (#2213 imported-block sign tx uses pool nonce) plus regressions; per `67b74eb3c2`, set the randomize transaction gas limit (`txGasRandomize`) to 1,000,000 and cover it with tests.
- Notes: None.

## Task U08-080

- Title: `feat(contracts/XDCx): port XDCx contract sources, bindings and generation`
- Content: `contracts/XDCx/contract/**` (`.sol`/`.json`/generated bindings/`generate.go`) and verify `make generate`. Also cover `1ac4fb4e49` (version the v1 binding generation inputs).
- Notes: None.

## Task U08-090

- Title: `feat(contracts/XDCx): port XDCx wrappers, simulation and testnet helpers`
- Content: `contracts/XDCx/{*.go,simulation/**,testnet/**}`.
- Notes: None.

## Task U08-100

- Title: `feat(XDCxDAO): port XDCx leveldb database interface`
- Content: `XDCxDAO/{interfaces,leveldb}.go`; `NewBatchDatabase`/`NewBatchDatabaseWithEncode` return `(*BatchDatabase, error)`, an empty datadir uses the in-memory `rawdb.NewMemoryDatabase()`, and open failures are returned upward rather than logging and returning nil (`c408768b08`); change `XDCXDAO.Stat` in `XDCxDAO/interfaces.go` from `Stat(property string) (string, error)` to the geth no-argument `Stat() (string, error)` so `*BatchDatabase` can satisfy both `XDCXDAO` and `ethdb.Database` (Go cannot overload by parameter; keep all other legacy `XDCXDAO` methods such as `IsEmptyKey`/`Sync()`/`AppendAncient`/`TruncateAncients` unchanged), and complete the geth `ethdb.Database` lifecycle methods for `BatchDatabase` (`Stat()`, `SyncKeyValue`, `ReadAncients`, `AncientRange`/`AncientBytes`/`Tail`, `ModifyAncients`/`SyncAncient`/`TruncateHead`/`TruncateTail`, `AncientDatadir`, etc., delegated to the underlying `db` `ethdb.Database` while preserving empty/closed/error semantics; `BatchDatabase.Stat()` delegates to `db.db.Stat()` rather than dev-upgrade's old `Stat(property string)` `errNotSupported`); add compile assertions `var _ XDCXDAO = (*BatchDatabase)(nil)` and `var _ ethdb.Database = (*BatchDatabase)(nil)` plus tests for `BatchDatabase` lifecycle/Stat delegation (the `trackedDatabase{XDCXDAO: db}` embedding and `GetLevelDB()` tests live with `XDCx_test.go` in U08-110). Also cover `37c7a8ebe5` (ethdb range deletion support and XDCxDAO DeleteRange adaptation).
- Notes: Except for the `XDCXDAO.Stat` signature change from `Stat(property string)` to no-argument `Stat() (string, error)` (required to satisfy both `XDCXDAO` and `ethdb.Database`; `BatchDatabase.Stat()` delegates to the underlying `db.db.Stat()`), DAO interface/leveldb behavior matches dev-upgrade; keep all other legacy `XDCXDAO` methods unchanged, and test the empty-path in-memory DB, open-error propagation, and interface-satisfaction assertions.

## Task U08-110

- Title: `feat(XDCx): port order processor, token and XDCx service`
- Content: `XDCx/{order_processor,token,XDCx}.go` and `order_processor_test.go`/`token_test.go`/`XDCx_test.go`; port the XDCx transaction database lifecycle (`c408768b08`): `New(stack,cfg)` returns `(*XDCX, error)` and propagates open/tracking errors, an empty datadir uses the in-memory DB, register `node.Lifecycle` (`Start`/`Stop`) and `Stop` idempotently closes the transaction DB; `trackedDatabase` closes via `stack.TrackDatabase` and idempotently returns success on `leveldb.ErrClosed`; `node/node.go` adds `TrackDatabase(db ethdb.Database) (ethdb.Database, error)`, using v1.17.11 `ethdb.Database` methods implemented by U08-100's `*XDCxDAO.BatchDatabase` (tracking allowed only in initializing state; `TrackDatabase` rejects a nil database with an error, returns `ErrNodeStopped` when closed and `ErrNodeRunning` when running; `closeTrackingDB.Close` removes itself from `n.databases` before calling the underlying `ethdb.Database.Close()` exactly once regardless of its result and returns that underlying error, while `trackedDatabase.Close` converts only `leveldb.ErrClosed` to success idempotently and returns other errors; embedded `ethdb.Database` methods delegate unchanged, the v1.17.11 wrapper interfaces are preserved, and no master-only `UnwrapKeyValueStore` method is required because geth v1.17.11 has none); ensure `XDCx/token.go` uses the repository-root package type `XDPoSChain.CallMsg`; expose a preimages setting on `XDCx.Config`/`XDCx.New`, add a new `tradingstate.NewDatabaseWithConfig` constructor, and build a hash-scheme `triedb.Database` over the XDCx side database with it (`PathDB == nil`, `HashDB` defaults; default preimages disabled; ADR-0014) so the resolved `--cache.preimages` setting can be wired from U16-070. Also cover the `trackedDatabase{XDCXDAO: db}` embedding and `GetLevelDB()` in `XDCx_test.go` (for example `TestGetLevelDBCloseUnregistersFromNode`).
- Notes: `XDCx` must register its lifecycle before eth registration so the transaction DB closes only after block readers have stopped; `XDCx_test.go` and `node/node_test.go` cover open failure, empty directory, repeated Close, and node Close releasing LOCK. Add tests for `TrackDatabase` nil/initializing/running/closed branches, `closeTrackingDB.Close` map removal before the underlying Close on both success and error, `trackedDatabase` repeated Close returning success only for `leveldb.ErrClosed`, node Close closing a tracked DB once, and delegation of all embedded `ethdb.Database` methods without adding `UnwrapKeyValueStore`; `XDCx_test.go` also covers the `trackedDatabase{XDCXDAO: db}` embedding and `GetLevelDB()` (e.g. `TestGetLevelDBCloseUnregistersFromNode`).

## Task U08-120

- Title: `feat(XDCxlending): port lending order processor and service`
- Content: `XDCxlending/{order_processor,XDCxlending}.go` and tests; per ADR-0003, the price update time judgment in `order_processor` uses `chain.Config().XDPoS.IsSameEpoch(updatedBlock.Uint64(), header.Number.Uint64())` (returns false when unvalidated/schedule missing, and must not divide by zero directly); add same-epoch/cross-epoch/unset-config regressions; build the lending state cache on a hash-scheme `triedb.Database` over the shared XDCx side database with the XDCx preimages setting (`PathDB == nil`, `HashDB` defaults; separate triedb wrapper from trading; ADR-0014) so XDCx and lending preimage behavior is consistent.
- Notes: `IsSameEpoch` semantics use the params definition as the single source (ADR-0003).

## Task U08-130

- Title: `feat(accounts/abi/bind,ethclient/simulated): port XDC simulated backend helpers`
- Content: Keep upstream v1.17.11 `ethclient/simulated.NewBackend`/`Backend` on the catalyst `SimulatedBeacon` path and keep `NewSimulatedBackend`/`WithBlockGasLimit`/options unchanged for non-XDC and upstream tests; add an XDC non-beacon simulated backend behind the same exported `Backend` wrapper/model (a private XDC client implementation implementing the `simulated.Client` surface with its own database/blockchain/stack fields and mode-dispatched `Close`/`Commit`/`CommitWithReason`/`Rollback`/`Fork`/`AdjustTime`), and expose `NewXDCSimulatedBackend` in `accounts/abi/bind/backends` (plus XDC chainConfig constructor adaptation in `ethclient/simulated`) and `SimulateWalletAddressAndSignFn` in both `simulated` and `backends`; the XDC backend creates an in-memory DB, XDCx/lending transaction DB and temporary `node.Node`, starts `core.BlockChain` with the XDPoS engine (no `catalyst.SimulatedBeacon` and no Engine API `forkchoiceUpdated`), drives Commit/Rollback/Fork/AdjustTime via direct blockchain insertion/rollback, and `Close` is idempotent/concurrent-safe returning the first error, stopping the blockchain and closing its consensus engine before closing the node; include `80c48ec6ff` (#2740) non-XDPoS engine protection (`TestFilterBackendHeaderByNumberWhenEngineIsNotXDPoS`) and `553ea86178` engine-shutdown propagation, with `ethclient/simulated` `backend_test.go`/`backend_finalized_test.go`/`close_test.go` adapted to the v1.17.11 wrapper structure and `ethclient/gethclient` manual Close/temporary-directory workaround cleanup.
- Notes: Retain upstream `NewBackend`/`NewSimulatedBackend` and their options/tests; the XDC simulated backend is test-only and must not depend on `catalyst.SimulatedBeacon`; it depends on the previously ported `XDCx`/`XDCxlending` and `node.TrackDatabase` (U08-110); the constructor must not close the transaction DB or node prematurely; `Close` order is blockchain/engine then node, idempotent with concurrent callers returning the first/joined error; provide both `SimulateWalletAddressAndSignFn` helpers and keep the existing wrapper return type in `backends.NewXDCSimulatedBackend`.

## Pre-start dev-upgrade basis commits

Commits from the complete dev-upgrade history that `dev-upgrade-ledger.md` classifies under this unit's tasks (`A:U08-xxx`) but that are not cited in a task section above. These are ledger candidate anchors only: pre-start rows are rubric-derived and not individually reviewed; the code and tests ported by the tasks, not this list, are the source of truth (per-commit mapping in the ledger):

- `U08-010`: `9765dea721db12cc93c0a7866ccd2aafdcd87f2d`, `11c63d2180d6e5f695b75923d7d070132e77d25f`, `b1abaff88e09db291f76743e014b02df64ac4754`
- `U08-020`: `26affd91ab19f1dfb254656db1490dace70df270`, `7d162336fabfffae0fefecfdd4c19304822e77e3`
- `U08-030`: `5b26898ad58d8b04dd7e2f1153921cede58a53e1`
- `U08-050`: `0b6a7ed1ad14c174562f4dce2534e59bd408c304`
- `U08-070`: `0144ff73e57a0e8d86b9cbcc7a6af4d75b628688`, `e507c3b257740f1f8fb67ccda166b5eb76b0983b`, `3e43756fd7678ce88062c32671bd7559ff1c7a25`, `5132d7f7e00cf0835aee92382c3dc2ba29d3af11`, `c36642a0e1e3b4698baa8332627a859237142779`, `5bc578f4bc498efb16c0d28aed4b17c8a08b0136`, `0aab4ced98620ed268ad57e1dbcd010f72c74e4f`, `d8a786fc7aeff4b4c55deb5378c745979d6c39a8`, `c6886f92f28f1755d67f189e296af7f293897f68`, `e62fd0abe460a2c2fe4e70949bb2b493a421a05a`, `4624bbb988885159ba278a2053d29a122f3f6884`, `ba8e4f46bf79635e57e945235fb62fef1b2b5102`, `4ab49f2752e1da1e05505ff97e92066dd70e3776`, `e8336d27704593fb0cb464aba68645be7e27ed40`, `ae06c120a78d666c8402fd6dcd9b468a82834f00`, `006469322877bb78d78d656820f1a892cde4b91b`, `3f1aadb861ffc88747a00674f04e4346daa30fac`, `575e63b89481c5e9232144529f7eb0d915e1a652`, `823cd1e6efdda7cab72ab56128308143cfd8c3f9`, `fa02ac70cbc640ddea28ad3209d087581c4804ce`, `1e01e469f167bb313546c6f247df943eb32ffc24`, `7aa35671ad321592d38a0ba86ac1cf8f99dc655a`, `90fc55cb91110ebf8b504e0f0bde0e707f44bc1d`, `73b55f9815433d8de9524c1c5fb3b2531dae91d1`, `2c49f07ec38ab6f9fe1583efba343b3e976b4292`, `356a13e1095996b57bf10bdb7ecc859d20cd6451`, `264a6dc9dbeb60752fe0af71db9fef875a5a6157`, `7184da404f315eb9b77a78c0726c82760831b1b8`, `f51efe2fe663cef7083bb07b3aca7bff9f91cada`, `dc10103beafeb69ce024e494f252f0d91a036eaa`, `3d11656c456ee31831c4d63ac21aabdb86e41434`, `4e3cb79ff2472adb9edac2da5a79a3cf81e7fac7`, `9551a39a97328f015c06c32f5c03051ed8500ace`
- `U08-080`: `b0063d39b98b8da449c894f322530ca82947e1ca`
- `U08-110`: `55c2d47c45031693407e91ba0f04686b58b0f36f`, `f709ef2edb23b7a4d052f01cb151536640a6b28d`, `a1e5a9837758c015987c26499e1199fbfb48712c`, `94b3ca1eeb5dcbe883c66215857efa9e717f6ba3`, `7bbb05d672dd6291dfe3170e94f9af4ec68747af`, `2db2f9d1f731b57f12c6d9e389e9fe3e01948819`, `381226c506fc80d29b53ea562957c7ec39a2dabc`, `9c1492189d02f643b9e3576ea410a9f3feee163d`, `c6e4e880ea574cae1a2ac0d0500b29e885e4912d`, `15bbb5d3d5b00b7f5b3daa5d1b37021978b55959`, `21c62f9ef09dd426db2cecdcde64e8a19aa5b6a4`, `a3c392cdde982ed3f9a5140cb460bf3c227e8ebd`, `786e3793b01267b831c88db1ee7e8fd59d84441b`, `ff56f5e50f7fdd2912165bde608b60eba8c8e462`, `10af44cb935a5978910def3e994503118e3a6ebe`, `d49db0021610078d94f91ce551ea889416a90e25`, `7f856ffe672162dfa9c4006c89afb45a24fb7f9f`, `2663e6041f98afe1284b668bfdded4ed3d93ca2d`, `a8bd11f9d3f43f05d35f32983f7c0b82373a22d6`, `6770ce135e0f88df149ef0f320137e33bb1e5bb5`, `35dca4a7ca93357064056dd1b5797a5c4af3099a`, `117f02b3b637b0c20e8881e6d5ac3f32b9765f0f`, `ed2f00b61c679eac483e36b2bf56cd6f15edc3b3`, `5a667983c3291f3efe6c3b252a85e406ea52555f`, `c68a50489fc2f96813bb35fdf9858518ae94fe7b`, `f9a893dd1890f1662876b8f2571692f5eadd4af3`, `87896dcdf91e7579735f788c470bfd1f52a858ff`, `f2e08263cebc1ecae17dce92bc438c6814ba0d46`, `bd2419e7a36392cb6dcc8d2bf7c3283074597d6e`, `b10d8170c75d99dcb7310738851609585d9373e7`, `8a456132e56234938e8f3fe02a9b5fbbdb6650c7`, `4b1f63563659cfedd305974132af650e438d3c58`, `271cab95a4d8b8428f7113f3ef6ec4f6ecc34f40`, `3cf363ea27fb295959d35626732e0c5a7bf8f64e`, `fedd6fbc3aadcfd74f1ba8c69fc77371b30ffc73`, `aac29ab1be60741da3c5181f4474b0307b22c4c1`, `f2332e0d11b6c93787b301a04d4c0c63499451e7`, `b53a7a111a56d0d1902f0e781e4c7a461a0ca049`, `7c48f8ec6d5266b4afce8e8611d12502051f8e23`, `6d0d7c9313f3f98379de95950174c326d1878b4f`, `f570befa8edb44c4926e1328e9313b1a32147200`, `253cce23784a91898c7247ba9efef19084297ba6`, `4dfbf08a6fb80daffae700eefa01f8ac1fb4641a`, `4788ad3d80fa5b945ccba3999d656d1143006687`, `c69251ddd239eb8578f03872427de6df98b64cd3`, `725930f310a41f4fe67d9833bad1d0ce86ca1c2a`, `03cd215f38a0b86fc47e1660533120fb966c12f3`
- `U08-130`: `dceb579b6838d67d732ca0364b1c0571b51317f6`, `c1913bb22a074cc7b9b98c9e68042b40cb449faa`
