# XDPoS domain

Vocabulary for the XDPoS chain: the genesis and chain configuration its networks run from, the block schedule its validators run to, the block processing steps applied before the first transaction, the calldata pricing its transactions pay, the chain data those blocks are stored in, and the wire protocol its nodes speak.

Links to XDC packages (`params/config_xdpos.go`, `consensus/XDPoS/...`, and the XDC helpers in `core/state_processor.go`) resolve once the port lands; this tree currently carries the geth v1.17.11 baseline.

## Language

### Schedule

**gap block**:
The block inside every epoch at which the next epoch's masternode set is prepared; it sits at the **gap trigger** height `Epoch - Gap`. The gap block governing a given epoch falls `Gap` blocks before that epoch starts, so it lies in the previous epoch; `params.XDPoSConfig.GapBlockNumber` returns that governing height, while `Gap` remains the **gap offset**.
_Avoid_: checkpoint block, gap height

**gap offset**:
The field `Gap` of `params.XDPoSConfig`: the number of blocks between the gap block and the epoch switch that follows it.
_Avoid_: gap size, gap length, gap distance

**gap trigger**:
The height inside each epoch at which the gap block falls, `Epoch - Gap`.
_Avoid_: gap height, checkpoint trigger

**XDPoS schedule**:
The rule that places one gap block inside each epoch, fixed by the epoch length and the gap offset. `(*params.XDPoSConfig).CheckSchedule` is the judgement, reached through `CheckConfigForkOrder`; `core` keeps the earlier gate. The engines no longer repair a missing epoch, and the shared predicates and their guards live in `params`.
_Avoid_: gap schedule, gap config, checkpoint schedule, epoch/gap pair, checkpoint spacing
_See_: [ADR-0003](docs/adr/0003-enforce-gap-within-epoch.md)

**reward checkpoint**:
The block at which the v1 engine pays out masternode rewards, every `RewardCheckpoint` blocks. The interval is configured independently of the epoch, so a reward checkpoint is not necessarily an epoch boundary and can coincide with a gap block.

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
The cumulative consensus attempt counter carried by v2 blocks, `types.Round`; a validator's turn is decided per round, and a timeout moves the chain to the next one and resets the timeout pools. Rounds are not epoch-local: an epoch is derived from `round / Epoch` plus `V2.SwitchEpoch`, and the counter keeps increasing across epoch switches.
_Avoid_: step, attempt
_See_: [core/types/consensus_v2.go](core/types/consensus_v2.go), [consensus/XDPoS/engines/engine_v2/engine.go](consensus/XDPoS/engines/engine_v2/engine.go)

**slot number**:
The position a block occupies in the chain, which on XDC is its block number: one block per slot, and no header field carries it separately.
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

**fork ancestry**:
The depth below the head that the downloader treats as still reorganisable: `params.FullImmutabilityThreshold` blocks (also `fullMaxForkAncestry` in the downloader) in the v1.17.11 base, where dev-upgrade's equivalent is `MaxForkAncestry = 3 * params.EpochDuration`; below it a chain segment is immutable.
_Avoid_: reorg depth, rollback limit

### Chain configuration

**built-in network configuration**:
The chain configuration shipped with the node for one of the XDC networks — mainnet (chain ID 50), Apothem (51), devnet (551) or Localnet (5151). Mainnet, Apothem and devnet are selected by their genesis hash; Localnet is the chain-ID-5151 profile. A supplied genesis with a built-in genesis hash must carry the same chain configuration.
_Avoid_: default chain config, preset chain config
_See_: [ADR-0008](docs/adr/0008-geth-native-genesis-config.md)

**chain configuration backfill**:
The dev-upgrade behaviour of filling absent chain-configuration fields from bundled defaults or a generated field table. The port removes it: a supplied chain configuration must be complete, and a missing field stays unset and fails validation.
_Avoid_: hydration, config merge, defaults fill
_See_: [ADR-0008](docs/adr/0008-geth-native-genesis-config.md)

**built-in configuration override**:
The dev-upgrade mechanism that let a supplied chain configuration replace the built-in one for the same genesis hash and recorded the replacement with a marker. The port removes the mechanism; `--allow-builtin-config-override` survives only as deprecated syntax.
_Avoid_: custom built-in config, override marker
_See_: [ADR-0008](docs/adr/0008-geth-native-genesis-config.md)

**fork switch order**:
The required ordering of the fork switches — the standard block-number slots and the upstream time/block slots preserved by geth (including `eip170Block`/`eip170Time`, MuirGlacier/ArrowGlacier/GrayGlacier, MergeNetsplit, BPO1–5 and Bogota) and the 22 XDC forks: required and optional fields, mandatory XDC fields and the four system contract addresses, the Constantinople/Petersburg/Istanbul rules, special-case dependencies, the Gas2500x/EIP-1559 window and the XDPoS schedule alignment.
_Avoid_: fork order list, fork sequence check
_See_: [ADR-0002](docs/adr/0002-require-standard-fork-sequence.md), [ADR-0008](docs/adr/0008-geth-native-genesis-config.md)

**genesis consistency test**:
The check that each embedded genesis file — mainnet, testnet and devnet — matches its built-in `params.*ChainConfig` and genesis hash, that the Go allocation constants for mainnet and testnet are checked against their default-genesis hashes, and, once added by the port, that the XDC `params/chainspecs/*.json` configuration agrees with both. All the representations listed above are kept (the unused `genesis/XDCxnet.json` is deleted) and the tests are a gate.
_Avoid_: genesis hash test, embedded genesis check
_See_: [ADR-0008](docs/adr/0008-geth-native-genesis-config.md)

**chain-config mismatch policy**:
The startup choice for a stored chain configuration incompatible with the current one: `exit`, `rewind-and-update`, `update-config-only`, or `ignore-mismatch`; `exit` is the default. It acts only after geth's compatibility check returns an error.
_Avoid_: config conflict policy, database policy
_See_: [ADR-0008](docs/adr/0008-geth-native-genesis-config.md)

**eth_config**:
The `eth` RPC method reporting current, next and last chain-configuration snapshots; each entry keeps geth's `activationTime`, `blobSchedule`, chain ID, fork ID, precompiles and system contracts and adds `activationBlock` (snapshot block on XDC, 0 on non-XDC). On XDC `activationTime` is 0 and `blobSchedule` is null; `activeForks` is not returned, and the method replaces `XDPoS_getConfig`.
_Avoid_: XDPoS_getConfig, chain config RPC
_See_: [ADR-0008](docs/adr/0008-geth-native-genesis-config.md)

### Block processing

**block level hooks**:
The state changes XDC block processing applies before the first transaction of a block: the TIPSigning removal of the legacy block signers account, the Multicall3 install after Prague whenever the account has no code, the EIP-7997 factory install after Amsterdam on the same condition and the EIP-2935 parent hash write. The DAO fork change is not one of them: the paths that process or generate a block apply it at `DAOForkBlock` on their own. In upstream v1.17.11 `core.PreExecution` applies the DAO fork and the EIP-4788 beacon-root call as well as EIP-2935; the port keeps those upstream pre-execution steps for non-XDC configurations rather than dropping them.
_Avoid_: pre-execution calls, system calls
_See_: [ApplyBlockLevelHooks](core/state_processor.go)

**deterministic deployment factory**:
The keyless CREATE2 factory at `0x4e59b44847b379578588920cA78FbF26c0B4956C` (EIP-7997), installed into the state by the block level hooks on Amsterdam-active blocks with the EIP's runtime code and a nonzero nonce: 1 on a fresh account, kept as is when the account already carries one. Its address and code are shared with other EVM chains so CREATE2 deployments land at the same addresses; public XDC networks do not schedule Amsterdam, while the six built-in XDC test configurations set `AmsterdamBlock=0`.
_Avoid_: CREATE2 factory, universal deployer, singleton factory
_See_: [ApplyEIP7997HardFork](core/state_processor.go), [params/protocol_params.go](params/protocol_params.go)

### Transaction pricing

**calldata floor**:
The minimum gas a transaction pays for its data, counted in calldata tokens; a gas limit below it rejects the transaction before execution, and an execution that used less is topped up to it. Before Amsterdam it counts the calldata bytes only, zero ones cheaper than non-zero; from Amsterdam every calldata byte costs the same four tokens, 64 gas, and the access list adds 20 bytes per address and 32 per storage key at the same rate — 1,280 and 2,048 gas (EIP-7981).
_Avoid_: data gas, calldata gas
_See_: [FloorDataGas](core/state_transition.go)

**intrinsic base cost**:
The sender-side part of the intrinsic gas. Before Amsterdam it is the flat 21,000, or 53,000 for a contract creation when Homestead is active (otherwise 21,000); from Amsterdam it is decomposed per resource (EIP-2780): 12,000 for the sender, 3,000 for a recipient touch or 12,000 extra for a creation, and 6,000 when value moves to a different account, while a self-transfer pays only the sender part.
_Avoid_: base cost, transaction base
_See_: [intrinsicBaseGasEIP2780](core/state_transition.go), [TxBaseCost2780](params/protocol_params.go)

**calldata token**:
The unit the calldata floor is counted in — one per zero byte and four per non-zero byte before Amsterdam, four per byte from Amsterdam on, with an access list entry adding 20 bytes per address and 32 per storage key (EIP-7981) — multiplied by the per-token cost to obtain the floor.
_Avoid_: byte weight, token count
_See_: [TxTokenPerNonZeroByte](params/protocol_params.go)

**base fee**:
From `EIP1559Block` on, the per-gas price of the tier active at the block, which an ordinary transaction carries as the base-fee part of its fee; a transaction exempt from the price check can be priced below it, even at zero. Before that fork no header carries a base fee, and the whole gas price goes to the coinbase at or below `TIPTRC21FeeBlock` and to the block proposer's registered owner above it; an unregistered owner is credited nothing. From `TIPBaseFeeBurnBlock` on (when the fork is scheduled) it is burned; before that fork, above `TIPTRC21FeeBlock` it is paid to that owner together with the tip, while at or below that height the coinbase receives the tip alone and the base fee is burned as well. A transaction to the randomize contract or to the block signers pays its gas price like any other transaction and is exempt from the fee-cap check, but no account receives that charge, so it leaves circulation; from `TIPSigning` on, block-signer transactions pay no fee at all.
_Avoid_: baseFee, network fee, protocol fee
_See_: [core/state_transition.go](core/state_transition.go), [ADR-0007](docs/adr/0007-burn-the-base-fee.md)

**tip**:
The part of a transaction fee above the base fee, paid for a non-special transaction to the registered owner of the masternode that proposed the block above `TIPTRC21FeeBlock` and to the coinbase at or below it; a transaction to the randomize contract or the block signers credits no tip.
_Avoid_: priority fee, miner tip
_See_: [core/state_transition.go](core/state_transition.go), [ADR-0007](docs/adr/0007-burn-the-base-fee.md)

### Wire protocol

**eth capability**:
The devp2p capability XDPoSChain advertises under the name "eth": legacy XDC100/165/166 keep the legacy XDC wire shapes, XDC172 uses geth ETH72 cumulative semantics plus XDC BFT/Order-Lending extensions, and non-XDC configurations retain upstream ETH69–72.
_Avoid_: xdc capability

**xdc version**:
A wire-protocol version of the eth capability — `XDC172`, `XDC166`, `XDC165`, `XDC100` — numbered apart from geth's `ETH69–72` names on purpose; the port removes `XDC164` (dev-upgrade still advertises it) and `XDC167–171` are neither implemented nor advertised.
_Avoid_: eth version, protocol version

**request id**:
The `uint64` a request/response message pair carries and echoes back on the reply — used by `XDC166` and by `XDC172`'s ETH70 partial-receipt continuation, while the legacy `XDC165`/`XDC100` request packets carry none.
_Avoid_: correlation id, nonce, sequence number
_See_: [eth/protocols/eth/dispatcher.go](eth/protocols/eth/dispatcher.go)

**BFT message**:
One of the three consensus messages the eth capability carries: vote, timeout, and sync info.
_Avoid_: consensus message
