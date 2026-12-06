// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import {ERC20Upgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC20/ERC20Upgradeable.sol";
import {ERC20BurnableUpgradeable} from
    "@openzeppelin/contracts-upgradeable/token/ERC20/extensions/ERC20BurnableUpgradeable.sol";
import {ERC20PermitUpgradeable} from
    "@openzeppelin/contracts-upgradeable/token/ERC20/extensions/ERC20PermitUpgradeable.sol";
import {ERC20PausableUpgradeable} from
    "@openzeppelin/contracts-upgradeable/token/ERC20/extensions/ERC20PausableUpgradeable.sol";
import {AccessControlUpgradeable} from "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import {IUniswapV2Router02, IUniswapV2Pair, IPriceImpactController} from "./NOXTokenV3.sol";
import {NOXTransferAuthorization} from "./NOXTransferAuthorization.sol";
import {SignatureChecker} from "@openzeppelin/contracts/utils/cryptography/SignatureChecker.sol";

/// @title NOX, final implementation
/// @notice The last implementation behind the NOX proxy. It keeps every
///         balance, the supply, the permit domain and the storage of
///         NONOS_NOX_MAINNET_V3_1 exactly, and removes every power over the
///         token but one:
///         - no upgrade: _authorizeUpgrade always reverts;
///         - no role granted or revoked after the migration;
///         - no blacklist, pause, emergency stop, trading limit or price
///           impact control: no address can be frozen, limited or stopped;
///         - no setter for recipients, exemptions, pairs, swap settings or
///           fees, and no recovery of tokens or ETH;
///         - the one power left, TAX_ROLE, may only lower the buy and sell
///           tax. When both reach zero it is renounced in the same call.
///         Added: ERC-1271 signatures on permit and on EIP-3009 (contract
///         wallets can sign), EIP-3009 transfers with authorization, and the same-block
///         resale rule: NOX bought from a pair in a block cannot be sold into
///         a pair in that block, by the buyer or by anyone it reaches.
///         The fee route is the one live at the upgrade: the tax is taken on
///         buys and sells through the pair, a fixed share is burned, the rest
///         is sold for ETH on the Uniswap V2 router in chunks once it passes a
///         fixed threshold, and the ETH goes to the fixed fee destination.
/// @dev    State variables are declared in V3 then V3_1 order with the same
///         types; names of the ones no longer used are kept with a leading
///         underscore. The storage layout check compares this contract with
///         NONOS_NOX_MAINNET_V3_1 slot for slot.
contract NONOS_NOX_FINAL is
    Initializable,
    UUPSUpgradeable,
    ERC20Upgradeable,
    ERC20BurnableUpgradeable,
    ERC20PermitUpgradeable,
    ERC20PausableUpgradeable,
    AccessControlUpgradeable,
    NOXTransferAuthorization
{
    /// @notice The only role left: it may lower the buy and sell tax.
    bytes32 public constant TAX_ROLE = keccak256("TAX_ROLE");
    bytes32 private constant GOVERNOR_ROLE = keccak256("GOVERNOR_ROLE");
    bytes32 private constant UPGRADER_ROLE = keccak256("UPGRADER_ROLE");
    bytes32 private constant EMERGENCY_ROLE = keccak256("EMERGENCY_ROLE");
    uint16 public constant BPS = 10_000;
    bytes32 private constant PERMIT_TYPEHASH_ =
        keccak256("Permit(address owner,address spender,uint256 value,uint256 nonce,uint256 deadline)");
    address public constant DEAD = 0x000000000000000000000000000000000000dEaD;

    struct FeeConfig {
        uint16 buyBps;
        uint16 sellBps;
        uint16 transferBps;
        uint16 burnShareBps;
        uint16 liquidityShareBps;
        uint16 treasuryShareBps;
        uint16 devShareBps;
    }

    // ---- storage of NONOS_NOX_MAINNET_V3, in order ----
    /// @notice The tax and its split. Only buyBps and sellBps can change, and only down.
    FeeConfig public fees;
    uint16 private _deflationBps;
    uint16 private _alphaBps;
    uint16 private _emaDecayBps;
    uint256 private _vEmaBps;
    /// @notice Tokens burned through transfers to address zero, the tax's burn share included.
    uint256 public totalBurned;
    /// @notice Where the fee ETH goes; fixed.
    address public devWallet;
    address private _stakingVault;
    address private _daoWallet;
    address private _liquidityCollector;
    address private _cexListingsWallet;
    address private _contributorsWallet;
    address private _nftsWallet;
    address private _marketingWallet;
    address private _treasury;
    mapping(address => bool) private _isLpPair;
    address[] private _lpPairsList;
    /// @notice Accounts the tax never applies to; fixed at the upgrade.
    mapping(address => bool) public feeExempt;
    mapping(address => bool) private _limitsExempt;
    mapping(address => bool) private _blacklisted;
    /// @dev The latest block in which NOX this account holds came out of a
    ///      pair. V3 kept a per-account block here for its retired same-block
    ///      guard; any value left from then is a past block and refuses nothing.
    mapping(address => uint256) private _boughtBlock;
    mapping(address => uint64) private _lastSellTime;
    bool private _sameBlockGuardEnabled;
    bool private _txLimitEnabled;
    bool private _walletLimitEnabled;
    uint16 private _maxTxBps;
    uint16 private _maxWalletBps;
    uint64 private _sellCooldown;
    bool private _emergencyStop;
    IPriceImpactController private _priceImpactController;
    /// @notice The Uniswap V2 router the fee is sold through; fixed.
    IUniswapV2Router02 public uniswapRouter;
    /// @notice The NOX/WETH pair whose reserves price the fee sale; fixed.
    address public uniswapPair;
    /// @notice Held fee, in NOX, at which a sell triggers the fee sale; fixed.
    uint256 public autoSwapThreshold;
    /// @notice Slippage allowed on the fee sale against the pair's quote; fixed.
    uint16 public autoSwapSlippageBps;
    bool private _autoSwapEnabled;
    bool private _inSwap;
    bool private _v2Initialized;
    /// @notice Most NOX sold in one fee sale; fixed.
    uint256 public maxAutoSwapChunk;
    address private _ethFallbackRecipient;
    /// @notice ETH a failed push left for an account to pull with claimFailedEth.
    mapping(address => uint256) public failedEth;
    /// @notice The sum of failedEth, which the contract always holds.
    uint256 public totalFailedEth;
    uint256[28] private __noxGapV2;
    bool private _blacklistRenounced;
    // ---- storage of NONOS_NOX_MAINNET_V3_1, in order ----
    bool private _feeEthMode;
    address private _feeEthRecipient;
    bool private _busy;
    uint256[20] private __noxGapV3_1;

    event TaxLowered(uint16 buyBps, uint16 sellBps);
    event TaxRenounced();
    event FeesSold(uint256 tokens, uint256 eth, address indexed to);
    event FeeSaleSkipped(uint256 tokens, uint256 minOut);
    event FailedEthClaimed(address indexed recipient, uint256 amount);
    event Finalized(address indexed taxHolder, uint256 ethForwarded);

    error TaxNotLower();
    error UpgradesEnded();
    error NothingToClaim();
    error EthTransferFailed();
    error SameBlockResale();
    error RolesFixed();

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /// @notice The one-time migration, run by the Safe through upgradeToAndCall.
    ///         It lifts any pause and emergency stop for good, gives the Safe
    ///         TAX_ROLE, takes from it every other role, and forwards the ETH the
    ///         contract holds beyond what failedEth owes to the fee destination.
    /// @dev    msg.sender is the Safe, the only holder of the old roles; the
    ///         admin check keeps anyone else from running it should the
    ///         upgrade ever be sent without this call.
    function initializeFinal() external reinitializer(3) {
        _checkRole(DEFAULT_ADMIN_ROLE);
        if (paused()) _unpause();
        _emergencyStop = false;
        _feeEthMode = true;
        fees.transferBps = 0;
        _grantRole(TAX_ROLE, msg.sender);
        _revokeRole(GOVERNOR_ROLE, msg.sender);
        _revokeRole(UPGRADER_ROLE, msg.sender);
        _revokeRole(EMERGENCY_ROLE, msg.sender);
        _revokeRole(DEFAULT_ADMIN_ROLE, msg.sender);
        uint256 surplus = address(this).balance - totalFailedEth;
        if (surplus != 0) _send(devWallet, surplus);
        emit Finalized(msg.sender, surplus);
    }

    /// @notice Lowers the buy and sell tax. Neither may rise and one must fall.
    ///         At zero buy and zero sell one chunk of the held fee is sold and
    ///         TAX_ROLE is renounced; later sells sell the rest in chunks and
    ///         burn a final remainder under the threshold.
    function lowerTax(uint16 buyBps, uint16 sellBps) external onlyRole(TAX_ROLE) {
        FeeConfig storage f = fees;
        if (buyBps > f.buyBps || sellBps > f.sellBps || (buyBps == f.buyBps && sellBps == f.sellBps)) {
            revert TaxNotLower();
        }
        f.buyBps = buyBps;
        f.sellBps = sellBps;
        emit TaxLowered(buyBps, sellBps);
        if (buyBps == 0 && sellBps == 0) {
            _sellFees(balanceOf(address(this)));
            _revokeRole(TAX_ROLE, msg.sender);
            emit TaxRenounced();
        }
    }

    /// @notice EIP-2612 permit. The signature is checked by ECDSA against
    ///         `owner`, or by `owner`'s own ERC-1271 isValidSignature when
    ///         `owner` is a contract account (a Safe, a smart wallet).
    function permit(address owner, address spender, uint256 value, uint256 deadline, uint8 v, bytes32 r, bytes32 s)
        public
        override
    {
        _permitSigned(owner, spender, value, deadline, abi.encodePacked(r, s, v));
    }

    /// @notice The same permit with the signature as one byte string, the
    ///         form contract wallets produce.
    function permit(address owner, address spender, uint256 value, uint256 deadline, bytes calldata signature)
        external
    {
        _permitSigned(owner, spender, value, deadline, signature);
    }

    function _permitSigned(address owner, address spender, uint256 value, uint256 deadline, bytes memory signature)
        private
    {
        if (block.timestamp > deadline) revert ERC2612ExpiredSignature(deadline);
        bytes32 digest =
            _hashTypedDataV4(keccak256(abi.encode(PERMIT_TYPEHASH_, owner, spender, value, _useNonce(owner), deadline)));
        if (owner == address(0) || !SignatureChecker.isValidSignatureNow(owner, digest, signature)) {
            revert InvalidSignature();
        }
        _approve(owner, spender, value);
    }

    /// @notice Sends the caller the ETH a failed push left for it.
    function claimFailedEth() external {
        uint256 owed = failedEth[msg.sender];
        if (owed == 0) revert NothingToClaim();
        failedEth[msg.sender] = 0;
        totalFailedEth -= owed;
        (bool ok,) = payable(msg.sender).call{value: owed}("");
        if (!ok) revert EthTransferFailed();
        emit FailedEthClaimed(msg.sender, owed);
    }

    /// @notice Where the fee ETH goes.
    function feeEthDestination() public view returns (address) {
        return devWallet;
    }

    /// @notice The NOX `account` holds that came out of a pair in this block,
    ///         directly or passed on: it cannot go into a pair until the next
    ///         block. The rest of the balance moves freely.
    function freshBalance(address account) public view returns (uint256) {
        return _fresh(account);
    }

    /// @notice The last block in which `account` received NOX bought in that block.
    function boughtInBlock(address account) external view returns (uint256) {
        return _boughtBlock[account] >> 192;
    }

    /// @notice Whether `a` is a pair the tax applies to.
    function isPair(address a) public view returns (bool) {
        return _isLpPair[a];
    }

    /// @notice The pairs the tax applies to.
    function lpPairs() external view returns (address[] memory) {
        return _lpPairsList;
    }

    function noxVersion() external pure returns (string memory) {
        return "NONOS_NOX_FINAL";
    }

    /// @dev The same-block resale rule, then the tax on a buy or sell through
    ///      a pair, then the fee sale on a sell. Nothing else can stop or alter
    ///      a transfer.
    function _update(address from, address to, uint256 amount)
        internal
        override(ERC20Upgradeable, ERC20PausableUpgradeable)
    {
        if (to == address(0)) totalBurned += amount;
        if (from != address(0)) {
            bool fromPair = _isLpPair[from];
            bool toPair = to != address(0) && _isLpPair[to];
            if (toPair && !fromPair && from != address(this)) _checkResale(from, amount);
            else if (!fromPair) _passFresh(from, to, amount);
            // Only a buy or a sell is taxed: a transfer between wallets reads no fee state.
            if ((fromPair || toPair) && !feeExempt[from] && !feeExempt[to]) {
                amount = _takeFee(from, to, amount, fromPair);
                if (toPair && !_busy) _feeSale();
            }
            // The contract and pairs are never tagged: their NOX only leaves through the fee sale or a swap.
            if (fromPair && !toPair && to != address(0) && to != address(this)) _setFresh(to, _fresh(to) + amount);
        }
        ERC20Upgradeable._update(from, to, amount);
    }

    /// @dev The same-block resale rule, by amount. NOX received from a pair
    ///      in this block is fresh. A transfer between accounts passes on
    ///      fresh NOX first, up to the amount sent, so a buyer cannot launder
    ///      it through a second address, and NOX sent to someone else never
    ///      reduces what that account may sell. A transfer into a pair may not
    ///      use fresh NOX. Fresh amounts expire at the end of the block. The
    ///      slot packs (block << 192 | amount); V3 left only small values in
    ///      it, which read as an old block.
    function _fresh(address a) private view returns (uint256) {
        uint256 t = _boughtBlock[a];
        return t >> 192 == block.number ? uint256(uint192(t)) : 0;
    }

    function _setFresh(address a, uint256 amount) private {
        _boughtBlock[a] = (block.number << 192) | amount;
    }

    function _checkResale(address from, uint256 amount) private view {
        uint256 f = _fresh(from);
        if (f != 0 && amount > balanceOf(from) - f) revert SameBlockResale();
    }

    function _passFresh(address from, address to, uint256 amount) private {
        uint256 f = _fresh(from);
        if (f == 0) return;
        uint256 moved = amount < f ? amount : f;
        _setFresh(from, f - moved);
        if (to != address(0) && to != address(this)) _setFresh(to, _fresh(to) + moved);
    }

    /// @dev Sells a chunk once the held fee reaches the threshold. Once the
    ///      tax is 0/0 no fee arrives any more: chunks keep selling, and a
    ///      remainder under the threshold is burned instead of stranded.
    function _feeSale() private {
        uint256 held = balanceOf(address(this));
        if (held >= autoSwapThreshold) {
            _sellFees(held);
        } else if (held != 0 && fees.buyBps == 0 && fees.sellBps == 0) {
            _burn(address(this), held);
        }
    }

    function _takeFee(address from, address to, uint256 amount, bool buy) private returns (uint256) {
        if (from == address(this) || to == address(this)) return amount;
        FeeConfig memory f = fees;
        uint16 bps = buy ? f.buyBps : f.sellBps;
        if (bps == 0) return amount;
        uint256 fee = (amount * bps) / BPS;
        uint256 toBurn = (fee * f.burnShareBps) / BPS;
        if (toBurn != 0) {
            // straight to the base: the fee burn must not use up the seller's fresh amount
            totalBurned += toBurn;
            ERC20Upgradeable._update(from, address(0), toBurn);
        }
        if (fee != toBurn) ERC20Upgradeable._update(from, address(this), fee - toBurn);
        return amount - fee;
    }

    function _sellFees(uint256 tokenAmount) private {
        if (_busy || tokenAmount == 0) return;
        uint256 cap = maxAutoSwapChunk;
        if (cap != 0 && tokenAmount > cap) tokenAmount = cap;
        uint256 minOut = _minOut(tokenAmount);
        if (minOut == 0) {
            emit FeeSaleSkipped(tokenAmount, 0);
            return;
        }
        _busy = true;
        address[] memory path = new address[](2);
        path[0] = address(this);
        path[1] = uniswapRouter.WETH();
        uint256 before = address(this).balance;
        _approve(address(this), address(uniswapRouter), tokenAmount);
        try uniswapRouter.swapExactTokensForETHSupportingFeeOnTransferTokens(
            tokenAmount, minOut, path, address(this), block.timestamp
        ) {
            _approve(address(this), address(uniswapRouter), 0);
            uint256 gained = address(this).balance - before;
            if (gained != 0) {
                _send(devWallet, gained);
                emit FeesSold(tokenAmount, gained, devWallet);
            }
        } catch {
            _approve(address(this), address(uniswapRouter), 0);
            emit FeeSaleSkipped(tokenAmount, minOut);
        }
        _busy = false;
    }

    /// @dev A failed push is kept for the recipient to pull, never reverting the sale.
    function _send(address to, uint256 amount) private {
        (bool ok,) = payable(to).call{value: amount}("");
        if (ok) return;
        failedEth[to] += amount;
        totalFailedEth += amount;
    }

    function _minOut(uint256 tokenAmount) private view returns (uint256) {
        (uint112 r0, uint112 r1,) = IUniswapV2Pair(uniswapPair).getReserves();
        if (r0 == 0 || r1 == 0) return 0;
        (uint256 rIn, uint256 rOut) =
            IUniswapV2Pair(uniswapPair).token0() == address(this) ? (uint256(r0), uint256(r1)) : (uint256(r1), uint256(r0));
        uint256 inWithFee = tokenAmount * 997;
        uint256 quoted = (inWithFee * rOut) / (rIn * 1000 + inWithFee);
        return (quoted * (BPS - autoSwapSlippageBps)) / BPS;
    }

    /// @notice No role is ever granted or revoked again, whoever asks: the
    ///         roles held after initializeFinal can only shrink, through
    ///         renounceRole or lowerTax reaching 0/0.
    function grantRole(bytes32, address) public pure override {
        revert RolesFixed();
    }

    function revokeRole(bytes32, address) public pure override {
        revert RolesFixed();
    }

    /// @dev This is the last implementation: every upgrade is refused.
    function _authorizeUpgrade(address) internal pure override {
        revert UpgradesEnded();
    }

    function supportsInterface(bytes4 interfaceId) public view override(AccessControlUpgradeable) returns (bool) {
        return super.supportsInterface(interfaceId);
    }

    function _authDigest(bytes32 structHash) internal view override returns (bytes32) {
        return _hashTypedDataV4(structHash);
    }

    function _authTransfer(address from, address to, uint256 value) internal override {
        _transfer(from, to, value);
    }

    receive() external payable {}
}
