<p align="center">
  <img src=".github/banner.png" alt="NØNOS $NOX" width="100%">
</p>

<p align="center">
  <a href="https://github.com/NON-OS/SmartContracts/actions/workflows/ci.yml"><img src="https://github.com/NON-OS/SmartContracts/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="License: MIT"></a>
  <a href="https://etherscan.io/token/0x0a26c80Be4E060e688d7C23aDdB92cBb5D2C9eCA"><img src="https://img.shields.io/badge/Ethereum-mainnet-627EEA.svg" alt="Ethereum mainnet"></a>
</p>

# NØNOS smart contracts

This repository holds the Solidity source of the NØNOS contracts on Ethereum
mainnet: the $NOX token, NOX staking and the ZeroState Pass. Every contract
in [`deployments/mainnet.json`](deployments/mainnet.json) rebuilds from this
source to the code deployed at its address, and each is verified on
Etherscan and Sourcify.

## Trust model

- $NOX cannot be upgraded, paused or minted, and no address can be frozen. Its one privileged role, held by the multisig, can only lower the buy and sell tax and is revoked when both reach zero.
- NOX staking is upgradeable. The multisig holds its admin and upgrade roles and can change any staking rule.
- The ZeroState Pass is not upgradeable. Its owner can set the metadata URI, switch the pass reward claim on or off, and withdraw ERC-20 tokens held by the contract.

## Addresses

| Contract | Address |
|---|---|
| $NOX token (ERC-1967 proxy) | [`0x0a26c80Be4E060e688d7C23aDdB92cBb5D2C9eCA`](https://etherscan.io/token/0x0a26c80Be4E060e688d7C23aDdB92cBb5D2C9eCA) |
| $NOX implementation, since block 26,574,147 | [`0x961df76e76c4455fb7580A5E0330F03e4C07d409`](https://etherscan.io/address/0x961df76e76c4455fb7580A5E0330F03e4C07d409) |
| NOX staking (ERC-1967 proxy) | [`0xa94d6009790Ba13597A1E1b7cF4e1531eA513613`](https://etherscan.io/address/0xa94d6009790Ba13597A1E1b7cF4e1531eA513613) |
| NOX staking implementation (`NOXStakingV4Restore`) | [`0x33a701dD66C145772Bf648d3E774E926010e48BB`](https://etherscan.io/address/0x33a701dD66C145772Bf648d3E774E926010e48BB) |
| ZeroState Pass (ERC-721) | [`0x7b575DD8e8b111c52Ab1e872924d4Efd4DF403df`](https://etherscan.io/address/0x7b575DD8e8b111c52Ab1e872924d4Efd4DF403df) |
| Multisig (Safe) | [`0x3a52ea60F61036Afbbec25F46a64485Ac4477Ccc`](https://etherscan.io/address/0x3a52ea60F61036Afbbec25F46a64485Ac4477Ccc) |
| ZeroState Pass owner | [`0xc3235a772926aC06ed9F866e88A36836803483Ac`](https://etherscan.io/address/0xc3235a772926aC06ed9F866e88A36836803483Ac) |
| Taxed pair (Uniswap V2 NOX/WETH) | [`0x07CE5889D2EB681Af3bD61db24Ab2602c502Bd1B`](https://etherscan.io/address/0x07CE5889D2EB681Af3bD61db24Ab2602c502Bd1B) |

[`docs/OPERATIONS.md`](docs/OPERATIONS.md) lists every recorded deployment
with its creation transaction, and the commands that read the live roles and
settings.

## Verifying the deployed code

`make verify` needs Python 3 and npm; Foundry is not required.

```sh
git clone --recursive https://github.com/NON-OS/SmartContracts.git
cd SmartContracts
make verify                          # rebuild and compare with the recorded hashes
make verify-chain RPC=<mainnet-url>  # also compare with the code at each address
```

`make verify` installs the pinned OpenZeppelin packages, downloads the
recorded solc release from binaries.soliditylang.org, checks its sha256, and
compiles each entry of `deployments/mainnet.json` with its recorded settings.
Immutable values are masked at the positions the compiler reports, as
Sourcify does. Any other difference fails the check.

## Documentation

| Document | Content |
|---|---|
| [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) | What each contract does |
| [`docs/ECONOMICS.md`](docs/ECONOMICS.md) | Tax, burn, fee sale, staking rewards and boosts |
| [`docs/SECURITY.md`](docs/SECURITY.md) | Reporting, privileged roles, threat model |
| [`docs/OPERATIONS.md`](docs/OPERATIONS.md) | Deployment record and how the rebuild works |
| [`docs/VERIFICATION.md`](docs/VERIFICATION.md) | Tests, fuzzing, coverage, proofs, analyzers |
| [`docs/AUDITS.md`](docs/AUDITS.md) | Static analysis findings and their assessment |
| [`formal/README.md`](formal/README.md) | Lean 4 proofs of the token's rules |

Report vulnerabilities privately as described in
[`docs/SECURITY.md`](docs/SECURITY.md).

## License

[MIT](LICENSE). `contracts/staking/src/NOXStakingV4Restore.sol` is licensed
under AGPL-3.0-only, as deployed.
