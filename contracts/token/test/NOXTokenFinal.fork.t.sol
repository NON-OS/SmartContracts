// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {NONOS_NOX_FINAL} from "../src/NOXTokenFinal.sol";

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

/// @title The final implementation on a fork of Ethereum mainnet.
/// @notice Mainnet's $NOX runs the final implementation since block
///         26,574,147. On a fork of an earlier block the Safe, impersonated on
///         the fork only, makes the upgrade first, as it did on mainnet.
///         Balances and supply are read before and after; real Uniswap V2
///         trades follow. Nothing is sent to the chain. Skipped unless
///         MAINNET_RPC_URL is set.
contract NOXTokenFinalForkTest is Test {
    NONOS_NOX_FINAL constant NOX = NONOS_NOX_FINAL(payable(0x0a26c80Be4E060e688d7C23aDdB92cBb5D2C9eCA));
    address constant SAFE = 0x3a52ea60F61036Afbbec25F46a64485Ac4477Ccc;
    address constant DAO = 0x9B90166E484a5C57608D3b2e78B79e10dA92c3b7;
    address constant PAIR = 0x07CE5889D2EB681Af3bD61db24Ab2602c502Bd1B;
    IRouter constant ROUTER = IRouter(0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D);
    address constant WETH = 0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2;

    address internal buyer = makeAddr("buyer");
    address internal second = makeAddr("second");
    uint256 internal supply;
    uint256 internal daoBalance;
    uint256 internal pairBalance;
    uint256 internal burned;

    function setUp() public {
        string memory rpc = vm.envOr("MAINNET_RPC_URL", string(""));
        if (bytes(rpc).length == 0) {
            vm.skip(true);
            return;
        }
        vm.createSelectFork(rpc);
        supply = NOX.totalSupply();
        daoBalance = NOX.balanceOf(DAO);
        pairBalance = NOX.balanceOf(PAIR);
        burned = NOX.totalBurned();
        // Mainnet runs the final implementation since block 26,574,147; on an
        // earlier block the upgrade is made here as the Safe made it.
        if (keccak256(bytes(NOX.noxVersion())) != keccak256("NONOS_NOX_FINAL")) {
            address impl = address(new NONOS_NOX_FINAL());
            vm.prank(SAFE);
            NOX.upgradeToAndCall(impl, abi.encodeCall(NONOS_NOX_FINAL.initializeFinal, ()));
        }
        vm.deal(buyer, 100 ether);
    }

    function _path(bool buy) internal pure returns (address[] memory p) {
        p = new address[](2);
        (p[0], p[1]) = buy ? (WETH, address(NOX)) : (address(NOX), WETH);
    }

    function _buy(uint256 eth) internal returns (uint256 got) {
        uint256 before = NOX.balanceOf(buyer);
        vm.prank(buyer);
        ROUTER.swapExactETHForTokensSupportingFeeOnTransferTokens{value: eth}(0, _path(true), buyer, block.timestamp);
        got = NOX.balanceOf(buyer) - before;
    }

    function _sell(address from, uint256 amount) internal {
        vm.startPrank(from);
        NOX.approve(address(ROUTER), amount);
        ROUTER.swapExactTokensForETHSupportingFeeOnTransferTokens(amount, 0, _path(false), from, block.timestamp);
        vm.stopPrank();
    }

    /// @notice The final implementation, with supply, balances and burned total as read.
    function test_upgrade_keeps_every_balance() public view {
        assertEq(NOX.noxVersion(), "NONOS_NOX_FINAL");
        assertEq(NOX.totalSupply(), supply);
        assertEq(NOX.balanceOf(DAO), daoBalance);
        assertEq(NOX.balanceOf(PAIR), pairBalance);
        assertEq(NOX.totalBurned(), burned);
    }

    /// @notice The Safe keeps only TAX_ROLE; the tax is buy 0, sell 3%.
    function test_the_safe_keeps_only_the_tax_role() public view {
        assertTrue(NOX.hasRole(NOX.TAX_ROLE(), SAFE));
        assertFalse(NOX.hasRole(0x00, SAFE));
        assertFalse(NOX.hasRole(keccak256("GOVERNOR_ROLE"), SAFE));
        assertFalse(NOX.hasRole(keccak256("UPGRADER_ROLE"), SAFE));
        assertFalse(NOX.hasRole(keccak256("EMERGENCY_ROLE"), SAFE));
        (uint16 buyBps, uint16 sellBps, uint16 transferBps,,,,) = NOX.fees();
        assertEq(buyBps, 0);
        assertEq(sellBps, 300);
        assertEq(transferBps, 0);
    }

    /// @notice Every address that ever held a role on the token holds none of
    ///         the old roles after the upgrade. The list is every RoleGranted
    ///         recipient on the proxy since its deployment at block 23,268,100:
    ///         the deployer and the Safe. Only the Safe keeps TAX_ROLE.
    function test_no_old_role_has_a_holder() public view {
        address[2] memory everHeld = [0xa12eCf0CDfC9D53FFafbdef43696cE615E662B33, SAFE];
        bytes32[4] memory oldRoles =
            [bytes32(0x00), keccak256("GOVERNOR_ROLE"), keccak256("UPGRADER_ROLE"), keccak256("EMERGENCY_ROLE")];
        for (uint256 i = 0; i < everHeld.length; i++) {
            for (uint256 j = 0; j < oldRoles.length; j++) {
                assertFalse(NOX.hasRole(oldRoles[j], everHeld[i]));
            }
        }
        assertFalse(NOX.hasRole(NOX.TAX_ROLE(), everHeld[0]));
        assertTrue(NOX.hasRole(NOX.TAX_ROLE(), SAFE));
    }

    /// @notice The Safe cannot upgrade again.
    function test_no_further_upgrade() public {
        address impl = address(new NONOS_NOX_FINAL());
        vm.prank(SAFE);
        vm.expectRevert(NONOS_NOX_FINAL.UpgradesEnded.selector);
        NOX.upgradeToAndCall(impl, "");
    }

    /// @notice A real buy is untaxed; a sell in the next block pays 3%, a tenth burned.
    function test_real_buy_and_sell() public {
        uint256 s0 = NOX.totalSupply();
        uint256 got = _buy(1 ether);
        assertGt(got, 0);
        assertEq(NOX.totalSupply(), s0);
        vm.roll(block.number + 1);
        uint256 b0 = NOX.totalBurned();
        _sell(buyer, got / 2);
        uint256 fee = (got / 2) * 300 / 10_000;
        assertEq(NOX.totalBurned() - b0, fee * 1000 / 10_000);
    }

    /// @notice A same-block sandwich is refused, directly and through a second address.
    function test_same_block_resale_is_refused() public {
        uint256 got = _buy(1 ether);
        vm.startPrank(buyer);
        NOX.approve(address(ROUTER), got);
        vm.expectRevert();
        ROUTER.swapExactTokensForETHSupportingFeeOnTransferTokens(got, 0, _path(false), buyer, block.timestamp);
        NOX.transfer(second, got);
        vm.stopPrank();
        vm.startPrank(second);
        NOX.approve(address(ROUTER), got);
        vm.expectRevert();
        ROUTER.swapExactTokensForETHSupportingFeeOnTransferTokens(got, 0, _path(false), second, block.timestamp);
        vm.stopPrank();
        vm.roll(block.number + 1);
        _sell(second, got);
    }

    /// @notice Lowering to 0/0 leaves the Safe with no role at all.
    function test_tax_to_zero_leaves_no_role() public {
        vm.prank(SAFE);
        NOX.lowerTax(0, 0);
        assertFalse(NOX.hasRole(NOX.TAX_ROLE(), SAFE));
    }
}
