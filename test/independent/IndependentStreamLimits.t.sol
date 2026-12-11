// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.37;

import { IIndependentStreamRegistry } from "src/interfaces/IIndependentStreamRegistry.sol";
import { Slots } from "src/interfaces/core/CoreTypes.sol";
import { IModuleSlots } from "src/interfaces/core/IModules.sol";
import { MockRenderer } from "../mocks/core/CoreMocks.sol";
import { IndependentStreamFixture } from "./IndependentStreamFixture.sol";

/// @notice Independent Stream one step below, at and one step above three limits: the contracts of
///         one `setStatus` call, the second a proposed module activates, and the largest royalty
///         rate of an approved item.
contract IndependentStreamLimitsTest is IndependentStreamFixture {
    /// `setStatus` takes up to 256 contracts in one call. With 257 it is `BatchTooLarge` (IND-48).
    function test_SetStatus_TakesUpTo256Contracts() public {
        for (uint256 n = 255; n <= 257; n++) {
            if (n == 257) {
                vm.expectRevert(
                    abi.encodeWithSelector(IIndependentStreamRegistry.BatchTooLarge.selector, n)
                );
            }
            registry.setStatus(new address[](n), IIndependentStreamRegistry.Status.DELISTED, 0);
        }
    }

    /// A module the artist proposed for the token's RENDERER slot, and one the network proposed
    /// for the directory's INDEPENDENT_STREAM slot, activate once that contract's own
    /// `moduleDelay` has passed. One second earlier `activateModule` is `ModuleNotReady` (IND-77).
    function test_ActivateModule_OpensWhenTheModuleDelayEnds() public {
        MockRenderer next = new MockRenderer();
        vm.prank(artist);
        fStream.proposeModule(Slots.RENDERER, address(next));
        indDirectory.proposeModule(Slots.INDEPENDENT_STREAM, address(next));
        uint256 due = block.timestamp + fStream.moduleDelay();
        uint256 directoryDue = block.timestamp + indDirectory.moduleDelay();
        for (uint256 i; i < 3; i++) {
            uint256 s = vm.snapshotState();
            vm.warp(due - 1 + i);
            if (i == 0) {
                vm.expectRevert(
                    abi.encodeWithSelector(IModuleSlots.ModuleNotReady.selector, Slots.RENDERER)
                );
            }
            fStream.activateModule(Slots.RENDERER);
            vm.warp(directoryDue - 1 + i);
            if (i == 0) {
                vm.expectRevert(
                    abi.encodeWithSelector(
                        IModuleSlots.ModuleNotReady.selector, Slots.INDEPENDENT_STREAM
                    )
                );
            }
            indDirectory.activateModule(Slots.INDEPENDENT_STREAM);
            assertEq(fStream.moduleOf(Slots.RENDERER) == address(next), i > 0);
            assertEq(indDirectory.moduleOf(Slots.INDEPENDENT_STREAM) == address(next), i > 0);
            assertTrue(vm.revertToState(s));
        }
    }

    /// An item is approved with a royalty rate of up to 100,000. A rate of 100,001 is
    /// `InvalidRoyaltyRate` and approves nothing (IND-11).
    function test_ApproveItem_LargestRoyaltyRate() public {
        for (uint24 i; i < 3; i++) {
            bytes32 h = keccak256(abi.encode(i));
            uint24 rate = 99999 + i;
            vm.prank(artist);
            if (i == 2) {
                vm.expectRevert(
                    abi.encodeWithSelector(
                        IIndependentStreamRegistry.InvalidRoyaltyRate.selector, rate
                    )
                );
            }
            registry.approveItem(address(fStream), h, rate);
            IIndependentStreamRegistry.Item memory current = registry.itemOf(address(fStream), h);
            assertEq(current.approved, i < 2);
            assertEq(current.royaltyRate, i < 2 ? rate : 0);
        }
    }
}
