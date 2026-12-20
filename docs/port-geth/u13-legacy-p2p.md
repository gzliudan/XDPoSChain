# Legacy P2P (XDC100/165/166), version negotiation and discovery/ENR

> Governing plan: [docs/port-geth/plan.md](plan.md) (the single normative source). This file records only the task checklist for this unit (tasks, titles, contents, notes); if there is a conflict with the plan, the plan prevails. Global tasks are implemented in `U01→U16` numerical order, and tasks within a unit are also implemented in increasing task-number order (all prerequisite task numbers are smaller than the current task number; for task-level dependencies and unit-level prerequisites, see `tasks.md`).
>
> Unit baseline constraints: legacy message codes/package structure unchanged; remove `XDC164`, do not implement/advertise `XDC167–171`; discv4 uses node-level packet layout per ADR-0012: geth standard constants unchanged (`PingPacket=1`, `PongPacket=2`, `FindnodePacket=3`, `NeighborsPacket=4`, `ENRRequestPacket=5`, `ENRResponsePacket=6`); default standard layout (`Ping=1`, `ENRRequest=5`, `ENRResponse=6`), XDC nodes automatically select XDC layout (`Ping=5`, `ENRRequest=6`, `ENRResponse=7`; wire type 5 is Ping under XDC and ENRRequest under standard; XDC numbers live only in the XDC layout mapping, no global XDC packet-number constants), `Ping.Kind()` keeps returning standard `PingPacket=1`, and layout-aware encode/decode/type lookup maps the layout-specific wire number instead of using bare `req.Kind()`; do not introduce xdc-geth-audit global mutable `UseXDCPing` switch; legacy retains XDC100/165/166; ENR/ForkID filtering per dev-upgrade.

## Task U13-010

- Title: `feat(eth/protocols/eth): port legacy XDC100/165/166 version table and status packets`
- Content: Version set `{XDC166,XDC165,XDC100}`, remove `XDC164`, handshake version branches (`StatusPacket`/`StatusPacket100`, required TD read uses XDC `GetTd` per §5.3.6/ADR-0011, non-XDC keeps upstream no-TD;
  - if head TD is missing, this legacy handshake returns a local insertion condition error so the peer reconnects/waits for backfill, without forging block numbers or default TD, and without blocking the handshake), port the 13 `XDC166` `*166` packet wrappers + 3 RLP passthrough bases + 10 request/response branch points (count per the actual `XDC166` request/response method pairs in `eth/protocols/eth`;
  - verify against the method table at implementation) + downloader idle-peer version table guard (corresponding to `93899befe6`) and tests;
  - also port `4078ce4c3c` (eth/66 request-id dispatcher skeleton + `p2p/tracker`), `8b7de97f13` (#3165 XDC166 request handling switched to dispatcher, `Request.Terminated`/peer-exit wakeup/late responses do not kick the peer), `72f6345f0f` (#3166 XDC166 concurrent headers/bodies/receipts fetchers, peer identity/reconnect/timeout/stale request), and `c4c1ca2d4b` (#3167 concurrent header response hash preprocessing;
  - for `c4c1ca2d4b` this task owns the `eth/protocols/eth` side — `dispatcher.go`/`dispatcher_test.go`/`handlers.go`/`handlers_meta_test.go`/`protocol.go` — plus `fetchers_concurrent_headers.go` and `fetchers_concurrent_test.go` since `72f6345f0f` creates them, including both commits' final file state;
  - all other `eth/downloader` hunks of `c4c1ca2d4b` on baseline-existing files and its new `queue_bench_test.go` are U12-090's), including `dispatcher_test.go` and tracker regressions and its hunks in the shared downloader tests `downloader_test.go`/`peer_test.go`/`downloader_gappivot_test.go`;
  - `eth/protocols/eth/tracker.go`'s `requestTracker`.
  - This task also owns the `eth/downloader` side of its own anchors: `93899befe6` (`peer.go` version-table guard, `downloader_test.go`/`peer_test.go`), `8b7de97f13` (`downloader.go`/`peer.go`, `downloader_test.go`/`peer_test.go`), and `72f6345f0f` (`downloader.go`/`fetchers.go`/`fetchers_concurrent*.go`/`peer.go`/`queue.go`/`statesync.go`/`types.go` and their tests, with `fetchers_concurrent_test.go` owned by this task since `72f6345f0f` creates it).
  - Shared test files: `downloader_gappivot_test.go` is owned by U12-010/U12-080 and this task applies only the `72f6345f0f` hunk;
  - downloader hunks from other anchors on baseline-existing files belong to U12-090;
  - for `c4c1ca2d4b` the two files created by `72f6345f0f` (`fetchers_concurrent_headers.go`/`fetchers_concurrent_test.go`) are excluded from U12-090 and owned here.
  - The non-downloader collateral files of these anchors are not re-ported here: `8b7de97f13`'s `eth/fetcher/block_fetcher.go`/`block_fetcher_test.go` are carried by U15-110's full `eth/fetcher/block_fetcher.go` port, `8b7de97f13`'s `eth/sync_test.go` by U12-090, and `72f6345f0f`'s `eth/handler.go`/`handler_test.go` by U12-100.
  - Also cover `e0416c1e61` (`Packet166` wrapper naming).
- Notes: `*166` wrappers/branch points are ported in the same commit as the version table/handshake (single-commit granularity confirmed by review, do not split commits); legacy handshake TD-missing policy follows §5.3.6/ADR-0011, must not use head block number or `block.Difficulty` to impersonate TD.

## Task U13-020

- Title: `feat(eth/protocols/eth): port legacy message codes and handler tables`
- Content: Order/Lending `0x08/0x09`, BFT `0xe0–e2`, pooled `0xe3–e5` (`XDC165/166` only; `XDC100` has no pooled trio), `GetNodeData/NodeData` `0x0d/0x0e`, `ProtocolLengths` (`{XDC166:230, XDC165:230, XDC100:227}`, per the plan §5.2.2 per-version table) and handler tables and tests; port C-032 (`75c149452`): on the retained legacy XDC100/165 bare `BlockBodies` response path, before the metadata hash verify the response count does not exceed the current request count and perform the item-count check (`checkBodyItemCounts` equivalent logic); XDC172 already has `checkBodyItemCounts` executed by the upstream handler; do not introduce xdc-geth-audit `XDPOS2=100` branch. Also cover `9a22df4791` (per-version inbound message handler tables). Wire the XDC header/block sanity checks on legacy XDC100/165/166 packet decode/dispatch paths from `d8073a52dd` using U02-030's config-aware helpers (no nonexistent `handleBlockHeaders66` or `NewBlockPacket.sanityCheck`/`BlockBodiesPacket.sanityCheck` methods from dev-upgrade): validate BlockHeaders responses, NewBlock broadcasts and BlockBodies/uncles in the actual per-version handlers in `eth/protocols/eth` (using the backend/peer chain config), enforce the XDC bounds only when `IsXDC()`, keep dev-upgrade's protocol-error/disconnect behavior, leave non-XDC paths/100 KiB geth behavior unchanged, and add oversized legacy packet/header regressions across XDC100/165/166.
- Notes: Malicious/oversized body responses must not enter the metadata hash; valid legacy response behavior is unchanged; tests cover the absence of XDPOS2=100 and the three paths XDC100/165/XDC172.

## Task U13-030

- Title: `feat(eth/protocols/eth): port legacy broadcast and transaction/block routing`
- Content: Legacy broadcast, Order/Lending/pooled routing and compatibility tests; legacy `NewBlock` broadcast constructs TD using `GetTd(parent)+block.Difficulty` per §5.3.6/ADR-0011; when parent TD is missing, skip that TD-carrying broadcast (may retain the no-TD hash announcement), must not use `block.Difficulty` to impersonate TD, and resume after backfill.
- Notes: Legacy broadcast TD only reads the XDC `GetTd` of §5.3.6; non-XDC/no-TD protocol paths are unaffected; must not drop blocks or change normal import due to missing TD.

## Task U13-040

- Title: `feat(p2p/discover): port configurable discv4 layout and XDC Ping/ENR packet numbers 5/6/7`
- Content: Per ADR-0012, keep geth standard constants unchanged (`PingPacket=1`, `PongPacket=2`, `FindnodePacket=3`, `NeighborsPacket=4`, `ENRRequestPacket=5`, `ENRResponsePacket=6`);
  - introduce explicit `StandardLayout` (`Ping=1`, `ENRRequest=5`, `ENRResponse=6`, keeping existing `Encode`/`Decode`/upstream constant default behavior) and `XDCLayout` (`Ping=5`, `ENRRequest=6`, `ENRResponse=7`;
  - XDC numbers live only in the layout mapping, no global XDC packet-number constants) in `p2p/discover/v4wire`, add layout-based encode/decode/type-lookup paths (`Ping.Kind()` retains standard `PingPacket=1`;
  - layout-aware paths map wire number by layout: standard 5=`*ENRRequest`;
  - XDC 5=`*Ping`, 6=`*ENRRequest`, 7=`*ENRResponse`;
  - do not use bare `req.Kind()` for layout-aware Ping encoding), without introducing package-level mutable state;
  - add a layout field to `discover.Config` (default StandardLayout), `UDPv4` stores the instance layout and uses it for Encode/Decode/pending reply matching;
  - add a node-level layout field to `p2p.Config` (default StandardLayout, configured in-process, no `cmd/XDC` CLI/TOML switch exposed), `p2p.Server.setupDiscovery` passes it into `discover.Config`;
  - `cmd/XDC` automatically selects XDCLayout according to `IsXDC()` of the selected network/chain config before `node.New`, non-XDC keeps StandardLayout;
  - `cmd/devp2p` XDC network/tool paths explicitly select XDCLayout, ordinary geth discovery paths keep StandardLayout;
  - `cmd/bootnode` (XDC-only) explicitly selects XDCLayout for its discv4 listener while `--v5` uses discv5 and is unaffected;
  - retain the XDC layout's 5/6/7 wire numbers and their `Ping`/`ENRRequest`/`ENRResponse` handlers and semantics under `XDCLayout`, without porting dev-upgrade's global constant redefinition (`PingPacketXdc`/`ENRRequestPacket=6`/`ENRResponsePacket=7`;
  - standard `PingPacket=1`/`PongPacket=2` unchanged), sync `v4wire`/`v4_udp` tests plus dual-layout parallel/non-interference, pending reply matching, XDC ENR interaction regressions, include regressions that geth standard constants keep values 1/2/3/4/5/6, Standard layout `Ping.Kind()==PingPacket` and type 5 decodes as `*ENRRequest`, while XDC layout encodes `*Ping` as 5 and `*ENRRequest`/`*ENRResponse` as 6/7 and decodes them back;
  - and ensure upstream standard discovery tests pass unchanged;
  - port `29e51ce756` (#2428, `UDPv4.Resolve` returns `nil` on refresh failure to preserve dial backoff semantics, add `v4_udp_test.go`) and `2a328db76a` (#2421, export `ErrTimeout`/`errTimeout` and `cmd/devp2p discv4 check` subcommand and tests).
  - Also cover `9bf7cd56b7` (optional RLP EIP-868 ENR seq field for the XDC Ping/Pong packet types).
- Notes: Global mutable layout/`UseXDCPing`-style switches are prohibited; when `p2p.Config`/`discover.Config` is not configured it must be the standard geth layout, and non-XDC behavior matches upstream; `cmd/XDC` does not add user `--discv4-layout`/TOML configuration items, and automatic selection must complete before `node.New` copies `node.Config`; `cmd/bootnode` uses XDCLayout for discv4 unconditionally (XDC-only tool).

## Task U13-050

- Title: `test(p2p/discover,eth): add ENR eth entry and fork-ID filter XDC regressions`
- Content: New-xdc requirement (no dev-upgrade commit anchor; wiring/regression only): geth v1.17.11 `eth/protocols/eth/discovery.go` (`enrEntry`, `currentENREntry`, `NewNodeFilter`) is taken as-is (dev-upgrade's copy comes from `M:UPSTREAM` `3949b9167f`/`6920f07082`; no XDC-specific commit exists); add regressions that XDC chain configurations announce the dual-track fork ID from `U03-090` in the ENR `eth` entry and that `NewNodeFilter` accepts/rejects XDC and non-XDC peers by fork ID. Legacy ethtest fixtures are out of scope: owned by `U14-100` (`c3dcb482ba`, `da0d0bfa5c`, `94e5265a04`, `9364ab6d3d`, `beeaa6db09`, `cd2a7fcdce`), with version dispatch in `U14-070`.
- Notes: Acceptance: ENR `eth` entry carries the XDC fork ID for mainnet/Apothem/devnet configs (dual-track with non-XDC) and `NewNodeFilter` accepts matching and rejects mismatching fork IDs for both tracks; no change to geth `discovery.go` beyond module paths.

## Task U13-060

- Title: `feat(p2p,cmd/utils,node): port peer allowlist/denylist and discovery policy`
- Content: Port `4ec6e8cd58`, `1de171988c`, `97d573fc47`: `--peers-allowlist`/`--peers-denylist`, `admin_addPeer`/`addTrustedPeer` validation, pre-dial/handshake-layer filtering, bootstrap/static/bootnodesv5 denylist cleanup, `--nodiscover` skips UDP discovery; when the discovery table is emptied, re-seed from bootnodes. Also cover `b43262bef4` (`--netrestrict` filters discovery traffic). Adopted xdc-geth-audit `698fdd910`: when discovery revalidation empties the table, re-seed from bootnodes immediately instead of waiting for the next refresh.
- Notes: allowlist/denylist mutual exclusion/config parsing matches CLI warning semantics; must not affect normal bootnode/trusted peer connections.

## Task U13-070

- Title: `refactor(p2p,eth): remove per-peer dual connection and synchronize pair teardown`
- Content: Port `42085c02b4`, `872a4266ac`: remove the per-peer dual-connection mechanism and legacy pairRW dual-connection logic, keep pair peer teardown synchronized; do not reintroduce the removed XDC164 (`3d1ca15ced`'s idle peer version table is adapted to the retained XDC100/165/166).
- Notes: Final dev-upgrade has no dual connection/pairRW; keep legacy protocol broadcast/peer lifecycle correct.

## Task U13-080

- Title: `feat(p2p/nat): port XDC ExtIP.AddMapping zero-extport default`
- Content: Port `679a560717`'s XDC-only three-line `ExtIP.AddMapping` default in `p2p/nat/nat.go` (`if extport == 0 { extport = intport }`) so `*nat.ExtIP` does not advertise port 0 in the ENR when geth v1.17.11 `p2p/server_nat.go:160` passes `m.extPort=0` on the initial mapping and writes the returned port via `enr.TCP`/`SetFallbackUDP`; port `TestExtIPAddMappingDefaultPort` (`ExtIP` value and pointer, zero `extport` returns `intport`, explicit `extport` takes precedence) and add an ENR port-0 advertisement regression for `*nat.ExtIP` through `portMappingLoop`. The upstream zero-extport defaults in `p2p/nat/natpmp.go` and `p2p/nat/natupnp.go` are already in geth v1.17.11 and are not re-ported; dev-upgrade `1cd200b378`'s old `AddMapping` semantics remain not ported (plan §5.2.8/§5.5.8).
- Notes: Retain geth's upstream NAT-PMP/UPnP and `portMappingLoop` implementation unchanged; only the `ExtIP` branch is XDC-specific.

## Task U13-090

- Title: `feat(p2p): port QUIC browser-peer hardening and XDC QUIC flags`
- Content: geth v1.17.11 already provides the upstream QUIC/WebTransport listener, transport, browser-peer path, `--quic.port`/`--quic.maxbrowsers` flags and QUIC ENR records;
  - port the dev-upgrade `90d07bfcef` (`#3331`) deltas not in the baseline: listener pre-session per-source-IP connection cap (`maxPendingPerIP`) and `preSessionTimeout` closing connections that do not admit a WebTransport session, `maxQUICProtocols=32` capability-list cap, browser-only penalty/history and read-error classification with admitted-path pinning (TCP/RLPx keeps upstream network-error mapping), and `cmd/XDC` registration of `QUICPortFlag`/`QUICMaxBrowsersFlag` with `dumpconfig` tests in `cmd/XDC/main_test.go`;
  - retain baseline upstream `p2p/quic.go`/`p2p/quic/*`/`p2p/transport_quic.go` code and upstream tests.
  - Also port the XDC-only delta of dev-upgrade `e9c9528199`: on the baseline upstream `eth/protocols/webtx` protocol (keep upstream protocol/registration/tests rather than copying the dev-upgrade old-tree file), map XDC txpool errors in `txResultCode` (`legacypool.ErrPendingNonceTooLow`, `txpool.ErrZeroGasPrice`, `ErrUnderMinGasPrice`, `core.ErrInsufficientFundsForTransfer`, `ErrGasUintOverflow`, `txpool.ErrMinDeploySMC`, `ErrTxPoolOverflow`, etc.), defining the four XDC-only txpool error variables the mapping needs that the baseline lacks (`txpool.ErrZeroGasPrice`, `txpool.ErrUnderMinGasPrice` and `txpool.ErrMinDeploySMC` added to `core/txpool/errors.go` at dev-upgrade `core/txpool/errors.go:75,77,89`;
  - `legacypool.ErrPendingNonceTooLow` in a minimal `core/txpool/legacypool/order_pool.go` at dev-upgrade `core/txpool/legacypool/order_pool.go:65`, which U15-070 later extends without redefining it), add `p2p.Peer.MarkBrowserViolation`/`browserViolation` and integrate it into `p2p/server.go` browser penalty handling (`browserViolation.Load() || penalizeBrowser(...)`), and port the corresponding XDC webtx/p2p browser-marker tests (`webtx_test.go`/`transport_test.go`/`p2p/quic_test.go` cases);
  - keep upstream webtx behavior for non-XDC and existing upstream tests.
- Notes: Do not duplicate the upstream v1.17.11 QUIC implementation; only dev-upgrade's additional browser-peer limits/isolation and `cmd/XDC` flag wiring are ported; non-XDC/upstream behavior otherwise unchanged.

## Task U13-100

- Title: `fix(p2p): harden QUIC CONNECT and pre-TLS inbound handling`
- Content: Port `dc3af6b835` (`#3346`, upstream geth `#36317`) onto the baseline QUIC listener/browser-peer path from U13-090: accept QUIC connections after the QUIC handshake and serve WebTransport per connection; require exactly one CONNECT request within 2 seconds and await the session in the transport handshake so rejected connections close without waiting for a session; check `NetRestrict` and inbound history before the TLS handshake without recording unverified attempts; cap total connections at `MaxBrowserPeers + MaxPendingPeers` and verified per-IP connections at `MaxBrowserPeersPerIP`; require source-address verification when peer slots are full or the unverified rate limit is exceeded; keep browser penalty history and admitted-path pinning; `WaitSession` returns immediately when the session is already attached (including repeated calls after the pending session was consumed); release the per-IP slot before decrementing total connections and close the QUIC connection when accepting the WebTransport session stream fails; port all 8 files changed by `dc3af6b835` — `p2p/protocol.go`, `p2p/quic.go`, `p2p/quic/conn.go`, `p2p/quic/conn_test.go`, `p2p/quic/webtransport.go`, `p2p/quic_test.go`, `p2p/server.go` and `p2p/transport_quic.go` — including its `p2p/quic/conn_test.go` and `p2p/quic_test.go` regressions.
- Notes: Builds on U13-090 browser-peer state; keep TCP/RLPx error mapping and baseline upstream non-XDC behavior unchanged.

## Pre-start dev-upgrade basis commits

Commits from the complete dev-upgrade history that `dev-upgrade-ledger.md` classifies under this unit's tasks (`A:U13-xxx`) but that are not cited in a task section above. These are ledger candidate anchors only: pre-start rows are rubric-derived and not individually reviewed; the code and tests ported by the tasks, not this list, are the source of truth (per-commit mapping in the ledger):

- `U13-010`: `4b0ef3eae6977d68c4930cb66e291335185de123`, `e98320f049603dec14eaed46112add03a60c947a`, `a35ddacb49997f6ab2e1207b3d0c7cd60ee02c1a`, `5b8c6ef8fd40822be7dba609cd24884adab92d73`, `a663ea311c6130d9078949873d7db4c59e510ec8`, `9e9992835743c1d25912779bc4bc5e9e939cb21e`, `f9960875cc9e002b9f9df07b4a7caefc5d7f252b`, `f79763ca88e4bec7f84d36ce00515c1df59d22ae`, `da42d758392f790906218f3ebe4e690a57f33b91`, `436faf34e1c49fabe6aa3991b82ef1e827cffec9`, `1adcc815ea440fd7fb24a12ff05bd3b796124749`, `131a956a40f03ea6ab544c99aa1e48209d5a6e52`, `9fb067490724071bce796b449a6c5942b89b42f2`, `e0ced295e1848d191f6ebc012bce473b883192ac`
- `U13-040`: `61e56bb9260df389d08ab19661ebe76bed223d88`, `50210d90e3e76a55f92a175825f10c8a4a94739c`, `cb792ef34f0c217ac85135ad4a9934f261adca1f`, `1bdf53662e3b8df75f0965d4a09a8b5f30c4077b`, `0c8315163b9af5323f548abc72d4d15a1c877ff1`
