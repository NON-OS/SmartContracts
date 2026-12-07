# Operations

## Deployment record

[`deployments/mainnet.json`](../deployments/mainnet.json) has one entry per
deployed contract that this repository rebuilds. All are on Ethereum mainnet
(chain ID 1).

| Field | Content |
|---|---|
| `name`, `address`, `proxy`, `status` | The contract, its address and the proxy that runs it, if any |
| `target` | Source unit and contract name, as at verification |
| `compiler`, `compiler_long`, `settings` | solc release and the standard-JSON settings used at verification |
| `sources` | Source unit names compiled, as at verification |
| `aliases` | Map from those unit names to the files in this repository |
| `creation_tx`, `block`, `deployer` | Creation transaction, its block and sender; `upgrade_tx` for the transaction that installed the token implementation |
| `runtime_length`, `runtime_sha256_masked` | Length and sha256 of the runtime code with immutable values zeroed |
| `runtime_keccak_masked` | keccak-256 of the same bytes (token implementation only; not checked by the tool) |
| `sourcify_match` | Sourcify match ID |

Source unit names are part of the compiler metadata, and the metadata hash
is part of the runtime code. `aliases` lets the files live under
`contracts/*/src/` while compiling under the names used at verification.

## Recorded deployments

| Contract | Address | solc | Creation | Block | Status |
|---|---|---|---|---:|---|
| `NONOS_NOX_FINAL` | [`0x961df76e76c4455fb7580A5E0330F03e4C07d409`](https://etherscan.io/address/0x961df76e76c4455fb7580A5E0330F03e4C07d409) | 0.8.24 | [`0x7c8e77e3...`](https://etherscan.io/tx/0x7c8e77e3faa52680ac4c94d0f4289b7bc584d55521c4a1e32461a4a476fc0d7d) | 26,574,141 | Token implementation since block 26,574,147 ([`0xbf76c90a...`](https://etherscan.io/tx/0xbf76c90ac1b47e4a598c7fe520a5a9c81f1aa8c38eaa2ed04f751b73a199142b)) |
| `NONOS_NOX_MAINNET_V3_2` | [`0x893db5816d98632728C1432083514AE58A0e83bf`](https://etherscan.io/address/0x893db5816d98632728C1432083514AE58A0e83bf) | 0.8.24 | [`0x265a7ae3...`](https://etherscan.io/tx/0x265a7ae3d82c26992a6d84458debdb5dcb072d33b6b0e87a9b080099ceb0495d) | 26,372,740 | Earlier token implementation |
| `NONOS_NOX_MAINNET_V3_1` | [`0x9bf9d1DC66C7c571b59F5A9195F46D2d19CDFb3c`](https://etherscan.io/address/0x9bf9d1DC66C7c571b59F5A9195F46D2d19CDFb3c) | 0.8.24 | [`0x675db0e4...`](https://etherscan.io/tx/0x675db0e4dc48c26a0b7733a4e29a907085efbfa56ebff4d5c2f66750a85097ff) | 25,960,123 | Earlier token implementation |
| `NOXStakingV4Restore` | [`0x33a701dD66C145772Bf648d3E774E926010e48BB`](https://etherscan.io/address/0x33a701dD66C145772Bf648d3E774E926010e48BB) | 0.8.24 | [`0x56e8ab0d...`](https://etherscan.io/tx/0x56e8ab0de059226adb891718cd7051071c2e6c281a83ab0af1dab56f8db62680) | 25,232,223 | Staking implementation |
| `ZeroState` | [`0x7b575DD8e8b111c52Ab1e872924d4Efd4DF403df`](https://etherscan.io/address/0x7b575DD8e8b111c52Ab1e872924d4Efd4DF403df) | 0.8.20 | [`0x6ac17b41...`](https://etherscan.io/tx/0x6ac17b4104abd050a95f72ac02f03af0be296015fcb375746c5fa2e875a780db) | 22,726,209 | ZeroState Pass, no proxy |

## How the rebuild works

`make verify` runs `tools/reproduce.py`. For each entry it:

1. downloads the solc release for the platform (Linux or macOS) from binaries.soliditylang.org into `~/.cache/nox-solc`, and refuses to run it unless its sha256 matches the value pinned in the script;
2. builds a standard-JSON input from `sources`, reading each file through `aliases` from this repository or `node_modules`, with the recorded `settings`;
3. zeroes the immutable values at the offsets solc reports in `immutableReferences`;
4. compares the length with `runtime_length` and the sha256 with `runtime_sha256_masked`.

`make verify-chain RPC=<url>` also fetches the code at each address with
`eth_getCode`, masks it the same way and compares it byte for byte. The
script prints one line per entry and exits non-zero on any mismatch. CI runs
`make verify` on pushes to `main` and on pull requests.

OpenZeppelin is pinned in `package.json`: `@openzeppelin/contracts` and
`@openzeppelin/contracts-upgradeable` 5.0.0, and `@openzeppelin/contracts-v4`
(OpenZeppelin 4.9.0) for the ZeroState Pass.

## Reading the live configuration

```sh
RPC=<mainnet-url>
NOX=0x0a26c80Be4E060e688d7C23aDdB92cBb5D2C9eCA
STAKING=0xa94d6009790Ba13597A1E1b7cF4e1531eA513613
ZSP=0x7b575DD8e8b111c52Ab1e872924d4Efd4DF403df
SAFE=0x3a52ea60F61036Afbbec25F46a64485Ac4477Ccc

cast implementation $NOX --rpc-url $RPC        # 0x961df76e...d409
cast admin $NOX --rpc-url $RPC                 # zero: UUPS, no admin slot
cast implementation $STAKING --rpc-url $RPC    # 0x33a701dD...48BB
cast call $NOX "hasRole(bytes32,address)(bool)" $(cast keccak TAX_ROLE) $SAFE --rpc-url $RPC
cast call $STAKING "hasRole(bytes32,address)(bool)" $(cast keccak ADMIN_ROLE) $SAFE --rpc-url $RPC
cast call $STAKING "hasRole(bytes32,address)(bool)" $(cast keccak UPGRADER_ROLE) $SAFE --rpc-url $RPC
cast call $STAKING "hasRole(bytes32,address)(bool)" $(cast to-bytes32 0x) $SAFE --rpc-url $RPC
cast call $ZSP "owner()(address)" --rpc-url $RPC
cast call $SAFE "getThreshold()(uint256)" --rpc-url $RPC   # 3
cast call $SAFE "getOwners()(address[])" --rpc-url $RPC    # 5 owners
cast call $SAFE "VERSION()(string)" --rpc-url $RPC         # 1.4.1
```

The fork tests check the same values against a fork of mainnet
([`VERIFICATION.md`](VERIFICATION.md)). On the token, the fork test
`test_no_old_role_has_a_holder` checks the two accounts it lists as the
recipients of every `RoleGranted` event on the proxy, the deployer and the
multisig: only the multisig holds a role, and that role is `TAX_ROLE`.

## Other deployed contracts

These contracts are deployed but their source is not in this repository. It
is in the history at commit
[`0b138c8`](https://github.com/NON-OS/SmartContracts/tree/0b138c8cc096120c2a0a929aa801349b4dc5d151),
under the path given. Their match with that source and their admin keys
have not been checked here.

| Contract | Address | Source at `0b138c8` |
|---|---|---|
| NOX token V2.1 implementation | `0xBf0415ebFC762B4166e198736a15Ff0B53744e43` | `contracts/token/NOXTokenV2_1.sol` |
| NOX staking V4 implementation | `0x415790B1f0aecd18B24D53BEaa25597573375B63` | `contracts/staking/NOXStakingV4.sol` |
| NOX staking V3 implementation | `0xcD499Fa840F3475fdc8a9B150405b9811AE54410` | `contracts/staking/NOXStakingV3.sol` |
| NOXNamespaceRegistry | `0xD554ae30A0D20CB988c40d6C3b3d907740B9FD5C` | `contracts/registry/NOXNamespaceRegistry.sol` |
| NOXAccessRegistry | `0x31140F839E2BB03C903ca894A87DF40c7333d38b` | `contracts/registry/NOXAccessRegistry.sol` |
| NOX Bridge (proxy) | `0x70Fb00075879E7D9d87EA5536c6c374cc2d14435` | `contracts/bridge/` |
| CapsuleRegistry (proxy) | `0xcabb848fac25af95068d64eb5501e689c88172a3` | `contracts/marketplace/` |
| AppTokenFactory (proxy) | `0xa248f486fd838b315883026197cda96387f9e7dc` | `contracts/marketplace/` |
| AppBondingToken (clone target) | `0x06b6bb8f225e9c1c278f8a2b47fe768af9a7a4f8` | `contracts/marketplace/` |
| FeeRouter (proxy) | `0x0d0dd1d8d2940ed4c1cf05635722528def612559` | `contracts/marketplace/` |
| EntitlementRegistry (proxy) | `0xb821d04f1fd49851e3adc89505e10241f8a01a4c` | `contracts/marketplace/` |
| ReceiptSettlement (proxy) | `0x1b522b9d62986f4ad0e7e881bad464b6e7e37317` | `contracts/marketplace/` |
| NOX Rewards | `0xa76cd221a30a100213f51b315cacd69daeab72be` | not in the history |
