// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.24;

import { IUniformEditionAuction } from "src/interfaces/IUniformEditionAuction.sol";
import { EditionAuctionBase } from "./EditionAuctionBase.sol";

/// @notice A seller or fee wallet that spends all the gas it is given.
contract PayoutGasBurner {
    receive() external payable {
        uint256 x;
        while (true) {
            ++x;
        }
    }
}

/// @notice PROP-GAS-7 for the edition auction's settlement: in the widest sale the contract
///         admits, every `settle` call fits the EIP-7825 transaction cap of 16,777,216 gas in
///         Prague gas, with the intrinsic and calldata gas added.
contract UniformEditionAuctionGasCapTest is EditionAuctionBase {
    uint256 internal constant TX_GAS_CAP = 16_777_216;
    /// @dev Bids that leave step 0 for step 1: the departures the settlement sweeps.
    uint256 internal constant DEPARTURES = 400;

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

    /// @dev Neither payout wallet took its payment: the escrow holds the network's part for the
    ///      fee recipient and the rest for the seller, as `_pay` splits `revenue`.
    function _assertBothEscrowed(address sellerWallet, address feeWallet, uint256 revenue)
        internal
        view
    {
        uint256 fee = revenue - revenue * (100_000 - FEE_SHARE) / 100_000;
        assertGt(fee, 0, "a fee is due");
        assertEq(escrow.owed(feeWallet, address(0)), fee, "the network's part");
        assertEq(escrow.owed(sellerWallet, address(0)), revenue - fee, "the seller's part");
        assertEq(escrow.totalOwed(address(0)), revenue, "nothing else is escrowed");
        assertEq(sellerWallet.balance + feeWallet.balance, 0, "neither wallet was paid");
    }

    /// @dev The three worst cases at once. The ladder has 512 steps, the most a sale can have,
    ///      and every step holds a bid, so the scan reads every word of the book. The sale holds
    ///      every unit it can (2^32 - 1), nearly all at step 0, and its cap is one short of them,
    ///      so the cap binds at step 0. Step 0 has 400 departures, which the sweep takes in
    ///      chunks: 16 in the clearing call and 96 in each later one. The keeper passes the
    ///      whole order it has left in every call, the most calldata a call carries. The
    ///      payout gas is at its ceiling of 3,000,000, and the seller's wallet and the fee
    ///      recipient each burn all of it, so the clearing call pays both through the escrow.
    ///      Each call is measured with cold storage. `vm.cool` cools storage only, so the
    ///      figure adds 2,500 gas (EIP-2929: 2,600 - 100) for each of the eight contracts cooled
    ///      and the two payout wallets, whether or not the call reaches it: no less than those
    ///      accounts cost a transaction that reaches them cold.
    function test_txCap_everySettleCallOfTheWidestSale() public {
        IUniformEditionAuction.AuctionConfig memory c = defaultConfig();
        // 192 steps to a decade: the top step costs 458 times the base, so the revenue of every
        // unit at the base price is the best one and step 0 clears.
        (c.basePrice, c.stepsPerDecade, c.stepCount) = (1e17, 192, 512);
        _setConfig(c);
        // The limit rises by at most twice a call.
        for (uint256 gasLimit = 200_000; gasLimit < 3_000_000; gasLimit *= 2) {
            _setLimits(IUniformEditionAuction.Limits(uint32(gasLimit)));
        }
        _setLimits(IUniformEditionAuction.Limits(3_000_000));
        address burningSeller = address(new PayoutGasBurner());
        address burningFee = address(new PayoutGasBurner());
        economics.set(burningSeller, burningFee, FEE_SHARE);
        uint256 total = type(uint32).max;
        uint256 saleId = _open(uint32(total - 1));
        address crowd = makeAddr("crowd");
        for (uint256 i; i < DEPARTURES; ++i) {
            _bid(saleId, crowd, 0, 1);
        }
        for (uint256 step = 1; step < 512; ++step) {
            _bid(saleId, makeAddr("high"), step, 1);
        }
        _bid(saleId, makeAddr("bottom"), 0, total - DEPARTURES - 511);
        for (uint256 bidId = DEPARTURES; bidId > 0; --bidId) {
            _raise(saleId, bidId, 1);
        }
        assertEq(ua.auction(saleId).liveUnits, total, "every unit a sale can hold");
        IUniformEditionAuction.Clearing memory live = ua.clearing(saleId);
        assertEq(live.step, 0, "the cap binds at step 0");
        assertTrue(live.rationed, "step 0 is split");
        _closeOneOfOne(saleId);

        address keeper = makeAddr("keeper");
        uint256 worst;
        uint256 calls;
        for (bool settled; !settled; ++calls) {
            require(calls < 16, "settlement does not advance");
            uint256[] memory rest = lens.settlementOrderFor(saleId, keeper);
            bytes memory data = abi.encodeCall(auction.settle, (saleId, rest));
            vm.cool(address(auction));
            vm.cool(lensAddress);
            vm.cool(address(editions));
            vm.cool(address(stream));
            vm.cool(address(english));
            vm.cool(address(escrow));
            vm.cool(address(economics));
            vm.cool(address(directory));
            vm.prank(keeper);
            uint256 before = gasleft();
            (bool ok, bytes memory ret) = address(auction).call(data);
            uint256 used = before - gasleft() + 2_500 * 10;
            assertTrue(ok, "settle reverted");
            uint256 whole = _txGas(data, used);
            emit log_named_uint("settle call, whole transaction", whole);
            assertLt(whole, TX_GAS_CAP, "a settle call fits the cap");
            if (whole > worst) worst = whole;
            settled = abi.decode(ret, (bool));
        }
        emit log_named_uint("settle calls", calls);
        emit log_named_uint("the costliest settle call, whole transaction", worst);
        IUniformEditionAuction.Settlement memory s = ua.settlement(saleId);
        assertEq(s.count, total - 1);
        assertEq(s.step, 0);
        assertTrue(s.rationed);
        assertEq(s.cutoff, live.cutoff);
        assertGt(worst, 2 * 3_000_000, "both payouts burned their gas in one call");
        _assertBothEscrowed(burningSeller, burningFee, s.count * s.price);
        assertEq(
            uint8(ua.auction(saleId).status), uint8(IUniformEditionAuction.AuctionStatus.SETTLED)
        );
    }
}
