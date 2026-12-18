# 7.14 U13：legacy P2P（XDC100/165/166）、版本协商与发现/ENR

> 所属总纲：[docs/port-geth/plan.md](plan.md)（唯一规范源）。本文件仅记录该单元的 commit 清单、工作内容与注意事项；与总纲冲突时以总纲为准。

>
> 单元底线约束：legacy 消息码/包结构不变；删除 `XDC164`、不实现/不广告 `XDC167–171`；discv4 包号按 dev-upgrade `5=PingXdc, 6=ENRRequest, 7=ENRResponse`，不引入 xdc-geth-audit `UseXDCPing` 布局；legacy 保留 XDC100/165/166；ENR/ForkID 过滤按 dev-upgrade。
Commits（7）

1. `feat(eth/protocols/eth): port legacy XDC100/165/166 version table and status packets`
   - 工作内容：版本集合 `{XDC166,XDC165,XDC100}`、删除 `XDC164`、握手版本分支（`StatusPacket`/`StatusPacket100`，所需 TD 读取按 §5.3.6 XDC `GetTd`，非 XDC 保持上游无 TD）、移植 `XDC166` 13 个 `*166` packet wrapper + 3 个 RLP passthrough base + 10 处请求/响应分支点 + downloader idle-peer 版本表守卫（对应 `93899befe6`）与测试；并移植 `4078ce4c3c`（eth/66 request-id dispatcher skeleton + `p2p/tracker`）、`8b7de97f13`（#3165 XDC166 请求处理切到 dispatcher、`Request.Terminated`/peer 退出唤醒/迟到响应不踢 peer）、`72f6345f0f`（#3166 XDC166 并发 headers/bodies/receipts fetcher、peer 身份/reconnect/超时/stale request）与 `c4c1ca2d4b`（#3167 并发 header response hash 预处理），含 `dispatcher_test.go`/`peer_test.go`/`fetchers_concurrent_test.go`/`downloader_gappivot_test.go` 与 tracker 回归；`eth/protocols/eth/tracker.go` 的 `requestTracker`。
   - 注意事项：`*166` wrapper/分支点与版本表/握手同 commit 移植（单 commit 粒度经评审确认，不拆分 commit）。
2. `feat(eth/protocols/eth): port legacy message codes and handler tables`
   - 工作内容：Order/Lending `0x08/0x09`、BFT `0xe0–e2`、pooled `0xe3–e5`、`GetNodeData/NodeData` `0x0d/0x0e`、`ProtocolLengths` 与 handler 表及测试。
3. `feat(eth/protocols/eth): port legacy broadcast and transaction/block routing`
   - 工作内容：legacy 广播、Order/Lending/pooled 路由与兼容测试。
4. `feat(p2p/discover): port PingXdc/ENR packet numbers 5/6/7`
   - 工作内容：discv4 `PingXdc`/`ENRRequest`/`ENRResponse` 包号/handler 与 discover 测试；移植 `29e51ce756`（#2428，`UDPv4.Resolve` 刷新失败返回 `nil` 以保留拨号退避语义，补 `v4_udp_test.go`）与 `2a328db76a`（#2421，导出 `ErrTimeout`/`errTimeout` 与 `cmd/devp2p discv4 check` 子命令及测试）。
5. `feat(p2p/discover,eth): port ENR eth entry, node filtering and legacy ethtest fixtures`
   - 工作内容：ENR entry/ForkID filter、节点过滤、legacy devp2p 测试夹具与回归。
6. `feat(p2p,cmd/utils,node): port peer allowlist/denylist and discovery policy`
   - 工作内容：移植 `4ec6e8cd58`、`1de171988c`、`97d573fc47`：`--peers-allowlist`/`--peers-denylist`、`admin_addPeer`/`addTrustedPeer` 校验、拨号前/握手层过滤、bootstrap/static/bootnodesv5 denylist 清理、`--nodiscover` 跳过 UDP discovery；discovery table 清空时从 bootnodes 重新 seed。
   - 注意事项：allowlist/denylist 互斥/配置解析与 CLI warning 语义一致；不得影响正常 bootnode/trusted peer 连接。
7. `refactor(p2p,eth): remove per-peer dual connection and synchronize pair teardown`
   - 工作内容：移植 `42085c02b4`、`872a4266ac`：移除 per-peer dual-connection 机制与旧 pairRW 双连接逻辑，保持 pair peer teardown 同步；不重新引入已删除的 XDC164（`3d1ca15ced` 的 idle peer 版本表按保留的 XDC100/165/166 适配）。
   - 注意事项：最终 dev-upgrade 无 dual connection/pairRW；保持 legacy 协议广播/peer 生命周期正确。
