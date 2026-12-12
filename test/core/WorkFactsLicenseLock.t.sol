// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.24;

import { IWorkFacts } from "src/interfaces/core/IWorkFacts.sol";
import { MediaFile } from "src/interfaces/types/ContentTypes.sol";
import { License, PackageItem } from "src/interfaces/types/PackageTypes.sol";
import { RulesFixture } from "../records/RulesFixture.sol";

/// @notice `StreamWorkFacts6529.lock` asks of a license everything `finalize` asks, a complete
///         text included: a locked license never changes, so a work whose license is locked can
///         always be finalized as far as its license goes.
contract WorkFactsLicenseLockTest is RulesFixture {
    address internal b;

    function setUp() public override {
        super.setUp();
        b = address(bare);
    }

    /// @dev A work on the bare token whose license is MIT with `text`.
    function _licensed(uint256 salt, bytes32 text) internal returns (uint256 id) {
        MediaFile[] memory media = _single(salt);
        PackageItem memory item = _item(salt, media);
        item.license = License("MIT", text);
        id = _mintItem(bare, item);
        facts.open(b, id, item, media);
    }

    function test_Lock_RefusesALicenseTextThatIsNotComplete() public {
        bytes memory text = "a license text registered and not yet stored";
        uint256 id = _licensed(1, _file(text, "text/plain", false));
        vm.expectRevert(IWorkFacts.InvalidLicense.selector);
        records.lock(b, id, true, false);
        assertFalse(facts.factsOf(b, id).licenseLocked);
        // The license can still be replaced, so the work is not stuck behind a missing text.
        records.setLicense(b, id, License("MIT", mitText));
        records.lock(b, id, true, false);
        assertTrue(facts.factsOf(b, id).licenseLocked);
    }

    function test_Lock_AcceptsTheSameTextOnceItIsStored() public {
        bytes memory text = "a license text stored after it was registered";
        uint256 id = _licensed(2, _file(text, "text/plain", false));
        vm.expectRevert(IWorkFacts.InvalidLicense.selector);
        records.lock(b, id, true, false);
        store.writeChunk(text);
        vm.expectEmit(address(facts));
        emit IWorkFacts.Locked(b, id, true, false);
        records.lock(b, id, true, false);
    }

    /// Whatever text a license is locked with, `finalize` accepts that license afterwards.
    function testFuzz_Lock_ALockedLicenseFinalizes(bytes memory text, bool stored) public {
        vm.assume(text.length != 0 && text.length <= 256);
        bytes32 fileId = _file(text, "text/plain", stored);
        uint256 id = _licensed(3, fileId);
        // The store keeps content by hash, so a text equal to one a fixture stored is complete
        // whatever `stored` says.
        bool complete = store.isComplete(fileId);
        if (!complete) vm.expectRevert(IWorkFacts.InvalidLicense.selector);
        records.lock(b, id, true, false);
        if (complete) {
            records.finalize(b, id);
            assertTrue(facts.factsOf(b, id).finalized);
        }
    }
}
