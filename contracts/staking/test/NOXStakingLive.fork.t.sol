// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {NOXStakingV4Restore} from "../src/NOXStakingV4Restore.sol";

interface IERC20View {
    function balanceOf(address) external view returns (uint256);
}

/// @title Live NOX staking on a fork of Ethereum mainnet, read only.
/// @notice Skipped unless MAINNET_RPC_URL is set.
contract NOXStakingLiveForkTest is Test {
    NOXStakingV4Restore internal constant STAKING = NOXStakingV4Restore(0xa94d6009790Ba13597A1E1b7cF4e1531eA513613);
    address internal constant SAFE = 0x3a52ea60F61036Afbbec25F46a64485Ac4477Ccc;
    address internal constant NOX = 0x0a26c80Be4E060e688d7C23aDdB92cBb5D2C9eCA;
    address internal constant ZSP = 0x7b575DD8e8b111c52Ab1e872924d4Efd4DF403df;
    bytes32 internal constant IMPL_SLOT = 0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;

    function setUp() public {
        string memory rpc = vm.envOr("MAINNET_RPC_URL", string(""));
        if (bytes(rpc).length == 0) {
            vm.skip(true);
            return;
        }
        vm.createSelectFork(rpc);
    }

    /// @notice The proxy runs V4Restore, on $NOX and the ZeroState Pass, with every role on the Safe.
    function test_live_wiring_and_roles() public view {
        address impl = address(uint160(uint256(vm.load(address(STAKING), IMPL_SLOT))));
        assertEq(impl, 0x33a701dD66C145772Bf648d3E774E926010e48BB);
        assertEq(STAKING.version(), "4.0.0");
        assertEq(address(STAKING.noxToken()), NOX);
        assertEq(address(STAKING.zeroStatePass()), ZSP);
        assertTrue(STAKING.hasRole(0x00, SAFE));
        assertTrue(STAKING.hasRole(STAKING.ADMIN_ROLE(), SAFE));
        assertTrue(STAKING.hasRole(STAKING.UPGRADER_ROLE(), SAFE));
    }

    /// @notice The contract holds at least what is staked plus the protected reserve.
    function test_live_solvency() public view {
        uint256 held = IERC20View(NOX).balanceOf(address(STAKING));
        assertGe(held, STAKING.totalStaked() + STAKING.protectedRewardReserve());
    }
}
