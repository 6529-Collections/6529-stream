// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.24;

import { IndependentEditionAuction } from "src/independent/IndependentEditionAuction.sol";
import { IndependentStream6529 } from "src/independent/IndependentStream6529.sol";
import { IndependentStreamEditions6529 } from "src/independent/IndependentStreamEditions6529.sol";
import { ISaleAdapter } from "src/interfaces/ISaleAdapter.sol";
import { IUniformEditionAuction } from "src/interfaces/IUniformEditionAuction.sol";
import { IUniformEditionAuctionLens } from "src/interfaces/IUniformEditionAuctionLens.sol";
import { PRODUCT_INDEPENDENT } from "src/interfaces/types/EconomicsTypes.sol";
import { IndependentIntegrationBase } from "./IndependentIntegrationBase.sol";

/// @notice Independent edition proceeds use the master's signed primary share.
contract IndependentEditionPrimaryShareTest is IndependentIntegrationBase {
    bytes32 private constant TAG = keccak256("6529STREAM_PRIMARY_TERMS_V1");

    address internal creator;
    IndependentStream6529 internal master;
    IndependentStreamEditions6529 internal copies;
    IndependentEditionAuction internal editionSale;
    IUniformEditionAuction internal viewSale;

    function setUp() public override {
        super.setUp();
        creator = _actor("independentEditionCreator");
        (master, copies) = _listPair(creator);
        editionSale = IndependentEditionAuction(payable(deployment.independentEditionAuction));
        viewSale = IUniformEditionAuction(address(editionSale));
    }

    function test_SignedFullSharePaysOnlyTheNetworkAndKeepsRoyaltySplit() public {
        Work memory w = _asMaster(_fedWork(creator), 1);
        w.item.sale.params = abi.encode(TAG, uint32(100_000), bytes(""));
        (uint256 oneSaleId, uint256 tokenId) = _startMaster(w);
        uint256 saleId = editionSale.open(address(copies), tokenId, abi.encode(w.item));
        address royaltyReceiver = copies.editionOf(tokenId).royaltyReceiver;
        assertEq(viewSale.auction(saleId).feeShare, 100_000, "signed primary share");
        assertEq(
            royaltyReceiver,
            economics.newWorkTerms(PRODUCT_INDEPENDENT, w.item.payees).royaltyReceiver,
            "original royalty split"
        );
        _assertPaid(saleId, oneSaleId, w, 100_000);
        assertEq(copies.editionOf(tokenId).royaltyReceiver, royaltyReceiver, "royalty unchanged");
    }

    function test_UnsignedMasterKeepsListedTenPercentShare() public {
        Work memory w = _asMaster(_fedWork(creator), 1);
        (uint256 oneSaleId, uint256 tokenId) = _startMaster(w);
        uint256 saleId = editionSale.open(address(copies), tokenId, abi.encode(w.item));
        assertEq(viewSale.auction(saleId).feeShare, 10_000, "listed default");
        _assertPaid(saleId, oneSaleId, w, 10_000);
    }

    function test_EditionOpenRejectsAnAlteredSignedShare() public {
        Work memory w = _asMaster(_fedWork(creator), 1);
        w.item.sale.params = abi.encode(TAG, uint32(40_000), bytes(""));
        (, uint256 tokenId) = _startMaster(w);
        w.item.sale.params = abi.encode(TAG, uint32(100_000), bytes(""));
        bytes memory alteredItem = abi.encode(w.item);
        vm.expectRevert(
            abi.encodeWithSelector(ISaleAdapter.InvalidSaleTerms.selector, address(copies), tokenId)
        );
        editionSale.open(address(copies), tokenId, alteredItem);
    }

    function _startMaster(Work memory w) private returns (uint256 oneSaleId, uint256 tokenId) {
        _approveInd(address(master), creator, w, IND_RATE);
        (oneSaleId, tokenId) = _fedStart(address(master), w);
    }

    function _assertPaid(uint256 saleId, uint256 oneSaleId, Work memory w, uint32 share) private {
        address bidder = makeAddr("independentEditionBidder");
        uint256 price = viewSale.stepPrice(saleId, 50);
        vm.deal(bidder, price);
        vm.prank(bidder);
        editionSale.bid{ value: price }(saleId, 50, 1);
        _ethBid(oneSaleId, makeAddr("independentMasterBuyer"), 1 ether);
        _settleAtEnd(oneSaleId);

        address seller = ledger.walletFor(w.item.payees, bytes32(0));
        address networkRecipient = economics.networkFeeRecipient(PRODUCT_INDEPENDENT);
        uint256 sellerBefore = seller.balance;
        uint256 networkBefore = networkRecipient.balance;
        IUniformEditionAuction.Clearing memory clearing = viewSale.clearing(saleId);
        uint256 creatorProceeds = clearing.revenue * (100_000 - share) / 100_000;
        assertEq(clearing.networkFee, clearing.revenue - creatorProceeds, "previewed proceeds");

        _settleEdition(saleId);
        assertEq(seller.balance - sellerBefore, creatorProceeds, "paid creator proceeds");
        assertEq(
            networkRecipient.balance - networkBefore, clearing.networkFee, "paid network proceeds"
        );
    }

    function _settleEdition(uint256 saleId) private {
        vm.warp(viewSale.endTimes(saleId).endTime);
        IUniformEditionAuctionLens lens = IUniformEditionAuctionLens(address(editionSale));
        assertTrue(
            editionSale.settle(saleId, lens.settlementOrderFor(saleId, address(this))),
            "sale settled"
        );
    }
}
