# 7.4 U3：common 与数据类型编码

> 所属总纲：[docs/port-geth/plan.md](plan.md)（唯一规范源）。本文件仅记录该单元的 commit 清单、工作内容与注意事项；与总纲冲突时以总纲为准。

>
> 单元底线约束：不能整文件覆盖上游新增的 common/core/types 字段；不新增 EIP-2718 交易类型；Header 保留 geth 全部 `rlp:"optional"` 字段，但 XDC 生产块除 `BaseFee` 外保持 nil/不编码（仅 6 个 XDC Amsterdam 测试配置的 `BlockAccessListHash` 按 BAL 语义保留）；交易采用独立交易结构。
Commits（8）

1. `feat(common): port XDC address formatting, prefixes and system contract addresses`
   - 工作内容：合并 `common/types.go`（系统合约地址、方法选择器、`Vote`、`xdc` 前缀解析、`Enable0xPrefix` 与 `Address.XDCHex()`、保留上游新增函数）以及 `common/hexutil/json.go` 的 `bytesHaveXDCPrefix`/`checkText` xdc 前缀 JSON 解码（作用于 `Bytes.UnmarshalText`/`UnmarshalFixedText`/`UnmarshalFixedUnprefixedText`；`hexutil.Decode` 保持仅接受 `0x`）及测试；按 ADR-0009：`Address.Hex()`/`String()`/`Format`（`%v`/`%s`/`%q`）/`TerminalString()` 与 `MarshalText` 均由 `Enable0xPrefix` 控制（默认 true→EIP-55 `0x`，`--enable-xdc-prefix` 置 false→`xdc`；`%x`/`%X` 不变）；`String0x()` 保留并固定返回 `0x` 校验和；`XDCHex()` 返回基线 `xdc` 校验和，仅用于 CLI 兼容点；输入解析无条件接受双前缀。
   - 注意事项：不覆盖上游 common 新增字段；`Enable0xPrefix` 只在启动配置阶段单向写入一次（`cmd/XDC/config.go`），之后只读，无 RPC/动态切换，测试临时修改时须 `t.Cleanup` 恢复且不与默认模式测试并行；`IsHexAddress`/`UnmarshalText/JSON`/`hexutil checkText`/`eth/filters decodeAddress` 的输入双前缀接受与开关无关（`hexutil.Decode` 仍只收 `0x`）；不新增 `XDCString()`，`String()` 不反向切换；上游依赖 `Hex()` 为 `0x` 的代码/测试（`accounts/keystore/key.go:160`、`common/types_test.go:134-147`、`internal/ethapi/api_test.go:2737,2828`）无需 xdc 适配补丁（基线 `ae438bea69` 的 `key.Address[0] != 0` 可保留）。
2. `feat(common): port shared XDC constants, denylist and countdown support`
   - 工作内容：`common/constants.go`、`common/constants.shared.go`（奖励比例、Epoc 常量、TRC21/Gas 常量、denylist、ignoreSignerCheckBlockArray、RollbackNumber、StoreRewardFolder）、`common/countdown/{countdown,exp_duration}.go` 及测试（不移植旧 geth 无引用遗留 `common/number`，见 §4.5）；`common/big.go` 的 `CloneBigInt` 与 `common/big_test.go`（供 `XDCx/tradingstate`、`XDCxlending/lendingstate` 调用）。
   - 注意事项：仅新增 XDC 常量/denylist，保留上游默认与超时边界。
3. `feat(core/types): port XDPoS header fields and RLP encoding`
   - 工作内容：`core/types/block.go` 恢复 `Validators`/`Validator`/`Penalties` 与 RLP 位置（保留 geth 全部 `rlp:"optional"` 字段，不删除字段），移植 `Header.HashNoValidator`/`Block.HashNoValidator`、`Validator()`/`Penalties()` 访问器与 `CopyHeader` 对上述切片的深拷贝，处理可选字段编码规则（XDC 除 `BaseFee` 外 nil/不编码；6 个 XDC Amsterdam 测试配置的 `BlockAccessListHash` 除外），补 `HashNoValidator` 固定向量与 Header RLP 兼容测试（U15-12 的 PrepareBlock 缓存键依赖该实现）。
   - 注意事项：XDC Header RLP 逐字节一致；不删 Header 字段，靠可选字段为 nil 省略编码；`Rules` 与 genesis/miner/state_processor/validator 的 XDC 字段门控在 U2-2/U4-2/U6-9/U10-2/U10-5 落实。
4. `feat(core/types): port XDPoS V2 consensus encoding`
   - 工作内容：整文件移植 `core/types/consensus_v2.go`：`Round`/`Signature`/`BlockInfo`/`Vote`/`Timeout`/`SyncInfo`/`QuorumCert`/`TimeoutCert`/`EpochSwitchInfo`、`VoteSigHash`/`TimeoutSigHash`、`PoolKey`/`SignerScope`/`DeepCopy`/`Hash` 及 `ExtraFields_v2`（Round/QuorumCert/TimeoutCert）与 version byte=2 前缀编码；补 vote/timeout/syncInfo 的 RLP/hash/pool-key 向量与 V1 32+65 extra 布局测试。
   - 注意事项：version byte=2 前缀与 V1 32+65 extra 布局正确。
5. `feat(core/types): port Order transaction structure and signing`
   - 工作内容：`order_transaction.go`、`order_signing.go`、`gen_*` 生成及签名/RLP 测试（独立于 EIP-2718 类型）；补 `OrderTxByNonce.Pop` 清空被弹出槽位（`3f9601412c` 本地部分）测试。
6. `feat(core/types): port Lending transaction structure and signing`
   - 工作内容：`lending_transaction.go`、`lending_signing.go`、`gen_*` 生成及签名/RLP 测试；补 `LendingTxByNonce.Pop` 清空被弹出槽位（`3f9601412c` 本地部分）测试。
7. `feat(core/types): port special transaction classification and RLP vectors`
   - 工作内容：`IsNonEVMTx`/`IsSigningTransaction`/`IsSpecialTransaction`/`IsSpecialTx`/`IsXDCXApplyTransaction`/`IsXDCZApplyTransaction`/`IsTradingTransaction`/`IsLendingTransaction`/`IsLendingFinalizedTradeTransaction`/`IsSkipNonceTransaction`/`IsVotingTransaction` 分类与交易 JSON/RLP 处理，补各谓词真值表、Header/交易/收据 cross-client 向量测试。
   - 注意事项：特殊交易按系统地址 0x…0089/0x…0091–0x0094 分派，不新增 tx type。
8. `feat(common/sort): port frozen XDC sort comparator`
   - 工作内容：`common/sort/slice.go` 的冻结非严格比较器（相等时 `Less` 返回 true）、`common/sort` 测试及 `consensus/XDPoS/utils/masternode_sort_test.go`/`engine_v2/snapshot_test.go` 等排序结果向量。
   - 注意事项：共识关键行为，禁止替换为标准库/严格弱序排序；等权益 masternode 的稳定顺序必须与 dev-upgrade 逐元素一致。
