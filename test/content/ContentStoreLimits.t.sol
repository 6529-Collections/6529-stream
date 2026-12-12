// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.37;

import { ContentStore } from "src/content/ContentStore.sol";
import { IContentStore } from "src/interfaces/IContentStore.sol";
import { SSTORE2 } from "src/libraries/SSTORE2.sol";
import { ContentBase } from "./ContentBase.sol";

/// @notice The content store one step below, at and one step above its limits: the bytes of a
///         chunk, the parts of a linked chunk, the chunks of a manifest and the length those
///         chunks fit. The last two tests pin behavior as built.
contract ContentStoreLimitsTest is ContentBase {
    function setUp() public {
        store = new ContentStore();
    }

    /// `writeChunk` takes a chunk of up to `CHUNK_SIZE` (24,575) bytes and `linkChunk` 1 to
    /// `MAX_PARTS` (256) parts. One byte or one part more reverts, and so does a link of no part
    /// (WS-24).
    function test_WriteChunkAndLinkChunk_LargestChunkAndPartCount() public {
        (bytes32 part,) = store.writeChunk(hex"11");
        for (uint256 i; i < 3; i++) {
            uint256 n = 24574 + i;
            if (i == 2) {
                vm.expectRevert(abi.encodeWithSelector(SSTORE2.SSTORE2ChunkTooLarge.selector, n));
            }
            (bytes32 h,) = store.writeChunk(new bytes(n));
            if (i < 2) assertEq(store.chunkData(h).length, n);
            for (uint256 k; k < 2; k++) {
                n = 255 * k + i;
                bytes32[] memory parts = new bytes32[](n);
                for (uint256 j; j < n; j++) {
                    parts[j] = part;
                }
                if (n == 0 || n > 256) {
                    vm.expectRevert(
                        abi.encodeWithSelector(IContentStore.ContentPartCountInvalid.selector, n)
                    );
                }
                h = store.linkChunk(parts);
                if (n > 0 && n <= 256) assertEq(store.chunkData(h).length, n);
            }
        }
    }

    /// A manifest has 1 to `MAX_CHUNKS` (4,096) chunks, and its length must need exactly that
    /// many: one chunk holds up to 24,575 bytes, and two chunks start at 24,576 (WS-26).
    function test_RegisterManifest_LargestChunkCountAndTheLengthItsChunksFit() public {
        for (uint256 k; k < 2; k++) {
            for (uint256 i; i < 3; i++) {
                uint256 n = k * 4095 + i;
                if (n == 0 || n == 4097) {
                    vm.expectRevert(
                        abi.encodeWithSelector(IContentStore.ContentChunkCountInvalid.selector, n)
                    );
                }
                bytes32 id = store.registerManifest(
                    new bytes32[](n), 24575 * n, 0, "a/b", bytes32(uint256(1))
                );
                if (n > 0 && n <= 4096) assertEq(store.fileInfo(id).chunkCount, n);
            }
        }
        for (uint256 n = 24574; n <= 24576; n++) {
            for (uint256 count = 1; count <= 2; count++) {
                bool valid = count == 1 ? n <= 24575 : n > 24575;
                if (!valid) {
                    vm.expectRevert(
                        abi.encodeWithSelector(
                            IContentStore.ContentLengthInvalid.selector, n, count
                        )
                    );
                }
                bytes32 id =
                    store.registerManifest(new bytes32[](count), n, 0, "a/b", bytes32(uint256(1)));
                if (valid) assertEq(store.fileInfo(id).length, n);
            }
        }
    }

    // ----------------------------------------------------------------------------------- as built

    /// As built, a chunk's pointer holds a STOP byte followed by the chunk, so the pointer of the
    /// empty chunk has one byte of code. The chunk reads back empty, and writing it again returns
    /// the same pointer (INV-CNT-1).
    function test_WriteChunk_TheEmptyChunkHasOneByteOfCode() public {
        (bytes32 hash, address pointer) = store.writeChunk(hex"");
        assertEq(pointer.code, hex"00");
        assertEq(store.chunkData(hash), hex"");
        (, address same) = store.writeChunk(hex"");
        assertEq(same, pointer);
    }

    /// As built, `read` checks only the chunks its range touches. In a file whose first chunk has
    /// the wrong length, a read that touches that chunk reverts with `ContentChunkLengthMismatch`,
    /// and a read of the sound second chunk succeeds. The file never completes (WS-27, INV-CNT-4).
    function test_Read_ASoundRangeOfAnIncompleteFileReads() public {
        bytes32[] memory hashes = new bytes32[](2);
        (hashes[0],) = store.writeChunk(hex"");
        bytes32[] memory single = new bytes32[](1);
        single[0] = hashes[0];
        bytes32 small = store.registerManifest(single, 1, 0, "a/b", bytes32(uint256(1)));
        assertFalse(store.isComplete(small));
        assertEq(store.read(small, 0, 0), hex"");
        (hashes[1],) = store.writeChunk(hex"41");
        uint256 size = store.CHUNK_SIZE();
        bytes32 id = store.registerManifest(hashes, size + 1, 0, "a/b", bytes32(uint256(1)));
        assertFalse(store.isComplete(id));
        vm.expectRevert(
            abi.encodeWithSelector(
                IContentStore.ContentChunkLengthMismatch.selector, id, 0, size, 0
            )
        );
        store.read(id, 0, 1);
        assertEq(store.read(id, size, 1), hex"41");
        assertEq(store.readChunk(id, 1), hex"41");
    }
}
