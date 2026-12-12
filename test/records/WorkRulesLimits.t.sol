// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.37;

import { IWorkDelivery } from "src/interfaces/IWorkDelivery.sol";
import { IWorkFacts } from "src/interfaces/core/IWorkFacts.sol";
import { IWorkRules } from "src/interfaces/core/IWorkRules.sol";
import { FileRole, Locator, LocatorKind, MediaFile } from "src/interfaces/types/ContentTypes.sol";
import { License, PackageItem } from "src/interfaces/types/PackageTypes.sol";
import { StreamHashing } from "src/interfaces/types/StreamHashing.sol";
import { WorkRules } from "src/records/WorkRules.sol";
import { ContentAddresses as CA } from "../helpers/ContentAddresses.sol";
import { RulesFixture } from "./RulesFixture.sol";

/// @notice A work's records one step below, at and one step above their limits, on the rules
///         fixture (`WorkRules` and `WorkDelivery` on the real `StreamWorkFacts6529`): the media
///         files of a record, the finalize notice, the locators of a file, the content stores and
///         the chunks of a license text.
contract WorkRulesLimitsTest is RulesFixture {
    /// A record opens with 1 to 32 media files. With none or with 33, `open` is `InvalidRecord`
    /// (WS-2).
    function test_Open_MediaCountFromOneToThirtyTwo() public {
        for (uint256 k; k < 2; k++) {
            for (uint256 i; i < 3; i++) {
                uint256 n = 31 * k + i;
                MediaFile[] memory media = new MediaFile[](n);
                for (uint256 j; j < n; j++) {
                    media[j] = _mediaFile(
                        n * 100 + j, j == 0 ? FileRole.PRIMARY : FileRole.PREVIEW, true
                    );
                }
                PackageItem memory item = _item(n, n == 0 ? _single(8000) : media);
                item.mediaHash = StreamHashing.mediaHash(media);
                uint256 id = _mintItem(stream, item);
                bool valid = n > 0 && n <= 32;
                if (!valid) {
                    vm.expectRevert(
                        abi.encodeWithSelector(
                            IWorkFacts.InvalidRecord.selector, address(stream), id
                        )
                    );
                }
                facts.open(address(stream), id, item, media);
                assertEq(facts.factsOf(address(stream), id).opened, valid);
            }
        }
    }

    /// Once the first sale has an outcome, anyone records a notice and finalizes 14 days after it.
    /// One second earlier `finalize` is `FinalizeNotDue` (WS-7).
    function test_Finalize_AnyoneFinalizesWhenTheNoticeEnds() public {
        (uint256 id,,) = _work(stream, 1);
        sale.record(address(stream), id, true, collector, 1);
        vm.prank(stranger);
        rules.finalize(address(stream), id, 0);
        uint256 due = block.timestamp + 14 days;
        for (uint256 i; i < 3; i++) {
            uint256 s = vm.snapshotState();
            vm.warp(due - 1 + i);
            vm.prank(stranger);
            if (i == 0) {
                vm.expectRevert(
                    abi.encodeWithSelector(
                        IWorkRules.FinalizeNotDue.selector, address(stream), id, due
                    )
                );
            }
            rules.finalize(address(stream), id, 0);
            assertEq(facts.factsOf(address(stream), id).finalized, i != 0);
            assertTrue(vm.revertToState(s));
        }
    }

    /// Before finalize the artist adds up to 8 locators to a file and the platform up to 8. After
    /// finalize the platform adds up to 16 in all. One more is `InvalidLocator` (WS-19).
    function test_AddLocator_LargestCountsBeforeAndAfterFinalize() public {
        (uint256 id,, MediaFile[] memory media) = _work(stream, 2);
        bytes32 file = media[0].fileId;
        for (uint256 k; k < 2; k++) {
            uint256 s = vm.snapshotState();
            for (uint256 j = 1; j <= 9; j++) {
                Locator memory loc = Locator(LocatorKind.ARWEAVE, CA.arweave(vm.toString(j)));
                if (k == 0) vm.prank(artist);
                if (j > 8) vm.expectRevert(IWorkDelivery.InvalidLocator.selector);
                delivery.addLocator(address(stream), id, file, loc);
                assertEq(delivery.locators(address(stream), id, file).length, j > 8 ? 8 : j);
            }
            assertTrue(vm.revertToState(s));
        }
        bytes32 h = _state(id);
        vm.prank(artist);
        rules.finalize(address(stream), id, h);
        for (uint256 j = 1; j <= 17; j++) {
            Locator memory loc = Locator(LocatorKind.ARWEAVE, CA.arweave(vm.toString(j)));
            if (j > 16) vm.expectRevert(IWorkDelivery.InvalidLocator.selector);
            delivery.addLocator(address(stream), id, file, loc);
            assertEq(delivery.locators(address(stream), id, file).length, j > 16 ? 16 : j);
        }
    }

    /// `addStore` takes stores up to `MAX_STORES` (15). The next one is `InvalidStore` (WS-41).
    function test_AddStore_LargestStoreCount() public {
        uint256 first = rules.storeCount();
        assertLt(first, 14);
        for (uint256 n = first + 1; n <= 16; n++) {
            address source = address(store);
            if (n == 16) {
                vm.expectRevert(abi.encodeWithSelector(WorkRules.InvalidStore.selector, source));
            }
            rules.addStore(source, source.codehash);
            assertEq(rules.storeCount(), n < 16 ? n : 15);
        }
    }

    /// A license text is a file of at most `MAX_LICENSE_TEXT_CHUNKS` (16) chunks. A file of 17
    /// chunks is `InvalidLicense` (WS-9).
    function test_SetLicense_LongestLicenseText() public {
        MediaFile[] memory media = _single(1);
        PackageItem memory item = _item(1, media);
        item.license = License("MIT", mitText);
        uint256 id = _mintItem(stream, item);
        facts.open(address(stream), id, item, media);
        for (uint256 n = 15; n <= 17; n++) {
            bytes32 textId = store.registerManifest(
                new bytes32[](n), n * 24575, 0, "text/plain", bytes32(uint256(1))
            );
            vm.prank(address(rules));
            if (n == 17) vm.expectRevert(IWorkFacts.InvalidLicense.selector);
            facts.setLicense(address(stream), id, License("MIT", textId));
            if (n < 17) assertEq(facts.factsOf(address(stream), id).licenseTextFileId, textId);
        }
    }
}
