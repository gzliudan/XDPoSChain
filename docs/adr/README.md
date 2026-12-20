# Architecture Decision Records

ADRs governing the geth v1.17.11 port in `new-xdc`. `0002`, `0003`, `0006` and `0007` are retained from `dev-upgrade`; `0008`–`0014` are new for the port. Numbers are stable; the gaps `0001`, `0004` and `0005` are deliberately not ported and are recorded below.

| ADR | Status | Title |
| :--- | :--- | :--- |
| [0002](0002-require-standard-fork-sequence.md) | accepted | Reject chain configs that skip a fork their rules depend on |
| [0003](0003-enforce-gap-within-epoch.md) | accepted | Enforce `0 < gap < epoch` in `params` and `core` |
| [0006](0006-define-slot-number-as-block-number.md) | accepted | Define the slot number as the block number |
| [0007](0007-burn-the-base-fee.md) | accepted | Burn the base fee from a dedicated XDC fork and pay the tip to the masternode owner |
| [0008](0008-geth-native-genesis-config.md) | accepted | Use geth's genesis and chain configuration flow and replace `XDPoS_getConfig` with `eth_config` |
| [0009](0009-address-prefix-policy.md) | accepted | Address prefix policy |
| [0010](0010-select-snap-sync-version.md) | accepted | Select snap/1 or snap/2 at startup and fall back to full sync when BALs are unavailable |
| [0011](0011-keep-xdc-total-difficulty-as-derived-legacy-cache.md) | accepted | Keep XDC total difficulty as a wire-only derived cache |
| [0012](0012-select-discv4-packet-layout-per-node.md) | accepted | Select the discv4 packet layout per node |
| [0013](0013-activate-deferred-evm-rules-at-eip1559.md) | accepted | Activate deferred EVM rules at EIP1559 on XDC |
| [0014](0014-store-xdcx-lending-tries-on-hash-scheme-triedb.md) | accepted | Store XDCx/lending auxiliary tries on the hash-scheme triedb over the XDCx side database |

## Not ported (recorded gaps)

These `dev-upgrade` ADRs are deliberately not carried into `new-xdc`. Their numbers are left unused rather than renumbered, so existing `ADR-000N` references keep their meaning. The same dispositions are recorded in `docs/port-geth/u01-baseline.md` U01-050; the ADR-0001 gap is also noted in `docs/port-geth/plan.md` §5.5.1; the table below records why each gap is not carried.

| ADR | dev-upgrade status | Title | Reason not ported |
| :--- | :--- | :--- | :--- |
| 0001 | accepted | Bound the executed marker to the lifetime of the state it guards | The executed-marker mechanism is not ported (plan §5.5.1): geth v1.17.11 native known-block/`HasBlockAndState`, snap/pivot and reorg re-execution paths replace it. |
| 0004 | accepted | Split the eth wire layer into `eth/protocols/eth`, matching geth #21482 without snap | The split is already in the geth v1.17.11 baseline and live `dev-upgrade` (`eth/protocols/eth`), so there is no layout refactor to port; only this ADR text stays in `dev-upgrade` history, and U13/U14 apply the XDC wire adaptations directly in that package. |
| 0005 | proposed | Port Amsterdam EIPs one at a time, verbatim from upstream | Superseded by the geth v1.17.11 Amsterdam baseline (EIP-2780/7976/7981/8037) and the §5.2.7 dual-track split (dev-upgrade `enable8037` table, shared EIP-2780 intrinsic base); this ADR text is retained only in `dev-upgrade` history. |
