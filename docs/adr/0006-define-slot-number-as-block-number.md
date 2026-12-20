---
status: accepted
---

# Define the slot number as the block number

Symbols are referenced rather than lines, which drift as the tree moves. The `IsXDC()` gate in `core.NewEVMBlockContext` is the new-xdc adaptation (plan §5.2.7 / U09-020); dev-upgrade fills the slot from `header.Number` unconditionally and has no `SlotNumber` header field.

## Context

EIP-7843 adds the `SLOTNUM` opcode (`0x4b`, 2 gas) that returns the slot number of the block being executed. Upstream go-ethereum gets the value from the consensus layer through the engine API and stores it in a `SlotNumber` execution header field, which is what makes the block self-contained for proving.

XDPoSChain has neither a beacon chain nor an engine API. Before this decision the Amsterdam instruction set (`newAmsterdamInstructionSet` in `core/vm/jump_table.go`) omitted the opcode, because the chain had no source for the value (#2760). Solidity 0.8.37 exposes `block.slotnum` for `--evm-version amsterdam`, so bytecode compiled for that target could not run here while the opcode was missing.

Upstream geth v1.17.11 includes EIP-7843 and the optional `SlotNumber` header field. XDC ports the opcode as-is but takes its value from the block number, because this chain has no consensus layer to supply a slot.

## Decision

The slot number of a block is its block number. One block occupies one slot, and there are no empty slots.

`SLOTNUM` returns `vm.BlockContext.SlotNum`. `core.NewEVMBlockContext` selects it by configuration: for XDC (`IsXDC()`, added by the new-xdc port) it fills the slot from `header.Number`; for other chains it keeps geth's header-derived `header.SlotNumber`, and XDC never writes or accepts that optional field (U06-105 rejects imported XDC headers setting it).

## Considered options

- **Derive the slot from time** (elapsed time divided by a slot duration). Rejected: XDC only enforces `parent.Time + Period <= header.Time` (v1, `verifyHeader` in `consensus/XDPoS/engines/engine_v1/engine.go`; v2, `verifyHeader` in `consensus/XDPoS/engines/engine_v2/verifyHeader.go`), and v2 takes `MinePeriod` from `V2.Config(round)`. The value would therefore not be a function of the header the EVM sees, and a block that arrives late would have no on-chain way to say which slot it was for.
- **Use the v2 round from the extra data.** Rejected: the round is the consensus attempt counter, not a block counter. A timeout certificate advances it without producing a block (`processTC` calls `setNewRound(timeoutCert.Round+1)`, `consensus/XDPoS/engines/engine_v2/timeout.go`), so a block's round can exceed the previous block's round by more than one and `SLOTNUM` would stop matching the block number. It is also cumulative rather than epoch-local: `IsEpochSwitch` derives the epoch from `V2.SwitchEpoch + round / Epoch` (`consensus/XDPoS/engines/engine_v2/epochSwitch.go`), so the round keeps increasing across epoch switches instead of resetting.
- **Populate the optional `SlotNumber` header field with the block number.** Rejected: the value is already a pure function of the header, so the field would be consensus-critical duplication, and any disagreement between the field and the derivation is a fork rather than a local error. `PREVRANDAO` is handled the same way on this chain, derived from the block number in `NewEVMBlockContext` (`core/evm.go`) instead of stored.
- **Leave the opcode out.** Rejected: executions of `SLOTNUM` would keep failing on any chain that activates Amsterdam, so bytecode that uses `block.slotnum` would stay unservable. This decision adds the opcode for Amsterdam.

## Consequences

- `block.slotnum == block.number` wherever `SLOTNUM` executes, i.e. on any XDC chain that schedules Amsterdam. Non-XDC configurations keep geth's header-derived `SLOTNUM`; the block-number fallback is gated by `IsXDC()` in `core.NewEVMBlockContext` (`plan §5.2.7 / U09-020`).
- An RPC block-number override moves the slot number with it: when the overridden number activates Amsterdam and within the `uint64` range described next, `eth_call` and `debug_traceCall` with `blockOverrides.number` report the overridden number from both `NUMBER` and `SLOTNUM`.
- The slot number is a `uint64`, so a block number beyond that range truncates — the same limit `NewEVMBlockContext` applies to a header number.
- The block hash, the genesis, the two sealing hashes and the RPC header outputs are untouched for canonical headers, so there are no historical block changes; U06-105 rejects any imported XDC header that sets the optional `SlotNumber` field (plan §5.2.7 / §6.3.2).
- If XDC ever defines slots independently of block numbers, a header field becomes unavoidable. This ADR records why none exists today.
- Amsterdam activation and gas semantics are governed by the port plan (§5.2.7): XDC configs use the dev-upgrade `enable8037` semantics (ported and adapted to geth v1.17.11 APIs by U09-020), while non-XDC configs keep upstream geth `enable8037And8038`. This ADR fixes only the value of `SLOTNUM`.

## Out of scope

Amsterdam activation schedule and EIP-8037/EIP-8038 semantics (plan §5.2.7).

## References

#2760 · ethereum/go-ethereum#33589 · EIP-7843 <https://eips.ethereum.org/EIPS/eip-7843>
