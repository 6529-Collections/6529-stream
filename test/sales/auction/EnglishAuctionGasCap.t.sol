// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.24;

import { Outcome } from "src/interfaces/core/CoreTypes.sol";
import { IEnglishAuction } from "src/interfaces/IEnglishAuction.sol";
import { SaleKind } from "src/interfaces/types/SaleTypes.sol";
import { AuctionFixture } from "./AuctionFixture.sol";
import { BidderContract } from "./AuctionMocks.sol";

/// @notice A seller or fee wallet that spends all the gas it is given.
contract GasBurningWallet {
    receive() external payable {
        uint256 x;
        while (true) {
            ++x;
        }
    }
}

/// @notice PROP-GAS-7 for the English auction's settlement: with every fallback taken at once,
///         one `settle` fits the EIP-7825 transaction cap of 16,777,216 gas in Prague gas, with
///         the intrinsic and calldata gas added.
contract EnglishAuctionGasCapTest is AuctionFixture {
    uint256 internal constant TX_GAS_CAP = 16_777_216;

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

    /// @dev The seller's wallet and the fee recipient each burn the whole `PAYOUT_GAS`, so both
    ///      payments go to the escrow, and the winner's receiver hook burns the whole
    ///      `DELIVERY_GAS`, so the work stays as a pending delivery. Called by a keeper that has
    ///      no part in the sale and measured with cold storage. `vm.cool` cools storage only, so
    ///      the figure adds 2,500 gas (EIP-2929: 2,600 - 100) for each of the nine accounts
    ///      cooled, whether or not the call reaches it: no less than those accounts cost a
    ///      transaction that reaches them cold.
    function test_txCap_settleWithEveryFallback() public {
        address burningSeller = address(new GasBurningWallet());
        address burningFee = address(new GasBurningWallet());
        policy.setTerms(SaleKind.ENGLISH_AUCTION, "", burningSeller, FEE_SHARE);
        (uint64 revision,,) = economics.revisions(keccak256("PRODUCT_STREAM"));
        economics.setFeeTerms(keccak256("PRODUCT_STREAM"), revision, burningFee, FEE_SHARE);
        BidderContract winner = new BidderContract(IEnglishAuction(address(auction)));
        winner.set(false, false, true);
        uint256 saleId = _start(1);
        winner.bid{ value: 1 ether }(saleId, address(0));
        _end(saleId);

        bytes memory data = abi.encodeCall(IEnglishAuction.settle, (saleId));
        vm.cool(address(auction));
        vm.cool(address(stream));
        vm.cool(address(escrow));
        vm.cool(address(economics));
        vm.cool(address(directory));
        vm.cool(address(ledger));
        vm.cool(address(winner));
        vm.cool(burningSeller);
        vm.cool(burningFee);
        vm.prank(makeAddr("keeper"));
        uint256 before = gasleft();
        (bool ok,) = address(auction).call(data);
        uint256 used = before - gasleft() + 2_500 * 9;
        assertTrue(ok, "settle reverted");

        uint256 total = _txGas(data, used);
        emit log_named_uint("settle with every fallback, execution", used);
        emit log_named_uint("settle with every fallback, whole transaction", total);
        assertLt(total, TX_GAS_CAP);
        assertGt(used, auction.PAYOUT_GAS() * 2 + auction.DELIVERY_GAS(), "every fallback ran");
        assertEq(escrow.owed(burningSeller, address(0)), 0.9 ether, "the seller's part");
        assertEq(escrow.owed(burningFee, address(0)), 0.1 ether, "the network's part");
        assertEq(auction.pendingDelivery(saleId), address(winner), "the delivery waits");
        assertEq(uint256(stream.workOf(1).outcome), uint256(Outcome.SOLD));
    }
}
