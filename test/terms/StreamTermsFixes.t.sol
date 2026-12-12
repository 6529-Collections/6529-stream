// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.24;

import { Splits } from "src/economics/Splits.sol";
import { Slots } from "src/interfaces/core/CoreTypes.sol";
import { ITerms } from "src/interfaces/core/ITerms.sol";
import { IIndependentStreamRegistry } from "src/interfaces/IIndependentStreamRegistry.sol";
import { StreamTerms } from "src/terms/StreamTerms.sol";
import { IndSale, IndependentStreamFixture } from "../independent/IndependentStreamFixture.sol";

/// @dev An Independent Stream module that lists whatever pair it is told, true or not.
contract LyingGate {
    mapping(address token => IIndependentStreamRegistry.Entry) internal _entries;

    function list(address token, IIndependentStreamRegistry.Form form, address partner) external {
        _entries[token].form = form;
        _entries[token].partner = partner;
    }

    function entry(address token) external view returns (IIndependentStreamRegistry.Entry memory) {
        return _entries[token];
    }

    /// @dev Lists `token` as active with `feeShare`.
    function setShare(address token, uint32 feeShare) external {
        _entries[token].feeShare = feeShare;
        _entries[token].status = IIndependentStreamRegistry.Status.ACTIVE;
    }

    function feeShareOf(address token) external view returns (uint32) {
        return _entries[token].feeShare;
    }
}

/// @notice `StreamTerms` pairs an Independent Stream token with its editions through the
///         Independent Stream module, without a network call per pair (review C L-4): a master's
///         rate change reaches its edition.
contract StreamTermsFixesTest is IndependentStreamFixture {
    StreamTerms internal streamTerms;
    IndSale internal editionSale;

    function setUp() public override {
        super.setUp();
        streamTerms = new StreamTerms(
            address(manager),
            address(ledger),
            address(stream),
            address(editions),
            address(indDirectory)
        );
        indDirectory.setModuleDelay(0);
        indDirectory.proposeModule(Slots.INDEPENDENT_TERMS, address(streamTerms));
        indDirectory.activateModule(Slots.INDEPENDENT_TERMS);
        editionSale = new IndSale();
        registry.setAdapter(address(editionSale), IIndependentStreamRegistry.Form.ERC1155, true);
    }

    function test_IndependentPair_IsKnownWithoutAPairingCall() public view {
        assertEq(streamTerms.editionsOf(address(fStream)), address(fEditions));
        assertEq(streamTerms.tokenOfEditions(address(fEditions)), address(fStream));
        assertEq(streamTerms.editionsOf(address(fEditions)), address(0));
        assertEq(streamTerms.tokenOfEditions(address(fStream)), address(0));
        // 6529 Stream keeps its own pairing.
        assertEq(streamTerms.editionsOf(address(stream)), address(editions));
    }

    function test_IndependentPair_AMastersRateChangeReachesItsEdition() public {
        uint256 id = _fedMint(1);
        editionSale.createEdition(address(fEditions), id, 0, address(0xFEE), RATE);
        vm.prank(address(records)); // the Independent Stream RECORDS module
        streamTerms.setRoyaltyRate(address(fStream), id, 7_000);
        assertEq(fStream.workOf(id).royaltyRate, 7_000);
        assertEq(fEditions.editionOf(id).royaltyRate, 7_000);
    }

    /// @dev While the directory's INDEPENDENT_STREAM slot is empty the partner of an Independent
    ///      Stream token cannot be read. A rate change then reverts, and neither the master nor
    ///      its edition moves. With the module back in the slot both take the new rate. The view
    ///      keeps its answer for an empty slot: zero.
    function test_IndependentPair_ARateChangeRevertsWhileThePairingCannotBeRead() public {
        uint256 id = _fedMint(1);
        editionSale.createEdition(address(fEditions), id, 0, address(0xFEE), RATE);
        uint24 masterRate = fStream.workOf(id).royaltyRate;
        assertEq(fEditions.editionOf(id).royaltyRate, RATE);

        indDirectory.removeModule(Slots.INDEPENDENT_STREAM);
        assertEq(indDirectory.moduleOf(Slots.INDEPENDENT_STREAM), address(0));
        assertEq(streamTerms.editionsOf(address(fStream)), address(0), "the view answers zero");
        vm.prank(address(records));
        vm.expectRevert(
            abi.encodeWithSelector(
                StreamTerms.IndependentStreamModuleMissing.selector, address(fStream)
            )
        );
        streamTerms.setRoyaltyRate(address(fStream), id, 7_000);
        assertEq(fStream.workOf(id).royaltyRate, masterRate, "the master keeps its rate");
        assertEq(fEditions.editionOf(id).royaltyRate, RATE, "the edition keeps its rate");

        indDirectory.proposeModule(Slots.INDEPENDENT_STREAM, address(registry));
        indDirectory.activateModule(Slots.INDEPENDENT_STREAM);
        vm.prank(address(records));
        streamTerms.setRoyaltyRate(address(fStream), id, 7_000);
        assertEq(fStream.workOf(id).royaltyRate, 7_000);
        assertEq(fEditions.editionOf(id).royaltyRate, 7_000);
    }

    /// @dev A pair the network set in this module is read from it, so its rate change needs no
    ///      Independent Stream module: with the slot empty, master and edition still move
    ///      together.
    function test_IndependentPair_APairTheNetworkSetIsFollowedWithTheSlotEmpty() public {
        uint256 id = _fedMint(1);
        editionSale.createEdition(address(fEditions), id, 0, address(0xFEE), RATE);
        streamTerms.setEditions(address(fStream), address(fEditions));
        indDirectory.removeModule(Slots.INDEPENDENT_STREAM);
        vm.prank(address(records));
        streamTerms.setRoyaltyRate(address(fStream), id, 7_000);
        assertEq(fStream.workOf(id).royaltyRate, 7_000);
        assertEq(fEditions.editionOf(id).royaltyRate, 7_000);
    }

    /// @dev `lowerFeeShare` reads the module's share for an Independent Stream token, and finds
    ///      the token's edition, through the same slot: while it is empty the call reverts with
    ///      the same error, for the token and for its editions contract, and no receiver moves.
    function test_IndependentPair_LowerFeeShareRevertsWhileTheListingCannotBeRead() public {
        uint256 id = _fedMint(1);
        editionSale.createEdition(address(fEditions), id, 0, address(0xFEE), RATE);
        address receiver = fStream.workOf(id).royaltyReceiver;
        indDirectory.removeModule(Slots.INDEPENDENT_STREAM);

        vm.expectRevert(
            abi.encodeWithSelector(
                StreamTerms.IndependentStreamModuleMissing.selector, address(fStream)
            )
        );
        streamTerms.lowerFeeShare(address(fStream), id, artist, address(sink), SHARE, 0);
        vm.expectRevert(
            abi.encodeWithSelector(
                StreamTerms.IndependentStreamModuleMissing.selector, address(fEditions)
            )
        );
        streamTerms.lowerFeeShare(address(fEditions), id, artist, address(sink), SHARE, 0);
        assertEq(fStream.workOf(id).royaltyReceiver, receiver);
        assertEq(fEditions.editionOf(id).royaltyReceiver, address(0xFEE));
    }

    /// @dev A partner counts only if the editions contract names the token as its `stream()`:
    ///      an Independent Stream module that lists 6529 Stream Editions as another token's
    ///      partner gives that token's RECORDS module no reach into 6529 Stream Editions.
    function test_IndependentPair_AListedPartnerThatNamesAnotherTokenIsNotAPair() public {
        uint256 id = _fedMint(1);
        LyingGate gate = new LyingGate();
        indDirectory.proposeModule(Slots.INDEPENDENT_STREAM, address(gate));
        indDirectory.activateModule(Slots.INDEPENDENT_STREAM);

        gate.list(address(fStream), IIndependentStreamRegistry.Form.ERC721, address(editions));
        assertEq(streamTerms.editionsOf(address(fStream)), address(0), "another token's editions");
        // The rate change stays on the token: no call reaches 6529 Stream Editions.
        vm.expectCall(address(editions), abi.encodeWithSelector(editions.setRoyalty.selector), 0);
        vm.prank(address(records));
        streamTerms.setRoyaltyRate(address(fStream), id, 7_000);
        assertEq(fStream.workOf(id).royaltyRate, 7_000);

        // The mirror: an editions contract listed with a token it does not name.
        gate.list(address(fEditions), IIndependentStreamRegistry.Form.ERC1155, address(stream));
        assertEq(streamTerms.tokenOfEditions(address(fEditions)), address(0), "not its token");

        // A true pair is still known both ways.
        gate.list(address(fStream), IIndependentStreamRegistry.Form.ERC721, address(fEditions));
        gate.list(address(fEditions), IIndependentStreamRegistry.Form.ERC1155, address(fStream));
        assertEq(streamTerms.editionsOf(address(fStream)), address(fEditions));
        assertEq(streamTerms.tokenOfEditions(address(fEditions)), address(fStream));
    }

    /// @dev Only a listing of form ERC1155 names the token an editions contract belongs to.
    function test_IndependentPair_OnlyAnErc1155ListingNamesTheTokenOfEditions() public {
        LyingGate gate = new LyingGate();
        indDirectory.proposeModule(Slots.INDEPENDENT_STREAM, address(gate));
        indDirectory.activateModule(Slots.INDEPENDENT_STREAM);
        gate.list(address(fEditions), IIndependentStreamRegistry.Form.PAIR, address(fStream));
        assertEq(streamTerms.tokenOfEditions(address(fEditions)), address(0));
    }

    /// @dev The royalty vault of (artist, network fee vault) at `share`.
    function _receiverAt(uint32 share) internal view returns (address) {
        return ledger.walletFor(Splits.royaltyPayees(artist, address(sink), share), bytes32(0));
    }

    /// @dev An edition of work `id` whose royalty vault pays the network `SHARE`.
    function _editionAtShare() internal returns (uint256 id) {
        id = _fedMint(1);
        ledger.createWallet(Splits.royaltyPayees(artist, address(sink), SHARE), bytes32(0));
        editionSale.createEdition(address(fEditions), id, 0, _receiverAt(SHARE), RATE);
    }

    /// @dev An editions contract has its own listing and its own share. The new share of one of
    ///      its editions may not exceed that share, whatever the share of its 1/1 contract.
    function test_LowerFeeShare_AnEditionIsBoundByItsOwnContractsShare() public {
        uint256 id = _editionAtShare();
        registry.lowerFeeShare(address(fEditions), 1_000);
        assertEq(registry.feeShareOf(address(fEditions)), 1_000, "the editions contract's share");
        assertEq(registry.feeShareOf(address(fStream)), SHARE, "the 1/1 contract's share");

        vm.expectRevert(ITerms.InvalidFeeShare.selector);
        streamTerms.lowerFeeShare(address(fEditions), id, artist, address(sink), SHARE, 9_000);
        vm.expectRevert(ITerms.InvalidFeeShare.selector);
        streamTerms.lowerFeeShare(address(fEditions), id, artist, address(sink), SHARE, 1_001);
        assertEq(fEditions.editionOf(id).royaltyReceiver, _receiverAt(SHARE), "unchanged");

        streamTerms.lowerFeeShare(address(fEditions), id, artist, address(sink), SHARE, 1_000);
        assertEq(fEditions.editionOf(id).royaltyReceiver, _receiverAt(1_000));
    }

    /// @dev The share of the 1/1 contract does not bound an edition: with the 1/1 contract's
    ///      share lowered, an edition still takes any share up to its own contract's.
    function test_LowerFeeShare_AnEditionIsNotBoundByItsMastersShare() public {
        uint256 id = _editionAtShare();
        registry.lowerFeeShare(address(fStream), 1_000);
        assertEq(registry.feeShareOf(address(fEditions)), SHARE, "the editions contract's share");

        streamTerms.lowerFeeShare(address(fEditions), id, artist, address(sink), SHARE, 5_000);
        assertEq(fEditions.editionOf(id).royaltyReceiver, _receiverAt(5_000));
    }

    /// @dev An editions contract the module does not list, which the network paired with
    ///      `setEditions`, has no share of its own: the share of its 1/1 contract bounds it.
    function test_LowerFeeShare_AnUnlistedEditionsContractIsBoundByItsMastersShare() public {
        uint256 id = _editionAtShare();
        LyingGate gate = new LyingGate();
        indDirectory.proposeModule(Slots.INDEPENDENT_STREAM, address(gate));
        indDirectory.activateModule(Slots.INDEPENDENT_STREAM);
        gate.setShare(address(fStream), 6_000);
        streamTerms.setEditions(address(fStream), address(fEditions));
        assertEq(streamTerms.tokenOfEditions(address(fEditions)), address(fStream), "paired here");
        assertEq(gate.feeShareOf(address(fEditions)), 0, "no listing, no share of its own");

        vm.expectRevert(ITerms.InvalidFeeShare.selector);
        streamTerms.lowerFeeShare(address(fEditions), id, artist, address(sink), SHARE, 6_001);
        assertEq(fEditions.editionOf(id).royaltyReceiver, _receiverAt(SHARE), "unchanged");

        streamTerms.lowerFeeShare(address(fEditions), id, artist, address(sink), SHARE, 6_000);
        assertEq(fEditions.editionOf(id).royaltyReceiver, _receiverAt(6_000));
    }
}
