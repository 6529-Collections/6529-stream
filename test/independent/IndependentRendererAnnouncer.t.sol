// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.24;

import { IIndependentStream } from "src/interfaces/IIndependentStream.sol";
import { IIndependentStreamMembership } from "src/interfaces/IIndependentStreamMembership.sol";
import { Slots } from "src/interfaces/core/CoreTypes.sol";
import { IModuleSlots } from "src/interfaces/core/IModules.sol";
import { ArtistIdentity } from "src/interfaces/types/IdentityTypes.sol";
import { MockRenderer } from "../mocks/core/CoreMocks.sol";
import { IndependentStreamFixture } from "./IndependentStreamFixture.sol";
import { IndependentTokenFixture } from "./IndependentTokenFixture.sol";

/// @notice An announced RENDERER of an Independent Stream token is installed only while the
///         wallet that announced it is a wallet of the artist's account, against the real
///         accounts module: a freeze and a pending replacement hold the announcement (ID-8), and
///         an announcement by a wallet that has left the account stays held while that wallet
///         is outside the account.
contract IndependentRendererAnnouncerTest is IndependentStreamFixture {
    bytes32 internal constant EVIDENCE = keccak256("evidence");
    uint256 internal constant NEW_ROOT_KEY = 0xE5;

    MockRenderer internal next;
    address internal installed;

    function setUp() public override {
        super.setUp();
        next = new MockRenderer();
        installed = fStream.moduleOf(Slots.RENDERER);
    }

    function _announce(address by) internal returns (uint48 readyAt) {
        readyAt = uint48(block.timestamp) + fStream.moduleDelay();
        vm.prank(by);
        fStream.proposeModule(Slots.RENDERER, address(next));
        assertEq(fStream.pendingModuleAnnouncer(Slots.RENDERER), by);
    }

    function _expectHeld(address announcer) internal {
        vm.expectRevert(
            abi.encodeWithSelector(IIndependentStream.AnnouncerNotArtist.selector, announcer)
        );
        vm.prank(stranger);
        fStream.activateModule(Slots.RENDERER);
        assertEq(fStream.moduleOf(Slots.RENDERER), installed, "the installed renderer stays");
        assertEq(fStream.pendingModule(Slots.RENDERER).module, address(next), "still announced");
    }

    function test_AFreezeHoldsAnAnnouncedRenderer() public {
        uint48 readyAt = _announce(wallet);
        accountsModule.freeze(fArtistId);
        vm.warp(readyAt);
        _expectHeld(wallet);
        // No wallet of a frozen account cancels either: the announcement waits with the account.
        vm.expectRevert(
            abi.encodeWithSelector(IIndependentStreamMembership.NotArtist.selector, artist)
        );
        vm.prank(artist);
        fStream.cancelModule(Slots.RENDERER);

        // The artist takes the wallet out of the account, and the network ends the freeze: the
        // announcement is still not installed, and the root withdraws it.
        vm.prank(artist);
        delegation.revokeDelegationAddress(ALL, wallet, CONSOLIDATION);
        accountsModule.unfreeze(fArtistId);
        _expectHeld(wallet);
        vm.prank(artist);
        fStream.cancelModule(Slots.RENDERER);
        assertEq(fStream.pendingModuleAnnouncer(Slots.RENDERER), address(0));
        assertEq(fStream.moduleOf(Slots.RENDERER), installed);
    }

    function test_AFreezeThatEndsLeavesTheAccountsOwnAnnouncementUsable() public {
        uint48 readyAt = _announce(wallet);
        accountsModule.freeze(fArtistId);
        vm.warp(readyAt);
        _expectHeld(wallet);
        accountsModule.unfreeze(fArtistId);
        vm.expectEmit(address(fStream));
        emit IModuleSlots.ModuleSet(Slots.RENDERER, installed, address(next));
        vm.prank(stranger);
        fStream.activateModule(Slots.RENDERER);
        assertEq(fStream.moduleOf(Slots.RENDERER), address(next));
        assertEq(fStream.pendingModuleAnnouncer(Slots.RENDERER), address(0));
    }

    function test_AnAnnouncementByAWalletThatLeftTheAccountIsNeverInstalled() public {
        uint48 readyAt = _announce(wallet);
        vm.prank(artist);
        delegation.revokeDelegationAddress(ALL, wallet, CONSOLIDATION);
        vm.warp(readyAt + 365 days);
        _expectHeld(wallet);
        // A wallet of the account announces again, and that announcement is installed.
        MockRenderer other_ = new MockRenderer();
        vm.prank(artist);
        fStream.proposeModule(Slots.RENDERER, address(other_));
        assertEq(fStream.pendingModuleAnnouncer(Slots.RENDERER), artist);
        vm.warp(block.timestamp + fStream.moduleDelay());
        fStream.activateModule(Slots.RENDERER);
        assertEq(fStream.moduleOf(Slots.RENDERER), address(other_));
    }

    function test_AReplacementHoldsTheOldRootsAnnouncement() public {
        uint48 readyAt = _announce(artist);
        address newRoot = vm.addr(NEW_ROOT_KEY);
        ArtistIdentity memory identity = ArtistIdentity(newRoot, newRoot, PROFILE, PROFILE_DOC);
        uint64 deadline = uint64(block.timestamp + 3 days);
        accountsModule.stageReplacement(
            fArtistId,
            identity,
            EVIDENCE,
            deadline,
            _sign(
                NEW_ROOT_KEY,
                accountsModule.replacementDigest(fArtistId, identity, EVIDENCE, deadline)
            )
        );
        // During the 14-day notice no wallet acts for the account, and the wait passes.
        vm.warp(readyAt);
        _expectHeld(artist);
        vm.warp(block.timestamp + 14 days);
        // The replacement and an activation in one transaction: the old root is out by then.
        accountsModule.executeChange(fArtistId);
        _expectHeld(artist);
        assertTrue(accountsModule.isWallet(fArtistId, newRoot));
        vm.prank(newRoot);
        fStream.cancelModule(Slots.RENDERER);
        assertEq(fStream.pendingModule(Slots.RENDERER).readyAt, 0);
    }
}

/// @notice The same rule against an accounts module that answers what the test tells it, and the
///         announcer's record through every path that writes or clears it.
contract IndependentRendererAnnouncerUnitTest is IndependentTokenFixture {
    MockRenderer internal next;

    function setUp() public override {
        super.setUp();
        next = new MockRenderer();
    }

    function test_PendingModuleAnnouncer_IsTheWalletOfTheLastAnnouncement() public {
        assertEq(fs.pendingModuleAnnouncer(Slots.RENDERER), address(0));
        vm.prank(artistWallet);
        fs.proposeModule(Slots.RENDERER, address(next));
        assertEq(fs.pendingModuleAnnouncer(Slots.RENDERER), artistWallet);
        // A second announcement replaces the first, and its wallet with it.
        vm.prank(artistWallet2);
        fs.proposeModule(Slots.RENDERER, address(next));
        assertEq(fs.pendingModuleAnnouncer(Slots.RENDERER), artistWallet2);
        // No other slot has an announcer.
        assertEq(fs.pendingModuleAnnouncer(Slots.TERMS), address(0));
        assertEq(fs.pendingModuleAnnouncer(Slots.RECORDS), address(0));
    }

    function test_PendingModuleAnnouncer_IsClearedByCancelRemoveAndActivate() public {
        vm.startPrank(artistWallet);
        fs.proposeModule(Slots.RENDERER, address(next));
        fs.cancelModule(Slots.RENDERER);
        assertEq(fs.pendingModuleAnnouncer(Slots.RENDERER), address(0));
        fs.proposeModule(Slots.RENDERER, address(next));
        fs.removeModule(Slots.RENDERER);
        assertEq(fs.pendingModuleAnnouncer(Slots.RENDERER), address(0));
        fs.proposeModule(Slots.RENDERER, address(next));
        vm.stopPrank();
        vm.warp(block.timestamp + 7 days);
        fs.activateModule(Slots.RENDERER);
        assertEq(fs.pendingModuleAnnouncer(Slots.RENDERER), address(0));
    }

    function test_ActivateModule_RefusedWhileTheAnnouncerIsNoWalletOfTheArtist() public {
        vm.prank(artistWallet);
        fs.proposeModule(Slots.RENDERER, address(next));
        vm.warp(block.timestamp + 7 days);
        accounts.setWallet(IND_ARTIST, artistWallet, false);
        // Another wallet of the account calling changes nothing: the announcer is asked.
        vm.expectRevert(
            abi.encodeWithSelector(IIndependentStream.AnnouncerNotArtist.selector, artistWallet)
        );
        vm.prank(artistWallet2);
        fs.activateModule(Slots.RENDERER);
        assertEq(fs.moduleOf(Slots.RENDERER), address(renderer));
        assertEq(fs.pendingModule(Slots.RENDERER).module, address(next));
        // Once the announcer is a wallet again, anyone installs it.
        accounts.setWallet(IND_ARTIST, artistWallet, true);
        vm.prank(stranger);
        fs.activateModule(Slots.RENDERER);
        assertEq(fs.moduleOf(Slots.RENDERER), address(next));
    }

    function test_ActivateModule_RefusedWithAnEmptyAccountsSlot() public {
        vm.prank(artistWallet);
        fs.proposeModule(Slots.RENDERER, address(next));
        vm.warp(block.timestamp + 7 days);
        directory.removeModule(Slots.ACCOUNTS);
        vm.expectRevert(
            abi.encodeWithSelector(IIndependentStream.AnnouncerNotArtist.selector, artistWallet)
        );
        fs.activateModule(Slots.RENDERER);
        assertEq(fs.moduleOf(Slots.RENDERER), address(renderer));
    }

    function test_ProposeModule_RefusesADelegatedAccount() public {
        address delegated = makeAddr("delegated");
        vm.etch(delegated, abi.encodePacked(hex"ef0100", address(next)));
        vm.expectRevert(abi.encodeWithSelector(IModuleSlots.InvalidModule.selector, delegated));
        vm.prank(artistWallet);
        fs.proposeModule(Slots.RENDERER, delegated);
        assertEq(fs.pendingModule(Slots.RENDERER).readyAt, 0);
        assertEq(fs.pendingModuleAnnouncer(Slots.RENDERER), address(0));
    }
}
