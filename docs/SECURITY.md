# Security

## Reporting a vulnerability

Please report vulnerabilities privately through GitHub's security
advisories: open the **Security** tab of this repository and choose
**Report a vulnerability**. Do not open a public issue or pull request.

A useful report names the contract and function, describes the conditions,
and includes a fork test or a sequence of transactions that reproduces the
issue.

## Scope

In scope are the contracts in this repository at the addresses listed in
[`DEPLOYMENTS.md`](DEPLOYMENTS.md), and `tools/reproduce.py`.

Out of scope are contracts whose source has been removed from this
repository (also listed in `DEPLOYMENTS.md`), third-party contracts such as
Uniswap, Safe and the published OpenZeppelin libraries, and the website.

## Trust assumptions

The following permissions are part of the design.

The $NOX multisig can lower the buy and sell tax and cannot raise it. When
both rates reach zero the permission ends. The token cannot be upgraded, no
role can be granted, and no address can be frozen or restricted. Fee
proceeds in ETH are sent to the multisig.

The staking multisig can upgrade the staking implementation, which means it
can change any staking rule. It can also pause staking, change the
early-unlock penalty, and withdraw NOX held above the staked total plus the
protected reward reserve, as well as any other token held by the contract.

The ZeroState Pass owner can change the metadata URI, switch the contract's
reward claim on or off (it is off), and withdraw tokens held by the
contract. The supply is fixed at 374 passes.

## Known limitations

- The fee sale prices against the pair's current reserves. A trade earlier
  in the same block can move that price.
- Only the recorded pair is taxed and subject to the same-block rule. NOX
  traded through other pools is not taxed.
- The token cannot be paused or upgraded, so a defect cannot be patched.
- No contract in this repository has had a third-party audit.
