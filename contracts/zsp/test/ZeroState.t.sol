// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {ZeroState} from "../src/ZeroState.sol";

/// @title The ZeroState Pass: supply, wallet limit, price, admin and claim.
/// @notice A fresh deployment of the verified source; the fork test below
///         reads the live contract.
contract ZeroStateTest is Test {
    ZeroState internal zsp;
    address internal constant CREATOR = 0xc3235a772926aC06ed9F866e88A36836803483Ac;

    function setUp() public {
        zsp = new ZeroState("ipfs://base/");
    }

    function _mint(address who, uint256 n) internal {
        vm.deal(who, 1 ether);
        vm.prank(who);
        zsp.mint{value: 0.125 ether * n}(n);
    }

    /// @notice The creator wallet owns the contract and receives every mint's ETH.
    function test_owner_and_mint_proceeds_go_to_the_creator() public {
        assertEq(zsp.owner(), CREATOR);
        uint256 before = CREATOR.balance;
        _mint(makeAddr("a"), 2);
        assertEq(CREATOR.balance - before, 0.25 ether);
        assertEq(zsp.totalMinted(), 2);
        assertEq(zsp.tokenURI(1), "ipfs://base/1.json");
    }

    /// @notice No wallet mints more than three, and the price is enforced.
    function testFuzz_wallet_limit_and_price(uint8 n) public {
        uint256 q = bound(n, 1, 3);
        address who = makeAddr("w");
        _mint(who, q);
        vm.deal(who, 1 ether);
        vm.prank(who);
        vm.expectRevert(bytes("Wallet limit"));
        zsp.mint{value: 0.125 ether * 3}(3);
        vm.deal(address(this), 1 ether);
        vm.expectRevert(bytes("Insufficient ETH"));
        zsp.mint{value: 0.125 ether - 1}(1);
    }

    /// @notice Supply stops at 374.
    function test_supply_stops_at_374() public {
        for (uint256 i = 0; i < 124; i++) {
            _mint(address(uint160(0x1000 + i)), 3);
        }
        _mint(address(0x2000), 2);
        assertEq(zsp.totalMinted(), 374);
        vm.deal(address(0x3000), 1 ether);
        vm.prank(address(0x3000));
        vm.expectRevert(bytes("Max supply reached"));
        zsp.mint{value: 0.125 ether}(1);
    }

    /// @notice Claiming starts off, and only the owner can switch it or set the URI.
    function test_claim_is_off_and_admin_is_owner_only() public {
        _mint(makeAddr("h"), 1);
        assertFalse(zsp.claimingActive());
        vm.prank(makeAddr("h"));
        vm.expectRevert(bytes("Claiming paused"));
        zsp.claim(1);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        zsp.toggleClaiming(true);
        vm.expectRevert(bytes("Ownable: caller is not the owner"));
        zsp.setBaseURI("x");
        vm.prank(CREATOR);
        zsp.toggleClaiming(true);
        assertTrue(zsp.claimingActive());
    }
}

/// @title The live ZeroState Pass on a fork. Skipped unless MAINNET_RPC_URL is set.
contract ZeroStateForkTest is Test {
    ZeroState internal constant ZSP = ZeroState(0x7b575DD8e8b111c52Ab1e872924d4Efd4DF403df);

    function setUp() public {
        string memory rpc = vm.envOr("MAINNET_RPC_URL", string(""));
        if (bytes(rpc).length == 0) {
            vm.skip(true);
            return;
        }
        vm.createSelectFork(rpc);
    }

    /// @notice Sold out, claiming off, owned by the creator wallet.
    function test_live_state() public view {
        assertEq(ZSP.totalMinted(), 374);
        assertFalse(ZSP.claimingActive());
        assertEq(ZSP.owner(), 0xc3235a772926aC06ed9F866e88A36836803483Ac);
        assertEq(ZSP.symbol(), "ZSP");
    }
}
