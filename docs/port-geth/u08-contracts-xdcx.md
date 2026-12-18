# 7.9 U8：contracts 与 XDCx/lending 服务

> 所属总纲：[docs/port-geth/plan.md](plan.md)（唯一规范源）。本文件仅记录该单元的 commit 清单、工作内容与注意事项；与总纲冲突时以总纲为准。

>
> `.sol` 是历史部署记录，保持原样、不提升 pragma、不用现代 solc 重编译；`.json` ABI/bytecode 与已知差异按 `contracts/README.md` 保留；12 条 `go:generate` 必须可复现；XDCx/lending 不使用空 stub；trie 键编码/订单/lending 处理与 dev-upgrade 一致。

Commits（13）

1. `feat(contracts): port blocksigner wrapper, sources and binding`
   - 工作内容：`contracts/blocksigner/**`（封装、单测、`.sol`/`.json`/生成绑定/`generate.go`）。

2. `feat(contracts): port multisigwallet wrapper and binding`
   - 工作内容：`contracts/multisigwallet/**`。

3. `feat(contracts): port randomize wrapper, sources and binding`
   - 工作内容：`contracts/randomize/**`（含随机数测试与 statedb 辅助测试）。

4. `feat(contracts): port trc21issuer wrappers, bindings and simulation`
   - 工作内容：`contracts/trc21issuer/**` 及测试。

5. `feat(contracts): port validator wrapper, sources and binding`
   - 工作内容：`contracts/validator/**` 及测试。

6. `feat(contracts): port contract fixture, solidity 0.6 samples and README`
   - 工作内容：`contracts/tests/**`、`contracts/solidity_0.6/**`、`contracts/README.md`。

7. `feat(contracts): port shared contract utilities and tests`
   - 工作内容：`contracts/utils.go`、`contracts/utils_test.go`（validator/signer/randomness 读取与系统合约交互）；移植 `4f81f6ebdc`（#3070 sign tx 使用 on-chain nonce 以便替换卡住的 sign tx）与 `8d93eb6e3d`（#2213 导入区块 sign tx 使用 pool nonce）及回归；按 `67b74eb3c2` 将 randomize 交易 gas limit（`txGasRandomize`）设为 1,000,000 并覆盖测试。

8. `feat(contracts/XDCx): port XDCx contract sources, bindings and generation`
   - 工作内容：`contracts/XDCx/contract/**`（`.sol`/`.json`/生成绑定/`generate.go`）并验证 `make generate`。

9. `feat(contracts/XDCx): port XDCx wrappers, simulation and testnet helpers`

- 工作内容：`contracts/XDCx/{*.go,simulation/**,testnet/**}`。

10. `feat(XDCxDAO): port XDCx leveldb database interface`

- 工作内容：`XDCxDAO/{interfaces,leveldb}.go`；`NewBatchDatabase`/`NewBatchDatabaseWithEncode` 返回 `(*BatchDatabase, error)`，空 datadir 使用 `rawdb.NewMemoryDatabase()` 内存库，打开失败向上返回而不是 log 后返回 nil（`c408768b08`）；为 `BatchDatabase` 补齐 geth `ethdb.Database` 生命周期方法（`Stat()` 无参、`SyncKeyValue`、`ReadAncients`、`AncientRange`/`AncientBytes`/`Tail`、`ModifyAncients`/`SyncAncient`/`TruncateHead`/`TruncateTail`、`AncientDatadir` 等，按底层 `ethdb.Database` 委托并保持空/关闭/错误语义），保留旧 `XDCXDAO` 方法兼容并提供 `var _ ethdb.Database = (*BatchDatabase)(nil)` 接口一致性测试。
- 注意事项：DAO 接口/leveldb 行为与 dev-upgrade 一致；空路径内存库与打开错误传播路径必须测试。

11. `feat(XDCx): port order processor, token and XDCx service`

- 工作内容：`XDCx/{order_processor,token,XDCx}.go` 及 `order_processor_test.go`/`token_test.go`/`XDCx_test.go`；移植 XDCx 交易数据库生命周期（`c408768b08`）：`New(stack,cfg)` 返回 `(*XDCX, error)` 并传播打开/跟踪错误，空 datadir 走内存库，注册 `node.Lifecycle`（`Start`/`Stop`）且 `Stop` 幂等关闭交易库；`trackedDatabase` 通过 `stack.TrackDatabase` 关闭并在 `leveldb.ErrClosed` 时幂等返回成功；`node/node.go` 增加 `TrackDatabase(db ethdb.Database) (ethdb.Database, error)`，使用 U8-10 已实现 v1.17.11 `ethdb.Database` 方法集的 `*XDCxDAO.BatchDatabase`（仅 initializing 状态可跟踪，nil/closed/running 返回对应错误；调整 `closeTrackingDB.Close` 从 map 移除的时序并保留上游包装接口/`UnwrapKeyValueStore` 语义）。
- 注意事项：`XDCx` 必须在 eth 注册前注册 lifecycle，使交易库在区块读取者停止后才关闭；`XDCx_test.go`、`node/node_test.go` 覆盖打开失败、空目录、重复 Close、node Close 释放 LOCK。

12. `feat(XDCxlending): port lending order processor and service`

- 工作内容：`XDCxlending/{order_processor,XDCxlending}.go` 及测试。

13. `feat(accounts/abi/bind,ethclient/simulated): port XDC simulated backend helpers`

- 工作内容：`accounts/abi/bind/backends` 的 `NewXDCSimulatedBackend`/`SimulateWalletAddressAndSignFn`、`ethclient/simulated` XDC chainConfig 适配（含 `80c48ec6ff` #2740 非 XDPoS 引擎保护）及测试（保留上游 `NewSimulatedBackend`）；移植 XDCx 生命周期配套：simulated XDC backend 保留拥有交易数据库的临时 `node.Node`，`Backend.Close` 在 `blockchain.Stop` 后关闭 node（并发/重复 Close 幂等并返回首个错误，保留测试 hook），清理 ethclient/gethclient 测试手动 Close/临时目录 workaround，补 `ethclient/simulated/backend_test.go`。
- 注意事项：保留上游 NewSimulatedBackend，XDC helper 仅测试用；本 commit 依赖前面已移植的 `XDCx`/`XDCxlending` 与 `node.TrackDatabase`，交易数据库与 node 生命周期不得在构造返回时提前关闭。
