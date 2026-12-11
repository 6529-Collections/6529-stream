// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.37;

import { VrfEntropyModule } from "src/entropy/VrfEntropyModule.sol";
import { BoundedParameter } from "src/governance/BoundedParameter.sol";
import { IEntropyModule } from "src/interfaces/IEntropyModule.sol";
import { IPackageRegistry } from "src/interfaces/IPackageRegistry.sol";
import { StreamHashing } from "src/interfaces/types/StreamHashing.sol";
import { EntropyBase } from "./EntropyBase.sol";

/// @notice The entropy module one step below, at and one step above its limits: the retry delay,
///         confirmations and callback gas limit it deploys with, the largest raise of the callback
///         gas limit, the wait before each repeated request, and the hashes of an item's proof.
contract VrfEntropyLimitsTest is EntropyBase {
    /// A module deploys with a retry delay of 3 to 30 days, 3 to 200 confirmations and a callback
    /// gas limit of 100,000 to 2,500,000. One step outside any bound reverts (ENT-10, ENT-16).
    function test_Constructor_EachBoundOfTheRetryDelayAndTheConfiguration() public {
        uint32[6] memory edge = [uint32(3 days), 30 days, 3, 200, 100000, 2500000];
        for (uint256 k; k < 6; k++) {
            for (uint32 i; i < 3; i++) {
                VrfEntropyModule.VrfConfig memory c = _config();
                uint64 d = 3 days;
                uint32 v = edge[k] - 1 + i;
                if (k < 2) d = v;
                else if (k < 4) c.confirmations = uint16(v);
                else c.callbackGasLimit = v;
                bool bad = k % 2 == 0 ? i == 0 : i == 2;
                if (bad) {
                    if (k < 2) {
                        vm.expectRevert(
                            abi.encodeWithSelector(IEntropyModule.InvalidRetryDelay.selector, d)
                        );
                    } else if (k == 5) {
                        vm.expectRevert(
                            abi.encodeWithSelector(
                                BoundedParameter.ParameterAboveCeiling.selector, v, 2500000
                            )
                        );
                    } else {
                        vm.expectRevert(IEntropyModule.InvalidConfig.selector);
                    }
                }
                VrfEntropyModule m = _newModule(address(coordinator), c, d, address(registry));
                if (!bad) {
                    assertEq(m.retryDelay(), d);
                    assertEq(m.config().confirmations, c.confirmations);
                    assertEq(m.config().callbackGasLimit, c.callbackGasLimit);
                }
            }
        }
    }

    /// `setConfig` raises the callback gas limit to at most double. From 200,000, a limit of
    /// 400,000 is accepted and 400,001 is `ParameterStepTooLarge` (ENT-10).
    function test_SetConfig_TheCallbackGasLimitAtMostDoubles() public {
        for (uint32 i; i < 3; i++) {
            uint256 s = vm.snapshotState();
            VrfEntropyModule.VrfConfig memory c = _config();
            c.callbackGasLimit = 399999 + i;
            vm.prank(setter);
            if (i == 2) {
                vm.expectRevert(
                    abi.encodeWithSelector(
                        BoundedParameter.ParameterStepTooLarge.selector, 200000, 400001
                    )
                );
            }
            module.setConfig(_config(), c);
            assertEq(module.config().callbackGasLimit, i == 2 ? 200000 : c.callbackGasLimit);
            assertTrue(vm.revertToState(s));
        }
    }

    /// The k-th repeat is accepted once `retryDelay * 2^(k-1)`, capped at 30 days, has passed
    /// since the request before it. One second earlier it is `RequestPending` (ENT-5).
    function test_RequestSeed_EachRepeatOpensWhenItsBackoffEnds() public {
        _request(0);
        for (uint256 k; k < 6; k++) {
            uint256 wait = k >= 4 ? 30 days : uint256(3 days) << k;
            uint256 due = block.timestamp + wait;
            for (uint256 i; i < 3; i++) {
                uint256 s = vm.snapshotState();
                vm.warp(due - 1 + i);
                if (i == 0) {
                    vm.expectRevert(
                        abi.encodeWithSelector(
                            IEntropyModule.RequestPending.selector, items[0], uint64(due)
                        )
                    );
                }
                uint256 r = _request(0);
                if (i > 0) assertGt(r, 0);
                assertTrue(vm.revertToState(s));
            }
            vm.warp(due);
            _request(0);
        }
    }

    /// A request places its item with a proof of up to 32 hashes. With 33 hashes it is
    /// `NotRequestable` (ENT-1).
    function test_RequestSeed_LongestProof() public {
        for (uint256 n = 31; n <= 33; n++) {
            uint256 s = vm.snapshotState();
            bytes32[] memory proof = new bytes32[](n);
            bytes32 h = _hash(_solo());
            bytes32 r = StreamHashing.leaf(h);
            for (uint256 i; i < n; i++) {
                proof[i] = bytes32(i + 1);
                r = _pair(r, proof[i]);
            }
            registry.setStatus(r, IPackageRegistry.PackageStatus.APPROVED);
            if (n > 32) {
                vm.expectRevert(abi.encodeWithSelector(IEntropyModule.NotRequestable.selector, h));
            }
            uint256 id = module.requestSeed(_solo(), r, proof);
            if (n <= 32) assertGt(id, 0);
            assertTrue(vm.revertToState(s));
        }
    }
}
