---
status: accepted
---

# Select the discv4 packet layout per node

## Context

geth v1.17.11 uses the standard discv4/EIP-868 packet numbering: `1=Ping`, `2=Pong`, `3=Findnode`, `4=Neighbors`, `5=ENRRequest`, `6=ENRResponse`. dev-upgrade carries the XDC numbering instead: `5=Ping`, `6=ENRRequest`, `7=ENRResponse` (dev-upgrade defines `PingPacketXdc=5` and redefines `ENRRequestPacket`/`ENRResponsePacket` to 6/7), with `Ping.Kind()`, the encoder/decoder switch and discovery tests fixed to those values. xdc-geth-audit previously used a package-level mutable `v4wire.UseXDCPing` boolean to switch between the two layouts (default true).

`p2p/discover` has no chain configuration, and `p2p.Config`/`discover.Config` provide a per-node server context that reaches `p2p.Server.setupDiscovery` and `discover.ListenV4`. A single global layout cannot preserve geth's non-XDC discv4 behaviour and XDC legacy fleet compatibility in the same binary. In addition, `node.New` copies `node.Config`, so the XDC command must choose the layout before `node.New`.

## Decision

Select the discv4 packet layout per node/server, with the standard geth layout as the default and the XDC layout selected only for XDC operation:

- `p2p/discover/v4wire` keeps geth's standard constants unchanged (`PingPacket=1`, `PongPacket=2`, `FindnodePacket=3`, `NeighborsPacket=4`, `ENRRequestPacket=5`, `ENRResponsePacket=6`) and defines explicit layouts carrying their wire numbers: standard (`Ping=1`, `ENRRequest=5`, `ENRResponse=6`) and XDC (`Ping=5`, `ENRRequest=6`, `ENRResponse=7`; wire type 5 is Ping under the XDC layout, while 6/7 are ENR request/response). Do not redefine the standard constants or introduce global XDC packet-number constants; XDC numbers live only in the XDC layout mapping. `Ping.Kind()` keeps returning standard `PingPacket=1` so geth callers and upstream tests are unchanged; layout-aware encode/decode/type-lookup paths take the layout explicitly and map `*Ping`/`*ENRRequest`/`*ENRResponse` to the layout-specific wire number instead of using bare `req.Kind()`. Existing no-layout `Encode`/`Decode` and standard constants keep geth behaviour. No package-level mutable layout switch is introduced.
- `discover.Config` carries the layout (default standard). `UDPv4` stores it per instance and uses it for encoding, decoding and pending request/reply matching, so concurrent instances with different layouts do not interfere.
- `p2p.Config` carries the matching node-level layout (default standard). `p2p.Server.setupDiscovery` passes it into `discover.Config`; non-XDC code paths keep the standard layout and geth behaviour.
- `cmd/XDC` chooses the XDC layout when the selected chain/network is XDC (`IsXDC()`) and the standard layout otherwise, before `node.New`. It is an internal node/tool setting, not a user-facing `--discv4-layout` CLI flag or TOML switch; `cmd/XDC` does not expose it for manual selection.
- `cmd/devp2p` selects the XDC layout for XDC network/tool paths and the standard layout for ordinary geth discovery paths.
- `cmd/bootnode` is an XDC-only tool (removed from upstream geth and ported from dev-upgrade), so its discv4 listener explicitly selects the XDC layout; `--v5` uses discv5 and is unaffected by the discv4 layout.
- All dev-upgrade XDC packet semantics (`Ping`/pong, ENR request/response at 6/7 and their handlers) are preserved behind the layout choice. Tests cover both layouts, including `cmd/bootnode` v4 XDC layout selection, parallel instances, pending-reply matching and upstream standard discovery regressions.

## Considered options

- **Use the XDC 5/6/7 layout globally (dev-upgrade behaviour).** Rejected: non-XDC nodes in the same binary would no longer interoperate with standard Ethereum discv4 peers, and upstream `v4wire`/`v4_udp` tests would need altered expectations. This contradicts the non-XDC geth-default goal.
- **Use a global mutable `UseXDCPing` boolean (xdc-geth-audit).** Rejected: global state couples unrelated nodes and tests, races under parallel use, and cannot represent two layouts in one process.
- **Expose `--discv4-layout` or `[Node.P2P]` TOML selection on `cmd/XDC`.** Rejected for now: it adds a user-facing protocol risk (an XDC node set to standard cannot discover XDC peers) while `IsXDC()` already determines the correct layout; a custom-network need can be added later if required.

## Consequences

- Non-XDC discovery keeps the standard geth packet numbers and upstream wire tests.
- XDC discovery uses 5/6/7 automatically for XDC networks, preserving compatibility with dev-upgrade nodes.
- `cmd/bootnode` selects the XDC layout for its discv4 listener because the binary is XDC-only; callers that do not set a layout still get the standard geth layout.
- `p2p/discover` and `v4wire` gain layout-aware codec/config plumbing, but no global mutable state; callers that do not set a layout get the standard geth layout.
