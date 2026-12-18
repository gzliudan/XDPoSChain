# 7.7 U6：节点接入、hooks、BFT 与 miner

> 所属总纲：[docs/port-geth/plan.md](plan.md)（唯一规范源）。本文件仅记录该单元的 commit 清单、工作内容与注意事项；与总纲冲突时以总纲为准。

>
> 单元底线约束：`eth/hooks`/`miner` 直接 import `contracts`，`eth/backend` 直接 import `contracts`/`XDCx`/`XDCxlending`，必须在所有前置单元完成后接线；V2 hooks 必须在 `SetEngineV2` 之后；hook 顺序与 dev-upgrade 等价；xdc-geth-audit 的 `XdcWorker`/`BlockVoteGasCap` 不引入；BFT 队列/广播限流、#3172/#3087 与 committed reorg 行为按 dev-upgrade。
Commits（16）

1. `feat(eth/ethconfig): wire XDPoS engine factory selection`
   - 工作内容：`eth/ethconfig/config.go` 在 post-merge 引擎前选择 `XDPoS.New`，保留上游 beacon/clique/ethash 路径及工厂测试。
   - 注意事项：XDPoS 在 post-merge 引擎前，非 XDC 路径保留。
2. `feat(eth/hooks): port hook framework and engine_v1 hooks`
   - 工作内容：`eth/hooks/engine_v1_hooks.go`（基线无 `eth/hooks/hooks.go`）（奖励/惩罚/parole/checkpoint；含 `TIP2019` 的 `MergeSignRange` sign-slot 采样 `:55`、`IsTIPRandomize` 分支 `:198`、`RewardCheckpoint` `:294`、`util.RewardInflation` `:306`）及测试。
3. `feat(eth/hooks): port engine_v2 hooks, reward checkpoints and penalties`
   - 工作内容：`eth/hooks/engine_v2_hooks.go` 的 V2 奖励、checkpoint、惩罚与测试；覆盖 V2Config 的 `LimitPenaltyEpoch`/`MinimumMinerBlockPerEpoch`/`MinimumSigningTx`、tiered reward（`IsTIPTieredReward` 的 fixed/proportional 分支）、`util.RewardInflation`/`RewardHalving` 接入与 `TIPNoHalvingMNRewardBlock`/`TIPEpochHalvingBlock` 门控；total minted/burned 系统状态记录（`PutPostMinted`/`GetPostMinted`/`IncrementMintedRecordNonce`，`#1026` `e13265a7d7`、`#1769` `1089f0b4fe`）及状态根断言。
   - 注意事项：固定奖励/比例奖励在 Apothem 83600000/84733000 边界必须测试。
4. `feat(eth/hooks): port foundation wallet rotation and XDC-12 hooks`
   - 工作内容：foundation wallet 经 `FoundationWalletAddrAt`/`GetVotersRewards` 轮换、XDC-12 `6e529a3d90` `(signer, signed-block-hash)` 去重与测试。
   - 注意事项：hook 顺序含 V2 hooks 在 SetEngineV2 之后；奖励/惩罚/parole/foundation/XDC-12 与 dev-upgrade 一致。
5. `feat(consensus/XDPoS): port reward calculation logic`
   - 工作内容：`consensus/XDPoS/reward.go` 在当前参照快照不存在（不得列为文件）；奖励计算逻辑随 `eth/hooks/{engine_v1,engine_v2}_hooks.go`、`contracts/utils.go`（`CalculateRewardForSigner`/`CalculateRewardForHolders`）、`consensus/XDPoS/utils` 与 `core/state` 移植，本提交补 reward/standby 回归测试（保留 V1 cache-first signer 路径）。
6. `feat(eth/bft): port BFT handler and message queues`
   - 工作内容：`eth/bft/` handler/队列/BFT 消息接入及测试；含 `eth/bft_queue.go` 的 `bftQueue`/`newBFTQueue`。
7. `feat(eth/bft): port future timeout buffer and relay deduplication`
   - 工作内容：`#3172`（`8d893ead39`）未来超时缓冲、bounded signer/round/scope relay 去重、known-message cache 等与测试。
8. `feat(eth/bft,core): port side-block finality and committed reorg guards`
   - 工作内容：`#3087`（`44e5fa0428`）side block finality 拒绝、committed block reorg guard 及测试。
9. `feat(miner): port XDC worker, ordering and unconfirmed block logic`
   - 工作内容：以 geth `miner/miner.go` API 为主干（`New(eth Backend, config Config, engine consensus.Engine) *Miner` 三参、值传递 `Config`、`Pending() (*types.Block, types.Receipts, *state.StateDB)` 三值、`BuildPayload`、`SetPrioAddresses`/`SetGasCeil`/`SetGasTip`），不整体覆盖上游文件；移植 `miner/{worker,ordering,unconfirmed}*.go` 的出块周期/轮次/V1-V2 挖矿/ordering，块组装走 `core.AssembleBlock`/XDC `FinalizeAndAssemble` 等价路径并保留 `Finalize` 错误语义；XDC 出块路径加 `IsXDC()` 门控：不写 geth 可选 Header 字段（Cancun 的 `BlobGasUsed`/`ExcessBlobGas`/`ParentBeaconRoot`、Prague 的 `RequestsHash`、Amsterdam 的 `SlotNumber`；仅 6 个 XDC Amsterdam 测试配置按 BAL 语义写 `BlockAccessListHash`），取消 XDC 的 EIP-7685 request 收集/empty withdrawals 字段；`CpuAgent`/`RemoteAgent` 仅作为内部 worker 调度适配（不恢复已移除的公开 `Register`/`Unregister`，如不需要则在 U6 变更记录说明）；`miner.Backend` 增加 `GetXDCX()`/`OrderPool()`/`LendingPool()`/`GetXDCXLending()`（`miner/worker.go:720,960` 使用）并同步 `eth/backend.go`、`eth/api_backend.go`、`eth/api_miner.go` 与 catalyst 的 `miner.New`/`Pending`/`PendingBlock` 调用点；移植 `0b47621d05`（#2049 非 XDPoS 引擎避免走 XDPoS-only 路径）；覆盖 `TIP2019` 的 `MergeSignRange` sign-slot 采样（`worker.go:626`）与 `IsDenylist` 的 miner 检查（`worker.go:1133,1288`）。
   - 注意事项：XDC 出块/ordering/unconfirmed 行为一致；保留 v1.17.11 miner 构造与 `Pending` 返回签名，非 XDC 路径与上游调用方不得破坏；`TIP2019`/`IsDenylist` fork 边界及 XDC 可选 Header 字段不写入需测试。
10. `feat(miner): port special transaction injection, gas defaults and pending tip filter`

- 工作内容：特殊交易注入（signing/XDCx/lending match/state root tx）、`DynamicGasLimitBlock`、`pendingMinTipForHeader`/`pendingFilterForHeader`、gas limit/price 默认及测试；接入 `miner/worker.go:1148-1161,1305-1318` 的 `ValidateXDCZApplyTransaction`/`ValidateXDCXApplyTransaction`（`IsXDCZApplyTransaction`/`IsXDCXApplyTransaction` 门控，失败交易跳过并记录，函数本体来自 U10-6）；XDC 网络默认 `GasPrice=1 wei`（非 xdc-geth-audit `1e6 wei`）与 `GasCeil=42,000,000`，由 U16-8 的 `applyXDCDefaults` 按 `IsXDC()` 生效；共享 `miner.DefaultConfig` 保留上游 `60M`/`1e6 wei`，非 XDC 不变；`worker_test.go` 回归。
- 注意事项：special tx 注入、DynamicGasLimitBlock、pendingMinTip/pendingFilter 与默认值一致。

11. `feat(eth): wire backend hooks and XDPoS engine lifecycle`

- 工作内容：`eth/backend.go` 完整接线顺序：`NewBlockChain` → V1 hooks → 分配 V2 channels/共享状态 → 构造 `engine_v2.New` → 设置 V2 commit hook（调用 `blockchain.SetFinalized(header)` 更新 geth `CurrentFinalBlock`，供 filtermaps/debug/txtracker/blobpool 等使用；XDC finalized RPC 仍按 dev-upgrade 通过 `GetLatestCommittedBlockInfo`）→ `SetEngineV2` → V2 hooks → 从 local head `Initial`（缺 gap header 时允许延迟/重试、不致命）；启动/关闭生命周期与集成测试；`eth/backend.go:381-467` 的 `signHook`（`TIP2019` sign-slot 采样、`eth.canSign`、`signerStatus`、`proposedBlockStateReady`、`contracts.CreateTransactionSign`、`ErrSignatureSkipped` 指标）、`appendM2HeaderHook`（`RecoverSigner`→`GetValidator`→本地 M2 `SignHash` 写 `header.Validator`）、`SetSignHook`/`SetAppendM2HeaderHook`/`SetSignerGate` 闭包由本 commit 构造保存于 `Ethereum`/handler 与 `EngineV2.HookSyncing`（不提前创建 blockFetcher；U15-12 构造后绑定）；`proposedBlockStateReady` 使用 geth 原生 `HasBlockAndState`/状态可用性语义（不恢复 executed marker）；`eth/api_backend.go:545,571` 的 `RewardCheckpoint`/`util.RewardInflation` 接线；移植 `ValidateMasternode`/`StartStaking`/`StopStaking` 及 `EthAPIBackend` 委托，实现 `signerChecks`/`signerStatusFor`/`signerGateFor` 的 `(authorised, known)` 三态语义：#3057 要求同步中的节点仍允许 txpool 接收授权候选人的特殊交易，但本节点签名/停泊视为未知并跳过；移植 `eth/signer_gate_test.go` 并补同步态准入、同步态不启用 staking、`signHook`/`appendM2HeaderHook`/`HookSyncing`、commit hook/finalized tip 与缺 gap header 启动延迟回归；向 U15-12 提供 `signerGateFor`；扩展 `eth.New(stack, config, XDCXServ *XDCx.XDCX, lendingServ *XDCxlending.Lending)` 四参签名，`eth.Ethereum` 增加 `XDCX`/`Lending`/`orderPool`/`lendingPool` 字段与 `GetXDCX()`/`OrderPool()`/`GetXDCXLending()`/`LendingPool()` 访问器，在 `chainConfig.XDPoS != nil` 时注入 `c.GetXDCXService`/`c.GetLendingService`（`eth/backend.go:244-249`）；同步全部调用点：`cmd/utils/flags.go` 的 `RegisterEthService`（:1805）、`console/console_test.go`（:113）、`ethclient/ethclient_test.go`（:154）、`ethclient/gethclient/gethclient_test.go`（:100）及 `ethclient/simulated/backend.go`；按 XDC-14 在 `--set-head` 回滚成功后调用 `EngineV2.ResetHighestVotedRound`（见 U4-6），自动回滚路径不调用。
- 注意事项：backend hook 顺序与启动/关闭清理与 dev-upgrade 等价；`eth.New` 四参签名变更须同步所有调用点（`cmd/utils/flags.go`、`console/console_test.go`、`ethclient/ethclient_test.go`、`ethclient/gethclient/gethclient_test.go` 与 `ethclient/simulated/backend.go`），`GetXDCX*`/`OrderPool`/`LendingPool` 访问器由 `XDCx`/`XDCxlending` 注入；本地 signer 状态未知不得被当作“非 signer”改变持久状态；`Initial` 缺 gap header 延迟初始化与 `SetFinalized` 接线须有测试；本提交不提前实现 U15 的 blockFetcher parked 逻辑。

12. `feat(eth): register XDPoS RPC namespace`

- 工作内容：backend 显式注册 `xdposEng.APIs(...)` 与 `XDPoS` 命名空间（`consensus/XDPoS/api.go` 的完整方法/响应结构实现由 U16-1/U16-2 负责，本提交仅针对 U5-5 骨架/测试替身验证注册、大小写和命名空间，不复制 U16 交付物）；dev-upgrade 无 `propose`/`discard` 认证写方法，不注册。
- 注意事项：显式注册 xdposEng.APIs，`XDPoS` 大小写与命名空间正确；不引入 `xdc_*`/XDCx/lending RPC 命名空间或 `propose`/`discard`；本提交不得要求 U16 方法已完成。

13. `feat(eth/util): port XDC reward inflation and halving helpers`

- 工作内容：`eth/util/util.go` 的 `RewardInflation`（`TIPNoHalvingMNRewardBlock` 后不再减半；否则按 `blockPerYear` 的 1/2、1/4 阶梯衰减）与 `RewardHalving`（几何级数、supply 边界、zero supply 返回 0、epochSinceHalving 计算）、`FloatPower` 及单测；接入 hooks（V1/V2）、`eth/api_backend.go:571`、`TIPEpochHalvingBlock` 配置/测试。
- 注意事项：减半/比例奖励的数值必须与 dev-upgrade 逐 wei 一致；`TIPNoHalvingMNRewardBlock`/`TIPEpochHalvingBlock` 边界（nil/未激活/激活）必须覆盖；不得把 xdc-geth-audit 的省略行为带入。

14. `feat(eth/hooks,params,consensus/XDPoS): port reward 2.0, consecutive penalty and checkpoint fixes`

- 工作内容：移植 `c36e4d54c0`、`6bac06b1e7`、`6a38aa00aa`、`4ec4a5390f`、`001bd7ef3b`、`94cfef6c57`、`8afdcb4c36`、`5f9c4b3a25`、`8ca51b6ee4`、`dd07787281`、`3cea40cf9d`：reward 2.0/per-capita fixed/float 计算、consecutive penalty、checkpoint parent-state randomize 校验、历史 epoch snapshot 派生 standby、V1 checkpoint state 解析、Seal 保存 reward 文件/文件名校验/格式、owner=foundation 同地址 reward。
- 注意事项：奖励计算逐 wei 与 dev-upgrade 一致；`LimitPenaltyEpoch`/`MinimumMinerBlockPerEpoch`/`MinimumSigningTx` 与 Apothem 边界必须覆盖；reward 文件路径与 `--store-reward` 行为一致。

15. `feat(params,consensus/XDPoS,eth/hooks): port TIPBaseFeeBurn, TIPValidatorOrder and TIPFoundationWallet forks`

- 工作内容：移植 `0914a79ffe`、`f0e859803c`、`3dcad2de18`、`e5018c86af`：`TIPBaseFeeBurnBlock` 费用燃烧规则与 devnet 1782900 调度、`TIPValidatorOrderBlock` epoch-switch leader 顺序强制、`TIPFoundationWalletBlock` foundation wallet 轮换接入 hooks/验证/RPC。
- 注意事项：fork 字段默认 nil/未调度网络不激活；配置校验与 `CheckBaseFeeBurnConfigDeclaration`/schedule 一致；不得照搬 xdc-geth-audit 占位实现。

16. `fix(eth/bft): port BFT sync queue, syncInfo pool and broadcast hardening`

- 工作内容：移植 `f4b976faa3`、`1294d2f817`、`e4abe6dd52`、`db9c3de1dc`、`bc7e213b96`：同步期间 BFT 消息排队与失败 sync 按 peer backoff、shutdown 非阻塞广播、BFT 广播仅发 xdpos2+ peer、syncInfo pool 与 skip 条件修复。
- 注意事项：与 U5-12/U6-7 的 BFT 队列去重/限流/持久化语义一致；非 XDC 路径不启用 XDPoS BFT 过滤。
