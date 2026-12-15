// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.37;

import { IModuleSlots } from "./IModules.sol";

/// @title IDirectory
/// @notice The one permanent address that answers where the network's shared modules are: the
///         accounts module (`ACCOUNTS`), the Independent Stream module (`INDEPENDENT_STREAM`) and
///         the TERMS and RECORDS modules of every Independent Stream token (`INDEPENDENT_TERMS`,
///         `INDEPENDENT_RECORDS`). The split ledger asks it for artists' payout addresses;
///         Independent Stream tokens ask it for their gate. It also holds the one waiting period
///         the money contracts share (`unclaimedPeriod`), so the unowned split ledger needs no
///         governance of its own. Slots change after the network's waiting period (`IModuleSlots`).
interface IDirectory is IModuleSlots {
    /// @notice The unclaimed period was set: by the network, or at deployment with its launch
    ///         value (`previous` zero).
    /// @param previous The period before.
    /// @param next The period now.
    event UnclaimedPeriodSet(uint48 previous, uint48 next);

    /// @notice `setUnclaimedPeriod` was called with a period below the minimum.
    /// @param next The rejected period, in seconds.
    /// @param minimum The shortest period the network can set, in seconds.
    error UnclaimedPeriodTooShort(uint48 next, uint48 minimum);

    /// @notice How long money must have waited unclaimed before it can go to the network: a
    ///         marked share in a split vault (`SplitLedger.forfeit`) and an aged escrow credit
    ///         (`RevenueEscrow.expire`). A setting of the network, 180 days at deployment and
    ///         never below 30 days. The ledger and the escrow read it when the action is
    ///         attempted, so a change applies to marks and credits already running.
    /// @return The period, in seconds.
    function unclaimedPeriod() external view returns (uint48);

    /// @notice Sets `unclaimedPeriod`; the new value applies at once. Restricted (role and
    ///         delay: docs/audit/roles.md; the caller check of `IModuleSlots`). A period below
    ///         30 days reverts with `UnclaimedPeriodTooShort`: this one minimum is fixed in
    ///         permanent code. A period that takes a mark's time plus the period past 2^48
    ///         seconds makes `ISplitLedger.forfeit` of that mark revert with an arithmetic
    ///         panic until the period is lowered.
    /// @param next The new period, in seconds.
    function setUnclaimedPeriod(uint48 next) external;

    /// @notice The payout address of an artist, as the ACCOUNTS module answers it now
    ///         (`IArtistPayoutResolver`, which the split ledger calls). Reverts if no ACCOUNTS
    ///         module is installed or it reverts: the ledger then leaves the money in the vault.
    /// @param artistId The artist.
    /// @return The payout address, or zero while the account is frozen or changing.
    function payoutAddress(uint256 artistId) external view returns (address);
}
