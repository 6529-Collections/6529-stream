// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.37;

import { Test } from "forge-std/Test.sol";
import { UniformClearing } from "src/sales/UniformClearing.sol";

/// @notice The clearing library at the edge of its margin rule: a count whose revenue is exactly
///         at the margin passes.
contract UniformClearingLimitsTest is Test {
    /// A count passes when `revenue * 100,000 >= bestRevenue * (100,000 - marginShare)`, equality
    /// included. With eight units bid at the base price and one at ten times it, nine copies at
    /// the base earn exactly 90% of the best revenue: they clear at a margin share of 10,000 and
    /// not at 9,999 (EA-6).
    function test_Clear_ACountExactlyAtTheMarginPasses() public pure {
        // One unit at ten times the base. Nine at the base earn exactly 90% of the best.
        uint256[] memory live = new uint256[](336 / 8);
        live[0] = 8;
        live[48 / 8] = 1;
        for (uint256 n = 9999; n <= 10001; n++) {
            UniformClearing.Result memory r =
                UniformClearing.clear(live, UniformClearing.Rules(1e14, 48, 0, n));
            assertEq(r.bestRevenue, 1e15);
            assertEq(r.count, n == 9999 ? 1 : 9);
            assertEq(r.price, n == 9999 ? 1e15 : 1e14);
        }
    }
}
