// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.24;

import { Splits } from "src/economics/Splits.sol";
import { IndependentStream6529 } from "src/independent/IndependentStream6529.sol";
import { IEnglishAuction } from "src/interfaces/IEnglishAuction.sol";
import { IIndependentStreamRegistry } from "src/interfaces/IIndependentStreamRegistry.sol";
import { PRODUCT_STREAM } from "src/interfaces/types/EconomicsTypes.sol";
import { IndependentIntegrationBase } from "./IndependentIntegrationBase.sol";
import { IntegrationBase } from "./IntegrationBase.sol";

contract CuratedEnglishPrimaryShareTest is IntegrationBase {
    bytes32 private constant TAG = keccak256("6529STREAM_PRIMARY_TERMS_V1");
    address private creator;
    address private collaborator;
    address private buyer;

    function setUp() public override {
        super.setUp();
        creator = _actor("curatedCreator");
        collaborator = _actor("curatedCollaborator");
        buyer = makeAddr("curatedBuyer");
    }

    function test_paidSaleUsesSignedShareAndLeavesRoyaltiesAtProductShare() public {
        Work memory w = _withCollaborator(_work(creator, collectionId), collaborator, 20_000);
        w.item.sale.params = abi.encode(TAG, uint32(60_000), bytes(""));
        Work[] memory works = _one(w);
        bytes32 root = _publish(works);
        (uint256 saleId, uint256 tokenId) = _start(root, works, 0);
        IEnglishAuction.Auction memory a = auction.auction(saleId);
        assertEq(a.feeShare, 60_000);
        assertEq(a.seller, ledger.walletFor(w.item.payees, bytes32(0)));
        uint32 royaltyShare = economics.economics(PRODUCT_STREAM).feeShare;
        address royaltyVault = ledger.walletFor(
            Splits.royaltyPayees(a.seller, networkFee, royaltyShare), bytes32(0)
        );
        (address receiver,) = stream.royaltyInfo(tokenId, 1 ether);
        assertEq(receiver, royaltyVault);

        uint256 price = OPENING_BID + 1;
        uint256 beforeFee = networkFee.balance;
        _ethBid(saleId, buyer, price);
        _settleAtEnd(saleId);
        uint256 creatorSide = price * 40_000 / 100_000;
        assertEq(a.seller.balance, creatorSide);
        assertEq(networkFee.balance - beforeFee, price - creatorSide);
        assertEq(stream.ownerOf(tokenId), buyer);

        _assertCollaboratorCumulative(w, a.seller, creatorSide);
    }

    /// @dev A second receipt to the same vault tests the ledger's cumulative share rounding.
    function _assertCollaboratorCumulative(Work memory w, address seller, uint256 firstCreatorSide)
        private
    {
        Work memory next = _withCollaborator(_work(creator, collectionId), collaborator, 20_000);
        next.item.sale.params = w.item.sale.params;
        Work[] memory nextWorks = _one(next);
        (uint256 nextSale,) = _start(_publish(nextWorks), nextWorks, 0);
        uint256 nextPrice = OPENING_BID + 2;
        _ethBid(nextSale, buyer, nextPrice);
        _settleAtEnd(nextSale);
        uint256 totalCreatorSide = firstCreatorSide + nextPrice * 40_000 / 100_000;
        assertEq(seller.balance, totalCreatorSide);
        ledger.createWallet(w.item.payees, bytes32(0));
        for (uint256 i; i < w.item.payees.length; ++i) {
            uint256 artistId = w.item.payees[i].artistId;
            vm.prank(accounts.payoutAddress(artistId));
            uint256 released = ledger.release(w.item.payees, bytes32(0), address(0), i);
            assertEq(released, Splits.entitlement(totalCreatorSide, w.item.payees[i].share));
        }
        assertLe(seller.balance, w.item.payees.length - 1);
    }

    function test_fullNetworkSharePaysOnlyOnActualSale() public {
        Work memory w = _work(creator, collectionId);
        w.item.sale.params = abi.encode(TAG, uint32(100_000), bytes(""));
        Work[] memory works = _one(w);
        (uint256 saleId, uint256 tokenId) = _start(_publish(works), works, 0);
        address seller = auction.auction(saleId).seller;
        uint256 feeBefore = networkFee.balance;
        _settleAtEnd(saleId);
        assertEq(seller.balance, 0);
        assertEq(networkFee.balance, feeBefore);
        assertEq(stream.ownerOf(tokenId), address(economics.museum()));
    }

    function test_fullNetworkSharePaysWholeRealizedPrice() public {
        Work memory w = _work(creator, collectionId);
        w.item.sale.params = abi.encode(TAG, uint32(100_000), bytes(""));
        Work[] memory works = _one(w);
        (uint256 saleId,) = _start(_publish(works), works, 0);
        address seller = auction.auction(saleId).seller;
        uint256 feeBefore = networkFee.balance;
        _ethBid(saleId, buyer, OPENING_BID);
        _settleAtEnd(saleId);
        assertEq(seller.balance, 0);
        assertEq(networkFee.balance - feeBefore, OPENING_BID);
    }

    function test_saleStarterOpensTaggedWorkAndDeploysOriginalRoyaltyVault() public {
        Work memory w = _withCollaborator(_work(creator, collectionId), collaborator, 20_000);
        w.item.sale.params = abi.encode(TAG, uint32(100_000), bytes(""));
        Work[] memory works = _one(w);
        (uint256 saleId, uint256 tokenId) = _startAndOpen(_publish(works), works, 0);
        address seller = ledger.walletFor(w.item.payees, bytes32(0));
        uint32 royaltyShare = economics.economics(PRODUCT_STREAM).feeShare;
        address royaltyVault =
            ledger.walletFor(Splits.royaltyPayees(seller, networkFee, royaltyShare), bytes32(0));
        assertEq(auction.auction(saleId).feeShare, 100_000);
        assertEq(auction.auction(saleId).seller, seller);
        assertTrue(facts.factsOf(address(stream), tokenId).opened);
        assertTrue(ledger.isWallet(seller));
        assertTrue(ledger.isWallet(royaltyVault));
        (address receiver,) = stream.royaltyInfo(tokenId, 1 ether);
        assertEq(receiver, royaltyVault);
        assertEq(seller.balance, 0);
    }

    function test_legacyCuratedSaleUsesProductShare() public {
        Work memory w = _work(creator, collectionId);
        Work[] memory works = _one(w);
        (uint256 saleId,) = _start(_publish(works), works, 0);
        assertEq(auction.auction(saleId).feeShare, 25_000);
        uint256 feeBefore = networkFee.balance;
        _ethBid(saleId, buyer, OPENING_BID + 1);
        _settleAtEnd(saleId);
        uint256 creatorSide = (OPENING_BID + 1) * 75_000 / 100_000;
        assertEq(networkFee.balance - feeBefore, OPENING_BID + 1 - creatorSide);
    }

    function test_taggedNonemptyAdapterParametersAreRefusedByEnglishAuction() public {
        Work memory w = _work(creator, collectionId);
        w.item.sale.params = abi.encode(TAG, uint32(50_000), hex"01");
        Work[] memory works = _one(w);
        bytes32 root = _publish(works);
        bytes memory request = _mintData(root, works, 0);
        vm.expectRevert(
            abi.encodeWithSelector(IEnglishAuction.InvalidSaleTerms.selector, address(stream), 0)
        );
        auction.start(address(stream), request);
    }

    function test_signedStartWithBidZeroOpeningRequiresOneWei() public {
        (,, uint64 revision) = allowlist.assetConfig(address(0));
        _asNetwork(
            address(allowlist), abi.encodeCall(allowlist.setOpeningBid, (address(0), revision, 0))
        );
        Work memory w = _work(creator, collectionId);
        w.item.sale.params = abi.encode(TAG, uint32(100_000), bytes(""));
        Work[] memory works = _one(w);
        bytes32 root = _publish(works);
        bytes memory request = _mintData(root, works, 0);

        vm.prank(buyer);
        vm.expectRevert(abi.encodeWithSelector(IEnglishAuction.BidTooLow.selector, 1, 0));
        auction.startWithBid{ value: 0 }(address(stream), request, address(0));
        vm.deal(buyer, 1);
        vm.prank(buyer);
        uint256 saleId = auction.startWithBid{ value: 1 }(address(stream), request, address(0));
        assertEq(auction.auction(saleId).bid, 1);
        assertEq(auction.auction(saleId).feeShare, 100_000);
    }

    function test_signedStartWithBidUsesNonzeroOpening() public {
        uint256 opening = OPENING_BID;
        Work memory w = _work(creator, collectionId);
        w.item.sale.params = abi.encode(TAG, uint32(70_000), bytes(""));
        Work[] memory works = _one(w);
        bytes32 root = _publish(works);
        bytes memory request = _mintData(root, works, 0);

        vm.deal(buyer, opening * 2);
        vm.prank(buyer);
        vm.expectRevert(
            abi.encodeWithSelector(IEnglishAuction.BidTooLow.selector, opening, opening - 1)
        );
        auction.startWithBid{ value: opening - 1 }(address(stream), request, address(0));
        vm.prank(buyer);
        uint256 saleId =
            auction.startWithBid{ value: opening }(address(stream), request, address(0));
        assertEq(auction.auction(saleId).bid, opening);
        assertEq(auction.auction(saleId).feeShare, 70_000);
    }

    function testFuzz_paidShareUsesCreatorFloor(uint32 rawShare, uint96 rawPrice) public {
        uint32 share = uint32(bound(rawShare, 25_000, 100_000));
        uint256 price = bound(rawPrice, OPENING_BID, 100 ether);
        Work memory w = _work(creator, collectionId);
        w.item.sale.params = abi.encode(TAG, share, bytes(""));
        Work[] memory works = _one(w);
        (uint256 saleId,) = _start(_publish(works), works, 0);
        address seller = auction.auction(saleId).seller;
        uint256 feeBefore = networkFee.balance;
        _ethBid(saleId, buyer, price);
        _settleAtEnd(saleId);
        uint256 creatorSide = price * (100_000 - share) / 100_000;
        assertEq(seller.balance, creatorSide);
        assertEq(networkFee.balance - feeBefore, price - creatorSide);
    }
}

contract IndependentEnglishPrimaryShareTest is IndependentIntegrationBase {
    bytes32 private constant TAG = keccak256("6529STREAM_PRIMARY_TERMS_V1");
    address private creator;
    address private buyer;
    IndependentStream6529 private token;

    function setUp() public override {
        super.setUp();
        creator = _actor("independentCreator");
        buyer = makeAddr("independentBuyer");
        (token,) = _listPair(creator);
    }

    function test_explicitShareSurvivesLoweredListingAndRestart() public {
        Work memory w = _fedWork(creator);
        w.item.sale.params = abi.encode(TAG, uint32(70_000), bytes(""));
        _approveInd(address(token), creator, w, IND_RATE);
        (uint256 saleId, uint256 tokenId) = _fedStart(address(token), w);
        assertEq(auction.auction(saleId).feeShare, 70_000);
        _settleAtEnd(saleId);
        _asNetwork(
            address(independentStream),
            abi.encodeCall(independentStream.lowerFeeShare, (address(token), 2_500))
        );
        vm.warp(block.timestamp + auction.RESTART_DELAY());
        auction.restart(saleId);
        assertEq(auction.auction(saleId).feeShare, 70_000);
        uint256 feeBefore = networkFee.balance;
        _ethBid(saleId, buyer, OPENING_BID + 1);
        _settleAtEnd(saleId);
        uint256 creatorSide = (OPENING_BID + 1) * 30_000 / 100_000;
        assertEq(networkFee.balance - feeBefore, OPENING_BID + 1 - creatorSide);
        assertEq(token.ownerOf(tokenId), buyer);
    }

    function test_legacyShareTracksLoweredListingOnRestart() public {
        Work memory w = _fedWork(creator);
        _approveInd(address(token), creator, w, IND_RATE);
        (uint256 saleId,) = _fedStart(address(token), w);
        assertEq(auction.auction(saleId).feeShare, IND_SHARE);
        _settleAtEnd(saleId);
        _asNetwork(
            address(independentStream),
            abi.encodeCall(independentStream.lowerFeeShare, (address(token), 2_500))
        );
        vm.warp(block.timestamp + auction.RESTART_DELAY());
        auction.restart(saleId);
        assertEq(auction.auction(saleId).feeShare, 2_500);
    }

    function test_fullNetworkSharePaysPriceAndKeepsRoyaltyReceiver() public {
        Work memory w = _fedWork(creator);
        w.item.sale.params = abi.encode(TAG, uint32(100_000), bytes(""));
        _approveInd(address(token), creator, w, IND_RATE);
        (uint256 saleId, uint256 tokenId) = _fedStart(address(token), w);
        address seller = auction.auction(saleId).seller;
        (address receiver,) = token.royaltyInfo(tokenId, 1 ether);
        assertEq(
            receiver,
            ledger.walletFor(Splits.royaltyPayees(seller, networkFee, IND_SHARE), bytes32(0))
        );
        uint256 feeBefore = networkFee.balance;
        _ethBid(saleId, buyer, OPENING_BID);
        _settleAtEnd(saleId);
        assertEq(seller.balance, 0);
        assertEq(networkFee.balance - feeBefore, OPENING_BID);
    }

    function test_changedSignedShareRequiresNewIndependentApproval() public {
        Work memory w = _fedWork(creator);
        w.item.sale.params = abi.encode(TAG, uint32(40_000), bytes(""));
        _approveInd(address(token), creator, w, IND_RATE);
        w.item.sale.params = abi.encode(TAG, uint32(90_000), bytes(""));
        vm.expectRevert(
            abi.encodeWithSelector(
                IIndependentStreamRegistry.ItemNotApproved.selector, address(token), _itemHash(w)
            )
        );
        auction.start(address(token), _fedRequest(w, new bytes[](0)));
    }
}
