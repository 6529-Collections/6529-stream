// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.24;

import { Test } from "forge-std/Test.sol";
import { StreamEditions6529 } from "src/core/StreamEditions6529.sol";
import { Edition, Minter } from "src/interfaces/core/CoreTypes.sol";
import { AnyAuthority, Svm } from "./AnyCall.sol";

/// @dev A master token that gives the answers the check chooses: whether a master is live, and
///      which address its RECORDS module is.
contract AnyMaster {
    bool internal live;
    address internal records;

    function set(bool live_, address records_) external {
        live = live_;
        records = records_;
    }

    function ownerOf(uint256) external view returns (address) {
        require(live, "no master");
        return address(1);
    }

    function moduleOf(bytes32) external view returns (address) {
        return records;
    }
}

/// @dev A receiver that gives the answer the check chooses to every safe transfer of copies.
contract AnyCopyReceiver {
    bytes4 internal answer;

    function set(bytes4 answer_) external {
        answer = answer_;
    }

    function onERC1155Received(address, address, uint256, uint256, bytes calldata)
        external
        view
        returns (bytes4)
    {
        return answer;
    }

    function onERC1155BatchReceived(
        address,
        address,
        uint256[] calldata,
        uint256[] calldata,
        bytes calldata
    ) external view returns (bytes4) {
        return answer;
    }
}

/// @notice Halmos proofs on the permanent ERC-1155 (`src/core/StreamEditions6529.sol`) that start
///         from any storage and make any one call: any state-changing function, any arguments,
///         any caller but the zero address, any time, and any answer from the access manager, the
///         master token and a receiver.
///         Run with `FOUNDRY_PROFILE=symbolic halmos --contract EditionsAnyCallSymbolicTest`.
/// @dev Bounds. The constructor's values stay for the URI, the marketplace owner, the access
///      manager and the TERMS module address. The two delays take any value, set through their
///      setters, which accept every value. The time is below 2^48. The stored contract URI is
///      shorter than 32 bytes at the start. String and bytes arguments are 0, 65 or 1,024 bytes
///      long, and array arguments hold 0, 1 or 2 items.
///      Halmos gives the solver one millisecond to rule a branch out and follows the branch when
///      that is too short. From any storage that sends it down branches no state can take, and
///      a loop on one of them reaches the unrolling bound. Two seconds rule them out.
/// @custom:halmos --solver-timeout-branching 2s
contract EditionsAnyCallSymbolicTest is Test {
    Svm internal constant SVM = Svm(0xF3993A62377BCd56AE39D773740A5390411E8BC9);
    address internal constant TERMS = address(0xC);
    /// @dev The storage slot of `contractURI`, which `EditionsStringSlotTest` confirms.
    uint256 internal constant CONTRACT_URI_SLOT = 4;

    StreamEditions6529 internal editions;
    AnyAuthority internal authority;
    AnyMaster internal master;
    AnyCopyReceiver internal receiver;

    /// @dev The time of the one call and the answers of everything outside the token during it.
    struct World {
        address caller;
        uint48 time;
        bool immediate;
        uint32 delay;
        bool consumes;
        bytes4 answer;
        bool live;
        address records;
    }

    function setUp() public {
        authority = new AnyAuthority();
        master = new AnyMaster();
        receiver = new AnyCopyReceiver();
        editions = new StreamEditions6529(
            address(authority), address(master), address(0xA), TERMS, new address[](0)
        );
        // The constructor wrote the two delays. Here they take any value.
        authority.set(true, 0, false);
        editions.setRebindDelay(uint48(SVM.createUint(48, "rebindDelay")));
        editions.setModuleDelay(uint48(SVM.createUint(48, "moduleDelay")));
        // Every slot the constructor did not write now holds any value.
        SVM.enableSymbolicStorage(address(editions));
    }

    /// @dev Any one call by `w.caller` at `w.time`. Returns the function called.
    function _anyCall(World memory w) internal returns (bytes4 selector) {
        // No call comes from the zero address.
        vm.assume(w.caller != address(0));
        vm.warp(w.time);
        vm.assume(uint256(vm.load(address(editions), bytes32(CONTRACT_URI_SLOT))) & 1 == 0);
        authority.set(w.immediate, w.delay, w.consumes);
        master.set(w.live, w.records);
        receiver.set(w.answer);
        bytes memory data = SVM.createCalldata("StreamEditions6529");
        selector = bytes4(data);
        vm.prank(w.caller);
        (bool ok,) = address(editions).call(data);
        ok; // Either result is allowed: the claims are about the state afterwards.
    }

    /// @dev Whether the manager lets a restricted call through.
    function _allowed(World memory w) internal pure returns (bool) {
        return w.immediate || (w.delay != 0 && w.consumes);
    }

    /// @dev Whether the zero address has no minter record.
    function _zeroIsNoMinter() internal view returns (bool) {
        Minter memory m = editions.minterOf(address(0));
        return m.activeFrom == 0 && m.removedAt == 0 && m.firstActiveFrom == 0;
    }

    /// @notice The zero address never gets a minter record. The proofs below that need it start
    ///         from storage where it has none, which this proof shows every call keeps.
    function check_AnyCallLeavesTheZeroAddressNoMinter(World memory w) public {
        vm.assume(_zeroIsNoMinter());
        _anyCall(w);
        assert(_zeroIsNoMinter());
    }

    /// @notice A sealed edition stays sealed and keeps its maximum.
    function check_AnyCallKeepsASeal(uint256 editionId, World memory w) public {
        Edition memory a = editions.editionOf(editionId);
        vm.assume(a.minter != address(0) && a.supplySealed);
        _anyCall(w);
        Edition memory b = editions.editionOf(editionId);
        assert(b.supplySealed && b.maxSupply == a.maxSupply);
    }

    /// @notice An edition always has a minter, its maximum never rises, its count of copies
    ///         never falls, and the count stays within the maximum.
    /// @dev Starts from storage where the zero address has no minter record: `rebind` relies on
    ///      that to refuse the zero address as the new minter.
    function check_AnyCallKeepsTheSupplyRules(uint256 editionId, World memory w) public {
        Edition memory a = editions.editionOf(editionId);
        vm.assume(a.minter != address(0) && a.minted <= a.maxSupply && _zeroIsNoMinter());
        _anyCall(w);
        Edition memory b = editions.editionOf(editionId);
        assert(b.minter != address(0));
        assert(b.maxSupply <= a.maxSupply && b.minted >= a.minted && b.minted <= b.maxSupply);
    }

    /// @notice An edition's minter changes only by `rebind` with the manager's consent, while the
    ///         edition is not sealed and its minter is removed.
    function check_AnyCallChangesTheMinterOnlyByARebind(uint256 editionId, World memory w) public {
        Edition memory a = editions.editionOf(editionId);
        vm.assume(a.minter != address(0));
        bool removed = editions.minterOf(a.minter).removedAt != 0;
        bytes4 selector = _anyCall(w);
        if (editions.editionOf(editionId).minter != a.minter) {
            assert(selector == editions.rebind.selector && _allowed(w));
            assert(!a.supplySealed && removed);
        }
    }

    /// @notice An edition is created only by its minter-to-be, for a master that is live.
    function check_AnyCallCreatesAnEditionOnlyForItsMinter(uint256 editionId, World memory w)
        public
    {
        vm.assume(editions.editionOf(editionId).minter == address(0));
        _anyCall(w);
        address minter = editions.editionOf(editionId).minter;
        assert(minter == address(0) || (minter == w.caller && w.live));
    }

    /// @notice The royalty of an edition changes only at a call from the TERMS module, and a
    ///         locked rate never changes or unlocks.
    function check_AnyCallChangesARoyaltyOnlyForTerms(uint256 editionId, World memory w) public {
        Edition memory a = editions.editionOf(editionId);
        vm.assume(a.minter != address(0));
        _anyCall(w);
        Edition memory b = editions.editionOf(editionId);
        if (
            a.royaltyReceiver != b.royaltyReceiver || a.royaltyRate != b.royaltyRate
                || a.royaltyRateLocked != b.royaltyRateLocked
        ) assert(w.caller == TERMS);
        if (a.royaltyRateLocked) assert(b.royaltyRateLocked && a.royaltyRate == b.royaltyRate);
    }

    /// @notice A holder's copies leave only at a call from the holder or from an operator the
    ///         holder approved.
    function check_AnyCallTakesCopiesOnlyForTheirHolder(
        uint256 editionId,
        address holder,
        World memory w
    ) public {
        uint256 held = editions.balanceOf(holder, editionId);
        bool trusted = w.caller == holder || editions.isApprovedForAll(holder, w.caller);
        _anyCall(w);
        assert(editions.balanceOf(holder, editionId) >= held || trusted);
    }

    /// @notice A holder can always transfer copies to an account without code, whatever the
    ///         manager and the master token answer. So nothing outside the token can freeze them.
    function check_AHolderCanAlwaysTransfer(
        uint256 editionId,
        address holder,
        address to,
        uint256 amount,
        World memory w
    ) public {
        uint256 held = editions.balanceOf(holder, editionId);
        uint256 there = editions.balanceOf(to, editionId);
        vm.assume(holder != address(0) && to != address(0) && to != holder && to.code.length == 0);
        vm.assume(amount <= held && there <= type(uint256).max - amount);
        vm.warp(w.time);
        authority.set(w.immediate, w.delay, w.consumes);
        master.set(w.live, w.records);
        vm.prank(holder);
        (bool ok,) = address(editions)
            .call(abi.encodeCall(editions.safeTransferFrom, (holder, to, editionId, amount, "")));
        assert(ok);
        assert(editions.balanceOf(holder, editionId) == held - amount);
        assert(editions.balanceOf(to, editionId) == there + amount);
    }
}

/// @notice The slot number the proofs above read is where the contract keeps its contract URI.
contract EditionsStringSlotTest is Test {
    function test_ContractURISlot() public {
        AnyAuthority authority = new AnyAuthority();
        authority.set(true, 0, false);
        StreamEditions6529 editions = new StreamEditions6529(
            address(authority), address(1), address(0xA), address(0xC), new address[](0)
        );
        editions.setContractURI("uri");
        // A short string sits in its own slot: the bytes, then twice the length.
        assertEq(
            vm.load(address(editions), bytes32(uint256(4))),
            bytes32(bytes("uri")) | bytes32(uint256(6))
        );
    }
}
