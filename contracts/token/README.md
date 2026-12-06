# $NOX token

ERC-1967 UUPS proxy at
[`0x0a26c80Be4E060e688d7C23aDdB92cBb5D2C9eCA`](https://etherscan.io/token/0x0a26c80Be4E060e688d7C23aDdB92cBb5D2C9eCA).
Name NONOS, symbol NOX, 18 decimals.

## Sources

| File | Contract | Address | Status |
|---|---|---|---|
| `src/NOXTokenFinal.sol` | `NONOS_NOX_FINAL` | `0x961df76e76c4455fb7580A5E0330F03e4C07d409` | Live since block 26,574,147 |
| `src/NOXTransferAuthorization.sol` | `NOXTransferAuthorization` | | EIP-3009, inherited by the final implementation |
| `src/recovery/NOXTokenV3_2.sol` | `NONOS_NOX_MAINNET_V3_2` | `0x893db5816d98632728C1432083514AE58A0e83bf` | Superseded |
| `src/recovery/NOXTokenV3_1.sol` | | | The copy of V3_1 that V3_2 was compiled against |
| `src/NOXTokenV3_1.sol` | `NONOS_NOX_MAINNET_V3_1` | `0x9bf9d1DC66C7c571b59F5A9195F46D2d19CDFb3c` | Superseded |
| `src/NOXTokenV3.sol` | `NONOS_NOX_MAINNET_V3` | | Base of V3_1 and V3_2 |

All versions were compiled with solc 0.8.24, via IR, 1 optimizer run, EVM
version Paris, against OpenZeppelin 5.0.0.

## Parameters

| Parameter | Value |
|---|---|
| Buy, sell and transfer tax | 0, 300 and 0 basis points |
| Burn share of each fee | 1,000 basis points |
| Fee sale threshold | 50,000 NOX |
| Maximum fee sale | 500,000 NOX |
| Fee sale slippage limit | 300 basis points |
| Taxed pair | `0x07CE5889D2EB681Af3bD61db24Ab2602c502Bd1B` (Uniswap V2 NOX/WETH) |
| Fee recipient | the multisig `0x3a52ea60F61036Afbbec25F46a64485Ac4477Ccc` |
| Roles | the multisig holds `TAX_ROLE`; no other role is held |

The buy and sell rates can only be lowered, through `lowerTax`. The transfer
rate is fixed at zero. When both rates reach zero, `TAX_ROLE` is revoked and
any remaining collected fee is sold or, below the threshold, burned on a
later sale. All other parameters are fixed.

## Verification

The final implementation's runtime is 14,389 bytes. With its two immutable
words zeroed, its keccak-256 hash is
`0x5e2d5b0ae360d0bc2744d315e59c5eadf5982835ed82a05d670f5e960c75d23f`.

`make verify` rebuilds it and checks that hash, `make verify-chain` compares
it with the deployed code, and `make layout` checks its storage layout
against V3_1. The Lean proofs are in [`formal/`](../../formal).

Source files are kept exactly as deployed. Documentation is kept here and
in [`docs/`](../../docs) so the sources continue to build to the deployed
bytecode.
