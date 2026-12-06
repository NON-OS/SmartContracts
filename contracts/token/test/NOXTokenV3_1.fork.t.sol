// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";

interface INOX {
    function totalSupply() external view returns (uint256);
    function balanceOf(address) external view returns (uint256);
    function transfer(address, uint256) external returns (bool);
    function approve(address, uint256) external returns (bool);
    function blacklisted(address) external view returns (bool);
    function setBlacklist(address, bool) external;
    function totalBurned() external view returns (uint256);
    function fees() external view returns (uint16, uint16, uint16, uint16, uint16, uint16, uint16);
    function noxVersion() external view returns (string memory);
    function hasRole(bytes32, address) external view returns (bool);
    function feeEthMode() external view returns (bool);
    function feeExempt(address) external view returns (bool);
}

interface IRouter {
    function swapExactTokensForETHSupportingFeeOnTransferTokens(
        uint256 amountIn,
        uint256 amountOutMin,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external;
    function swapExactETHForTokensSupportingFeeOnTransferTokens(
        uint256 amountOutMin,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external payable;
}

/// @title The live $NOX token, V3_2 (V3_1 and a recovery function), on a fork of Ethereum mainnet.
/// @notice Reads the live state and replays real trades on a local fork;
///         nothing is sent to the chain. Skipped unless MAINNET_RPC_URL is set.
contract NOXTokenV3_1ForkTest is Test {
    INOX constant NOX = INOX(0x0a26c80Be4E060e688d7C23aDdB92cBb5D2C9eCA);
    address constant SAFE = 0x3a52ea60F61036Afbbec25F46a64485Ac4477Ccc;
    IRouter constant ROUTER = IRouter(0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D);
    address constant WETH = 0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2;
    address constant PAIR = 0x07CE5889D2EB681Af3bD61db24Ab2602c502Bd1B;

    address internal buyer = makeAddr("buyer");
    address internal other = makeAddr("other");

    function setUp() public {
        string memory rpc = vm.envOr("MAINNET_RPC_URL", string(""));
        if (bytes(rpc).length == 0) {
            vm.skip(true);
            return;
        }
        vm.createSelectFork(rpc);
        vm.deal(buyer, 100 ether);
    }

    function _buy(uint256 eth) internal returns (uint256 got) {
        address[] memory path = new address[](2);
        (path[0], path[1]) = (WETH, address(NOX));
        uint256 before = NOX.balanceOf(buyer);
        vm.prank(buyer);
        ROUTER.swapExactETHForTokensSupportingFeeOnTransferTokens{value: eth}(0, path, buyer, block.timestamp);
        got = NOX.balanceOf(buyer) - before;
    }

    /// @notice The proxy runs V3_2 and the Safe holds every role.
    function test_live_version_and_roles() public view {
        assertEq(NOX.noxVersion(), "NONOS_NOX_MAINNET_V3_2");
        assertTrue(NOX.hasRole(0x00, SAFE));
        assertTrue(NOX.hasRole(keccak256("GOVERNOR_ROLE"), SAFE));
        assertTrue(NOX.hasRole(keccak256("UPGRADER_ROLE"), SAFE));
        assertTrue(NOX.hasRole(keccak256("EMERGENCY_ROLE"), SAFE));
        assertTrue(NOX.feeEthMode());
    }

    /// @notice The live fee settings: buy 0, sell 300 bps, transfer 0, a 10% burn share.
    function test_live_fees() public view {
        (uint16 buyBps, uint16 sellBps, uint16 transferBps, uint16 burnShare,,,) = NOX.fees();
        assertEq(buyBps, 0);
        assertEq(sellBps, 300);
        assertEq(transferBps, 0);
        assertEq(burnShare, 1000);
    }

    /// @notice A buy through the router pays no tax and keeps the supply.
    function test_buy_is_untaxed() public {
        uint256 supply = NOX.totalSupply();
        assertGt(_buy(1 ether), 0);
        assertEq(NOX.totalSupply(), supply);
    }

    /// @notice A sell pays 3%: a tenth of it is burned, the rest held or sold for ETH.
    function test_sell_pays_three_percent_and_burns_a_tenth() public {
        uint256 got = _buy(1 ether);
        vm.roll(block.number + 1);
        uint256 sell = got / 2;
        uint256 burned0 = NOX.totalBurned();
        address[] memory path = new address[](2);
        (path[0], path[1]) = (address(NOX), WETH);
        vm.startPrank(buyer);
        NOX.approve(address(ROUTER), sell);
        ROUTER.swapExactTokensForETHSupportingFeeOnTransferTokens(sell, 0, path, buyer, block.timestamp);
        vm.stopPrank();
        uint256 fee = sell * 300 / 10_000;
        assertEq(NOX.totalBurned() - burned0, fee * 1000 / 10_000);
    }

    /// @notice A transfer between wallets moves exactly the amount asked.
    function testFuzz_wallet_transfer_is_exact(uint256 amount) public {
        uint256 got = _buy(1 ether);
        amount = bound(amount, 1, got);
        uint256 supply = NOX.totalSupply();
        vm.prank(buyer);
        NOX.transfer(other, amount);
        assertEq(NOX.balanceOf(other), amount);
        assertEq(NOX.totalSupply(), supply);
    }

    /// @notice A blacklisted holder can neither send nor receive; only the Safe can set it.
    function test_blacklist_blocks_and_only_the_safe_sets_it() public {
        _buy(1 ether);
        vm.expectRevert();
        vm.prank(other);
        NOX.setBlacklist(buyer, true);
        vm.prank(SAFE);
        NOX.setBlacklist(buyer, true);
        vm.expectRevert(bytes("g"));
        vm.prank(buyer);
        NOX.transfer(other, 1);
    }
}
