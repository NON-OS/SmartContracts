// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Test} from "forge-std/Test.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {NONOS_NOX_MAINNET_V3} from "../src/NOXTokenV3.sol";
import {NONOS_NOX_MAINNET_V3_1} from "../src/NOXTokenV3_1.sol";
import {NONOS_NOX_FINAL} from "../src/NOXTokenFinal.sol";
import {NOXTransferAuthorization} from "../src/NOXTransferAuthorization.sol";
import {MockFactory, MockPair, MockRouter} from "./UniMocks.sol";
import {Mock1271} from "./Mock1271.sol";

/// @title The final implementation, reached from V3_1 as the Safe will reach it.
/// @notice A V3_1 proxy with the live fee settings is upgraded with
///         upgradeToAndCall(final, initializeFinal()). This contract stands in
///         for the Safe: it held every role before the upgrade. A mock
///         Uniswap V2 pair and router stand in for the real ones.
contract NOXTokenFinalTest is Test {
    NONOS_NOX_FINAL internal nox;
    MockPair internal pair;
    MockRouter internal router;
    address internal weth = makeAddr("weth");
    address internal main = makeAddr("main");
    address internal dev = makeAddr("dev");
    address internal user = makeAddr("user");
    address internal other = makeAddr("other");
    uint256 internal signerKey = 0xA11CE;
    address internal signer = vm.addr(0xA11CE);

    bytes32 internal constant TAX_ROLE = keccak256("TAX_ROLE");
    bytes32 internal constant GOVERNOR_ROLE = keccak256("GOVERNOR_ROLE");
    bytes32 internal constant UPGRADER_ROLE = keccak256("UPGRADER_ROLE");
    bytes32 internal constant EMERGENCY_ROLE = keccak256("EMERGENCY_ROLE");

    function setUp() public {
        MockFactory factory = new MockFactory();
        pair = new MockPair();
        router = new MockRouter{value: 10 ether}(weth, address(factory));
        bytes memory init = abi.encodeCall(
            NONOS_NOX_MAINNET_V3.initialize,
            (
                main,
                dev,
                makeAddr("st"),
                makeAddr("dao"),
                makeAddr("liq"),
                makeAddr("cex"),
                makeAddr("con"),
                makeAddr("nft"),
                makeAddr("mkt")
            )
        );
        NONOS_NOX_MAINNET_V3_1 v31 =
            NONOS_NOX_MAINNET_V3_1(payable(address(new ERC1967Proxy(address(new NONOS_NOX_MAINNET_V3_1()), init))));
        factory.setPair(address(v31), weth, address(pair));
        pair.setToken0(address(v31));
        pair.setReserves(1e24, 10 ether);
        v31.initializeV2(address(router), 50_000e18, 300);
        v31.reinitV21(500_000e18, dev);
        v31.setFees(0, 300, 0, 1000, 9000, 0, 0);
        v31.setFeeEthMode(true);
        vm.startPrank(main);
        v31.transfer(address(pair), 1_000_000e18);
        v31.transfer(user, 1_000_000e18);
        v31.transfer(signer, 1_000e18);
        vm.stopPrank();
        v31.upgradeToAndCall(address(new NONOS_NOX_FINAL()), abi.encodeCall(NONOS_NOX_FINAL.initializeFinal, ()));
        nox = NONOS_NOX_FINAL(payable(address(v31)));
        vm.roll(block.number + 1);
    }

    function _buy(address to, uint256 amount) internal {
        vm.prank(address(pair));
        nox.transfer(to, amount);
    }

    function _sell(address from, uint256 amount) internal {
        vm.prank(from);
        nox.transfer(address(pair), amount);
    }

    // ---------------------------------------------------------------- migration

    /// @notice After the migration the Safe holds TAX_ROLE and no other role.
    function test_migration_leaves_only_the_tax_role() public view {
        assertEq(nox.noxVersion(), "NONOS_NOX_FINAL");
        assertTrue(nox.hasRole(TAX_ROLE, address(this)));
        assertFalse(nox.hasRole(0x00, address(this)));
        assertFalse(nox.hasRole(GOVERNOR_ROLE, address(this)));
        assertFalse(nox.hasRole(UPGRADER_ROLE, address(this)));
        assertFalse(nox.hasRole(EMERGENCY_ROLE, address(this)));
        (uint16 buyBps, uint16 sellBps, uint16 transferBps, uint16 burnShare,,,) = nox.fees();
        assertEq(buyBps, 0);
        assertEq(sellBps, 300);
        assertEq(transferBps, 0);
        assertEq(burnShare, 1000);
    }

    /// @notice The migration cannot run twice.
    function test_migration_runs_once() public {
        vm.expectRevert();
        nox.initializeFinal();
    }

    /// @notice The bare implementation cannot be initialized by anyone: its
    ///         constructor disables initializers.
    function testFuzz_bare_implementation_cannot_be_initialized(address caller) public {
        NONOS_NOX_FINAL bare = new NONOS_NOX_FINAL();
        vm.prank(caller);
        vm.expectRevert();
        bare.initializeFinal();
    }

    /// @notice Every upgrade is refused, whoever asks.
    function testFuzz_upgrades_are_refused(address caller) public {
        address impl = address(new NONOS_NOX_FINAL());
        vm.prank(caller);
        vm.expectRevert(NONOS_NOX_FINAL.UpgradesEnded.selector);
        nox.upgradeToAndCall(impl, "");
    }

    /// @notice No role is granted or revoked again, whoever asks.
    function testFuzz_roles_are_fixed(address caller, bytes32 role, address account) public {
        vm.startPrank(caller);
        vm.expectRevert(NONOS_NOX_FINAL.RolesFixed.selector);
        nox.grantRole(role, account);
        vm.expectRevert(NONOS_NOX_FINAL.RolesFixed.selector);
        nox.revokeRole(role, account);
        vm.stopPrank();
    }

    /// @notice The admin functions of V3_1 are gone: no blacklist, pause,
    ///         fee setter, exemption, pair or rescue.
    function test_admin_functions_are_gone() public {
        bytes[8] memory calls = [
            abi.encodeWithSignature("setBlacklist(address,bool)", user, true),
            abi.encodeWithSignature("pause()"),
            abi.encodeWithSignature("setFees(uint16,uint16,uint16,uint16,uint16,uint16,uint16)", 0, 0, 0, 0, 0, 0, 0),
            abi.encodeWithSignature("setFeeExempt(address,bool)", user, true),
            abi.encodeWithSignature("setLpPair(address,bool)", user, true),
            abi.encodeWithSignature("setEmergencyStop(bool)", true),
            abi.encodeWithSignature("recoverERC20(address,uint256)", address(nox), 1),
            abi.encodeWithSignature("setFeeEthMode(bool)", false)
        ];
        for (uint256 i = 0; i < calls.length; i++) {
            (bool ok,) = address(nox).call(calls[i]);
            assertFalse(ok);
        }
    }

    // ---------------------------------------------------------------- tax

    /// @notice The tax only goes down: a rise or no change is refused, a fall is kept.
    function testFuzz_tax_only_goes_down(uint16 buyBps, uint16 sellBps) public {
        bool lower = buyBps <= 0 && sellBps <= 300 && !(buyBps == 0 && sellBps == 300);
        if (!lower) {
            vm.expectRevert(NONOS_NOX_FINAL.TaxNotLower.selector);
            nox.lowerTax(buyBps, sellBps);
            return;
        }
        nox.lowerTax(buyBps, sellBps);
        (uint16 b, uint16 s,,,,,) = nox.fees();
        assertEq(b, buyBps);
        assertEq(s, sellBps);
    }

    /// @notice Only the holder of TAX_ROLE lowers the tax.
    function testFuzz_only_the_tax_role_lowers(address caller) public {
        vm.assume(caller != address(this));
        vm.prank(caller);
        vm.expectRevert();
        nox.lowerTax(0, 100);
    }

    /// @notice At zero buy and zero sell the role is gone and nobody can set a tax again.
    function test_tax_at_zero_renounces_the_role() public {
        nox.lowerTax(0, 0);
        assertFalse(nox.hasRole(TAX_ROLE, address(this)));
        vm.expectRevert();
        nox.lowerTax(0, 0);
        uint256 before = nox.balanceOf(address(pair));
        _sell(user, 1000e18);
        assertEq(nox.balanceOf(address(pair)) - before, 1000e18);
    }

    /// @notice A buy is untaxed.
    function testFuzz_buy_is_untaxed(uint256 amount) public {
        amount = bound(amount, 1, 1_000_000e18);
        _buy(other, amount);
        assertEq(nox.balanceOf(other), amount);
    }

    /// @notice A sell pays exactly 3%: a tenth burned, the rest held by the token.
    function testFuzz_sell_fee_is_exact(uint256 amount) public {
        amount = bound(amount, 34, 1_000_000e18);
        uint256 fee = amount * 300 / 10_000;
        uint256 burn = fee * 1000 / 10_000;
        uint256 supply = nox.totalSupply();
        uint256 pairBefore = nox.balanceOf(address(pair));
        _sell(user, amount);
        assertEq(nox.balanceOf(address(pair)) - pairBefore, amount - fee);
        assertEq(supply - nox.totalSupply(), burn);
        assertEq(nox.balanceOf(address(nox)), fee - burn);
    }

    /// @notice A transfer between wallets moves exactly the amount asked, zero included.
    function testFuzz_wallet_transfer_is_exact(uint256 amount) public {
        amount = bound(amount, 0, 1_000_000e18);
        vm.prank(user);
        nox.transfer(other, amount);
        assertEq(nox.balanceOf(other), amount);
    }

    /// @notice Once the held fee passes the threshold, a sell sells it for ETH to the fee destination.
    function test_fee_sale_pays_the_fee_destination() public {
        vm.prank(main);
        nox.transfer(address(nox), 60_000e18);
        router.setEthToReturn(1 ether);
        _sell(user, 1000e18);
        assertEq(dev.balance, 1 ether);
        assertEq(nox.feeEthDestination(), dev);
    }

    /// @notice At 0/0, a held fee under the threshold is burned on the next sell, not stranded.
    function test_remainder_is_burned_at_zero_tax() public {
        _sell(user, 10_000e18);
        uint256 held = nox.balanceOf(address(nox));
        assertGt(held, 0);
        nox.lowerTax(0, 0);
        uint256 supply = nox.totalSupply();
        _sell(user, 1e18);
        assertEq(nox.balanceOf(address(nox)), 0);
        assertEq(supply - nox.totalSupply(), held);
    }

    // ---------------------------------------------------------------- same-block resale

    /// @notice NOX bought in a block cannot be sold into a pair in that block.
    function testFuzz_bought_nox_waits_a_block(uint256 amount) public {
        amount = bound(amount, 1, 100_000e18);
        _buy(other, amount);
        assertEq(nox.freshBalance(other), amount);
        vm.prank(other);
        vm.expectRevert(NONOS_NOX_FINAL.SameBlockResale.selector);
        nox.transfer(address(pair), amount);
        vm.roll(block.number + 1);
        assertEq(nox.freshBalance(other), 0);
        _sell(other, amount);
    }

    /// @notice The rule is by amount: NOX held before the buy sells in the same block.
    function testFuzz_older_balance_still_sells(uint256 held, uint256 bought) public {
        held = bound(held, 1, 100_000e18);
        bought = bound(bought, 1, 100_000e18);
        vm.prank(user);
        nox.transfer(other, held);
        _buy(other, bought);
        _sell(other, held);
        vm.prank(other);
        vm.expectRevert(NONOS_NOX_FINAL.SameBlockResale.selector);
        nox.transfer(address(pair), 1);
    }

    /// @notice Passing bought NOX to a second address does not free it in that block.
    function testFuzz_fresh_nox_follows_a_transfer(uint256 amount) public {
        amount = bound(amount, 1, 100_000e18);
        _buy(other, amount);
        vm.prank(other);
        nox.transfer(signer, amount);
        assertEq(nox.freshBalance(signer), amount);
        assertEq(nox.freshBalance(other), 0);
        uint256 all = nox.balanceOf(signer);
        vm.prank(signer);
        vm.expectRevert(NONOS_NOX_FINAL.SameBlockResale.selector);
        nox.transfer(address(pair), all);
        _sell(signer, all - amount);
    }

    /// @notice The sell fee's burn does not use up the seller's free balance.
    function test_fee_burn_leaves_the_fresh_amount() public {
        _buy(user, 1000e18);
        uint256 free = nox.balanceOf(user) - nox.freshBalance(user);
        _sell(user, free);
        assertEq(nox.freshBalance(user), 1000e18);
    }

    // ---------------------------------------------------------------- signatures

    /// @notice EIP-3009: a signed transfer goes through once; a replay is refused.
    function test_transfer_with_authorization_once() public {
        uint256 before = block.timestamp + 1 hours;
        bytes32 nonce = keccak256("n2");
        bytes32 h = keccak256(
            abi.encode(nox.TRANSFER_WITH_AUTHORIZATION_TYPEHASH(), signer, other, 10e18, uint256(0), before, nonce)
        );
        (uint8 v, bytes32 r, bytes32 s) =
            vm.sign(signerKey, keccak256(abi.encodePacked("\x19\x01", nox.DOMAIN_SEPARATOR(), h)));
        nox.transferWithAuthorization(signer, other, 10e18, 0, before, nonce, v, r, s);
        assertEq(nox.balanceOf(other), 10e18);
        assertTrue(nox.authorizationState(signer, nonce));
        vm.expectRevert(NOXTransferAuthorization.AuthorizationUsedOrCanceled.selector);
        nox.transferWithAuthorization(signer, other, 10e18, 0, before, nonce, v, r, s);
    }

    /// @notice receiveWithAuthorization is refused unless the payee submits it.
    function test_receive_with_authorization_needs_the_payee() public {
        uint256 before = block.timestamp + 1 hours;
        bytes32 nonce = keccak256("n3");
        bytes32 h = keccak256(
            abi.encode(nox.RECEIVE_WITH_AUTHORIZATION_TYPEHASH(), signer, other, 5e18, uint256(0), before, nonce)
        );
        (uint8 v, bytes32 r, bytes32 s) =
            vm.sign(signerKey, keccak256(abi.encodePacked("\x19\x01", nox.DOMAIN_SEPARATOR(), h)));
        vm.expectRevert(NOXTransferAuthorization.CallerMustBePayee.selector);
        nox.receiveWithAuthorization(signer, other, 5e18, 0, before, nonce, v, r, s);
        vm.prank(other);
        nox.receiveWithAuthorization(signer, other, 5e18, 0, before, nonce, v, r, s);
        assertEq(nox.balanceOf(other), 5e18);
    }

    /// @notice A cancelled authorization cannot be used.
    function test_cancelled_authorization_is_refused() public {
        uint256 before = block.timestamp + 1 hours;
        bytes32 nonce = keccak256("n4");
        bytes32 c = keccak256(abi.encode(nox.CANCEL_AUTHORIZATION_TYPEHASH(), signer, nonce));
        (uint8 cv, bytes32 cr, bytes32 cs) =
            vm.sign(signerKey, keccak256(abi.encodePacked("\x19\x01", nox.DOMAIN_SEPARATOR(), c)));
        nox.cancelAuthorization(signer, nonce, cv, cr, cs);
        bytes32 h = keccak256(
            abi.encode(nox.TRANSFER_WITH_AUTHORIZATION_TYPEHASH(), signer, other, 1e18, uint256(0), before, nonce)
        );
        (uint8 v, bytes32 r, bytes32 s) =
            vm.sign(signerKey, keccak256(abi.encodePacked("\x19\x01", nox.DOMAIN_SEPARATOR(), h)));
        vm.expectRevert(NOXTransferAuthorization.AuthorizationUsedOrCanceled.selector);
        nox.transferWithAuthorization(signer, other, 1e18, 0, before, nonce, v, r, s);
    }

    /// @notice A signature by another key is refused.
    function testFuzz_wrong_signer_is_refused(uint256 key) public {
        key = bound(key, 1, 2 ** 128);
        vm.assume(key != signerKey);
        uint256 before = block.timestamp + 1 hours;
        bytes32 h = keccak256(
            abi.encode(nox.TRANSFER_WITH_AUTHORIZATION_TYPEHASH(), signer, other, 1e18, uint256(0), before, bytes32(0))
        );
        (uint8 v, bytes32 r, bytes32 s) =
            vm.sign(key, keccak256(abi.encodePacked("\x19\x01", nox.DOMAIN_SEPARATOR(), h)));
        vm.expectRevert(NOXTransferAuthorization.InvalidSignature.selector);
        nox.transferWithAuthorization(signer, other, 1e18, 0, before, bytes32(0), v, r, s);
    }

    /// @notice ERC-1271: a contract wallet signs a permit and a transfer authorization.
    function test_contract_wallet_signs() public {
        Mock1271 wallet = new Mock1271(signer);
        vm.prank(user);
        nox.transfer(address(wallet), 100e18);
        uint256 deadline = block.timestamp + 1 hours;
        bytes32 p = keccak256(
            abi.encode(
                keccak256("Permit(address owner,address spender,uint256 value,uint256 nonce,uint256 deadline)"),
                address(wallet),
                other,
                40e18,
                nox.nonces(address(wallet)),
                deadline
            )
        );
        (uint8 v, bytes32 r, bytes32 s) =
            vm.sign(signerKey, keccak256(abi.encodePacked("\x19\x01", nox.DOMAIN_SEPARATOR(), p)));
        nox.permit(address(wallet), other, 40e18, deadline, abi.encodePacked(r, s, v));
        assertEq(nox.allowance(address(wallet), other), 40e18);

        bytes32 nonce = keccak256("w1");
        bytes32 h = keccak256(
            abi.encode(
                nox.TRANSFER_WITH_AUTHORIZATION_TYPEHASH(), address(wallet), other, 25e18, uint256(0), deadline, nonce
            )
        );
        (v, r, s) = vm.sign(signerKey, keccak256(abi.encodePacked("\x19\x01", nox.DOMAIN_SEPARATOR(), h)));
        nox.transferWithAuthorization(address(wallet), other, 25e18, 0, deadline, nonce, abi.encodePacked(r, s, v));
        assertEq(nox.balanceOf(other), 25e18);
    }

    /// @notice A contract wallet's refusal is final: the token never falls back to ECDSA.
    function test_contract_wallet_refusal_is_final() public {
        Mock1271 wallet = new Mock1271(makeAddr("someone else"));
        uint256 deadline = block.timestamp + 1 hours;
        bytes32 p = keccak256(
            abi.encode(
                keccak256("Permit(address owner,address spender,uint256 value,uint256 nonce,uint256 deadline)"),
                address(wallet),
                other,
                1,
                uint256(0),
                deadline
            )
        );
        (uint8 v, bytes32 r, bytes32 s) =
            vm.sign(signerKey, keccak256(abi.encodePacked("\x19\x01", nox.DOMAIN_SEPARATOR(), p)));
        vm.expectRevert(NOXTransferAuthorization.InvalidSignature.selector);
        nox.permit(address(wallet), other, 1, deadline, v, r, s);
    }
}
