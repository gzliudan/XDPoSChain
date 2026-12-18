# 7.12 U11：状态库（triedb/pathdb、全历史与旧库拒绝）

> 所属总纲：[docs/port-geth/plan.md](plan.md)（唯一规范源）。本文件仅记录该单元的 commit 清单、工作内容与注意事项；与总纲冲突时以总纲为准。

>
> 单元底线约束：全历史配置项（`StateHistory=0`/`TrienodeHistory=0`/`TransactionHistory=0`/`LogHistory=0`/`LogNoHistory=true`；`TxLookupLimit` 为 deprecated 派生字段、`HistoryMode` 上游默认已 KeepAll，均不单独覆盖）仅对 XDC 网络生效；新分支 `core.BlockChainVersion` 提升为 10，旧 DB version 7/9 明确拒绝仅对 XDC 网络生效（非 XDC 保留上游低版本自动升级）、不就地迁移；pathdb+snapshot 为新状态栈；XDCx/lending 映射正确。
Commits（6）

1. `feat(core,eth): wire pathdb/snapshot state store`
   - 工作内容：接入 v1.17.11 `triedb/pathdb` + `core/state` + snapshot，处理 XDC 状态库打开/关闭路径与测试；按决策 5.3.3 不引入 dev-upgrade `executed marker`（不新增 `HasExecutedBlock`/marker rawdb key 及 archive 淘汰逻辑），known/已执行判断沿用 geth 原生 `HasBlockAndState` 与 snap/pivot/known-block/重组重执行路径。
   - 注意事项：补 snap sync 收据链、pruned ancestor 重执行与 sidechain 重导入回归。
2. `feat(core,eth): configure XDC full-history defaults and full sync`
   - 工作内容：`StateHistory=0`、`TrienodeHistory=0`（上游 `StateHistory` 默认 90,000、`TrienodeHistory` 默认 -1=禁用，须在 XDC 配置显式置 0；非 XDC 保持上游默认）、`TransactionHistory=0`、`LogHistory=0`、`LogNoHistory=true`（XDC 日志索引 opt-in，默认走 unindexed scan）、默认 full sync，仅 XDC 网络生效与测试；`TxLookupLimit` 为 deprecated 占位、由 `TransactionHistory` 派生（0=整链，不单独配置）；`HistoryMode` 上游默认已 KeepAll（不构成 XDC 差异）；`core/history/historymode.go` 为 XDC 内置网络（主网/Apothem/devnet/Localnet）定义 XDC 自己的具名裁剪点（模式名、裁剪块号/哈希按 XDC 自身分叉/epoch 固定，不得使用 ETH 主网/Sepolia/Hoodi 数值；`HistoryPolicy.Resolve`/`--history.chain` 对 XDC genesis hash 可解析并执行 `prune-history`，测试覆盖）；并断言非 XDC 配置不改变上游默认。
3. `feat(core/rawdb,eth): reject legacy XDC datadir versions`
   - 工作内容：把新分支 `core.BlockChainVersion` 提升为 10（避免与上游 v1.17.11 及 xdc-geth-audit 的 9 同号）；在启动版本检查处按 XDC 网络（XDC chain config / XDC 创世哈希判定，如 `XDCMainnetChainConfig`/`TestnetChainConfig`/`DevnetChainConfig` 或 `XDCMainnetGenesisHash` 等）门控：XDC 网络显式拒绝 DB version 7（dev-upgrade）与 9（xdc-geth-audit），并把上游"低版本自动升级写入"改为拒绝/报错并给出迁移/重新同步提示；非 XDC 配置保留上游 `eth/backend.go` 低版本自动升级写入逻辑。补 XDC 拒绝（v7/v9）与非 XDC 自动升级（v9→10）启动测试及版本门禁测试。
   - 注意事项：版本拒绝/迁移提示仅对 XDC 网络生效，非 XDC 路径行为与上游 v1.17.11 一致。
4. `feat(core): map XDCx/lending storage to pathdb/trie`
   - 工作内容：验证并收口 U7-1/U7-2 已交付的 XDCx/lending trie 兼容适配，将其持久化层落地到 geth `triedb/pathdb`；补 `trie/preimages.go`（dev-upgrade 来源）与 `Preimage`/`InsertPreimage` 在新 `triedb` 下的持久化、flush 错误传播（`writeBlockWithState` 记录 trie/trading/lending flush 错误）与历史读取测试；`core/state` 的 origin 变更集改用上游 `triedb.StateSet`（不移植 `trie/triestate`），XDCx/lending trie 提交经 `triedb.Update(..., nil)`/等价适配（不保留旧 `UpdateDb`/`triestate` 依赖），本 commit 不首次引入订单簿/借贷簿扩展迭代 API。
5. `test(core): add XDC state-root and history replay vectors`
   - 工作内容：XDC 状态根、全历史回放与 XDCx/lending trie 根向量测试。
   - 注意事项：向量来自 dev-upgrade 固定区块/根。
6. `fix(core,core/rawdb): port startup canonical cleanup and state-memory hardening`
   - 工作内容：移植 `73c4f71753`、`ac2f09f169`：启动时清理 head 以上 canonical mappings（XDC-21/27/28）与状态 trie 内存保持调整；按决策 5.3.3 不移植 executed marker；`e125d839d5` 的 imported batch 判定在新栈以完整状态/重执行语义实现（不得仅按 body/可解析 root 判定；`HasBlockAndState` 必须确认状态完整性/已执行等价性，必要时重执行或返回未执行），不依赖 `HasExecutedBlock`；补空 root/共享 root/仅 body/已执行后重同步回归，若新栈无法等价表达则记录受限行为并另行报批；移植 `421743b190`（#2604）`core/rawdb.DeleteDanglingHashes` 在 `batch.Write` 前返回迭代器错误（补 `TestDeleteDanglingHashesIteratorError`/`TestDeleteDanglingHashesCleanWalk`）与 `df7a47c08d`（#3221，Refs #3123）`common/range.go` 端点溢出检查、`SetLast` 上界拒绝及 `core/rawdb/table.go`/`ethdb` 无界 `DeleteRange` 表命名空间上界 `tableUpperBound` 与 batch replay 边界；按 §5.3.6 在 XDC 配置恢复 total difficulty：`core/blockchain.go` 的 `GetTd`/`GetTdByHash`、`writeBlockWithState`/side-chain/known-block 写入与 `forkChoiceBeatsHead` 使用持久化 TD；`NewBlockChain` 仅 XDC 启动后台 `xdcTDBackfill`（O(1) 内存、批写、progress 可恢复、canonical gap 10ms→1min 指数退避、停止可中断、reorg 重走；anchor TD 缺失时回退重新 seed genesis 或等待重试，禁止 nil panic，r19/work #2394 #2351），非 XDC 保持上游无 TD 行为。
   - 注意事项：清理不得破坏合法 head/rollback 数据；执行状态判断不改用旧 marker；旧库 v7/v9 仍拒绝；XDC TD backfill 不得阻塞启动且必须可中断/恢复，非 XDC 不写 TD/不启动 backfill。
