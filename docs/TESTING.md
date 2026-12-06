# Testing

## Running the tests

```sh
make test                         # unit and fuzz tests
make test-fork RPC=<mainnet-url>  # adds the fork tests
make coverage                     # line and branch coverage
make layout                       # storage layout of the final token implementation
make proofs                       # Lean proofs
```

Fuzz tests run 10,000 times each. Fork tests read live mainnet state and
run all transactions locally; nothing is sent to the network. They are
skipped unless `MAINNET_RPC_URL` (or `RPC` for `make`) is set.

## Suites

| Suite | Tests | Coverage |
|---|---:|---|
| `contracts/token/test/NOXTokenFinal.t.sol` | 24 | The final implementation after an upgrade from V3_1: initialization, role restrictions, refused upgrades, removed functions, tax reductions, fee amounts, the fee sale and remainder burn, the same-block rule, EIP-3009 and ERC-1271 signatures. |
| `contracts/token/test/NOXTokenFinal.fork.t.sol` | 7 | The live token on a mainnet fork: roles, refused upgrades, real Uniswap V2 trades and the same-block rule. |
| `contracts/token/test/NOXTokenV3_1.t.sol` | 8 | V3_1 with the mainnet fee settings: untaxed buys, the 3% sell fee and its burn, transfers, the fee sale, the blacklist, the V3_2 recovery function and upgrade permissions. |
| `contracts/staking/test/NOXStakingV4.t.sol` | 39 | Staking, locks, boosts, ZeroState Pass binding, migration, pause and roles. |
| `contracts/staking/test/NOXStakingV4Restore.t.sol` | 2 | Restoring positions left by the interim implementation, once per account and by an admin only. |
| `contracts/staking/test/NOXStakingLive.fork.t.sol` | 2 | The live staking proxy: implementation, configuration, roles and solvency. |
| `contracts/zsp/test/ZeroState.t.sol` | 5 | Supply, per-wallet limit, price, owner functions, the claim switch and the live contract. |

## Coverage

Measured without a fork using `make coverage`.

| Source | Lines | Branches |
|---|---:|---:|
| `NOXTokenFinal.sol` | 86.2% | 71.4% |
| `NOXTransferAuthorization.sol` | 87.5% | 50.0% |
| `NOXTokenV3_1.sol` | 79.2% | 50.0% |
| `NOXTokenV3.sol` | 48.4% | 9.8% |
| `NOXStakingV4Restore.sol` | 97.8% | 18.2% |
| `NOXStakingV4.sol` | 73.5% | 35.4% |
| `ZeroState.sol` | 77.8% | 0.0% |
| All sources | 67.5% | 29.8% |

Most of the uncovered lines in `NOXTokenV3.sol` are setters for limits and
guards that later versions no longer use.

## Formatting

`forge fmt` skips `NOXTokenFinal.sol` and `NOXTransferAuthorization.sol`
(see `foundry.toml`). Their source text is part of the compiler metadata, so
reformatting them would change the deployed bytecode hash.
