---
status: accepted
---

# Address prefix policy

## Context

dev-upgrade emits `xdc` from `Address.Hex()`/`String()` and `0x` from `Format`/`TerminalString()`, and switches only `MarshalText` on `common.Enable0xPrefix`.

## Decision

Keep process-wide `common.Enable0xPrefix` as the single startup prefix switch (default `0x`; `--enable-xdc-prefix` selects `xdc`; deprecated `--enable-0x-prefix` only warns and is mutually exclusive with `--enable-xdc-prefix`). `Address.Hex()`, `String()`, `Format` (`%v`/`%s`/`%q`), `TerminalString()` and `MarshalText` follow it. `String0x()` stays fixed at `0x`, `XDCHex()` (added by the port; plan §5.2.6) is the explicit `xdc` formatter for CLI text that must match the baseline, and `hexutil.Bytes.MarshalXDCText` remains the encoder `Address.MarshalText` uses in flag-off (`xdc`) mode. Input parsing accepts both prefixes regardless of the switch (`IsHexAddress`, `UnmarshalText`/`UnmarshalJSON`, `hexutil` `checkText`, `eth/filters` `decodeAddress`, JSRE `web3.js` `inputAddressFormatter`); `hexutil.Decode` remains `0x`-only. Default mode matches upstream geth and avoids XDC patches in upstream code/tests, while `--enable-xdc-prefix` stays coherent across all text forms.

## Considered options

- Keep `Hex()`/`String()` permanently `xdc`: closest to the baseline, but forces XDC adaptations in upstream code/tests and re-breaks on geth merges.
- Keep `Hex()`/`String()` permanently `0x`: pure, but `--enable-xdc-prefix` would mix `0x` and `xdc` prefixes.
- Follow `common.Enable0xPrefix` (chosen): upstream-compatible default and coherent `xdc` mode.

## Consequences

- In default mode, response map keys and RPC text/logs built through `Hex()`/`String()` change from `xdc...` to `0x...` (call sites using `Format`/`TerminalString` already emitted `0x`); this includes the `txpool_inspect` pending/queued account map keys and its destination-address text as well as `txpool_content` and `eth_getCandidates`. `txpool_contentFrom` is unchanged in default mode: its outer/inner map keys are `pending`/`queued` and decimal nonce strings, and its `From`/`To` fields use `MarshalText` (already `0x` by default, switching to `xdc` only under `--enable-xdc-prefix`). Update the RPC diff whitelist and `docs/xdc/txpool/*` samples for the `Hex()`/`String()` call sites (no default-mode sample change for `txpool_contentFrom`), adding a `txpool_inspect` example. Under `--enable-xdc-prefix` those `Hex()`/`String()` sites return to `xdc`; no call site hard-codes the prefix.
- CLI text that must match the baseline (`XDC account new`, `ethkey`, `puppeth` prompts) calls `XDCHex()`; keep `MarshalXDCText` alongside the switch-aware `MarshalText`.
- Existing `String0x()` call sites stay fixed at `0x`. Library linking must use `String0x()[2:]` (#2631, retained by #2786), replacing the v1.17.11 baseline's `String()[2:]` in `accounts/abi/abigen/source.go.tpl:101` and `accounts/abi/bind/v2/dep_tree.go:112` with the dev-upgrade implementation (`:116` / `:115`): `--enable-xdc-prefix` would turn `String()[2:]` into a 41-character `"c"+40 hex` slice and corrupt linked bytecode; keep `TestContractLinking` and generated-template assertions enabled.
- `Enable0xPrefix` is written once during startup config parsing (`cmd/XDC/config.go`), then read-only; tests that change it must use `t.Cleanup`, avoid parallel default-mode tests, and pass `-race`.
