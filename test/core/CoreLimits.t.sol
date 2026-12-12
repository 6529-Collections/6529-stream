// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.37;

import { EditionRules } from "src/editions/EditionRules.sol";
import { IContentStore } from "src/interfaces/IContentStore.sol";
import { MintFacts, Outcome, Slots } from "src/interfaces/core/CoreTypes.sol";
import { IEditions } from "src/interfaces/core/IEditions.sol";
import { IModuleSlots } from "src/interfaces/core/IModules.sol";
import { IStream } from "src/interfaces/core/IStream.sol";
import { EditionTerms } from "src/interfaces/types/PackageTypes.sol";
import { SpdxId } from "src/stream/SpdxId.sol";
import { CoreFixture } from "../mocks/core/CoreFixture.sol";
import { MockSale } from "../mocks/core/CoreMocks.sol";

/// @notice The permanent tokens one step below, at and one step above each limit: the second a
///         minter or a module is ready, the rescue and rebind delays, the largest artist ID and
///         royalty rate of a mint, an edition's seal and maximum, and three 64-byte bounds. The
///         last test pins one behavior as built.
contract CoreLimitsTest is CoreFixture {
    /// A minter counts, and a proposed module activates, from the second its `moduleDelay` ends
    /// and not one second before. Setting the delay to zero afterwards moves neither time (AUC-1,
    /// AUC-54).
    function test_ModuleDelay_AMinterAndAModuleAreReadyAtTheTimeFixedWhenAdded() public {
        MockSale m = new MockSale();
        stream.addMinter(address(m));
        stream.proposeModule(Slots.TERMS, address(m));
        uint256 ready = block.timestamp + stream.moduleDelay();
        stream.setModuleDelay(0);
        for (uint256 i; i < 3; i++) {
            uint256 s = vm.snapshotState();
            vm.warp(ready - 1 + i);
            assertEq(stream.isMinter(address(m)), i > 0);
            if (i == 0) {
                vm.expectRevert(
                    abi.encodeWithSelector(IModuleSlots.ModuleNotReady.selector, Slots.TERMS)
                );
            }
            stream.activateModule(Slots.TERMS);
            assertEq(stream.moduleOf(Slots.TERMS), i == 0 ? address(terms) : address(m));
            assertTrue(vm.revertToState(s));
        }
    }

    /// `rescue` and `rebind` are refused one second before `rescueDelay` and `rebindDelay` have
    /// passed since the minter's removal, and succeed from that second (AUC-35, ED-30).
    function test_RescueAndRebind_OpenWhenTheirDelaysEnd() public {
        uint256 id = _mint(1);
        sale.createEdition(address(editions), id, 10, address(0), 0);
        MockSale other = new MockSale();
        editions.setModuleDelay(0);
        editions.addMinter(address(other));
        editions.removeMinter(address(sale));
        stream.removeMinter(address(sale));
        uint256 since = block.timestamp;
        for (uint256 i; i < 3; i++) {
            uint256 s = vm.snapshotState();
            vm.warp(since + stream.rescueDelay() - 1 + i);
            if (i == 0) vm.expectRevert(abi.encodeWithSelector(IStream.NotRescuable.selector, id));
            stream.rescue(id, collector);
            assertEq(stream.ownerOf(id), i == 0 ? address(sale) : collector);
            vm.warp(since + editions.rebindDelay() - 1 + i);
            if (i == 0) {
                vm.expectRevert(abi.encodeWithSelector(IEditions.NotRebindable.selector, id));
            }
            editions.rebind(id, address(other));
            assertEq(editions.editionOf(id).minter, i == 0 ? address(sale) : address(other));
            assertTrue(vm.revertToState(s));
        }
    }

    /// A mint takes an artist ID of up to 160 bits and a royalty rate of up to 100,000. One more
    /// of either is `InvalidMint` (AUC-2).
    function test_Mint_LargestArtistIdAndRoyaltyRate() public {
        for (uint256 i; i < 3; i++) {
            MintFacts memory f = _facts(i + 1);
            f.artistId = uint256(type(uint160).max) - 1 + i;
            if (i == 2) vm.expectRevert(IStream.InvalidMint.selector);
            uint256 id = sale.mint(address(stream), f);
            if (i != 2) assertEq(stream.workOf(id).artistId, f.artistId);
            f = _facts(i + 11);
            f.royaltyRate = uint24(99999 + i);
            if (i == 2) vm.expectRevert(IStream.InvalidMint.selector);
            id = sale.mint(address(stream), f);
            if (i != 2) assertEq(stream.workOf(id).royaltyRate, f.royaltyRate);
        }
    }

    /// With 4 copies minted of at most 10, a seal at 4 to 10 succeeds and a seal at 3 or 11 is
    /// `InvalidSeal`. A mint that reaches the maximum succeeds, and one copy more is
    /// `SupplyExceeded` (ED-6, ED-25).
    function test_Seal_FromTheCopiesMintedToTheMaximum() public {
        uint256 id = _mint(1);
        sale.createEdition(address(editions), id, 10, address(0), 0);
        sale.mintEdition(address(editions), collector, id, 4, 0);
        for (uint256 n = 3; n <= 11; n++) {
            if (n > 5 && n < 9) continue;
            uint256 s = vm.snapshotState();
            if (n < 4 || n > 10) {
                vm.expectRevert(abi.encodeWithSelector(IEditions.InvalidSeal.selector, id));
            }
            sale.seal(address(editions), id, uint40(n));
            assertEq(editions.editionOf(id).supplySealed, n >= 4 && n <= 10);
            assertTrue(vm.revertToState(s));
        }
        for (uint256 n = 5; n <= 7; n++) {
            uint256 s = vm.snapshotState();
            if (n == 7) {
                vm.expectRevert(abi.encodeWithSelector(IEditions.SupplyExceeded.selector, id));
            }
            sale.mintEdition(address(editions), collector, id, n, 0);
            assertEq(editions.editionOf(id).minted, n == 7 ? 4 : 4 + n);
            assertTrue(vm.revertToState(s));
        }
    }

    /// @dev `EditionRules.isValid` takes calldata, so the test calls it through this contract.
    function accepts(EditionTerms calldata t) external pure returns (bool) {
        return EditionRules.isValid(t);
    }

    /// Three bounds of 64 bytes: `SpdxId.isValid` accepts an identifier of 1 to 64 bytes, the
    /// content store a MIME type of up to `MAX_MIME_LENGTH` bytes, and `EditionRules.isValid`
    /// edition params of up to 64 bytes (ED-4). One byte more is refused.
    function test_SixtyFourBytes_LicenseIdMimeTypeAndEditionParams() public {
        for (uint256 n; n <= 65; n++) {
            if (n > 2 && n < 63) continue;
            bytes memory label = new bytes(n);
            for (uint256 i; i < n; i++) {
                label[i] = "a";
            }
            assertEq(SpdxId.isValid(string(label)), n > 0 && n <= 64);
            if (n < 63) continue;
            label[1] = "/";
            if (n > 64) vm.expectRevert(IContentStore.ContentMimeInvalid.selector);
            bytes32 id =
                store.registerManifest(new bytes32[](1), 1, 0, string(label), bytes32(uint256(1)));
            if (n <= 64) assertEq(bytes(store.fileInfo(id).mimeType).length, n);
            EditionTerms memory e;
            e.saleKind = bytes32(uint256(1));
            e.params = label;
            assertEq(this.accepts(e), n <= 64);
        }
    }

    // ----------------------------------------------------------------------------------- as built

    /// As built, `recordPrimarySale` logs the buyer and the price the minter states and checks
    /// neither. A minter records SOLD with a zero buyer and a zero price, and the token stays with
    /// the minter (AUC-8).
    function test_RecordPrimarySale_TheLoggedBuyerCanBeZero() public {
        uint256 id = _mint(1);
        vm.expectEmit(address(stream));
        emit IStream.PrimarySale(id, Outcome.SOLD, address(0), 0);
        sale.record(address(stream), id, true, address(0), 0);
        assertEq(uint8(stream.workOf(id).outcome), uint8(Outcome.SOLD));
        assertEq(stream.ownerOf(id), address(sale));
    }
}
