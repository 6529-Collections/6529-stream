// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.24;

import { Test } from "forge-std/Test.sol";
import { Stream6529 } from "src/core/Stream6529.sol";
import { Outcome, Work } from "src/interfaces/core/CoreTypes.sol";
import { AnyAuthority, Svm } from "./AnyCall.sol";

/// @dev A receiver that gives the answer the check chooses to every safe transfer.
contract AnyReceiver {
    bytes4 internal answer;

    function set(bytes4 answer_) external {
        answer = answer_;
    }

    function onERC721Received(address, address, uint256, bytes calldata)
        external
        view
        returns (bytes4)
    {
        return answer;
    }
}

/// @notice Halmos proofs on the permanent ERC-721 (`src/core/Stream6529.sol`) that start from any
///         storage and make any one call: any state-changing function, any arguments, any caller,
///         any time, any answer from the access manager and from a receiver.
///         Run with `FOUNDRY_PROFILE=symbolic halmos --contract StreamAnyCallSymbolicTest`.
/// @dev Bounds. The constructor's values stay for the name, the symbol, the marketplace owner,
///      the access manager and the three module addresses. The two delays take any value, set
///      through their setters, which accept every value. The caller is not the zero address and
///      the time is below 2^48. The stored contract URI and the name slot of the next collection
///      hold strings shorter than 32 bytes at the start. String and bytes arguments are 0, 65 or
///      1,024 bytes long, and array arguments hold 0, 1 or 2 items.
///      Halmos gives the solver one millisecond to rule a branch out and follows the branch when
///      that is too short. From any storage that sends it down branches no state can take, and
///      a loop on one of them reaches the unrolling bound. Two seconds rule them out.
/// @custom:halmos --solver-timeout-branching 2s
contract StreamAnyCallSymbolicTest is Test {
    Svm internal constant SVM = Svm(0xF3993A62377BCd56AE39D773740A5390411E8BC9);
    Stream6529 internal stream;
    AnyAuthority internal authority;
    AnyReceiver internal receiver;

    function setUp() public {
        authority = new AnyAuthority();
        receiver = new AnyReceiver();
        stream = new Stream6529(
            address(authority),
            address(0xFAC7),
            address(0xA),
            address(0xB),
            address(0xC),
            address(0xD),
            new address[](0)
        );
        // The constructor wrote the two delays. Here they take any value.
        authority.set(true, 0, false);
        stream.setRescueDelay(uint48(SVM.createUint(48, "rescueDelay")));
        stream.setModuleDelay(uint48(SVM.createUint(48, "moduleDelay")));
        // Every slot the constructor did not write now holds any value.
        SVM.enableSymbolicStorage(address(stream));
    }

    /// @dev The time of the one call and the answers of everything outside the token during it.
    struct World {
        address caller;
        uint48 time;
        bool immediate;
        uint32 delay;
        bool consumes;
        bytes4 answer;
    }

    /// @dev The storage slots of `contractURI` and `_collections`, which
    ///      `StreamStringSlotTest.test_StringSlots` confirms against the contract.
    uint256 internal constant CONTRACT_URI_SLOT = 11;
    uint256 internal constant COLLECTIONS_SLOT = 14;

    /// @dev The slot that holds the name of collection `collectionId`, or its length.
    function _nameSlot(uint256 collectionId) internal pure returns (bytes32) {
        return bytes32(uint256(keccak256(abi.encode(collectionId, COLLECTIONS_SLOT))) + 2);
    }

    /// @dev The bound on the starting storage: the contract URI and the name slot of the next
    ///      collection hold strings shorter than 32 bytes. Solidity clears a longer stored string
    ///      in a loop before it writes a new one, and Halmos cannot follow a loop of any length.
    function _shortStrings() internal view {
        vm.assume(uint256(vm.load(address(stream), bytes32(CONTRACT_URI_SLOT))) & 1 == 0);
        uint256 next;
        unchecked {
            next = stream.collectionCount() + 1;
        }
        vm.assume(uint256(vm.load(address(stream), _nameSlot(next))) & 1 == 0);
    }

    /// @dev Any one call by `w.caller` at `w.time`. The caller is never the zero address: no
    ///      transaction or contract calls from it. Returns the function called.
    function _anyCall(World memory w) internal returns (bytes4 selector) {
        vm.assume(w.caller != address(0));
        vm.warp(w.time);
        _shortStrings();
        authority.set(w.immediate, w.delay, w.consumes);
        receiver.set(w.answer);
        bytes memory data = SVM.createCalldata("Stream6529");
        selector = bytes4(data);
        vm.prank(w.caller);
        (bool ok,) = address(stream).call(data);
        ok; // Either result is allowed: the claims are about the state afterwards.
    }

    /// @dev The holder of `tokenId`, or zero for a token that is not live.
    function _holder(uint256 tokenId) internal view returns (address holder) {
        (bool ok, bytes memory out) =
            address(stream).staticcall(abi.encodeCall(stream.ownerOf, (tokenId)));
        if (ok) holder = abi.decode(out, (address));
    }

    /// @dev Whether the manager lets a restricted call through.
    function _allowed(World memory w) internal pure returns (bool) {
        return w.immediate || (w.delay != 0 && w.consumes);
    }

    /// @notice No call changes an outcome once it is recorded.
    function check_AnyCallKeepsARecordedOutcome(uint256 tokenId, World memory w) public {
        Outcome before = stream.workOf(tokenId).outcome;
        _anyCall(w);
        assert(before == Outcome.NONE || stream.workOf(tokenId).outcome == before);
    }

    /// @notice An outcome is recorded only by the token's holder, or by `rescue` with the
    ///         manager's consent, which records RESCUED.
    function check_AnyCallRecordsAnOutcomeOnlyForTheHolderOrARescue(uint256 tokenId, World memory w)
        public
    {
        Outcome before = stream.workOf(tokenId).outcome;
        address holder = _holder(tokenId);
        bytes4 selector = _anyCall(w);
        Outcome later = stream.workOf(tokenId).outcome;
        if (later != before) {
            assert(holder != address(0));
            assert(
                w.caller == holder
                    || (selector == stream.rescue.selector
                        && later == Outcome.RESCUED
                        && _allowed(w))
            );
        }
    }

    /// @notice No call changes what was fixed when a work was minted: its item, artist,
    ///         collection, serial, kind, seed policy and seed.
    function check_AnyCallKeepsTheMintFacts(uint256 tokenId, World memory w) public {
        vm.assume(tokenId <= stream.totalMinted());
        Work memory a = stream.workOf(tokenId);
        _anyCall(w);
        Work memory b = stream.workOf(tokenId);
        assert(a.itemHash == b.itemHash && a.artistId == b.artistId);
        assert(a.collectionId == b.collectionId && a.serial == b.serial);
        assert(a.kind == b.kind && a.seedPolicy == b.seedPolicy && a.seed == b.seed);
    }

    /// @notice The royalty of a minted work changes only at a call from the TERMS module, and a
    ///         locked rate never changes or unlocks.
    function check_AnyCallChangesARoyaltyOnlyForTerms(uint256 tokenId, World memory w) public {
        vm.assume(tokenId <= stream.totalMinted());
        Work memory a = stream.workOf(tokenId);
        _anyCall(w);
        Work memory b = stream.workOf(tokenId);
        if (
            a.royaltyReceiver != b.royaltyReceiver || a.royaltyRate != b.royaltyRate
                || a.royaltyRateLocked != b.royaltyRateLocked
        ) assert(w.caller == address(0xC));
        if (a.royaltyRateLocked) assert(b.royaltyRateLocked && a.royaltyRate == b.royaltyRate);
    }

    /// @notice A token whose sale has ended stays live, and it moves only at a call from its
    ///         holder, the address approved for it, or an operator of its holder.
    function check_AnyCallMovesAFinishedWorkOnlyForItsHolder(uint256 tokenId, World memory w)
        public
    {
        address holder = _holder(tokenId);
        vm.assume(holder != address(0) && stream.workOf(tokenId).outcome != Outcome.NONE);
        bool trusted = w.caller == holder || w.caller == stream.getApproved(tokenId)
            || stream.isApprovedForAll(holder, w.caller);
        _anyCall(w);
        address later = _holder(tokenId);
        assert(later != address(0));
        assert(later == holder || trusted);
    }

    /// @notice A token still in its first sale moves or burns only at a call from its holder, the
    ///         address approved for it, an operator of its holder, or `rescue` with the manager's
    ///         consent when its holder is a removed minter.
    function check_AnyCallMovesAnUnsoldWorkOnlyForItsHolderOrARescue(
        uint256 tokenId,
        World memory w
    ) public {
        address holder = _holder(tokenId);
        vm.assume(holder != address(0) && stream.workOf(tokenId).outcome == Outcome.NONE);
        bool trusted = w.caller == holder || w.caller == stream.getApproved(tokenId)
            || stream.isApprovedForAll(holder, w.caller);
        bool removed = stream.minterOf(holder).removedAt != 0;
        bytes4 selector = _anyCall(w);
        if (_holder(tokenId) != holder) {
            assert(trusted || (selector == stream.rescue.selector && removed && _allowed(w)));
        }
    }

    /// @notice The holder of a live token can always transfer it, whatever the manager answers
    ///         and with no code at the facts address or at any module address. So nothing outside
    ///         the token can freeze it.
    function check_AHolderCanAlwaysTransfer(uint256 tokenId, address to, World memory w) public {
        address holder = _holder(tokenId);
        vm.assume(holder != address(0) && to != address(0));
        vm.warp(w.time);
        authority.set(w.immediate, w.delay, w.consumes);
        vm.prank(holder);
        (bool ok,) =
            address(stream).call(abi.encodeCall(stream.transferFrom, (holder, to, tokenId)));
        assert(ok);
        assert(_holder(tokenId) == to);
    }

    /// @notice The counters only go up, by at most one a call, so no token ID or collection ID
    ///         is used twice.
    /// @dev Each comparison comes before its subtraction. A subtraction that underflowed would
    ///      revert this function, and Halmos counts a revert as no failure.
    function check_AnyCallOnlyCountsUp(World memory w) public {
        uint256 minted = stream.totalMinted();
        uint256 burned = stream.totalBurned();
        uint256 collections = stream.collectionCount();
        _anyCall(w);
        uint256 mintedLater = stream.totalMinted();
        uint256 burnedLater = stream.totalBurned();
        uint256 collectionsLater = stream.collectionCount();
        assert(mintedLater >= minted && mintedLater - minted <= 1);
        assert(burnedLater >= burned && burnedLater - burned <= 1);
        assert(collectionsLater >= collections && collectionsLater - collections <= 1);
    }

    /// @notice A content hash that names a token always names one, and it names the same token
    ///         for as long as that token is live.
    function check_AnyCallKeepsTheTokenOfAContent(bytes32 contentHash, World memory w) public {
        uint256 named = stream.tokenOfContent(contentHash);
        vm.assume(named != 0);
        bool live = _holder(named) != address(0);
        _anyCall(w);
        uint256 later = stream.tokenOfContent(contentHash);
        assert(later != 0);
        // A burn in this call leaves the name in place; only a later mint replaces it.
        if (live) assert(later == named);
    }
}

/// @notice Confirms, with Foundry, the two storage slots the Halmos checks above read directly.
///         It is a separate contract because `setUp` above calls a Halmos cheat code, which
///         Foundry does not have.
contract StreamStringSlotTest is Test {
    function test_StringSlots() public {
        AnyAuthority authority = new AnyAuthority();
        authority.set(true, 0, false);
        Stream6529 stream = new Stream6529(
            address(authority),
            address(0xFAC7),
            address(0xA),
            address(0xB),
            address(0xC),
            address(0xD),
            new address[](0)
        );
        stream.setContractURI("uri");
        uint256 id = stream.createCollection("name", bytes32(0));
        // A short string sits in its slot with twice its length in the last byte.
        assertEq(
            vm.load(address(stream), bytes32(uint256(11))),
            bytes32(bytes("uri")) | bytes32(uint256(6))
        );
        bytes32 nameSlot = bytes32(uint256(keccak256(abi.encode(id, uint256(14)))) + 2);
        assertEq(vm.load(address(stream), nameSlot), bytes32(bytes("name")) | bytes32(uint256(8)));
    }
}
