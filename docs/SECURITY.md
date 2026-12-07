# Security

## Reporting a vulnerability

Report vulnerabilities privately through GitHub's security advisories: on
the Security tab of this repository, choose "Report a vulnerability". Do not
open a public issue or pull request. A useful report names the contract and
function, describes the conditions, and includes a fork test or a sequence of
transactions that reproduces the issue.

## Scope

In scope: the contracts at the addresses in
[`deployments/mainnet.json`](../deployments/mainnet.json), built from the
sources in this repository, and `tools/reproduce.py`. Out of scope: other
NØNOS contracts, third-party contracts such as Uniswap, Safe and the
published OpenZeppelin libraries, and the website.

## Privileged roles

| Contract | Holder | Permissions |
|---|---|---|
| $NOX | multisig `0x3a52ea60F61036Afbbec25F46a64485Ac4477Ccc`, `TAX_ROLE` | Lower the buy and sell tax. The role is revoked when both reach zero. |
| NOX staking | multisig, `DEFAULT_ADMIN_ROLE`, `ADMIN_ROLE`, `UPGRADER_ROLE` | Replace the implementation. Pause and unpause. Set the early-unlock penalty (at most 50%), the genesis time (once) and the protected reward reserve. Migrate or restore an account's positions. Withdraw NOX above the staked total plus the protected reserve, and any other token without limit. Grant and revoke roles. |
| ZeroState Pass | owner `0xc3235a772926aC06ed9F866e88A36836803483Ac` | Set the metadata URI, switch the claim on or off, withdraw ERC-20 tokens held by the contract, transfer ownership. |

[`OPERATIONS.md`](OPERATIONS.md#reading-the-live-configuration) gives the
commands that read these roles on chain.

## Trust assumptions

The token's rules are fixed. No call can upgrade it, grant a role, mint,
pause, or freeze or limit an address; the only change possible is a lower
tax. The fee ETH goes to the multisig.

Staking rules are not fixed. `UPGRADER_ROLE` can install any implementation,
including one that moves staked NOX. With the protected reserve at 0
([`ECONOMICS.md`](ECONOMICS.md#staking-rewards)),
`emergencyWithdraw` can take all NOX held above the staked total, which is the
balance rewards are paid from. Stakers depend on the multisig's owners for
both.

The pass contract cannot change its supply, price or ownership records. If
the owner switches the claim on, holders can draw from the reward vault only
what the vault has approved to the contract.

## Threat model and known limitations

- The fee sale prices against the pair's reserves at the moment of the sale. A trade earlier in the same block can move them, and the slippage limit is measured from the moved price.
- Only the recorded pair is taxed and subject to the same-block rule. NOX traded through any other pool is neither.
- The same-block rule restricts amounts received from the pair in the current block. A buyer can still sell NOX held before the block.
- The pass multiplier in staking is computed from the staker's pass balance when a position's weight is updated. Passes sold afterwards keep counting until the weight is updated again; anyone can force the update with `refreshBoost(user)`.
- Staking rewards accrue at a fixed emission rate whether or not the contract holds the NOX to pay them. Claims beyond the available balance stay pending.
- The token cannot be upgraded, so a defect in it cannot be patched.
- No contract in this repository has had a third-party audit ([`AUDITS.md`](AUDITS.md)).
