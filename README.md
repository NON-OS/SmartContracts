<p align="center">
  <img src=".github/banner.png" alt="NØNOS $NOX" width="100%">
</p>

<p align="center">
  <a href="https://github.com/NON-OS/SmartContracts/actions/workflows/ci.yml"><img src="https://github.com/NON-OS/SmartContracts/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="License: MIT"></a>
  <a href="https://etherscan.io/token/0x0a26c80Be4E060e688d7C23aDdB92cBb5D2C9eCA"><img src="https://img.shields.io/badge/Ethereum-mainnet-627EEA.svg" alt="Ethereum mainnet"></a>
</p>

# NØNOS smart contracts

This repository contains the Solidity source of the NØNOS contracts deployed
on Ethereum mainnet: the $NOX token, NOX staking and the ZeroState Pass.
Each deployed contract can be rebuilt from this repository and compared
byte for byte with the code on chain, and each is verified on Etherscan and
Sourcify.

## Deployments

| Contract | Address | Notes |
|---|---|---|
| $NOX token | [`0x0a26c80Be4E060e688d7C23aDdB92cBb5D2C9eCA`](https://etherscan.io/token/0x0a26c80Be4E060e688d7C23aDdB92cBb5D2C9eCA) | ERC-1967 proxy; final implementation at [`0x961df76e…d409`](https://etherscan.io/address/0x961df76e76c4455fb7580A5E0330F03e4C07d409) |
| NOX staking | [`0xa94d6009790Ba13597A1E1b7cF4e1531eA513613`](https://etherscan.io/address/0xa94d6009790Ba13597A1E1b7cF4e1531eA513613) | ERC-1967 proxy; implementation at [`0x33a701dD…48BB`](https://etherscan.io/address/0x33a701dD66C145772Bf648d3E774E926010e48BB) |
| ZeroState Pass | [`0x7b575DD8e8b111c52Ab1e872924d4Efd4DF403df`](https://etherscan.io/address/0x7b575DD8e8b111c52Ab1e872924d4Efd4DF403df) | ERC-721; 374 passes, all minted |
| Multisig | [`0x3a52ea60F61036Afbbec25F46a64485Ac4477Ccc`](https://etherscan.io/address/0x3a52ea60F61036Afbbec25F46a64485Ac4477Ccc) | Safe 1.4.1, 3 of 5 owners |

Earlier implementations, creation transactions and compiler settings are
listed in [`docs/DEPLOYMENTS.md`](docs/DEPLOYMENTS.md) and
[`deployments/mainnet.json`](deployments/mainnet.json).

## The $NOX token

| Property | Value |
|---|---|
| Name and symbol | NONOS (NOX) |
| Decimals | 18 |
| Buy tax | 0% |
| Sell tax | 3%, on sales into the NOX/WETH Uniswap V2 pair |
| Transfer tax | none |
| Fee handling | 10% of each fee is burned; the rest is sold for ETH and sent to the multisig |
| Standards | ERC-20, EIP-2612, EIP-3009, ERC-1271 |

The token runs its final implementation. It cannot be upgraded, and it has
no blacklist, pause, mint or rescue function. The multisig holds a single
role that allows it to lower the buy and sell tax; it cannot raise either
rate, and the role is removed when both reach zero. Tokens bought from the
pair cannot be sold back into it within the same block.

See [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) for how each contract
works.

## Privileged roles

| Contract | Holder | Permissions |
|---|---|---|
| $NOX | multisig | Lower the buy and sell tax. |
| NOX staking | multisig | Upgrade the implementation, pause, set the early-unlock penalty, genesis time and reward reserve, and withdraw tokens held above the staked total and the reserve. |
| ZeroState Pass | [`0xc3235a77…83Ac`](https://etherscan.io/address/0xc3235a772926aC06ed9F866e88A36836803483Ac) | Set the metadata URI, switch the contract's reward claim on or off (it is off), withdraw tokens sent to the contract. |

## Repository layout

```
contracts/
  token/       $NOX: the final implementation and the versions before it
  staking/     NOX staking
  zsp/         ZeroState Pass
deployments/   addresses, compiler settings and expected code hashes
formal/        Lean 4 proofs of the token's rules
tools/         reproducible builds, storage layout and analysis checks
docs/          architecture, deployments, testing, audits and security
```

## Getting started

You need [Foundry](https://book.getfoundry.sh), Node.js 18 or later and
Python 3.10 or later.

```sh
git clone --recursive https://github.com/NON-OS/SmartContracts.git
cd SmartContracts
npm ci --ignore-scripts
```

| Command | Description |
|---|---|
| `make test` | Unit and fuzz tests. |
| `make test-fork RPC=<url>` | Adds the tests that run against a fork of mainnet. |
| `make verify` | Rebuilds every contract and checks its code hash. |
| `make verify-chain RPC=<url>` | Also compares each build with the code on chain. |
| `make layout` | Checks the token's storage layout against the previous version. |
| `make proofs` | Builds the Lean proofs. |
| `make analyze` | Runs Slither and Aderyn. |

[`docs/TESTING.md`](docs/TESTING.md) describes the test suites and coverage.

## Security

The contracts in this repository have not been audited by a third party.
Static analysis results, the formal proofs and the internal review are
documented in [`docs/AUDITS.md`](docs/AUDITS.md).

Please report vulnerabilities privately. See
[`docs/SECURITY.md`](docs/SECURITY.md).

## License

Released under the [MIT License](LICENSE).
`contracts/staking/src/NOXStakingV4Restore.sol` is licensed under
AGPL-3.0-only, as deployed.
