// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {NONOS_NOX_MAINNET_V3} from "../src/NOXTokenV3.sol";
import {NONOS_NOX_MAINNET_V3_1} from "../src/NOXTokenV3_1.sol";
import {NONOS_NOX_MAINNET_V3_2} from "../src/recovery/NOXTokenV3_2.sol";
import {MockFactory, MockPair, MockRouter} from "./UniMocks.sol";

/// @title The token's V3_1 and V3_2 behind a proxy, with the live fee settings.
/// @notice Unit and fuzz tests without a fork: a mock Uniswap V2 pair, factory
///         and router stand in for the real ones. This contract holds every
///         role, as the Safe does on mainnet.
contract NOXTokenV3_1Test is Test {
    NONOS_NOX_MAINNET_V3_1 internal nox;
    MockPair internal pair;
    MockRouter internal router;
    address internal weth = makeAddr("weth");
    address internal main = makeAddr("main");
    address internal dev = makeAddr("dev");
    address internal user = makeAddr("user");
    address internal other = makeAddr("other");

    function setUp() public {
        MockFactory factory = new MockFactory();
        pair = new MockPair();
        router = new MockRouter{value: 10 ether}(weth, address(factory));
        address[9] memory w = [
            main,
            dev,
            makeAddr("st"),
            makeAddr("dao"),
            makeAddr("liq"),
            makeAddr("cex"),
            makeAddr("con"),
            makeAddr("nft"),
            makeAddr("mkt")
        ];
        bytes memory init =
            abi.encodeCall(NONOS_NOX_MAINNET_V3.initialize, (w[0], w[1], w[2], w[3], w[4], w[5], w[6], w[7], w[8]));
        nox = NONOS_NOX_MAINNET_V3_1(payable(address(new ERC1967Proxy(address(new NONOS_NOX_MAINNET_V3_1()), init))));
        factory.setPair(address(nox), weth, address(pair));
        pair.setToken0(address(nox));
        pair.setReserves(1e24, 10 ether);
        nox.initializeV2(address(router), 50_000e18, 300);
        nox.reinitV21(500_000e18, dev);
        nox.setFees(0, 300, 0, 1000, 9000, 0, 0);
        nox.setFeeEthMode(true);
        vm.startPrank(main);
        nox.transfer(address(pair), 1_000_000e18);
        nox.transfer(user, 1_000_000e18);
        vm.stopPrank();
    }

    /// @notice A transfer out of the pair (a buy) is untaxed.
    function testFuzz_buy_is_untaxed(uint256 amount) public {
        amount = bound(amount, 1, 1_000_000e18);
        vm.prank(address(pair));
        nox.transfer(other, amount);
        assertEq(nox.balanceOf(other), amount);
    }

    /// @notice A sell pays exactly 3%: a tenth of the fee burned, the rest held by the token.
    function testFuzz_sell_fee_is_exact(uint256 amount) public {
        amount = bound(amount, 34, 1_000_000e18);
        uint256 fee = amount * 300 / 10_000;
        uint256 burn = fee * 1000 / 10_000;
        uint256 supply = nox.totalSupply();
        uint256 pairBefore = nox.balanceOf(address(pair));
        vm.prank(user);
        nox.transfer(address(pair), amount);
        assertEq(nox.balanceOf(address(pair)) - pairBefore, amount - fee);
        assertEq(supply - nox.totalSupply(), burn);
        assertEq(nox.balanceOf(address(nox)), fee - burn);
    }

    /// @notice A transfer between wallets moves exactly the amount asked.
    function testFuzz_wallet_transfer_is_exact(uint256 amount) public {
        amount = bound(amount, 1, 1_000_000e18);
        vm.prank(user);
        nox.transfer(other, amount);
        assertEq(nox.balanceOf(other), amount);
    }

    /// @notice Once the held fee passes the threshold, a sell sells it for ETH to the dev wallet.
    function test_fee_sale_pays_the_dev_wallet() public {
        vm.prank(main);
        nox.transfer(address(nox), 60_000e18);
        router.setEthToReturn(1 ether);
        vm.prank(user);
        nox.transfer(address(pair), 1000e18);
        assertEq(dev.balance, 1 ether);
    }

    /// @notice A blacklisted holder can neither send nor receive; only a governor sets it.
    function test_blacklist() public {
        vm.prank(user);
        vm.expectRevert();
        nox.setBlacklist(other, true);
        nox.setBlacklist(user, true);
        vm.prank(user);
        vm.expectRevert(bytes("g"));
        nox.transfer(other, 1);
    }

    /// @notice V3_1 refuses a transfer of zero between non-exempt accounts, which
    ///         ERC-20 says must succeed; the final implementation accepts it.
    function test_zero_transfer_reverts_in_v3_1() public {
        vm.prank(user);
        vm.expectRevert(bytes("8"));
        nox.transfer(other, 0);
    }

    /// @notice V3_2 seizes a blacklisted balance to the DAO wallet and refuses anyone else.
    function test_v3_2_seizes_only_blacklisted_to_the_dao() public {
        nox.upgradeToAndCall(address(new NONOS_NOX_MAINNET_V3_2()), "");
        NONOS_NOX_MAINNET_V3_2 v32 = NONOS_NOX_MAINNET_V3_2(payable(address(nox)));
        address dao = v32.SEIZE_DESTINATION();
        vm.expectRevert(bytes("not blacklisted"));
        v32.seizeBlacklisted(user);
        v32.setBlacklist(user, true);
        uint256 held = nox.balanceOf(user);
        uint256 supply = nox.totalSupply();
        assertEq(v32.seizeBlacklisted(user), held);
        assertEq(nox.balanceOf(dao), held);
        assertEq(nox.totalSupply(), supply);
    }

    /// @notice Only the upgrader can upgrade.
    function test_only_the_upgrader_upgrades() public {
        address impl = address(new NONOS_NOX_MAINNET_V3_2());
        vm.prank(user);
        vm.expectRevert();
        nox.upgradeToAndCall(impl, "");
    }
}
