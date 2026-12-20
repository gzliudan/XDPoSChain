# Task Index Master Table

This table summarizes the 16 sub-plans, ordered by global task number; task scope and constraints are described in each sub-plan.

## [U01 Baseline Import and Engineering Files](u01-baseline.md)

Unit-level prerequisites: None

| ID      | Status | Commit | Depends on | Work content                                               |
| :------ | :----- | :----- | :--------- | :--------------------------------------------------------- |
| U01-010 |        |        |            | Import geth baseline code and rewrite module paths         |
| U01-020 |        |        |            | Port XDC Makefile and build toolchain                      |
| U01-030 |        |        |            | Port XDC CI workflows and container files                  |
| U01-040 |        |        |            | Port lint, pre-commit, and repository ignore configuration |
| U01-050 |        |        |            | Port AGENTS, docs, resources, and agent configuration      |
| U01-060 |        |        |            | Add cmd/XDC entrypoint and adjust command set              |
| U01-070 |        |        |            | Port internal test helpers and test fixtures               |
| U01-080 |        |        | U01-020; U01-040 | Upgrade golangci-lint to v2.16.0                           |

## [U02 common and Data Type Encoding](u02-common-types.md)

Unit-level prerequisites: U01

| ID      | Status | Commit | Depends on | Work content                                                   |
| :------ | :----- | :----- | :--------- | :------------------------------------------------------------- |
| U02-010 |        |        |            | Port XDC address format, prefix, and system contract addresses |
| U02-020 |        |        |            | Port shared XDC constants, denylist, and countdown support     |
| U02-030 |        |        |            | Port XDPoS block header fields and RLP encoding                |
| U02-040 |        |        |            | Port XDPoS V2 consensus structure encoding                     |
| U02-050 |        |        |            | Port Order transaction structure and signing                   |
| U02-060 |        |        |            | Port Lending transaction structure and signing                 |
| U02-070 |        |        |            | Port special transaction classification and RLP test vectors   |
| U02-080 |        |        |            | Port frozen XDC sorting comparator                             |

## [U03 params, ChainConfig, and ForkID](u03-params.md)

Unit-level prerequisites: U01, U02 (common/types)

| ID      | Status | Commit | Depends on | Work content                                                                      |
| :------ | :----- | :----- | :--------- | :-------------------------------------------------------------------------------- |
| U03-010 |        |        |            | Port ChainConfig XDC fork fields and JSON handling                                |
| U03-020 |        |        | U03-010    | Port block-number fork fields and Amsterdam switch                                |
| U03-030 |        |        |            | Port XDPoSConfig validation and legacy JSON spelling compatibility                |
| U03-040 |        |        |            | Port XDC fork rules and validation helpers                                        |
| U03-050 |        |        | U03-020    | Port built-in network configs, bootnodes, and protocol parameters                 |
| U03-060 |        |        |            | Extend XDC fork compatibility checks and remove backfill/compatibility dual track |
| U03-070 |        |        |            | Port XDC gas tier fee table                                                       |
| U03-080 |        |        |            | Adapt EIP-1559 base fee helpers to XDC block-number semantics                     |
| U03-090 |        |        |            | Port XDC fork ID dual-track calculation, GatherForks, and golden tests            |
| U03-100 |        |        |            | Harden XDPoS schedule and V2 config validation                                    |
| U03-110 |        |        | U03-020    | Implement and test XDC rule activation mapping and signer selection              |
| U03-120 |        |        | U03-050    | Implement XDC config defaults, TOML presence and per-field precedence            |

## [U04 Arbitrary-Precision Balance Baseline, rawdb Accessors, and core/state XDC Readers](u04-execution-base.md)

Unit-level prerequisites: U01, U02, U03

| ID      | Status | Commit | Depends on | Work content                                                   |
| :------ | :----- | :----- | :--------- | :------------------------------------------------------------- |
| U04-010 |        |        |            | Preserve arbitrary-precision account balances and BAL encoding |
| U04-020 |        |        | U04-010    | Port XDC rawdb accessors                                       |
| U04-030 |        |        | U04-010    | Port XDC state readers and TRC21 readers                       |

## [U05 XDCx/tradingstate and XDCxlending/lendingstate](u05-xdcx-state.md)

Unit-level prerequisites: U04

| ID      | Status | Commit | Depends on | Work content                                |
| :------ | :----- | :----- | :--------- | :------------------------------------------ |
| U05-010 |        |        | U04-030    | Port XDCx tradingstate state package        |
| U05-020 |        |        | U05-010    | Port XDCxlending lendingstate state package |

## [U06 Consensus Engines and Engine Verification](u06-consensus.md)

Unit-level prerequisites: U01, U02, U03, U04, U05

| ID      | Status | Commit | Depends on | Work content                                                      |
| :------ | :----- | :----- | :--------- | :---------------------------------------------------------------- |
| U06-020 |        |        |            | Port shared consensus utilities and types                         |
| U06-030 |        |        |            | Port vote/timeout pools and masternode ordering rules             |
| U06-055 |        |        |            | Port insertion-error classification scaffold and test fixture     |
| U06-060 |        |        |            | Port engine_v1 snapshot and utility functions                     |
| U06-070 |        |        |            | Port engine_v1 header verification and cascade checks             |
| U06-100 |        |        |            | Port full engine_v2 engine, snapshot, epoch switch, verification, voting, timeout, forensics, relay, and mining |
| U06-105 |        |        |            | Port root adaptor, verify chain reader, and RPC API               |
| U06-110 |        |        | U06-055; U06-105 | Port V2 gas limit bounds and seal verification                    |
| U06-120 |        |        | U06-055; U06-100 | Harden BFT voting/QC/timeouts and header verification             |
| U06-130 |        |        |            | Fix verification cache, batch processing, and epoch switch issues |
| U06-140 |        |        |            | Add V1/V2 consistency, cross-client vectors, and BFT regressions  |
| U06-150 |        |        |            | Port proposed-block predicate gating                              |

## [U07 Genesis and Startup](u07-genesis.md)

Unit-level prerequisites: U01, U02, U03, U06

| ID      | Status | Commit | Depends on | Work content                                              |
| :------ | :----- | :----- | :--------- | :-------------------------------------------------------- |
| U07-010 |        |        |            | Port embedded XDC genesis resources and consistency tests |
| U07-020 |        |        |            | Port XDC genesis construction and network selection       |
| U07-030 |        |        |            | Switch to geth SetupGenesisBlock/LoadChainConfig          |
| U07-040 |        |        |            | Remove automatic genesis state recovery and keep set-head |
| U07-045 |        |        | U07-030    | Persist and guard XDC committed block marker in core      |
| U07-050 |        |        | U07-045    | Keep thin chain-config mismatch policy layer              |
| U07-060 |        |        | U06-100; U07-045 | Clean up SetHead and parse --set-head                     |
| U07-070 |        |        |            | Add genesis and config simplification regression matrix   |

## [U08 contracts and XDCx/lending Services](u08-contracts-xdcx.md)

Unit-level prerequisites: U01, U02, U03, U04, U05, U06

| ID      | Status | Commit | Depends on                | Work content                                              |
| :------ | :----- | :----- | :------------------------ | :-------------------------------------------------------- |
| U08-010 |        |        |                           | Port blocksigner contract wrappers and bindings           |
| U08-020 |        |        |                           | Port multisigwallet contract wrappers and bindings        |
| U08-030 |        |        |                           | Port randomize contract wrappers and bindings             |
| U08-040 |        |        |                           | Port trc21issuer contract wrappers, bindings, and mocks   |
| U08-050 |        |        |                           | Port validator contract wrappers and bindings             |
| U08-060 |        |        |                           | Port contract fixtures, Solidity 0.6 examples, and README |
| U08-070 |        |        |                           | Port shared contract utilities and tests                  |
| U08-080 |        |        |                           | Port XDCx contract sources, bindings, and code generation |
| U08-090 |        |        |                           | Port XDCx contract wrappers, mocks, and test helpers      |
| U08-100 |        |        |                           | Port XDCxDAO leveldb database interface                   |
| U08-110 |        |        | U08-100                   | Port XDCx order processing, token, and XDCx service       |
| U08-120 |        |        |                           | Port XDCxlending order processing and service             |
| U08-130 |        |        | U08-100; U08-110; U08-120 | Port mock backend XDC helpers                             |

## [U09 Execution, State Transition, and XDC Storage Adaptation](u09-execution-state.md)

Unit-level prerequisites: U01, U02, U03, U04, U05, U06, U07, U08

| ID      | Status | Commit | Depends on | Work content                                                                   |
| :------ | :----- | :----- | :--------- | :----------------------------------------------------------------------------- |
| U09-010 |        |        |            | Port core/vm XDCx price helpers                                                |
| U09-020 |        |        | U03-110    | Port Prague EIP-2028 pricing and precompile set                                |
| U09-030 |        |        | U03-110    | Port XDC state transition and EIP-1559/Gas2500x fee rules                      |
| U09-040 |        |        |            | Port EIP-2935 gating, TIPSigning hooks, and special transaction fixes          |
| U09-050 |        |        | U07-020                   | Port block/token validators and XDC schedule types                             |
| U09-060 |        |        | U09-040; U09-050 | Port special transaction dispatch, replay, and XDCx/lending validation windows |
| U09-070 |        |        |            | Port non-EVM and special transaction tracing behavior                          |
| U09-080 |        |        |            | Add state-root mismatch/no-canonize regressions and sidechain hardening     |
| U09-090 |        |        |            | Add state root, history window, and XDCx/lending trie vectors                  |
| U09-100 |        |        | U09-040    | Port Prague Multicall3 and Amsterdam EIP-7997 installation                     |

## [U10 Node Integration, Hooks, BFT, and Miner](u10-node-hooks.md)

Unit-level prerequisites: U03, U06, U07, U08, U09

| ID      | Status | Commit | Depends on | Work content                                                                |
| :------ | :----- | :----- | :--------- | :-------------------------------------------------------------------------- |
| U10-010 |        |        |            | Wire XDPoS engine factory selection                                         |
| U10-015 |        |        |            | Port XDC reward inflation and halving math helpers                         |
| U10-020 |        |        | U10-015    | Port hooks framework and engine_v1 hooks                                    |
| U10-030 |        |        | U06-055; U10-015 | Port engine_v2 hooks, reward checkpoint, and penalties                      |
| U10-040 |        |        |            | Port foundation wallet rotation and XDC-12 hooks                            |
| U10-050 |        |        |            | Port reward calculation logic                                               |
| U10-060 |        |        |            | Port BFT handler and message queue                                          |
| U10-070 |        |        |            | Port future timeout buffer and relay deduplication                          |
| U10-080 |        |        | U07-045    | Port side-block finality and committed reorg protection                     |
| U10-090 |        |        |            | Port XDC worker, transaction ordering, and unconfirmed block logic          |
| U10-100 |        |        | U03-120    | Port special transaction injection, gas defaults, and pending tip filtering |
| U10-110 |        |        | U07-060; U10-015; U10-020; U10-030 | Wire backend hooks and XDPoS engine lifecycle                           |
| U10-120 |        |        |            | Register XDPoS RPC namespace                                                |
| U10-130 |        |        | U10-015; U10-020; U10-030; U10-110 | Add TIPEpochHalvingBlock and reward wiring regressions             |
| U10-140 |        |        |            | Port Reward 2.0, continuous penalties, and checkpoint fixes                 |
| U10-150 |        |        |            | Port TIPBaseFeeBurn, TIPValidatorOrder, and TIPFoundationWallet             |
| U10-160 |        |        | U10-070    | Harden BFT sync queue, broadcast, and NewBlockHashes announcement cap                         |
| U10-170 |        |        | U10-110    | Port consensus integration test suites                                         |

## [U11 State Database (triedb/pathdb, Full History, and Legacy DB Rejection)](u11-statedb.md)

Unit-level prerequisites: U03, U05, U06, U08, U09, U10

| ID      | Status | Commit | Depends on | Work content                                              |
| :------ | :----- | :----- | :--------- | :-------------------------------------------------------- |
| U11-010 |        |        |            | Wire pathdb/snapshot state storage                        |
| U11-020 |        |        | U03-120    | Configure XDC full-history defaults and full sync         |
| U11-030 |        |        |            | Reject legacy XDC datadir versions                        |
| U11-040 |        |        | U05-010; U05-020 | Map XDCx/lending auxiliary tries to hash-scheme side DB |
| U11-050 |        |        |            | Add XDC state root and history replay vectors             |
| U11-060 |        |        | U06-055; U10-080          | Port startup canonical cleanup, TD wire cache, committed-branch/TD-free head rule, and state memory hardening |

## [U12 Sync Stack, Gap Snapshots, and History Backfill](u12-sync-backfill.md)

Unit-level prerequisites: U06, U10, U11

| ID      | Status | Commit | Depends on | Work content                                                     |
| :------ | :----- | :----- | :--------- | :--------------------------------------------------------------- |
| U12-010 |        |        |            | Port gapPivotNumbers, gap pivot sync, and snapshot persistence   |
| U12-020 |        |        |            | Port reward gap snapshots and below-pivot handling               |
| U12-030 |        |        | U10-080    | Port pivot commit, reorg clamp, and fastsync pivot CLI           |
| U12-040 |        |        |            | Port snap server and snap/1–2 capability gating                  |
| U12-050 |        |        |            | Integrate snap sync and XDC gap snapshot fallback                |
| U12-060 |        |        |            | Port post-snap/fast history backfill                             |
| U12-070 |        |        | U12-050; U12-060 | Harden sync application and backfill scan triage                 |
| U12-080 |        |        | U06-055    | Port gap snapshot verification and fast-sync recovery fixes      |
| U12-090 |        |        |            | Harden sync timeouts, ancestor search, and peer handling         |
| U12-100 |        |        | U06-055    | Harden import, reorg, and peer attribution error classification  |
| U12-110 |        |        |            | Port XDC sync driver, downloader handoff, and verification split |
| U12-120 |        |        | U12-110    | Bind fast-sync epoch-switch validator lists to a pinned pivot    |
| U12-130 |        |        | U12-120    | Check fast-sync epoch-switch validator order before pivot commit |

## [U13 Legacy P2P (XDC100/165/166), Version Negotiation, and Discovery/ENR](u13-legacy-p2p.md)

Unit-level prerequisites: U03, U10, U11, U12

| ID      | Status | Commit | Depends on | Work content                                                           |
| :------ | :----- | :----- | :--------- | :--------------------------------------------------------------------- |
| U13-010 |        |        | U11-060; U12-010; U12-080; U12-090 | Port legacy XDC100/165/166 version table and status packets |
| U13-020 |        |        |            | Port legacy message codes and handler tables                           |
| U13-030 |        |        | U11-060    | Port legacy broadcast and transaction/block routing                    |
| U13-040 |        |        |            | Port XDC Ping/ENR packet numbers 5/6/7                                 |
| U13-050 |        |        | U03-090                   | Add ENR eth entry and fork-ID filter XDC regressions               |
| U13-060 |        |        |            | Port peer allowlist/denylist and discovery policy                      |
| U13-070 |        |        |            | Remove per-peer dual connections and synchronize peer disconnect pairs |
| U13-080 |        |        |            | Port XDC ExtIP.AddMapping zero-extport default                         |
| U13-090 |        |        |            | Port QUIC/WebTransport browser-peer hardening, webtx XDC deltas, and QUIC flags |
| U13-100 |        |        | U13-090    | Harden QUIC CONNECT and pre-TLS inbound handling                       |

## [U14 XDC172 P2P (geth ETH72 Cumulative Semantics)](u14-xdc172-p2p.md)

Unit-level prerequisites: U04, U10, U13

| ID      | Status | Commit | Depends on | Work content                                                              |
| :------ | :----- | :----- | :--------- | :------------------------------------------------------------------------ |
| U14-010 |        |        |            | Port ETH69 status and block range update semantics                        |
| U14-020 |        |        |            | Port ETH70 partial receipt requests                                       |
| U14-030 |        |        | U04-010                   | Port ETH71 block access list messages                                     |
| U14-040 |        |        |            | Port ETH72 cells, custody, and pooled metadata                            |
| U14-050 |        |        |            | Add XDC172 BFT and Order/Lending extensions                               |
| U14-060 |        |        |            | Restore XDC172 NewBlockHashes/NewBlock propagation                        |
| U14-070 |        |        |            | Implement exact version-family dispatch and retain upstream ETH69–72 path |
| U14-090 |        |        |            | Harden block propagation, broadcast queues, and NewBlock parking         |
| U14-100 |        |        |            | Add XDC172 ethtest suite and test fixtures                                |

## [U15 txpool, miner/txpool Hardening, and fetcher](u15-txpool.md)

Unit-level prerequisites: U03, U09, U10, U12, U14

| ID      | Status | Commit | Depends on | Work content                                                                       |
| :------ | :----- | :----- | :--------- | :--------------------------------------------------------------------------------- |
| U15-010 |        |        | U03-110; U10-110 | Port special transaction fast path, far-future nonce queue, and validation         |
| U15-020 |        |        |            | Port TRC21 balance and fee capacity admission checks                               |
| U15-030 |        |        |            | Port Gas2500x price floor and underpriced transaction sweep                        |
| U15-040 |        |        |            | Port local tracker floor hold-back and journal replacement rules                   |
| U15-050 |        |        | U03-120    | Port Gas2500x tip ceiling and zero-tip admission                                   |
| U15-060 |        |        |            | Port EVM-routed special transaction gas checks                                     |
| U15-070 |        |        |            | Port order pool, journal, and transaction lists                                    |
| U15-080 |        |        |            | Port lending pool, journal, and transaction lists                                  |
| U15-090 |        |        |            | Port pooled metadata and version-family transaction broadcast                      |
| U15-100 |        |        |            | Harden admission, queues, and event handling                                       |
| U15-110 |        |        | U12-110    | Port block fetcher, PrepareBlock precomputation, and parking                       |
| U15-120 |        |        | U15-110    | Fix parked signature, future block, and miner liveness                             |
| U15-130 |        |        |            | Port XDC block completion, announcement cap, and delivery allowance retry behavior |
| U15-140 |        |        |            | Apply txpool audit and scan triage hardening                                       |

## [U16 RPC/API, web3ext, CLI, and Documentation](u16-rpc-cli.md)

Unit-level prerequisites: U01, U02, U03, U04, U05, U06, U07, U08, U09, U10, U11, U12, U13, U14, U15

| ID      | Status | Commit | Depends on        | Work content                                                              |
| :------ | :----- | :----- | :---------------- | :------------------------------------------------------------------------ |
| U16-010 |        |        |                   | Port XDPoS RPC core API and response structures                           |
| U16-020 |        |        | U16-010           | Port XDPoS reward, snapshot, and masternode RPCs               |
| U16-030 |        |        |                   | Port XDC-specific eth_* methods, admin import/export, and offline import-path fixes |
| U16-040 |        |        |                   | Port XDC-adapted eth_config, protocol version, and nodeInfo               |
| U16-050 |        |        |                   | Align fee cap, library link prefix fixes, and proof helpers               |
| U16-060 |        |        |                   | Port XDPoS web3ext method table and module registration                   |
| U16-070 |        |        | U03-120           | Port XDC CLI flags, aliases, and network selection                        |
| U16-080 |        |        | U16-070           | Align XDC Gas2500x/EIP-1559 RPC formulas and estimateGas timeout          |
| U16-090 |        |        | U16-070           | Change vmtrace flags to hyphen style and retain dotted aliases            |
| U16-100 |        |        | U16-070 | Port runtime config, staking lifecycle, and startup checks                |
| U16-110 |        |        | U16-070           | Port XDC-15 pending transaction subscription isolation                    |
| U16-120 |        |        |                   | Port finalized block number, RPC validation/timeouts, and interface fixes |
| U16-130 |        |        | U16-070           | Port CLI defaults, db commands, key stripping, and RPC limits             |
| U16-140 |        |        |                   | Port complete puppeth implementation, schedule validation, and UX fixes   |
| U16-150 |        |        | U16-070; U16-110  | Generate and embed XDC filtermaps checkpoints                             |
| U16-160 |        |        | U16-010 - U16-150 | Update migration, protocol/API, and build documentation                   |
