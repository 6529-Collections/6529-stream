// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.24;

import { Test } from "forge-std/Test.sol";
import { AccessManager } from "@openzeppelin/contracts/access/manager/AccessManager.sol";
import { Installable } from "src/core/Installable.sol";
import { IModuleSlots } from "src/interfaces/core/IModules.sol";
import { Dependency } from "src/libraries/Dependency.sol";
import { Code, ModulesHarness } from "./Modules.t.sol";

/// @notice The install check of the permanent contracts (`Installable.isInstallable`) on the
///         module slots and the minter list: code is required, and an EIP-7702 delegated account
///         is refused, because its key holder can point it at other code at any time.
contract InstallRuleTest is Test {
    ModulesHarness internal m;
    address internal delegated = makeAddr("delegated");
    address internal target = makeAddr("target");

    bytes32 internal constant B = "B";

    function setUp() public {
        vm.warp(1_800_000_000);
        AccessManager manager = new AccessManager(address(this));
        address code = address(new Code());
        m = new ModulesHarness(address(manager), code, code);
        vm.etch(delegated, abi.encodePacked(hex"ef0100", code));
    }

    function test_ProposeModule_RefusesADelegatedAccount() public {
        vm.expectRevert(abi.encodeWithSelector(IModuleSlots.InvalidModule.selector, delegated));
        m.proposeModule(B, delegated);
        assertEq(m.pendingModule(B).readyAt, 0);
    }

    function test_AddMinter_RefusesADelegatedAccount() public {
        vm.expectRevert(abi.encodeWithSelector(IModuleSlots.InvalidModule.selector, delegated));
        m.addMinter(delegated);
        assertEq(m.minterOf(delegated).activeFrom, 0);
    }

    /// 23 bytes of code that are not a designator are a contract, and are accepted.
    function test_TwentyThreeBytesThatAreNoDesignatorAreAccepted() public {
        vm.etch(target, abi.encodePacked(hex"600000", address(this)));
        m.proposeModule(B, target);
        m.addMinter(target);
        assertEq(m.pendingModule(B).module, target);
        vm.etch(target, abi.encodePacked(hex"fe0000", address(this)));
        m.proposeModule(B, target);
    }

    /// The rule is exactly `Dependency.isInstallable`, for the module slots and the minter list.
    /// Code starting with `0xef` other than a designator cannot exist on chain (EIP-3541), so
    /// the fuzzer skips it.
    function testFuzz_SameRuleAsDependency(bytes memory code) public {
        vm.assume(code.length <= 64 && (code.length == 0 || code[0] != 0xef));
        vm.etch(target, code);
        _checkBoth();
    }

    /// The same for a designator naming any delegate: always refused.
    function testFuzz_SameRuleAsDependency_AnyDelegate(address delegate) public {
        vm.etch(target, abi.encodePacked(hex"ef0100", delegate));
        assertFalse(Dependency.isInstallable(target));
        _checkBoth();
    }

    function _checkBoth() internal {
        bool installable = Dependency.isInstallable(target);
        assertEq(InstallableProbe.installable(target), installable);
        if (!installable) {
            vm.expectRevert(abi.encodeWithSelector(IModuleSlots.InvalidModule.selector, target));
        }
        m.proposeModule(B, target);
        if (!installable) {
            vm.expectRevert(abi.encodeWithSelector(IModuleSlots.InvalidModule.selector, target));
        }
        m.addMinter(target);
    }
}

/// @notice `Installable.isInstallable`, callable from a test.
library InstallableProbe {
    function installable(address a) internal view returns (bool) {
        return Installable.isInstallable(a);
    }
}
