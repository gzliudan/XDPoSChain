# 7.16 U15：txpool、miner/txpool 加固与 fetcher

> 所属总纲：[docs/port-geth/plan.md](plan.md)（唯一规范源）。本文件仅记录该单元的 commit 清单、工作内容与注意事项；与总纲冲突时以总纲为准。

>
> 单元底线约束：Gas2500x 的 floor 清扫/tracker hold-back/miner minTip/豁免范围/RPC 上限/块号语义以 dev-upgrade 提交链为准，禁止照搬 xdc-geth-audit 缺陷实现（`KnownSpecialCall`、`DefaultMaxPrice=500 gwei`、`RPCTxFeeCap=1`、`PriceLimit=1` 等）；special tx 豁免为 `IsSpecialTransaction()` 任意发往 `BlockSignersBinary`/`RandomizeSMCBinary`；special tx 默认与豁免按 dev-upgrade，A/B/C 分诊清晰；所有 XDC floor/tip/tracker/miner/GPO 改动以 `IsXDC()` 门控，非 XDC 保持上游路径（见 §5.4.9）。
>
> Gas2500x 依据提交（dev-upgrade 祖先；行为与测试口径见决策 5.4.2）：
>
> - `68695806b5` (#2532) sweep underpriced on gas tier forks
> - `06582401a2` (#2541) local tracker floor consistency
> - `aad30815a9` (#2684)、`1be8912e53` (#2685) tip ceiling
> - `e8dfa610b9` (#2230) miner pending min tip
> - `d78d79add0` (#1879)、`1dd09427ed` (#1880)、`1a9935625f` (#1878)
> - `c81009c925` (#3060) EVM-routed special tx gas checks

Commits（14）

1. `feat(core/txpool): port special transaction fast lane, far-future nonce queue and validation`
   - 工作内容：`promoteSpecialTx`、特殊交易分类/校验/零价豁免与测试；按 v1.17.11 `core/txpool/subpool.go` 演进 `SubPool`/`LegacyPool` 接口（`FilterType`、`GetRLP`、`GetMetadata`、两值 `Pending(filter) (map[...][]*LazyTransaction, int)`、无 error 的 `SetGasTip` 及 `TxMetadata`），保留 dev-upgrade 既有 `txpool.TxPool` 协调器并扩展 `eth/backend.go` 组合以同时保留非 XDC `blobpool` 与 XDC `legacypool`（不删除上游 blobpool 路径，XDC 配置下按 dev-upgrade 过滤/禁用 blob 交易），补非 XDC blob/legacy 组合与 XDC 过滤回归；移植 `8d66d2dd9b`（#3072）：legacypool 对远超 pending nonce 的 far-future nonce 交易入队而非拒绝（移除 XDC-only `PendingNonce` 10-nonce 窗口校验），`promoteSpecialTx` 仅在发生实际替换时返回 replaced=true 并标记账户 dirty 以使队列后继立即 promote；补 `TestFutureNonceQueued`/`TestOutOfOrderDeliveryPromotesAll` 等回归。
   - 注意事项：far-future nonce 仍受 AccountQueue/GlobalQueue 上限约束。

2. `feat(core/txpool): port TRC21 balance and fee-capacity admission checks`
   - 工作内容：TRC21 余额/费用容量校验、validation 与测试；接入 `core/txpool/legacypool/legacypool.go:650-658` 的 `ValidateXDCZApplyTransaction`（minFee slot）/`ValidateXDCXApplyTransaction`（balance slot、token decimal）校验（`IsXDCZApplyTransaction`/`IsXDCXApplyTransaction` 门控，使用状态副本，函数本体来自 U10-6，补非法 slot/decimal 拒绝用例）；移植 XDC-06（`d29559aec0`，部分）：TRC21 sponsor 的 fee capacity 只支付 gas，交易 value 必须由 sender 自身余额覆盖——txpool admission 校验 sender 余额覆盖 value，legacypool list filter 驱逐发送者余额已低于 value 的赞助交易；补 miner 失败交易后 GasPool 快照/恢复回归（`core/txpool/legacypool/list.go`、`list_test.go`、`legacypool_test.go`、`miner/worker_test.go`）；`core/txpool/validation.go`（stale signing-tx nonce 返回 `ErrNonceTooLow`）与 `core/txpool/validation_mingasprice_test.go` 回归。
   - 注意事项：不得把 issuer fee capacity 误用于交易 value 或把余额不足的赞助交易留在池中反复重试。

3. `feat(core/txpool): port Gas2500x floor and underpriced sweep`
   - 工作内容：`raisedGasPriceFloor`→`sweepUnderpriced`、`TxPool.MinGasPrice()`、next-block floor 与测试。

4. `feat(core/txpool): port local tracker floor hold-back and journal replacement rules`
   - 工作内容：`TxTracker.recheck` below-floor hold-back/`numBelowFloor`、TrackAll replacement、journal rotation/load 与测试；`core/txpool/locals/tx_tracker.go`、`core/txpool/locals/errors.go`、`core/txpool/locals/tx_tracker_test.go`、`core/txpool/locals/errors_test.go`。

5. `feat(core/txpool): port Gas2500x tip ceiling and zero-tip admission`
   - 工作内容：XDC 分支（`IsXDC()`）启用 `defaultMaxTip=50,000 gwei` 与 `PriceLimit=0`（共享 `legacypool.DefaultConfig.PriceLimit` 保留上游 1，非 XDC 不启用该 ceiling；XDC 网络默认由 U16-8 的 `applyXDCDefaults` 写入）、`sanitize` 在 XDC 下必须允许 `PriceLimit=0`（非 XDC 保持上游 `<1` 回落 1 校验）并可在 `sanitize`/`Init`/`SetGasTip` clamp tip ceiling、补 `legacypool.New` 后 PriceLimit 仍为 0 的回归、零 tip/`GasTipCapIntCmp` 语义与测试。

6. `feat(core/txpool,core): port EVM-routed special transaction gas checks`
   - 工作内容：special tx intrinsic/calldata floor 检查（仅 `TIPSigning` sign route 跳过）、空 authorization list set-code 拒绝与测试。

7. `feat(core/txpool): port order pool, journal and tx list`
   - 工作内容：order pool/journal/tx list 与测试（`core/txpool/legacypool/{order_pool,order_tx_journal,order_tx_list,journal_shared}.go`，含 `core/events.go` 的 `OrderTxPreEvent`）。

8. `feat(core/txpool): port lending pool, journal and tx list`
   - 工作内容：lending pool/journal/tx list 与测试（含 `core/events.go` 的 `LendingTxPreEvent`）。

9. `feat(core/txpool,eth): port pooled metadata and version-family transaction broadcasts`
   - 工作内容：`XDC172` pooled 公告元数据、Order/Lending 扩展广播、legacy packet 兼容与测试。

10. `fix(core/txpool): port admission, queue and event hardening`

- 工作内容：移植 `5ac7291d97`、`bd355d7b3f`、`e6a6a56714`、`d8284d18cb`、`664c35ec38`、`0e2568efdc`、`b9b97f6b3e`、`c254b08443`、`43b005c479`：future-queue overflow 准入拒绝、uint256 overflow panic 修复、overflow tx value 拒绝、unreserve 幂等、resubmit 已知 local tx、Osaka gas-cap discard pool head 判定、special tx event 锁外投递、pending special tx 限制修复。
- 注意事项：与 Gas2500x/special tx 默认与豁免一致，不破坏 pool reset/known tx 生命周期。

11. `fix(miner,eth/fetcher): port parked signatures, future-block and miner liveness fixes`

- 工作内容：移植 `4001230017`、`6a45531a15`、`81c64bdc8b`、`36d14ba3fd`、`0a50eb3e45`、`1b89654663`、`8556473e69`、`70a3e886cc`：parked signatures bound/gate/keep、future-timestamped block 等待有界、miner timer handshake deadlock、timeout 后同 parent re-propose/timeout round re-proposal、round channel/等待与 mine period reset 时间修复；核对新 head state 在 `pool.mu` 前打开及 pool reset/txFeed 顺序（scan 检查面回归）。
- 注意事项：与 U6-11/U15-12 的 signer gate/parked 测试衔接；若验收要求完全复现超时重提则按必须门禁。

12. `feat(eth/fetcher,core,eth): port block fetcher, PrepareBlock precomputation and parking`

- 工作内容：`eth/fetcher/block_fetcher.go` 全量基础移植（geth 已删除该文件）：`NewBlockFetcher`、header/body 下载与验证、广播、peer drop、announce/reservation/backoff/timeout、`Notify`/`Enqueue`/`Start`/`Stop` 及测试；接入 `eth/handler.go:276` 构造、`eth/handler_eth.go:150,160` `Notify`/`Enqueue`、`eth/sync.go:175` 启停；移植 dev-upgrade 的 `PrepareBlock` 块预计算机制：`core/blockchain.go` 的 `PrepareBlock`/`getResultBlock`（`publishResult` 仅 `PrepareBlock` 传 true，避免插入路径把结果交给第二次插入）、`resultProcess`/`calculatingBlock`/`downloadingBlock`（`downloadingBlockLimit = 2*prunedAncestorsImportChunk`）、`eth/handler.go` 的 `prepare` 回调（snapSync 门控）与 `newFetcherProposedBlockHandler`（snapSync/已执行状态门控与 nil 保护，`:315` 起），以及 #3117（`b352089e6a`）的缓存退休语义：`CalculatedBlock.done` 标记、按指针身份的 `common/lru.RemoveIf`（`common/lru` 上游无此方法须随移植补入）、成功结果在退休前发布；补 `core/blockchain_getresultblock_head_event_test.go`、`core/blockchain_knownblock_fastpath_test.go`、`core/blockchain_downloadingblock_test.go` 回归（覆盖计算失败块的 re-proposal 不被静默跳过、并发计算新条目不被旧计算删除、结果发布握手）；补移植同族修复：`a825fa27e2`（#2701，`CalculatedBlock.stop` 改为 `atomic.Bool` 与停止轮询回归）、`5679508532`（#2574，准备块缓存按 `HashNoValidator()` 取键、插入复用结果时按块重新盖章）与 `1d7ebe2047`（#2782，`core/chain_makers.go` 的 `GenerateChain` 检查 `Engine.Finalize` 返回错误，补 `chain_makers_test.go`）；停泊/announce/reservation/backoff 与 parked 测试，接线 U6-11 的 `signerGateFor`/`canSign`/`SetSignHook`/`SetAppendM2HeaderHook` 到 parked 门控与下载区块签收路径，确保下载同步中本地 signer 状态未知时不构建 parked 条目、不同步后首次 checkpoint 恢复；补同步态不 parking、非授权/无 etherbase 不 parking、稳态授权 signer 正常 parking 测试。
- 注意事项：parking 门控不得反向影响同步中 txpool 对候选特殊交易的准入；`PrepareBlock` 是 dev-upgrade 独有机制（上游 v1.17.11 无 `PrepareBlock`/`resultProcess`/`calculatingBlock`/`block_fetcher` 且 `common/lru` 无 `RemoveIf`），须按 #3117 语义实现而非退化缓存；`fetcher` 的 `prepare` 回调与 `newFetcherProposedBlockHandler` 两道门控都须保留。

13. `feat(eth/fetcher): port XDC block completion and announce cap behavior`

- 工作内容：completing/announce cap/announce suite 相关逻辑与回归测试；显式覆盖 XDC-32（`23fe712995`）：每 peer 的 announce slot/counter 只释放一次（不在 fetch 过期/已知 header/forgetHash 中重复扣减），未排队区块的 completing body 请求在 `fetchTimeout` 后过期清理、已入队区块保留给 import，并补 `eth/fetcher/block_fetcher_announce_cap_test.go`、`block_fetcher_completing_test.go`；eth/fetcher XDC 跳过 refused-batch sleep 适配方。
- 注意事项：announce 计数不得因过期路径变成负数或错误释放 origin。

14. `fix(core/txpool,miner,core): apply dev-upgrade txpool audit and scan triage hardening`

- 工作内容：special tx slot cap/signer、非零成本 sign tx、stale nonce、self-sealed/未来/畸形 sign tx、`0x91/0x94` 路由/nonce、5151 receiver disable、fee owner、TRC21 scoped reset、pool reset 顺序/锁、denylist 等 A/B/C 项与测试；显式覆盖 XDC-31（`89203006a7`）：`runReorg` 仅公告仍在 `pool.all` 中的交易（truncatePending/Osaka cap discard/gas sweep 等移除的交易不得公告，避免 peer 记 hash 后不再转发重提）；显式覆盖 XDC-36（`3bc138b020`）：`reset` 返回是否移动到请求 head，缺失/不可开 state 等 aborted reset 时跳过 head post-processing 与 queued event pruning，但仍按池实际停留的 head/state 完成 promote；保留/移植 `legacypool_test.go` 相关回归（含 replacement 公告保留）；special tx 在 price heap 之前提交、按新块 senders 限定 demote/promote、过期 signing-tx 替换不降低 pending nonce、miner denylist 与 state_processor 对齐、special tx 提取顺序与 local tracker 保底。
- 注意事项：池事件清理必须与 reset 实际是否移动 head 一致。
