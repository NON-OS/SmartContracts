// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {NONOS_NOX_MAINNET_V3, IUniswapV2Pair} from "./NOXTokenV3.sol";
import {ERC20PausableUpgradeable} from
    "@openzeppelin/contracts-upgradeable/token/ERC20/extensions/ERC20PausableUpgradeable.sol";

/*
 *  NONOS // NOX  V3.1
 *
 *  V3 pairs the sell tax back into the pool and burns the LP. This adds the other
 *  route: sell the tax for ETH and forward it. Off by default, one flag, reversible.
 *  Everything else in V3 is left alone.
 */
contract NONOS_NOX_MAINNET_V3_1 is NONOS_NOX_MAINNET_V3 {
    bool public feeEthMode;
    address public feeEthRecipient;
    bool private _busy;
    uint256[20] private __noxGapV3_1;

    event FeeEthModeUpdated(bool enabled);
    event FeeEthRecipientUpdated(address indexed recipient);
    event FeesSold(uint256 tokens, uint256 eth, address indexed to);
    event FeeSaleSkipped(uint256 tokens, uint256 minOut);

    function setFeeEthMode(bool on) external onlyRole(GOVERNOR_ROLE) {
        feeEthMode = on;
        emit FeeEthModeUpdated(on);
    }

    /// zero resets to devWallet
    function setFeeEthRecipient(address to) external onlyRole(GOVERNOR_ROLE) {
        feeEthRecipient = to;
        emit FeeEthRecipientUpdated(to);
    }

    function feeEthDestination() public view returns (address) {
        address r = feeEthRecipient;
        return r == address(0) ? devWallet : r;
    }

    function sellCollectedFees() external onlyRole(GOVERNOR_ROLE) {
        _sellFees(balanceOf(address(this)));
    }

    function _update(address from, address to, uint256 amount) internal virtual override {
        if (!feeEthMode) {
            super._update(from, to, amount);
            return;
        }

        if (to == address(0)) totalBurned += amount;

        if (from != address(0) && to != address(0)) {
            require(!blacklisted[from] && !blacklisted[to], "g");

            uint256 receiveAmount = amount;
            if (!feeExempt[from] && !feeExempt[to]) {
                receiveAmount = _takeFeesAndDeflation(from, to, amount);
            }

            if (v2Initialized && autoSwapEnabled && !_busy && isPair(to) && balanceOf(address(this)) >= autoSwapThreshold)
            {
                _sellFees(balanceOf(address(this)));
            }

            amount = receiveAmount;
        }

        // straight to the pausable link, not ERC20 — skipping it would let transfers through while paused
        ERC20PausableUpgradeable._update(from, to, amount);
    }

    function _sellFees(uint256 tokenAmount) private {
        if (_busy) return;
        if (tokenAmount == 0 || address(uniswapRouter) == address(0)) return;

        uint256 cap = maxAutoSwapChunk;
        if (cap != 0 && tokenAmount > cap) tokenAmount = cap;

        uint256 minOut = _minOut(tokenAmount);
        if (minOut == 0) {
            // no usable quote means no price floor, and an unbounded swap is a free sandwich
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
                address to = feeEthDestination();
                _send(to, gained);
                emit FeesSold(tokenAmount, gained, to);
            }
        } catch {
            _approve(address(this), address(uniswapRouter), 0);
            emit FeeSaleSkipped(tokenAmount, minOut);
        }

        _busy = false;
    }

    function _send(address to, uint256 amount) private {
        if (amount == 0) return;

        address target = to == address(0) ? ethFallbackRecipient : to;
        if (target == address(0)) target = address(this);

        if (target != address(this)) {
            (bool ok,) = payable(target).call{value: amount}("");
            if (ok) return;
        }

        // push failed, park it on the existing claim ledger instead of reverting the sale
        failedEth[target] += amount;
        totalFailedEth += amount;
    }

    function _minOut(uint256 tokenAmount) private view returns (uint256) {
        address p = uniswapPair;
        if (p == address(0)) return 0;

        (uint112 r0, uint112 r1,) = IUniswapV2Pair(p).getReserves();
        if (r0 == 0 || r1 == 0) return 0;

        address t0 = IUniswapV2Pair(p).token0();
        (uint256 rIn, uint256 rOut) = t0 == address(this) ? (uint256(r0), uint256(r1)) : (uint256(r1), uint256(r0));

        uint256 inWithFee = tokenAmount * 997;
        uint256 quoted = (inWithFee * rOut) / (rIn * 1000 + inWithFee);
        return (quoted * (BPS - autoSwapSlippageBps)) / BPS;
    }

    function noxVersion() external pure virtual override returns (string memory) {
        return "NONOS_NOX_MAINNET_V3_1";
    }
}
