// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {NOXStakingV4Restore} from "../src/NOXStakingV4Restore.sol";
import {MockNOX, MockZeroStatePass} from "./mocks/StakingMocks.sol";

/// @title V4Restore: positions left at the interim layout's slots 10 and 11
///        are copied into the V4 slots once per account, by an admin only.
contract NOXStakingV4RestoreTest is Test {
    NOXStakingV4Restore internal stk;
    address internal admin = makeAddr("admin");
    address internal user = makeAddr("stranded");

    function setUp() public {
        NOXStakingV4Restore impl = new NOXStakingV4Restore();
        bytes memory init =
            abi.encodeCall(impl.initialize, (address(new MockNOX()), address(new MockZeroStatePass()), admin));
        stk = NOXStakingV4Restore(address(new ERC1967Proxy(address(impl), init)));
    }

    /// @dev Writes `n` positions as the interim implementation left them:
    ///      userInfo at slot 10 (pending, count) and positions at slot 11.
    function _strand(uint256 n, uint256 amount, uint256 pending) internal {
        uint256 info = uint256(keccak256(abi.encode(user, uint256(10))));
        vm.store(address(stk), bytes32(info), bytes32(pending));
        vm.store(address(stk), bytes32(info + 1), bytes32(n));
        uint256 inner = uint256(keccak256(abi.encode(user, uint256(11))));
        for (uint256 i = 0; i < n; i++) {
            uint256 b = uint256(keccak256(abi.encode(i, inner)));
            vm.store(address(stk), bytes32(b), bytes32(amount));
            vm.store(address(stk), bytes32(b + 1), bytes32(amount * 2));
            vm.store(address(stk), bytes32(b + 4), bytes32(uint256(1_800_000_000)));
            vm.store(address(stk), bytes32(b + 6), bytes32(uint256(1)));
        }
    }

    /// @notice The preview reads what a restore would write, and the restore writes it, once.
    function testFuzz_restore_copies_once(uint8 count, uint96 amount) public {
        uint256 n = bound(count, 1, 32);
        uint256 a = bound(amount, 1, 1e27);
        _strand(n, a, 7);
        (uint256 oldCount, uint256 active, uint256 total, uint256 weighted) = stk.previewStranded(user);
        assertEq(oldCount, n);
        assertEq(active, n);
        assertEq(total, n * a);
        assertEq(weighted, n * a * 2);
        uint256 staked = stk.totalStaked();
        vm.prank(admin);
        stk.restoreStranded(user, true);
        assertEq(stk.totalStaked() - staked, n * a);
        (uint256 pending, uint256 positions,) = stk.userInfo(user);
        assertEq(pending, 7);
        assertEq(positions, n);
        (uint256 first,,,,,, bool on) = stk.positions(user, 0);
        assertEq(first, a);
        assertTrue(on);
        vm.prank(admin);
        vm.expectRevert(bytes("already restored"));
        stk.restoreStranded(user, true);
    }

    /// @notice Only ADMIN_ROLE restores, and an account with nothing stranded is refused.
    function test_restore_is_admin_only_and_needs_stranded_positions() public {
        _strand(1, 1e18, 0);
        vm.prank(user);
        vm.expectRevert();
        stk.restoreStranded(user, true);
        vm.prank(admin);
        vm.expectRevert(bytes("no/too many stranded positions"));
        stk.restoreStranded(makeAddr("nobody"), true);
    }
}
