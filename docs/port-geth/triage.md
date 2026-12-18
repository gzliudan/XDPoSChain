# 7.1 xdc-geth-audit 提交分诊与落点登记

> 所属总纲：[docs/port-geth/plan.md](plan.md)（唯一规范源）。本文件为提交分诊数据台账，仅登记 A/B/C/M 判定与落点；判定口径见下方说明，与总纲冲突时以总纲决策为准。


- 输入：`xdc-geth-audit` 当前 `main` = `58dd0603a`；历史分诊基线 `5bf928f14`（378 个非 geth 提交）+ r16–r20 增量 6 个（`57b53ccee`/`a3a4adf7e`/`991b4716c`/`6380cdb65`/`6480bc9a8`/`58dd0603a`），合计 384 个非 geth 提交。按最新原则（§3）重新分诊后的表内计数：**A/U# 154 · B 不移植 124 · C 单列报批 58 · M 非实施 48**（`6480bc9a8` 行另含候选 C-065；A/U# 含其 U2-5/U11-6/U12-6/U16-8 部分）。表内 `du` 指 `dev-upgrade`，`xga` 指 `xdc-geth-audit`。
- 判定口径（按最新原则）：`U#` 为 A 类（XDC 独有行为或 XDC 必需的新栈/geth 接口适配，代码按 geth、语义按 dev-upgrade，不照搬 xga 实现）；`B` 为不移植（xga 专有机制，或非 XDC 的 xga 通用行为改动；geth 通用行为保持上游）；`C` 为 XDC 相关加固且 dev-upgrade 可能有同缺陷，单列报批；`M` 为非实施（元数据/uplift/merge，或 geth 上游已含/应保持的通用实现与测试）。分诊与落点随 U1/U7/U8/U12/U16 评审记录归档。
- 本次按新原则调整（相对旧表）：① 改按 geth 上游对齐 / 不移植：`59ca7901d`/`db4d7934d`→M；`a1bf13195`/`698fdd910`/`f3b5679d8`/`1d21b439f`/`5280c04cd`/`7324162d7`/`fab7ead53`/`1a8b3ef95`→B。② 归入 XDC 适配 U#：`928ec1057`→U11-6；`f9a17739d`/`2bfb4e071`/`0eb008890`/`cdfd31989`/`f8be78007`/`fc0015d08`/`e91162e24`/`1c437ee02`/`dd23befca`/`fab69d04a`→U12-7；`60f2a1872`/`8876e8c54`/`b5cd88858`→U12/U13；`7c714e129`/`24dd8ffcd`/`439c21439`/`2c7f58d40`/`781bb043b`/`e43b0aa94`/`c2cf53e50`/`5d31c7666`/`82edabec6`→U12；`b5418e61d`→U16-10；`9384370a1`/`633e6df0a`→U6-14/U16-2；`ea523d947`/`0d2a6fb08`/`27398e6e6`/`2adc47bba`→U16-2；`1e73ee008`/`0049213c8`/`513c1bcac`→U16-3；`5657cfd39`→U16-7。
- C 类既有 64 条明细见 `docs/plans/geth-v11711-c-commits-report-20261217-155712.md`；本次重新分诊移出 6 条（`698fdd910` C-005→B、`b5418e61d` C-017→U16-10、`1d21b439f` C-021→B、`5280c04cd` C-022→B、`7324162d7` C-024→B、`f3b5679d8` C-044→B），表内保留 58 条 C（编号沿用原 C-xxx，报批前按本表重出清单），另新增候选 C-065（r19 devnet V2 短分支高 QC round 选头规则）待单列报批；未批准前均不进入实施清单，拒绝项改记 B 不移植。参考 `xdc-geth-audit/{AUDIT.md,REMEDIATION.md}`。

| 日期 | 提交 | 判定 | 落点 / 依据 |
| ---------- | ----------- | ---------------------- | ----------------------------------------------------------------------------------------------------- |
| 2026-07-27 | `47a07c6d6` | B | xga 仓库 CI 清理，不移植；工程 workflows 以 du 自有版本为源适配（U1） |
|  | `8d88c9f15` | B | xga 仓库 CI 清理，不移植；工程 workflows 以 du 自有版本为源适配（U1） |
|  | `991c3c7f1` | B | xga 仓库 CI 清理，不移植；工程 workflows 以 du 自有版本为源适配（U1） |
| 2026-07-28 | `02ae4294b` | U2/U3 | du 已有等价区块类型/header/参数 |
|  | `099cc9575` | U6/U16 | du 已有等价 miner/node/CLI |
|  | `16073720e` | U4/U8 | du 已有等价 genesis/XDCx stub |
|  | `1822042df` | U6/U16 | du 已有等价 miner/node/CLI |
|  | `1ab015a88` | U5 | du 已有对应引擎测试 |
|  | `25e5a9b8b` | U4/U8 | du 已有等价 genesis/XDCx stub |
|  | `2fa0e1844` | U8 | du 已有等价合约绑定 |
|  | `2fe997409` | U8/U10 | du 已有等价 XDCx/lending 服务与集成测试 |
|  | `32c27083c` | U5 | du 已有等价 XDPoS V1/V2 引擎实现 |
|  | `3a85819ef` | M | 非实施 |
|  | `3dbe224d5` | U8 | du 已有等价系统合约封装 |
|  | `476ddaecf` | U6/U16 | du 已有等价 miner/node/CLI |
|  | `48d524014` | U8/U10 | du 已有等价 XDCx/lending 服务与集成测试 |
|  | `4cc6d77d2` | U4/U8 | du 已有等价 genesis/XDCx stub |
|  | `51fcc5f91` | U4/U10 | du 已有等价核心集成 |
|  | `52ba8de17` | M | 非实施 |
|  | `592bf2da4` | U5 | du 已有等价 XDPoS V1/V2 引擎实现 |
|  | `60f2a1872` | U12/U13 | XDC 独有同步/legacy 协议行为由 U12/U13 按 dev-upgrade 实现；不移植 xga 自有 syncer 实现 |
|  | `66d9c2420` | U5 | du 已有等价 XDPoS V1/V2 引擎实现 |
|  | `696526d61` | U8 | du 已有等价合约绑定 |
|  | `6cfba6933` | U8/U10 | du 已有等价 XDCx/lending 服务与集成测试 |
|  | `7104488b0` | U8 | du 已有等价系统合约封装 |
|  | `726750336` | M | 非实施 |
|  | `7417f7427` | M | 非实施 |
|  | `8876e8c54` | U12/U13 | XDC 独有同步/legacy 协议行为由 U12/U13 按 dev-upgrade 实现；不移植 xga 自有 syncer 实现 |
|  | `9d47e2ed6` | M | 非实施 |
|  | `a6fa36881` | M | 非实施 |
|  | `aedce7298` | U2/U3 | du 已有等价区块类型/header/参数 |
|  | `b5cd88858` | U12/U13 | XDC 独有同步/legacy 协议行为由 U12/U13 按 dev-upgrade 实现；不移植 xga 自有 syncer 实现 |
|  | `c19abc923` | U5 | du 已有对应引擎测试 |
|  | `d38fe384a` | U4/U10 | du 已有等价核心集成 |
|  | `d80da3786` | U8 | du 已有等价合约绑定 |
|  | `e6f2700eb` | U8 | du 已有等价系统合约封装 |
|  | `ebe5778b9` | U5 | du 已有对应引擎测试 |
|  | `f452568c6` | U2/U3 | du 已有等价区块类型/header/参数 |
|  | `f7818de69` | M | 非实施 |
|  | `fb80395b7` | U4/U10 | du 已有等价核心集成 |
| 2026-09-09 | `45e2b6ee2` | M | 非实施 |
|  | `8de98326a` | 各对应 U# | du 已有等价升级适配 |
|  | `9027e5004` | M | 非实施 |
|  | `cbf13a769` | 各对应 U# | du 已有等价升级适配 |
| 2026-10-13 | `9a4c3183a` | U15-1/U15-2 | dev 已有 canonical admission/miner 语义 |
| 2026-10-14 | `6342ea5e9` | 各对应 U# | du 已有等价升级适配 |
|  | `db6595813` | 各对应 U# | du 已有等价升级适配 |
|  | `f4bad1e8a` | M | 非实施 |
| 2026-10-15 | `08d4ec587` | U5-7/U6-2/U6-3 | canonical 行为 |
|  | `0a831773d` | U10-4 | dev 已有 ApplyEmptyTransaction 路径 |
|  | `1e73ee008` | U16-3 | XDC V2/V1 validator/signer 列表 RPC 语义按 dev-upgrade（U16-3）；不移植 xga api_xdc 实现 |
|  | `27fe11ef7` | B | xga no-state/bulk-sync 路径，dev 无此放宽 |
|  | `2936ef8ee` | U6-9/U10 | du 已有 denylist 处理 |
|  | `312752499` | U5 | du 已有 RecoverUniqueSigners/hasLowS 的按地址去重与 low-S 校验 |
|  | `322af2f93` | B | v1.17.10-xdc.22 专有；dev 无 BlockAccessListHash |
|  | `424c6285a` | U6/U10 | du 已有 committed-block reorg guard |
|  | `42f2db823` | M | 非实施 |
|  | `4a38cf842` | U16-2 | canonical epoch 约定 |
|  | `5658b3984` | B | xga bulk-sync 放宽路径，dev 无对应 |
|  | `5943fad6f` | B | xga bulk-sync 放宽路径，dev 无对应 |
|  | `59ca7901d` | M | geth 上游已仅按 --ethstats 注册且无内置 secret，保持 geth 通用行为，不移植 xga 自动注册/清理（U16-8 仅回归核对） |
|  | `5fbbf8d38` | U5-7/U6-2/U6-3 | canonical 行为 |
|  | `61847faeb` | B | xga eth/bft/handler 自有发送路径，dev 无对应 |
|  | `67f0fdc1e` | M | 非实施 |
|  | `696d6315a` | B | xga 专有 forensics 分析处理器；du forensics 分析路径已禁用 |
|  | `69edf1238` | C | 单列报批 C-001；dev-upgrade `500d110119`（#3159）已持久化最高已投票轮次（U5-10/U9-2），本条剩余范围（BFT 本地安全状态/lock 持久化）须在报批前重核后再列，挂 U5 |
|  | `7088fdb47` | U6 | du eth/hooks 已有从 0x90 state 重算 checkpoint validator 逻辑 |
|  | `7194b901f` | U5 | du 已有 canonical CheckpointCh/UpdateParams 超时参数更新 |
|  | `71a502fa5` | U5-7 | canonical 行为 |
|  | `736c67919` | C | 单列报批 C-002；dev-upgrade `500d110119`（#3159）已含以已投票轮次约束重复投票的路径（U5-10），本条剩余范围须在报批前重核后再列，挂 U5 |
|  | `7b4c8aa89` | U6-15/U2-1 | dev TIPValidatorOrderBlock 已有正确配置语义 |
|  | `81050a7e2` | U6 | du 已有 canonical post-upgrade penalty comeback 路径 |
|  | `9384370a1` | U6-14/U16-2 | XDC reward 文件存储/RPC 数据返回按 dev-upgrade（U6-14/U16-2）；不移植 xga 实现 |
|  | `9a1c11225` | U5 | du 已有 canonical 按 signer 去重的 pool 行为 |
|  | `9e43c84ae` | U10-8/U12-7 | du 已有不 canonize/校验路径 |
|  | `ab1b7b90c` | U5 | du 已有 canonical V1 double validation 校验 |
|  | `b7d201b26` | B | xga sync_xdc 路径，dev 无对应 |
|  | `bdd0fdc0a` | U15 | du 已有 canonical special tx 排序语义 |
|  | `c2541e1cc` | B | xga bulk-sync 放宽路径，dev 无对应 |
|  | `c5e7c37de` | M | 非实施 |
|  | `cd3cd000c` | U15-1/U15-2 | dev 已有 canonical admission/miner 语义 |
|  | `d7bc331f0` | B | xga bulk-sync 路径，dev 无对应 |
|  | `e68ce155c` | B | auto-checkpoint-pivot 属 xga 同步机制，不移植 |
|  | `eb4caa2b1` | U5 | du 已有 canonical TC 签名者集合/epoch 校验 |
|  | `fbdd70fd0` | U15 | du 已有 canonical miner 侧 signing tx 边界检查 |
|  | `fbed27649` | U15 | du 已有 canonical 自打包区块只签名一次行为 |
| 2026-10-19 | `920dcac30` | M | 非实施 |
| 2026-10-20 | `0a5f6bddf` | M | 非实施 |
|  | `53613a7e0` | M | 非实施 |
| 2026-10-22 | `03650a9ac` | U10 | du 已含 XDC-26 |
|  | `0761f4800` | C | 单列报批 C-003；若批准：新增独立，挂 U10 |
|  | `2c8ac2b3e` | M | 非实施 |
|  | `46cc36757` | U15 | du 已含 XDC-15 |
|  | `4bf670468` | M | 非实施 |
|  | `53be39b1e` | U15 | du 已含 XDC-36 |
|  | `5caa4f0d4` | B | eth/handler_xdc.go 为 xga 专有广播实现，du 无对应 |
|  | `61591fb24` | C | 单列报批 C-004；若批准：新增独立，挂 U10 |
|  | `62cdaf957` | U5 | du 已含 XDC-07 按 signer 限制 BFT pool 条目 |
|  | `698fdd910` | B | p2p/discover 通用 bootnode re-seed 改动，非 XDC 独有且 geth 未含；按 geth 通用行为对齐，不移植 |
|  | `84cf44b40` | U15 | du 已含 XDC-31 |
|  | `87a97c84d` | U5/U16 | du 已含 XDC-30 |
|  | `a2dd99f5c` | C | 单列报批 C-006；若批准：新增独立，挂 U5 |
|  | `abc445c35` | B | XDC-16 legacy NodeData fast sync 不保留（5.5.6） |
|  | `b86bdf45c` | U13 | du ENR/EIP-868 测试等价适配 |
|  | `c4614d3f0` | U12 | du 已含 XDC-35 |
| 2026-10-23 | `00c5bc51e` | B | XDPOS2 协议；dev 无对应（§5.5.12） |
|  | `04b465a97` | B | xga 清理未使用的 default penalty hook 函数，du 无对应清理需求 |
|  | `06682e257` | B | 新增 SigningTxBoundBlock 共识 fork 与新规则，du 无该 fork |
|  | `0b08f0a0c` | B | privacy/环签名 precompile 已从 du 移除 |
|  | `16075b94d` | B | eth/sync_xdc.go 为 xga 专有同步路径，du 无对应 |
|  | `1e184824c` | B | privacy/环签名 precompile 已从 du 移除 |
|  | `20869c5fb` | C | 单列报批 C-007；若批准：新增独立，挂 U5 |
|  | `27398e6e6` | U16-2 | XDC networkInformation 的 chainId/响应字段按 dev-upgrade（U16-2） |
|  | `2e928aa3c` | B | xga snap/sync 清理，不照搬 |
|  | `380b31362` | C | 单列报批 C-008；若批准：新增独立，挂 U5 |
|  | `3fdd7fa2d` | B | privacy/环签名 precompile 已从 du 移除 |
|  | `433b43bf4` | B | privacy/环签名 precompile 已从 du 移除 |
|  | `4aca0fe79` | B | privacy/环签名 precompile 已从 du 移除 |
|  | `5d4c25f4c` | C | 单列报批 C-009；若批准：新增独立，挂 U5 |
|  | `5e558f2ff` | C | 单列报批 C-010；若批准：新增独立，挂 U5 |
|  | `6069f19c4` | B | xga 删除 engine_v1 的重构；du 保留 engine_v1/engine_v2（决策 5.4.1） |
|  | `615127b3d` | M | 非实施 |
|  | `626cf89a5` | U5 | du 已有 canonical 使用 pre-tx state 计算 V1 reward |
|  | `6304ec35e` | C | 单列报批 C-011；若批准：新增独立，挂 U15 |
|  | `652fc37f7` | U6 | du 已有 canonical 缺 parent header 返回错误行为 |
|  | `653b3076f` | B | required-block challenge/XDPOS2 属 xga 专有（§5.5.12） |
|  | `69532baf0` | C | 单列报批 C-012；若批准：新增独立，挂 U11 |
|  | `6cef6a2b0` | B | xga 专有文件清理，dev 无对应 |
|  | `6f4050685` | C | 单列报批 C-013；若批准：新增独立，挂 U6 |
|  | `7c714e129` | U12 | XDC gap snapshot/sync 行为由 U12 按 dev-upgrade 与新栈 snap 实现；不移植 xga sync_xdc 实现 |
|  | `856ed6d30` | B | xga 新增 CertiK rule block 占位，dev 无对应 fork |
|  | `87a6715b5` | C | 单列报批 C-014；若批准：新增独立，挂 U12 |
|  | `88384097c` | C | 单列报批 C-015；若批准：新增独立，挂 U5 |
|  | `8b2d44e7e` | C | 单列报批 C-016；若批准：新增独立，挂 U5 |
|  | `8eae3c321` | B | forensics ancestor-qc walk 属 xga 专有分析路径，du 未启用 |
|  | `8ebc2c487` | B | ProcessForensics 属 xga 专有分析路径，du 未启用 |
|  | `928f94ff3` | U11 | du 已含 XDC-21/27/28 启动清理 |
|  | `99a2237e9` | B | xga 未接线 health/event API，dev 无对应 |
|  | `99e5a5edd` | B | xga bulk-sync 路径，dev 无对应 |
|  | `9cc49eb82` | B | xga sync_xdc 路径，dev 无对应 |
|  | `9f2ee11d3` | M | 非实施 |
|  | `a07044690` | B | xga 新增 CertiK rule block 占位，dev 无对应 fork |
|  | `a1bf13195` | B | xga 自有 ethstats NodeSyncInfo 网关扩展，非 XDC 独有；保持 geth 上游 ethstats，不移植 |
|  | `a5d34bc9d` | B | eth/sync_xdc.go rollback window 为 xga 专有实现 |
|  | `b5418e61d` | U16-10 | XDC miner key 解锁失败启动报错（dev-upgrade 行为），在 cmd/XDC 启动路径按 geth CLI 结构实现并回归 |
|  | `c064ee73c` | B | xga bulk-sync 宽松容错路径，dev 无对应 |
|  | `c47ebb0dc` | B | privacy/环签名 precompile 已从 du 移除 |
|  | `c52cf1c50` | B | xga xdcsyncer 路径，dev 无对应 |
|  | `cf0dbb99f` | M | 非实施 |
|  | `d3261741d` | U16 | du 已有 canonical 按 masternode 计算 ROI 行为 |
|  | `d3ca548f5` | B | eth/handler_xdc.go minted block 广播为 xga 专有实现 |
|  | `d5340e2e0` | B | xga 专有认证写方法 XDPoS_propose/discard；dev 无该 RPC |
|  | `e26a9f0c3` | C | 单列报批 C-018；若批准：新增独立，挂 U5 |
|  | `e4d7dfcf4` | C | 单列报批 C-019；若批准：新增独立，挂 U16 |
|  | `e6959b860` | B | internal/ethapi/api_xdc.go proofPairList 为 xga 专有 RPC 实现，du 无对应 |
|  | `eab5fd9c9` | C | 单列报批 C-020；若批准：新增独立，挂 U12 |
|  | `eaea959ef` | M | 非实施 |
|  | `f8be78007` | U12-7 | XDC backfilled QC 按自身 epoch 校验（U12-7），不移植 xga sync_xdc 实现 |
|  | `f9dc20e26` | U5 | du forensics 已含 committed-QC 互斥保护 |
| 2026-10-24 | `0076aa0dd` | M | 非实施 |
|  | `08d60e390` | M | 非实施 |
|  | `0ae2b0ee2` | B | XDPOS2 version 101 协议；dev 无对应（§5.5.12） |
|  | `1192a7250` | B | required-block challenge 属 xga 专有（§5.5.12） |
|  | `24dd8ffcd` | U12 | pivot 后首个 epoch switch 的 snap/fast gap snapshot 属 XDC 同步行为，归 U12 实现；不移植 xga sync_xdc |
|  | `439c21439` | U12 | path-scheme snap 状态+header gap snapshot 的 XDC fast-sync 行为归 U12；不移植 xga sync_xdc |
|  | `63ab7b2c7` | U12 | du 已有等价 snap 后 history 回填 |
|  | `71a581f00` | B | xga sync_xdc 路径，dev 无对应 |
|  | `acbbd68f7` | B | xga 同步器 skeleton 路径，dev 无对应 |
|  | `c4688cbad` | B | XDPOS2 协议；dev 无对应（§5.5.12） |
|  | `d4ab57afb` | B | xga sync_xdc 路径，dev 无对应 |
|  | `fc0015d08` | U12-7 | XDC fast-sync anchor 以下 backfilled header 跳过 QC 校验（U12-7） |
| 2026-10-25 | `07defb3cd` | B | xga bulk-sync 机制，dev 无对应 |
|  | `0b7f63669` | U5 | du 已有 canonical V1 snapshot walk-back 消费 matched parent |
|  | `1d21b439f` | B | path-scheme archive 历史索引通用改动，非 XDC 独有；保持 geth 行为，不移植 xga 改动 |
|  | `283c7c180` | B | xga eth_syncing 扩展，不移植（5.5.12） |
|  | `2c7f58d40` | U12 | XDC Apothem snap sync 的 tip/anchor/re-pivot 行为归 U12；不移植 xga sync_xdc |
|  | `320f8e451` | B | XDPOS2 version 101 协议；dev 无对应（§5.5.12） |
|  | `65f377504` | B | xga bulk-sync 机制，dev 无对应 |
|  | `66ab40aec` | B | XDPOS2 协议；dev 无对应（§5.5.12） |
|  | `73ba0ff60` | B | XDPOS2 协议；dev 无对应（§5.5.12） |
|  | `7520ece16` | U16 | du 已有 canonical RPC 响应 |
|  | `781bb043b` | U12 | snap pivot 跳过仍 syncing 的 peer 属 XDC 同步适配，归 U12；不移植 xga sync_xdc |
|  | `8990c1812` | B | xga sync_xdc 路径，dev 无对应 |
|  | `928ec1057` | U11-6 | XDC TD backfill canonical gap 退避（legacy XDC P2P 适配，§5.3.6/U11-6）；按 geth 结构实现 |
|  | `9ce73cad1` | B | xga contract-pool gap snapshot 方案不采纳；U12-7 按 header-seeded pivot 以下方案实现 |
|  | `a8d2b97c9` | B | xga sync_xdc 路径，dev 无对应 |
|  | `c989d10bb` | M | 非实施 |
|  | `db4d7934d` | M | geth 上游 era 测试已满足；保持上游测试，不移植 xga 测试适配 |
|  | `e43b0aa94` | U12 | 同步退出等待后台 goroutine 属 XDC 同步适配，归 U12；不移植 xga sync_xdc |
|  | `e80a43d2b` | U2 | du 已有完整 fork 配置 |
|  | `f9a17739d` | U12-7 | XDC fast-sync gap fill 的 freezer/BAL placeholder（§5.3.4/U12-7） |
| 2026-10-26 | `2bfb4e071` | U12-7 | XDC freezer placeholder 下回填 canonical hash 读取（§5.3.4/U12-7） |
|  | `2eb1332f3` | M | 非实施 |
|  | `5280c04cd` | B | txpool reset 范围优化属通用 geth 性能改动，非 XDC 独有；保持 geth 行为，不移植 |
|  | `5d31c7666` | U12 | pivot 以下 header-seeded gap snapshot 修复归 U12；不移植 xga sync_xdc |
|  | `6ea6fb61d` | C | 单列报批 C-023；若批准：新增独立，挂 U10 |
|  | `7324162d7` | B | txpool runReorg 锁外开 state 属通用性能改动，非 XDC 独有；保持 geth 行为，不移植 |
|  | `7f8ecf807` | B | xga xdcSyncer bulk-mode 实现，dev 无对应 |
|  | `93997f84f` | C | 单列报批 C-025；若批准：新增独立，挂 U5 |
|  | `c2cf53e50` | U12 | snap backfill 优先 history peer/批量 receipts/进度日志归 U12；不移植 xga sync_xdc |
|  | `ce185d309` | B | xga xdc bulk-sync 路径，dev 无对应 |
| 2026-10-27 | `619e08a83` | U12 | du 已有等价 post-snap/fast history 回填 |
|  | `82edabec6` | U12 | pivot 以下 header-seeded gap snapshot 不因 penalty 检查拒绝归 U12；不移植 xga sync_xdc |
|  | `966eba64d` | C | 单列报批 C-026；若批准：新增独立，挂 U5 |
|  | `dd23befca` | U12-7 | below-pivot 缺 gap state 不拒绝 epoch switch（U12-7） |
|  | `fab69d04a` | U12-7 | snap/1 healing 节点不广告 snap/2（U12-7） |
|  | `fefbca182` | U15 | du 已有 canonical XDC gossiped tx 处理行为 |
| 2026-10-28 | `14eb294ba` | U2/U5 | du 已有 TIPProportionalReward 84,733,000 日程 |
|  | `6dc4de620` | M | 非实施 |
|  | `e92a644d3` | U12 | du 已有等价 history cutoff/尾部修复 |
| 2026-11-18 | `1a9cf44ac` | M | 非实施 |
|  | `1a9d68d05` | B | xga eth_syncing/FAST_SYNC_PENDING 扩展，不移植（5.5.12） |
|  | `3bb5d4d14` | U12 | du 已有等价 history 回填 |
|  | `6349b78de` | M | 非实施 |
|  | `83d6aefdd` | B | XDPOS2 协议；dev 无对应（§5.5.12） |
|  | `ca36b84d7` | B | xga 默认 snap sync，与 du 默认 full sync 不一致，不移植 |
|  | `ee827ea33` | U12 | du 已有等价 backfill 校验 |
| 2026-11-19 | `23a5bb5bb` | M | 非实施 |
| 2026-11-22 | `0049213c8` | U16-3 | XDC V2 proposer/signer RPC 恢复语义按 dev-upgrade（U16-3）；不移植 xga api_xdc 实现 |
|  | `192a617a9` | U6-15/U2-1 | dev TIPValidatorOrderBlock 已有正确配置语义 |
|  | `1cb5ddddb` | U5 | du 已含 XDC-07 每 signer 每 round 一条 vote/timeout |
|  | `21cbf1a71` | C | 单列报批 C-027；若批准：新增独立，挂 U5 |
|  | `22062c33b` | C | 单列报批 C-028；若批准：新增独立，挂 U12 |
|  | `248117d3a` | B | xga bulk-sync 放宽路径，dev 无对应 |
|  | `2795e0ae3` | C | 单列报批 C-029；若批准：新增独立，挂 U5 |
|  | `3b145b3be` | B | forensics 上报双 timeout 属 xga 专有分析路径，du 未启用 |
|  | `3f22c16d0` | C | 单列报批 C-030；若批准：新增独立，挂 U5 |
|  | `409803b6f` | U16-2 | canonical epoch 约定 |
|  | `4426cbc46` | C | 单列报批 C-031；若批准：新增独立，挂 U15 |
|  | `489de49bc` | B | xga eth/bft/handler 自有发送路径，dev 无对应 |
|  | `4e6c35b90` | B | F-2026-19462 的 V1 validator replay 属 xga 新验证路径，du 用 canonical hooks 行为 |
|  | `500db5575` | U6-9 | dev 已有 IsDenylist |
|  | `5067335b8` | B | required-block challenge 属 xga 专有（§5.5.12） |
|  | `56436982f` | M | 非实施 |
|  | `633e6df0a` | U6-14/U16-2 | XDC signer/holder reward 分离与文件读取按 dev-upgrade（U6-14/U16-2）；不移植 xga 实现 |
|  | `6febe087a` | B | xga 专有同步状态标记（CheckpointSyncNoStateActive） |
|  | `75c149452` | C | 单列报批 C-032；若批准：新增独立，挂 U13 |
|  | `78328eb4e` | B | privacy/环签名 precompile 已从 du 移除 |
|  | `8866a463e` | C | 单列报批 C-033；若批准：新增独立，挂 U5 |
|  | `892ad214b` | B | xga eth/bft/handler 自有发送路径，dev 无对应 |
|  | `8e72af187` | C | 单列报批 C-034；若批准：新增独立，挂 U5 |
|  | `8ed39e02f` | B | eth/sync_xdc.go header-race winner 属 xga 专有同步实现 |
|  | `9f3b5f20a` | U5-7/U6-2/U6-3 | canonical 行为 |
|  | `a8fc1afec` | U5-7 | canonical 行为 |
|  | `aa8f95f8f` | C | 单列报批 C-035；若批准：新增独立，挂 U12 |
|  | `b0b52302d` | U5-7/U6-2/U6-3 | canonical 行为 |
|  | `b0feb28ea` | C | 单列报批 C-036；若批准：新增独立，挂 U15 |
|  | `cbe108bcb` | C | 单列报批 C-037；若批准：新增独立，挂 U15 |
|  | `cdfd31989` | U12-7 | XDC fast-sync anchor placeholder 不视为完成块（U12-7） |
|  | `d2d3543ab` | B | v1.17.10-xdc.22 专有；dev 无 BlockAccessListHash |
|  | `d7058d6da` | U15-2 | du 已有 TRC21 fee-capacity 语义 |
|  | `f74c44a4a` | B | eth/sync_xdc fork-guard 测试/路径为 xga 专有实现 |
|  | `f7fa344c3` | U10 | du 已有 canonical 按交易读取 fee owner 规则 |
|  | `9f2afcc1e` | B | xga `eth/bft/handler` 自有发送路径，dev 无对应 |
|  | `826c72dab` | B | xga 专有同步状态标记 |
|  | `513c1bcac` | U16-3 | XDC V2 proposer/signer RPC 恢复语义按 dev-upgrade（U16-3）；不移植 xga api_xdc 实现 |
|  | `5e55c63da` | B | v1.17.10-xdc.22 专有；dev 无 `BlockAccessListHash` |
|  | `37e83c361` | B | xga bulk-sync 放宽路径，dev 无此放宽 |
|  | `5347b09b4` | C | 单列报批 C-038；若批准：新增独立，挂 U5 |
|  | `39b3636c8` | C | 单列报批 C-039；若批准：新增独立，挂 U5 |
|  | `bd9f4a045` | U6-9 | dev `miner/worker.go` 已有 `IsDenylist` |
|  | `ef6e3df14` | B | forensics 双 timeout 上报属 xga 专有分析路径，du 未启用 |
|  | `eaa87eb7b` | C | 单列报批 C-040；若批准：新增独立，挂 U12/U5 |
|  | `703f25818` | C | 单列报批 C-041；若批准：新增独立，挂 U5/U6 |
|  | `94afbe1cd` | C | 单列报批 C-042；若批准：新增独立，挂 U6/U10 |
|  | `1ba94ccc2` | B | XDPOS2 协议，§5.5.12 不移植 |
|  | `70933fc7e` | B | 同 `1ba94ccc2` |
|  | `530bfd537` | C | 单列报批 C-043；若批准：新增独立，挂 U16 |
|  | `f3b5679d8` | B | p2p/discover 通用 revalidation loop 修复，非 XDC 独有且 geth 未含；按 geth 通用行为对齐，不移植 |
|  | `d1920aaf1` | U6-15/U2-1 | dev `TIPValidatorOrderBlock` 已有正确配置语义 |
|  | `c87a5f616` | U5-7/U6-2/U6-3 | canonical 行为 |
|  | `3513a81d6` | U5-7/U6-2/U6-3 | canonical 行为 |
|  | `017314439` | U5-7 | canonical 行为 |
|  | `e8b34c0fb` | U10-8/U12-7 | 不 canonize 已在任务内；snap heal 部分 B |
|  | `20a726152` | B | 门未启用、canonical 无对应；dev 无编码 |
|  | `f09d44675` | C | 单列报批 C-045；若批准：新增独立，挂 U5 |
|  | `0a48b0990` | B | canonical 仅持久化最高已投票轮次（`500d110119`），无 stored lock/QC 恢复；xga 专有 |
|  | `89a6c937d` | B | dev 已移除 privacy 预编译 |
|  | `8fd612a79` | B | 同 `89a6c937d` |
|  | `584eafc1c` | C | 单列报批 C-046；若批准：新增独立，挂 U14 |
|  | `65a9f2075` | B | forensics goroutine panic/签名跳过属 xga 专有分析路径，du 未启用 |
|  | `310347fd4` | U5-2/U5-5 | canonical 已有 guard |
|  | `3a09b39eb` | B | privacy 已移除 |
|  | `3c4e654f9` | U10-4 | canonical 无该检查 |
|  | `c098d52dd` | U5-1/U5-8/U6-11 | canonical `Initial` |
|  | `c346283ba` | C | 单列报批 C-047；若批准：新增独立，挂 U5/U10 |
|  | `fab7ead53` | B | xga 的 uint256 Balance + BigBalance 双轨实现专有；本计划按 dev-upgrade 大整数余额直接使用 *big.Int，无此字段/逻辑，不移植 |
|  | `825658c02` | B | `SNAP_RUNNING` 不在 v1.17.11/dev，xga 专有 |
|  | `432c9ce87` | B | xga 快照版本机制 |
|  | `b698bfe38` | U5-3 | canonical pool 语义 |
|  | `b91f9f42d` | U5-8 | canonical 二分查找 |
|  | `397c58077` | B | xga `eth/bft/handler`，dev 无 |
|  | `b45ef04b6` | U6-2/U6-3 | canonical `HookVerifyMNs` |
|  | `a5ce2f19d` | B | canonical 仅在签名前落盘最高已投票轮次（`500d110119`），无 vote lock/QC 持久化；xga 专有 |
|  | `0eb008890` | U12-7 | XDC freezer gap placeholder 不从 ReadHeaderRange 提供（§5.3.4/U12-7） |
|  | `f6da44298` | B | `faststatesync` 专有；legacy NodeData 不保留 |
|  | `f921ff7e6` | C | 单列报批 C-048；若批准：新增独立，挂 U6-8 |
|  | `d2d1aec42` | U5-10 | canonical 仅读已有快照 |
|  | `4fa34f002` | C | 单列报批 C-049；若批准：新增独立，挂 U5 |
|  | `64149df70` | C | 单列报批 C-050；若批准：新增独立，挂 U10-4 |
|  | `da19abc4b` | U15-1/U15-2 | dev 已有 canonical admission/miner 语义 |
|  | `ceeae97a4` | B | XDPOS2/NodeData |
|  | `b9de97ac3` | U15-2 | canonical 每 head 一次 |
|  | `44415c26b` | B | XDPOS2 |
|  | `c63780328` | C | 单列报批 C-051；若批准：新增独立，挂 U15-10 |
|  | `fc2673f6a` | U5-2/U3-4 | canonical 有上限 |
|  | `69ad1626b` | C | 单列报批 C-052；若批准：新增独立，挂 U16-3 |
|  | `c67f26627` | B | xga bulk-sync |
|  | `ef0fedcaa` | C | 单列报批 C-053；若批准：新增独立，挂 U10-4/U16-5 |
|  | `ba7901222` | U5-7 | canonical `VerifyEip1559Header` |
|  | `aa266d6c1` | U10-4 | dev 已有此文件与规则，任务已含 |
|  | `8264c1f13` | U10-6 | 新基线须保持 dev 不接受 type 3 |
|  | `02e858f4e` | U10-6/U12-7 | canonical 无该放宽 |
|  | `80ebf6ca5` | U6-5/U16-2 | 读法 canonical 已一致；HUNT-41 原子写部分按 C 另评 |
|  | `986efeccf` | C | 单列报批 C-054；若批准：新增独立，挂 U6-3 |
|  | `00a46a583` | U2-6 | XDC fork 兼容校验 |
|  | `2deb1221c` | B | `sync_xdc` snap，§5.5.12 |
|  | `a74a574ed` | B | `sync_xdc` |
| 2026-11-27 | `0978257f3` | U15-1/U15-2 | dev 已有 canonical admission/miner 语义 |
|  | `0e94ca80e` | C | 单列报批 C-055；若批准：新增独立，挂 U12 |
|  | `0f441d738` | B | xga sync_xdc bulk-sync 路径，dev 无对应 |
|  | `132e4f975` | B | canonical 无 stored lock（仅 `500d110119` 的最高已投票轮次）；xga BFT 持久化专有 |
|  | `1c437ee02` | U12-7 | XDC fast-sync anchor 上下 QC 校验规则（U12-7） |
|  | `213bd0ef5` | B | canonical 无 stored lock（仅 `500d110119` 的最高已投票轮次）；xga BFT 持久化专有 |
|  | `221fab689` | U16-2 | canonical epoch 约定 |
|  | `2eaf10f70` | B | xga seed/import 专有路径；canonical V1 检查由 U5-7/U6-2 覆盖 |
|  | `4752879f5` | B | privacy/环签名 precompile 已从 du 移除 |
|  | `4de16802a` | B | required-block challenge 属 xga 专有（§5.5.12） |
|  | `5966fb533` | B | xga 门未启用、canonical 无对应；dev 无编码 |
|  | `5b554306a` | C | 单列报批 C-056；若批准：新增独立，挂 U10 |
|  | `662cbe065` | U5 | du 已有 canonical verifyTC 候选/active signer 集合语义 |
|  | `6d174ded2` | U10 | du 已有 canonical fee owner 计算规则 |
|  | `935596439` | B | xga 门未启用、canonical 无对应；dev 无编码 |
|  | `9419c4bbf` | U2 | du Localnet 配置一致 |
|  | `b054a3002` | M | 非实施 |
|  | `b1c823e75` | B | eth/sync_xdc.go header-race winner 属 xga 专有同步实现 |
|  | `b7ecdb1b2` | M | 非实施 |
|  | `bfb5f3bfc` | C | 单列报批 C-057；若批准：新增独立，挂 U14 |
|  | `c6bbae16e` | C | 单列报批 C-058；若批准：新增独立，挂 U5 |
|  | `ca4042205` | B | auto-checkpoint-pivot 属 xga 同步机制，不移植 |
|  | `d5863b945` | C | 单列报批 C-059；若批准：新增独立，挂 U5 |
|  | `d84346d7e` | B | CheckpointSyncNoStateActive 专有，dev 无 no-state leader 放宽 |
|  | `d9378e385` | C | 单列报批 C-060；若批准：新增独立，挂 U6 |
|  | `dbde1f023` | B | gap proof/bulk-sync，§5.5.12 明示不移植 |
|  | `e1c3605ef` | M | 非实施 |
|  | `e422971ec` | M | 非实施 |
|  | `e6b0308d4` | B | xga sync_xdc 路径，dev 无对应 |
|  | `ea523d947` | U16-2 | XDC reward RPC 返回 credited reward 按 dev-upgrade（U16-2）；不移植 xga 实现 |
|  | `ea621dc76` | U10-8/U12-7 | du 已有不 canonize/校验路径 |
|  | `eb76546fc` | C | 单列报批 C-061；若批准：新增独立，挂 U6 |
|  | `b1be9743f` | C | 单列报批 C-062；若批准：新增独立，挂 U5 |
|  | `7f13136cd` | C | 单列报批 C-063；若批准：新增独立，挂 U14 |
|  | `b6fe87262` | B | `sync_xdc` bulk-sync |
|  | `e91162e24` | U12-7 | XDC fast-sync anchor 以上 QC 校验规则（U12-7） |
|  | `517b1deec` | B | gap proof/bulk-sync，§5.5.12 明示不移植 |
|  | `28918f6ab` | B | CheckpointSyncNoStateActive 专有 |
|  | `b35ff7b87` | B | `core/txpool/txorder` xga 专有；决策 5.4.2 |
|  | `0d2a6fb08` | U16-2 | XDC reward RPC 返回 credited reward 按 dev-upgrade（U16-2）；不移植 xga 实现 |
|  | `5224d9f14` | U16-2 | canonical checkpoint 约定 |
|  | `bc581847b` | B | xga seed/import 专有路径；canonical V1 检查已由 U5-7/U6-2 覆盖 |
|  | `0a3ab0e4d` | M | 非实施 |
| 2026-11-28 | `152c50329` | M | 非实施 |
| 2026-12-16 | `ec5fc0032` | M | 非实施 |
|  | `2817de0b0` | U6-10 | dev `pendingMinTipForHeader` 默认 |
|  | `46a253745` | U16-5 | 任务已列 `setFeeDefaults` |
|  | `5657cfd39` | U16-7 | XDC XDPoS web3ext 模块大小写/方法名按 dev-upgrade（U16-7）；dev 无 xdc 模块不移植 |
|  | `1b47e8a1c` | U16-2/U5-5 | V1/V2 dispatch |
|  | `97dc2c7f0` | U13-4 | dev 使用 5/6/7 |
|  | `2adc47bba` | U16-2 | XDC networkInformation/getRewardByAccount 响应字段按 dev-upgrade（U16-2）；不移植 xga 额外形状 |
|  | `6bd3d4cf5` | B | `xdc_sync_opts`/`sync_xdc` |
|  | `debef19d4` | C | 单列报批 C-064；若批准：新增独立，挂 U10-4 |
|  | `b6abb5858` | M | 非实施 |
|  | `4e27a8115` | B | xga bulk-sync |
|  | `1a8b3ef95` | B | xga 旧 import 路径遗留空块缺 receipts 的通用 freezer 修补；保持 geth 上游 freezer，不移植（XDC 新栈 import 写齐 receipts；若实测需要另按 C 报批） |
|  | `9822e8699` | M | 非实施 |
|  | `a6d7b9b39` | M | 非实施 |
|  | `418c23d6a` | M | 仓库 uplift，非实施 |
|  | `5bf928f14` | M | 非实施（旧分诊基线） |
| 2026-12-17 | `57b53ccee` | M | r16 参考 uplift：真实 merge 上游 geth（`8f1cb1550`）并剔除 28 个 PQ lab 提交；非实施，XDC 行为仍以 dev-upgrade 为准 |
|  | `a3a4adf7e` | M | PR #109 merge；非实施 |
|  | `991b4716c` | U16-11 | r17（work #2391）：XDC log index `HistoryWindowStart` 从 history window 起索引 + missing receipts 1 分钟重试；见 §5.5.9/U16-11 |
|  | `6380cdb65` | U12-6/U12-7 | r18（work #2393/#2392）：history tail placeholder 范围分批检查（100k/批）与进度日志；见 §5.3.4/U12-6 |
|  | `6480bc9a8` | U2-5/U11-6/U12-6/U16-8 + C-065 | r19（work #2394/#2395/#2396）：TD backfill anchor 缺失回退 seed genesis/等待重试并入 §5.3.6；无 `-` XDC 网络名/ERA 读回测试并入 §5.3.2/U2-5/U16-8；devnet V2 更高 QC round 短分支选头为候选 C-065 待报批、批准前不实现（§5.4.3） |
| 2026-12-18 | `58dd0603a` | M | r20（audit-only）：移除 audit 树中不存在的 `XDPoS_getPqSchedule` console 条目（work main 保留 PQ）；new-xdc 不移植 PQ 方法/条目，U16-7 保持 dev-upgrade 12 method 表 |
