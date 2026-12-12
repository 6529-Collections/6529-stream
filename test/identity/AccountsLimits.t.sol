// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.37;

import { IArtistRegistry } from "src/interfaces/IArtistRegistry.sol";
import { AccountsFixture } from "./AccountsFixture.sol";

/// @notice `Accounts` and `ConsolidationAdapter` one second below, at and one second above each
///         compiled wait, and at the adapter's read bound: an own change, a replacement's notice,
///         a freeze, a contest's lapse, and the registrations the adapter reads.
contract AccountsLimitsTest is AccountsFixture {
    /// An own change runs 2 days after it is staged and a replacement 14 days after. One second
    /// earlier `executeChange` is `ChangeNotDue` (ID-5, ID-6).
    function test_ExecuteChange_OpensWhenTheOwnChangeDelayOrTheNoticeEnds() public {
        for (uint256 k; k < 2; k++) {
            for (uint256 i; i < 3; i++) {
                uint256 s = vm.snapshotState();
                if (k == 0) _stage(artistKey, _identity(wallet, payout));
                else _stageReplacement(_identity(newRoot, payout), newKey);
                uint256 due = block.timestamp + (k == 0 ? 2 days : 14 days);
                vm.warp(due - 1 + i);
                if (i == 0) {
                    vm.expectRevert(
                        abi.encodeWithSelector(
                            IArtistRegistry.ChangeNotDue.selector, artistId, uint48(due)
                        )
                    );
                }
                registry.executeChange(artistId);
                assertEq(
                    registry.authorityOf(artistId), i == 0 ? artist : k == 0 ? wallet : newRoot
                );
                assertTrue(vm.revertToState(s));
            }
        }
    }

    /// A freeze ends 14 days after its placement, and a contested replacement lapses 90 days after
    /// the contest. One second earlier the wallet still cannot act, and `expireContest` is
    /// `ContestNotExpired` (ID-7, ID-8).
    function test_FreezeAndContest_LapseAtFourteenAndNinetyDays() public {
        for (uint256 i; i < 3; i++) {
            uint256 s = vm.snapshotState();
            vm.prank(network);
            registry.freeze(artistId);
            skip(14 days - 1 + i);
            assertEq(registry.isWallet(artistId, artist), i > 0);
            assertTrue(vm.revertToState(s));
            s = vm.snapshotState();
            _stageReplacement(_identity(newRoot, payout), newKey);
            vm.prank(artist);
            registry.cancelChange(artistId);
            uint256 due = block.timestamp + 90 days;
            vm.warp(due - 1 + i);
            if (i == 0) {
                vm.expectRevert(
                    abi.encodeWithSelector(
                        IArtistRegistry.ContestNotExpired.selector, artistId, uint48(due)
                    )
                );
            }
            registry.expireContest(artistId);
            assertEq(registry.isWallet(artistId, artist), i > 0);
            assertTrue(vm.revertToState(s));
        }
    }

    /// The adapter reads at most `MAX_REGISTRATIONS_READ` (4) registrations in each direction: it
    /// finds a live registration that is the third or the fourth of a pair, and not one that is
    /// the fifth. A registration counts until the second before its expiry (LIM-ID-30).
    function test_IsConsolidated_ReadsFourRegistrationsUpToTheirExpiry() public {
        for (uint256 j; j < 2; j++) {
            address a = j == 0 ? artist : wallet2;
            address b = j == 0 ? wallet2 : artist;
            uint256 before = vm.snapshotState();
            _delegate(b, a, FAR);
            for (uint256 n = 3; n <= 5; n++) {
                uint256 s = vm.snapshotState();
                for (uint256 k = 1; k < n; k++) {
                    _delegate(a, b, block.timestamp);
                }
                uint256 due = block.timestamp + 10;
                _delegate(a, b, due);
                for (uint256 i; i < 3; i++) {
                    vm.warp(due - 1 + i);
                    assertEq(adapter.isConsolidated(artist, wallet2), n <= 4 && i == 0);
                }
                assertTrue(vm.revertToState(s));
            }
            assertTrue(vm.revertToState(before));
        }
    }
}
