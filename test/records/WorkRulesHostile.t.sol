// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.24;

import { Vm } from "forge-std/Vm.sol";
import { IERC4906 } from "@openzeppelin/contracts/interfaces/IERC4906.sol";
import { Facts, Slots, Work } from "src/interfaces/core/CoreTypes.sol";
import { IWorkFacts } from "src/interfaces/core/IWorkFacts.sol";
import { MediaFile } from "src/interfaces/types/ContentTypes.sol";
import { PackageItem } from "src/interfaces/types/PackageTypes.sol";
import { StreamHashing } from "src/interfaces/types/StreamHashing.sol";
import { WorkRules } from "src/records/WorkRules.sol";
import { HostileModule } from "../mocks/core/CoreMocks.sol";
import { RulesFixture } from "./RulesFixture.sol";

/// @notice A token contract the network did not deploy. It answers `StreamWorkFacts6529` and
///         `WorkRules` what the test sets: the item hash and lead artist of its works, the
///         RECORDS module it names, and, as its own TERMS module, the contract it says its
///         editions are.
contract SelfDescribedToken {
    bytes32 internal _itemHash;
    uint160 internal _artistId;
    address internal _records;
    address internal _editions;

    function set(bytes32 itemHash_, uint160 artistId_, address records_, address editions_)
        external
    {
        (_itemHash, _artistId, _records, _editions) = (itemHash_, artistId_, records_, editions_);
    }

    function itemHashOf(uint256) external view returns (bytes32) {
        return _itemHash;
    }

    function ownerOf(uint256) external view returns (address) {
        return address(this);
    }

    function workOf(uint256) external view returns (Work memory w) {
        (w.itemHash, w.artistId) = (_itemHash, _artistId);
    }

    function totalMinted() external pure returns (uint256) {
        return 1_000;
    }

    function moduleOf(bytes32 slot) external view returns (address) {
        if (slot == Slots.RECORDS) return _records;
        return slot == Slots.TERMS ? address(this) : address(0);
    }

    function editionsOf(address) external view returns (address) {
        return _editions;
    }

    function emitMetadataUpdate(uint256, uint256) external { }
}

/// @notice `WorkRules` against hostile neighbours: an accounts module or a TERMS module that
///         reverts, lies or burns its gas. Every failure fails closed: the call reverts and no
///         fact changes; nothing returns a default.
contract WorkRulesHostileTest is RulesFixture {
    address internal s;
    HostileModule internal hostile;

    function setUp() public override {
        super.setUp();
        s = address(stream);
        hostile = new HostileModule();
    }

    function _installAccounts(address module) internal {
        directory.setModuleDelay(0);
        directory.proposeModule(Slots.ACCOUNTS, module);
        directory.activateModule(Slots.ACCOUNTS);
    }

    function test_Hostile_AMissingOrRevertingAccountsModuleStopsEditsOnly() public {
        (uint256 id,,) = _work(stream, 1);
        bytes32 next = _record(2);
        bytes32 state = _state(id);
        bytes32 before = keccak256(abi.encode(facts.factsOf(s, id)));
        directory.removeModule(Slots.ACCOUNTS);
        vm.prank(artist);
        vm.expectRevert();
        rules.setRecord(s, id, next, state);
        // A module with no such function reverts too: no default answer.
        _installAccounts(address(hostile));
        vm.prank(artist);
        vm.expectRevert();
        rules.setRecord(s, id, next, state);
        vm.prank(artist);
        vm.expectRevert();
        rules.finalize(s, id, state);
        assertEq(keccak256(abi.encode(facts.factsOf(s, id))), before);
        // The token still works.
        sale.record(s, id, true, collector, 1);
        sale.send(s, id, collector);
        assertEq(stream.ownerOf(id), collector);
    }

    /// @dev A lying accounts module can make anyone the artist of every work: it can then edit
    ///      and finalize records within what `StreamWorkFacts6529` allows, and nothing more.
    function test_Hostile_ALyingAccountsModuleStaysInsideWhatWorkFactsAllows() public {
        (uint256 id,,) = _work(stream, 1);
        signers.setWallet(uint160(artist), stranger, true);
        bytes32 state = _state(id);
        vm.prank(stranger);
        rules.finalize(s, id, state);
        bytes32 next = _record(2);
        state = _state(id);
        vm.prank(stranger);
        vm.expectRevert(abi.encodeWithSelector(IWorkFacts.WorkIsFinalized.selector, s, id));
        rules.setRecord(s, id, next, state);
        Facts memory f = facts.factsOf(s, id);
        assertTrue(f.finalized);
        assertEq(f.licenseId, "CC0-1.0");
    }

    function test_Hostile_ARevertingTermsModuleStopsRefreshesAndRateChanges() public {
        (uint256 id,,) = _work(stream, 1);
        _install(s, Slots.TERMS, address(hostile));
        bytes32 next = _record(2);
        bytes32 state = _state(id);
        vm.prank(artist);
        vm.expectRevert();
        rules.setRecord(s, id, next, state);
        // Without a TERMS module, edits go on (no edition to refresh).
        stream.removeModule(Slots.TERMS);
        vm.prank(artist);
        rules.setRecord(s, id, next, state);
        assertEq(facts.factsOf(s, id).recordFileId, next);
    }

    function test_Hostile_AGasBurningRendererPinFailsOnlyTokenUri() public {
        (uint256 id,,) = _work(stream, 1);
        hostile.setMode(HostileModule.Mode.BURN_GAS);
        _install(s, Slots.RENDERER, address(hostile));
        bytes32 state = _state(id);
        vm.prank(artist);
        rules.finalize(s, id, state);
        // The pin is the module the token named; it fails only tokenURI.
        assertEq(facts.rendererOf(s, id), address(hostile));
        vm.expectRevert();
        stream.tokenURI{ gas: 1_000_000 }(id);
        assertEq(stream.ownerOf(id), address(sale));
    }

    // ------------------------------------------------- which editions contract is refreshed

    /// @dev A token of its own making with an open record, whose lead artist is `stranger`. It
    ///      names `rules` as its RECORDS module and says `editions_` is its editions contract.
    function _selfDescribed(address editions_)
        internal
        returns (SelfDescribedToken token, bytes32 fileId)
    {
        MediaFile[] memory media = _single(9);
        PackageItem memory item = _item(9, media);
        token = new SelfDescribedToken();
        token.set(StreamHashing.itemHash(item), uint160(stranger), address(rules), editions_);
        signers.setWallet(uint160(stranger), stranger, true);
        facts.open(address(token), 1, item, media);
        fileId = media[0].fileId;
    }

    /// @dev How many ERC-4906 events (single or batch) `emitter` logged.
    function _refreshes(Vm.Log[] memory logs, address emitter) internal pure returns (uint256 n) {
        for (uint256 i; i < logs.length; ++i) {
            bytes32 topic = logs[i].topics[0];
            if (
                logs[i].emitter == emitter
                    && (topic == IERC4906.MetadataUpdate.selector
                        || topic == IERC4906.BatchMetadataUpdate.selector)
            ) ++n;
        }
    }

    /// @dev RND-30: with a token, `WorkRules` refreshes only the editions contract that names
    ///      that token as its `stream()`. 6529 Stream Editions names 6529 Stream, so a change to
    ///      the record of any other token emits nothing on it.
    function test_Refresh_SkipsAnEditionsContractThatNamesAnotherToken() public {
        (SelfDescribedToken token, bytes32 fileId) = _selfDescribed(address(editions));
        assertEq(editions.stream(), s, "6529 Stream Editions names 6529 Stream");

        vm.recordLogs();
        vm.expectEmit(address(rules));
        emit WorkRules.FileStoreSet(address(token), 1, fileId, 0);
        vm.prank(stranger);
        rules.setFileStore(address(token), 1, fileId, 0);
        Vm.Log[] memory logs = vm.getRecordedLogs();
        assertEq(_refreshes(logs, address(editions)), 0, "6529 Stream Editions");
        assertEq(_refreshes(logs, s), 0, "6529 Stream");

        // The delivery contract's refreshes follow the same rule, for one work and for all.
        vm.recordLogs();
        vm.startPrank(address(delivery));
        rules.refreshMetadata(address(token), 1);
        rules.refreshAllMetadata(address(token));
        vm.stopPrank();
        logs = vm.getRecordedLogs();
        assertEq(_refreshes(logs, address(editions)), 0, "6529 Stream Editions, by delivery");
        assertEq(_refreshes(logs, s), 0, "6529 Stream, by delivery");
    }

    /// @dev RND-30: a contract that does not answer `stream()` is no editions contract. A token
    ///      whose TERMS module names 6529 Stream itself as its editions gets no refresh there:
    ///      the call reverts.
    function test_Refresh_RevertsWhenTheNamedEditionsAnswerNoStream() public {
        (SelfDescribedToken token, bytes32 fileId) = _selfDescribed(s);
        vm.prank(stranger);
        vm.expectRevert(bytes(""));
        rules.setFileStore(address(token), 1, fileId, 0);
        vm.prank(address(delivery));
        vm.expectRevert(bytes(""));
        rules.refreshAllMetadata(address(token));
    }

    /// @dev RND-30, the other side: a change to a work of 6529 Stream still refreshes its
    ///      edition in 6529 Stream Editions, which names 6529 Stream.
    function test_Refresh_ReachesTheEditionsContractThatNamesTheToken() public {
        (uint256 id,,) = _work(stream, 1);
        bytes32 state = _state(id);
        vm.expectEmit(s);
        emit IERC4906.MetadataUpdate(id);
        vm.expectEmit(address(editions));
        emit IERC4906.MetadataUpdate(id);
        vm.prank(artist);
        rules.finalize(s, id, state);
    }
}
