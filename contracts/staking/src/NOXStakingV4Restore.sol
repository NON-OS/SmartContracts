// SPDX-License-Identifier: AGPL-3.0-only
pragma solidity ^0.8.24;

import {NOXStakingV4} from "./NOXStakingV4.sol";

/// @title NOXStakingV4Restore
/// @notice One-time, admin-only restoration for positions that were stranded by
///         the interim implementation active during the upgrade session, which
///         stored `userInfo` at slot 10 and `positions` at slot 11. The current
///         V4 reads those mappings at slots 12 and 13, so affected positions are
///         held by the contract but unread. This upgrade copies the stranded
///         positions from the old slots into the correct V4 slots, with no change
///         to any existing logic or storage layout (new state appends after V4).
/// @dev    Safety: ADMIN_ROLE only; one-shot per user; refuses to touch a user
///         that already has any live position; bounded loop; emits an event.
contract NOXStakingV4Restore is NOXStakingV4 {
    uint256 private constant OLD_USERINFO_SLOT = 10;
    uint256 private constant OLD_POSITIONS_SLOT = 11;
    uint256 private constant MAX_RESTORE_POSITIONS = 32;

    mapping(address => bool) public strandedRestored;

    event StrandedPositionRestored(
        address indexed user, uint256 positionCount, uint256 totalAmount, uint256 totalWeighted
    );

    function _oldUserInfoBase(address user) private pure returns (uint256) {
        return uint256(keccak256(abi.encode(user, OLD_USERINFO_SLOT)));
    }

    function _oldPositionsInner(address user) private pure returns (uint256) {
        return uint256(keccak256(abi.encode(user, OLD_POSITIONS_SLOT)));
    }

    function _sload(uint256 slot) private view returns (uint256 v) {
        assembly {
            v := sload(slot)
        }
    }

    /// @notice Read-only preview of what restoreStranded would write. No state change.
    function previewStranded(address user)
        external
        view
        returns (uint256 oldCount, uint256 activeCount, uint256 totalAmount, uint256 totalWeighted)
    {
        oldCount = _sload(_oldUserInfoBase(user) + 1);
        uint256 inner = _oldPositionsInner(user);
        for (uint256 i = 0; i < oldCount && i < MAX_RESTORE_POSITIONS; i++) {
            uint256 b = uint256(keccak256(abi.encode(i, inner)));
            if (_sload(b + 6) == 0) continue;
            activeCount++;
            totalAmount += _sload(b);
            totalWeighted += _sload(b + 1);
        }
    }

    /// @notice One-time restore of a user's stranded positions into V4 slots.
    /// @param user the stranded staker.
    /// @param addToTotals whether to add the restored amounts to totalStaked /
    ///        totalWeightedStake. Set false if the interim implementation already
    ///        counted them (verify on a fork first via the rehearsal test).
    function restoreStranded(address user, bool addToTotals) external onlyRole(ADMIN_ROLE) {
        require(!strandedRestored[user], "already restored");
        require(userInfo[user].positionCount == 0, "user has live positions");

        uint256 base = _oldUserInfoBase(user);
        uint256 oldCount = _sload(base + 1);
        require(oldCount > 0 && oldCount <= MAX_RESTORE_POSITIONS, "no/too many stranded positions");

        uint256 inner = _oldPositionsInner(user);
        uint256 sumAmount;
        uint256 sumWeighted;
        uint256 written;
        for (uint256 i = 0; i < oldCount; i++) {
            uint256 b = uint256(keccak256(abi.encode(i, inner)));
            if (_sload(b + 6) == 0) continue;
            uint256 amount = _sload(b);
            uint256 weighted = _sload(b + 1);
            positions[user][written] = Position({
                amount: amount,
                weightedAmount: weighted,
                rewardDebt: _sload(b + 2),
                lockPeriod: _sload(b + 3),
                lockEndTime: _sload(b + 4),
                createdAt: _sload(b + 5),
                active: true
            });
            positionMetaV4[user][written] =
                PositionV4Meta({lastCompoundTime: uint64(block.timestamp), v4Initialized: 1, cumulativeCompounded: 0});
            sumAmount += amount;
            sumWeighted += weighted;
            written++;
        }
        require(written > 0, "nothing active to restore");

        userInfo[user].positionCount = written;
        userInfo[user].pendingRewards = _sload(base);
        userInfo[user].v2Migrated = true;
        userMigrationVersion[user] = 4;

        if (addToTotals) {
            totalStaked += sumAmount;
            totalWeightedStake += sumWeighted;
        }

        strandedRestored[user] = true;
        emit StrandedPositionRestored(user, written, sumAmount, sumWeighted);
    }
}
