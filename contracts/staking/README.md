# NOX staking

ERC-1967 UUPS proxy at
[`0xa94d6009790Ba13597A1E1b7cF4e1531eA513613`](https://etherscan.io/address/0xa94d6009790Ba13597A1E1b7cF4e1531eA513613),
running `NOXStakingV4Restore` at
[`0x33a701dD66C145772Bf648d3E774E926010e48BB`](https://etherscan.io/address/0x33a701dD66C145772Bf648d3E774E926010e48BB).

## Sources

| File | Contract | Role |
|---|---|---|
| `src/NOXStakingV4Restore.sol` | `NOXStakingV4Restore` | The live implementation (AGPL-3.0-only) |
| `src/NOXStakingV4.sol` | `NOXStakingV4` | Its base contract (MIT) |

Compiled with solc 0.8.24, via IR, 1 optimizer run, EVM version Paris,
against OpenZeppelin 5.0.0. The files are kept exactly as deployed.

## Roles

The multisig `0x3a52ea60F61036Afbbec25F46a64485Ac4477Ccc` holds
`DEFAULT_ADMIN_ROLE`, `ADMIN_ROLE` and `UPGRADER_ROLE`. `UPGRADER_ROLE`
replaces the implementation. `ADMIN_ROLE` pauses and unpauses, sets the
early-unlock penalty, the genesis time and the protected reward reserve,
migrates and restores accounts, and withdraws tokens: NOX only above the
staked total plus the protected reserve, other tokens without limit.

## Documentation

- Behavior: [`docs/ARCHITECTURE.md`](../../docs/ARCHITECTURE.md#nox-staking)
- Emission, multipliers and penalty: [`docs/ECONOMICS.md`](../../docs/ECONOMICS.md#staking-rewards)
- Trust assumptions: [`docs/SECURITY.md`](../../docs/SECURITY.md)
