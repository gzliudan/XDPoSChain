# 7.8 U7：XDCx/tradingstate 与 XDCxlending/lendingstate

> 所属总纲：[docs/port-geth/plan.md](plan.md)（唯一规范源）。本文件仅记录该单元的 commit 清单、工作内容与注意事项；与总纲冲突时以总纲为准。

>
> XDCx/lending 不使用空 stub；trie 键编码/订单/lending 处理与 dev-upgrade 一致；前置状态包不得依赖 `consensus/XDPoS`。

Commits（2）

1. `feat(XDCx): port trading state package`

- 工作内容：`XDCx/tradingstate/**` 及测试；在新 `triedb.Database`/trie 上补齐 dev-upgrade 订单簿/借贷簿依赖的扩展迭代与根兼容适配（`TryGetBestLeftKeyAndValue`/`TryGetAllLeftKeyAndValue`/`TryGetBestRightKeyAndValue`、`TryGet`/`TryUpdate`/`TryDelete`、`Commit` 回调与旧 `trie.Database` 对应语义），并补 order-book/deterministic-left-right 迭代与 trie root 金标准测试。
- 注意事项：本单元先于 U5 合入（`consensus/XDPoS/utils/types.go` 引用 `tradingstate`；依赖 U9-3 的 `core/state` XDC 方法）；完整 trie 扩展适配随本提交交付，不等待 U11-4。

2. `feat(XDCxlending): port lending state package`

- 工作内容：`XDCxlending/lendingstate/**`，复用/扩展 U7-1 的 trie 兼容适配并覆盖 lending book 的区间/极值迭代与根一致性测试，不等待 U11-4。
- 注意事项：本单元先于 U5 合入（依赖 U7-1 `XDCx/tradingstate` 与 U9-3 `core/state` XDC 方法）。
