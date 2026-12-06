// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.24;

import { IContentStore } from "src/interfaces/IContentStore.sol";
import { MintFacts } from "src/interfaces/core/CoreTypes.sol";
import { IEditions } from "src/interfaces/core/IEditions.sol";
import { ILocators } from "src/interfaces/core/ILocators.sol";
import { IStream } from "src/interfaces/core/IStream.sol";
import { IWorkFacts } from "src/interfaces/core/IWorkFacts.sol";
import { IWorkRules } from "src/interfaces/core/IWorkRules.sol";
import { IWorkDelivery } from "src/interfaces/IWorkDelivery.sol";
import { ISplitWallet } from "src/economics/interfaces/ISplitWallet.sol";
import { FileRole, Locator, LocatorKind, MediaFile } from "src/interfaces/types/ContentTypes.sol";
import { Limits } from "src/interfaces/types/Limits.sol";
import { License, PackageItem, Party, PartyRole } from "src/interfaces/types/PackageTypes.sol";
import { StreamHashing } from "src/interfaces/types/StreamHashing.sol";
import { ContentAddresses as CA } from "test/helpers/ContentAddresses.sol";
import { MockSale } from "test/mocks/core/CoreMocks.sol";
import { RulesFixture } from "./RulesFixture.sol";

/// @notice PROP-GAS-7 for a work's own calls: each of them, at every bound the contracts set on
///         its input at once, fits the EIP-7825 transaction cap of 16,777,216 gas in Prague gas,
///         with the intrinsic and calldata gas added. Each call is measured with cold storage,
///         and a fixed surcharge stands in for cold accounts (`_measure`). The parties
///         sign with keys: an ERC-1271 wallet's own check has no bound a contract here sets.
contract WorkGasCapTest is RulesFixture {
    uint256 internal constant TX_GAS_CAP = 16_777_216;
    /// @dev What reaching an account cold costs over reaching it warm (EIP-2929: 2,600 - 100).
    uint256 internal constant COLD_ACCOUNT_SURCHARGE = 2_500;
    /// @dev The contracts `_measure` cools.
    uint256 internal constant FIXTURE_CONTRACTS = 11;
    uint256 internal constant FIRST_KEY = 0x6529_0000;

    address internal s;
    uint64 internal deadline;

    function setUp() public override {
        super.setUp();
        s = address(stream);
        deadline = uint64(block.timestamp + 1 days);
    }

    // ---------------------------------------------------------------------------- helpers

    /// @dev One call of `data` to `target` by `caller`, with the storage of every contract of
    ///      the fixture cold. `vm.cool` cools storage only: an account the test touched earlier
    ///      stays warm. So the figure adds `COLD_ACCOUNT_SURCHARGE` for each fixture contract
    ///      and each of the `Limits.MAX_PARTIES` party wallets, whether or not the call reaches
    ///      it: no less than those accounts cost a transaction that reaches them cold. Any
    ///      other account is priced as the test left it.
    function _measure(address caller, address target, bytes memory data)
        internal
        returns (uint256 used)
    {
        vm.cool(address(stream));
        vm.cool(address(editions));
        vm.cool(address(facts));
        vm.cool(address(rules));
        vm.cool(address(delivery));
        vm.cool(address(store));
        vm.cool(address(directory));
        vm.cool(address(signers));
        vm.cool(address(streamTerms));
        vm.cool(address(manager));
        vm.cool(address(sale));
        vm.prank(caller);
        uint256 before = gasleft();
        (bool ok,) = target.call(data);
        used = before - gasleft();
        assertTrue(ok, "measured call reverted");
        used += COLD_ACCOUNT_SURCHARGE * (FIXTURE_CONTRACTS + Limits.MAX_PARTIES);
    }

    /// @dev Intrinsic plus calldata plus execution, with the EIP-7623 calldata floor.
    function _txGas(bytes memory data, uint256 execution) internal pure returns (uint256) {
        uint256 tokens;
        for (uint256 i; i < data.length; ++i) {
            tokens += data[i] == 0 ? 1 : 4;
        }
        uint256 standard = 21_000 + 4 * tokens + execution;
        uint256 floor = 21_000 + 10 * tokens;
        return standard > floor ? standard : floor;
    }

    function _fitsTheCap(string memory what, bytes memory data, uint256 used) internal {
        uint256 total = _txGas(data, used);
        emit log_named_uint(string.concat(what, ", execution"), used);
        emit log_named_uint(string.concat(what, ", whole transaction"), total);
        assertLt(total, TX_GAS_CAP, what);
    }

    /// @dev A license ID of `Limits.MAX_LICENSE_ID_BYTES` bytes.
    function _longestLicenseId(bytes1 fill) internal pure returns (string memory) {
        bytes memory id = new bytes(Limits.MAX_LICENSE_ID_BYTES);
        for (uint256 i; i < id.length; ++i) {
            id[i] = fill;
        }
        return string(id);
    }

    /// @dev A stored license text of `facts.MAX_LICENSE_TEXT_CHUNKS()` full chunks.
    function _longestLicenseText() internal returns (bytes32 fileId) {
        uint256 count = facts.MAX_LICENSE_TEXT_CHUNKS();
        uint256 size = store.CHUNK_SIZE();
        bytes32[] memory hashes = new bytes32[](count);
        bytes[] memory chunks = new bytes[](count);
        for (uint256 i; i < count; ++i) {
            chunks[i] = new bytes(size);
            chunks[i][0] = bytes1(uint8(i + 1));
            hashes[i] = keccak256(chunks[i]);
        }
        fileId = store.registerManifest(
            hashes,
            count * size,
            uint8(IContentStore.Encoding.Identity),
            "text/plain",
            keccak256("the digest is not recomputed on chain")
        );
        for (uint256 i; i < count; ++i) {
            store.writeChunk(chunks[i]);
        }
        assertTrue(store.isComplete(fileId));
    }

    /// @dev An item at every bound `IWorkFacts.open` reads: `Limits.MAX_MEDIA_FILES` media
    ///      files, `Limits.MAX_PARTIES` parties and payees, and the longest license ID. Each
    ///      party is its own account with one wallet, the key `FIRST_KEY + i`.
    function _widestItem(uint256 salt)
        internal
        returns (PackageItem memory item, MediaFile[] memory media)
    {
        media = new MediaFile[](Limits.MAX_MEDIA_FILES);
        media[0] = _mediaFile(salt, FileRole.PRIMARY, true);
        for (uint256 i = 1; i < media.length; ++i) {
            media[i] = _mediaFile(salt + (i << 32), FileRole.AUXILIARY, true);
        }
        item = _item(salt, media);
        uint256 n = Limits.MAX_PARTIES;
        item.parties = new Party[](n);
        item.payees = new ISplitWallet.Payee[](n);
        for (uint256 i; i < n; ++i) {
            address account = vm.addr(FIRST_KEY + i);
            signers.setWallet(uint160(account), account, true);
            item.parties[i] =
                Party(account, i == 0 ? uint8(PartyRole.ARTIST) : uint8(PartyRole.COLLABORATOR));
            item.payees[i] = ISplitWallet.Payee(uint160(account), address(0), 6_250);
        }
        item.license = License(_longestLicenseId("A"), mitText);
    }

    function _mintFacts(PackageItem memory item) internal pure returns (MintFacts memory f) {
        f.itemHash = StreamHashing.itemHash(item);
        f.contentHash = item.contentHash;
        f.artistId = uint160(item.parties[0].account);
        f.collectionId = item.collectionId;
        f.royaltyReceiver = address(0xFEE);
        f.royaltyRate = 6529;
        f.mediaHash = item.mediaHash;
        f.recordFileId = item.recordFileId;
        f.seller = address(0x5E11);
    }

    /// @dev Mints the widest item into the sale contract's custody and opens its record.
    function _widestWork(uint256 salt)
        internal
        returns (uint256 id, PackageItem memory item, MediaFile[] memory media)
    {
        (item, media) = _widestItem(salt);
        id = sale.mint(s, _mintFacts(item));
        facts.open(s, id, item, media);
    }

    function _consents(bytes32 structHash) internal view returns (bytes[] memory sigs) {
        sigs = new bytes[](Limits.MAX_PARTIES);
        for (uint256 i; i < sigs.length; ++i) {
            sigs[i] = _sign(FIRST_KEY + i, structHash);
        }
    }

    function _ipfs(uint256 i) internal pure returns (Locator memory) {
        return Locator(LocatorKind.IPFS, CA.ipfs(vm.toString(i)));
    }

    // ------------------------------------------------------------------------------ tests

    /// @dev `IStream.mint` has no loop: the widest mint writes the seed word too, to an
    ///      account that holds no token yet.
    function test_txCap_mint() public {
        (PackageItem memory item,) = _widestItem(1);
        MintFacts memory f = _mintFacts(item);
        f.seed = keccak256("seed");
        f.seedPolicy = 2;
        f.kind = 1;
        bytes memory data = abi.encodeCall(MockSale.mintTo, (s, makeAddr("first token"), f));
        _fitsTheCap("mint", data, _measure(address(this), address(sale), data));
        assertEq(stream.workOf(1).seed, f.seed);
    }

    /// @dev `IWorkFacts.open` with 32 media files, 16 parties and payees and a 64-byte license
    ///      ID: one content-store read and one stored entry per file.
    function test_txCap_openRecordAtEveryBound() public {
        (PackageItem memory item, MediaFile[] memory media) = _widestItem(1);
        uint256 id = sale.mint(s, _mintFacts(item));
        bytes memory data = abi.encodeCall(IWorkFacts.open, (s, id, item, media));
        uint256 used = _measure(stranger, address(facts), data);
        _fitsTheCap("open", data, used);
        // The ceiling `Limits` quotes for an open at every bound, the surcharge included.
        assertLt(used, 2_000_000, "open at every bound, execution");
        assertEq(facts.factsOf(s, id).media.length, Limits.MAX_MEDIA_FILES);
    }

    /// @dev `IWorkRules.relicense` of a finalized work with 16 consents, to the longest license
    ///      ID and a license text of 16 full chunks, whose completeness the call reads.
    function test_txCap_relicenseWithSixteenConsents() public {
        (uint256 id, PackageItem memory item,) = _widestWork(1);
        bytes32 state = _state(id);
        vm.prank(item.parties[0].account);
        rules.finalize(s, id, state);
        License memory next = License(_longestLicenseId("B"), _longestLicenseText());
        state = _state(id);
        bytes32 structHash = keccak256(
            abi.encode(
                rules.RELICENSE_TYPEHASH(),
                s,
                id,
                StreamHashing.licenseKey(next.spdxId),
                next.textFileId,
                state,
                deadline
            )
        );
        bytes memory data = abi.encodeCall(
            IWorkRules.relicense, (s, id, next, item, state, deadline, _consents(structHash))
        );
        _fitsTheCap("relicense", data, _measure(address(this), address(rules), data));
        assertEq(facts.factsOf(s, id).licenseTextFileId, next.textFileId);
    }

    /// @dev `IWorkDelivery.addLocator` with the longest URI the delivery contract accepts, a
    ///      66-byte `ipfs://` address, as the file's sixteenth locator on the widest work.
    function test_txCap_addTheLongestLocator() public {
        (uint256 id, PackageItem memory item, MediaFile[] memory media) = _widestWork(1);
        bytes32 file = media[media.length - 1].fileId;
        uint256 half = Limits.MAX_LOCATORS_PER_FILE / 2;
        for (uint256 i; i < half; ++i) {
            vm.prank(item.parties[0].account);
            delivery.addLocator(s, id, file, _ipfs(i));
        }
        bytes32 state = _state(id);
        vm.prank(item.parties[0].account);
        rules.finalize(s, id, state);
        for (uint256 i = half; i < Limits.MAX_LOCATORS_PER_FILE - 1; ++i) {
            delivery.addLocator(s, id, file, _ipfs(i));
        }
        Locator memory last = _ipfs(Limits.MAX_LOCATORS_PER_FILE);
        assertEq(bytes(last.uri).length, 66);
        bytes memory data = abi.encodeCall(IWorkDelivery.addLocator, (s, id, file, last));
        _fitsTheCap("addLocator", data, _measure(address(this), address(delivery), data));
        assertEq(delivery.locators(s, id, file).length, Limits.MAX_LOCATORS_PER_FILE);
    }

    /// @dev `ILocators.preferredLocator` over a file with 16 locators, none of the kind the
    ///      collection or the token prefers and all but the last dead: both kind scans pass
    ///      every locator and the search for the first live one walks to the end.
    function test_txCap_preferredLocatorScansEveryLocator() public {
        (uint256 id, PackageItem memory item, MediaFile[] memory media) = _widestWork(1);
        bytes32 file = media[media.length - 1].fileId;
        uint256 most = Limits.MAX_LOCATORS_PER_FILE;
        for (uint256 i; i < most / 2; ++i) {
            vm.prank(item.parties[0].account);
            delivery.addLocator(s, id, file, _ipfs(i));
        }
        bytes32 state = _state(id);
        vm.prank(item.parties[0].account);
        rules.finalize(s, id, state);
        for (uint256 i = most / 2; i < most; ++i) {
            delivery.addLocator(s, id, file, _ipfs(i));
        }
        for (uint256 i; i < most - 1; ++i) {
            delivery.markLocatorDead(s, id, file, i);
        }
        delivery.setCollectionPreferredKind(s, 1, LocatorKind.ARWEAVE);
        delivery.setPreferredKind(s, LocatorKind.ARWEAVE);
        bytes memory data = abi.encodeCall(ILocators.preferredLocator, (s, id, file));
        uint256 used = _measure(stranger, address(delivery), data);
        _fitsTheCap("preferredLocator", data, used);
        (ILocators.Location memory l, uint256 index) =
            ILocators(address(delivery)).preferredLocator(s, id, file);
        assertEq(index, most - 1);
        assertEq(l.uri, _ipfs(most - 1).uri);
    }

    /// @dev `IEditions.create` has no loop: one edition with a royalty receiver and a cap.
    function test_txCap_createEdition() public {
        (uint256 id,,) = _widestWork(1);
        bytes memory data = abi.encodeCall(
            MockSale.createEdition, (address(editions), id, 1_000, address(0xFEE), 6529)
        );
        _fitsTheCap("createEdition", data, _measure(address(this), address(sale), data));
        assertEq(IEditions(address(editions)).editionOf(id).minter, address(sale));
        assertEq(IStream(s).ownerOf(id), address(sale));
    }
}
