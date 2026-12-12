// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.37;

import { Test } from "forge-std/Test.sol";
import { StepLadder } from "src/interfaces/types/StepLadder.sol";

/// @notice The step ladder's domain one step below, at and one step above each value it accepts:
///         the steps per decade, the base price and the fewest steps that reach the lowest top
///         price.
contract StepLadderLimitsTest is Test {
    /// A ladder takes 24, 48, 96 or 192 steps per decade and a base price that is a power of ten
    /// from 10^12 to 10^28 wei, and no neighbor of those values. Its top step must reach
    /// `MIN_TOP_PRICE` (10 ETH): with a base of 0.1 ETH and 48 steps per decade, 97 steps are the
    /// fewest (EA-15).
    function test_IsValid_StepsPerDecadeBasePriceAndTopPrice() public pure {
        for (uint256 n = 24; n <= 192; n *= 2) {
            for (uint256 i; i < 3; i++) {
                assertEq(StepLadder.isStepsPerDecade(n - 1 + i), i == 1);
            }
        }
        for (uint256 n = 1e12; n <= 1e28; n *= 10) {
            for (uint256 i; i < 3; i++) {
                assertEq(StepLadder.isBasePrice(n - 1 + i), i == 1);
            }
        }
        for (uint256 count = 96; count <= 98; count++) {
            assertEq(StepLadder.isValid(1e17, 48, count), count >= 97);
            if (count == 97) assertEq(StepLadder.price(1e17, 48, count - 1), 10 ether);
        }
    }
}
