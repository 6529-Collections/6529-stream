// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.37;

import { RevenuePayment } from "src/economics/RevenuePayment.sol";
import { IEnglishAuction } from "src/interfaces/IEnglishAuction.sol";
import { IEnglishAuctionRefusal } from "src/interfaces/IEnglishAuctionRefusal.sol";
import { BoundedCall } from "src/libraries/BoundedCall.sol";
import { AuctionFixture } from "./AuctionFixture.sol";
import { BidderContract } from "./AuctionMocks.sol";

/// @notice The English auction one step below, at and one step above its limits: each bound of its
///         configuration, the last anti-snipe window, the end, the longest pause, the opening bid,
///         the increment and its floor, the largest bid, the expiry of a credit, the refusal and
///         restart delays, the recipient's redirect and the gas a caller must forward.
contract EnglishAuctionLimitsTest is AuctionFixture {
    /// @dev Raises the refusal gas to `n`.
    function _gasTo(uint32 n) private {
        IEnglishAuction.AuctionConfig memory c = auction.config();
        c.refusalGas = n;
        auction.setConfig(auction.config(), c);
    }

    /// The duration takes 1 hour to 7 days, the anti-snipe window 1 minute to 1 day, the increment
    /// share 1,000 to 100,000 and the refusal gas 3,000,000 to 15,000,000. One step outside a
    /// bound is `InvalidConfig`, and so is a refusal gas above double the current one (AUC-30,
    /// AUC-47).
    function test_SetConfig_EachBoundAndTheLargestRefusalGasStep() public {
        uint32[9] memory edges =
            [uint32(1 hours), 7 days, 1 minutes, 1 days, 1000, 100000, 3000000, 15000000, 6000000];
        for (uint256 k; k < edges.length; k++) {
            for (uint32 i; i < 3; i++) {
                uint256 s = vm.snapshotState();
                if (k == 7) {
                    _gasTo(6000000);
                    _gasTo(12000000);
                }
                IEnglishAuction.AuctionConfig memory c = auction.config();
                IEnglishAuction.AuctionConfig memory n = auction.config();
                uint32 v = edges[k] - 1 + i;
                if (k < 2) {
                    n.duration = v;
                } else if (k < 4) {
                    n.duration = 2 days;
                    n.extensionWindow = v;
                } else if (k < 6) {
                    n.incrementShare = v;
                } else {
                    n.refusalGas = v;
                }
                bool ok = k % 2 == 0 && k != 8 ? i != 0 : i != 2;
                if (!ok) vm.expectRevert(IEnglishAuction.InvalidConfig.selector);
                auction.setConfig(c, n);
                assertEq(keccak256(abi.encode(auction.config())), keccak256(abi.encode(ok ? n : c)));
                assertTrue(vm.revertToState(s));
            }
        }
    }

    /// A bid moves the end only when it lands less than one anti-snipe window before it, and the
    /// sale takes no bid from its end on. A dispute pause still holds 3 days after it began and
    /// has lapsed one second later (AUC-17, AUC-26).
    function test_Clock_TheLastWindowTheEndAndTheLongestPause() public {
        uint256 id = _start(1);
        uint256 end = auction.auction(id).endTime;
        for (uint256 i; i < 3; i++) {
            uint256 s = vm.snapshotState();
            vm.warp(end - WINDOW - 1 + i);
            _bid(alice, id, 1 ether);
            assertEq(auction.auction(id).endTime, i == 2 ? end + 1 : end);
            assertTrue(vm.revertToState(s));
            s = vm.snapshotState();
            vm.warp(end - 1 + i);
            if (i > 0) {
                vm.expectRevert(
                    abi.encodeWithSelector(
                        IEnglishAuction.InvalidAuctionState.selector,
                        id,
                        IEnglishAuction.AuctionState.ENDED
                    )
                );
            }
            _bid(alice, id, 1 ether);
            assertEq(auction.auction(id).bidder, i == 0 ? alice : address(0));
            assertTrue(vm.revertToState(s));
        }
        auction.pause(id, bytes32(uint256(1)));
        uint256 until = block.timestamp + 3 days;
        for (uint256 i; i < 3; i++) {
            vm.warp(until - 1 + i);
            assertEq(
                uint8(_state(id)),
                uint8(
                    i == 2
                        ? IEnglishAuction.AuctionState.ACTIVE
                        : IEnglishAuction.AuctionState.PAUSED
                )
            );
        }
    }

    /// The first bid must reach the opening bid, and the next one the bid plus the increment: one
    /// wei less is `BidTooLow`. An outbid credit expires once the unclaimed period in force has
    /// passed, and `expireCredit` is `CreditNotExpired` one second earlier (AUC-16, AUC-51).
    function test_Bid_OpeningBidIncrementAndCreditExpiryToTheWeiAndTheSecond() public {
        _setOpeningBid(0.05 ether);
        uint256 id = _start(2);
        for (uint256 k; k < 2; k++) {
            uint256 minimum = k == 0 ? 0.05 ether : 0.0525 ether;
            assertEq(auction.minimumBid(id), minimum);
            for (uint256 i; i < 3; i++) {
                uint256 s = vm.snapshotState();
                uint256 v = minimum - 1 + i;
                if (i == 0) {
                    vm.expectRevert(
                        abi.encodeWithSelector(IEnglishAuction.BidTooLow.selector, minimum, v)
                    );
                }
                _bid(bob, id, v);
                if (i != 0) assertEq(auction.auction(id).bid, v);
                assertTrue(vm.revertToState(s));
            }
            _bid(k == 0 ? alice : bob, id, minimum);
        }
        uint256 due = block.timestamp + directory.unclaimedPeriod();
        for (uint256 i; i < 3; i++) {
            uint256 s = vm.snapshotState();
            vm.warp(due - 1 + i);
            if (i == 0) {
                vm.expectRevert(
                    abi.encodeWithSelector(IEnglishAuction.CreditNotExpired.selector, alice, due)
                );
            }
            auction.expireCredit(alice);
            assertEq(auction.claimable(alice), i == 0 ? 0.05 ether : 0);
            assertTrue(vm.revertToState(s));
        }
    }

    /// A bid of up to 2^96 - 1 wei is taken, and one of 2^96 is refused with `BidTooLow`. The
    /// increment is the larger of the increment share, rounded up, and the floor: one wei above
    /// the bid at which the two are equal, the minimum rises by one wei more. After a first bid at
    /// the opening bid, a bid one wei short of the floor above it is `BidTooLow` (AUC-16).
    function test_Bid_LargestBidAndTheIncrementFloor() public {
        _setOpeningBid(0.001 ether);
        uint256 id = _start(1);
        uint256 minimum = auction.minimumBid(id);
        assertEq(minimum, 0.001 ether);
        for (uint256 i; i < 3; i++) {
            uint256 s = vm.snapshotState();
            uint256 n = uint256(type(uint96).max) - 1 + i;
            vm.deal(alice, n);
            if (i == 2) {
                vm.expectRevert(
                    abi.encodeWithSelector(IEnglishAuction.BidTooLow.selector, minimum, n)
                );
            }
            _bid(alice, id, n);
            assertEq(auction.auction(id).bid, i == 2 ? 0 : n);
            assertTrue(vm.revertToState(s));
            s = vm.snapshotState();
            n = 0.02 ether - 1 + i;
            _bid(alice, id, n);
            assertEq(auction.minimumBid(id), n + 0.001 ether + (i == 2 ? 1 : 0));
            assertTrue(vm.revertToState(s));
        }
        _bid(alice, id, minimum);
        for (uint256 i; i < 3; i++) {
            uint256 s = vm.snapshotState();
            uint256 n = 0.002 ether - 1 + i;
            if (i == 0) {
                vm.expectRevert(
                    abi.encodeWithSelector(IEnglishAuction.BidTooLow.selector, 0.002 ether, n)
                );
            }
            _bid(bob, id, n);
            assertEq(auction.auction(id).bid, i == 0 ? minimum : n);
            assertTrue(vm.revertToState(s));
        }
    }

    /// With an opening bid of zero the first bid is at least 1 wei: a bid of zero is `BidTooLow`
    /// (AUC-16).
    function test_Bid_AZeroOpeningBidStillNeedsOneWei() public {
        _setOpeningBid(0);
        uint256 id = _start(1);
        assertEq(auction.minimumBid(id), 1);
        for (uint256 n; n <= 2; n++) {
            uint256 s = vm.snapshotState();
            if (n == 0) {
                vm.expectRevert(abi.encodeWithSelector(IEnglishAuction.BidTooLow.selector, 1, 0));
            }
            _bid(alice, id, n);
            assertEq(auction.auction(id).bidder, n == 0 ? address(0) : alice);
            assertTrue(vm.revertToState(s));
        }
    }

    /// For an Independent Stream sale, `settleOrRefund` opens 2 days after the end and `restart`
    /// 15 minutes after it. One second earlier they revert with `RefusalTooEarly` and
    /// `RestartTooEarly` (AUC-45, AUC-55).
    function test_SettleOrRefundAndRestart_OpenWhenTheirDelaysEnd() public {
        uint256 id = _startInd(1);
        uint256 end = auction.auction(id).endTime;
        _end(id);
        for (uint256 i; i < 3; i++) {
            uint256 s = vm.snapshotState();
            vm.warp(end + 2 days - 1 + i);
            if (i == 0) {
                vm.expectRevert(
                    abi.encodeWithSelector(
                        IEnglishAuctionRefusal.RefusalTooEarly.selector, id, end + 2 days
                    )
                );
            }
            auction.settleOrRefund(id);
            assertEq(
                uint8(_state(id)),
                uint8(
                    i == 0
                        ? IEnglishAuction.AuctionState.ENDED
                        : IEnglishAuction.AuctionState.SETTLED
                )
            );
            assertTrue(vm.revertToState(s));
            s = vm.snapshotState();
            auction.settle(id);
            vm.warp(end + 15 minutes - 1 + i);
            if (i == 0) {
                vm.expectRevert(
                    abi.encodeWithSelector(
                        IEnglishAuction.RestartTooEarly.selector, id, end + 15 minutes
                    )
                );
            }
            auction.restart(id);
            assertEq(
                uint8(_state(id)),
                uint8(
                    i == 0
                        ? IEnglishAuction.AuctionState.SETTLED
                        : IEnglishAuction.AuctionState.ACTIVE
                )
            );
            assertTrue(vm.revertToState(s));
        }
    }

    /// A recipient that refused the token sends its pending delivery to another address from 14
    /// days after the sale's end (`REDIRECT_DELAY`). One second earlier that is
    /// `InvalidRecipient`.
    function test_ClaimDelivery_TheRecipientRedirectsFourteenDaysAfterTheEnd() public {
        BidderContract b = new BidderContract(IEnglishAuction(address(auction)));
        b.set(false, true, false);
        uint256 id = _start(1);
        vm.prank(alice);
        auction.bid{ value: 1 ether }(id, address(b));
        _end(id);
        auction.settle(id);
        uint256 due = block.timestamp + 14 days;
        for (uint256 i; i < 3; i++) {
            uint256 s = vm.snapshotState();
            vm.warp(due - 1 + i);
            if (i == 0) {
                vm.expectRevert(
                    abi.encodeWithSelector(IEnglishAuction.InvalidRecipient.selector, bob)
                );
            }
            b.claimDelivery(id, bob);
            assertEq(stream.ownerOf(1), i == 0 ? address(auction) : bob);
            assertTrue(vm.revertToState(s));
        }
    }

    /// @dev Checks the turning point with `limit - 1`, `limit` and `limit + 1` gas to forward.
    function _points(uint256 limit, uint256 reserve) private pure {
        for (uint256 j; j < 3; j++) {
            uint256 forward = limit - 1 + j;
            uint256 due = (64 * forward + 62) / 63 + reserve;
            for (uint256 i; i < 3; i++) {
                assertEq(BoundedCall.hasSufficientGas(due - 1 + i, forward, reserve), i > 0);
            }
        }
    }

    /// `PAYOUT_GAS` is 100,000 and `DELIVERY_GAS` 300,000. For each of them, and for the bounds of
    /// the refusal gas and of the edition auction's payout gas, `BoundedCall.hasSufficientGas`
    /// turns true at exactly `ceil(64 * forward / 63) + reserve` gas (AUC-22).
    function test_HasSufficientGas_TurnsAtTheForwardedGasPlusTheReserve() public view {
        assertEq(auction.PAYOUT_GAS(), 100000);
        assertEq(auction.DELIVERY_GAS(), 300000);
        _points(auction.PAYOUT_GAS(), RevenuePayment.ETH_CALL_RESERVE);
        _points(auction.DELIVERY_GAS(), auction.DELIVERY_RESERVE());
        _points(3000000, 1000);
        _points(15000000, 1000);
        _points(30000, RevenuePayment.ETH_CALL_RESERVE);
        _points(3000000, RevenuePayment.ETH_CALL_RESERVE);
    }
}
