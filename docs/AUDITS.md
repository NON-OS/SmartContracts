# Audits and static analysis

## Third-party audits

No contract in this repository has been audited by a third party.

## Triage

Deployed sources cannot change, so analyzer findings are recorded and
assessed here instead of fixed. `tools/slither_check.py` and
`tools/aderyn_check.py` (run by `make analyze`) fail when a finding is
missing from [`slither-triaged.json`](slither-triaged.json) or
[`aderyn-triaged.json`](aderyn-triaged.json), or when a recorded finding
disappears.

| Tool | Version | Scope | Findings |
|---|---|---|---:|
| Slither | 0.11.3 | `contracts/*/src`, excluding dependencies and tests | 248 |
| Aderyn | 0.6.8 (commit `a288420403cb`) | `contracts/token/src`, `contracts/staking/src` and `contracts/zsp/src`, each run separately | 185 |

`make analyze` prints the totals. The counts per check below come from the
triaged lists:

```sh
jq -r '.[] | "\(.impact) \(.check)"' docs/slither-triaged.json | sort | uniq -c
jq -r 'to_entries[] | "\(.value) \(.key | split(":")[1])"' docs/aderyn-triaged.json | sort | uniq -c
```

`contracts/token/src/NOXTokenV3.sol`, `NOXTokenV3_1.sol` and `recovery/`
are superseded sources: the token proxy does not run their code, and they
are kept to rebuild the earlier implementations recorded in
[`OPERATIONS.md`](OPERATIONS.md). The current implementation imports only
interface declarations from `NOXTokenV3.sol`. The assessments below cover
the live sources.

## Slither

### High

| Check | Findings | Live location | Assessment |
|---|---:|---|---|
| arbitrary-send-erc20 | 1 | `ZeroState.claim` | `from` is the immutable `REWARD_VAULT`, which must approve the transfer. The claim is switched off. |
| arbitrary-send-eth | 2 | none | Superseded sources only. |
| reentrancy-eth | 5 | `NONOS_NOX_FINAL._sellFees` (the other four are in superseded sources) | The router and the ETH recipient are fixed. `_busy` is set before the swap and blocks a nested fee sale. A failed ETH payment is credited to `failedEth`. Covered by `test_fee_sale_pays_the_fee_destination` and the fork test `test_real_buy_and_sell`. |
| unchecked-transfer | 1 | `ZeroState.withdrawStuckTokens` | Owner-only withdrawal to the owner. A token that returns `false` leaves the balance unchanged. |
| uninitialized-state | 11 | `NONOS_NOX_FINAL`: `_isLpPair`, `_lpPairsList`, `uniswapPair`, `uniswapRouter`, `devWallet`, `autoSwapThreshold`, `autoSwapSlippageBps`, `maxAutoSwapChunk`, `feeExempt`; `NOXStakingV4`: `_v2Stakes`, `_v2Locks` | Written by earlier implementations behind the same proxy and kept at the same slots. The fork tests read the token values and trade through them; the staking mappings are read once when an account is converted to positions. |

### Medium

| Check | Findings | Assessment |
|---|---:|---|
| divide-before-multiply | 7 | The fee split and the fee-sale minimum in the token, and the partial-unstake ratio in staking, round down by less than one base unit per step. `NoxFinal.Fee.conserved` proves the fee split creates and loses no tokens. |
| incorrect-equality | 13 | Exact boost tiers, zero-amount early returns and the comparison of a stored block number with `block.number`. None compares an attacker-controlled balance with an exact value. |
| reentrancy-no-eth | 1 | `NOXStakingV4._createPosition` transfers NOX, which has no transfer hooks, inside `nonReentrant` functions. |
| uninitialized-local | 4 | Accumulators that rely on zero initialization. |
| unused-return | 5 | In the live sources, the timestamp returned by `getReserves`. |

### Low, informational and optimization

| Check | Findings | Assessment |
|---|---:|---|
| timestamp | 26 | Staking periods are measured in days. The token compares timestamps only for signature deadlines, as EIP-2612 and EIP-3009 specify. |
| calls-loop, missing-zero-check | 12 | Superseded sources only. |
| reentrancy-benign, reentrancy-events | 16 | State or events written after a call to NOX, the fixed router, an ETH recipient, or the token chosen in the admin-only `emergencyWithdraw`. `claimFailedEth` zeroes the amount owed before sending it; see also reentrancy-eth. |
| assembly, costly-loop, low-level-calls, naming-convention, unused-state | 107 | Style and gas notes. In the live token they cover the ERC-7201 slot accessor, ETH transfers with `call`, and variables kept for storage compatibility. |
| constable-states | 37 | Declaring these constant would shift every later storage slot. |

## Aderyn

### High

| Detector | Live location | Assessment |
|---|---|---|
| eth-send-unchecked-address | `NOXStakingV4.sol` lines 736, 742, 786, 825, 847, 877 | NOX transfers to or from `msg.sender` inside `nonReentrant` functions; no ETH is sent. |
| eth-send-unchecked-address | `NOXTokenFinal.sol` lines 163, 229 | `initializeFinal` forwards surplus ETH to the fixed fee recipient and cannot run again. `claimFailedEth` pays `msg.sender` only the amount it is owed, after zeroing it. |
| reentrancy-state-change | `NOXStakingV4.sol` line 1124 | `bindZeroStatePass` reads `ownerOf` from the ZeroState Pass before writing, inside `nonReentrant`. |
| abi-encode-packed-hash-collision | `ZeroState.sol` line 48 | The packed bytes form a token URI and are not hashed. |

The other three high findings are in superseded sources.

### Low

The 172 low findings cover the privileged roles described in
[`SECURITY.md`](SECURITY.md) (centralization-risk), storage variables kept
for layout compatibility, unchecked boolean returns from internal role
functions, literal and pragma style, unused declarations, loops and empty
blocks, swap deadlines of `block.timestamp`, the ERC-20 calls in
`ZeroState.claim` and `ZeroState.withdrawStuckTokens` (see the Slither high
findings), and ZeroState Pass owner functions that emit no event.
