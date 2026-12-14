// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.37;

/// @title Installable
/// @notice The one install check of the permanent contracts, for a module, a minter and a pinned
///         renderer: the address has code, and that code is not an EIP-7702 delegation
///         designator (the 23 bytes `0xef0100 || delegate`), which the account's key holder can
///         point at other code at any time.
/// @dev The rule of `Dependency.isInstallable`, written without assembly. An internal function
///      only, so nothing here is a linked library. The code is copied to memory only when it is
///      exactly 23 bytes long. The check reads the code at the time of the call: it does not
///      cover code created and destroyed inside one transaction (EIP-6780).
library Installable {
    /// @notice Whether `account` has code that is not an EIP-7702 delegation designator.
    /// @param account The address to check.
    /// @return Whether it can be installed.
    function isInstallable(address account) internal view returns (bool) {
        uint256 size = account.code.length;
        return size != 0 && (size != 23 || bytes3(account.code) != 0xef0100);
    }
}
