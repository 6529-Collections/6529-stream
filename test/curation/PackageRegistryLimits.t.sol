// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.37;

import { IPackageRegistry } from "src/interfaces/IPackageRegistry.sol";
import { MintFacts } from "src/interfaces/core/CoreTypes.sol";
import {
    MoveAuthorization,
    PackageItem,
    Party,
    PartyRole
} from "src/interfaces/types/PackageTypes.sol";
import { StreamHashing } from "src/interfaces/types/StreamHashing.sol";
import { CurationBase } from "./CurationBase.sol";

/// @notice The package registry one step below, at and one step above three limits: the nodes of
///         an item's proof, the last move nonce of a storage word and the parties of an item.
contract PackageRegistryLimitsTest is CurationBase {
    /// `isApprovedItem` places an item with a proof of up to 32 nodes. With 33 nodes it answers
    /// false (CUR-24).
    function test_isApprovedItem_LongestProof() public {
        bytes32 h = keccak256("item");
        for (uint256 n = 31; n <= 33; n++) {
            bytes32[] memory proof = new bytes32[](n);
            bytes32 node = StreamHashing.leaf(h);
            for (uint256 i; i < n; i++) {
                bytes32 next = keccak256(abi.encode(i));
                proof[i] = next;
                node = keccak256(node < next ? abi.encode(node, next) : abi.encode(next, node));
            }
            _register(node);
            assertEq(registry.isApprovedItem(node, h, proof), n <= 32);
        }
    }

    /// Move nonces are stored 255 to a word: nonce 254 is the last of the first word, and 255 and
    /// 256 share the second. Each revocation writes one slot and spends only its own nonce
    /// (CUR-11).
    function test_revokeMove_AWordHolds255Nonces() public {
        _ready(keccak256("new work"));
        uint256 artist = _id(lead);
        bytes32[3] memory slots;
        for (uint256 i; i < 3; i++) {
            uint256 n = 254 + i;
            assertFalse(registry.isMoveNonceUsed(artist, n));
            vm.record();
            vm.prank(lead);
            registry.revokeMove(artist, n);
            (, bytes32[] memory writes) = vm.accesses(address(registry));
            assertEq(writes.length, 1);
            slots[i] = writes[0];
            for (uint256 j; j < 3; j++) {
                assertEq(registry.isMoveNonceUsed(artist, 254 + j), j <= i);
            }
        }
        assertNotEq(slots[0], slots[1]);
        assertEq(slots[1], slots[2]);
    }

    /// An item has 1 to 16 parties. `preview` answers for 1, 2, 15 and 16 parties, and reverts
    /// with `InvalidLeadArtist` for none and with `InvalidItem` for 17 (CUR-6).
    function test_preview_PartyCountFromOneToSixteen() public {
        for (uint256 k; k < 2; k++) {
            for (uint256 i; i < 3; i++) {
                uint256 n = k * 15 + i;
                PackageItem memory p = _item(lead, bytes32(uint256(123)));
                p.parties = new Party[](n);
                for (uint256 j; j < n; j++) {
                    p.parties[j] = Party(
                        j == 0 ? lead : address(uint160(j + 100)),
                        uint8(j == 0 ? PartyRole.ARTIST : PartyRole.COLLABORATOR)
                    );
                }
                MoveAuthorization memory m;
                bytes memory input = _request(0, p, new bytes32[](0), m);
                if (n == 0) vm.expectRevert(IPackageRegistry.InvalidLeadArtist.selector);
                if (n > 16) {
                    vm.expectRevert(
                        abi.encodeWithSelector(IPackageRegistry.InvalidItem.selector, _hash(p))
                    );
                }
                (MintFacts memory f,) = registry.preview(stream, input);
                if (n > 0 && n <= 16) assertEq(f.itemHash, _hash(p));
            }
        }
    }
}
