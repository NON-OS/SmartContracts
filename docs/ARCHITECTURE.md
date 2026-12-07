# Architecture

The repository holds three contracts. The token and staking contracts sit
behind ERC-1967 UUPS proxies. The token's implementation refuses every
upgrade; the staking implementation can be replaced by the multisig. The
ZeroState Pass is a plain contract without a proxy. Parameter values are in
[`ECONOMICS.md`](ECONOMICS.md) and privileged roles in
[`SECURITY.md`](SECURITY.md).

```mermaid
flowchart TB
  subgraph token["$NOX token"]
    tp["Proxy 0x0a26...9eCA"] --> tf["NONOS_NOX_FINAL 0x961d...d409"]
  end
  subgraph staking["NOX staking"]
    sp["Proxy 0xa94d...3613"] --> s4r["NOXStakingV4Restore 0x33a7...48BB"]
  end
  zsp["ZeroState Pass 0x7b57...03df"]
  safe["Multisig (Safe)"] -- "lowerTax" --> tp
  safe -- "admin, upgrades" --> sp
  sp -- "reads pass balance" --> zsp
  sp -- "holds staked NOX" --> tp
  tf -- "sells fees for ETH" --> pair["Uniswap V2 NOX/WETH"]
  tf -- "fee ETH" --> safe
```

## $NOX token

Source: [`contracts/token/src/NOXTokenFinal.sol`](../contracts/token/src/NOXTokenFinal.sol),
contract `NONOS_NOX_FINAL`, with EIP-3009 support inherited from
[`NOXTransferAuthorization.sol`](../contracts/token/src/NOXTransferAuthorization.sol).
Name NONOS, symbol NOX, 18 decimals. ERC-20 with burn, EIP-2612 permit and
EIP-3009 transfers with authorization.

### Transfers

`_update` applies three rules, in this order, and nothing else can stop or
alter a transfer.

1. Same-block resale. NOX received from a pair is fresh until the end of
   the block. A transfer between accounts passes on fresh NOX first, up to
   the amount sent. A transfer into a pair reverts with `SameBlockResale` if
   it would use fresh NOX. The rule tracks amounts, so NOX held before the
   purchase can still be sold in the same block. `freshBalance(account)`
   returns the fresh amount.
2. Tax. Only a transfer from or to a pair recorded in the token (`isPair`,
   `lpPairs()`) is taxed, unless either side is in `feeExempt`. Of the fee,
   a share `burnShareBps` is burned and the rest is held by the token
   contract. Transfers between wallets are not taxed.
3. Fee sale. On a taxed sale into a pair, if the token contract holds at
   least `autoSwapThreshold`, it sells up to `maxAutoSwapChunk` for ETH on
   the Uniswap V2 router. The minimum output is the pair's quote at current
   reserves less `autoSwapSlippageBps`. The ETH goes to `devWallet`
   (`feeEthDestination()`). A failed swap emits `FeeSaleSkipped` and does
   not revert the sale; a failed ETH payment is credited to `failedEth` and
   can be withdrawn by the recipient with `claimFailedEth`.

The pair, router, exemptions, threshold, chunk size, slippage, burn share
and ETH recipient have no setter.

### Tax role

`lowerTax(buyBps, sellBps)` is the only privileged function. It requires
`TAX_ROLE`. Neither rate may rise and at least one must fall. When both
reach zero, the call sells up to one chunk of the held fee and revokes the
caller's `TAX_ROLE`. From then on, each sale into the pair by an account
outside `feeExempt` sells another chunk while the held balance is at or above
the threshold, and burns a remainder below it. The transfer rate is zero and
has no setter.

`grantRole` and `revokeRole` always revert, and `_authorizeUpgrade` always
reverts, so no role can be added and the implementation cannot change. A
holder can still give up its own role with `renounceRole`. The contract has
no mint, pause, blacklist, trading limit or token rescue function.

`initializeFinal`, a `reinitializer(3)` restricted to `DEFAULT_ADMIN_ROLE`,
ran once in the upgrade transaction: it cleared any pause and emergency stop,
set the transfer rate to zero, granted the caller `TAX_ROLE`, revoked the
caller's other roles and forwarded surplus ETH to the fee recipient. It
cannot run again.

### Signatures

`permit` and the EIP-3009 functions (`transferWithAuthorization`,
`receiveWithAuthorization`, `cancelAuthorization`) accept an ECDSA signature
or, when the holder is a contract, an ERC-1271 approval from it, through
OpenZeppelin's `SignatureChecker`. Each takes the signature as `(v, r, s)` or
as one `bytes` value. EIP-3009 nonces are stored in the ERC-7201 namespace
`nonos.nox.eip3009`.

### Storage

The proxy's storage layout is kept slot for slot. Variables the
implementation no longer uses keep their slot under a name with a leading
underscore. `_boughtBlock` packs `block << 192 | amount`; values written to
that slot before the current implementation read as an earlier block and
restrict nothing. `make layout` checks the layout
([`VERIFICATION.md`](VERIFICATION.md)).

## NOX staking

Source: [`contracts/staking/src/NOXStakingV4.sol`](../contracts/staking/src/NOXStakingV4.sol)
and [`NOXStakingV4Restore.sol`](../contracts/staking/src/NOXStakingV4Restore.sol),
which extends it. Uses AccessControl, Pausable and UUPS from OpenZeppelin.

- An account holds up to `MAX_POSITIONS` active positions. `stake` opens an unlocked position; `stakeLocked` opens one locked for 30, 60, 90, 180 or 365 days.
- Each position has a reward weight: amount times a ZeroState Pass multiplier times a lock multiplier ([`ECONOMICS.md`](ECONOMICS.md)). The pass multiplier uses the staker's pass balance when the weight is computed: on staking, compounding, extending a lock, lock expiry, or a call to `refreshBoost(user)`, which anyone can make.
- Rewards accrue per unit of weight at the emission rate. `claimRewards` pays them from NOX held above the staked total plus `protectedRewardReserve`, partly if that balance is short; `compoundRewards` adds them to a position.
- `unstake` and `unstakePosition` withdraw from unlocked positions. `earlyUnlock` closes a locked position and sends `earlyUnlockPenaltyBps` of it to `0x...dEaD`. `unlockExpired` and `extendLock` manage lock ends.
- `bindZeroStatePass` records a pass the caller owns against a position. The binding feeds `isZeroStatePassValidlyBound`, `namespaceEligibility` and `getStakeReceipt`; it does not change the reward weight. `refreshZeroStatePass` removes a binding whose pass has changed owner.
- Accounts in the older single-stake layout are converted to positions on their first call, or by `adminMigrate`.
- `restoreStranded(user, addToTotals)` copies up to 32 active positions stored under mapping slots 10 and 11 into the mappings the contract reads (slots 12 and 13). It requires `ADMIN_ROLE`, runs once per account and only for an account with no positions. `previewStranded` shows what it would copy.
- Every state-changing user function except `refreshZeroStatePass` is `whenNotPaused`.

## ZeroState Pass

Source: [`contracts/zsp/src/ZeroState.sol`](../contracts/zsp/src/ZeroState.sol),
contract `ZeroState`, name "Zero-State Pass", symbol ZSP. An ERC-721 with
per-token URIs, `Ownable`, compiled against OpenZeppelin 4.9.0.

- `mint` sells passes at `MINT_PRICE`, at most `MAX_PER_WALLET` per address and `MAX_SUPPLY` in total, and forwards the ETH to the immutable `CREATOR_WALLET`. The supply is fully minted ([`ECONOMICS.md`](ECONOMICS.md)); the owner has no mint function.
- `claim` would let a holder draw a fixed amount of an ERC-20 from an immutable vault once per pass. It is switched off (`claimingActive` is false).
- Staking reads `balanceOf` for the reward multiplier and `ownerOf` for bindings.
- Revenue sharing and roles in other NØNOS services are planned for pass holders and are not built.
