# Porting XDPoSChain onto Modern go-ethereum

This guide describes how to port XDPoSChain's consensus and chain behavior onto
a modern go-ethereum codebase. It is written as a sequence of implementation
steps. Each step lists the required technical work and the cautions that matter
when the port is repeated on a newer upstream baseline.

The target is not a rewrite of XDPoSChain and not a fork of old geth. The target
keeps modern go-ethereum as the base and adds XDPoSChain behavior in isolated,
reviewable layers.

Normative data formats, constants, algorithms, RPC schemas, and verification
requirements are defined in
[`xdc-geth-audit-port-spec.md`](xdc-geth-audit-port-spec.md).

## 1. Reference repositories

- **Upstream go-ethereum**
  - Repository: `https://github.com/ethereum/go-ethereum`
  - Local path: `/home/me/geth`
  - Tag: `v1.17.11`
  - Hash: `8f1cb1550562e2066276b9b815af025758e03926`
  - Role: baseline client and upstream APIs
- **XDPoSChain**
  - Repository: `https://github.com/XinFinOrg/XDPoSChain`
  - Local path: `/home/me/XDPoSChain`
  - Branch: `dev-upgrade`
  - HEAD: `5ae8f5e6f1af0f50bff8d3594086685b95d215bf`
  - Role: canonical consensus, chain data, RPC, and compatibility behavior
- **xdc-geth-audit**
  - Repository: `https://github.com/XDCIndia/xdc-geth-audit`
  - Local path: `/home/me/xdc-geth-audit`
  - Branch: `main`
  - HEAD: `58dd0603abc51ede38a8a0772a3cb5647561cff9`
  - Role: reference port implementation on modern go-ethereum; source of the
    implementation file map and issue register
- **Local reference checkout**
  - Use local checkouts of go-ethereum, XDPoSChain, and xdc-geth-audit so file
    paths and behavior can be compared directly.
  - Pin all checkouts to explicit revisions before starting.

## 2. Core porting principles

1. Keep upstream go-ethereum as the primary codebase.
2. Put XDC-specific behavior behind explicit XDPoS config checks.
3. Avoid changing upstream behavior for non-XDC chains.
4. Keep changes in small topical layers instead of one large diff.
5. Preserve consensus-critical encodings, hashes, and state transitions.
6. Merge upstream tags as real merges so future uplifts remain possible.
7. Verify every layer with tests before adding the next layer.
8. Keep generated files separate from hand-written code.

## 3. Step 1: Establish the upstream baseline

### 3.1 Technical details

- Start from a clean upstream go-ethereum tag.
- Keep the module path as `github.com/ethereum/go-ethereum` unless the project
  explicitly requires a different module name.
- Create a branch from the upstream tag; do not start from an old geth 1.8.x
  tree.
- Record the exact upstream tag and tree state in the porting notes.
- Preserve the upstream commit history. Upstream should remain an ancestor of
  the port so future tags can be merged normally.
- Remove or adjust repository-specific CI workflow files (`.gitea/workflows/`
  in this repository) only in dedicated housekeeping commits.

### 3.2 Cautions

- Do not rebase or rewrite upstream history; rewriting it breaks future merge
  bases and makes provenance difficult to verify.
- Do not rename the Go module casually; imports, generated bindings, and build
  scripts may depend on the module path.
- Do not mix repository housekeeping with consensus code.
- Do not port old geth 1.8 APIs directly; map XDPoSChain behavior onto modern
  go-ethereum interfaces.

## 4. Step 2: Define header extensions and chain configuration

### 4.1 Technical details

- Extend `core/types/block.go` with the XDC header fields required by the
  consensus engine:
  - validator information;
  - validator signer information;
  - penalty information.
- Encode these fields as RLP header fields so block hashes match XDPoSChain.
- Add V2 consensus header data in `core/types/consensus_v2.go`:
  - `Round`;
  - `QuorumCert`;
  - `TimeoutCert`.
- Use an explicit version byte before the V2 RLP payload and preserve the V1
  extra layout:
  - V1: vanity + signer list + 65-byte seal;
  - V2: versioned extra payload with round, QC, and TC fields.
- Extend `params/config.go`:
  - add `XDPoSConfig` to `ChainConfig`;
  - include period, epoch, reward, reward checkpoint, gap, foundation wallet,
    masternode limits, and V2 configuration;
  - add XDC fork blocks and system-contract addresses;
  - support both the canonical `foundationWalletAddr` JSON spelling and the
    historical typo spelling.
- Add canonical chain configurations for mainnet, apothem, devnet, and any
  other required networks.

### 4.2 Cautions

- Header field order, width, and RLP encoding are consensus-critical. Changing
  an integer width or field order changes historical block hashes.
- Use `uint64` where XDPoSChain uses `uint64`; do not replace a fixed-width
  field with `big.Int` unless RLP equality is proven by tests.
- Verify that legacy headers still decode byte-for-byte identically.
- Do not make a runtime consensus parameter affect the genesis hash unless the
  canonical client does the same.
- Validate JSON config parsing against real network config files, including
  historical typos and omitted optional fields.

## 5. Step 3: Implement the XDPoS consensus engine

### 5.1 Technical details

- Add a new `consensus/XDPoS` package implementing the full modern
  `consensus.Engine` interface:
  - `VerifyHeader`;
  - `VerifyHeaders`;
  - `VerifyUncles`;
  - `Prepare`;
  - `Finalize`;
  - `Seal`;
  - `SealHash`;
  - `CalcDifficulty`;
  - `Author`;
  - `Close`.
- Also implement `FinalizeAndAssemble` for the XDPoS miner path. It is an
  XDPoS engine helper in this codebase, not a member of the modern
  `consensus.Engine` interface.
- Implement V1 XDPoS rules inside the main engine:
  - in-turn and out-of-turn difficulty handling;
  - rejection of uncles;
  - zero `MixDigest`;
  - signer list and seal extraction from `extra`.
- Implement V2 HotStuff BFT behavior behind `EngineV2Iface`.
- Use `IsV2Block` based on the configured `V2.SwitchBlock`.
- Add snapshot, epoch, validator, reward, penalty, vote, timeout, and QC/TC
  handling required by the protocol.
- Add persistent safety-state handling and restart behavior for V2.
- Add reward and penalty hooks for epoch switches and legacy checkpoint
  behavior.

### 5.2 Cautions

- Do not expose a V2 engine object whose interface is nil during verification
  or hook setup.
- Keep V1 and V2 validation paths distinct; do not accidentally run V2 checks
  on V1 headers or V1 light checks on V2 headers.
- Treat QC and TC verification as security-critical. Verify signer membership,
  duplicate signers, signature malleability, round/epoch consistency, and
  ancestor relationships.
- Persist BFT safety state before voting or sealing if the canonical protocol
  requires crash safety.
- Do not assume the local head always has full history; snap-synced nodes may
  start without old gap headers.
- Reject malformed or oversized extra data and unexpected post-London header
  fields according to XDPoSChain rules.

## 6. Step 4: Wire the engine into go-ethereum

### 6.1 Technical details

- In `eth/ethconfig/config.go`, create the engine from configuration:
  - if `config.XDPoS != nil`, return the XDPoS engine;
  - otherwise preserve upstream beacon, clique, and ethash paths.
- Configure `params.ChainConfig` so XDPoS fields are available during genesis and
  engine construction.
- In `eth/backend.go`, construct and wire the engine in this order:
  1. create the blockchain with the XDPoS engine wrapper;
  2. attach V1 consensus hooks;
  3. allocate any V2 engine channels or shared state;
  4. create the V2 engine;
  5. set the V2 commit hook that marks the finalized block;
  6. assign the engine with `SetEngineV2`;
  7. attach V2 consensus hooks;
  8. initialize the engine from the local head, allowing deferred
     initialization when the required gap header is not available.
- Port `eth/hooks` for reward, penalty, finality, and epoch-switch behavior.
- Set the blockchain finalized tip when V2 commits a block.

### 6.2 Cautions

- Hook order is load-bearing. V2 hooks must run after `SetEngineV2`, because the
  hook implementation checks that the V2 engine is non-nil.
- Do not close singleton engine channels when the miner stops.
- Make startup initialization non-fatal when a snap-synced node does not yet
  have the needed header; retry lazily when the required data arrives.
- Keep non-XDC chain behavior identical to upstream.

## 7. Step 5: Integrate XDPoS into core

### 7.1 Technical details

- Update blockchain handling:
  - add XDC-specific chain helpers;
  - enforce the XDPoS V2 committed-block boundary during reorg handling;
  - preserve committed-block markers across restart;
  - support total-difficulty backfill, gap snapshots, and missing-node
    recovery paths required by XDC sync.
- Extend genesis handling:
  - embed mainnet, apothem, devnet, and devnet551 genesis assets;
  - expose default genesis blocks with canonical hashes and state roots;
  - preserve predeployed system contracts at their canonical addresses.
- Update state processing:
  - route XDPoS signing transactions through a dedicated
    `ApplySigningTransaction` path;
  - route XDCx/empty special transactions through
    `ApplyEmptyTransaction`;
  - avoid executing normal EVM bytecode for those special transaction routes;
  - generate receipts, gas usage, and state changes consistent with XDPoSChain.
- Update transaction pool behavior:
  - add the special-transaction promotion path;
  - preserve nonce rules, fee-cap rules, replacement behavior, and TRC21 fee
    capacity checks;
  - keep special-transaction routing guarded by chain configuration.
- Add only the required XDC accessors and rawdb helpers; keep upstream storage
  layouts unchanged where possible.

### 7.2 Cautions

- Do not allow reorgs below the V2 committed block; that breaks BFT finality.
- Do not treat missing block bodies or missing trie nodes as valid zero-cost
  states.
- Do not let special transactions fall through to the normal EVM path.
- Do not change upstream transaction-pool behavior for non-XDC chains.
- Be careful with genesis fixture hashes and system-contract addresses; these
  must be verified against canonical values.
- Avoid adding new database keys that collide with upstream or XDCx keys.

## 8. Step 6: Port network protocols and sync behavior

### 8.1 Technical details

- Extend `eth/protocols/eth/protocol.go`:
  - define the XDC protocol family, including `XDPOS2` and `XDPOS2RID`;
  - keep the XDC protocol family recognizable from protocol version checks;
  - advertise the request-id-capable version before the legacy version;
  - preserve the legacy XDC message IDs for votes, timeouts, and sync info;
  - preserve legacy state-fetch messages required by XDC sync;
  - keep the legacy `ETH63` protocol available when required for peer
    compatibility.
- Port the XDC sync driver:
  - add the resident syncer and its fast/snap phase transitions;
  - implement pivot selection and verification;
  - implement gap snapshot computation and validation;
  - handle partial imports, lookahead, hedged requests, and peer scoring;
  - stop sync goroutines before database close.
- Port history backfill after snap/fast sync:
  - repair history-tail placeholders;
  - fetch missing bodies and receipts;
  - verify receipt roots before marking blocks complete;
  - keep the log index safe during bulk sync.
- Add XDC-aware request/response matching and error handling in the ETH
  protocol handler.

### 8.2 Cautions

- The sync path must not require pruned historical state for gap snapshots.
  Derive validator sets from epoch-switch headers or other canonical data.
- Keep request IDs and message payload shapes aligned with protocol version;
  mixing v100 and v101 formats causes silent peer incompatibility.
- Do not advertise snap capabilities that a healing node cannot serve.
- Do not let a low peer-advertised head end bulk sync prematurely.
- Handle mismatched, partial, or late peer responses without corrupting the
  syncer state.
- Verify that background sync workers exit before the database closes.

## 9. Step 7: Port miner, node, and CLI behavior

### 9.1 Technical details

- Port the XDC miner loop:
  - period handling;
  - V2 round updates;
  - special-transaction selection and ordering;
  - signing-transaction handling;
  - reward and penalty interaction with block production.
- Preserve XDC gas and fee rules:
  - gas limit plateau behavior;
  - base-fee handling at XDC fork heights;
  - tip-floor behavior;
  - special-transaction fee handling.
- Port operator-facing settings and defaults in `cmd/` and `node/`.
- Make ethstats behavior opt-in and remove compiled-in secrets.
- Port version and network-name metadata explicitly for the target release.

### 9.2 Cautions

- Do not block the miner or engine on unread channels; use bounded, non-blocking
  sends where the canonical protocol permits them.
- Do not bake secrets into binaries.
- Do not alter upstream CLI defaults for non-XDC networks.
- Ensure self-sealed blocks and signing transactions follow XDPoSChain rules.
- Validate the miner against both V1 and V2 chain configurations.

## 10. Step 8: Port system contracts and generated bindings

### 10.1 Technical details

- Add hand-written wrappers for XDC system contracts:
  - validator contract;
  - block-signer contract;
  - randomize contract;
  - TRC21 issuer contract;
  - XDCx contract.
- Keep ABI definitions, contract addresses, and method names aligned with
  XDPoSChain.
- Generate abigen bindings from canonical contract artifacts.
- Keep generated bindings in separate commits or files from hand-written
  wrappers.
- Add contract helper functions for reading validators, signers, and
  randomness sources.

### 10.2 Cautions

- Do not hand-edit generated bindings unless absolutely necessary; regenerate
  them from the canonical source when possible.
- Verify contract method signatures and return shapes against XDPoSChain RPC
  behavior.
- Do not assume system contracts are deployed in every test chain; guard reads
  and writes by network configuration and chain height.
- Keep checks and writes safe against malformed contract output or short
  header data.

## 11. Step 9: Port genesis fixtures, XDC services, and version metadata

### 11.1 Technical details

- Embed canonical genesis JSON assets using Go `embed`.
- Add constructors for canonical mainnet, apothem, devnet, and devnet551
  genesis blocks.
- Verify that genesis hashes and state roots match XDPoSChain.
- Port XDCx and XDCxlending services and their integration tests.
- Set `version/version.go` metadata based on the upstream version plus the XDC
  suffix.
- Ensure default network names use the canonical spelling and can be read back
  by the ERA/network code.

### 11.2 Cautions

- Do not modify genesis files to "fix" local test failures; verify hashes
  against canonical fixtures first.
- Keep network-name changes consistent across params, genesis, and tooling.
- Keep version metadata tied to the actual upstream baseline.
- Do not port old service stubs blindly if modern geth no longer has the
  corresponding APIs.

## 12. Step 10: Expose the XDPoS RPC surface

### 12.1 Technical details

- Modern go-ethereum no longer auto-registers engine APIs through
  `consensus.Engine`, so explicitly append the XDPoS APIs from
  `eth/backend.go`.
- Register the namespace with the exact canonical spelling `XDPoS`.
- Implement the planned RPC methods, including:
  - snapshot/epoch queries;
  - masternode and validator queries;
  - network information;
  - reward queries;
  - epoch and block-info queries.
- Expose write methods such as `propose` and `discard` only through
  authenticated endpoints.
- Update `internal/web3ext` method mappings to match the actual RPC names and
  namespace.
- Align response structures field-by-field with XDPoSChain.

### 12.2 Cautions

- A lowercase namespace is not compatible with clients expecting `XDPoS`.
- Do not expose state-changing RPC methods through unauthenticated endpoints.
- Verify response field names and types against XDPoSChain, not only against
  local unit tests.
- Be careful with V1/V2 height dispatch: snapshot and epoch methods must use
  the correct engine version at the requested height.
- Validate block and epoch range bounds before reading reward files or
  historical data.

## 13. Step 11: Port or harden security-sensitive behavior

### 13.1 Technical details

- Treat the following as security-critical areas and audit them before
  declaring the port complete:
  - QC and TC verification;
  - signature deduplication and high-S rejection;
  - vote locking and persisted safety state;
  - committed-block protection against reorgs;
  - epoch-switch validator derivation;
  - gap snapshot validation and seeding;
  - leader-turn and timeout checks;
  - special-transaction nonce, fee, and blacklist handling;
  - peer request limits, body limits, header extra limits, and queue bounds;
  - RPC input limits and authenticated write access.
- Add or port a regression test for every security fix.
- Keep each fix isolated in its own commit where practical.

### 13.2 Cautions

- Fail closed when required state or proof is unavailable.
- Do not silently skip signature or QC verification because an ancestor header
  is missing; only permit documented exceptions on the canonical bulk-sync or
  anchor path.
- Bound all peer-controlled and RPC-controlled inputs.
- Do not treat an overflowing account balance as empty.
- Do not let a failed snapshot read look like a valid zero snapshot.
- Do not assume that a deferred validation can be dropped when a queue is full.

## 14. Step 12: Uplift to a newer upstream go-ethereum tag

### 14.1 Technical details

- Fetch the new upstream tag and merge it into the port branch as a real
  merge.
- Keep upstream files unchanged except where the XDC slices genuinely own
  changes.
- Identify paths modified by both upstream and XDC layers.
- Re-apply the XDC behavior to the new upstream base.
- Put compatibility-only changes into a separate merge-adaptation commit.
- Keep upstream merge commits separate from XDC feature commits.
- Replay newer XDPoSChain parity fixes as separate commits.
- Re-run the complete verification suite after each uplift.

### 14.2 Cautions

- Do not rebase the port onto upstream; use `git merge` so the upstream tag
  stays an ancestor.
- Do not accept an upstream file wholesale if only one XDC branch is needed.
- Do not mix a parity fix with an upstream adaptation commit.
- Do not drop tests that cover old consensus encodings or historical fork
  boundaries.
- Do not copy excluded or generated content into the wrong layer.

## 15. Step 13: Verify the port

### 15.1 Technical details

- Format and lint modified files:
  - run `gofmt`;
  - run `goimports`;
  - run the repository's lint command.
- Build all commands and tools required by the repository.
- Run targeted tests:
  - consensus engine tests;
  - hook tests;
  - core blockchain, genesis, state processor, and txpool tests;
  - network, downloader, sync, and handler tests;
  - RPC compatibility tests.
- Run the full test suite and, where supported, the race-detector suite.
- Verify consensus compatibility:
  - header RLP compatibility;
  - V1/V2 encoding vectors;
  - cross-client signature and vote vectors;
  - V2 switch block and epoch behavior;
  - canonical genesis hashes and state roots;
  - predeployed system-contract state;
  - special transaction execution and receipts;
  - gap snapshot and history backfill behavior;
  - committed-block reorg protection.
- Verify RPC compatibility:
  - namespace spelling;
  - method names;
  - request and response field names;
  - V1/V2 height dispatch;
  - authenticated write methods.

### 15.2 Cautions

- A passing compile does not prove consensus compatibility; run encoding and
  state-root vectors.
- Do not rely only on local unit tests for RPC parity; compare against the
  canonical XDPoSChain client.
- Verify both synced-from-genesis and snap/fast-synced node behavior.
- Check behavior across mainnet, apothem, and test networks where applicable.
- Do not ignore warnings about missing headers, missing receipts, or
  incomplete state; they often indicate a sync or consensus bug.

## 16. Step 14: Organize the port for review

### 16.1 Technical details

- Keep implementation slices in this order:
  1. header data model and chain configuration;
  2. consensus engine;
  3. engine compatibility tests;
  4. core integration;
  5. network and sync;
  6. miner, node, and CLI;
  7. system-contract wrappers;
  8. generated bindings;
  9. genesis fixtures, XDC services, and version;
  10. upstream merge adaptation;
  11. parity and security fixes.
- Keep generated files in their own layer.
- Keep tests close to the behavior they verify.
- Record known gaps explicitly, including missing RPC methods, response-shape
  differences, and intentionally excluded experimental features.

### 16.2 Cautions

- Do not squash unrelated layers into a single commit.
- Do not hide security fixes inside large adaptation commits.
- Do not include excluded experimental features or unrelated operator files in
  the main port when the goal is a reviewable, auditable port.
- Do not claim full parity for a feature that has not been verified against
  XDPoSChain.

## 17. Common failure modes

- V2 hooks attached before the V2 engine is set.
- Historical header RLP changed by field width or ordering.
- A global upstream behavior change that breaks non-XDC chains.
- Fast sync without gap snapshot support.
- Reorgs allowed below the BFT committed block.
- Special transactions accidentally executed as normal EVM transactions.
- Missing explicit `XDPoS` API registration.
- Stale test expectations copied from an old geth version.
- Hand-written edits mixed into generated contract bindings.
- Missing bounds checks on peer responses, RPC inputs, header extras, or future
  block queues.
