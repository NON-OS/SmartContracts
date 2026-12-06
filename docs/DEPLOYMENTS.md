# Deployments

All contracts are on Ethereum mainnet (chain ID 1). Each implementation
listed below can be rebuilt from this repository with `make verify`. The
same data in machine-readable form, including compiler settings and the
expected code hashes, is in
[`deployments/mainnet.json`](../deployments/mainnet.json).

## Proxies

| Proxy | Address | Current implementation |
|---|---|---|
| $NOX token | [`0x0a26c80Be4E060e688d7C23aDdB92cBb5D2C9eCA`](https://etherscan.io/token/0x0a26c80Be4E060e688d7C23aDdB92cBb5D2C9eCA) | Final implementation `0x961df76e…d409`, set at block 26,574,147 in [`0xbf76c90a…`](https://etherscan.io/tx/0xbf76c90ac1b47e4a598c7fe520a5a9c81f1aa8c38eaa2ed04f751b73a199142b). The EIP-1967 admin slot is empty. |
| NOX staking | [`0xa94d6009790Ba13597A1E1b7cF4e1531eA513613`](https://etherscan.io/address/0xa94d6009790Ba13597A1E1b7cF4e1531eA513613) | V4Restore `0x33a701dD…48BB` |

## Implementations and contracts

| Contract | Address | Proxy | Compiler | Creation | Block | Status |
|---|---|---|---|---|---:|---|
| NOX token final implementation | [`0x961df76e76c4455fb7580A5E0330F03e4C07d409`](https://etherscan.io/address/0x961df76e76c4455fb7580A5E0330F03e4C07d409) | $NOX | `0.8.24+commit.e11b9ed9` | [`0x7c8e77e3…`](https://etherscan.io/tx/0x7c8e77e3faa52680ac4c94d0f4289b7bc584d55521c4a1e32461a4a476fc0d7d) | 26,574,141 | Live since block 26,574,147 |
| NOX token V3_2 implementation | [`0x893db5816d98632728C1432083514AE58A0e83bf`](https://etherscan.io/address/0x893db5816d98632728C1432083514AE58A0e83bf) | $NOX | `0.8.24+commit.e11b9ed9` | [`0x265a7ae3…`](https://etherscan.io/tx/0x265a7ae3d82c26992a6d84458debdb5dcb072d33b6b0e87a9b080099ceb0495d) | 26,372,740 | Superseded |
| NOX token V3_1 implementation | [`0x9bf9d1DC66C7c571b59F5A9195F46D2d19CDFb3c`](https://etherscan.io/address/0x9bf9d1DC66C7c571b59F5A9195F46D2d19CDFb3c) | $NOX | `0.8.24+commit.e11b9ed9` | [`0x675db0e4…`](https://etherscan.io/tx/0x675db0e4dc48c26a0b7733a4e29a907085efbfa56ebff4d5c2f66750a85097ff) | 25,960,123 | Superseded |
| NOX staking V4Restore implementation | [`0x33a701dD66C145772Bf648d3E774E926010e48BB`](https://etherscan.io/address/0x33a701dD66C145772Bf648d3E774E926010e48BB) | Staking | `0.8.24+commit.e11b9ed9` | [`0x56e8ab0d…`](https://etherscan.io/tx/0x56e8ab0de059226adb891718cd7051071c2e6c281a83ab0af1dab56f8db62680) | 25,232,223 | Live |
| ZeroState Pass | [`0x7b575DD8e8b111c52Ab1e872924d4Efd4DF403df`](https://etherscan.io/address/0x7b575DD8e8b111c52Ab1e872924d4Efd4DF403df) | None | `0.8.20+commit.a1b79de6` | [`0x6ac17b41…`](https://etherscan.io/tx/0x6ac17b4104abd050a95f72ac02f03af0be296015fcb375746c5fa2e875a780db) | 22,726,209 | Live, not upgradeable |

## Roles

On the token, the multisig
[`0x3a52ea60F61036Afbbec25F46a64485Ac4477Ccc`](https://etherscan.io/address/0x3a52ea60F61036Afbbec25F46a64485Ac4477Ccc)
(Safe 1.4.1, 3 of 5) holds `TAX_ROLE` and no other role. No other account
holds a role.

Role history of the token proxy, from its deployment at block 23,268,100:

| Block | Event |
|---:|---|
| 23,268,100 | Deployer `0xa12eCf0CDfC9D53FFafbdef43696cE615E662B33` granted `DEFAULT_ADMIN_ROLE`, `GOVERNOR_ROLE`, `UPGRADER_ROLE` and `EMERGENCY_ROLE` |
| 25,066,092 to 25,066,096 | The same four roles granted to the multisig |
| 25,066,181 to 25,066,186 | The four roles revoked from the deployer |
| 26,574,147 | Multisig granted `TAX_ROLE`; its four earlier roles revoked |

On staking, the multisig holds every role. The ZeroState Pass is `Ownable`;
its owner is `0xc3235a772926aC06ed9F866e88A36836803483Ac`.

## Earlier contracts

The following contracts are still deployed, but their source was removed
from this repository when it was narrowed to the token, staking and the
ZeroState Pass. The source remains in the history at commit
[`0b138c8`](https://github.com/NON-OS/SmartContracts/tree/0b138c8cc096120c2a0a929aa801349b4dc5d151),
under the path given. Replacement contracts will be added here, with the
same verification, when they are deployed.

| Contract | Address | Source at `0b138c8` |
|---|---|---|
| NOX token V2.1 implementation (superseded) | `0xBf0415ebFC762B4166e198736a15Ff0B53744e43` | `contracts/token/NOXTokenV2_1.sol` |
| NOX staking V4 implementation (superseded by V4Restore) | `0x415790B1f0aecd18B24D53BEaa25597573375B63` | `contracts/staking/NOXStakingV4.sol` |
| NOX staking V3 implementation (superseded) | `0xcD499Fa840F3475fdc8a9B150405b9811AE54410` | `contracts/staking/NOXStakingV3.sol` |
| NOXNamespaceRegistry | `0xD554ae30A0D20CB988c40d6C3b3d907740B9FD5C` | `contracts/registry/NOXNamespaceRegistry.sol` |
| NOXAccessRegistry | `0x31140F839E2BB03C903ca894A87DF40c7333d38b` | `contracts/registry/NOXAccessRegistry.sol` |
| NOX Bridge (proxy) | `0x70Fb00075879E7D9d87EA5536c6c374cc2d14435` | `contracts/bridge/` |
| CapsuleRegistry (proxy) | `0xcabb848fac25af95068d64eb5501e689c88172a3` | `contracts/marketplace/` |
| AppTokenFactory (proxy) | `0xa248f486fd838b315883026197cda96387f9e7dc` | `contracts/marketplace/` |
| AppBondingToken (clone target) | `0x06b6bb8f225e9c1c278f8a2b47fe768af9a7a4f8` | `contracts/marketplace/` |
| FeeRouter (proxy) | `0x0d0dd1d8d2940ed4c1cf05635722528def612559` | `contracts/marketplace/` |
| EntitlementRegistry (proxy) | `0xb821d04f1fd49851e3adc89505e10241f8a01a4c` | `contracts/marketplace/` |
| ReceiptSettlement (proxy) | `0x1b522b9d62986f4ad0e7e881bad464b6e7e37317` | `contracts/marketplace/` |
| NOX Rewards (legacy) | `0xa76cd221a30a100213f51b315cacd69daeab72be` | Not in this repository |

At commit `0b138c8` the marketplace proxies were recorded as administered by
a single key rather than the multisig. Neither that record nor the match
between those contracts and their source has been checked since.
