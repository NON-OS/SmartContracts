// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {NONOS_NOX_MAINNET_V3_1} from "./NOXTokenV3_1.sol";
import {ERC20PausableUpgradeable} from
    "@openzeppelin/contracts-upgradeable/token/ERC20/extensions/ERC20PausableUpgradeable.sol";

/*
 *  NONOS // NOX  V3.2
 *
 *  Adds a governor-only clawback for blacklisted accounts. The destination is
 *  HARD-PINNED to the DAO treasury and cannot be changed, so seized tokens can
 *  only ever land in the DAO -- not a personal or arbitrary address. Every seize
 *  emits an event; this is a transparent clawback, not a disguised transfer.
 *
 *  Inherits V3.1 (append-only storage), so the layout check that passed for V3.1
 *  passes again. Nothing in V3.1 changes.
 */
contract NONOS_NOX_MAINNET_V3_2 is NONOS_NOX_MAINNET_V3_1 {
    /// @notice The only address seized tokens can go to: the DAO treasury. Immutable by design.
    address public constant SEIZE_DESTINATION = 0x9B90166E484a5C57608D3b2e78B79e10dA92c3b7;

    /// @dev Set only for the duration of a seize, to route past the blacklist/fee logic.
    bool private _seizing;
    uint256[20] private __noxGapV3_2;

    event SeizedToDAO(address indexed holder, uint256 amount);

    /// @notice Move a blacklisted account's entire balance to the DAO treasury.
    /// @dev Reverts unless the account is blacklisted. Governor-only. Emits SeizedToDAO.
    function seizeBlacklisted(address holder) public onlyRole(GOVERNOR_ROLE) returns (uint256 amount) {
        require(blacklisted[holder], "not blacklisted");
        amount = balanceOf(holder);
        if (amount == 0) return 0;

        _seizing = true;
        _update(holder, SEIZE_DESTINATION, amount);
        _seizing = false;

        emit SeizedToDAO(holder, amount);
    }

    /// @notice Batch version. Each holder must be blacklisted.
    function seizeBlacklistedBatch(address[] calldata holders)
        external
        onlyRole(GOVERNOR_ROLE)
        returns (uint256 total)
    {
        for (uint256 i = 0; i < holders.length; i++) {
            total += seizeBlacklisted(holders[i]);
        }
    }

    /// @dev During a seize, route straight to the ERC20/pausable ledger, skipping the
    ///      blacklist block, fees, and fee-eth swap. Otherwise behave exactly as V3.1.
    function _update(address from, address to, uint256 amount) internal virtual override {
        if (_seizing) {
            ERC20PausableUpgradeable._update(from, to, amount);
            return;
        }
        super._update(from, to, amount);
    }

    // ── Emergency stop (V3/V3.1 inherit ERC20Pausable + init it, but never exposed a
    //    pause entrypoint, so EMERGENCY_ROLE did nothing. This wires it up.) ──
    function pause() external onlyRole(EMERGENCY_ROLE) {
        _pause();
    }

    function unpause() external onlyRole(EMERGENCY_ROLE) {
        _unpause();
    }

    function noxVersion() external pure override returns (string memory) {
        return "NONOS_NOX_MAINNET_V3_2";
    }
}
