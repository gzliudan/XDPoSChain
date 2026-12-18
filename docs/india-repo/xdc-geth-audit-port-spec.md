# XDPoSChain Port Implementation Specification

This document is the normative specification for porting XDPoSChain behavior
onto modern go-ethereum. It complements
`xdc-geth-audit-port-guide.md`:

- the guide defines the order of work and review strategy;
- this specification defines the data formats, constants, algorithms, interfaces,
  invariants, and verification criteria that an implementation must satisfy.

Keywords `MUST`, `MUST NOT`, `SHOULD`, and `MAY` are used normatively.

## 1. Conformance and target

An implementation is conformant only if:

1. It builds on a modern go-ethereum baseline while preserving upstream
   behavior for non-XDC chains.
2. It preserves XDPoS historical block hashes, state roots, receipt roots, and
   consensus decisions for all supported networks.
3. It passes the consensus, encoding, sync, RPC, and security checks in Section
   11.
4. It keeps XDC-specific logic behind explicit `ChainConfig.XDPoS` or network
   checks.

Non-XDC behavior MUST remain identical to the upstream baseline unless an
upstream bug fix affects XDC as well.

## 2. Block header and consensus encodings

### 2.1 Header fields

The block header MUST extend `core/types/block.go` `Header` with the following
XDPoS fields, placed immediately after the legacy `Nonce` field and before
upstream optional EIP-1559/EIP-4895/EIP-4844 optional fields:

```text
Validators []byte   `json:"validators"`
Validator  []byte   `json:"validator"`
Penalties  []byte   `json:"penalties"`
```

All three fields MUST be always RLP-encoded, not `rlp:"optional"`.

- `Validator` is the 65-byte V2 proposer seal and, on V1 blocks that enable
  double validation, the M2 co-signer signature. The V1 proposer seal itself
  is the final 65 bytes of `Header.Extra`, not `Header.Validator`.
- `Validators` is the validator/epoch metadata payload. Its exact byte layout
  is network/consensus-version dependent; V1 headers may encode 4-byte M2
  index tokens, while V2 epoch-switch headers carry 20-byte addresses.
- `Penalties` is the encoded penalty address list when present.
- `Header.Hash()` hashes all fields.
- `Header.HashNoValidator()` encodes the 15 legacy header fields followed by
  `Validators`, an empty `Validator`, and `Penalties` (it does not include
  optional post-London fields). It is used as a reward-file path key
  (`eth/api_backend.go`), not as the double-validation digest: the V1 M2
  co-signer signature in `Validator` is verified over the V1 seal digest
  (`sigHash(header)`).
- Legacy V1 headers MUST retain their historical RLP shape and hash.

### 2.2 V1 extra-data layout

V1 block `Header.Extra` MUST use:

```text
[ 32-byte vanity ][ signer/validator data ][ 65-byte seal ]
```

Rules:

- The first 32 bytes are vanity.
- The final 65 bytes are the ECDSA seal.
- Any middle bytes belong to the V1 checkpoint/validator encoding.
- Header validation MUST reject malformed lengths and unexpected uncles.
- Difficulty is validated against the V1 `calcDifficulty` result
  (`numMNs - Hop(numMNs, preIndex, curIndex)`); `MixDigest` must be the zero
  hash.
- The V1 nonce must be either the canonical auth-vote nonce
  `0xffffffffffffffff` or the canonical drop-vote nonce
  `0x0000000000000000`.

### 2.3 V2 extra fields

V2 header `Extra` MUST begin with a version byte whose value is `2`, followed by
RLP of:

```text
type ExtraFields_v2 struct {
    Round       Round
    QuorumCert  *QuorumCert
    TimeoutCert *TimeoutCert `rlp:"optional"`
}
```

Where:

```text
type Round uint64
type BlockInfo struct {
    Hash   common.Hash
    Round  Round
    Number *big.Int
}
type Vote struct {
    ProposedBlockInfo *BlockInfo
    Signature         Signature
    GapNumber         uint64
}
type QuorumCert struct {
    ProposedBlockInfo *BlockInfo
    Signatures        []Signature
    GapNumber         uint64
}
type Timeout struct {
    Round     Round
    Signature Signature
    GapNumber uint64
}
type TimeoutCert struct {
    Round      Round
    Signatures []Signature
    GapNumber  uint64
}
type SyncInfo struct {
    HighestQuorumCert  *QuorumCert
    HighestTimeoutCert *TimeoutCert
}
```

`Vote` and `Timeout` also carry an unexported `signer common.Address` cache
used by the vote/timeout pools; it is not part of the RLP encoding.

Encoding requirements:

- `ExtraFields_v2.EncodeToBytes()` MUST encode the struct with RLP and prepend
  one byte `0x02`.
- `TimeoutCert` is optional; a nil value MUST produce the same bytes as the
  two-field encoding.
- `Vote.Hash()` and `Timeout.Hash()` are RLP hashes.
- Vote signing digest is `keccak256(RLP(VoteForSign{ProposedBlockInfo, GapNumber}))`.
- Timeout signing digest is `keccak256(RLP(TimeoutForSign{Round, GapNumber}))`.
- QC signatures sign the vote digest for the QC's `ProposedBlockInfo` and
  `GapNumber`.
- TC signatures sign `TimeoutSigHash` for the TC's `Round` and `GapNumber`.

The `BlockInfo.Number` field MUST use canonical `big.Int` RLP encoding, while
`Round` and `GapNumber` are `uint64` values (RLP-encoded as canonical
minimal-length integers).

### 2.3.1 Header sealing digests

The header sealing digests are consensus-critical and MUST be implemented
exactly:

- **V1 proposer seal digest**: encode the legacy 15 header fields in RLP order
  with `Header.Extra` truncated to remove the trailing 65-byte proposer
  signature, and include the optional post-London fields present on the
  header (`BaseFee`, `WithdrawalsHash`, `BlobGasUsed`, `ExcessBlobGas`,
  `ParentBeaconRoot`). `RequestsHash`, `BlockAccessListHash`, and
  `SlotNumber` are not part of the V1 seal digest. The V1 digest does **not**
  bind `Validators`, `Validator`, or `Penalties`. `Penalties` is bound on
  checkpoints by the validator/penalty comparison rules, not by the V1 seal
  digest.
- **V2 proposer seal digest**: encode, in this order, the first 15 legacy
  fields with the full `Header.Extra`, then `Validators`, `Penalties`, and
  optional `BaseFee`. `Validator` is the signature field and is not part of the
  digest. When `BALSealBlock` is active for the header number, append
  `BlockAccessListHash` if non-nil; its mere presence before the fork MUST NOT
  change the digest.
- The signing hash is `keccak256` of the RLP list above.
- V1 signature recovery uses the final 65 bytes of `Header.Extra`; V2 signature
  recovery uses `Header.Validator`.

### 2.4 Epoch switch information

```text
type EpochSwitchInfo struct {
    Penalties                  []common.Address
    Standbynodes               []common.Address
    Masternodes                []common.Address
    MasternodesLen             int
    EpochSwitchBlockInfo       *BlockInfo
    EpochSwitchParentBlockInfo *BlockInfo
}
```

`Masternodes` is the active set after penalties. `MasternodesLen` is the
threshold denominator for QC/TC validation.

### 2.5 Snapshot persistence

V1 snapshot database key:

```text
"XDPoS-" + blockHash
```

V2 snapshot database key:

```text
"XDPoS-V2-" + blockHash
```

V2 snapshot JSON fields MUST include:

```text
Version              uint64
Number               uint64
Hash                 common.Hash
NextEpochCandidates  []common.Address  `json:"masterNodes"`
Penalties            []common.Address  `json:"penalties,omitempty"`
ActiveMasternodesLen int               `json:"activeMasternodesLen,omitempty"`
```

Invariants:

- `NextEpochCandidates` is the full candidate pool, not only the active set.
- `Penalties` is stored separately.
- Active count is `ActiveMasternodesLen` when present; otherwise derive from
  pool minus penalties when `Penalties` is non-empty; a legacy snapshot with
  neither field falls back to `len(NextEpochCandidates)` (may over-count).
  Empty candidate lists are invalid snapshots and MUST trigger a rebuild.
- Snapshot version semantics:
  - `5`: header/seed snapshot with `ActiveMasternodesLen` (baseline v5). A
    forward/checkpoint seed derived from an epoch-switch header is also
    persisted as version 5, with only the in-memory copy marked `6`;
  - `6`: state-certified snapshot rebuilt from validator contract state (the
    only persisted version 6);
  - `7`: proven snapshot (`snapshotVersionProven`) whose candidate pool was
    verified from state; callers that require a proven snapshot MUST require
    version `>= 7`.
  - Legacy snapshots without a version or with older versions are accepted
    only where the canonical compatibility path permits; invalid/empty ones are
    rebuilt rather than trusted.
- `NextEpochCandidates` MUST NOT be empty in a valid persisted snapshot.
- A snapshot with a version/height incompatible with the current gap pivot MUST
  be rejected or rebuilt.

## 3. Chain configuration

### 3.1 `XDPoSConfig`

`params/config.go` MUST add `XDPoS *XDPoSConfig` with at least:

```text
Period              uint64
Epoch               uint64
Reward              uint64
RewardCheckpoint    uint64
Gap                 uint64
FoudationWalletAddr common.Address  // historical struct spelling
MaxMasternodesV2    int
V2                  *V2
```

JSON compatibility requirements:

- The config MUST accept both `foundationWalletAddr` and the historical typo
  `foudationWalletAddr`.
- `tipUpgradeRewardBlock` MUST be accepted as an alias for
  `tipFixedRewardBlock`; conflicting values for both keys MUST fail decoding.
- Unknown chain-config keys MUST be rejected by the genesis/config loader.
- `Period`, `Epoch`, `Reward`, `RewardCheckpoint`, `Gap`, and the foundation
  wallet address are consensus inputs and MUST be copied from the canonical
  network configuration.

### 3.2 V2 configuration

```text
type V2 struct {
    SwitchBlock      *big.Int
    CurrentConfig    *V2Config            `json:"config"`
    AllConfigs       map[uint64]*V2Config `json:"allConfigs,omitempty"`
    SwitchEpoch      uint64               `json:"switchEpoch,omitempty"`
    BALSealBlock     *big.Int             // first block whose V2 proposer seal binds BlockAccessListHash; nil = never
    RoundSkipTCBlock *big.Int             // first block requiring a TC for skipped rounds; nil = historical rule
}

type V2Config struct {
    SwitchRound          uint64
    MinePeriod           int
    TimeoutSyncThreshold int
    TimeoutPeriod        int
    CertThreshold        float64
    MaxMasternodes       int
    MaxProtectorNodes    int
    MaxObserverNodes     int
    MasternodeReward     float64
    ProtectorReward      float64
    ObserverReward       float64
    MinimumMinerBlockPerEpoch int
    LimitPenaltyEpoch         int
    MinimumSigningTx          int
    ExpTimeoutConfig     ExpTimeoutConfig
}
```

`V2.Config(round)` MUST select the active config using the greatest
`SwitchRound <= round`. `CurrentConfig` is the fallback/default config and
`V2Config.CertThreshold` uses the JSON key `certificateThreshold` (not
`certThreshold`).

Initial reference values:

- Mainnet: `SwitchBlock = 80370000`, `SwitchEpoch = 89300`,
  `MaxMasternodes = 108`, `CertThreshold = 0.667`, `TimeoutSyncThreshold = 3`,
  `TimeoutPeriod = 30`, `MinePeriod = 2`, exponential base `1.0`, max exponent
  `0`.
- Apothem: `SwitchBlock = 56828700`, `SwitchEpoch = 63143`, initial config
  `MaxMasternodes = 15`, `CertThreshold = 0.45`, `TimeoutSyncThreshold = 3`,
  `TimeoutPeriod = 60`, `MinePeriod = 2`, exponential base `1.0`, max exponent
  `0` (switches to 108 / 0.667 at switch round `900000`).
- Full per-round maps MUST match the canonical XDPoSChain network config maps.

### 3.3 Network constants

At minimum the following networks must be supported with canonical values:

- Mainnet chain ID `50`
- Apothem chain ID `51`
- Legacy devnet chain ID `5551`
- Devnet chain ID `551`
- Private/dev chains as configured by genesis (`99999` and unregistered chains)
- Legacy compatibility defaults for custom XDPoS chains (for example `5151`)

Network-specific fork blocks and runtime constants MUST include:

```text
TIP2019Block, TIPSigning, TIPRandomize, TIPNoHalvingMNReward,
TIPXDCX, TIPXDCXLending, TIPXDCXCancellationFee, TIPTRC21Fee,
TIPIncreaseMasternodes, TIPBerlinBlock, TIPLondonBlock,
TIPMergeBlock, TIPShanghaiBlock, BlockNumberGas50x,
TIPV2SwitchBlock, TIPXDCXMinerDisable, TIPXDCXReceiverDisable,
TIPEIP1559Block, TIPCancunBlock, TIPFixedRewardBlock,
TIPUpgradePenaltyBlock, TIPProportionalRewardBlock, Gas2500xBlock,
DynamicGasLimitBlock, PragueBlock, TIPEpochHalving,
BlackListHFNumber, MaxMasternodesV2
```

Reference mainnet values:

```text
Period=2, Epoch=900, Reward=5000, RewardCheckpoint=900, Gap=450
foundationWalletAddr=0x92a289fe95a85c53b8d0d113cbaef0c1ec98ac65
TIPSigning=3000000, TIPRandomize=3464000
TIPNoHalvingMNReward=TIPXDCX=TIPXDCXLending=
TIPXDCXCancellationFee=TIPTRC21Fee=38383838
TIPIncreaseMasternodes=5000000
TIPBerlin/TIPLondon/TIPMerge/TIPShanghai=76321000
BlockNumberGas50x=TIPV2SwitchBlock=TIPXDCXMinerDisable=80370000
TIPXDCXReceiverDisable=80370900
TIPEIP1559Block=98800200, TIPCancunBlock=98802000
MaxMasternodesV2=108
```

Reference Apothem values:

```text
Period=2, Epoch=900, Reward=5000, RewardCheckpoint=900, Gap=450
foundationWalletAddr=0x746249c61f5832c5eed53172776b460491bdcd5c
TIPNoHalvingMNReward=TIPXDCX=TIPXDCXLending=
TIPXDCXCancellationFee=TIPTRC21Fee=23779191
TIPBerlin/TIPLondon/TIPMerge/TIPShanghai=61290000
BlockNumberGas50x=TIPV2SwitchBlock=56828700
TIPXDCXMinerDisable=61290000, TIPXDCXReceiverDisable=66825000
TIPEIP1559Block=71550000, TIPCancunBlock=71551800
TIPFixedRewardBlock=TIPUpgradePenaltyBlock=83600000
Gas2500xBlock=DynamicGasLimitBlock=83600000
TIPProportionalRewardBlock=84733000
PragueBlock=84333000
MaxMasternodesV2=15
```

Reference devnet (551) value: `MaxMasternodesV2=18` (canonical
`DevnetChainConfig`; devnet 5551 uses 108 for legacy compatibility).

The implementation MUST copy the exact full network table and genesis fork
overrides from the canonical XDPoSChain source rather than inferring values;
where the canonical client uses a sentinel such as `9999999999`, the port MUST
use the same sentinel.

### 3.4 System contract addresses

Canonical addresses:

```text
0x0000000000000000000000000000000000000088  validator/masternode contract
0x0000000000000000000000000000000000000089  block signer contract
0x0000000000000000000000000000000000000090  randomize contract
0x0000000000000000000000000000000000000091  XDCx trading
0x0000000000000000000000000000000000000092  trading state
0x0000000000000000000000000000000000000093  XDCx lending
0x0000000000000000000000000000000000000094  lending finalized trade
0x0000000000000000000000000000000000000001  XDC native address
0x0000000000000000000000000000000000000011  lending lock
0x0000000000000000000000000000000000000068  foundation address binary form
0x0000000000000000000000000000000000000099  team address
0x000000000000000000000000000000000000009a  minted record
```

Required selectors:

```text
getCandidates()                 0x06a49fce
getMasternodes()                0x1b398bab   // keccak selector; not in canonical validator ABI; port's legacy 0xc7e5e134 has no canonical source
getCandidateCap(address)        0x58e7525f
getVoters(address)              0x2d15cc04
getVoterCap(address,address)    0x302b6872
resign(address)                 0xae6e43f5
vote(address)                   0x6dd7d8ea
propose(address)                0x01267951
sign(uint256,bytes32)           0xe341eaa4
setSecret(bytes32[])            0x34d38600
setOpening(bytes32)             0xe11f5ba2
```

ABI address-list decoding MUST bound length, reject overflow/truncation, and
cap accepted entries (reference cap: `4096`).

### 3.5 Genesis fixtures and canonical hashes

The implementation MUST embed and decode canonical genesis JSON for:

- mainnet: expected hash
  `0x4a9d748bd78a8d0385b67788c2435dcdb914f98a96250b68863a1f8b7642d6b1`
- apothem: expected hash
  `0xbdea512b4f12ff1135ec92c00dc047ffb93890c2ea1aa0eefe9b013d80640075`
- devnet (legacy 5551): expected hash
  `0xb8be003946a9c2688e9f1e255a5567c3d144293ccde2ffb38452a5840081b402`
- devnet551: expected hash
  `0x50e63112ebf55bba9115ea875eedc3f6c62b42440d23786323e2678a9848b7ac`

Genesis loading MUST preserve system contract code/storage and the exact
allocation. Do not fix genesis mismatches by changing fixtures.

## 4. Consensus engine contract

### 4.1 Engine boundary

The wrapper MUST implement the modern `consensus.Engine` interface:
`Author`, `VerifyHeader`, `VerifyHeaders`, `VerifyUncles`, `Prepare`,
`Finalize`, `Seal`, `SealHash`, `CalcDifficulty`, and `Close`. The wrapper
MUST also provide `FinalizeAndAssemble`, which is used by the XDPoS miner path
but is not a member of the modern `consensus.Engine` interface.

The V2 engine interface (`EngineV2Iface`) MUST provide at least:

```text
VerifyHeader(chain, header, fullVerify) error
VerifyHeaderWithParents(chain, header, parents, fullVerify) error
GetRoundNumber(header) (types.Round, error)
UpdateMasternodesFromHeader(...)
UpdateMasternodes(...)
UpdateMasternodesWithPenalties(...)
Author(header) (common.Address, error)
IsEpochSwitch(header) (bool, uint64, error)
GetMasternodesByHash(...)
GetPreviousPenaltyByHash(...)
GetMasternodesFromEpochSwitchHeader(...)
GetStandbynodes(...)
GetMasternodesV2(...)
Prepare(...)
Finalize(...)
Seal(...)
CalcDifficulty(...)
SignHash(header) common.Hash
Authorize(signer, signFn)
SetHookReward(...)
SetHookPenalty(...)
ProposedBlockHandler(...)
ReinitBFT(...)
GetCurrentEpochSwitchBlock(...)
GetEpochSwitchInfoBetween(...)
GetBlockByEpochNumber(...)
CalculateMissingRounds(...)
GetLatestCommittedBlockInfo() *types.BlockInfo
```

The wrapper MUST dispatch V1 and V2:

- `IsV2Block(header)` is true when the header number is strictly greater than
  the configured `V2.SwitchBlock`.
- V1 calls use the V1 snapshot/verification path.
- V2 calls delegate to the V2 engine when present; a nil V2 engine on a V2
  header is an error, not a silent V1 fallback.

### 4.2 V1 rules

V1 MUST preserve:

- V1 snapshot structure (`Signers`, `Recents`, `Votes`, `Tally`) and its DB
  persistence.
- V1 vote authorization rules and recent-signer anti-spam rules.
- Epoch length from `XDPoSConfig.Epoch`; default `900`.
- Checkpoint extra-data validation and validator derivation from the
  parent-state randomize contract.
- Randomize offsets:
  - secret at epoch block offset `800`;
  - opening at `850`;
  - randomize at `900`.
- Epoch switch penalties:
  - masternodes that signed no checked blocks in the previous epoch are
    penalized;
  - penalty lookback limit default `4`;
  - `MinimumMinerBlockPerEpoch` semantics.
- Rewards:
  - master/voter/foundation percentages `90% / 0% / 10%`;
  - reward checkpoint fallback to epoch if zero;
  - reward transfer path uses `FoudationWalletAddr`; an empty foundation
    address is an error.
- Canonical signer-check ignore list for mainnet/apothem epoch checkpoints has
  the same block numbers and semantics as XDPoSChain.
- Apothem V1 full-verification behavior matches canonical (do not silently
  introduce stricter historical checks).

### 4.3 V2 BFT rules

The V2 engine MUST maintain:

- current round;
- highest quorum certificate (QC);
- highest timeout certificate (TC);
- latest committed block information;
- vote/timeout pools;
- vote lock and persisted safety state;
- round-to-epoch cache;
- verified-header cache;
- epoch switch info cache.

Initialization:

- On the V2 switch block, create the initial round-0 QC for that block with
  `GapNumber = max(switchBlock - Gap, 0)` and start at round 1.
- For later startup, restore persisted safety state before processing the head
  QC; never replace a stored lock with a lower/equal-round certificate.
- If the local head has no usable gap header, initialization may defer until
  sync provides it, but must not silently accept invalid V2 blocks.
- `Automatic` checkpoint initialization from local head MUST be attempted;
  failure on a snap-synced node is non-fatal and retried/deferred.

Gap number formula:

```text
base = blockNumber - (blockNumber % Epoch)
gapNumber = base >= Gap ? base - Gap : 0
```

For an epoch switch header, the gap number is derived from its epoch start,
not from the switch block's potentially drifted round. For a block that is
itself a gap block (`number % Epoch == Epoch - Gap`), snapshot lookup MUST use
that block number directly and map it to the checkpoint `number + Gap`. For
pivot gap enumeration, the genesis-era first gap is `Epoch - Gap` when the
epoch base is below `Gap`.

Leader/proposer turn:

- Use the active masternode set for the header's round.
- V2 proposer eligibility is deterministic from round and validators.
- A header more than one round past the parent certificate requires a timeout
  certificate after the enabling fork, and the TC must be verified against the
  header's ancestors, not the local head.
- Timestamp spacing uses `MinePeriod` from the round's `V2Config`; V2 switch
  block boundary has the canonical strictness exception.

Threshold and certificate validation:

- `CertThreshold` is per-round from `V2Config`.
- Required signers: `float64(MasternodesLen) * CertThreshold`.
- Recover QC signers from signatures, deduplicate by recovered address, reject
  high-S signatures, and reject QC signatures from non-members.
- SyncInfo intake MUST reject QC/TC payloads with more than `150` signatures
  before ecrecover (`maxPeerSigCap`). TC verification also enforces a separate
  bound of `4 * len(snapshot.NextEpochCandidates)` signatures before recovery;
  do not assume the `150` cap applies uniformly to every header/tip path.
- QC round 0 is the initial/epoch-switch marker; threshold counting is skipped
  for round 0, but signature validity and deduplication still apply.
- QC must match the expected gap number for the epoch containing the proposed
  block.
- QC must verify the signed `BlockInfo` and `GapNumber`.
- TC must match its timeout round's epoch gap, active signer set, and threshold;
  deduplicate by recovered address, reject high-S signatures, and reject any
  signature from outside the active signer set (a non-member signature rejects
  the certificate, matching canonical `verifyTC`).

State and persistence:

- Vote lock and committed-block marker MUST survive restart.
- Do not reorg below the latest committed block.
- On database startup, read the persisted safety state and warn if it cannot
  be restored; do not silently reset to an unsafe state.
- Data races are forbidden: round, lock, pools, caches, and signer state MUST
  be synchronized.

### 4.4 Masternode snapshots and penalties

- Snapshot candidates are read from the validator contract at the gap block
  when state is available.
- At the V2 switch block, `header.Validators` is V1-format metadata, not
  automatically a V2 address list; handle the switch encoding explicitly and
  do not misparse it as 20-byte addresses.
- When state is unavailable below the snap pivot, seed a gap snapshot only
  from a verified epoch-switch header, and only after all header checks
  (including the seal/leader check) pass.
- Penalties MUST be removed from the active set when computing
  `MasternodesLen` and when checking QC/TC thresholds.
- `NextEpochCandidates` retains the full pool for penalty comeback logic.
- Reject empty persisted snapshots and treat them as missing.

### 4.5 Rewards

- Flat reward path applies before tiered rewards. Tiered rewards activate when
  either `TIPFixedRewardBlock` or `TIPProportionalRewardBlock` is active.
- With tiered rewards active, masternode/protector/observer rewards use
  `big.Float` multiplication by `params.Ether` and integer truncation, then
  inflation adjustment equivalent to XDPoSChain's reward-inflation function.
- Before `TIPProportionalRewardBlock`, tiered rewards use the fixed per-signer
  payout; from `TIPProportionalRewardBlock`, payout is proportional using
  signing slots `MergeSignRange = 15`.
- Reward state updates MUST use the hook result and match canonical balance
  bookkeeping; do not invent extra events or fields that change receipts/bloom.
- Reward RPCs read canonical reward files and must distinguish credited
  holder reward from gross signer reward.

## 5. Core integration specification

### 5.1 Transaction routing

The single routing function must be used by both block processing and block
building:

```text
if To == 0x...89 and block >= TIPSigning:
    route = SIGN
if To in {0x...91, 0x...92, 0x...93, 0x...94} and
   block >= TIPXDCX and block < TIPXDCXReceiverDisable:
    route = EMPTY
otherwise:
    route = EVM
```

Exact ordering and fork checks MUST match canonical XDPoSChain.

### 5.2 Signing transaction (`0x89`)

For a signing transaction:

- Recover sender using the chain signer for the block number.
- Check nonce against state: too low / too high are errors.
- Do not consume gas; receipt `GasUsed = 0` and cumulative gas is unchanged.
- Bump sender nonce by one.
- Emit a minimal log whose address is the block-signer address and whose block
  number is set; do not synthesize the full Solidity event.
- Receipt type MUST be legacy for receipt-trie compatibility even if the input
  transaction was typed.
- Finalise/mutation ordering MUST preserve the block access list/state
  consistency.

### 5.3 XDCx empty transaction (`0x91`–`0x94`)

For an empty transaction route:

- On mainnet/apothem, preserve historical zero-gas, zero-nonce-change receipt
  behavior inside the receiver window.
- On networks where the route still tracks nonces (including chains 5151,
  5050, 5551 according to the reference), recover sender, validate nonce, bump
  nonce once, and preserve error-revert behavior before `Finalise`.
- Emit a minimal log with the target address and block number.
- Receipt is legacy, gas used zero, cumulative gas unchanged.
- Route gating uses both `TIPXDCXReceiverDisable` and the appropriate fork
  windows; do not leave the route open after its disable block.

### 5.4 TRC21 token fees

TRC21 fee handling MUST:

- Select the gas price tier by block (`Gas50x` → 12.5 gwei,
  `Gas2500x` → 625 gwei, earlier tier as configured).
- Check token issuer registration and token fee capacity.
- Apply the fee to the token issuer's capacity instead of the sender's XDC
  balance when valid.
- Reject malformed/overflowing token values.
- Keep non-XDC transactions on normal gas accounting.

### 5.5 Transaction pool special path

Port `promoteSpecialTx` semantics:

- Only registered signers/eligible senders take the special fast path.
- Reject duplicate special transaction at the same nonce unless the incumbent
  is an expired signing transaction.
- Expiration window for a signing transaction is canonical (head beyond the
  target block plus two epochs).
- Keep pending list total cost accurate and remove replaced tx from global
  index.
- Do not bypass heap/eviction accounting invariants.
- Preserve special transaction ordering and nonce rules across reset, demote,
  promote, and reorg.

### 5.6 Blockchain and rawdb

- Track the latest committed V2 block and reject/stop reorgs that replace or
  go below it.
- Preserve total difficulty, canonical hashes, tx lookups, and receipts across
  fast/snap history backfill.
- Sweep or ignore stale canonical/tx-lookup entries according to canonical
  behavior.
- Handle missing block bodies, receipts, and trie nodes as errors/retryable
  conditions, not as zero values.
- Keep XDC rawdb key prefixes separate from upstream keys.
- Optional historical state indexing behavior for path-scheme archive nodes
  must match the configured archive mode.

## 6. Network protocol specification

### 6.1 Protocol versions and advertisement

```text
ETH63     = 63
ETH69     = 69
ETH70     = 70
ETH71     = 71
ETH72     = 72
XDPOS2    = 100
XDPOS2RID = 101
```

`ProtocolName = "eth"`.

Advertised capability order on XDC nodes MUST be:

```text
[XDPOS2RID, XDPOS2, ETH70, ETH69, ETH63]
```

Rules:

- `IsXDPOS2Family(v)` is true for `100` and `101`.
- Negotiation must prefer `101`, then `100`.
- `XDPOS2RID` differs from `XDPOS2` in request-id framing for
  GetBlockHeaders/BlockHeaders, GetBlockBodies/BlockBodies, and
  GetReceipts/Receipts. On `XDPOS2` the receipt pair is the bare eth/63 list;
  on `XDPOS2RID` it uses the eth/70-shaped envelope plus the concurrent
  dispatcher.
- Handshake and consensus messages are unchanged between 100 and 101.
- `ETH63` remains advertised for mesh compatibility even though it should not
  be selected at runtime when XDC versions are available.
- Protocol message space for `XDPOS2`/`XDPOS2RID` is `229` messages.
- Maximum message size is `10 MiB`.

### 6.2 Message IDs and packet shapes

Message IDs MUST preserve existing wire compatibility:

```text
0x00 Status
0x01 NewBlockHashes
0x02 Transactions
0x03 GetBlockHeaders
0x04 BlockHeaders
0x05 GetBlockBodies
0x06 BlockBodies
0x07 NewBlock
0x08 NewPooledTransactionHashes
0x09 GetPooledTransactions
0x0a PooledTransactions
0x0d GetNodeData
0x0e NodeData
0x0f GetReceipts
0x10 Receipts
0xe0 Vote
0xe1 Timeout
0xe2 SyncInfo
```

XDC status packet on `XDPOS2`/`XDPOS2RID` MUST be exactly five RLP fields:

```text
StatusPacket62 {
    ProtocolVersion uint32
    NetworkID       uint64
    TD              *big.Int   // cumulative total difficulty from genesis to head
    Head            common.Hash
    Genesis         common.Hash
}
```

Do not append optional fields to `StatusPacket62`: legacy peers use strict
five-field decoding and will disconnect on extra list elements.

`NewBlockHashes`, `NewBlock`, `GetNodeData`, and `NodeData` are restored XDC
legacy packets and must be handled on the XDC path.

### 6.3 Sync behavior

The implementation MUST include:

- a resident XDC syncer that manages fast and snap phases;
- pivot selection anchored to verified headers/QC where supported;
- gap pivot computation using epoch and gap constants;
- gap snapshot lookup/rebuild from state or verified epoch-switch headers;
- partial body/receipt import and resume;
- request hedging/lookahead without violating protocol limits;
- peer scoring/penalties for invalid or unresponsive peers;
- clean shutdown of sync goroutines before database close;
- history backfill after snap/fast sync, including tx lookup and receipt writes;
- log-index pause/safe bounds during bulk sync.

Gap snapshot boundary rules:

- A gap block for epoch switch `S` is derived from the epoch start minus
  `Gap`, clamped at zero. For pivot gap enumeration, when the epoch base is
  below `Gap`, the genesis-era first gap is `Epoch - Gap` (not zero).
- A gap snapshot below the snap pivot without downloaded state may only be
  seeded from a fully verified epoch-switch header.
- Do not trust `header.Validators` as the active set if the header's own seal
  and leader check have not passed.

## 7. Node wiring specification

### 7.1 Engine factory

In `eth/ethconfig/config.go`:

```text
if config.XDPoS != nil {
    engine = XDPoS.New(config.XDPoS, db)
} else {
    // preserve upstream beacon/clique/ethash selection
}
```

### 7.2 Backend order

In `eth/backend.go` the order MUST be:

1. construct `core.NewBlockChain(...)` with the XDPoS wrapper;
2. `hooks.AttachConsensusV1Hooks(...)`;
3. allocate V2 channels;
4. `engine_v2.New(...)`;
5. set the V2 commit hook on `v2Engine` to mark the finalized block;
6. `xdposEngine.SetEngineV2(v2Engine)`;
7. `hooks.AttachConsensusV2Hooks(...)`;
8. initialize from local head with deferred handling on missing gap header.

V2 channels must be bounded and owned by the node lifetime, not closed by miner
stop.

### 7.3 RPC registration

Modern geth does not call `consensus.Engine.APIs()`. `eth/backend.go` MUST
explicitly append the XDPoS engine APIs when the engine is `*XDPoS.XDPoS`.

Namespace spelling is exactly:

```text
XDPoS
```

Write methods MUST be on an authenticated RPC service:

- `XDPoS_propose`
- `XDPoS_discard`

`XDPoS_proposals` is read-only. `XDPoS` methods MUST also be mapped in
`internal/web3ext` with the same casing.

The `xdc` namespace MUST expose `xdc_getStateHealStatus` (or the canonical
equivalent) for sync/heal monitoring.

## 8. RPC contract

### 8.1 `XDPoS` methods

Read methods (public unless noted):

```text
XDPoS_getSnapshot(number) -> Snapshot
XDPoS_getSnapshotAtHash(hash) -> Snapshot
XDPoS_getSigners(number) -> []address
XDPoS_getSignersAtHash(hash) -> []address
XDPoS_getMasternodes(number) -> []address
XDPoS_getCandidates(number) -> []address
XDPoS_proposals() -> map[address]bool
XDPoS_getV2BlockByNumber(number) -> V2BlockInfo
XDPoS_getV2BlockByHash(hash) -> V2BlockInfo
XDPoS_getMasternodesByNumber(number) -> MasternodesStatus
XDPoS_getBlockInfoByEpochNum(epoch) -> EpochNumInfo
XDPoS_getEpochNumbersBetween(begin, end) -> []uint64
XDPoS_getMissedRoundsInEpochByBlockNum(number) -> MissedRoundsMetadata
XDPoS_getLatestPoolStatus() -> MessageStatus
XDPoS_networkInformation() -> NetworkInfo
XDPoS_getRewardByAccount(account, begin, end) -> AccountRewardResponse
```

Authenticated write methods:

```text
XDPoS_propose(address, auth) -> error
XDPoS_discard(address)
```

`proposals` map size MUST be bounded (reference cap `200`).

Response schema requirements:

- `MasternodesStatus` uses canonical XDPoSChain PascalCase field names where
  required; include `Epoch`, `Number`, `Round`, `MasternodesLen`,
  `Masternodes`, `PenaltyLen`, `Penalty`, optional protector/observer/standby
  fields, and `Error` as a string omitted on success (`omitempty`), matching
  canonical.
- `NetworkInfo` must expose both canonical `NetworkId`,
  `XDCValidatorAddress`, `RelayerRegistrationAddress`, `XDCXListingAddress`,
  `XDCZAddress`, `LendingAddress`, `ConsensusConfigs` fields and any legacy
  lowercase fields required by existing consumers.
- `AccountRewardResponse` includes `rewards`, `EpochRewards`, and `Total` with
  per-epoch status, account reward, and delegated rewards.
- `V2BlockInfo` includes hash, number, round, masternodes, encoded QC, and
  optional error.
- `EpochNumInfo` includes epoch hash, round, first block, and last block.
- `MessageStatus` includes vote pool and timeout pool sizes.

RPC methods MUST dispatch V1 vs V2 using the canonical height/round rules, not
simple block-number arithmetic where V2 epochs are round-based.

### 8.2 Known RPC edge cases

Any implementation must explicitly test:

- missing/unknown block returns canonical error;
- epoch range bounds are enforced before file/state scans;
- reward file reads accept canonical file layout and reject/ignore malformed
  entries safely;
- write methods are unavailable over HTTP/WS unless authentication is enabled;
- lowercase namespace aliases do not replace the canonical `XDPoS` namespace.

## 9. Security invariants

An implementation MUST enforce these invariants:

1. Low-S ECDSA signatures only; deduplicate QC/TC signers by recovered address.
2. Bound per-message signature counts before expensive ecrecover.
3. Require active-set membership and threshold for QC/TC.
4. Reject QC/TC with wrong gap number for the relevant epoch.
5. Verify timeout gap before snapshot lookup.
6. Do not allow reorg through the latest committed block.
7. Persist BFT safety state before sending votes/seals; restore before using
   head QC.
8. Reject future-dated headers and invalid gas/timestamp/nonce/mix-digest/uncle
   fields.
9. Reject missing/empty masternode snapshots, invalid validator lists, and
   malformed header extras.
10. Bound header extra size (V2 extra limit and header SanityCheck limit are
    both 200 KiB in the reference implementation), peer queues, future block
    parking, and RPC inputs.
11. Do not treat missing trie nodes, bodies, receipts, or state as zero values
    that can be canonized.
12. Apply address blacklist checks on block import and mining at the configured
    fork.
13. Validate TRC21 token values and nonce changes without overflow.
14. Read only canonical reward files and write reward files atomically.
15. Do not expose signing secrets or allow ethstats to emit compiled secrets.

## 10. Compatibility-sensitive edge cases

Implementations MUST account for these historical/canonical behaviors:

- V1-to-V2 switch block is handled by V1 for its header format, with V2 active
  strictly after `SwitchBlock`; initial V2 QC is created at the switch boundary.
- Apothem disables canonical V1 full verification; do not reject historical
  Apothem V1 blocks that canonical accepts.
- Mainnet/apothem historical signer-check ignore blocks must match canonical.
- `foundationWalletAddr` may be spelled with the historical typo; runtime
  reward parity depends on reading it.
- V1 header `Validators` may contain 4-byte M2 index tokens, not 20-byte
  addresses. Only parse 20-byte address lists where the format requires it.
- V2 epochs are round-based; block-number arithmetic is wrong when timeouts
  extend an epoch.
- `EIP-1559`/Cancun/Prague/Amsterdam forks are block-number scheduled on XDC;
  do not use timestamp forks for XDC unless a field explicitly says so.
- XDC has no blob transactions; blob validation and protocol cells must not
  activate consumer behavior on XDC chains.
- Special transaction receipt types are legacy even for typed input.
- `TIPSigning` contract wipe occurs at the configured fork; do not apply it at
  genesis block 0.

## 11. Verification requirements

### 11.1 Encoding and consensus tests

MUST include tests for:

- V1 header RLP round trip and historical hash compatibility;
- V2 extra version byte, RLP round trip, optional TC omission;
- vote/timeout signing digests and cross-client vectors;
- QC and TC threshold, duplicate signer, high-S, non-member, wrong-gap cases;
- V1/V2 switch boundary and first V2 block;
- epoch switch validator/penalty/reward transitions;
- snapshot persistence/version/empty-snapshot recovery;
- committed-block reorg rejection and restart recovery;
- gap snapshot forward/backward seeding and below-pivot behavior;
- history backfill missing body/receipt/receipt-root cases.

### 11.2 State and execution tests

MUST include tests for:

- canonical genesis hashes and state roots for all supported networks;
- system contract predeployment and ABI decoding safety;
- special transaction routing and exact receipts/logs/nonce/gas behavior;
- TRC21 fee capacity and gas tier selection;
- transaction pool special promotion, duplicate handling, expiry replacement,
  and reset/reorg behavior;
- blacklist rejection on import and mining;
- EIP-1559/base-fee/gas-limit validation and dynamic gas limit.

### 11.3 Network and sync tests

MUST include tests for:

- protocol version negotiation and `ETH63` compatibility;
- five-field `StatusPacket62` encoding;
- request-id framing on v101;
- BFT message decoding/validation;
- fast/snap pivot selection, gap snapshot use, partial import resume;
- peer disconnect/penalties and shutdown cleanup;
- log significant events at appropriate levels without leaking huge dumps on
  normal operation.

### 11.4 RPC and CLI tests

MUST include tests for:

- all `XDPoS` method names, parameter shapes, and response fields;
- V1/V2 height dispatch;
- authenticated-only write methods;
- `web3ext` method mappings;
- genesis/config JSON compatibility aliases and unknown-key rejection;
- reward file parsing and credited-vs-gross reward reporting.

### 11.5 Build and quality gates

Before release:

```sh
gofmt -w <modified files>
goimports -w <modified files>
git diff --check
go run ./build/ci.go lint
make all
go run ./build/ci.go test -short
go run ./build/ci.go test
```

Run race-enabled tests for consensus, hooks, sync, txpool, and RPC changes.

## 12. Known gaps to track explicitly

The following are not guaranteed by an initial port and must be tracked until
implemented and tested:

- `XDPoS_getConfig` and `getSigningTxCountByEpoch` if not implemented;
- full field parity of `networkInformation`, `getRewardByAccount`, and
  `getSnapshot` across V1/V2;
- V1 epoch-number edge cases;
- any excluded experimental network features;
- any canonical RPC or CLI behavior that lacks a local regression test.

## 13. Implementation file map

Reference implementation locations:

```text
core/types/block.go                      header fields and hash
core/types/consensus_v2.go               V2 RLP types and signing digests
params/config.go                         ChainConfig, XDPoSConfig, V2Config,
                                         network configs, fork predicates
params/config_xdc_compat.go              XDC chain-config compatibility aliases
params/xdc_gas.go, params/xdc_trc21.go   XDC gas tiers and TRC21 fee params
consensus/XDPoS/**                       V1 engine, V2 engine, hooks, RPC,
                                         snapshots, rewards, penalties
contracts/**                             hand-written system-contract wrappers
                                         and generated abigen bindings
common/xdc_contracts.go                  system contract address constants
core/genesis_xdc.go                      embedded genesis and system contracts
core/genesis.go                          genesis loading/config patching
core/state_processor.go                  special transaction routes
core/state_processor_xdc.go              XDC reward/penalty/XDCx routes
core/state/trc21_reader.go               TRC21 fee capacity reader
core/vm/contracts_xdc.go                 XDC system contracts and precompiles
core/blockchain*.go                      reorg, commit marker, backfill
core/txpool/legacypool/legacypool.go     special tx promotion
core/rawdb/**                            XDC storage/accessors
eth/ethconfig/config.go                  engine factory
eth/ethconfig/auto_pivot_xdc.go          automatic pivot selection
eth/backend.go                           engine/hook/API wiring
eth/hooks/**                             V1/V2 consensus hooks
eth/sync_xdc.go                          XDC sync driver
eth/gap_proof_xdc.go                     gap proof helpers
eth/downloader/*xdc*                      pivot, gap, snap helpers
eth/protocols/eth/protocol.go            protocol versions/messages
eth/protocols/snap/xdc_snap_verify.go    snap verification helpers
eth/handler_xdc.go                       XDC protocol handler
miner/xdpos_worker.go                    XDC V1/V2 miner worker
internal/ethapi/api_xdc.go               xdc namespace API
consensus/XDPoS/api.go                   XDPoS base API
consensus/XDPoS/api_extended.go          XDPoS extended API
internal/web3ext/**                      `XDPoS_` console mappings
les/api_backend_xdc.go                   LES XDC backend
accounts/abi/bind/xdc_bind.go            XDC binding helpers
```
