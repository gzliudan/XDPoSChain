# XDPoSChain 移植到 geth 详细计划

## 1. 基线

- 目标仓库
  - 远程地址：<https://github.com/XinFinOrg/XDPoSChain.git>
  - 本地路径：`/home/me/XDPoSChain`
  - 分支：`dev-upgrade`
  - head（动态跟踪）：`500d110119bf603d73d5d4e893397ff555244623`
  - 职责：XDC 独有行为（共识、链数据、网络/RPC 与默认行为）的唯一真源
- 上游基点
  - 远程地址：<https://github.com/ethereum/go-ethereum.git>
  - 本地路径：`/home/me/geth`
  - 分支：`v1.17.11`
  - head hash：`8f1cb1550562e2066276b9b815af025758e03926`
  - 职责：代码骨架与通用功能、接口、结构和默认行为的来源
- 参考实现
  - 远程地址：<https://github.com/XDCIndia/xdc-geth-audit.git>
  - 本地路径：`/home/me/xdc-geth-audit`
  - 分支：`main`
  - head（动态跟踪）：`58dd0603abc51ede38a8a0772a3cb5647561cff9`
  - 职责：现代 geth 适配骨架与提交分诊的实现参考，不作为验收基线或互通保证

## 2. 目标

以 geth 为代码基线新建分支，把 XDPoSChain `dev-upgrade` 的 XDC 独有共识、链数据、网络和 RPC 行为适配到新树；同时保留上游 geth 通用代码与可选功能。

备注：

- 不要求复用旧 XDPoSChain 数据目录
- 不和 Ethereum 主网/测试网共识互通
- 不把 xdc-geth-audit 纳入正式互通/验收范围

## 3. 总纲

- geth 通用行为：以 geth 代码为准，不回退旧语义，非 XDC 保持 geth 默认，geth 默认值不得覆盖 XDC 网络行为
- XDC 独有行为：语义、协议与响应取 `dev-upgrade`，最小适配 geth 接口/结构
- 分类不明确时不得默认套用 `dev-upgrade`，在工作包里优先按 geth 通用行为处理

## 4. package 移植策略

- geth 已存在的共享 package：不整文件覆盖，只按对应提交的文件清单移植 XDC 小改动，保留上游新增字段、函数和重构；XDC 行为按配置/创世/网络门控，非 XDC 路径保持 geth 默认行为
- geth 通用/可选功能：XDC 网络按决策启用/适配，不得因 XDC 移植删除上游通用能力

### 4.1 整包移植的包

以 `dev-upgrade` 为源整包拷贝，随后适配 geth 接口、依赖和生成代码，保持 dev-upgrade 共识/RLP/状态根行为

- `consensus/XDPoS/**`
- `consensus/tests/**`
- `XDCx/**`
- `XDCxDAO/**`
- `XDCxlending/**`
- `contracts/**`
- `eth/bft`
- `eth/hooks`
- `eth/util`
- `common/countdown`
- `common/sort`
- `genesis`
- `internal/testshort`
- `internal/testutil`

### 4.2 cmd

- `cmd/XDC`：以 geth `cmd/geth` 为主干改名/适配，合并 dev-upgrade 的 XDC flags、commands、文本前缀与测试夹具；删除上游 Ethereum 的 `SepoliaFlag`/`HoodiFlag`/`MainnetFlag` 网络选择分支（XDC 网络使用 `--mainnet/--xinfin`、`--testnet/--apothem`、`--devnet`，`--mainnet/--xinfin` 绑定 XDC mainnet）；不得整包覆盖为 dev-upgrade 旧版，以保留上游 `snapshot`、ERA、`dbcmd` 等功能
- `cmd/bootnode`：从 dev-upgrade 整包移植并适配 geth
- `cmd/puppeth`：采用 dev-upgrade 的完整实现，适配 geth 的 `NewXDCSimulatedBackend`、`params.XDPoS*`、`ethash` 常量类型与 CLI/测试接口（完整移植见 U16-14）
- `blsync`：这是 beacon 工具，保留上游非 XDC 路径，XDC 不启用
- `cmd/geth`：删除
- `cmd/p2psim`：删除
- 以下通用/上游专用工具，保证编译可用
  - `abidump`
  - `abigen`
  - `ethkey`
  - `rlpdump`
  - `utils`
  - `fetchpayload`
- 以下链相关工具须支持 XDC 网络选择、chain config、网络名、bootnodes/DNS 与 ERA 导出/导入/校验，不得仅支持 ETH 网络或固定 `params.MainnetChainConfig`
  - `era`
  - `devp2p`
  - `keeper`
  - `workload`
  - `evm`：

### 4.5 geth 已移除的包

不移植以下已经被 geth 删除的包

- `common/number`
- `p2p/simulations/**`
- `tests/fuzzers/abi`
- `core/bloombits`
- `event/filter`

### 4.6 geth 已迁移的包/文件

以下 XDPoSChain 的包/文件，已经被 geth 迁移，改用 geth 的新版本

- `trie/triestate`：geth 对应 `triedb.StateSet`
- `beacon/types/update.go`：geth 对应 `beacon/types/light_sync.go`
- `trie/triedb/hashdb/**`：geth 对应 `triedb/hashdb`

### XDC 自研的包

不移植以下包，改用 geth 的对应代码

- `core/startup`：走 geth `SetupGenesisBlock`/`LoadChainConfig`
- `params/chainconfigview`：采用 XDC 适配的 geth `eth_config`

## 5. 技术决策

### 5.1 Git、工程文件、工具链

#### 5.1.1 模块

保持 `module github.com/XinFinOrg/XDPoSChain`，geth 来源文件 import 改写为本仓路径

#### 5.1.2 版本

`version/version.go` 设为 `Major=4, Minor=0, Patch=0, Meta="alpha"`，即 `4.0.0-alpha`

#### 5.1.3 git

不要求保留 `dev-upgrade` 的 git 历史。本地被 git 忽略的目录/文件，不入库，例如；

- `docs/plans/`
- `docs/reviews/`
- `.codebuddy/`

#### 5.1.4 Makefile

以 geth v1.17.11 Makefile 为主干，兼容并移植 `dev-upgrade` Makefile 里的全部既有命令/目标

#### 5.1.5 build

- 在 geth build 的基础上，加入 `dev-upgrade` 的定制化代码，保持接口兼容
- 把 build/checksums.txt 里的 golangci-lint 升级到最新版

#### 5.1.6 其它工程文件与工具链

- 其它工程文件/工具链/CI/文档/测试夹具均，以 `dev-upgrade` 为源进行移植
- 与上游 geth 冲突的 CI/packaging/容器文件按 U1 清单替换或删除

### 5.2 协议、网络与 RPC 表面

#### 5.2.1 协议双线与版本集合

同一 `eth` capability 广告顺序 `{XDC172, XDC166, XDC165, XDC100}`；删除 XDC164（支持 164 的版本同时支持 165，无仅 164 的目标对端）；不实现、不广告 XDC167–XDC171。`XDC100` 必须保留。legacy 包形状：`XDC166`（request-id + ForkID + Order/Lending/BFT/pooled）、`XDC165`（无 request-id 的旧请求包、pooled `0xe3–0xe5`）、`XDC100`（5 字段无 ForkID 握手、eth/63 风格）；须用真实旧版二进制/测试向量验证握手与消息包形状完全兼容。

- 协商矩阵：新↔新 = `172`；新↔`dev-upgrade`/`main` head = `166`；新↔`v2.9.x–v3.0.0-testnet-2` = `165`；新↔`v2.7.x/v2.8.x` = `100`。
- 依据：`dev-upgrade` 与当前 `main` head 均支持 `{XDC166, XDC165, XDC164, XDC100}`；最新 tag `v3.0.0-testnet-2`（及 v2.9.x）支持 `{xdc165, xdc164, xdc100}`（无 `XDC166`）；`v2.7.x/v2.8.x` 只支持 `{xdpos2=100, eth63, eth62}`（无 164/165/166）。`XDC166` 由 2026-11-05 commit `93899befe6` 引入，尚未进入任何 tag。

#### 5.2.2 `XDC172` 语义

采用 geth `ETH72` 的累计 wire 语义（eth/69 status/range、eth/70 部分收据、eth/71 BAL、eth/72 cells/custody 与 pooled 公告元数据；pooled 公告 ≤71 为三字段 Types/Sizes/Hashes，eth/72 为四字段含 custody `Mask`）；`0x01/0x07` 恢复区块传播；`0x08–0x0a` 为 geth pooled 交易；`0x0f/0x10` receipts；`0x11` range；`0x12/0x13` BAL；`0x14/0x15` cells；`0xe0–0xe2` BFT；`0xe3/0xe4` Order/Lending；`ProtocolLength=229`。XDC 网络不注册上游 `ETH69–72` 原名（`ETH63` 为 xdc-geth-audit 特有广告、上游 v1.17.11 已无，不移植）；非 XDC 配置保留上游 `ETH69–72` 路径。

#### 5.2.3 `snap` 公告

XDC 网络公告并服务 `snap/1` 与 `snap/2`，`dev-upgrade`/旧节点不广告 snap、忽略之；snap 同步配套：必须配套实现 XDC gap snapshot/reward gap snapshot 与 snap/pivot 流程融合、snap server（pathdb/snapshot）及无 snap 对端时回退 full sync（U12）；`eth/69+` 无 `GetNodeData/NodeData`，新分支默认 pathdb 不能服务 legacy NodeData，因此 `dev-upgrade` 节点无法从新节点做旧式 fast sync（仍可 full sync），新节点从 `dev-upgrade` 同步走 full sync；不保留 client 侧 legacy NodeData fast sync（XDC-16 `e33b72dbc9` 按 B 类登记，见 5.5.6 与 U12-7）；gap pivot/reward gap 状态获取机制（决策）：不引入 legacy NodeData 状态下载客户端，改用 snap root-wise——对每个 gap root 以对应 header 逐个调用 snap state syncer（`snapSyncer.Sync(gapHeader, cancel)`，等价 dev-upgrade 对每个 gap 根调 `syncState(root)`），`stateSync` 扩展为多根调度并把每个 gap root 的快照生成接入 `syncGapPivots` 等价流程；服务端以 pathdb 全历史（`StateHistory=0`）按 `req.Root` 提供账户/存储/字节码区间（`GetAccountRange`/`GetStorageRanges`/`GetByteCodes`），`SetPivotBlock`/`--fastsyncpivot*` 映射为 snap pivot 覆盖（`commitPivotBlock` 适配 `SnapSyncComplete`）；对端不广告 snap 时（含 `dev-upgrade` 旧节点）只走 full sync、不需要该机制（U12-5/U12-11）。

#### 5.2.4 `eth_protocolVersion`

新节点返回 `172`（RPC 十六进制 `"0xac"`），列入 RPC 差分白名单，并在 `admin_nodeInfo` 断言 capabilities 含新版本与 snap。

#### 5.2.5 `eth_config` 与 `XDPoS_getConfig`

移植 geth `eth_config` 并做 XDC 块号适配（仅 XDC 输出 `activationBlock`，非 XDC 不输出该字段、保持 geth EIP-7910 原响应；不返回 `activeForks`；XDC 取块号语义，非 XDC 保持时间型）；移除 `XDPoS_getConfig`、`params/chainconfigview` 包与 web3ext `getConfig` 映射，由 `eth_config` 替代并列入 RPC 差分白名单/负向断言与文档；字段级细节见 ADR-0008。

#### 5.2.6 地址前缀口径

`common.Address.Hex()`/`String()`/`Format`（`%v`/`%s`/`%q`）/`TerminalString()` 与 `MarshalText` 均由 `common.Enable0xPrefix` 控制前缀（默认 true→EIP-55 `0x`，`--enable-xdc-prefix` 置 false→`xdc`；`--enable-0x-prefix` 为 deprecated 告警且仅作互斥校验）；`%x`/`%X` 不变。`String0x()` 保留并固定返回 `0x` 校验和，既有显式调用点不受开关影响（`consensus/XDPoS/api.go:662` reward 文件查键、`ethstats/ethstats.go:211`、`eth/tracers/native/contract.go:120`、`accounts/abi/abigen/source.go.tpl:116`、`accounts/abi/bind/v2/dep_tree.go:115`、`params/config_xdpos.go:534,536`）。新增唯一显式 `xdc` 方法 `Address.XDCHex()`（返回与基线 `Hex()` 相同的 EIP-55 `xdc…`），仅用于保留基线 `xdc` 文本的 CLI（`cmd/XDC/accountcmd.go:239,243,338`、`cmd/ethkey/{generate,inspect,message}.go`、`cmd/puppeth` 的 `wizard_faucet.go:134`/`wizard_node.go:128` 等）；不新增 `XDCString()`，`String()` 不反向切换。输入解析与开关无关、无条件接受 `0x`/`xdc`（`IsHexAddress`、`UnmarshalText/JSON`、`hexutil checkText`（JSON）、`eth/filters decodeAddress`、`internal/jsre/deps/web3.js` 的 `inputAddressFormatter` 对 `xdc` 前缀转 `0x`（`ed6533e092`）；`hexutil.Decode` 仍只收 `0x`）。`Enable0xPrefix` 只在启动配置阶段单向写入一次（`cmd/XDC/config.go`），节点启动后只读，无 RPC/动态切换；测试若临时修改须 `t.Cleanup` 恢复且不与默认模式测试并行（`-race` 验证）。默认模式下 `txpool_content`/`txpool_contentFrom` 与 `eth_getCandidates` 的 map 键、以及 RPC 错误串/日志中的地址由 `xdc…` 变为 `0x…`，列入 RPC 差分白名单（错误文本/日志不逐字断言），`docs/xdc/txpool/txpool_content.json` 与 `txpool.md:40` 样例更新为 `0x`；开启 `--enable-xdc-prefix` 时这些键随 `Hex()` 恢复 `xdc`，不做硬编码。上游 geth 依赖 `Hex()` 为 `0x` 的代码/测试（`accounts/keystore/key.go:160`、`common/types_test.go:134-147`、`internal/ethapi/api_test.go:2737,2828` 等）因此无需 xdc 适配补丁；基线 `ae438bea69` 的 `key.Address[0] != 0` 修正可保留。

#### 5.2.7 Amsterdam/EIP 口径

当前 `dev-upgrade` 参照快照（`500d110119`）与上游 v1.17.11 均已启用 EIP-7843（SLOTNUM）、EIP-8024、EIP-8037（基线 `enable8037`：`CreateGasAmsterdam` + CALL/SELFDESTRUCT/SSTORE 动态费；上游 `enable8037And8038`：另含 SLOAD/BALANCE/EXTCODE*/DELEGATECALL 重定价与 `CreateAccessAmsterdam`），并含 EIP-7708 transfer logs（`core/evm.go`，`rules.IsAmsterdam`）与 `core/gaspool.go` state-gas ledger；公共 XDC 网络不调度 Amsterdam，但 6 个内置配置（AllEthash/AllDevChain/AllClique/TestXDPoSMock/TestChain/MergedTest）`AmsterdamBlock=0`，其中 `TestXDPoSMockChainConfig` 被 XDPoS 引擎测试与 simulated backend 使用。实现必须以基线时序/语义覆盖这些配置；与上游 `enable8037And8038` 的差异按 §3 总纲定案：`IsXDC()` 配置（XDC 网络及 U2-5 的 6 个内置测试配置：5 个重命名的 `XDC*` + 保留原名的 `TestXDPoSMockChainConfig`）沿用基线 `enable8037` 语义（不引入 SLOAD/BALANCE/EXTCODE*/DELEGATECALL 重定价与 `CreateAccessAmsterdam`），非 XDC 配置保留上游 `enable8037And8038`，并以 fork/指令表门控测试固化；不得再按“不引入 EIP-7843/8037/8038”删减。另必须移植当前 `dev-upgrade` 参照快照的 XDC 本地适配：SLOTNUM 返回区块号且不新增 header 字段（ADR-0006）、EIP-7997 factory 在 Amsterdam 块级安装并带 simulate override 保护、EIP-8246 selfdestruct burn 由 state layer 上报、EIP-7778 block/receipt gas 拆分与 TRC21/special tx/epoch burn/supply+live tracer 适配、EIP-8037 2D gas ledger 下 special tx 路径与 randomize gas limit 1,000,000、账户创建 touched-empty CREATE 规则、EIP-7825 cap 停止与 gas estimator 溢出保护。保留 geth `ChainConfig.Rules(num *big.Int, isMerge bool, timestamp uint64)` 三参签名与上游 Rules 字段；XDC 的 `Rules` 在 `IsXDC()` 分支按块号字段映射 Merge/Shanghai/Cancun/Prague/Osaka/Amsterdam（`IsMerge` 由 XDC `MergeBlock` 驱动，不依赖传入 `isMerge`/`timestamp`）；`IsShanghai`/`IsCancun`/`IsPrague`/`IsOsaka`/`IsAmsterdam(num,time)` 五个方法全部按 `IsXDC()` 分派到块号 helper（保留 `time` 入参以兼容 geth 调用方，非 XDC 保持上游时间型）；Rules 增量补齐 `IsEIP3860`（XDC=EIP1559）等 XDC 所需字段，保留上游 `IsEIP170`/`IsEIP2929`/`IsBogota`；同时在 genesis/miner/state_processor/validator 加 `IsXDC()` 门控：XDC `Cancun` 不写/不强制 `BlobGasUsed`/`ExcessBlobGas`/`ParentBeaconRoot`、`Prague` 不执行 EIP-7685 request 收集/不写 `RequestsHash`、`Shanghai` 不写 `WithdrawalsHash`、`SlotNumber` 始终不写 header（SLOTNUM opcode 用区块号回退）；6 个 XDC 内置测试配置 `AmsterdamBlock=0` 的 EIP-7928 BAL 按 U9-1/U14-3 语义使用 geth BAL（仅这些测试配置的 Amsterdam 块允许/要求 `BlockAccessListHash`，并扩展 big.Int PostBalance），公共 XDC 网络（Amsterdam 未调度）该字段保持 nil；对所有上述字段补 XDC/非 XDC 双回归与历史 Header RLP/哈希断言。

#### 5.2.8 NAT-PMP

dev-upgrade `1cd200b378` 是上游 `#26321` 的回移（`42212808f0` 已在 v1.17.11），上游 v1.17.11 另含 `#26359`（`60ecf48dd4`，`AddMapping` 返回 `(uint16, error)` 并支持路由器分配备用端口）；按 §3 总纲保留上游 v1.17.11 实现，不移植 dev-upgrade 旧语义，仅记录差异。

#### 5.2.9 P2P/发现

discv4 EIP-868 包号按 dev-upgrade 精确映射 `5=PingXdc, 6=ENRRequest, 7=ENRResponse`（含 request/response handler；不引入 xdc-geth-audit 可切换的 `UseXDCPing` 全局开关——其默认 true 时同为 5/6/7，关闭时回落标准 5=ENRRequest/6=ENRResponse 布局）；保留 `eth` ENR entry 与 ForkID node filter；legacy `0x08/0x09` Order/Lending 广播/handler 与 pooled 广播分派按 dev-upgrade；`eth_protocolVersion` 计划值 `172` 属预期差异（dev-upgrade 当前 166，xdc-geth-audit 无此方法）。XDC 仅采用 geth 上游 DNS discovery 代码（`p2p/dnsdisc`、`ethconfig.Config` 的 `EthDiscoveryURLs`/`SnapDiscoveryURLs`、`eth/backend.go` 的 `setupDiscovery` 与 `--discovery.dns`/`--nodiscover`），不新增 XDC 专用 DNS discovery 实现、默认树或网络名；XDC 默认不启用 DNS discovery，但必须支持通过 `--discovery.dns`（或 TOML 配置 `EthDiscoveryURLs`/`SnapDiscoveryURLs`）显式启用：`params.KnownDNSNetwork` 对 XDC 创世哈希（mainnet/Apothem/devnet/Localnet/custom）一律返回空、`SetDNSDiscoveryDefaults` 不设置 XDC URL、不得回落 ETH `mainnet/sepolia/hoodi` 的 DNS 树或 bootnodes，XDC 使用 `XDCMainnetBootnodes` 等 XDC bootnodes（dev-upgrade bootnodes v4，不覆盖上游 `MainnetBootnodes`/`SepoliaBootnodes`/`HoodiBootnodes`）与静态/手动 peer；用户显式提供合法 `enrtree://` URL 时即按 geth 上游机制启用（非法 URL 启动失败），默认不配置任何 URL；在 U2-5 补 `KnownDNSNetwork` 返回空/`SetDNSDiscoveryDefaults` 不生效/不得回落 ETH 树的测试，并在 U16-8 验证 `--discovery.dns`/`--nodiscover` 的 geth 标准行为。

- DNS discovery 默认禁用为最终策略：即使未来存在 XDC 官方 enrtree URL/公钥/网络名，也不内置默认映射、不默认启用；仅支持显式 `--discovery.dns`/TOML 启用，且不得回落 ETH DNS 树或使用占位地址。

#### 5.2.10 RPC/API

`XDPoS_networkInformation` 精确结构（`NetworkId`、系统合约地址、`ConsensusConfigs`）；`XDPoS_getRewardByAccount` 返回 `{EpochRewards, Total}` 与 `AccountEpochReward{EpochBlockNum, Address, AccountStatus, AccountReward, DelegatedReward}`；`XDPoS_getSnapshot` 按 V2 header dispatch `EngineV2.GetSnapshot` 并填充 `GetMappedCandidates()`；候选/提案接口按 dev-upgrade 实际 API 为 `eth_getMasternodes`/`eth_getCandidates`/`eth_getCandidateStatus`/`eth_getCheckpointFromEpoch` 与 `XDPoS_getMasternodesByNumber`；dev-upgrade 无 `xdc_*` 命名空间、无 XDCx/lending RPC 命名空间、无 `XDPoS_propose`/`discard`/`XDPoS_getMasternodes`（这些属 xdc-geth-audit 专有，记 B 不移植）；`internal/web3ext` 的 `XDPoS_` 前缀与 `XdposJs` 模块挂载（dev-upgrade 无 `XDPoSJs`/`XDCJs`/`AllXDCModules`，方法表为 12 个 method（移除 `getConfig`，由 `eth_config` 替代）+ `networkInformation` property，`getV2BlockByHeader`/`getBlockInfoByV2EpochNum`/`calculateBlockInfoByV1EpochNum` 无 web3ext 封装；不引入 xdc-geth-audit 扩展表，防 `xdpos_` 小写回归）；`XDPoS_getConfig` 移除（连同 `params/chainconfigview`），新增 XDC 适配的 geth `eth_config`，并覆盖 `eth` 模块的 XDC 方法扩展（`getRewardByHash`/`getTransactionAndReceiptProof`/`getOwnerByCoinbase`/`getStorageValues`/`getTokenStats` 等）；`--store-reward` 奖励文件与 `XDPoS_getRewardByAccount` 响应形状回归；xdc-geth-audit 额外 `xdc_getStateHealStatus`/`eth_getStateHealStatus` 记为 B 不移植。标准 `eth_*` / `debug_*` 方法集/签名/响应结构以 geth 为准：XDC 模式保留上游 `eth_getProof`/`eth_sendRawTransactionSync`/`debug_executionWitness`/`debug_clearTxpool`/`debug_getAccessibleState`/`debug_setTrieFlushInterval`/`debug_replayBadBlock` 等方法，并按 XDC 状态编码/任意精度余额、txpool 特殊交易与 pathdb/snapshot 行为适配和补回归，不得通过隐藏或负向断言回退到旧版方法集（非 XDC 保持上游路径）；`GetBalance`/`GetCode`/`GetStorageAt`/`GetTransactionCount` 等标准方法的参数省略行为按 geth 上游默认（省略 block 参数默认 latest，XDC/非 XDC 一致；不沿用 dev-upgrade 缺参拒绝行为）；`eth_feeHistory` XDC 响应不返回 `baseFeePerBlobGas`/`blobGasUsedRatio`、`eth_blobBaseFee` XDC 返回 0、`RPCMarshalHeader`/块 JSON 在 XDC 配置输出 `validators`/`validator`/`penalties` 且非 XDC 保持上游字段/blob 行为；XDC 模式不恢复 `totalDifficulty` 字段（与 geth 一致，见 §5.3.6；dev-upgrade 有该字段，此差异记入 §6.3 RPC 白名单）；共享 `rpc/types.go` 保留上游 v1.17.11 解析语义（`SafeBlockNumber=-4`/接受 `"safe"`、`Earliest=-5`、仅 hex `BlockNumber`、拒绝空 `BlockNumberOrHash`）；XDC 专用 `EpochNumber` 类型与 `LatestEpochNumber` 常量及 `API.Local` 字段以新增方式加入 `rpc` 包（`EpochNumber` 解析按 dev-upgrade 支持 `"latest"` 与 hex）；新增启动时一次性、之后只读的 `rpc` XDC 解析模式（`SetXDCMode(bool)`，由 `cmd/XDC/config.go` 按 `cfg.Genesis.Config.IsXDC()` 设置，默认 false 走上游解析；测试临时修改须 `t.Cleanup` 恢复且不与默认模式测试并行，`-race` 验证）：XDC 模式按 dev-upgrade 实现 `BlockNumber`/`BlockNumberOrHash` 解析（拒绝 `"safe"`、接受 `0x`/decimal、`"committed"`/`"finalized"` 别名、允许空 `BlockNumberOrHash`），上游模式保持 geth 解析与 `rpc/types_test.go`；`eth/api_backend.go` 在 XDC 模式对 `SafeBlockNumber` 仍做防御性拒绝。pending logs 差异按 §5.5.9/U16-11 与 6.3 白名单记录。

### 5.3 状态、存储与启动配置

#### 5.3.1 状态与历史默认

采用 v1.17.11 的 `triedb/pathdb` + snapshot 新状态栈，XDC 网络默认保持 `dev-upgrade` 可观察历史行为，仅对 XDC 网络生效、不改变非 XDC 上游默认；旧 datadir 拒绝并给出迁移/重新同步指引；新默认 `StateHistory=0`、`TrienodeHistory=0`（上游 `StateHistory` 默认 `FullImmutabilityThreshold`=90,000、`TrienodeHistory` 默认 -1=禁用，故须在 XDC 配置显式置 0；非 XDC 保持上游默认）、`TransactionHistory=0`、`LogHistory=0`、`LogNoHistory=true`（XDC 日志索引 opt-in，默认走 unindexed scan；`--history-logs=N` 启用但不会自动清除默认 `LogNoHistory=true`，必须显式配合 `--history-logs-disable=false`（或 TOML `LogNoHistory=false`）；`--history-logs=0` 表示整链从 genesis 索引而非禁用；启用后按 §5.5.9/U16-11 的 XDC filtermaps checkpoints（U16-15 生成/嵌入）与 `HistoryWindowStart` 回退、missing receipts 延迟重试，无匹配 XDC checkpoint 时从 `head - LogHistory` 起索引）、full sync；`TxLookupLimit` 为 deprecated 占位、由 `TransactionHistory` 派生（不单独配置）；`HistoryMode` 上游默认已 KeepAll，不构成 XDC 差异；`snap` 依赖 snapshot cache + pathdb；`core/history/historymode.go` 的具名裁剪点须为 XDC 内置网络定义自己的具名裁剪点（按 XDC 自身分叉/epoch 定义模式名与裁剪块号/哈希，不得复用 ETH mainnet/Sepolia/Hoodi 的数值；`HistoryPolicy.Resolve`/`--history.chain` 对 XDC 创世哈希可解析并可执行 `prune-history`，具体名称与值在 U11-2 固定并测试）；ERA 归档为 XDC 必需能力（geth 的 Era1/Ere 历史归档格式，按 epoch 分片保存历史区块/收据与校验和）：保留 geth ERA 子系统与命令（`internal/era`、`core/rawdb/eradb`、`cmd/era`、`cmd/XDC` 的 `import-history`/`export-history`/`prune-history`/`download-era`、`--era.format`、`--datadir.era`），支持 XDC 网络名、chain config、XDC checksums 与 XDC 网络 ERA（`era1`/`ere`）导出/导入及只读 ERA 数据库路径，并做往返等价测试（往返等价测试与版本策略归 U16-8）。

#### 5.3.2 genesis/chainconfig 与启动配置

以 geth `core/genesis.go` 与 `params/config.go` 为主干，保留 XDC fork 字段与 `CheckConfigForkOrder`/`CheckCompatible` 校验语义；删除回填、自研启动/恢复层、override marker/内置漂移采纳/legacy same-hash 迁移与自动 genesis state 恢复/缺配置修复/bad-hash 自动回退，旧库、缺配置或坏 state 直接报错要求重新同步；内置 genesis hash 与对应内置 `params.*ChainConfig` 强绑定（命中 hash 但语义不等一律拒绝）；`genesis/*.json` 与 Go alloc 双源保留并纳入一致性测试；`cmd/XDC` 无网络 flag 时默认使用 XDC mainnet genesis（对齐 dev-upgrade XDC `DefaultGenesisBlock()` 语义；上游 `DefaultGenesisBlock()`/`MainnetChainConfig`/`MainnetGenesisHash` 保留 Ethereum 原义并使用不冲突命名）；保留 `XDC init mainnet|xinfin|testnet|apothem|devnet|<file>`（自定义 genesis 仅接受完整 geth Genesis JSON）、`--chain-config-mismatch-policy` 四值（默认 `exit`）薄策略层、`--allow-builtin-config-override`（保留解析但 deprecated 无行为）与 `--set-head`（保留直接 `SetHead`），删除 `--delete-all-bad-blocks`；geth 内置链配置采用 `params/chainspecs.go` 嵌入 `params/chainspecs/*.json`（`readChainSpec`）；保留上游 `mainnet`/`sepolia`/`hoodi`/`bloatnet` JSON 与 `MainnetChainConfig`/`SepoliaChainConfig`/`HoodiChainConfig`/`BloatnetChainConfig` 原义，新增 XDC 网络 chainspec JSON（覆盖 `XDPoS`/22 个 fork 字段的 JSON 解码并与 `genesis/*.json`/Go alloc 一致性测试）；`params.NetworkNames` 增加 XDC 网络名映射：chain 50=`xdc`、51=`apothem`、551=`devnet`、5151=`localnet`（唯一且不含 `-` 以兼容 ERA 文件名解析，不得与 ETH `mainnet`/`sepolia`/`hoodi` 重名；在 `Description()`/banner/ERA 文件名中显示这些 XDC 网络名；xdc-geth-audit r19/工作 PR #2395 已确认名称不得含 `-`，否则 ERA 文件名 `network-epoch-root.era1` 会被 `internal/era` 误切分；不移植 xdc-geth-audit 额外的 5551 legacy devnet 配置）；`beacon/params` 的 `checkpoint_*.hex`/`*LightConfig` 仅保留上游非 XDC 路径（XDC 无 beacon 链，不配置 XDC light config）。具体删除清单、flag 与代码落点见 ADR-0008 与 5.5。

#### 5.3.3 executed marker

不移植 `dev-upgrade` 的 per-block executed marker 机制及 `HasExecutedBlock` 兼容 API/archive 节点 marker 淘汰逻辑；XDC 网络 known/已执行语义采用 geth 原生 `HasBlockAndState` 与 snap/pivot/known-block/重组重执行路径，并按 U10/U11/U12 补回归测试（见 5.5.1）。

#### 5.3.4 同步/DB

默认 full sync 与全部历史默认已定；xdc-geth-audit 默认 SnapSync 及有限 history 默认（`StateHistory=90,000`、`TransactionHistory=2,350,000`、`LogHistory=2,350,000`）不照搬；增加显式 datadir 版本门禁测试（仅 XDC 网络）：dev-upgrade DB version 7 与 xdc-geth-audit version 9 均按旧/不兼容库拒绝并提示重新同步（不尝试 in-place 迁移；非 XDC 保留上游低版本自动升级；新分支 `core.BlockChainVersion` 提升为 10，避免与上游 v1.17.11 的 9 同号）；xdc-geth-audit 的 `TrustedSyncCheckpoints`、Apothem required block `83,665,617`（`0x2432…9c3f`）、`--snap.gap-rpc` below-pivot gap proof、`XDC_SNAP_HEAL`、`XdcBulkSyncMode`/`CheckpointSyncNoStateActive`/`XDC_FORCE_FULL_VERIFY` 记为 B 类不移植；`snap` 仅新-新协商、无 snap 对端回退 full sync。XDC fast/snap sync 在 pivot 以下 freezer 的 bodies/receipts 可能写入单字节 `0x00` placeholder 且未移动 block-data tail：`initializeHistoryPruning` 必须接受 nil/单字节 `0x00`，在 `min(frozen, target.BlockNumber)` 以下全为 placeholder 时一次性推进/截断 history tail（`xdcGapFillPlaceholder`/`xdcIsPlaceholderRange`，真实历史仍要求 `prune-history`），backfill 结束时把 tail 移到 `min(frozen, cutoff)`；placeholder 范围用 `AncientRange` 分批（100,000/批）检查并每 8s 记进度，禁止逐条 `Ancient` 扫描（xdc-geth-audit r18/工作 #2393 fixes #2392）；非 XDC 保持上游语义。

#### 5.3.5 账户余额精度与 `uint256` 溢出

保留 dev-upgrade 全链路任意精度 `*big.Int` 余额模型（`StateAccount`/`SlimAccount` 的 `Balance`、`StateDB`/`stateObject` 的 `GetBalance`/`AddBalance`/`SubBalance`/`SetBalance`、journal、`WriteBigInt` 状态编码、state transition、genesis alloc、TRC21 费用记账、reward hooks 与 XDCx/lending）；不得采用 xdc-geth-audit 的 wrapped `*uint256.Int Balance` + `BigBalance` 双轨或只读 `GetBalance()` 低 256 位的路径。必须覆盖超过 `2^256-1` 的账户在 RPC/tracer（`eth_getBalance`/`GetAccountInfo`/GraphQL/prestate；`eth_getProof` 在非 XDC 与 XDC 模式均保留上游路径，XDC 模式需适配任意精度余额/状态编码并回归（见 §5.2.10））、txpool admission（validation/legacypool/blobpool）、gas estimation、`SELFDESTRUCT`/`SELFDESTRUCT6780`、`SetStorage`/对象重建、genesis alloc/reward hooks、EIP-7928 BAL 记录/应用（`BalanceChanges`/`PostBalance`、snap BAL apply）等回归；禁止在 overflow-capable 输入上使用 `uint256.MustFromBig` 导致 panic/截断，并保持 Amsterdam 启用时 BAL 与状态根不分叉。

#### 5.3.6 XDC total difficulty 持久化与回填

上游 geth 已移除 total difficulty（#30744）；本计划的块/模拟 RPC 与 ethstats 保持上游 geth 语义，不恢复 `totalDifficulty` 字段（接受与 dev-upgrade 的差异，记入 §6.3 RPC 差分白名单）。但 XDC 仍需与 dev-upgrade 旧节点通过 legacy `eth/100/165/166` 握手/NewBlock 互操作，旧节点会读取/比较状态包和广播中的 TD，因此仅在 XDC 配置（`IsXDC()`）按 xdc-geth-audit 的结构保留内部 TD 持久化/回填与 `GetTd`（不暴露为 RPC 字段）：

- `core/rawdb/accessors_xdc.go` 提供 XDC `ReadTd`/`WriteTd`（legacy 键 `h + number(8B big-endian) + hash + 't'`）及可恢复的 backfill progress 键与读写；`core/blockchain.go` 的 `GetTd`/`GetTdByHash` 仅 XDC 返回持久化 TD，非 XDC 保持上游无 TD/返回 nil 语义。
- XDC 的 `writeBlockWithState`、side-chain/known-block 路径与 `forkChoiceBeatsHead` 使用持久化 TD（保留 dev-upgrade 的 TD+number 选头/重组规则，不得因上游移除 TD 而改变 XDC 区块哈希/选头/重组）；legacy 握手与 NewBlock 广播按内部 `GetTd` 读取该 TD；块/模拟 RPC 不输出 `totalDifficulty`。
- `NewBlockChain` 为 XDC 启动后台 `xdcTDBackfill`：从 genesis 或已持久化 progress 递增写入所有缺失 TD，O(1) 内存、批量落盘、停止信号可中断、canonical gap 时指数退避（10ms→1min，gap 只记一次 INFO）、reorg 时刷新/重走；anchor TD 缺失时必须回退重新 seed genesis TD（或等待重试），禁止 nil 解引用/启动 panic（r19/work #2394 修复 #2351）；非 XDC 不启动回填、不写 TD。
- 旧 datadir 仍按 §5.3.4 拒绝（v7/v9），不让旧库跳过 TD 读写与校验；RPC/模拟 RPC 不恢复 `totalDifficulty` 见 §5.2.10/§6.3 白名单，U9-2/U11-6/U13-1 的 legacy TD 读写/握手行为按本节，U16-3/U16-5 保持上游无 `totalDifficulty` 输出。
- 回归：TD 读写 round-trip 与 legacy 键格式、缺 TD 时后台补齐/重启恢复、canonical gap 退避与停止、reorg 重走、anchor TD 缺失回退 genesis（#2351）、XDC/非 XDC TD 行为隔离。

#### 5.3.7 激活高度金标准矩阵

将 mainnet/Apothem 当前激活高度固化为配置金标准测试：

- mainnet：V2 `80,370,000`、EIP-1559 `98,800,200`、Cancun `98,802,000`、TIPXDCXMinerDisable `80,370,000`、TIPXDCXReceiverDisable `80,370,900`、TIPTRC21Fee `38,383,838`；`V2Configs[17579700]` 为 `MaxMasternodes=108`、`SwitchRound=17579700`、`TimeoutPeriod=60`、`MinePeriod=2`（`#2778`）；TIPUpgradePenalty/TIPFixedReward/TIPProportionalReward/DynamicGasLimitBlock/TIPBaseFeeBurn 为 nil。
- Apothem：V2 `56,828,700`、EIP-1559 `71,550,000`、Cancun `71,551,800`、TIPXDCXMinerDisable `61,290,000`、TIPXDCXReceiverDisable `66,825,000`、Gas2500x/DynamicGasLimitBlock/TIPFixedReward/TIPUpgradePenalty `83,600,000`、Prague `84,333,000`、TIPProportionalReward `84,733,000`、TIPTRC21Fee `23,779,191`、TIPBaseFeeBurn nil。
- 回归覆盖 XDCx/lending 根校验窗口与 miner-injection tail：mainnet `[80,370,000,80,370,900)`、Apothem `[61,290,000,66,825,000)`。
- 固化 mainnet XDPoS `Epoch=900`/`Gap=450`（`params/config_networks.go` XDPoSConfig）的 E/G 数值。
- `docs/india-repo/xdc-geth-audit-issue.md` 中运维/CLI 相关条目（如 `--xdcmainnet`、`--miner.gaslimit`、`--miner.gasprice 0`、static peers 等）按 `triage.md` 分诊台账记 B 或运维备注；DNS discovery、ERA 仍按 §5.2.9/§5.3.1/U16-8 作为本计划任务。

### 5.4 共识与执行专项

#### 5.4.1 共识包结构

不删除 `consensus/XDPoS/engines/engine_v1`；保留 dev-upgrade 的 `engine_v1`/`engine_v2` 双包结构与 `XDPoS.go` 的 `EngineV1`/`EngineV2` 适配，不采用 xdc-geth-audit 删除 `engine_v1` 后内联 V1 的重构（见决策 5.4.3）。

#### 5.4.2 Gas2500x 真源

Gas2500x 相关行为以 `dev-upgrade` 的提交链（#2516/#2532/#2541/#2549/#2610/#2695/#2682/#2683/#2684/#2685/#2686/#2687/#3060/#2230/#1879/#1880/#1878 等）为唯一移植依据；各 commit 清单已按挂靠单元登记在相关工作包（U2 见 7.3.3、U15 见 7.8.3、U16 见 7.9.1），行为与测试口径如下；xdc-geth-audit 的 Gas2500x 实现存在已确认缺陷（见下），不得从其实现拷贝或反推规则。

- Gas2500x fork switch 与统一 tier 表：新增 `Gas2500xBlock`/`IsGas2500x`；保留上游 `params.InitialBaseFee=1,000,000,000` 不变，新增 XDC 专用基准费常量（12.5 gwei，置于 `params/gas.go` 单一表，不采用 xdc-geth-audit `params/xdc_gas.go` 分叉文件）；`params/gas.go` 统一有序 tier 表 `gasTiers`/`tierGasPrice`/`scaledGasPrice`（Gas50x 50x、Gas2500x 2500x，均从不可变 `common.DefaultMinGasPrice` 派生；移除可变 `common.MinGasPrice`/`common.BaseFee`/`params.SetMinGasPrice50x`，无 node-level knob 可改 floor/`--miner.gasprice` 只影响 miner/oracle）；`BaseFeeForBlock`（XDC 分支：Gas50x 12.5 gwei、Gas2500x 625 gwei；genesis block 0 用 `BaseFeeForBlock(config,0)`）、`BaseFeeForOpcode`（XDC 的 London→EIP1559 窗口固定 12.5 gwei）、`GetGasPriceForTRC21`/`GetGasFee`/`GetGasPrice`/`GetMinGasPrice` 走 tier；共享 `CalcBaseFee`/`VerifyEip1559Header` 按 U2-1 `IsXDC()` 双轨隔离：非 XDC 完整保留上游 v1.17.11 常量、parent 动态公式、校验与调用方；XDC 分支 `CalcBaseFee(config, header)` 调用 `CalcBaseFeeForBlockNumber(config, header.Number)`（入参为待构建/验证块而非 parent，pre-EIP-1559 返回 nil，调用方按 U2-8 适配）；`CheckConfigForkOrder` 拒绝 Gas2500x 生效于 EIP1559 填 header basefee 之前的窗口（保留 sparse/localnet 将 Gas2500x backfill 为 0 时的合法情况）；BASEFEE opcode 使用 `evm.Context.BaseFee`，无 header BaseFee 时回退 `BaseFeeForOpcode`；`eth_simulateV1` 以 `IsEIP1559` gating、非验证块 basefee=0 时 BASEFEE 报 0；`params/forks`/`ActiveForks`/config backfill fields（`Gas2500xBlock`）更新、`chainconfig digest version 2`；txpool 的 promotion/demotion/validation/`TxCost` 使用 next-block `pendingNumber` 与 `pool.currentHead`（避免 reorg 竞争）；测试 `params/gas_test.go`、`consensus/misc/eip1559/eip1559_test.go`、`core/vm/instructions_test.go`、`core/genesis_test.go`、`core/txpool/validation_mingasprice_test.go`、`params/config*_test.go`、`params/forks/forks_test.go`。
- 网络调度与 genesis 同步：当前 dev-upgrade 值：Apothem `Gas2500xBlock=83,600,000`、devnet `50,000`、Localnet `10`、mainnet nil；`genesis/devnet.json` 与 `genesis/testnet.json` 必须与 config 同步（当前分别为 50000、83600000）；补 config/genesis 同步与 schedule 测试。
- tier fork 触发 floor 清扫：head reset 后比较新旧 pending 块 floor，tier 上升时 `raisedGasPriceFloor` 找出上涨并 `sweepUnderpriced` 从 pending+queue 删除低于新 floor 的非 special 交易（queue 也必须扫以免 promote 回流）；special 交易豁免；price heap 一次计费而非逐个；补齐 `legacypool_test.go` 599 行回归（含 pendingNonces 修复、queue 清扫、special 保留）。
- 本地 tracker floor 一致性与 journal replacement：`locals.TxTracker`：`TrackAll` 处理 replacement 时移除被替换交易（按 pool 权威/替换规则），避免旧交易在 journal rotation/load 复活；`recheck` 对低于当前 `TxPool.MinGasPrice()`（next-block floor）的本地交易 hold-back（`numBelowFloor`、`ErrUnderMinGasPrice` 非临时拒绝），保留 tracked 供 reorg/set-head 降 floor 后恢复；special 豁免；相关 `locals/tx_tracker_test.go`/`locals/errors_test.go`/`txpool_test.go`。
- tip ceiling 与 miner 启动错误处理：XDC 分支（`IsXDC()`）启用 `legacypool.defaultMaxTip=50,000 gwei`（80×625 gwei，非 XDC 保持上游无该 ceiling 行为）；XDC 分支的 `sanitize()`/`Init()`（含 `--txpool-pricelimit`）与 `SetGasTip` clamp 到该 ceiling；`eth/api_miner.go` `miner_start` 不得丢弃 `SetGasTip` 错误（向上返回）；`miner/worker.go` 更新；`legacypool_test.go`/`api_miner` 测试。
- gasprice oracle 最大价格：XDC 网络默认 `MaxPrice=25,000 gwei`（40×625），由 U16-8 `cmd/utils.SetEthConfig` 的 `applyXDCDefaults` 按 `IsXDC()` 写入；共享 `eth/gasprice.DefaultMaxPrice` 保留上游 `500 gwei`，非 XDC 不变；`eth/ethconfig.Config.MaxPrice` 随 XDC 默认同步；`gasprice_test.go`。
- RPC 全局交易费用上限：XDC 网络默认 `RPCTxFeeCap=50`（50 XDC），由 U16-8 `cmd/utils.SetEthConfig` 的 `applyXDCDefaults` 按 `IsXDC()` 写入；共享 `eth/ethconfig.Defaults.RPCTxFeeCap` 保留上游 `1`，非 XDC 不变；测试 RPC fee cap 行为。
- 默认 max fee cap 按下一块计算：`internal/ethapi/transaction_args.go` 默认 fee cap 以 next block 的 `BaseFeeForBlock(head+1)` 计算（避免跨越 tier 切换时 2×head.BaseFee 低于目标块 baseFee）；`transaction_args_test.go` 回归。
- bind v2 默认 fee cap 下限：`accounts/abi/bind/v2/base.go` 默认 max fee cap 以节点 gas price（next-block tier 价）为下限；`base_test.go` 回归（geth 的 bind/v2 需保留该适配）。
- miner pending min tip：`miner/worker.go` 集中 `pendingMinTipForHeader(minGasPrice, baseFee)=max(minGasPrice-baseFee,0)` 与 `pendingFilterForHeader`（含 Osaka `GasLimitCap` 分支）；覆盖 no-baseFee/边界相等/减法路径/Osaka 分支/txpool-backed 边界选币测试 `worker_test.go`。
- 零 tip 准入与价格下限默认值：XDC 网络默认 txpool `PriceLimit=0`（共享 `legacypool.DefaultConfig.PriceLimit` 保留上游 1，由 U16-8 的 `applyXDCDefaults` 按 `IsXDC()` 生效）允许零 tip 交易并以 `GetMinGasPrice` 保底；`legacypool.sanitize()` 在 `IsXDC()` 时必须允许 `PriceLimit=0` 不清零/不改回 1（非 XDC 仍保持上游 `<1` 回落 1 校验），并补 `legacypool.New` 后仍为 0 的回归；`validateTxBasics`/`Pending()` 使用 `GasTipCapIntCmp`/`EffectiveGasTipIntCmp` 一致语义；移除测试全局 `common.MinGasPrice` 篡改；`cmd/XDC` 删除 checkpoint 处重复 `SetGasPrice`，保持 `--txpool-pricelimit` 与 `--miner.gasprice` 独立且 RPC `miner_setGasPrice` 不被 checkpoint 回退。
- 分层 gas price 文档：移植 `docs/solidity.md` 的分层 gas price 说明（含 Gas50x/Gas2500x 与 EIP-1559 base fee 关系）。
- EVM 路由 special tx gas 检查：特殊交易发往 BlockSigners/Randomize 时，除 `TIPSigning` 激活下走 `ApplySignTransaction` 的 sign route 外，均与普通交易共享 intrinsic gas 与 Prague calldata floor 数据检查，跳过检查仅限 sign route；零 gas price 豁免保留；导出 sign route predicate 供 core/state_processor 与 txpool 共用；拒绝空 authorization list 的 special set-code 交易；测试 `validation_special_tx_test.go`/`validation_creation_test.go`/`validation_setcode_test.go`/`state_processor_test.go`。

- xdc-geth-audit Gas2500x 已确认缺陷（禁止照搬）：
  - 无 `raisedGasPriceFloor`/`sweepUnderpriced`：tier 上升后旧价 pending/queue 交易滞留、卡住 pendingNonces 且无法被挖；
  - 无 `pendingMinTipForHeader`/`pendingFilterForHeader`；miner 默认 `GasPrice=1e6 wei`、txpool 默认 `PriceLimit=1`，默认会跳过 625 gwei 零 tip 交易（dev-upgrade 为 1 wei / 0）；
  - `locals.TxTracker` 无 below-floor hold-back/`numBelowFloor`，会反复重提低于 625 gwei 的本地交易并被 `ErrUnderMinGasPrice` 拒绝；replacement 未清理/journal 旋转问题；
  - floor/tip 豁免仅 `KnownSpecialCall()`（按 selector），而 dev-upgrade 为 `IsSpecialTransaction()`（任意发往 BlockSignersBinary/RandomizeSMCBinary 的交易）；
  - `eth/gasprice.DefaultMaxPrice=500 gwei`、`ethconfig.RPCTxFeeCap=1`（未随 Gas2500x 提升）；
  - `consensus/misc/eip1559.CalcBaseFee` 以 parent 为入参并在内部 +1（XDC 分支 `XDCBaseFeeForBlock`），与 dev-upgrade 的 `CalcBaseFee(config, header)`/`CalcBaseFeeForBlockNumber` 块号语义不一致，tier 激活块边界会偏一块；
  - 使用 `params/xdc_gas.go` 独立 `XDCBaseFeeForBlock`/`XDCBaseFeeForOpcode` 分叉实现而非 dev-upgrade `params/gas.go` 单一 tier 表。

计划对上述 XDC 规则采用 xdc-geth-audit 的隔离结构：共享包常量、全局默认、上游公式与解析保持上游 v1.17.11 不变，仅在 `IsXDC()` 分支填入 dev-upgrade 的数值与语义；非 XDC 保持上游默认与测试。所有对应项均按上述 dev-upgrade 提交与行为口径实现并写回归断言，避免把上述缺陷带入新树。

#### 5.4.3 共识/引擎

保留 dev-upgrade `engine_v1`/`engine_v2` 独立包（不采用 xdc-geth-audit 内联 V1）；V1/V2 pre-EIP-1559 header 必须拒绝非 nil `BaseFee`（dev-upgrade 在 V1/V2 均调用 `eip1559.VerifyEip1559Header`；覆盖 mainnet/BASE 范围 `≤80,370,000`/`80,370,001–98,800,199` 与 Apothem `≤56,828,700`/`56,828,701–71,549,999` 测试）；专用 V1 hook `eth/hooks/engine_v1_hooks.go` 与 V2 hook `eth/hooks/engine_v2_hooks.go`（V1 cache-first reward signer 路径，不采用 xdc-geth-audit raw-DB 读取）；XDC-12 parole 去重规则为 `(signer, signed-block-hash)` 每对仅计一次、由 `TIPUpgradePenaltyBlock` 统一 gating（无独立 dedup fork；Apothem 83.6M 后、尤其 86,337,900 后首个差异 epoch-switch 回归）；side block at/below committed block 必须 `errSideChainBelowFinality` 拒绝（非 xdc-geth-audit child quota）；regular import strict `fullVerify`、reorg/side-chain 路径 `false`、Apothem V1 强制 `false`（xdc-geth-audit bulk-sync/CheckpointSyncNoState 放宽不照搬）；`TIPValidatorOrderBlock` 与 `TIPFoundationWalletBlock` 字段/实现/默认 nil 完整保留；不引入 xdc-geth-audit `ParoleDedupBlock`/`ValidatorOrderBlock` placeholder；注意 xdc-geth-audit r19 `cad5b9fc2`（work #2396/fixes #2349）新增“非 mainnet 50/Apothem 51 的 V2 块若 QC round 高于 head，可在更短分支替换 head”的 devnet fork-choice 规则，dev-upgrade 基线无此规则，登记为新增候选 C-065 单列报批，批准前不实现、不改变 `forkChoiceBeatsHead` 既有 TD+number 规则。

#### 5.4.4 挖矿/出块

`params.XDCGenesisGasLimit = 42,000,000`、XDC 网络默认 `GasCeil = 42,000,000`、`GasPrice = 1 wei`、txpool `PriceLimit = 0`（均由 U16-8 的 `applyXDCDefaults` 按 `IsXDC()` 生效；共享 `miner.DefaultConfig` 保留上游 `60M`/`1e6 wei`、`legacypool.DefaultConfig.PriceLimit` 保留上游 1）；`--targetgaslimit 420000000` 公开网络目标与 mainnet/Apothem 1/1024 gas-limit 边界测试；`DynamicGasLimitBlock`（Apothem 83.6M）前后 `CalcGasLimit(parent, GasCeil)` 与 static `GasCeil` 行为；V1 header 不做 gas-limit 检查（V2 做）；不引入 xdc-geth-audit `XdcWorker`/`BlockVoteGasCap`。

#### 5.4.5 费用归属/燃烧

`TIPBaseFeeBurnBlock` 规则为从 `max(TIPBaseFeeBurnBlock, TIPTRC21FeeBlock+1)` 起 owner 仅记 `gasUsed × max(gasPrice - baseFee, 0)`、base-fee 部分不记/燃烧；pre-EIP-1559 header 非 nil `BaseFee` 时以 `rules.IsEIP1559` gating 扣减（不能改用 `IsLondon && BaseFee != nil`）；配置校验要求声明 `TIPTRC21FeeBlock`/`Gas50xBlock` 与系统地址；`eth_getTokenStats` 的 `v2.burned` 供应统计纳入；devnet `TIPBaseFeeBurnBlock=1,782,900`、mainnet/Apothem nil 现状。

#### 5.4.6 Foundation wallet 轮换

完整移植 `TIPFoundationWalletBlock`、`IsTIPFoundationWallet`、`FoundationWalletAddrAt`、`XDPoSConfig.NewFoundationWalletAddr`、历史拼写 `foudationWalletAddr` 兼容、startup 校验（scheduled 时 new 非零且与旧地址不同、不得早于 `TIPProportionalRewardBlock`）、V1/V2 reward hooks 与 `GetVotersRewards` 使用 `FoundationWalletAddrAt`、首个 at/after fork checkpoint 付新地址、JSON 解析/序列化与旧键拼写兼容测试（按决策 5.3.2 去掉 presence/回填逻辑）；mainnet/Apothem/devnet/localnet 当前 nil 且无 new 地址。

#### 5.4.7 Gas2500x/txpool

floor 豁免按 `IsSpecialTransaction()` 任意发往 `BlockSignersBinary`/`RandomizeSMCBinary` 的交易（不是 xdc-geth-audit 的 selector-only `KnownSpecialCall`）；head reset 时 `raisedGasPriceFloor`→`sweepUnderpriced`；`TxPool.MinGasPrice()`、`TxTracker.recheck` 的 `numBelowFloor`/below-floor 保留不重提、`IsTemporaryReject` 不把 `ErrUnderMinGasPrice` 当临时拒绝；`pendingFilterForHeader`/`pendingMinTipForHeader` 使默认 1 wei 在 625 gwei 时 minTip=0、可选中零 tip 交易；devnet `Gas2500xBlock=50,000` 与各测试用例口径。

#### 5.4.8 EIP-1559

保留上游 `params.InitialBaseFee=1,000,000,000`；XDC 基准费常量（12.5 gwei）与 `BaseFeeForBlock`/`BaseFeeForOpcode` 的 XDC 分支放在 `params/gas.go`（含 genesis block 0 默认与 Gas2500x at 0 的 625 gwei）。共享 `eip1559.CalcBaseFee`/`VerifyEip1559Header` 采用按 `IsXDC()` 的隔离双轨：

- 非 XDC（`!IsXDC()`）：完整保留上游 v1.17.11 行为——`CalcBaseFee(config, parent)` 的 parent 入参、动态公式与所有调用方不变；`VerifyEip1559Header` 保留 `IsLondon`/elasticity gas-limit 校验、parent BaseFee 预检与动态 expectedBaseFee；
- XDC（`IsXDC()`）：按 dev-upgrade 口径——`CalcBaseFee(config, header)` 把入参当待构建/验证块并调用 `CalcBaseFeeForBlockNumber(config, header.Number)`（pre-EIP-1559 返回 nil）；`VerifyEip1559Header` 显式校验：`!IsEIP1559(header.Number)` 时 `header.BaseFee` 必须为 nil、EIP-1559 生效时 `header.BaseFee` 必须非 nil、`parent != nil && IsEIP1559(parent.Number) && parent.BaseFee == nil` 拒绝 `parent header is missing baseFee`、`header.BaseFee` 必须等于 `CalcBaseFeeForBlockNumber(config, header.Number)`；`eip1559.VerifyEip1559Header` 不额外加入 gas-limit 检查（保持 dev-upgrade：V2 在 `engine_v2/verifyHeader.go` 单独调用 `VerifyGaslimit`，V1 不校验；不得照搬 xdc-geth-audit 的 `IsLondon`/elasticity 或 XDC 分支内 gas-limit 差异）。
`CalcBaseFee`/`VerifyEip1559Header` 的所有调用方逐一核对：XDC 调用方传待构建/验证块或直接走 `BaseFeeForBlock`/`CalcBaseFeeForBlockNumber`，非 XDC 调用方继续传 parent，不得偏移一块；补 XDC pre-EIP-1559 BaseFee/tier 边界与非 XDC 上游 `eip1559_test.go` 回归。state-transition 规则按 `IsXDC()` 分支：XDC 用 `rules.IsEIP1559` gating fee-cap 校验、256-bit fee 字段边界、pre-EIP-1559 拒绝 `AccessList`、`effectiveTip` 扣减；非 XDC 保持上游 state-transition 语义。XDC 分支的 RPC 公式按 dev-upgrade：`eth_gasPrice` 用 `BaseFeeForBlock(head+1)`、`eth_feeHistory` 仅 `IsEIP1559(blockNumber+1)` 填 `nextBaseFee`、pending tx RPC 用 `CalcBaseFeeForBlockNumber(nextNumber)`、`setFeeDefaults` 以 `IsEIP1559(head.Number)` 与 `tip + 2×BaseFeeForBlock(head+1)`、`eth_simulateV1` 以 `IsEIP1559(header.Number)`/`CalcBaseFee(config, header)`、gas-price oracle 在 `head.BaseFee==nil` 时 clamp 到 `GetMinGasPrice(head+1)`、`GetGasPriceForTRC21` 在 `TIPTRC21FeeBlock==nil` 返回错误；非 XDC 保留上游 RPC 公式/字段。上游 geth 已有 `eth_baseFee`（`internal/ethapi.EthereumAPI.BaseFee`）：XDC 模式保留该上游方法并按 XDC 的 `BaseFeeForBlock`/`CalcBaseFee` 语义返回下一块 base fee（非 XDC 保持上游公式），不得隐藏或负向断言不存在，并补 XDC/非 XDC 回归（避免 nil deref）。

#### 5.4.9 Gas tier 双轨调用点

所有 XDC gas tier/txpool/miner/GPO 行为以 U2-1 `IsXDC()` 门控，非 XDC 走上游 v1.17.11 路径，不得全局启用：

- XDC 分支启用：`raisedGasPriceFloor`/`sweepUnderpriced`、`TxTracker.recheck` 的 below-floor hold-back/`numBelowFloor`、`pendingMinTipForHeader`/`pendingFilterForHeader`、`TxPool.MinGasPrice()`、`GetGasPriceForTRC21`/`GetGasFee`/`GetGasPrice`/`GetMinGasPrice`、txpool `defaultMaxTip`/`PriceLimit=0` 默认、GPO `MaxPrice=25,000 gwei` 与 `RPCTxFeeCap=50` 默认；`params/gas.go` 的 XDC tier helper 仅由 XDC 分支调用（或入口按 `IsXDC()` 分流到上游等价行为）。
- 非 XDC 分支：保持上游 txpool/miner/gasprice/ethapi 路径，不执行 floor 清扫、tracker hold-back、XDC tier、XDC tip ceiling 或 XDC GPO/RPC fee cap 默认值。
- 接线点清单：`params/gas.go`、`core/txpool/legacypool/{legacypool,validation}.go`、`core/txpool/locals/tx_tracker.go`、`miner/worker.go`、`eth/gasprice/{gasprice,feehistory}.go`、`eth/ethconfig/config.go`、`internal/ethapi/{api,transaction_args}.go`；每个接线点至少补 XDC/非 XDC 双配置回归（默认值、无 floor 清扫/hold-back、上游公式/GPO/RPC cap 行为）。

### 5.5 不移植机制

以下 `dev-upgrade` 或 xdc-geth-audit 中的机制/能力明确不移植（不移植 package 清单见 §4.5，此处不列 package），不进入实施 commit 清单；其行为由对应替代路径/回归测试覆盖：

#### 5.5.1 executed marker

dev-upgrade per-block `executed marker`（#2566 引入、`e2a3234a87`/#2748 淘汰调整）见决策 5.3.3；不新增 marker rawdb key/API，不进入实现任务清单，仅保留 geth 原生 known-block/同步/重组回归；同步按 U1-5 不移植 ADR-0001 并删除 `GLOSSARY.md` 的 `executed marker` 词条与全部三处 ADR-0001 `_See_` 引用。

#### 5.5.2 XDC-29 `BlockChain.Rollback`（`46b7eec8cd`）

geth 已删除该 API，不单独移植；若测试夹具 reintroduce rewind，沿用 marker 先验证后批量落盘语义。

#### 5.5.3 XDC-23/24（`57205e1ebb`）与 XDC-25（`8fde284dcb`）自研自动修复/自动 reset 旧实现

按决策 5.3.2 删除自研 startup repair、自动恢复和自动 reset 路径，不单独移植旧实现；由 U4-4 的明确报错/提示重新同步行为替代并记录 B 类理由。

#### 5.5.4 genesis/chainconfig 回填、水合与旧配置恢复机制

dev-upgrade 的 `params/config_backfill.go`/`config_backfill_generated.go`/`config_backfill_generator.go`/`config_backfill_generate.go`/`config_backfill_fields.json`、`jsonFieldPresence`/`CloneForBackfill`/缺字段水合、`params/config_compat.go`/`CheckCompatibleWithXDPoSRound`、rawdb override marker/内置漂移采纳/legacy same-hash override 迁移、自研启动 Facts→Decision 路由（package 见 §4.5）、`core/genesis_load.go`/`genesis_recovery.go`/`genesis_setup.go`、`core/chainconfig_equal.go` 及自动 genesis state 恢复/缺配置修复/bad head 自动 reset 旧实现均不移植（决策 5.3.2 与 ADR-0008）；由 U2-6（删除回填/兼容双轨，CheckCompatible 并入 geth 主干）、U4-3（geth `SetupGenesisBlock`/`LoadChainConfig`，删除 startup/override marker）、U4-4/U4-5（缺配置/坏 state 明确报错重新同步；`--allow-builtin-config-override` 仅 deprecated 解析、无 override 行为）替代；仅保留旧 JSON key 只读兼容（`foudationWalletAddr`、`SwitchEpoch`、`tipUpgradeRewardBlock`→`TIPFixedRewardBlock`）和完整配置校验。

#### 5.5.5 旧 datadir 就地迁移与自动坏块删除

不移植 dev-upgrade DB version 7/9 就地升级或自动修复路径；XDC 打开旧/不兼容 DB 明确拒绝并提示重新同步（U11-3/U4-4）。`--delete-all-bad-blocks` 整条功能不移植：删除 flag、`ethconfig.Config.DeleteAllBadBlocks`、`eth.New` 的 `rawdb.DeleteBadBlocks` 调用及无引用的 `rawdb.DeleteBadBlocks`（U4-4/U16-8）。

#### 5.5.6 XDC-16 client 侧 legacy NodeData fast sync（`e33b72dbc9`）

不保留 legacy NodeData fast sync 模式（状态同步改用 snap；gap pivot 状态按决策 5.2.3 以 snap root-wise 获取，`SetPivotBlock`/`--fastsyncpivot*` 映射 snap pivot 覆盖，见 U12-5/U12-11）；原 `>MaxStateFetch` oversized 响应拒绝/丢弃 peer 与 connected attempts 计数不适用新栈，按 `triage.md` 分诊台账记 B，在 U12-7 与 U1 变更记录说明（仅保留服务端 legacy NodeData handler 协议兼容与 pathdb 服务限制）。

#### 5.5.7 旧 P2P 版本能力

删除 dev-upgrade 的 `XDC164`；不实现、不广告 `XDC167–XDC171`；不采用 xdc-geth-audit 的 `XDPOS2=100`/`XDPOS2RID=101` 与 `ETH63` 广告、`UseXDCPing` discv4 布局或 XDC164 之外的扩展能力（见决策 5.2.1、§5.5.12、决策 5.2.9）。

#### 5.5.8 旧 NAT-PMP 语义

dev-upgrade `1cd200b378` 的旧 `AddMapping` 语义不移植，保留上游 v1.17.11 `#26359` 的 `(uint16, error)` 与路由器分配备用端口语义，仅记录差异（见决策 5.2.8）。

#### 5.5.9 旧日志索引实现

不移植旧日志索引实现（package 见 §4.5）、dev-upgrade `eth/bloombits.go`、`core/chain_indexer.go`、`ServiceFilter` 与旧 bloom index 逻辑，以及未被引用的基线 `core/filtermaps` 副本；`eth_getLogs`/`eth_newFilter` 采用上游 `core/filtermaps` 日志索引（保留上游 `eth/filters` 与 `internal/ethapi/backend.go` 接口，除 XDC 必需的 `XDCxService()`/`LendingService()` 与 `GetEVM(..., XDCxState, ...)` 扩展外）；仓库内 `eth/filters` 仍须保留 XDC-15 订阅隔离与 `hasXDCPrefix`/`decodeAddress`（xdc 前缀地址解析），并补日志查询结果等价回归与 legacy 协议（XDC100/165/166）bloom receipt 生成测试（见 U16-11）。filtermaps checkpoint/索引窗口按 issue #3123 与 xdc-geth-audit r17（工作 #2391）重构：`core/filtermaps/checkpoints.go` 保留上游 ETH mainnet/sepolia/hoodi 嵌入集合，并生成/嵌入 XDC mainnet/Apothem checkpoint（单独作为 U16-15 任务/commit，由完整索引构建导出，不得以 ETH checkpoint 替代）；无匹配/早于最低 checkpoint 时新增 `Config.HistoryWindowStart`（见 U16-11）把 `IsXDC()` 链起始索引块设为 `max(historyCutoff, head - History)`，`history=0`/`--history.logs=0` 仍从 genesis；head rendering 缺 receipts 时以可识别 `errReceiptsNotFound` 返回并在 `receiptsRetryDelay`（默认 1 分钟，测试可缩短）后等待 target 变化重试，不再因缺 receipts 永久 disable indexer（其他错误仍 disable）；checkpoint 导出按 #3275 加固（临时文件写入、fsync 后原子 rename、保留目标文件权限/新文件 0600、失败不推进 `lastFinalEpoch`、仅在 finality 目标变化时重试；local value base 下禁止导出并告警）；XDC 日志索引保持 opt-in（`LogNoHistory=true`；`--history-logs`/`--history-logs-disable`/`--history-logs-export`；`--history-logs=N` 须配合 `--history-logs-disable=false` 启用，`--history-logs=0` 从 genesis 索引，禁用用 `--history-logs-disable`；pending logs 返回 `-32602`；首次启动后台清理 legacy bloom index）；`historyCutoff`/`LocalBase` fallback 与 `eth/filters` chain-view 保护沿用 geth 上游实现并补 XDC 回归（对应 issue #3123 C3/C4/C5/C6 与 S2，见 U16-11）。

#### 5.5.10 旧配置 RPC 与自身 IPC dial

`XDPoS_getConfig`（其专用 package 见 §4.5）、web3ext `getConfig` 映射不移植，由 XDC 适配的 geth `eth_config` 替代；`internal/ethapi` 对自身 IPC 端点的拨号路径不移植（见决策 5.2.5、U16-4、U16-12）。

#### 5.5.11 旧 clique 行为

dev-upgrade `consensus/clique` 的旧 `Seal` 与 2018 `masternodes` 热修不移植，保留上游 `consensus/clique` 及 XDPoS 自定 `SignerFn` 适配（见 U5-1）。

#### 5.5.12 xdc-geth-audit 专有机制与扩展 API

不移植 `TrustedSyncCheckpoints`、Apothem 硬编码 required block、`--snap.gap-rpc`/below-pivot gap proof、`XDC_SNAP_HEAL`、`XdcBulkSyncMode`/`CheckpointSyncNoStateActive`/`XDC_FORCE_FULL_VERIFY`、`XdcWorker`/`BlockVoteGasCap`、`xdc_getStateHealStatus`/`eth_getStateHealStatus`、`ParoleDedupBlock`/`ValidatorOrderBlock` placeholder、privacy/环签名 precompile、`xdc_*` 命名空间、XDCx/lending RPC 命名空间、`XDPoS_propose`/`XDPoS_discard`/`XDPoS_getMasternodes`、`FAST_SYNC_PENDING`/eth_syncing network-tip（`1a9d68d05`/`283c7c180`）、`d5340e2e0`（propose/discard 认证）、`6cef6a2b0`（删除含私钥的 xdc config）等（详见 `triage.md` xdc-geth-audit 提交分诊与落点登记与第 5 节混合网络相关决策（5.3.7、5.2.9、5.2.10、5.3.4、5.3.5、5.4.3–5.4.8））。

#### 5.5.13 旧 `trie/triestate` 与 `beacon/types/update.go`

不移植 `trie/triestate/state.go`：其 `triestate.Set` 已被上游 `triedb.StateSet`（`triedb/states.go`，含 `AccountsOrigin`/`StoragesOrigin`）替代；`core/state` 的提交适配使用 `triedb.Update(..., *triedb.StateSet)`，XDCx/lending trie 提交时保持 `states=nil`（见 U11-4）。不移植 `beacon/types/update.go`：dev-upgrade 该文件无外部引用，上游 `v1.17.11` 的 `beacon/types/light_sync.go` 已定义新的 `LightClientUpdate`/`UpdateScore`，移植旧文件会产生同名类型冲突；XDC 无 beacon 链，保留上游非 XDC beacon 路径。

## 6. 执行方案

### 6.1 执行基线、分支与步骤

- 分支：集成分支和 worktree 均为 `new-xdc`，只接收快进合并（`git merge --ff-only`），不在其上直接提交
- 合并与推送
  - 每单元从 `new-xdc` 拉本地 `new-xdc-<unit>`
  - 过门禁后先 `git rebase new-xdc` 同步（如需要）
  - 再用 `git merge --ff-only` 合入 `new-xdc`（保持线性历史）
  - 推送 `gzliudan/new-xdc`
- 特性分支仅留本地，不创建 GitHub PR

### 6.2 工作包

按依赖顺序实施“基线/工程 → common/params/类型/创世 → 共识引擎 → contracts/XDCx/执行 → hooks/BFT/miner/backend 接入 → 状态库/同步 → P2P/txpool → RPC/CLI”。以下 16 个单元是唯一任务/分支/评审边界，每单元只合入一次。

| 单元 | 本地分支      | 前置依赖                   | 子计划                                             |
| ---- | ------------- | -------------------------- | -------------------------------------------------- |
| U1   | `new-xdc-u1`  | 无                         | [`u01-baseline.md`](u01-baseline.md)               |
| U2   | `new-xdc-u2`  | U1、U3（common/types）     | [`u02-params.md`](u02-params.md)                   |
| U3   | `new-xdc-u3`  | U1                         | [`u03-common-types.md`](u03-common-types.md)       |
| U4   | `new-xdc-u4`  | U1、U2、U3                 | [`u04-genesis.md`](u04-genesis.md)                 |
| U5   | `new-xdc-u5`  | U1、U2、U3、U9、U7         | [`u05-consensus.md`](u05-consensus.md)             |
| U6   | `new-xdc-u6`  | U5、U8、U10                | [`u06-node-hooks.md`](u06-node-hooks.md)           |
| U7   | `new-xdc-u7`  | U9                         | [`u07-xdcx-state.md`](u07-xdcx-state.md)           |
| U8   | `new-xdc-u8`  | U1、U2、U3、U5、U7、U9     | [`u08-contracts-xdcx.md`](u08-contracts-xdcx.md)   |
| U9   | `new-xdc-u9`  | U1、U2、U3                 | [`u09-execution-base.md`](u09-execution-base.md)   |
| U10  | `new-xdc-u10` | U1、U2、U3、U5、U7、U8、U9 | [`u10-execution-state.md`](u10-execution-state.md) |
| U11  | `new-xdc-u11` | U8、U10                    | [`u11-statedb.md`](u11-statedb.md)                 |
| U12  | `new-xdc-u12` | U5、U11                    | [`u12-sync-backfill.md`](u12-sync-backfill.md)     |
| U13  | `new-xdc-u13` | U6                         | [`u13-legacy-p2p.md`](u13-legacy-p2p.md)           |
| U14  | `new-xdc-u14` | U6、U13                    | [`u14-xdc172-p2p.md`](u14-xdc172-p2p.md)           |
| U15  | `new-xdc-u15` | U6、U10、U14               | [`u15-txpool.md`](u15-txpool.md)                   |
| U16  | `new-xdc-u16` | U1–U15                     | [`u16-rpc-cli.md`](u16-rpc-cli.md)                 |

### 6.3 验收门槛与合并顺序

验收分三层：“提交门禁”（每 commit）、“单元退出验收”（各 U# 合入 `new-xdc` 前）与“milestone 验收”（全局，允许先合并实现、合并后完成）：

#### 6.3.1 测试

- 修改文件后跑 `gofmt -s -w`/`goimports -w`
- 逐 commit 跑 `make all` → `make generate` → `make tidy` → 树净 → `make lint` → `go vet ./...` → `make test`（涉及并发/共识/txpool/RPC 的改动补定向 `-race`）

#### 6.3.2 单元验收

- race 门禁：至少执行 `make race-test`（CI 同款重点包），涉及 sync/txpool/RPC/consensus 的单元补对应包 `-race`；milestone 前执行 `make race-test-full` 或与 `.github/workflows/ci.yml` 一致的 race shard 矩阵并留档。
- 分诊复核（增量）：按 `triage.md` 登记的 384 个非 geth 提交（378 历史 + r16–r20 增量 6，已按最新原则重分诊）完成所涉主题 A/B/C/M 归类并归档；U16 前完成全部 384 提交归类清单（逐提交给出 A/B/C/M 及依据），无归属主题不得通过评审。显式锚点：`F-2026-19638`（`0049213c8`/`1e73ee008`）须显式判定；`6ea6fb61d`、`69532baf0`、`0b7f63669` 须显式归属；`9074a6b0d6`/`35a5a97b88` 按 U16-12 记 A；`FAST_SYNC_PENDING`/eth_syncing network-tip（`1a9d68d05`/`283c7c180`）、`d5340e2e0`、`6cef6a2b0` 记 B 并登记 5.5。
- xdc-geth-audit 差异/缺陷对照（增量）：本单元涉及的 `docs/india-repo/xdc-geth-audit-issue.md` 条目须有对应 dev-upgrade 测试/验收项；xdc-geth-audit-only 机制按 `triage.md` 记 B；全量 issue 清单对照与 mainnet/Apothem 创世 full replay 归 milestone 验收。
- XDC 独有项完整性门禁（按相关单元完成时，覆盖 U1–U16）：按第 5 节决策（22 个 fork switch 与 XDPoSConfig 字段、`XDPoS_*`/`eth_*` 方法全集与 `eth_config`、CLI flag、地址前缀 ADR-0009、genesis/chainconfig、Amsterdam/EIP 与 misc 回归、filtermaps/`eth_getLogs`、XDC 网络资源/工具/ERA、XDC-* 回归条目）逐项有专项测试并归档；XDC-16 等 B 类不适用项记录在案（U12-7 不设专项测试）。
- Gas2500x 回归门禁（按相关单元完成时 U2/U10/U15/U16，U16 前齐备）：按决策 5.4.2 覆盖对应测试与 dev-upgrade 真源值断言；XDC 分支不得沿用 xdc-geth-audit 缺陷实现（如 `KnownSpecialCall`、父块语义 `CalcBaseFee`），非 XDC 共享默认仍保留上游 `DefaultMaxPrice=500 gwei`、`RPCTxFeeCap=1`、`PriceLimit=1`。

#### 6.3.3 milestone 验收

- 全量 xdc-geth-audit 差异/缺陷对照：`docs/india-repo/xdc-geth-audit-issue.md` 中每条与 dev-upgrade 行为相关的条目都有对应测试/验收项（按第 5 节对应决策）；xdc-geth-audit-only 机制按 `triage.md` 记 B；mainnet/Apothem 从创世 full replay 后逐段对比哈希/状态根/收据根；384 个非 geth 提交分诊清单完成归档且所有 A 项有对应回归测试（候选 C-065 未批准则不实施并记录）。
- 同步/回放：mainnet 与 Apothem 至少各完成一次从创世 full sync/回放，覆盖 V1→V2 切换、历史余额旁路命中窗口（9073579–9147459）、EIP-1559 激活、XDCx/lending 历史校验窗口、V2 epoch switch、Apothem 83.6M 后 XDC-12 parole 规则；逐段对比区块哈希/状态根/收据根与 dev-upgrade。
- 同步快捷路径与互操作矩阵：snap sync 全链路（`snap/1`/`snap/2`、`resolveSnapV2`、gap/reward-gap、below-pivot、失败回退 full sync、历史回填至 genesis、gap 快照持久化/修复/reorg clamp、pivot 前后 epoch switch）；版本协商（新↔dev-upgrade XDC166、新↔v2.9.x–v3.0.0-testnet-2 XDC165、新↔v2.7.x/v2.8.x XDC100、新↔新 XDC172，广告不含 XDC164/XDC167–171）；与 dev-upgrade 混合网络（XDC100/165/166 握手与并发请求、dispatcher/downloader 守卫、区块/交易/BFT/ForkID/ENR）；新↔新混合网络（XDC172 握手、无 bloom/部分收据、BAL/cells、`0xe3/0xe4` Order/Lending、0x01/0x07、snap、同步回放）；新↔新/新↔旧异构 peer 下载与状态同步。
- RPC 差分：对比 `XDPoS_*`/`eth_*` 方法名、错误与响应 JSON，做全量方法名正/负向断言（不含 `xdc`/`XDCx`/`lending` 命名空间；`eth_protocolVersion`=172；新增 XDC 适配 `eth_config`；`eth_baseFee` 保留上游方法并按 XDC base fee 语义适配）。预期差异白名单：debug/downloader 上游签名差异（`GetBadBlocks(ctx, file)`、`AccountRange` 返回 `state.Dump`、`StorageRangeAt(blockNrOrHash)`、`NewDownloaderAPI(d, chain)`）、地址前缀 ADR-0009 差异（默认模式 map 键/错误与日志地址为 `0x`，错误文本/日志不逐字断言，`--enable-xdc-prefix` 恢复 `xdc`，CLI 文本经 `XDCHex()` 保留 `xdc`，`docs/xdc/txpool/*` 同步更新）及 XDC 模式 pending logs `-32602`（dev-upgrade 支持 pending logs，见 §5.5.9/U16-11；`eth_getLogs`/`eth_newFilter`/`eth_getFilterLogs`/`eth_subscribe("logs")` pending 标签正/负向断言），对照前须核对共享 `rpc/types.go` 默认上游解析（`safe` 接受、`Earliest=-5`、仅 hex、空对象拒绝）及非 XDC 上游测试，以及启动时设置的 `rpc` XDC 解析模式（拒绝 `safe`、接受 decimal/`committed`/空对象）按 5.2.10 做正/负向断言，上游-only RPC 在 XDC 模式保留并按 XDC 状态/txpool 语义适配（不做隐藏/负向断言）；`eth_feeHistory` blob 字段、`eth_blobBaseFee`、`RPCMarshalHeader` 扩展字段按 5.2.10/U16-3/U16-5 处理，非 XDC 保持上游；XDC 块/模拟 RPC 不输出 `totalDifficulty`（geth 已移除 TD，dev-upgrade 有该字段，作为已批准的白名单差异做负向断言）。
- 工具与非 XDC 回归：`cmd/devp2p/internal/ethtest` XDC suite 与 `testdata/xdc`、`cmd/XDC` 命令（含 `snapshot`/`account`/`chain` 子命令与 `cmd/XDC` 测试夹具）、`eth/fetcher`、`engine_v1_tests`/`engine_v2_tests`、`tests/`、`contracts/...` 纳入验收；非 XDC 配置保持上游 geth 路径（含 `eth_config` 时间型语义与 `ETH69–72`）及 `cmd` 工具与 `docs` 可用。
- xdc-geth-audit 不在默认互操作/验收矩阵内。
- 动态基线复核：最终 milestone 验收前按 `git log <上次记录参照快照>..dev-upgrade` 复核新增/合入提交，确认新 XDC 补丁已补入对应 U#/回归测试并刷新参照快照；存在未复核或未归类的新提交不得判定移植完成。每次计划修订及各 U# 开工/合并前也须增量复核 `dev-upgrade` 新增提交并更新基线 head；本次复核已覆盖 `667995157f..500d110119` 与 `5bf928f14..58dd0603a`（含 r20 audit-only M）。

## 7. 备注

- xdc-geth-audit 提交分诊与落点登记：[triage.md](triage.md)
- new-xdc 分支 docs/india-repo 目录下的文档，只作参考，如果采用应先和 `dev-upgrade` 比较优劣
