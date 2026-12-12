// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.37;

import { IERC721 } from "@openzeppelin/contracts/token/ERC721/IERC721.sol";
import { IEnglishAuction } from "src/interfaces/IEnglishAuction.sol";
import { Outcome } from "src/interfaces/core/CoreTypes.sol";
import { IStream } from "src/interfaces/core/IStream.sol";
import { AuctionFixture } from "../AuctionFixture.sol";

/// @notice The campaign's handler: each call is one action on one of the five sales, by one of the
///         three bidders, with a clock step of under 36 hours.
contract AuctionCompletionHandler {
    AuctionCompletionInvariantTest private immutable suite;

    constructor(AuctionCompletionInvariantTest t) {
        suite = t;
    }

    function act(uint8 which, uint8 op, uint8 who, uint32 dt) external {
        suite.step(which % 5, op % 9, who % 3, dt % 36 hours);
    }
}

/// @notice A campaign on the auction fixture that runs five sales to their end and checks
///         INV-AUC-7 and INV-AUC-13: two 6529 Stream works and three Independent Stream works,
///         three bidders, the real `EnglishAuction`, `Stream6529` and payment contracts, and
///         stand-ins for the mint policy and for the Independent Stream token and module. `setUp`
///         refuses one settlement, checks the refund and restarts that sale, so every run holds a
///         refusal and a restart. `invariant_OwnersAndWinners` runs after every call and
///         `afterInvariant` at the end of every run.
/// @dev What the campaign models and what it leaves out: the token blocks settlement in one way,
///      by the Independent Stream module forgetting the auction as the token's minter; bidders bid
///      for themselves, receive their own purchases and accept ETH; no work is transferred after
///      its delivery, and none arrives unasked.
contract AuctionCompletionInvariantTest is AuctionFixture {
    uint256[5] private ids;
    address[3] private people;
    mapping(uint256 => address) private high;
    mapping(uint256 => uint256) private price;
    mapping(uint256 => bool) private burned;
    mapping(uint256 => bool) private pausedOnce;
    uint256 private refused;
    uint256 private restarts;

    function setUp() public override {
        super.setUp();
        people = [alice, bob, carol];
        ids[2] = _startInd(3);
        _offer(ids[2], alice);
        _offer(ids[2], bob);
        _refuse(ids[2]);
        _again(ids[2]);
        // Start the others after the refusal clock jump so all five auctions take random bids.
        for (uint256 i; i < 5; ++i) {
            if (i != 2) ids[i] = i < 2 ? _start(i + 1) : _startInd(i + 1);
        }
        _offer(ids[0], carol);
        _offer(ids[2], alice);
        targetContract(address(new AuctionCompletionHandler(this)));
    }

    /// @dev Bids one wei above the minimum and records the bidder and the amount as the sale's
    ///      winner so far.
    function _offer(uint256 id, address who) private {
        uint256 amount = auction.minimumBid(id) + 1;
        _bid(who, id, amount);
        high[id] = who;
        price[id] = amount;
    }

    /// @dev Makes the token refuse the sale's settlement and closes the sale with
    ///      `settleOrRefund`. Checks that the bid is credited back in full and that the auction
    ///      still holds the work, then lets the token cooperate again.
    function _refuse(uint256 id) private {
        uint256 ready = auction.refusableAt(id);
        if (block.timestamp < ready) vm.warp(ready);
        independentStream.forget(address(auction));
        address payer = high[id];
        uint256 beforeCredit = auction.claimable(payer);
        vm.expectRevert(abi.encodeWithSelector(IStream.NotInPrimarySale.selector, _tokenId(id)));
        auction.settle(id);
        auction.settleOrRefund(id);
        assertEq(auction.claimable(payer), beforeCredit + price[id]);
        assertEq(uint8(_state(id)), uint8(IEnglishAuction.AuctionState.SETTLED));
        assertEq(ind.ownerOf(_tokenId(id)), address(auction));
        delete high[id];
        delete price[id];
        independentStream.setMinter(address(ind), address(auction), true);
        ++refused;
    }

    /// @dev Restarts an unsold Independent Stream sale, once the restart delay has passed.
    function _again(uint256 id) private {
        uint256 ready = auction.auction(id).endTime + auction.RESTART_DELAY();
        if (block.timestamp < ready) vm.warp(ready);
        auction.restart(id);
        pausedOnce[id] = false;
        ++restarts;
    }

    /// @dev Claims an account's credit and checks that the account received exactly that amount.
    function _collect(address who) private {
        uint256 amount = auction.claimable(who);
        if (amount == 0) return;
        uint256 beforeBalance = who.balance;
        vm.prank(who);
        auction.claim(who);
        assertEq(who.balance, beforeBalance + amount);
        assertEq(auction.claimable(who), 0);
    }

    /// @notice One action on sale `i`: move the clock, claim a credit, settle, restart, refuse,
    ///         pause, cancel, withdraw, resume or bid, as `op` and the sale's state allow. Every
    ///         call it makes must succeed (`fail_on_revert`).
    function step(uint256 i, uint256 op, uint256 who, uint256 dt) external {
        uint256 id = ids[i];
        IEnglishAuction.Auction memory a = auction.auction(id);
        if (op == 0) {
            skip(dt);
        } else if (op == 1) {
            _collect(people[who]);
        } else if (op == 2 && a.state == IEnglishAuction.AuctionState.ENDED) {
            auction.settle(id);
        } else if (
            op == 3 && a.state == IEnglishAuction.AuctionState.SETTLED && i >= 2
                && high[id] == address(0)
        ) {
            _again(id);
        } else if (
            op == 4 && i >= 2 && high[id] != address(0)
                && (a.state == IEnglishAuction.AuctionState.ACTIVE
                    || a.state == IEnglishAuction.AuctionState.ENDED)
        ) {
            _refuse(id);
        } else if (op == 5 && a.state == IEnglishAuction.AuctionState.ACTIVE && !pausedOnce[id]) {
            pausedOnce[id] = true;
            auction.pause(id, bytes32(uint256(1)));
        } else if (a.state == IEnglishAuction.AuctionState.PAUSED) {
            if (op == 6) {
                statements.setOutcome(a.token, a.tokenId, bytes32(id), 1);
                auction.cancel(id, bytes32(id));
                burned[id] = true;
                delete high[id];
                delete price[id];
            } else if (op == 7 && high[id] != address(0)) {
                vm.prank(high[id]);
                auction.withdrawBid(id);
                delete high[id];
                delete price[id];
            } else {
                auction.resume(id);
            }
        } else if (a.state == IEnglishAuction.AuctionState.ACTIVE) {
            _offer(id, people[who]);
        }
    }

    /// INV-AUC-13. A work owned by a bidding account belongs to a SETTLED sale whose bidder and
    /// bid are the tracked winner and price, and its token records SOLD. A work of an open sale is
    /// in the auction's custody. A settled work with no bid is with the museum (6529 Stream) or
    /// stays with the auction (Independent Stream). A cancelled work has no owner. Each bidder's
    /// balance, credit and winning bids add up to what it started with.
    function invariant_OwnersAndWinners() public view {
        uint256[3] memory spent;
        for (uint256 i; i < ids.length; ++i) {
            uint256 id = ids[i];
            IEnglishAuction.Auction memory a = auction.auction(id);
            assertEq(a.token, i < 2 ? address(stream) : address(ind));
            assertEq(a.tokenId, i < 2 ? i + 1 : i - 1);
            if (burned[id]) {
                assertEq(uint8(a.state), uint8(IEnglishAuction.AuctionState.CANCELLED));
                (bool ok,) = a.token.staticcall(abi.encodeCall(IERC721.ownerOf, (a.tokenId)));
                assertFalse(ok);
                continue;
            }
            address holder = IERC721(a.token).ownerOf(a.tokenId);
            for (uint256 j; j < 3; ++j) {
                if (holder == people[j]) {
                    assertEq(uint8(a.state), uint8(IEnglishAuction.AuctionState.SETTLED));
                    assertEq(holder, high[id]);
                    assertEq(a.bidder, holder);
                    assertEq(a.bid, price[id]);
                    assertGt(a.bid, 0);
                    assertEq(uint8(IStream(a.token).workOf(a.tokenId).outcome), uint8(Outcome.SOLD));
                }
                if (high[id] == people[j]) spent[j] += price[id];
            }
            if (a.state != IEnglishAuction.AuctionState.SETTLED) {
                assertEq(holder, address(auction));
            } else if (high[id] != address(0)) {
                assertEq(holder, high[id]);
            } else {
                assertEq(holder, i < 2 ? museum : address(auction));
            }
        }
        for (uint256 j; j < 3; ++j) {
            address who = people[j];
            assertEq(who.balance + auction.claimable(who) + spent[j], 1000 ether);
        }
    }

    /// INV-AUC-7. Once the token cooperates again, every sale is run to its end and closes SETTLED
    /// or CANCELLED with no delivery pending. After every credit is claimed, the auction holds no
    /// ETH, no 6529 Stream work and only the unsold Independent Stream works. Every run has at
    /// least one refused settlement and one restart.
    function afterInvariant() public {
        independentStream.setMinter(address(ind), address(auction), true);
        uint256 retained;
        for (uint256 i; i < ids.length; ++i) {
            uint256 id = ids[i];
            if (_state(id) == IEnglishAuction.AuctionState.PAUSED) auction.resume(id);
            if (_state(id) == IEnglishAuction.AuctionState.ACTIVE) _end(id);
            if (_state(id) == IEnglishAuction.AuctionState.ENDED) auction.settle(id);
            IEnglishAuction.Auction memory a = auction.auction(id);
            assertTrue(
                a.state == IEnglishAuction.AuctionState.SETTLED
                    || a.state == IEnglishAuction.AuctionState.CANCELLED
            );
            assertEq(auction.pendingDelivery(id), address(0));
            if (i >= 2 && !burned[id] && high[id] == address(0)) {
                assertEq(uint8(ind.workOf(a.tokenId).outcome), uint8(Outcome.NONE));
                ++retained;
            }
        }
        for (uint256 j; j < 3; ++j) {
            _collect(people[j]);
            assertEq(auction.claimable(people[j]), 0);
        }
        invariant_OwnersAndWinners();
        assertEq(address(auction).balance, 0);
        assertEq(stream.balanceOf(address(auction)), 0);
        assertEq(ind.balanceOf(address(auction)), retained);
        assertGt(refused, 0);
        assertGt(restarts, 0);
    }

    /// A scripted run through the handler's actions: a bid on the restarted sale, then an unsold
    /// sale that is restarted, bid on, paused and cancelled, then the end-of-run check. The sold
    /// works are with their winners, the unbid 6529 Stream work is with the museum, and the unbid
    /// Independent Stream work stays with the auction.
    function test_Step_AScriptedRunWithARestartAndACancellationClosesEverySale() public {
        this.step(2, 8, 2, 0);
        _end(ids[3]);
        this.step(3, 2, 0, 0);
        this.step(3, 3, 0, 0);
        this.step(3, 8, 1, 0);
        this.step(3, 5, 0, 0);
        this.step(3, 6, 0, 0);
        assertTrue(burned[ids[3]]);
        afterInvariant();
        assertEq(ind.ownerOf(1), carol);
        assertEq(ind.ownerOf(3), address(auction));
        assertEq(stream.ownerOf(1), carol);
        assertEq(stream.ownerOf(2), museum);
    }
}
