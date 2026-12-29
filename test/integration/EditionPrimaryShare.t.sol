// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.24;

import { IUniformEditionAuction } from "src/interfaces/IUniformEditionAuction.sol";
import { PRODUCT_EDITIONS } from "src/interfaces/types/EconomicsTypes.sol";
import { EditionAuctionStack } from "./EditionAuctionStack.sol";

/// @notice A master's signed primary share also governs its edition sale.
contract EditionPrimaryShareTest is EditionAuctionStack {
    address internal creator;

    function setUp() public override {
        super.setUp();
        creator = _actor("editionCreator");
    }

    function test_EditionSalePaysSignedFullNetworkShareAndKeepsRoyaltyTerms() public {
        Work memory w = _masterWork(creator, 1);
        w.item.sale.params =
            abi.encode(keccak256("6529STREAM_PRIMARY_TERMS_V1"), uint32(100_000), bytes(""));
        bytes32 root = _publish(_one(w));
        (uint256 oneSaleId, uint256 tokenId) = _start(root, _one(w), 0);
        uint256 saleId = editionAuction.open(address(editions), tokenId, _openData(w));

        assertEq(ea.auction(saleId).feeShare, 100_000, "signed primary share");
        assertEq(editions.editionOf(tokenId).royaltyReceiver, _editionRoyalty(w), "royalty split");

        _editionBid(saleId, makeAddr("editionBuyer"), 50, 1);
        _ethBid(oneSaleId, makeAddr("masterBuyer"), 1 ether);
        IUniformEditionAuction.Clearing memory clearing = ea.clearing(saleId);
        assertEq(clearing.networkFee, clearing.revenue, "full network preview");

        _settleAtEnd(oneSaleId);
        address seller = _editionSeller(w);
        uint256 sellerBefore = seller.balance;
        uint256 networkBefore = networkFee.balance;
        _settleEditions(saleId);
        assertEq(seller.balance, sellerBefore, "no creator proceeds");
        assertEq(networkFee.balance - networkBefore, clearing.revenue, "paid sale revenue");
    }

    function test_EditionSaleKeepsSignedShareAfterProductFeeChanges() public {
        Work memory w = _masterWork(creator, 1);
        w.item.sale.params =
            abi.encode(keccak256("6529STREAM_PRIMARY_TERMS_V1"), uint32(70_000), bytes(""));
        bytes32 root = _publish(_one(w));
        (uint256 oneSaleId, uint256 tokenId) = _start(root, _one(w), 0);
        uint256 saleId = editionAuction.open(address(editions), tokenId, _openData(w));
        address royaltyReceiver = editions.editionOf(tokenId).royaltyReceiver;

        _editionBid(saleId, makeAddr("editionBuyer"), 50, 1);
        _ethBid(oneSaleId, makeAddr("masterBuyer"), 1 ether);

        _asNetwork(
            address(economics),
            abi.encodeCall(economics.setFeeTerms, (PRODUCT_EDITIONS, 1, networkFee, 30_000))
        );
        assertEq(ea.auction(saleId).feeShare, 70_000, "signed share stays locked");
        assertEq(
            editions.editionOf(tokenId).royaltyReceiver, royaltyReceiver, "royalty stays locked"
        );

        IUniformEditionAuction.Clearing memory clearing = ea.clearing(saleId);
        uint256 creatorProceeds = clearing.revenue * 30_000 / 100_000;
        assertEq(clearing.networkFee, clearing.revenue - creatorProceeds, "previewed fee");

        auction.settle(oneSaleId);
        address seller = _editionSeller(w);
        uint256 sellerBefore = seller.balance;
        uint256 networkBefore = networkFee.balance;
        _settleEditions(saleId);
        assertEq(seller.balance - sellerBefore, creatorProceeds, "creator proceeds");
        assertEq(networkFee.balance - networkBefore, clearing.networkFee, "network proceeds");
    }

    /// forge-config: default.fuzz.runs = 16
    function testFuzz_PaidEditionRevenueMatchesSignedShareAndRoyaltyIsSeparate(
        uint32 proposedShare,
        uint8 proposedCount
    ) public {
        uint32 share = uint32(bound(proposedShare, 25_000, 100_000));
        uint32 count = uint32(bound(proposedCount, 1, 5));
        Work memory w = _masterWork(creator, count);
        w.item.sale.params = abi.encode(keccak256("6529STREAM_PRIMARY_TERMS_V1"), share, bytes(""));
        bytes32 root = _publish(_one(w));
        (uint256 oneSaleId, uint256 tokenId) = _start(root, _one(w), 0);
        uint256 saleId = editionAuction.open(address(editions), tokenId, _openData(w));
        address royaltyReceiver = editions.editionOf(tokenId).royaltyReceiver;

        _editionBid(saleId, makeAddr("editionBuyer"), 50, count);
        _ethBid(oneSaleId, makeAddr("masterBuyer"), 1 ether);
        IUniformEditionAuction.Clearing memory clearing = ea.clearing(saleId);
        assertEq(clearing.revenue, clearing.price * count, "paid copies only");
        uint256 creatorProceeds = clearing.revenue * (100_000 - share) / 100_000;
        assertEq(clearing.networkFee, clearing.revenue - creatorProceeds, "rounded preview");

        _settleAtEnd(oneSaleId);
        address seller = _editionSeller(w);
        uint256 sellerBefore = seller.balance;
        uint256 networkBefore = networkFee.balance;
        _settleEditions(saleId);
        assertEq(seller.balance - sellerBefore, creatorProceeds, "paid creator proceeds");
        assertEq(networkFee.balance - networkBefore, clearing.networkFee, "paid network proceeds");
        assertEq(editions.editionOf(tokenId).royaltyReceiver, royaltyReceiver, "royalty unchanged");
    }
}
