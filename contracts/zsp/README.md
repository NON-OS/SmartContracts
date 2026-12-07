# ZeroState Pass

ERC-721 at
[`0x7b575DD8e8b111c52Ab1e872924d4Efd4DF403df`](https://etherscan.io/address/0x7b575DD8e8b111c52Ab1e872924d4Efd4DF403df),
not upgradeable. Name "Zero-State Pass", symbol ZSP. Source:
`src/ZeroState.sol`, contract `ZeroState`.

Compiled with solc 0.8.20, 200 optimizer runs, EVM version Paris, against
OpenZeppelin 4.9.0 (installed as `@openzeppelin/contracts-v4`). The source is
kept exactly as deployed.

## Use in staking

NOX staking multiplies a staker's reward weight by a factor that depends on
the number of passes held, from 1.25x for one pass to 2.50x for five or more
([`docs/ECONOMICS.md`](../../docs/ECONOMICS.md#staking-rewards)). A holder can
also bind a pass to a staking position with `bindZeroStatePass` in
[`NOXStakingV4.sol`](../staking/src/NOXStakingV4.sol); the binding is
checked against current ownership and does not change the reward weight.

Revenue sharing and roles in other NØNOS services are planned for pass
holders and are not built.

## Owner

The owner, `0xc3235a772926aC06ed9F866e88A36836803483Ac`, can switch the
pass reward claim on or off (it is off: `claimingActive` is false), change
the metadata URI, withdraw ERC-20 tokens held by the contract, and transfer
ownership. The owner cannot mint, and the supply is fully minted
([`docs/ECONOMICS.md`](../../docs/ECONOMICS.md#zerostate-pass)).
