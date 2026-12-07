# Verification

## Commands

| Command | Check | Needs |
|---|---|---|
| `make verify` | Rebuilds each recorded contract and compares it with the recorded hash ([`OPERATIONS.md`](OPERATIONS.md#how-the-rebuild-works)) | Python 3, npm |
| `make verify-chain RPC=<url>` | Also compares each build with the code at its address | Python 3, npm, an RPC endpoint |
| `make test` | Unit and fuzz tests; fork tests are skipped | Foundry |
| `make test-fork RPC=<url>` | Unit, fuzz and fork tests | Foundry, an RPC endpoint |
| `make layout` | Storage layout of the token implementation | Foundry |
| `make coverage` | Line, statement, branch and function coverage | Foundry |
| `make proofs` | Builds the Lean proofs and checks their axioms | Lean 4.15.0 |
| `make analyze` | Slither and Aderyn against the triaged findings | Foundry, Slither 0.11.3, Aderyn 0.6.8 |
| `make secrets` | gitleaks over the repository history | gitleaks |

CI ([`.github/workflows/ci.yml`](../.github/workflows/ci.yml)) runs all of
them except `verify-chain` and `test-fork`, with Foundry 1.8.6, Lean 4.15.0,
Slither 0.11.3, Aderyn 0.6.8 and gitleaks 8.21.2, each pinned by sha256 or
commit.

## Tests

Fuzz tests run 10,000 times each (`[fuzz]` in `foundry.toml`). Fork tests
read mainnet state through `MAINNET_RPC_URL` and execute every transaction
locally; nothing is sent to the network. The counts below are from
`forge test --list`.

| Suite | Tests | Subject |
|---|---:|---|
| `contracts/token/test/NOXTokenFinal.t.sol` | 24 | The token implementation installed through `upgradeToAndCall` and `initializeFinal` on a proxy with the mainnet fee settings: roles, refused upgrades, removed functions, tax reductions, fee amounts, fee sale and remainder burn, the same-block rule, EIP-3009 and ERC-1271 signatures. |
| `contracts/token/test/NOXTokenFinal.fork.t.sol` | 7 | The live token: roles, refused upgrades, unchanged balances, real Uniswap V2 trades and the same-block rule. |
| `contracts/token/test/NOXTokenV3_1.t.sol` | 8 | The earlier deployed implementations V3_1 and V3_2, built from this repository. |
| `contracts/staking/test/NOXStakingV4.t.sol` | 39 | Staking, locks, boosts, pass binding, migration, pause, reserve limits and roles. |
| `contracts/staking/test/NOXStakingV4Restore.t.sol` | 2 | `restoreStranded`: admin only, once per account. |
| `contracts/staking/test/NOXStakingLive.fork.t.sol` | 2 | The live staking proxy: implementation, token and pass addresses, roles and solvency. |
| `contracts/zsp/test/ZeroState.t.sol` | 5 | Supply, per-address limit, price, owner functions, the claim switch, and the live contract (one fork test). |

## Coverage

From `make coverage` (`forge coverage --ir-minimum --report summary`),
without a fork.

| Source | Lines | Branches |
|---|---:|---:|
| `contracts/token/src/NOXTokenFinal.sol` | 86.18% | 71.43% |
| `contracts/token/src/NOXTransferAuthorization.sol` | 87.50% | 50.00% |
| `contracts/staking/src/NOXStakingV4.sol` | 73.51% | 35.42% |
| `contracts/staking/src/NOXStakingV4Restore.sol` | 97.78% | 18.18% |
| `contracts/zsp/src/ZeroState.sol` | 77.78% | 0.00% |

## Storage layout

`make layout` runs `tools/layout_check.py`. It reads with `forge inspect`
the storage layout of `NONOS_NOX_MAINNET_V3_1`, which is the layout the
token proxy holds, and of `NONOS_NOX_FINAL`, and requires every variable at
the same slot and offset with the same type, in the same order, with nothing
added to sequential storage. It also recomputes the ERC-7201 slot of the
EIP-3009 nonces from its namespace. It prints
`47 variables, slots 0 to 59: identical`.

## Formal proofs

`make proofs` builds the Lean 4 models of the token's tax, fee split, role
and same-block rules and checks that each listed theorem depends only on
Lean's standard axioms. See [`formal/README.md`](../formal/README.md).

## Static analysis

`make analyze` runs Slither and Aderyn and fails when a finding is missing
from, or no longer matches, the triaged lists in `docs/`. The findings and
their assessment are in [`AUDITS.md`](AUDITS.md).

## Formatting

`forge fmt` skips `NOXTokenFinal.sol` and `NOXTransferAuthorization.sol`
(`[fmt]` in `foundry.toml`). Their source text is hashed into the compiler
metadata, so reformatting them would change the bytecode. No source under
`contracts/*/src` is edited, since each must keep rebuilding to the deployed
code.
