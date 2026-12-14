// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.24;

import { IndependentStream6529 } from "src/independent/IndependentStream6529.sol";
import { IStream } from "src/interfaces/core/IStream.sol";
import { Limits } from "src/interfaces/types/Limits.sol";
import { CoreFixture } from "../mocks/core/CoreFixture.sol";

/// @notice A collection's name is at most `Limits.MAX_COLLECTION_NAME_BYTES` bytes, on 6529
///         Stream and on an Independent Stream token, whose one collection carries the token's
///         name. The name never changes, so the bound holds for every later read of it.
contract CollectionNameTest is CoreFixture {
    uint256 internal constant MAX = Limits.MAX_COLLECTION_NAME_BYTES;

    function _name(uint256 length) internal pure returns (string memory) {
        bytes memory name = new bytes(length);
        for (uint256 i; i < length; ++i) {
            name[i] = bytes1(uint8(0x41 + (i % 26)));
        }
        return string(name);
    }

    function test_TheBoundIs128Bytes() public pure {
        assertEq(MAX, 128);
    }

    function test_CreateCollection_ANameAtTheBoundIsStoredAndOneByteMoreIsRefused() public {
        uint256 before = stream.collectionCount();
        string memory longest = _name(MAX);
        vm.expectEmit(address(stream));
        emit IStream.CollectionCreated(before + 1, longest, bytes32(uint256(7)));
        uint256 id = stream.createCollection(longest, bytes32(uint256(7)));
        assertEq(id, before + 1);
        assertEq(stream.collectionOf(id).name, longest);

        vm.expectRevert(abi.encodeWithSelector(IStream.CollectionNameTooLong.selector, MAX + 1));
        stream.createCollection(_name(MAX + 1), bytes32(uint256(7)));
        assertEq(stream.collectionCount(), id, "a refused name takes no collection ID");
    }

    function testFuzz_CreateCollection_RefusesEveryLongerName(uint16 length) public {
        length = uint16(bound(length, MAX + 1, 20_000));
        vm.expectRevert(abi.encodeWithSelector(IStream.CollectionNameTooLong.selector, length));
        stream.createCollection(_name(length), bytes32(0));
    }

    function testFuzz_CreateCollection_AcceptsEveryNameWithinTheBound(uint8 length) public {
        length = uint8(bound(length, 0, MAX));
        uint256 id = stream.createCollection(_name(length), bytes32(0));
        assertEq(bytes(stream.collectionOf(id).name).length, length);
    }

    function test_IndependentToken_ItsNameIsBoundedBecauseItsCollectionCarriesIt() public {
        IndependentStream6529 token = new IndependentStream6529(
            _name(MAX), "S", address(facts), address(directory), 1, marketOwner, address(0)
        );
        assertEq(token.collectionOf(1).name, _name(MAX));
        vm.expectRevert(abi.encodeWithSelector(IStream.CollectionNameTooLong.selector, MAX + 1));
        new IndependentStream6529(
            _name(MAX + 1), "S", address(facts), address(directory), 1, marketOwner, address(0)
        );
    }
}
