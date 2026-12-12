// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.37;

import { Test } from "forge-std/Test.sol";
import { ClaimRouter } from "src/economics/ClaimRouter.sol";
import { Splits } from "src/economics/Splits.sol";
import { IAssetAllowlist } from "src/economics/interfaces/IAssetAllowlist.sol";
import { IClaimRouter } from "src/economics/interfaces/IClaimRouter.sol";
import { IRevenueEscrow } from "src/economics/interfaces/IRevenueEscrow.sol";
import { ISplitLedger } from "src/economics/interfaces/ISplitLedger.sol";
import { ISplitWallet } from "src/economics/interfaces/ISplitWallet.sol";
import { IEconomicsResolver } from "src/interfaces/IEconomicsResolver.sol";
import { PRODUCT_STREAM } from "src/interfaces/types/EconomicsTypes.sol";
import { AuctionFixture } from "../sales/auction/AuctionFixture.sol";

/// @dev A split ledger stand-in that answers one to every call, so that only the claim
///      router's own batch limits refuse a batch.
contract OnePerItem {
    fallback() external {
        assembly ("memory-safe") {
            mstore(0, 1)
            return(0, 32)
        }
    }
}

/// @notice The claim router and the payee list one step below, at and one step above their limits:
///         the claims of a batch, the signature bytes of a batch that continues on failure, the
///         entries of a payee list and the total of its shares.
contract EconomicsLimitsTest is Test {
    ClaimRouter private router;

    function setUp() public {
        router = new ClaimRouter(ISplitLedger(address(new OnePerItem())));
    }

    /// A batch takes 50 plain claims or 20 signed ones, and 8 of either with `continueOnFailure`.
    /// One more is `TooManyClaims` (ECO-30).
    function test_Claim_LargestBatchOfEachKind() public {
        for (uint256 k; k < 4; k++) {
            bool signed = k % 2 == 1;
            bool more = k >= 2;
            uint256 max = more ? 8 : signed ? 20 : 50;
            for (uint256 n = max - 1; n <= max + 1; n++) {
                uint256[] memory amounts;
                if (n > max) {
                    vm.expectRevert(abi.encodeWithSelector(IClaimRouter.TooManyClaims.selector, n));
                }
                if (signed) amounts = router.claimSigned(new IClaimRouter.SignedClaim[](n), more);
                else amounts = router.claim(new IClaimRouter.Claim[](n), more);
                if (n <= max) {
                    assertEq(amounts.length, n);
                    for (uint256 i; i < n; i++) {
                        assertEq(amounts[i], 1);
                    }
                }
            }
        }
    }

    /// With `continueOnFailure`, the signatures of a batch total at most
    /// `MAX_CONTINUE_SIGNATURE_BYTES` (131,072). One byte more is `SignaturesTooLong`.
    function test_ClaimSigned_LargestSignatureBytesOfAContinuingBatch() public {
        for (uint256 n = 131071; n <= 131073; n++) {
            IClaimRouter.SignedClaim[] memory a = new IClaimRouter.SignedClaim[](3);
            a[0].signature = new bytes(65536);
            a[1].signature = new bytes(65535);
            a[2].signature = new bytes(n - 131071);
            if (n > 131072) {
                vm.expectRevert(abi.encodeWithSelector(IClaimRouter.SignaturesTooLong.selector, n));
            }
            uint256[] memory result = router.claimSigned(a, true);
            if (n <= 131072) assertEq(result[2], 1);
        }
    }

    /// @dev `Splits.validate` takes calldata, so the test calls it through this contract.
    function validate(ISplitWallet.Payee[] calldata p) external view returns (bool) {
        Splits.validate(p);
        return true;
    }

    /// A payee list has 1 to 64 entries whose shares sum to exactly 100,000. An empty list and one
    /// of 65 entries are `PayeeCountOutOfRange`, and a total one off is `SharesDoNotSum` (ECO-8).
    function test_Validate_LargestPayeeListAndExactShareTotal() public {
        for (uint256 k; k < 2; k++) {
            for (uint256 i; i < 3; i++) {
                uint256 count = k * 63 + i;
                ISplitWallet.Payee[] memory p = new ISplitWallet.Payee[](count);
                for (uint256 j; j < count; j++) {
                    p[j] = ISplitWallet.Payee(
                        0, address(uint160(100 + j)), j == 0 ? uint32(100001 - count) : 1
                    );
                }
                bool ok = count != 0 && count <= 64;
                if (!ok) {
                    vm.expectRevert(
                        abi.encodeWithSelector(ISplitWallet.PayeeCountOutOfRange.selector, count)
                    );
                }
                bool received = this.validate(p);
                if (ok) assertTrue(received);
            }
        }
        ISplitWallet.Payee[] memory one = new ISplitWallet.Payee[](1);
        for (uint32 total = 99999; total <= 100001; total++) {
            one[0] = ISplitWallet.Payee(0, address(100), total);
            if (total != 100000) {
                vm.expectRevert(abi.encodeWithSelector(ISplitWallet.SharesDoNotSum.selector, total));
            }
            bool ok = this.validate(one);
            if (total == 100000) assertTrue(ok);
        }
    }
}

/// @notice The split ledger, the escrow, the economics resolver and the asset allowlist of the
///         auction fixture one step below, at and one step above their limits: the second a marked
///         share and an escrow credit are due, the last second a deposit joins an escrow window,
///         the largest fee share and royalty rate, the smallest increment floor and the largest
///         opening bid.
contract EconomicsStackLimitsTest is AuctionFixture {
    /// A marked share is forfeited, and an escrow credit expires, once the unclaimed period in
    /// force has passed. One second earlier `forfeit` is `MarkNotDue` and `expire` is
    /// `CreditNotExpired` (ECO-44, ECO-45, ECO-46).
    function test_ForfeitAndExpire_OpenWhenTheUnclaimedPeriodEnds() public {
        ISplitWallet.Payee[] memory p = new ISplitWallet.Payee[](1);
        p[0] = ISplitWallet.Payee(0, alice, 100000);
        address w = ledger.createWallet(p, 0);
        vm.deal(w, 1);
        ledger.mark(p, 0, address(0), 0);
        escrow.depositETH{ value: 1 }(bob);
        uint256 due = block.timestamp + directory.unclaimedPeriod();
        for (uint256 i; i < 3; i++) {
            uint256 s = vm.snapshotState();
            vm.warp(due - 1 + i);
            if (i == 0) {
                vm.expectRevert(
                    abi.encodeWithSelector(ISplitLedger.MarkNotDue.selector, w, address(0), 0, due)
                );
            }
            ledger.forfeit(p, 0, address(0), 0);
            if (i == 0) {
                vm.expectRevert(
                    abi.encodeWithSelector(
                        IRevenueEscrow.CreditNotExpired.selector, bob, address(0), due
                    )
                );
            }
            escrow.expire(bob, address(0));
            assertEq(w.balance, i == 0 ? 1 : 0);
            assertEq(escrow.owed(bob, address(0)), i == 0 ? 1 : 0);
            assertTrue(vm.revertToState(s));
        }
    }

    /// A deposit in the last second before a window's first credit has aged joins the window, and
    /// the whole window is due one period after that deposit. A deposit from the second the first
    /// credit has aged opens a new window and leaves the first credit due (ECO-45).
    function test_ExpirableAt_ADepositJoinsAWindowUntilItsFirstCreditHasAged() public {
        uint256 opened = block.timestamp;
        uint256 period = directory.unclaimedPeriod();
        escrow.depositETH{ value: 1 }(bob);
        for (uint256 i; i < 3; i++) {
            uint256 s = vm.snapshotState();
            uint256 second = opened + period - 1 + i;
            vm.warp(second);
            escrow.depositETH{ value: 2 }(bob);
            assertEq(escrow.expirableAt(bob, address(0), second), i == 0 ? 0 : 1);
            for (uint256 j; j < 3; j++) {
                uint256 atTime = opened + 2 * period - 1 + j;
                uint256 expected = atTime >= second + period ? 3 : 1;
                assertEq(escrow.expirableAt(bob, address(0), atTime), expected);
            }
            assertTrue(vm.revertToState(s));
        }
    }

    /// A product's fee share is below 100,000 and its royalty rate at most 100,000. A share of
    /// 100,000 and a rate of 100,001 are `InvalidEconomics` (ECO-2).
    function test_SetFeeTermsAndSetRoyaltyRate_LargestShareAndRate() public {
        for (uint32 n = 99999; n <= 100001; n++) {
            uint256 s = vm.snapshotState();
            if (n >= 100000) vm.expectRevert(IEconomicsResolver.InvalidEconomics.selector);
            economics.setFeeTerms(PRODUCT_STREAM, 1, feeRecipient, n);
            assertEq(economics.economics(PRODUCT_STREAM).feeShare, n >= 100000 ? 25000 : n);
            if (n > 100000) vm.expectRevert(IEconomicsResolver.InvalidEconomics.selector);
            economics.setRoyaltyRate(PRODUCT_STREAM, 1, n);
            assertEq(economics.economics(PRODUCT_STREAM).royaltyRate, n > 100000 ? 6529 : n);
            assertTrue(vm.revertToState(s));
        }
    }

    /// An asset's increment floor is at least 1 wei and its opening bid at most 2^96 - 1. A floor
    /// of zero is `InvalidIncrementFloor`, and an opening bid of 2^96 is `OpeningBidAboveCeiling`.
    function test_SetIncrementFloorAndSetOpeningBid_SmallestFloorAndLargestOpeningBid() public {
        for (uint256 i; i < 3; i++) {
            uint256 s = vm.snapshotState();
            if (i == 0) vm.expectRevert(IAssetAllowlist.InvalidIncrementFloor.selector);
            allowlist.setIncrementFloor(address(0), 1, i);
            assertEq(allowlist.incrementFloor(address(0)), i == 0 ? FLOOR : i);
            assertTrue(vm.revertToState(s));
            s = vm.snapshotState();
            uint256 n = uint256(type(uint96).max) - 1 + i;
            if (i == 2) {
                vm.expectRevert(
                    abi.encodeWithSelector(
                        IAssetAllowlist.OpeningBidAboveCeiling.selector, n, type(uint96).max
                    )
                );
            }
            allowlist.setOpeningBid(address(0), 1, n);
            assertEq(allowlist.openingBid(address(0)), i == 2 ? 0 : n);
            assertTrue(vm.revertToState(s));
        }
    }

    receive() external payable { }
}
