# ZeroState Pass

ERC-721 at
[`0x7b575DD8e8b111c52Ab1e872924d4Efd4DF403df`](https://etherscan.io/address/0x7b575DD8e8b111c52Ab1e872924d4Efd4DF403df),
not upgradeable. Name "Zero-State Pass", symbol ZSP.

| Property | Value |
|---|---|
| Supply | 374, all minted |
| Limit per wallet | 3 |
| Mint price | 0.125 ETH |

## Staking boost

NOX staking reads the number of passes a staker holds and multiplies the
staker's reward weight.

| Passes held | Reward weight |
|---:|---:|
| 0 | 1.00x |
| 1 | 1.25x |
| 2 | 1.50x |
| 3 | 1.75x |
| 4 | 2.00x |
| 5 or more | 2.50x |

A holder can also bind a specific pass to a staking position with
`bindZeroStatePass`; the binding is checked against current ownership. See
`getBoostMultiplier` and `bindZeroStatePass` in
[`NOXStakingV4.sol`](../staking/src/NOXStakingV4.sol).

Revenue sharing and roles in upcoming NØNOS utilities are planned for pass
holders. Each will be documented here, with its contract address, once it is
deployed.

## Owner permissions

`ZeroState.sol` includes a one-time reward claim per pass. The claim is
switched off on mainnet (`claimingActive` is `false`), so passes carry no
token claim.

The owner, `0xc3235a772926aC06ed9F866e88A36836803483Ac`, can turn the claim
on or off, change the metadata URI, and withdraw tokens held by the
contract. The owner cannot mint.

## Build

Compiled with solc 0.8.20, 200 optimizer runs, EVM version Paris, against
OpenZeppelin 4.9.0 (installed as `@openzeppelin/contracts-v4`). The source
is kept exactly as deployed.
