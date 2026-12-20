---
status: accepted
---

# Activate deferred EVM rules at EIP1559 on XDC

## Context

geth v1.17.11 activates EIP-2929 at Berlin, EIP-3529 and EIP-3541 at London, and EIP-3860 and the EIP-3651 warm coinbase at Shanghai, and selects instruction tables and transaction-type gates from those fork switches. dev-upgrade (`5ae8f5e6f1`) activates EIP-2929, EIP-2930 access lists, EIP-3529, EIP-3541, EIP-3651 and EIP-3860 only at `EIP1559Block`. Its Berlin instruction set leaves `enable2929` commented out, its London layer only enables EIP-3198, its Shanghai layer only enables EIP-3855 (PUSH0), and its `eip1559InstructionSet` layer enables EIP-2929, EIP-3529 and EIP-3860. XDC also has no blob transaction type: dev-upgrade's transaction types are legacy `0x00`, access-list `0x01`, dynamic-fee `0x02` and set-code `0x04`.

The fork switch heights themselves are not changed: Apothem activates Berlin/London/Shanghai at `61,290,000` and EIP1559 at `71,550,000`; mainnet activates Berlin/London/Shanghai at `76,321,000` and EIP1559 at `98,800,200`; devnet activates them at `0` and EIP1559 at `25,000`. Re-using geth's table and flag wiring directly would change gas charging, refunds, code deployment, transaction admission and signer selection across those historical ranges.

## Decision

1. `params.ChainConfig.Rules` is the single authoritative XDC rule-activation mapping. It keeps the geth three-argument signature and adds/uses effective-rule fields: `IsEIP2929`, `IsEIP3529`, `IsEIP3541`, `IsEIP3651` and `IsEIP3860` equal `c.IsEIP1559(num)` for XDC configs and geth's `IsBerlin`/`IsLondon`/`IsShanghai` switches for non-XDC configs. `IsBerlin`, `IsLondon` and `IsShanghai` keep their block-number fork-switch meaning for header and opcode-table selection; they are not overloaded with EIP1559 semantics. `Rules.IsEIP1559` is the effective EIP-1559 gate on both tracks: XDC uses `c.IsEIP1559(num)` from `EIP1559Block`, non-XDC uses `c.IsLondon(num)`, and `ChainConfig.IsEIP1559(num)` dispatches by `IsXDC()` the same way. Consumers gate on these `Rules` fields, not on ad-hoc `IsXDC()` checks at each call site.
2. `core/vm` keeps geth's instruction tables for non-XDC configurations and adds an independent XDC instruction-set cascade and `NewEVM` selection branch matching dev-upgrade: `newAmsterdam ← newOsaka ← newPrague ← newCancun ← newEip1559 ← newShanghai ← newMerge ← newLondon ← newBerlin ← newIstanbul ← newConstantinople ← newByzantium` (defined by `core/vm/jump_table.go`'s `new*InstructionSet` functions, mirroring dev-upgrade); `newOsakaInstructionSet` adds only `enable7939` (EIP-7939 CLZ opcode), XDC Berlin has no EIP-2929, London only EIP-3198, Shanghai only EIP-3855, and `newEip1559InstructionSet` enables EIP-2929, EIP-3529 and EIP-3860. EIP-3541, access-list warm-up and the EIP-3651 warm coinbase use the mapped `Rules` fields. Non-XDC geth tables remain untouched.
3. XDC transaction-type and signer behavior follows dev-upgrade: before EIP1559 only legacy transactions are accepted; from EIP1559 types 1 and 2 are accepted; from Prague type 4 is accepted; type 3 blob transactions are rejected on XDC in every config-aware path (txpool validation, block validation, state transition, RPC and signing) while non-XDC retains geth blob support. `MakeSigner` and `LatestSigner` dispatch XDC by block-number fields (`PragueBlock`, `EIP1559Block`, `EIP155Block`) and retain geth's time/block behavior for non-XDC; `MakeSigner` keeps geth's `blockTime` parameter. Shared transaction decoding remains config-agnostic so non-XDC can still decode blob transactions.
4. The mapping and its tests are delivered by U03-110; U09-020, U09-030 and U15-010 consume it. Tests cover every mapped field at `fork-1`/`fork`/`fork+1` for XDC and non-XDC, the transaction-type/signer matrix, and historical execution/state-root vectors for Apothem `[61,290,000, 71,550,000)`, mainnet `[76,321,000, 98,800,200)` and devnet `[0,25,000)`.

## Considered options

- **Reuse geth's fork-height activation directly.** Rejected: it changes consensus gas/state-root behavior in the Berlin-to-EIP1559 ranges and accepts blob transactions and signer stages absent from dev-upgrade.
- **Overload `Rules.IsBerlin`/`IsLondon`/`IsShanghai` to mean EIP1559 activation on XDC.** Rejected: BASEFEE, PUSH0 and instruction-table selection still need the real fork-switch heights, and overloading would silently change unrelated consumers.
- **Patch each call site with `IsXDC()` branches.** Rejected: easy to miss consumers and easy to regress on geth merges; one `Rules` mapping keeps XDC and non-XDC dual-track behavior explicit.
- **Remove blob transaction type 3 from shared transaction code.** Rejected: non-XDC must keep geth blob support; XDC rejection belongs in config-aware admission and execution paths.

## Consequences

- Historical XDC execution in the Berlin/London/Shanghai-to-EIP1559 windows uses dev-upgrade semantics without changing non-XDC geth behavior.
- U03-110 and the consuming tasks must add explicit regression tests; missing a rule field or call site is a consensus-critical defect.
- `MakeSigner`/`LatestSigner` and type-3 rejection must be covered in both XDC and non-XDC modes, including the block ranges above.
