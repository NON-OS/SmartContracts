# $NOX token

ERC-1967 UUPS proxy at
[`0x0a26c80Be4E060e688d7C23aDdB92cBb5D2C9eCA`](https://etherscan.io/token/0x0a26c80Be4E060e688d7C23aDdB92cBb5D2C9eCA),
running `NONOS_NOX_FINAL` at
[`0x961df76e76c4455fb7580A5E0330F03e4C07d409`](https://etherscan.io/address/0x961df76e76c4455fb7580A5E0330F03e4C07d409)
since block 26,574,147. Name NONOS, symbol NOX, 18 decimals.

## Sources

| File | Contract | Purpose |
|---|---|---|
| `src/NOXTokenFinal.sol` | `NONOS_NOX_FINAL` | `0x961df76e76c4455fb7580A5E0330F03e4C07d409`, the live implementation |
| `src/NOXTransferAuthorization.sol` | `NOXTransferAuthorization` | EIP-3009 base of `NONOS_NOX_FINAL` |
| `src/NOXTokenV3.sol` | `NONOS_NOX_MAINNET_V3` | Base of the two earlier implementations; `NONOS_NOX_FINAL` imports interfaces from it |
| `src/NOXTokenV3_1.sol` | `NONOS_NOX_MAINNET_V3_1` | `0x9bf9d1DC66C7c571b59F5A9195F46D2d19CDFb3c`, earlier implementation |
| `src/recovery/NOXTokenV3_2.sol` | `NONOS_NOX_MAINNET_V3_2` | `0x893db5816d98632728C1432083514AE58A0e83bf`, earlier implementation |
| `src/recovery/NOXTokenV3_1.sol` | `NONOS_NOX_MAINNET_V3_1` | The copy of V3_1 that V3_2 compiles against |

Each was compiled with solc 0.8.24, via IR, 1 optimizer run, EVM version
Paris, against OpenZeppelin 5.0.0. The files are kept exactly as deployed:
their text is part of the compiler metadata hashed into the runtime code.

## Documentation

- Behavior: [`docs/ARCHITECTURE.md`](../../docs/ARCHITECTURE.md#nox-token)
- Tax, burn and fee sale values: [`docs/ECONOMICS.md`](../../docs/ECONOMICS.md)
- Rebuild and storage layout checks: [`docs/OPERATIONS.md`](../../docs/OPERATIONS.md), [`docs/VERIFICATION.md`](../../docs/VERIFICATION.md)
- Lean proofs: [`formal/`](../../formal)
