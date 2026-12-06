# NOX staking

ERC-1967 UUPS proxy at
[`0xa94d6009790Ba13597A1E1b7cF4e1531eA513613`](https://etherscan.io/address/0xa94d6009790Ba13597A1E1b7cF4e1531eA513613).

## Sources

| File | Contract | Address | Status |
|---|---|---|---|
| `src/NOXStakingV4Restore.sol` | `NOXStakingV4Restore` | `0x33a701dD66C145772Bf648d3E774E926010e48BB` | Live |
| `src/NOXStakingV4.sol` | `NOXStakingV4` | | Base of V4Restore |

Compiled with solc 0.8.24, via IR, 1 optimizer run, EVM version Paris,
against OpenZeppelin 5.0.0.

## Roles

The multisig `0x3a52ea60F61036Afbbec25F46a64485Ac4477Ccc` holds
`DEFAULT_ADMIN_ROLE`, `ADMIN_ROLE` and `UPGRADER_ROLE`.

`ADMIN_ROLE` can pause and unpause staking, set the early-unlock penalty,
the genesis time and the protected reward reserve, migrate accounts from
earlier storage layouts, restore stranded positions once per account, and
withdraw tokens. NOX can be withdrawn only above the staked total plus the
protected reserve; other tokens can be withdrawn without limit.

`UPGRADER_ROLE` can replace the implementation.

Source files are kept exactly as deployed.
