// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.37;

import { Renderer } from "src/content/Renderer.sol";
import { IRenderer } from "src/interfaces/IRenderer.sol";
import { IStatementLog } from "src/interfaces/IStatementLog.sol";
import { Locator, LocatorKind } from "src/interfaces/types/ContentTypes.sol";
import { RendererBase } from "./RendererBase.sol";
import { WorkCore } from "./RendererCoreMocks.sol";

/// @notice The renderer one step below, at and one step above its limits: the bytes, escapes and
///         year digits of a record, its artists and attributes, the inline threshold, a script's
///         length and `<` count, the weight of an inlined preview and primary, the stored parts of
///         a chunk, a locator's length, a collection name, and the weight `fullTokenURI` inlines.
contract RendererLimitsTest is RendererBase {
    /// @dev `n` bytes of `ch`.
    function _fill(uint256 n, bytes1 ch) private pure returns (bytes memory out) {
        out = new bytes(n);
        for (uint256 i; i < n; i++) {
            out[i] = ch;
        }
    }

    /// @dev Installs `data` as the record of the work and checks whether the renderer accepts it.
    ///      The metadata of a refused record carries `record_status`.
    function _checkJson(bytes memory data, bool accepted) private {
        _installRaw(data, _media(_file("a", IDENTITY, "image/png"), 0));
        assertEq(_has(_out(), ".record_status"), !accepted);
    }

    /// A record of 12,288 bytes, one with 512 escapes and one with a six-digit year are accepted.
    /// One more of any of them is refused (RND-10, RND-11).
    function test_Record_LargestBytesEscapesAndYearDigits() public {
        for (uint256 i; i < 3; i++) {
            bytes memory prefix = '{"name":"n","description":"';
            bytes memory suffix = '"}';
            _checkJson(
                bytes.concat(prefix, _fill(12287 + i - prefix.length - suffix.length, "x"), suffix),
                i < 2
            );
            _checkJson(bytes.concat(prefix, _fill(511 + i, "%"), suffix), i < 2);
            _checkJson(bytes.concat('{"name":"n","year":', _fill(5 + i, "1"), "}"), i < 2);
        }
    }

    /// A record lists up to 16 artists and up to 32 attributes. One more of either is refused
    /// (RND-11, RND-12).
    function test_Record_LargestArtistAndAttributeCounts() public {
        for (uint256 k; k < 2; k++) {
            bytes memory data =
                k == 0 ? bytes('{"name":"n","artists":[') : bytes('{"name":"n","attributes":[');
            bytes memory entry = k == 0 ? bytes('"a"') : bytes('{"trait_type":"Color","value":1}');
            uint256 cap = k == 0 ? 16 : 32;
            for (uint256 j = 1; j <= cap + 1; j++) {
                data = bytes.concat(data, j == 1 ? bytes("") : bytes(","), entry);
                if (j >= cap - 1) _checkJson(bytes.concat(data, "]}"), j <= cap);
            }
        }
    }

    /// A renderer deploys with an inline threshold of 1 to 1,048,576, and reverts with
    /// `RendererThresholdInvalid` at 0 and at 1,048,577 (RND-25).
    function test_Constructor_InlineThresholdFromOneToOneMebibyte() public {
        for (uint256 k; k < 2; k++) {
            for (uint256 i; i < 3; i++) {
                uint256 n = k * 1048575 + i;
                bool ok = n != 0 && n <= 1048576;
                if (!ok) {
                    vm.expectRevert(
                        abi.encodeWithSelector(IRenderer.RendererThresholdInvalid.selector, n)
                    );
                }
                Renderer r = new Renderer(store, IStatementLog(address(disputeLog)), n);
                if (ok) assertEq(r.inlineThreshold(), n);
            }
        }
    }

    /// A script of up to 8,192 bytes that holds up to 1,024 `<` is wrapped as `animation_url`.
    /// With one byte or one `<` more it is not (RND-19).
    function test_Script_LargestLengthAndLessThanCount() public {
        for (uint256 k; k < 2; k++) {
            for (uint256 i; i < 3; i++) {
                bytes memory js = k == 0 ? _fill(8191 + i, "x") : _fill(1023 + i, "<");
                _install(_file(js, IDENTITY, "text/javascript"));
                assertEq(_has(_out(), ".animation_url"), i < 2);
            }
        }
    }

    /// An `Identity` file weighs eight times its bytes. A preview of up to 2,048 bytes
    /// (`Limits.MAX_PREVIEW_BYTES` of weight) and, at this fixture's threshold of 262,144, a
    /// primary of up to 32,768 bytes are inlined as `image`. With one byte more neither is
    /// (RND-17).
    function test_Inline_LargestPreviewAndPrimaryWeight() public {
        bytes32 main = _file("x", GZIP, "video/mp4");
        for (uint256 i; i < 3; i++) {
            _install(main, _file(new bytes(2047 + i), IDENTITY, "image/png"), _rec());
            assertEq(_has(_out(), ".image"), i < 2);
            _install(_file(new bytes(32767 + i), IDENTITY, "image/png"));
            assertEq(_has(_out(), ".image"), i < 2);
        }
    }

    /// A file whose chunk is linked from up to 3 stored parts is inlined. From 4 parts it is not
    /// (RND-17).
    function test_Inline_AChunkOfUpToThreeStoredParts() public {
        for (uint256 n = 2; n <= 4; n++) {
            (bytes32 part,) = store.writeChunk(hex"77");
            bytes32[] memory parts = new bytes32[](n);
            for (uint256 i; i < n; i++) {
                parts[i] = part;
            }
            bytes32[] memory hashes = new bytes32[](1);
            hashes[0] = store.linkChunk(parts);
            bytes32 file = store.registerManifest(hashes, n, 0, "image/png", sha256(_fill(n, "w")));
            _install(file);
            assertEq(_has(_out(), ".image"), n <= 3);
        }
    }

    /// A locator of up to `Limits.MAX_URI_BYTES` (2,048) bytes is served as `image`. One byte more
    /// is no locator (WS-40).
    function test_Locator_LongestServed() public {
        for (uint256 n = 2047; n <= 2049; n++) {
            bytes32 file = _file(abi.encode(n), GZIP, "image/png");
            _install(file);
            records.addLocator(
                ID,
                file,
                Locator(LocatorKind.IPFS, string(bytes.concat("ipfs://", _fill(n - 7, "a"))))
            );
            assertEq(_has(_out(), ".image"), n <= 2048);
        }
    }

    /// A locator of one byte is served, and an empty one is no locator (WS-40).
    function test_Locator_ShortestServed() public {
        for (uint256 n; n <= 2; n++) {
            bytes32 file = _file(abi.encode(n), GZIP, "image/png");
            _install(file);
            records.addLocator(
                ID, file, Locator(LocatorKind.IPFS, n == 0 ? "" : n == 1 ? "a" : "ab")
            );
            assertEq(_has(_out(), ".image"), n > 0);
        }
    }

    /// A collection name of up to 128 bytes is shown as the `Collection` trait. A longer name is
    /// left out.
    function test_CollectionName_LongestShown() public {
        _install(_file("x", IDENTITY, "image/png"));
        WorkCore memory w = _core();
        w.collectionId = 1;
        stream.setWork(ID, w);
        for (uint256 n = 127; n <= 129; n++) {
            bytes memory name = new bytes(n);
            for (uint256 j; j < n; j++) {
                name[j] = "A";
            }
            stream.setCollectionName(1, name);
            assertEq(bytes(_attr(_out(), "Collection")).length, n <= 128 ? n : 0);
        }
    }

    /// `fullTokenURI` inlines an `Identity` primary of up to 131,072 bytes, which is 1 MiB of
    /// weight, and reverts with `RendererNotInlineable` at one byte more (RND-21).
    function test_FullTokenURI_LargestInlinedWeight() public {
        for (uint256 n = 131071; n <= 131073; n++) {
            _install(_file(new bytes(n), IDENTITY, "image/png"));
            if (n > 131072) {
                vm.expectRevert(
                    abi.encodeWithSelector(
                        IRenderer.RendererNotInlineable.selector, address(stream), ID
                    )
                );
            }
            string memory uri = renderer.fullTokenURI(address(stream), ID);
            if (n <= 131072) assertGt(bytes(uri).length, n);
        }
    }
}
