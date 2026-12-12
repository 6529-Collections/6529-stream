// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.37;

import { ISaleAdapter } from "src/interfaces/ISaleAdapter.sol";
import { IUniformEditionAuction } from "src/interfaces/IUniformEditionAuction.sol";
import { Outcome } from "src/interfaces/core/CoreTypes.sol";
import { CURRENCY_ETH } from "src/interfaces/types/EconomicsTypes.sol";
import { UniformEditionAuction } from "src/sales/UniformEditionAuction.sol";
import { EditionAuctionBase } from "./EditionAuctionBase.sol";

/// @notice The edition auction one step below, at and one step above its limits: each bound of its
///         configuration and of its payout gas, the exact payment of a bid, the largest quantity
///         and step, the close, the soft window and the longest extension, the abandon delay, an
///         adopted sale's close and the expiry of a credit.
contract UniformEditionAuctionLimitsTest is EditionAuctionBase {
    /// `setConfig` takes 64 to 512 steps, a margin share of up to 50,000, a soft window of 1
    /// minute to 1 hour and a longest extension of 1 hour to 7 days. One step outside a bound is
    /// `InvalidConfig` (EA-15).
    function test_SetConfig_EachBoundOfTheLadderTheMarginAndTheSoftClose() public {
        uint32[7] memory edges = [uint32(64), 512, 50000, 1 minutes, 1 hours, 1 hours, 7 days];
        for (uint256 k; k < edges.length; k++) {
            for (uint32 i; i < 3; i++) {
                IUniformEditionAuction.AuctionConfig memory c = defaultConfig();
                uint32 n = edges[k] - 1 + i;
                if (k < 2) {
                    c.stepCount = uint16(n);
                    c.basePrice = 1 ether;
                } else if (k == 2) {
                    c.marginShare = n;
                } else if (k < 5) {
                    c.softWindow = n;
                } else {
                    c.maxExtension = n;
                }
                bool ok = (k == 0 || k == 3 || k == 5) ? i != 0 : i != 2;
                IUniformEditionAuction.AuctionConfig memory old = ua.config();
                if (!ok) vm.expectRevert(IUniformEditionAuction.InvalidConfig.selector);
                auction.setConfig(old, c);
                assertEq(keccak256(abi.encode(ua.config())), keccak256(abi.encode(ok ? c : old)));
            }
        }
    }

    /// An auction deploys with a payout gas of 30,000 or more. With 29,999 the deployment is
    /// `InvalidConfig` (EA-18).
    function test_Constructor_SmallestPayoutGas() public {
        for (uint32 i; i < 3; i++) {
            uint32 v = 29999 + i;
            IUniformEditionAuction.AuctionConfig memory c = defaultConfig();
            if (i == 0) vm.expectRevert(IUniformEditionAuction.InvalidConfig.selector);
            UniformEditionAuction a = new UniformEditionAuction(
                address(manager),
                address(escrow),
                address(directory),
                address(editions),
                address(english),
                lensAddress,
                lensAddress.codehash,
                c,
                IUniformEditionAuction.Limits(v)
            );
            if (i > 0) assertEq(IUniformEditionAuction(address(a)).limits().payoutGas, v);
        }
    }

    /// `setLimits` raises the payout gas to at most double the current value and never above
    /// 3,000,000. One more than either is `InvalidConfig` (EA-18).
    function test_SetLimits_ThePayoutGasAtMostDoublesUpToItsCeiling() public {
        for (uint256 k; k < 2; k++) {
            for (uint256 i; i < 3; i++) {
                uint256 s = vm.snapshotState();
                if (k == 1) {
                    for (uint256 n = 100000; n < 1600000; n *= 2) {
                        auction.setLimits(n, n * 2);
                    }
                }
                uint256 next = (k == 0 ? 200000 : 3000000) - 1 + i;
                uint256 old = ua.limits().payoutGas;
                if (i == 2) vm.expectRevert(IUniformEditionAuction.InvalidConfig.selector);
                auction.setLimits(old, next);
                assertEq(ua.limits().payoutGas, i == 2 ? old : next);
                assertTrue(vm.revertToState(s));
            }
        }
    }

    /// A bid pays exactly `quantity * stepPrice(step)`: one wei less or more is
    /// `IncorrectPayment`. Bidding closes 15 minutes after the 1/1's end and is open one second
    /// before (EA-4, EA-10).
    function test_Bid_ExactPaymentAndTheCloseFifteenMinutesAfterTheOneOfOne() public {
        uint256 id = _open(3);
        IUniformEditionAuction.EndTimes memory t = ua.endTimes(id);
        assertEq(t.closeAt, t.oneOfOneEnd + 15 minutes);
        uint256 quote = 2 * _price(id, 0);
        for (uint256 i; i < 3; i++) {
            uint256 s = vm.snapshotState();
            uint256 sent = quote - 1 + i;
            if (i != 1) {
                vm.expectRevert(
                    abi.encodeWithSelector(
                        IUniformEditionAuction.IncorrectPayment.selector, quote, sent
                    )
                );
            }
            auction.bid{ value: sent }(id, 0, 2);
            assertEq(address(auction).balance, i == 1 ? quote : 0);
            assertTrue(vm.revertToState(s));
        }
        // The clock is read apart from the payments, so every payment above is made on an
        // open sale.
        for (uint256 i; i < 3; i++) {
            uint256 s = vm.snapshotState();
            vm.warp(t.closeAt - 1 + i);
            assertEq(ua.endTimes(id).biddingOpen, i == 0);
            assertTrue(vm.revertToState(s));
        }
    }

    /// A bid takes 1 to 2^32 - 1 units at a step below the ladder's step count, 336 in this
    /// fixture. A quantity of zero or of 2^32 is `InvalidQuantity`, and step 336 or above is
    /// `InvalidStep`.
    function test_Bid_LargestQuantityAndStep() public {
        uint256 id = _open(0);
        for (uint256 k; k < 2; k++) {
            for (uint256 i; i < 3; i++) {
                uint256 s = vm.snapshotState();
                uint256 quantity = k == 0 ? i : uint256(type(uint32).max) - 1 + i;
                uint256 cost = quantity * _price(id, 0);
                vm.deal(address(this), cost);
                bool valid = quantity > 0 && quantity <= type(uint32).max;
                if (!valid) {
                    vm.expectRevert(
                        abi.encodeWithSelector(
                            IUniformEditionAuction.InvalidQuantity.selector, quantity
                        )
                    );
                }
                auction.bid{ value: cost }(id, 0, quantity);
                assertEq(ua.auction(id).liveUnits, valid ? quantity : 0);
                assertTrue(vm.revertToState(s));
            }
        }
        for (uint256 step = 335; step <= 337; step++) {
            uint256 s = vm.snapshotState();
            uint256 cost = step == 335 ? _price(id, step) : 0;
            vm.deal(address(this), cost);
            if (step >= 336) {
                vm.expectRevert(
                    abi.encodeWithSelector(IUniformEditionAuction.InvalidStep.selector, step)
                );
            }
            auction.bid{ value: cost }(id, step, 1);
            assertEq(ua.auction(id).liveUnits, step == 335 ? 1 : 0);
            assertTrue(vm.revertToState(s));
        }
    }

    /// A bid moves the soft end only when it lands inside the last soft window, 5 minutes in this
    /// fixture. Bids move it at most the longest extension past the close, 1 day here, and bidding
    /// shuts there (EA-10).
    function test_SoftClose_TheWindowAndTheLongestExtensionToTheSecond() public {
        uint256 id = _open(0);
        uint256 close = ua.endTimes(id).closeAt;
        for (uint256 i; i < 3; i++) {
            uint256 s = vm.snapshotState();
            vm.warp(close - 5 minutes - 1 + i);
            _bid(id, opener, 1, 1);
            assertEq(ua.endTimes(id).endTime, close + (i == 2 ? 1 : 0));
            assertTrue(vm.revertToState(s));
        }
        uint256 end = close + 1 days;
        for (uint256 t = close - 1; t < end; t += 4 minutes) {
            vm.warp(t);
            _bid(id, opener, 0, 1);
        }
        assertEq(ua.endTimes(id).softEnd, end);
        for (uint256 i; i < 3; i++) {
            vm.warp(end - 1 + i);
            assertEq(ua.endTimes(id).biddingOpen, i == 0);
            assertEq(ua.endTimes(id).endTime, end);
        }
    }

    /// With a 1/1 auction that refuses to answer, `abandon` is `NotAbandonable` one second before
    /// 21 days after the close, and from that second it succeeds and seals the edition (EA-19).
    function test_Abandon_OpensTwentyOneDaysAfterTheCloseToTheSecond() public {
        uint256 id = _open(0);
        uint256 due = ua.endTimes(id).closeAt + 21 days;
        english.setRefuseClock(true);
        for (uint256 i; i < 3; i++) {
            uint256 s = vm.snapshotState();
            vm.warp(due - 1 + i);
            if (i == 0) {
                vm.expectRevert(
                    abi.encodeWithSelector(IUniformEditionAuction.NotAbandonable.selector, id)
                );
            }
            auction.abandon(id);
            assertEq(editions.editionOf(ID).supplySealed, i > 0);
            assertTrue(vm.revertToState(s));
        }
    }

    /// An adopted sale closes 1 day and 15 minutes after its adoption. Bidding is open one second
    /// before the close and shut from the close on (EA-21).
    function test_Adopt_ClosesOneDayAndFifteenMinutesAfterTheAdoption() public {
        UniformEditionAuction next = _deployAuction(defaultConfig());
        next.setTarget(address(editions), true);
        _addMinter(address(next));
        _open(0);
        stream.setOutcome(ID, Outcome.SOLD);
        editions.removeMinter(address(auction));
        skip(editions.rebindDelay());
        editions.rebind(ID, address(next));
        uint256 id = next.adopt(address(editions), ID, _openData(_item(ID, 0)));
        uint256 end = block.timestamp + 1 days;
        IUniformEditionAuction a = IUniformEditionAuction(address(next));
        for (uint256 k; k < 2; k++) {
            for (uint256 i; i < 3; i++) {
                vm.warp(end + 900 * k - 1 + i);
                IUniformEditionAuction.EndTimes memory t = a.endTimes(id);
                assertEq(t.closeAt, end + 900);
                assertEq(t.biddingOpen, k == 0 || i == 0);
            }
        }
    }

    /// A refund credited by `claimBidFor` expires once the unclaimed period in force has passed.
    /// One second earlier `expireCredit` is `CreditNotExpired` (EA-16).
    function test_ExpireCredit_OpensWhenTheUnclaimedPeriodEnds() public {
        uint256 id = _open(0);
        _bid(id, opener, 100, 1);
        _bid(id, lead, 0, 1);
        _settle(id);
        auction.claimBidFor(id, 2);
        uint256 owed = ua.claimable(lead, CURRENCY_ETH);
        assertGt(owed, 0);
        uint256 due = block.timestamp + directory.unclaimedPeriod();
        for (uint256 i; i < 3; i++) {
            uint256 s = vm.snapshotState();
            vm.warp(due - 1 + i);
            if (i == 0) {
                vm.expectRevert(
                    abi.encodeWithSelector(ISaleAdapter.CreditNotExpired.selector, lead, due)
                );
            }
            auction.expireCredit(lead, CURRENCY_ETH);
            assertEq(ua.claimable(lead, CURRENCY_ETH), i == 0 ? owed : 0);
            assertTrue(vm.revertToState(s));
        }
    }
}
