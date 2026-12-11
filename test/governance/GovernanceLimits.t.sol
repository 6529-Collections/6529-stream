// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.37;

import { IAccessManager } from "@openzeppelin/contracts/access/manager/IAccessManager.sol";
import { IAssetAllowlist } from "src/economics/interfaces/IAssetAllowlist.sol";
import { GovernanceConfig } from "src/governance/GovernanceConfig.sol";
import { StreamAccessManager } from "src/governance/StreamAccessManager.sol";
import { GovernanceFixture } from "../helpers/GovernanceFixture.sol";
import { GovernedTargetMock } from "../mocks/governance/GovernanceMocks.sol";

/// @notice Governance one step below, at and one step above its limits: the delay of each class,
///         the 7 days a brake adds, the 14 days after which a scheduled operation expires, and the
///         calls of a genesis wiring.
contract GovernanceLimitsTest is GovernanceFixture {
    function setUp() public {
        _deployGovernance();
    }

    /// An operation of each class runs once its delay (24 hours, 3 days or 7 days) has passed, and
    /// is `AccessManagerNotReady` one second earlier. A braked operation runs from 7 days after
    /// the ready time it had. An operation runs up to one second before 14 days after its ready
    /// time, and is expired from then on (GV-2, GV-6, GV-7).
    function test_EachClassTheBrakeAndTheExpiryTurnOnTheirSecond() public {
        for (uint256 k; k < 5; k++) {
            for (uint256 i; i < 3; i++) {
                uint256 s = vm.snapshotState();
                bytes memory data = k == 0
                    ? abi.encodeCall(GovernedTargetMock.setFee, (7))
                    : k == 1
                        ? abi.encodeCall(GovernedTargetMock.setRecipient, (recipient0, outsider))
                        : abi.encodeCall(GovernedTargetMock.setVerifier, (verifier0, outsider));
                bytes32 id = _schedule(adminSafe, address(target), data);
                uint48 ready = manager.getSchedule(id);
                assertEq(ready, block.timestamp + (k == 0 ? 1 days : k == 1 ? 3 days : 7 days));
                if (k == 3) {
                    vm.prank(brakeSafe);
                    manager.brakeOnce(id);
                }
                uint48 due = ready + (k == 3 ? uint48(7 days) : k == 4 ? uint48(14 days) : 0);
                vm.warp(due - 1 + i);
                if (i == 0 && k < 3) {
                    vm.expectRevert(
                        abi.encodeWithSelector(IAccessManager.AccessManagerNotReady.selector, id)
                    );
                }
                if (i == 0 && k == 3) {
                    vm.expectRevert(
                        abi.encodeWithSelector(
                            StreamAccessManager.BrakeNotElapsed.selector, id, due
                        )
                    );
                }
                if (i > 0 && k == 4) {
                    vm.expectRevert(
                        abi.encodeWithSelector(IAccessManager.AccessManagerExpired.selector, id)
                    );
                }
                vm.prank(adminSafe);
                manager.execute(address(target), data);
                bool ran = k == 4 ? i == 0 : i > 0;
                if (k == 0) assertEq(target.fee() == 7, ran);
                else if (k == 1) assertEq(target.recipient() == outsider, ran);
                else assertEq(target.verifier() == outsider, ran);
                assertTrue(vm.revertToState(s));
            }
        }
    }

    /// @dev `GovernanceConfig.validateWiring` over `count` allow-listed calls on one target, as an
    ///      external call so that the test can expect its revert.
    function validateCount(uint256 count) external view {
        GovernanceConfig.Config memory c;
        c.targets = new GovernanceConfig.Target[](1);
        c.targets[0].target = address(this);
        GovernanceConfig.Call[] memory calls = new GovernanceConfig.Call[](count);
        for (uint256 i; i < count; i++) {
            calls[i] = GovernanceConfig.Call(
                address(this),
                abi.encodeWithSelector(
                    IAssetAllowlist.setOpeningBid.selector, address(0), uint64(i), uint256(1)
                )
            );
        }
        GovernanceConfig.validateWiring(c, calls);
    }

    /// A genesis wiring takes up to 64 calls. With 65 it is `TooManyWiringCalls` (GV-12).
    function test_ValidateWiring_TakesUpTo64Calls() public {
        for (uint256 n = 63; n <= 65; n++) {
            if (n > 64) {
                vm.expectRevert(
                    abi.encodeWithSelector(GovernanceConfig.TooManyWiringCalls.selector, n)
                );
            }
            this.validateCount(n);
        }
    }
}
