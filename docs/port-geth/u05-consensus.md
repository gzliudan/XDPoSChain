# 7.6 U5：共识引擎与引擎验证

> 所属总纲：[docs/port-geth/plan.md](plan.md)（唯一规范源）。本文件仅记录该单元的 commit 清单、工作内容与注意事项；与总纲冲突时以总纲为准。

>
> 单元底线约束：保留独立 `engines/engine_v1` 包（不删除/不内联）；V1/V2 pre-EIP-1559 header 拒绝非 nil `BaseFee`；difficulty/uncle/MixDigest/extra 规则、hooked state 语义与 `fullVerify` 路径以 dev-upgrade 为准，xdc-geth-audit bulk-sync 放宽不照搬；utils/reader/API 不依赖 contracts/XDCx，行为与 dev-upgrade 一致。
Commits（15）

1. `feat(consensus/XDPoS): port engine adaptor and EngineV2 injection`
   - 工作内容：`consensus/XDPoS/XDPoS.go` 适配 geth `consensus.Engine`（`Author`/`VerifyHeader(chain,header)`/`VerifyHeaders(chain,headers)`/`VerifyUncles`/`Prepare`/`Finalize(chain,header,state,body)` 无返回/`Seal(chain,block,results,stop)`/`SealHash(header)`/`CalcDifficulty`/`Close() error`）：保留内部 fullVerify 入口供 import/reorg 路径调用（Apothem V1 强制 false 等语义不变），`Finalize` 仅执行状态/header/body 变更，dev-upgrade `Finalize` 返回 `(*Block,error)` 中的错误（`VerifyGaslimit`/`GasUsed>GasLimit`/缺 parent/hook 错误等）前移到 VerifyHeader/块校验或 XDC assemble helper 返回并在 `core/state_processor`/import 的 XDC 分支接回错误，块组装统一由 `core.AssembleBlock` 完成，并提供 `FinalizeAndAssemble` 等价 helper 供 XDC miner/tests 使用及 V1/V2 error 回归；`IsV2Block` 严格 `>` SwitchBlock、`EngineV1`/`EngineV2` 注入与适配测试；保留 XDC 服务注入字段 `GetXDCXService func() utils.TradingService`/`GetLendingService func() utils.LendingService`（`XDPoS.New` 初始化为返回 nil）；因上游 v1.17.11 `consensus/clique` 已移除 `SignerFn` 类型且 `Authorize` 签名改为 `Authorize(signer common.Address)`，在 `consensus/XDPoS/utils` 自定义 `SignerFn func(accounts.Account, []byte) ([]byte, error)` 并替换 `XDPoS.go:372`/`engine_v1/engine.go:54,898`/`engine_v2/engine.go:58,613` 对 `clique.SignerFn` 的引用（`clique.Vote`/`clique.Tally` 仍用上游保留类型）；不移植 dev-upgrade clique 的旧 `Seal` 与 2018 `masternodes` 热修（上游 `clique.Seal` 已 panic，XDC 网络不使用 clique）；按 `553ea86178`（#3211）实现引擎关闭链路：`XDPoS.Close`、engine_v2 timeout/countdown 停止、`common/countdown` 停止支持、`eth/backend.go` 关闭集成及 `consensus/XDPoS/close_test.go`、`engine_v2/engine_close_test.go`、`eth/engine_close_test.go`。
   - 注意事项：保留独立 engine_v1，`IsV2Block` 严格 `>` SwitchBlock；保留上游 `consensus/clique`（旧 `Seal`/masternodes 热修不移植），XDPoS 侧自定 `SignerFn` 类型；`Finalize` 新接口无返回值/无 `FinalizeAndAssemble` 接口成员，不得丢失错误语义或依赖旧签名；`GetXDCXService`/`GetLendingService` 字段由 `eth/backend.go`（U6-11）注入。

2. `feat(consensus/XDPoS): port shared consensus utils and types`
   - 工作内容：`utils/{constants,errors,types,utils}.go` 及测试（`types.go` 含 `TradingService`/`LendingService` 接口，import `XDCx/tradingstate`、`XDCxlending/lendingstate`）。
   - 注意事项：`utils/types.go` 依赖 `XDCx/tradingstate`、`XDCxlending/lendingstate`（U7-1/U7-2 先于 U5 合入）；`utils/reader/API` 不依赖 `contracts/XDCx`，行为与 dev-upgrade 一致。

3. `feat(consensus/XDPoS): port vote/timeout pool utilities`
   - 工作内容：`utils/pool.go`、masternode 排序/池规则与测试。

4. `feat(consensus/XDPoS): port verify chain reader`
   - 工作内容：`verify_chain_reader.go` 与测试；在 `core/headerchain.go` 接入 `XDPoS.NewVerifyHeadersChainReader`（仅当 engine 为 `*XDPoS.XDPoS`）与 `BadHashes` 命中时 `ErrDenylistedHash` 路径，并在 `core/error.go` 增加 XDC 错误变量 `ErrNotXDPoS`/`ErrNotFoundM1`/`ErrStopPreparingBlock`/`ErrDenylistedHash`/`ErrFinalize`。

5. `feat(consensus/XDPoS): port RPC API skeleton and response types`
   - 工作内容：`api.go` 基础方法/响应数据类型与 `api_test.go`。

6. `feat(consensus/XDPoS): port engine_v1 snapshot and utility helpers`
   - 工作内容：`engines/engine_v1/snapshot.go`、`utils.go` 及测试（保留独立 `engine_v1` 包）；覆盖 `IsTIPRandomize` 分支（`utils.go:70`）、`TIP2019` 的 `MergeSignRange` sign-slot 采样、`TIPIncreaseMasternodes`/`MaxMasternodesV2` 的 masternode 集合派生。
   - 注意事项：`TIP2019`/`TIPRandomize`/`TIPIncreaseMasternodes` 各 fork 边界（fork-1/fork/fork+1）必须有测试。

7. `feat(consensus/XDPoS): port engine_v1 header verification and cascading checks`
   - 工作内容：`engines/engine_v1/engine.go` 验证/惩罚/`fullVerify` 语义、pre-EIP-1559 BaseFee 拒绝、`SkipV1Validation`（`:173,:995` 跳过 V1 验证，Localnet 为 true）、`RewardCheckpoint`（`:868`）、`IsTIPIncreaseMasternodes`/`MaxMasternodesV2`（`:835`）及 `verify_header_test.go`/`verify_cascading_test.go`/`penalty_block_test.go`。
   - 注意事项：`SkipV1Validation=true` 必须在引擎验证路径生效且不影响 V2。

8. `feat(consensus/XDPoS): port engine_v2 snapshot and epoch switch`
   - 工作内容：`engines/engine_v2/{snapshot,epochSwitch,testing_utils}.go` 与 snapshot/epoch-switch 测试；覆盖 `V2Config` 调度字段（`MaxMasternodes`/`MaxProtectorNodes`/`MaxObserverNodes`/`SwitchRound`/`CertThreshold`/`MinePeriod`）按 round 的 `V2.Config(round)` 选择与 `ExpTimeoutConfig` 初始化/更新（`engine.go:140,239`）；移植 `3ef63dd2ae` 的 bootstrap snapshot race 修复（`rebuildBootstrapSnapshot`、`snapshot_test.go`、`initial_test.go` 并发回归）；移植 XDC-30（`b091f00cfb`）`GetEpochSwitchInfoBetween` 单块范围语义：`begin.Number == end.Number` 时仅在端点为 epoch switch 时返回该 `EpochSwitchInfo`，否则返回空切片，并保留 `consensus/tests/engine_v2_tests/api_test.go` 边界测试。
   - 注意事项：V2Config 多 schedule 边界（switchRound 前后）必须有测试；单块区间不得因严格 `>` 循环漏报。

9. `feat(consensus/XDPoS): port engine_v2 header verification and difficulty`
   - 工作内容：`engines/engine_v2/{engine,verifyHeader,difficulty,utils}.go`、`IsV2Block`、difficulty/uncle/MixDigest/extra 规则与测试；校验 `ExpTimeoutConfig`/`CertThreshold`/`MinimumSigner` 等 V2Config 参数在各 round 的取值。

10. `feat(consensus/XDPoS): port engine_v2 vote, timeout, forensics, relay and mining`

- 工作内容：`engines/engine_v2/{vote,timeout,forensics,relay,mining}.go` 及测试；含 `bb6eaace60`（#2946 forensics committed-QC 串行化）、`1e856f5e29`（#2937 移除空 forensics hooks 与每 vote goroutine）与 `523d0e1ad6`（#3146 vote/SyncInfo nil guard、chain-start gap number，并同步适配 `eth/bft/bft_handler.go`/`eth/handler_eth.go`）；`engine_v2/engine.go` 的 `verifyQC` 通过后才保存证书 epoch 与回归；移植 XDC-14（`500d110119`，#3159）：`engine_v2/engine.go` 构建时从 rawdb 读取 `XDPoSV2HighestVotedRound`（键缺失按 0；读取失败或值非 8 字节时记录错误，节点继续同步与转发区块但拒绝投票，并计入 `consensus/voted-round-unavailable` 指标）；`sendVote` 在签名前落盘该轮次，写失败时不签名/不入池/不广播并向 fetcher 返回 nil（不阻断区块转发）；落盘成功后推进内存 `highestVotedRound`；`ResetHighestVotedRound` 仅由 `--set-head` 调用（U4-6），自动回滚保留记录；补 `consensus/tests/engine_v2_tests/vote_restart_test.go`、`eth/backend_voted_round_test.go` 回归（重启后同轮/后续轮拒投、不可读与畸形记录拒投、写失败不投票但仍转发、`--set-head` 清除）。

11. `feat(consensus/XDPoS): port V2 gas-limit bounds and seal verification`

- 工作内容：移植 `0aa7ccb81e`、`6abb4f88da`、`25a70e8770`、`ef4453424b`、`7e2a4c757a`：V2 的 `VerifyGaslimit`/`GasUsed<=GasLimit` 校验（verifyHeader/Prepare 及新 Finalize 对应的块校验路径）并跳过 genesis；V2 拒绝 seal verification；在新接口下 import/校验路径返回等价 Engine.Finalize 错误（不依赖旧返回签名）。
- 注意事项：V1 header 仍不做 gas-limit 检查；genesis 特例与错误返回语义按 dev-upgrade；错误路径需在 `Finalize` 无返回的新接口下有明确落点（见 U5-1/U6-9 的 helper/validation 映射）。

12. `fix(consensus/XDPoS): port BFT vote/QC/timeout and header validation hardening`

- 工作内容：移植 `04c3f483b8`、`6fd9a5305a`、`816dce9527`、`fbd205c3d4`、`28b6eb8ced`、`893e8b186b`、`7f671a3083`、`9141e09029`、`5501a1f1e5`、`73f31321b8`、`30fb560e94`：校验 vote signer 属于 masternodes；future blocks 始终校验；缺 validator 丢 peer；QC block 写入前检查、stale highestQC 只告警、TC gap/vote 输入边界、短 extra 防护、无 TC 的 syncInfo 不拒、缺失 epoch switch/penalty block 返回错误；覆盖 active signer 计数（verifyTC 忽略 standby 签名）、TC gap 对应 round epoch/祖先链 TC 校验、UpdateParams/setNewRound/initial 的超时参数与 mine period 下发（无 goroutine 竞态）、checkpoint healing 保留本地 leader、epoch-switch validator 列表诊断/重排合法性、BFT 广播非阻塞/每 peer 发送上限/known-message cache/quit-aware enqueue/退出清理。
- 注意事项：BFT 安全状态/持久化按既有约束；错误路径不得 panic 或静默 nil；不引入 xdc-geth-audit bulk-sync 放宽。

13. `fix(consensus/XDPoS): port verification cache, batch and epoch-switch fixes`

- 工作内容：移植 `c95d258058`、`f9ce1059ba`、`7aa089ecd7`、`f356ffe1ad`、`b49f6cb0f2`、`20ec25c0ca`、`5a26279c1c`、`be36b32b3e`：拆分 v1/v2 fullVerifies、verified-header cache 仅 full verification、VerifyHeaders 顺序/unknown ancestor 修复、停止伪造 batch blocks、getEpochSwitchInfo hash 校验、V2 config 并发/初始化修复。
- 注意事项：不能改变 V1/V2 parity 与 batch 验证语义；数据竞争/并发访问需 `-race` 通过。

14. `test(consensus/XDPoS): add V1/V2 parity, cross-client vectors and scan BFT regressions`

- 工作内容：V1→V2 切换/epoch 金标准、`cross_client_vectors` 等价向量、scan 共识/BFT 安全项 A/B/C 分诊与回归（stored lock/QC 启动恢复及 vote lock 持久化按 B 类不移植，仅保留 XDC-14 最高已投票轮次；`verifyQC` 通过后保存证书 epoch、QC/TC、timeout、forensics、validator order）；移植 `consensus/tests/xdpos_test_utils/candidate_cap.go`（`CandidateCapSlot`/`SetCandidateCap`，供 `consensus/tests/engine_v1_tests`/`engine_v2_tests` 与 `eth/api_backend_candidates_test.go` 导入）。
- 注意事项：V1→V2/epoch 金标准与 scan BFT A 项回归通过，不改变 B/C 项。

15. `feat(consensus): port proposed-block judgment gate`

- 工作内容：`consensus/proposed_block.go` 的 `ShouldHandleProposedBlock`（canonical height / 同 parent 更高 round 的新 propose / body 已存储判定、`SkipNoCanonicalHeader`/`SkipNonCanonical`/`SkipBodyNotStored`/`SkipNilHeader`/`SkipUnjudgeable` 原因与 `consensus/unjudgeable-proposed-block` 指标）及 `proposed_block_test.go`；接入 `engines/engine_v2/engine.go:1008,1045` 的 `processQC`/`sendVote` 前复检与回归测试。`PrepareBlock` 块预计算、`eth/handler.go` 的 `newFetcherProposedBlockHandler` 及 `prepare` 回调依赖 block fetcher/executor，统一后移到 U15-12 实施，本 commit 不引用 `fetcher.NewBlockFetcher`。
- 注意事项：重复 round 的正确性必须保留（timeout 轮同 parent 的新 propose 结果不得误拒）；`CanonicalChain`/`BlockStorer` 组合与 nil 保护按 dev-upgrade 行为测试；本 commit 仅交付 `ShouldHandleProposedBlock` 与引擎内判定，保证 U5 不依赖尚未移植的 block fetcher 或 `ProcessBlockNoValidator`。
