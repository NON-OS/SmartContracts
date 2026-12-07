# Economics

Every value below is read from mainnet with `cast call` from Foundry. The
"Read with" column gives the function; the full command is

```sh
cast call <contract> "<function>" --rpc-url <mainnet-url>
```

with `NOX=0x0a26c80Be4E060e688d7C23aDdB92cBb5D2C9eCA`,
`STAKING=0xa94d6009790Ba13597A1E1b7cF4e1531eA513613` and
`ZSP=0x7b575DD8e8b111c52Ab1e872924d4Efd4DF403df`. Amounts are in NOX with 18
decimals; rates are in basis points of 10,000.

## $NOX tax and burn

| Parameter | Value | Read with (`$NOX`) |
|---|---|---|
| Buy, sell and transfer rate | 0, 300 and 0 bps | `fees()(uint16,uint16,uint16,uint16,uint16,uint16,uint16)`, values 1 to 3 |
| Burned share of each fee | 1,000 bps | `fees()(...)`, value 4 |
| Taxed pairs | `0x07CE5889D2EB681Af3bD61db24Ab2602c502Bd1B` | `lpPairs()(address[])` |

Only trades with a taxed pair pay the tax; the sell rate applies to transfers
into the pair and the buy rate to transfers out of it. A sale of 1,000 NOX
into the pair delivers 970 NOX to the pair, burns 3 NOX and leaves 27 NOX
with the token contract. The buy and sell rates can only decrease
([`ARCHITECTURE.md`](ARCHITECTURE.md#tax-role)); the other values have no
setter. `totalBurned()` returns all NOX burned, including burns by holders.

## Fee sale

| Parameter | Value | Read with (`$NOX`) |
|---|---|---|
| Threshold | 50,000 NOX | `autoSwapThreshold()(uint256)` |
| Largest sale | 500,000 NOX | `maxAutoSwapChunk()(uint256)` |
| Slippage limit against the pair's quote | 300 bps | `autoSwapSlippageBps()(uint16)` |
| ETH recipient | the multisig | `feeEthDestination()(address)` |
| Router | Uniswap V2, `0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D` | `uniswapRouter()(address)` |

The fee held by the token contract is sold on a taxed sale into the pair once
it reaches the threshold, at most one chunk per sale. The ETH is sent to the
recipient in the same transaction.

## Staking rewards

| Parameter | Value | Read with (`$STAKING`) |
|---|---|---|
| Emission, first year after genesis | 28,000,000 NOX | `YEAR1_EMISSION()(uint256)` |
| Emission, second year | 12,000,000 NOX | `YEAR2_EMISSION()(uint256)` |
| Genesis | 1774366046 (2026-03-24 15:27:26 UTC) | `genesisTime()(uint256)` |
| Early-unlock penalty | 500 bps, at most 5,000 | `earlyUnlockPenaltyBps()(uint256)` |
| Protected reward reserve | 0 | `protectedRewardReserve()(uint256)` |
| Active positions per account | 10 | `MAX_POSITIONS()(uint256)` |

Emission stops two years after genesis; `getEmissionRate()(uint256)` returns
the current rate in wei per second. Rewards are shared by reward weight.
They accrue whether or not the contract holds the NOX to pay them: a claim
pays from NOX held above the staked total plus the protected reserve, and
any shortfall stays pending. The early-unlock penalty is sent to
`0x000000000000000000000000000000000000dEaD`.

A position's reward weight is its amount times the pass multiplier times the
lock multiplier, both expressed in basis points of 10,000.

| Lock | Multiplier |
|---|---:|
| None | 1.00x |
| 30 days | 1.20x |
| 60 days | 1.40x |
| 90 days | 1.60x |
| 180 days | 1.80x |
| 365 days | 2.50x |

| ZeroState Passes held | Multiplier |
|---:|---:|
| 0 | 1.00x |
| 1 | 1.25x |
| 2 | 1.50x |
| 3 | 1.75x |
| 4 | 2.00x |
| 5 or more | 2.50x |

Read with `getLockBoostMultiplier(uint256)(uint256)` (lock in seconds) and
`getBoostMultiplier(uint256)(uint256)` (passes held) on `$STAKING`. After a
lock ends, the lock multiplier returns to 1.00x the next time the position
is updated. The pass multiplier is fixed when the weight is computed; a
change in pass balance takes effect at the next update or `refreshBoost`
call.

## ZeroState Pass

| Parameter | Value | Read with (`$ZSP`) |
|---|---|---|
| Supply | 374 | `MAX_SUPPLY()(uint256)` |
| Minted | 374 | `totalMinted()(uint256)` |
| Limit per address | 3 | `MAX_PER_WALLET()(uint256)` |
| Price | 0.125 ETH | `MINT_PRICE()(uint256)` |

Mint proceeds went to the creator wallet
`0xc3235a772926aC06ed9F866e88A36836803483Ac`, which is also the owner.
