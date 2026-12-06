# Audits and analysis

## Third-party audits

None of the contracts in this repository has been audited by a third party.

## Reproducible builds

`make verify` compiles each contract listed in `deployments/mainnet.json`
with its recorded compiler and settings, and compares the runtime code with
the recorded hash. `make verify-chain` also compares it with the code
deployed at each address. Immutable values are masked, as Sourcify does.
All five contracts match.

The final token implementation's code hash was published in this repository
before the contract was deployed. All five contracts are verified on
Etherscan and are exact matches on Sourcify.

## Final token implementation

In addition to the analyzers below, `NOXTokenFinal.sol` is checked as
follows.

| Check | Location | Result |
|---|---|---|
| Storage layout | `tools/layout_check.py` | All 47 V3_1 variables keep their slot, offset and type. The EIP-3009 nonce mapping is at its ERC-7201 slot. |
| Unit and fuzz tests | `contracts/token/test/NOXTokenFinal.t.sol` | 24 tests, 10,000 runs per fuzz test, starting from a V3_1 proxy upgraded the same way as on mainnet. |
| Fork tests | `contracts/token/test/NOXTokenFinal.fork.t.sol` | 7 tests against mainnet state: roles, upgrades, real Uniswap V2 trades and the same-block rule. |
| Formal proofs | `formal/` | Lean 4 proofs that the tax can only decrease, that the fee split conserves tokens, that no call can add a role or upgrade the contract, and that within a block accounts cannot sell more into a pair than they held at the start of it. |

## Static analysis

Deployed sources cannot change, so findings are recorded and explained here
rather than fixed in place. `tools/slither_check.py` and
`tools/aderyn_check.py` fail CI when a finding is missing from
[`slither-triaged.json`](slither-triaged.json) or
[`aderyn-triaged.json`](aderyn-triaged.json), or when a recorded finding
disappears.

| Tool | Version | Scope | Findings | Unexplained |
|---|---|---|---:|---:|
| Slither | 0.11.3 | `contracts/*/src`, excluding dependencies and tests | 248 | 0 |
| Aderyn | 0.6.8 (commit `a288420403cb`) | `contracts/token/src`, `contracts/staking/src` and `contracts/zsp/src`, each run separately | 185 | 0 |

### Slither: high severity

| Check | Location | Assessment |
|---|---|---|
| arbitrary-send-erc20 | `ZeroState.claim` | `from` is the immutable `REWARD_VAULT`, which must approve the transfer. The claim is switched off on mainnet. |
| arbitrary-send-eth | `NOXTokenV3._swapAndLiquify` | Pays recipients set by the multisig. Not reachable in the deployed configuration (`feeEthMode` is on). |
| arbitrary-send-eth | `NOXTokenV3.rescueETH` | Restricted to `GOVERNOR_ROLE` and excludes ETH owed to failed payouts. Not present in the final implementation. |
| reentrancy-eth | `NOXTokenV3_1._sellFees` (both copies) | The router is the canonical Uniswap V2 router. `_busy` is set before the swap and prevents a nested fee sale. A failed ETH payment is recorded in `failedEth` and not retried in the same call. |
| reentrancy-eth | `NONOS_NOX_FINAL._sellFees` | Same pattern as V3_1, with a fixed router and a fixed ETH recipient. Covered by `test_fee_sale_pays_the_fee_destination` and the fork test `test_real_buy_and_sell`. |
| reentrancy-eth | `NOXTokenV3.initialize` | An `initializer`; it ran at deployment and cannot run again. |
| reentrancy-eth | `NOXTokenV3_2.seizeBlacklisted` | While `_seizing` is set, `_update` writes directly to the ERC-20 balances and makes no external call. |
| unchecked-transfer | `ZeroState.withdrawStuckTokens` | Owner-only withdrawal to the owner. A token that returns `false` leaves the balance unchanged. |
| uninitialized-state | `NONOS_NOX_FINAL` storage (`_isLpPair`, `_lpPairsList`, `uniswapPair`, `uniswapRouter`, `devWallet`, `autoSwapThreshold`, `autoSwapSlippageBps`, `maxAutoSwapChunk`, `feeExempt`) | Set by earlier implementations behind the same proxy and kept at the same slots. The fork tests read these values and trade through them. |
| uninitialized-state | `NOXStakingV4._v2Stakes`, `_v2Locks` | Written by earlier implementations behind the same proxy and read once when migrating an account. |

### Slither: medium severity

| Check | Count | Assessment |
|---|---:|---|
| divide-before-multiply | 7 | The fee split, the swap minimum and the unstake penalty round down by less than one base unit per step. For the final implementation, `NoxFinal.Fee.conserved` proves no tokens are created or lost. |
| incorrect-equality | 13 | Exact boost tiers, zero-amount early returns, an empty-pending check and the same-block comparison of `block.number`. None compares an attacker-controlled balance with an exact value. |
| reentrancy-no-eth | 1 | `NOXStakingV4._createPosition` transfers NOX, which has no transfer hooks, inside `nonReentrant` functions. |
| uninitialized-local | 4 | Accumulators that rely on Solidity's zero initialization. |
| unused-return | 5 | The timestamp returned by `getReserves`, and the amounts returned by `addLiquidityETH` on a path disabled in the deployed configuration. |

### Slither: low, informational and optimization

| Check | Count | Assessment |
|---|---:|---|
| timestamp | 26 | Staking periods are measured in days. The final implementation compares timestamps only for signature deadlines, as EIP-2612 and EIP-3009 specify. |
| calls-loop | 10 | Router calls in the fee sale, once per sale and bounded by the chunk size. |
| reentrancy-benign, reentrancy-events | 16 | State or events written after calls to trusted contracts; see the high-severity entries. |
| missing-zero-check | 2 | V3_1 setters where zero selects the default recipient. |
| costly-loop, assembly, low-level-calls, naming-convention, unused-state | 107 | Style and gas notes on deployed code. In the final implementation these cover the ERC-7201 slot accessor, ETH transfers via `call`, and variables kept for storage compatibility. |
| constable-states | 37 | Making these constant would shift every later storage slot. |

### Aderyn: high severity

| Detector | Location | Assessment |
|---|---|---|
| eth-send-unchecked-address | `NOXTokenV3.sol:393` | Recipients are set by the multisig; see the Slither entries for `_swapAndLiquify` and `rescueETH`. |
| reentrancy-state-change | `NOXTokenV3.sol:282` | `initializeV2` reads the factory before writing. It is restricted to `GOVERNOR_ROLE` and has already run. |
| reused-contract-name | `recovery/NOXTokenV3_1.sol` | Intentional: the copy of V3_1 used to compile V3_2. |
| eth-send-unchecked-address | `NOXStakingV4.sol` lines 736, 742, 786, 825, 847, 877 | These transfer NOX to `msg.sender` inside `nonReentrant` functions; no ETH is sent. |
| reentrancy-state-change | `NOXStakingV4.sol:1124` | `bindZeroStatePass` reads `ownerOf` from the ZeroState Pass before writing, inside `nonReentrant`. |
| eth-send-unchecked-address | `NOXTokenFinal.sol` lines 234, 385 | `claimFailedEth` pays `msg.sender` only the amount it is owed, after zeroing it. `_send` pays the fixed fee recipient and records a failed payment in `failedEth`. |
| abi-encode-packed-hash-collision | `ZeroState.sol:48` | The packed bytes form a token URI and are not hashed. |

The 178 low-severity Aderyn findings cover the centralization described in
[`SECURITY.md`](SECURITY.md), storage variables kept for layout
compatibility, unchecked boolean returns from role functions, literal and
pragma style, unused declarations, swap deadlines of `block.timestamp`, and
return values covered by the Slither entries above. None of them affects a
balance or a permission.
