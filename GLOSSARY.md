# XDPoS domain

Vocabulary for the XDPoS chain: the genesis and chain configuration its networks run from, the block schedule its validators run to, the block processing steps applied before the first transaction, the calldata pricing its transactions pay, the chain data those blocks are stored in, and the wire protocol its nodes speak.

Links to XDC-only files (`params/config_xdpos.go`, `consensus/XDPoS/...`, `core/types/consensus_v2.go`) and the XDC helpers in `core/state_processor.go` resolve once the port lands; this tree currently carries the geth v1.17.11 baseline.

## Language

### Schedule

**gap block**:
The block at intra-epoch residue `Epoch - Gap` (the **gap trigger**) near the end of epoch N whose committed state supplies epoch N+1's masternode set; its absolute height is `Gap` blocks before epoch N+1 starts (the **gap offset**). `params.XDPoSConfig.GapBlockNumber` returns that governing absolute height, or `0` as the chain-start fallback when the epoch starts no farther than `Gap` into the chain.
_Avoid_: checkpoint block, gap height
_See_: [ADR-0003](docs/adr/0003-enforce-gap-within-epoch.md)

**gap offset**:
The field `Gap` of `params.XDPoSConfig`: the number of blocks between the gap block and the epoch switch that follows it.
_Avoid_: gap size, gap length, gap distance

**gap trigger**:
The intra-epoch residue `Epoch - Gap` at which each epoch's gap block falls (returned by `GapTrigger`).
_Avoid_: gap height, checkpoint trigger
_See_: [ADR-0003](docs/adr/0003-enforce-gap-within-epoch.md)

**XDPoS schedule**:
The rule that places one gap block inside each epoch, fixed by the epoch length and gap offset and judged by `(*params.XDPoSConfig).CheckSchedule` through `CheckConfigForkOrder` (with the earlier gate in `core`). The engines do not repair a missing epoch, and the shared predicates and guards live in `params`.
_Avoid_: gap schedule, gap config, checkpoint schedule, epoch/gap pair, checkpoint spacing
_See_: [ADR-0003](docs/adr/0003-enforce-gap-within-epoch.md)

**reward checkpoint**:
The block at which the v1 engine pays out masternode rewards, every `RewardCheckpoint` blocks. The interval is configured independently of the epoch, so a reward checkpoint is not necessarily an epoch switch block and can coincide with a gap block.
_Avoid_: reward block, reward epoch, payout block

### Block schedule

**epoch**:
The unit the validator schedule runs on, `Epoch` in the chain config (900 on mainnet), counted in blocks under the v1 engine and in rounds under the v2 engine; at each epoch switch block the masternode set is re-taken.
_Avoid_: cycle, term
_See_: [params/config_xdpos.go](params/config_xdpos.go), [consensus/XDPoS/engines/engine_v2/epochSwitch.go](consensus/XDPoS/engines/engine_v2/epochSwitch.go)

**epoch switch block**:
The block that opens a new epoch — under v1 the block whose number is a multiple of `Epoch`, under v2 the first block whose round falls in a new epoch of rounds.
_Avoid_: epoch boundary, checkpoint block
_See_: [consensus/XDPoS/engines/engine_v1/engine.go](consensus/XDPoS/engines/engine_v1/engine.go), [consensus/XDPoS/engines/engine_v2/epochSwitch.go](consensus/XDPoS/engines/engine_v2/epochSwitch.go)

**round**:
The cumulative consensus round counter carried by v2 blocks, `types.Round`; a validator's turn is decided per round, and a timeout moves the chain to the next one and resets the timeout pools. Rounds are not epoch-local: an epoch is derived from `round / Epoch` plus `V2.SwitchEpoch`, and the counter keeps increasing across epoch switches.
_Avoid_: step, attempt
_See_: [core/types/consensus_v2.go](core/types/consensus_v2.go), [consensus/XDPoS/engines/engine_v2/engine.go](consensus/XDPoS/engines/engine_v2/engine.go)

**vote lock**:
The quorum certificate a validator is locked on for voting: the certificate for the block it most recently certified, so a validator votes for a proposal that extends the locked block or carries a certificate of a higher round. Locking on the parent certificate carried in the certified block's header would let a same-height sibling of the certified block pass the voting rule.
_Avoid_: lock QC, parent lock, stored lock
_See_: [plan.md](docs/port-geth/plan.md), [u06-consensus.md](docs/port-geth/u06-consensus.md)

**slot number**:
The position a block occupies in the chain, which on XDC is its block number: one block per position, and no header field carries it separately.
_Avoid_: slot, slot height, slot index
_See_: [ADR-0006](docs/adr/0006-define-slot-number-as-block-number.md), [NewEVMBlockContext](core/evm.go)

**masternode**:
A node in the validator set that signs blocks and votes, capped by `MaxMasternodes`; the set is snapshotted at each epoch's gap block.
_Avoid_: master node, witness
_See_: [consensus/XDPoS/utils/types.go](consensus/XDPoS/utils/types.go), [params/config_xdpos.go](params/config_xdpos.go)

### Chain data

**state window**:
The recent span of a chain whose state a pruning node still holds, set by `StateHistory` in the path database (`triedb/pathdb.Config`); the upstream default is `FullImmutabilityThreshold` blocks, while the port sets XDC to full state history (`StateHistory=0`, `TrienodeHistory=0`, plan §5.3.1). `TriesInMemory` bounds the trie layers held in RAM and does not set the state-history window.
_Avoid_: pruning window, retention window

**committed block**:
The XDPoS v2 block finalized by the three-chain commit rule; its height and hash form the lower bound for reorg, `SetHead` and startup rewind guards, and are persisted in an XDC-only marker so the guard holds across a restart before the engine loads state. Fork choice prefers a block extending the committed block over a head on another branch.
_Avoid_: finalized block (for the XDPoS v2 safety marker)
_See_: [plan.md](docs/port-geth/plan.md)

**main state trie**:
The account and storage trie whose root is the block header's state root; it uses geth's pathdb + snapshot stack with state history and snap state sync.
_Avoid_: world state trie, primary trie
_See_: [plan.md](docs/port-geth/plan.md) §5.3.1, [ADR-0014](docs/adr/0014-store-xdcx-lending-tries-on-hash-scheme-triedb.md)

**auxiliary trie**:
One of the `XDCx` order-book or `XDCxlending` lending-book tries, whose roots are carried by special transactions rather than the block header state root and which are read at historical blocks. They live in the separate `<datadir>/XDCx` side database on a hash-scheme `triedb.Database` and keep arbitrary historical roots; they are not pathdb layers or part of the main state trie.
_Avoid_: side trie, secondary trie, XDCx state trie
_See_: [ADR-0014](docs/adr/0014-store-xdcx-lending-tries-on-hash-scheme-triedb.md), [plan.md](docs/port-geth/plan.md) §5.3.1

**fork ancestry**:
The depth below the head that the downloader treats as still reorganisable: `params.FullImmutabilityThreshold` blocks (90,000; `fullMaxForkAncestry` in the v1.17.11 downloader); dev-upgrade's `MaxForkAncestry = 3 * params.EpochDuration` resolves to the same 90,000 (`EpochDuration = 30,000`), so the port has no XDC/non-XDC difference here. Below it a chain segment is immutable.
_Avoid_: reorg depth, rollback limit

**block access list (BAL)**:
The EIP-7928 per-block record of the accounts, storage slots and state changes a block's execution accessed, committed through the header's `BlockAccessListHash` on Amsterdam-active blocks. XDC public networks do not schedule Amsterdam and keep `BlockAccessListHash` nil; only the six built-in `AmsterdamBlock=0` test configurations use geth's BAL semantics, and snap/2 syncs and heals state from BALs.
_Avoid_: access list, block access record
_See_: [plan.md](docs/port-geth/plan.md) §5.2.7, [ADR-0010](docs/adr/0010-select-snap-sync-version.md)

**total difficulty**:
The cumulative sum of block difficulties from genesis (`TD(block) = TD(parent) + block.Difficulty()`). geth v1.17.11 removed it, while XDC keeps it for `IsXDC()` chains as a wire-only derived cache for legacy `eth/100/165/166` handshake and NewBlock conversion, never for fork choice, RPC or ethstats, which instead use the committed-branch preference and the block-number head rule.
_Avoid_: chain difficulty, cumulative difficulty
_See_: [ADR-0011](docs/adr/0011-keep-xdc-total-difficulty-as-derived-legacy-cache.md)

### Chain configuration

**built-in network configuration**:
The chain configuration shipped with the node for one of the XDC networks: mainnet (chain ID 50), Apothem (51), devnet (551) or Localnet (5151). Mainnet, Apothem and devnet are selected by their built-in genesis hash; Localnet is only the bundled `LocalnetChainConfig` profile for chain ID 5151 (chainspec, name mapping and golden/custom-config use), with no fixed genesis hash, no embedded localnet genesis, and no automatic chain-ID-based selection or field hydration/backfill. A custom Localnet chain must supply a complete explicit XDC genesis/config, XDC status is decided solely by `IsXDC()` or a built-in genesis hash, and a supplied genesis with a built-in genesis hash must carry the same configuration.
_Avoid_: default chain config, preset chain config
_See_: [ADR-0008](docs/adr/0008-geth-native-genesis-config.md)

**chain configuration backfill**:
The dev-upgrade behaviour of filling absent chain-configuration fields from bundled defaults or a generated field table. The port removes it: nothing is inferred or backfilled, a missing field stays unset, and validation fails only for a missing mandatory field while optional fork fields may remain unset.
_Avoid_: hydration, config merge, defaults fill
_See_: [ADR-0008](docs/adr/0008-geth-native-genesis-config.md)

**built-in configuration override**:
The dev-upgrade mechanism that let a supplied chain configuration replace the built-in one for the same genesis hash and recorded the replacement with a marker. The port removes the mechanism; `--allow-builtin-config-override` survives only as deprecated syntax.
_Avoid_: custom built-in config, override marker
_See_: [ADR-0008](docs/adr/0008-geth-native-genesis-config.md)

**stored chain configuration**:
The chain configuration blob persisted in the database under a genesis hash (`ethereum-config-<genesis hash>`), as opposed to the bundled configuration in the running binary. A writable start or `XDC init` may replace it with the bundled configuration when compatible; a missing blob is an error requiring a resync, not a repair.
_Avoid_: chain config file, database config
_See_: [ADR-0008](docs/adr/0008-geth-native-genesis-config.md)

**built-in configuration update**:
The geth-native update of the stored chain configuration to the bundled one when a compatible configuration is loaded on a writable start or `XDC init`, without rewriting the genesis block, state or head. Incompatible changes refused by the always-refuse `CheckXDCCompatible` pre-check fail outright; only compatibility errors that escape that pre-check are handled by the **chain-config mismatch policy**. Read-only paths never write, and this replaces dev-upgrade's removed built-in drift adoption.
_Avoid_: drift adoption, config migration
_See_: [ADR-0008](docs/adr/0008-geth-native-genesis-config.md)

**fork switch order**:
The required ordering of the standard block-number/time fork slots and the 22 XDC fork fields, including special-case dependencies, the Gas2500x/EIP-1559 window and XDPoS schedule alignment. Upstream optional slots keep geth's existing `CheckConfigForkOrder`/`checkCompatible` checks; `PBTTime` sits outside this ordering and is checked by neither. The linear order covers the 16 linear XDC fields; the remaining six are five **special-case-only fork**s and one **unordered fork**.
_Avoid_: fork order list, fork sequence check
_See_: [ADR-0002](docs/adr/0002-require-standard-fork-sequence.md), [ADR-0008](docs/adr/0008-geth-native-genesis-config.md)

**special-case-only fork**:
A fork field excluded from the linear fork-order sequence whose ordering is enforced by a named special-case dependency on other forks plus dedicated validations (for `TIPBaseFeeBurnBlock`, scheduling requires the mandatory XDC fork-field non-nil checks (`TIPTRC21FeeBlock`/`Gas50xBlock`, explicit 0 allowed), the 4 system-contract address non-zero checks, `EIP1559Block` non-nil, and the at-or-before orderings `EIP1559Block`, `TIPTRC21FeeBlock` and `Gas50xBlock` all `<= TIPBaseFeeBurnBlock`). On XDC these are `Gas50xBlock`, `Gas2500xBlock`, `TIPBaseFeeBurnBlock`, `TIPProportionalRewardBlock` and `TIPFoundationWalletBlock`.
_Avoid_: non-linear fork
_See_: [ADR-0002](docs/adr/0002-require-standard-fork-sequence.md)

**unordered fork**:
A fork field excluded from both the linear fork-order sequence and every special-case dependency, accepted at any height. On XDC this is `TIPValidatorOrderBlock`.
_Avoid_: optional-order fork
_See_: [ADR-0002](docs/adr/0002-require-standard-fork-sequence.md)

**rule activation**:
The fork switch at which an EVM rule takes effect, which need not be the fork whose name the rule carries. On XDC configs EIP-2929, EIP-2930, EIP-3529, EIP-3541, EIP-3651 and EIP-3860 take effect at `EIP1559Block` while non-XDC configs keep geth's activation points, and rule activation is distinct from **fork switch order**.
_Avoid_: fork mapping, fork flag
_See_: [ADR-0013](docs/adr/0013-activate-deferred-evm-rules-at-eip1559.md), [plan.md](docs/port-geth/plan.md)

**genesis consistency test**:
The check that each embedded genesis file — mainnet, testnet and devnet — matches its built-in `params.*ChainConfig` and genesis hash, that the Go allocation constants for mainnet, testnet and devnet are checked against their default-genesis hashes, and, once added by the port, that the XDC `params/chainspecs/*.json` configuration agrees with both. All the representations listed above are kept (the unused `genesis/XDCxnet.json` is deleted) and the tests are a gate.
_Avoid_: genesis hash test, embedded genesis check
_See_: [ADR-0008](docs/adr/0008-geth-native-genesis-config.md)

**chain-config mismatch policy**:
The startup choice for a stored chain configuration incompatible with the current one on XDC configs: `exit`, `rewind-and-update`, `update-config-only` or `ignore-mismatch`; `exit` is the default and non-XDC configs keep geth's behavior. It applies only after the always-refuse `CheckXDCCompatible` pre-check and a geth `ConfigCompatError`, never gates a compatible **built-in configuration update**, and never overrides a pre-check refusal.
_Avoid_: config conflict policy, database policy
_See_: [ADR-0008](docs/adr/0008-geth-native-genesis-config.md)

**eth_config**:
The `eth` RPC method reporting `current`, `next` and `last` chain-configuration snapshots (geth EIP-7910), replacing `XDPoS_getConfig`. On XDC it adds `activationBlock` (the per-entry fork block; see ADR-0008), sets `activationTime` to 0 and `blobSchedule` to null, and omits `activeForks`, while non-XDC keeps geth's response.
_Avoid_: XDPoS_getConfig, chain config RPC
_See_: [ADR-0008](docs/adr/0008-geth-native-genesis-config.md)

**activationBlock**:
The per-entry `eth_config` field XDC emits (non-XDC omits it): for `current` the last fork `<= head` (0 when no fork exists), for `next` the first fork `> head`, and for `last` the final fork when `next != nil`; every entry's `forkId`, `precompiles` and `systemContracts` are evaluated at its `activationBlock`, and `current.activationBlock` is never an arbitrary between-fork head value.
_Avoid_: active fork block, fork height
_See_: [plan.md](docs/port-geth/plan.md) §5.2.5, [ADR-0008](docs/adr/0008-geth-native-genesis-config.md)

**fork ID**:
The EIP-2124 identifier of a chain's fork history, exchanged in p2p handshakes and discovery and reported as `forkId` in `eth_config`. XDC computes it from block-number forks only, ignoring time and geth's timestamp heuristic, while non-XDC keeps geth's block-plus-time calculation.
_Avoid_: fork hash, network ID
_See_: [plan.md](docs/port-geth/plan.md) §5.2.1

### Block processing

**block level hooks**:
The four XDC state changes applied before the first transaction of a block: TIPSigning signer-account removal, Multicall3 install, EIP-7997 deterministic deployment factory install and the XDC parent-hash history write. On XDC `core.PreExecution` applies the DAO fork change first and then these hooks: the parent-hash history write takes the place of geth's EIP-2935 step and EIP-4788 is skipped, while non-XDC keeps geth's sequence by `IsXDC()`.
_Avoid_: pre-execution calls, system calls, XDC EIP-2935 system call
_See_: [ApplyBlockLevelHooks](core/state_processor.go), [plan.md](docs/port-geth/plan.md) §5.2.7, [u09-execution-state.md](docs/port-geth/u09-execution-state.md)

**deterministic deployment factory**:
The keyless CREATE2 factory at `0x4e59b44847b379578588920cA78FbF26c0B4956C` (EIP-7997), installed into the state by the block level hooks on Amsterdam-active blocks after block 0 (the hook skips block 0 even where `AmsterdamBlock=0`) with the EIP's runtime code and a nonzero nonce: 1 on a fresh account, kept as is when the account already carries one. Its address and code are shared with other EVM chains so CREATE2 deployments land at the same addresses; public XDC networks do not schedule Amsterdam, while the six built-in XDC test configurations set `AmsterdamBlock=0`.
_Avoid_: CREATE2 factory, universal deployer, singleton factory
_See_: [ApplyEIP7997HardFork](core/state_processor.go), [params/protocol_params.go](params/protocol_params.go)

### Transaction pricing

**calldata floor**:
The minimum gas a transaction pays for its data, counted in **calldata token**s from Prague on (`IsPrague`, EIP-7623): a gas limit below it rejects the transaction before execution, and execution using less is topped up to it. Before Amsterdam it prices calldata bytes only, while from Amsterdam every byte is four tokens (64 gas), each access-list address/storage key adds 20/32 bytes (1,280/2,048 gas, EIP-7981), and the floor is anchored to **intrinsic base cost**.
_Avoid_: data gas, calldata gas
_See_: [FloorDataGas](core/state_transition.go), [plan.md](docs/port-geth/plan.md) §5.2.7

**intrinsic base cost**:
The base part of intrinsic gas, charged before calldata and authorization costs: before Amsterdam a flat 21,000, or 53,000 for contract creation under Homestead, and from Amsterdam the per-resource EIP-2780 decomposition (sender, recipient/creation and value-transfer components) that is also the calldata floor base.
_Avoid_: base cost, transaction base
_See_: [intrinsicBaseGasEIP2780](core/state_transition.go), [TxBaseCost2780](params/protocol_params.go), [plan.md](docs/port-geth/plan.md) §5.2.7

**calldata token**:
The unit the calldata floor is counted in (from Prague on; before Prague no floor applies) — one per zero byte and four per non-zero byte from Prague and before Amsterdam, four per byte from Amsterdam on, with an access list entry adding 20 bytes per address and 32 per storage key (EIP-7981) — multiplied by the per-token cost to obtain the floor.
_Avoid_: byte weight, token count
_See_: [TxTokenPerNonZeroByte](params/protocol_params.go)

**base fee**:
The per-gas price of the tier active from `EIP1559Block` on, carried by an ordinary transaction as the base-fee part of its fee; a transaction exempt from the price check can be priced below it, even at zero. Before `EIP1559Block` no non-genesis header carries one, while a genesis header may carry an explicit `baseFeePerGas` that is retained as the genesis `BaseFee` even when `IsEIP1559(0)` is false (affecting the genesis hash); allocation and burning — including the fork-coincidence exception, unregistered-owner and special-transaction cases, and block-signer fee removal from `TIPSigning` on — follow ADR-0007.
_Avoid_: baseFee, network fee, protocol fee
_See_: [core/state_transition.go](core/state_transition.go), [ADR-0007](docs/adr/0007-burn-the-base-fee.md), [plan.md](docs/port-geth/plan.md) §5.3.2

**tip**:
The part of a transaction fee above the base fee, paid for a non-special transaction to the registered owner of the masternode that proposed the block above `TIPTRC21FeeBlock` (who receives the whole fee, base fee included, until `TIPBaseFeeBurnBlock` activates, and only the tip from `max(TIPBaseFeeBurnBlock, TIPTRC21FeeBlock + 1)` on; on networks where `TIPBaseFeeBurnBlock` is unset the owner keeps the whole fee) and to the coinbase at or below it; a transaction to the randomize contract or the block signers credits no tip.
_Avoid_: priority fee, miner tip
_See_: [core/state_transition.go](core/state_transition.go), [ADR-0007](docs/adr/0007-burn-the-base-fee.md)

### Wire protocol

**eth capability**:
The devp2p capability XDPoSChain advertises under the name "eth": legacy XDC100/165/166 keep the legacy XDC wire shapes, XDC172 uses geth ETH72 cumulative semantics plus XDC BFT/Order-Lending extensions, and non-XDC configurations retain upstream ETH69–72.
_Avoid_: xdc capability

**xdc version**:
A wire-protocol version of the eth capability — `XDC172`, `XDC166`, `XDC165`, `XDC100` — numbered apart from geth's `ETH69–72` names on purpose; the port removes `XDC164` (dev-upgrade still advertises it) and `XDC167–171` are neither implemented nor advertised.
_Avoid_: eth version, protocol version

**snap sync version**:
The snap state-syncer generation geth selects once at startup: snap/1 syncs state by trie-node requests, while snap/2 requests block access lists and falls back to full sync when BALs are unavailable. XDC chooses between them by block height (`AmsterdamBlock` non-nil and local head at least `AmsterdamBlock + 64` with no unfinished snap/1 progress) instead of geth's `AmsterdamTime + 1h`, with `--snap-v2` / `--snap.v2` as the tri-state override.
_Avoid_: snapshot version, sync mode
_See_: [ADR-0010](docs/adr/0010-select-snap-sync-version.md)

**request id**:
The `uint64` a request/response message pair carries and echoes back on the reply: `XDC166` wraps its headers, bodies, node data, receipts and pooled transactions requests/responses; `XDC172` uses geth's request-id wrapping for every request/response pair (headers, bodies, receipts including the ETH70 partial-receipt continuation, pooled transactions, BAL and cells); legacy `XDC165`/`XDC100` request packets carry none. Status and broadcast messages carry no request id.
_Avoid_: correlation id, nonce, sequence number
_See_: [eth/protocols/eth/dispatcher.go](eth/protocols/eth/dispatcher.go)

**BFT message**:
One of the three consensus messages the eth capability carries: vote, timeout, and sync info.
_Avoid_: consensus message
