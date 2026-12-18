# 7.5 U4：创世与启动

> 所属总纲：[docs/port-geth/plan.md](plan.md)（唯一规范源）。本文件仅记录该单元的 commit 清单、工作内容与注意事项；与总纲冲突时以总纲为准。

>
> 单元底线约束：创世哈希/状态根必须与 dev-upgrade 完全一致；系统合约预部署地址 0x88/0x89/0x90 与内嵌 genesis 资产不得漂移；旧 datadir 不兼容；genesis/chainconfig 以 geth 主干为准，删除回填/override/漂移采纳/自动恢复（见决策 5.3.2 与 ADR-0008）；Go alloc 与 `genesis/*.json` 双源保留且一致性测试通过；`genesis/XDCxnet.json` 不移植（删除）。
Commits（7）

1. `feat(genesis): port embedded XDC genesis assets and consistency tests`
   - 工作内容：`genesis/{genesis.go,mainnet.json,testnet.json,devnet.json}`（不移植并删除未引用的 `XDCxnet.json`）与 `core/genesis_alloc_{mainnet,testnet,devnet}.go`、内嵌 devnet551/Localnet 配置资产；把 `TestEmbeddedGenesisConfigMatchesParams`/`TestEmbeddedGenesisHashMatchesParams` 一致性测试迁入保留的 genesis 测试，逐份校验内嵌 JSON 的 config 语义等于对应 `params.*ChainConfig`、genesis hash 等于 `params.XDCMainnetGenesisHash`/`XDCTestnetGenesisHash`/`XDCDevnetGenesisHash`；默认创世仍由 Go alloc 常量构造（双源保留，不改为读 JSON）。
   - 注意事项：内嵌 JSON 与 Go alloc/config 同步；两份一致性测试必须保留并纳入门禁。

2. `feat(core): port XDC genesis construction and network selection`
   - 工作内容：`core/genesis.go`（`BaseFeeForBlock` 默认、predeploy 0x88/0x89/0x90、网络选择；`cmd/XDC` 无网络 flag 时默认 XDC mainnet genesis，对齐 dev-upgrade `DefaultGenesisBlock()`；上游 `DefaultGenesisBlock()`/`MainnetChainConfig`/`MainnetGenesisHash` 保留 Ethereum 原义并使用不冲突命名）、`core/genesis_test.go` 及创世哈希/状态根金标准测试；`Genesis.Commit` 保留 `CheckConfigForkOrder`/XDPoS schedule/`ExtraData >= 32+SignatureLength` 校验；XDC genesis 必须屏蔽 geth 通用逻辑在 `IsShanghai/IsCancun/IsPrague/IsAmsterdam` 时自动写入 `WithdrawalsHash`/blob 字段/`ParentBeaconRoot`/`RequestsHash`/`SlotNumber`（除 6 个 XDC Amsterdam 测试配置按 BAL 语义写 `BlockAccessListHash` 外均保持 nil），确保创世哈希与 dev-upgrade 一致；provided genesis 命中内置 genesis hash 但 config 与对应内置 `params.*ChainConfig` 语义不相等时一律报错拒绝（`ChainConfig.Equal` 比较），不做任何回填/水合。
   - 注意事项：内嵌资产与 config 同步，创世哈希/状态根/predeploy 地址与 dev-upgrade 一致；XDC/non-XDC genesis 可选字段与 `Rules` 门控测试；same-hash 不同配置一律拒绝（`--allow-builtin-config-override` 不解锁）。

3. `feat(core): adopt geth SetupGenesisBlock/LoadChainConfig and remove custom startup/load layers`
   - 工作内容：以 geth `core/genesis.go` 的 `SetupGenesisBlockWithOverride`/`LoadChainConfig`/`chainConfigOrDefault` 为主干适配 XDC（挂接静态 fork 次序校验与扩展 `CheckCompatible`）；删除 `core/startup/*`、`core/genesis_load.go`、`core/genesis_recovery.go`、`core/genesis_setup.go` 及自研测试；删除 `core/chainconfig_equal.go`、rawdb override marker（`overridePrefix`/`configOverrideKey`/`Read/WriteChainConfigOverride`/payload 解析）、`ChainConfig.SetBuiltInGenesisOverride`/`hasBuiltInGenesisOverride`/runtime 元数据、内置漂移采纳、legacy same-hash override 迁移与相关测试。
   - 注意事项：每个 commit 保持可编译；旧 override marker 不读取、不迁移；不保留回填/override/漂移采纳入口。

4. `feat(core): drop automatic genesis-state recovery, repair and bad-block deletion; keep set-head`
   - 工作内容：删除 `getGenesisState` 的内置 alloc/自定义 fallback 恢复、`restoreGenesisState`、缺失 chain config 修复、bad head/reset 自动回退与 `repair` 逻辑；删除 `--delete-all-bad-blocks` 对应的 `ethconfig.Config.DeleteAllBadBlocks` 字段与 `eth.New` 中 `rawdb.DeleteBadBlocks` 逻辑（`rawdb.DeleteBadBlocks` 无引用则一并删）；保留 `--set-head` 的直接 `SetHead` 行为（去掉 repair 下界耦合）；旧 datadir/缺配置/坏 state 直接报错并提示重新同步。对 XDC-23/24（`57205e1ebb`）与 XDC-25（`8fde284dcb`）按本决策删除自研 repair/自动 reset 路径处置：不单独移植旧实现，新树遇坏 head/缺 ancestor 走明确报错/重新同步，并在 5.5 不移植机制记录 B 类理由。
   - 注意事项：不做任何自动恢复/修复/坏块批量删除；`--set-head` 仍按绝对/负偏移解析后在链打开后 `SetHead`。

5. `feat(core,eth): keep chain-config mismatch policy as thin layer over geth compatErr`
   - 工作内容：保留 `core/chain_config_mismatch_policy.go`（`exit`/`rewind-and-update`/`update-config-only`/`ignore-mismatch`、默认 `exit`、解析）与 TOML `ChainConfigMismatchPolicy`；`eth.New`/`utils.MakeChain` 直接调用 geth `SetupGenesisBlockWithOverride`/`LoadChainConfig` 后按 `compatErr` 分流——`exit` 在 `NewBlockChain` 前报错退出、`rewind-and-update` 走 geth `NewBlockChain` 原生 rewind+写配置、`update-config-only` 仅写库内配置、`ignore-mismatch` 告警继续；删除 `SetupGenesisBlockWithPolicy`/`LoadChainConfigWithCompatWithPolicy` 双轨包装；`--allow-builtin-config-override` 保留 CLI/TOML 解析但 deprecated 告警、不改变 same-hash 拒绝规则；相关测试。
   - 注意事项：策略解析错误启动报错退出；只基于 geth `CheckCompatible` 的 `compatErr` 生效，不涉及回填/漂移；`init` 遇到 `compatErr` 直接失败。

6. `feat(core,cmd): port SetHead cleanup and --set-head parsing`
   - 工作内容：移植 `b12405dd54`、`de7b99d595`、`5d79a25773`、`07c99ba498`：`--set-head` 接受 decimal/0x hex/负相对偏移并拒绝非法格式，SetHead 清理 dangling/orphan blocks 与 XDPoS snapshot，防止 startup rewind 过冲到 N-1；移植 XDC-14（`500d110119`）：显式 `--set-head` 回滚完成后调用 `EngineV2.ResetHighestVotedRound` 清除 `XDPoSV2HighestVotedRound` 记录与内存状态，失败则报错返回；仅显式 `--set-head` 清除，自动回滚（startup repair、config rewind、`debug_setHead`）保留记录（`eth/backend.go` 接线见 U6-11）。
   - 注意事项：保持直接 `SetHead`/rollback 行为，无自动 repair 下界耦合；`--set-head` 清除最高已投票轮次仅限显式回滚，自动回滚不得清除；`--delete-all-bad-blocks` 仍按决策 5.3.2 删除；`32574fc64d`（mismatch policy 采用更新后的内置 config）与 ADR-0008 冲突，不移植（需改动则另行报批）。

7. `test(core): add genesis/config simplification regression matrix`
   - 工作内容：补充回归矩阵：内置/自定义 genesis 的完整字段与 fork 次序/schedule/ExtraData 校验、same-hash 内置配置不匹配拒绝、旧键读兼容（`foudationWalletAddr`/`SwitchEpoch`/`tipUpgradeRewardBlock`→`TIPFixedRewardBlock`）与规范写出、无回填/override 漂移、`XDC init mainnet|xinfin|testnet|apothem|devnet|<file>` 与（U16 接线后的）flag 行为、以及内嵌 genesis 双源一致性复测；删除 `genesis_recovery_test.go`/`genesis_load_test.go`/`genesis_setup_test.go` 中已失效的回填/恢复/override 用例。
   - 注意事项：测试期望以 geth 主干与决策 5.3.2 为准，不保留自动修复/回填断言。
