# Architecture

The repository holds three independent contracts. The token and staking
contracts sit behind ERC-1967 UUPS proxies, so their addresses stay fixed
while the implementation behind them can change. The token's proxy now points
at a final implementation that refuses every upgrade. The ZeroState Pass is a
plain, non-upgradeable contract.

```mermaid
flowchart TB
  subgraph token["$NOX token"]
    tp["Proxy 0x0a26…9eCA"] --> tf["Final implementation 0x961d…d409"]
  end
  subgraph staking["NOX staking"]
    sp["Proxy 0xa94d…3613"] --> s4r["NOXStakingV4Restore"]
  end
  zsp["ZeroState Pass 0x7b57…03df"]
  safe["Safe, 3 of 5"] -- "lowerTax" --> tp
  safe -- "admin, upgrades" --> sp
  sp -- "reads pass balance" --> zsp
  sp -- "holds staked NOX" --> tp
  tf -- "sells fees for ETH" --> pair["Uniswap V2 NOX/WETH"]
  tf -- "fee ETH" --> safe
```

## $NOX token

### Implementations

| File | Description |
|---|---|
| `NOXTokenV3.sol` | Base contract: ERC-20 with permit and burn, access control, buy, sell and transfer fees with a burn share, exemptions, blacklist, pause and emergency stop. |
| `NOXTokenV3_1.sol` | Adds the fee sale used on mainnet. Once the collected fee passes a threshold, a sell triggers a swap of the fee for ETH on the Uniswap V2 router, with a minimum output derived from the pair's reserves. |
| `recovery/NOXTokenV3_2.sol` | V3_1 with one recovery function. It ran from block 26,573,775 to 26,574,147 and compiles against `recovery/NOXTokenV3_1.sol`, a copy of V3_1 that differs by one `virtual` keyword. |
| `NOXTokenFinal.sol` | The final implementation, live since block 26,574,147. |
| `NOXTransferAuthorization.sol` | EIP-3009 support, inherited by the final implementation. |

### Final implementation

The multisig installed `NOXTokenFinal.sol` with a single call,
`upgradeToAndCall(final, initializeFinal())`. The initializer granted the
multisig `TAX_ROLE` and revoked every role it held before.

Since the upgrade:

- `_authorizeUpgrade` always reverts, so the implementation can never
  change again.
- `grantRole` and `revokeRole` always revert, so no role can be granted.
- The blacklist, pause, emergency stop, trading limits, fee and recipient
  setters, exemption and pair setters, and rescue functions no longer
  exist.
- `lowerTax(buyBps, sellBps)` is the only privileged function. Neither rate
  may increase, at least one must decrease, and when both reach zero the
  caller's `TAX_ROLE` is revoked in the same call.

Fees are taken only on trades with the recorded Uniswap V2 pair. The buy
rate is 0 and the sell rate is 300 basis points. A tenth of each fee is
burned. The remainder accumulates in the contract and, once it exceeds
50,000 NOX, is sold for ETH in chunks of up to 500,000 NOX; the ETH goes to
the multisig. Transfers between wallets are not taxed.

The final implementation adds two features.

Contract wallets can sign. `permit` and the EIP-3009 functions
(`transferWithAuthorization`, `receiveWithAuthorization` and
`cancelAuthorization`) accept either an ECDSA signature or an ERC-1271
approval from the holder, so a Safe, a smart wallet or an EIP-7702 account
can authorize transfers. Each function accepts the signature as `(v, r, s)`
or as a single `bytes` value. EIP-3009 nonces are stored in an ERC-7201
namespace and do not affect the proxy's existing storage.

Same-block resale is blocked. NOX received from the pair in a block cannot
be sent back to the pair in the same block, either by the buyer or by any
address the buyer forwards it to. The rule tracks amounts rather than
accounts, so tokens held before the purchase can still be sold, and the
restriction expires at the next block.

### Storage layout

The final implementation keeps every V3_1 state variable at the same slot,
offset and type. Variables it no longer uses keep their position under a
name prefixed with an underscore. V3's `lastTxBlock` mapping is reused as
`_boughtBlock`, which packs a block number and an amount; any value left by
V3 reads as an earlier block. `tools/layout_check.py` verifies the layout.

### Liquidity pools

Anyone can create a NOX pool on any exchange. Only the pair recorded in the
token (`lpPairs()`) is taxed and subject to the same-block rule; other pools
see NOX as an ordinary ERC-20.

## NOX staking

`NOXStakingV4.sol` manages staking positions with lock periods, reward
accrual, early-unlock penalties and a protected reward reserve.
`NOXStakingV4Restore.sol` adds an admin function that copies positions
written to storage slots 10 and 11 by an interim implementation into the
slots V4 reads. It can run once per account.

## ZeroState Pass

`ZeroState.sol` is an ERC-721 collection of 374 passes, limited to three per
wallet at 0.125 ETH each. All passes are minted. Staking reads the number of
passes a staker holds and raises the reward weight from 1.25x for one pass
to 2.5x for five or more. The contract also contains a reward claim, which
is switched off.
