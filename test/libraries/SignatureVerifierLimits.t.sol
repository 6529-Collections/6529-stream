// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.37;

import { IERC1271 } from "@openzeppelin/contracts/interfaces/IERC1271.sol";
import { Test } from "forge-std/Test.sol";
import { SignatureVerifier } from "src/libraries/SignatureVerifier.sol";

/// @notice `SignatureVerifier` one step below, at and one step above two limits: the longest
///         signature it passes to a contract signer, and the last second of a deadline.
contract SignatureVerifierLimitsTest is Test {
    /// @dev ERC-1271: this contract accepts every signature, so only the library's length bound
    ///      refuses one.
    function isValidSignature(bytes32, bytes calldata) external pure returns (bytes4) {
        return IERC1271.isValidSignature.selector;
    }

    /// @dev `SignatureVerifier.checkDeadline` as an external call, so that the test can expect its
    ///      revert.
    function checkTime(uint256 deadline) external view {
        SignatureVerifier.checkDeadline(deadline);
    }

    /// A contract signer is asked about a signature of up to 65,536 bytes, and a longer one is not
    /// valid. A deadline is inclusive: `checkDeadline` passes at the deadline itself and reverts
    /// with `SignatureExpired` one second after (ECO-20).
    function test_IsValidAndCheckDeadline_LongestSignatureAndTheDeadlineItself() public {
        vm.warp(100);
        for (uint256 i; i < 3; i++) {
            assertEq(
                SignatureVerifier.isValid(address(this), bytes32(0), new bytes(65535 + i)), i < 2
            );
            if (i == 0) {
                vm.expectRevert(
                    abi.encodeWithSelector(SignatureVerifier.SignatureExpired.selector, 99)
                );
            }
            this.checkTime(99 + i);
        }
    }
}
