// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.37;

import { Test } from "forge-std/Test.sol";
import { PrimarySaleTerms } from "src/libraries/PrimarySaleTerms.sol";

contract PrimarySaleTermsHarness {
    function decode(bytes memory params, uint32 legacyShare, bool independent)
        external
        pure
        returns (uint32, bytes memory, bool)
    {
        return PrimarySaleTerms.decode(params, legacyShare, independent);
    }
}

contract PrimarySaleTermsTest is Test {
    bytes32 private constant TAG = keccak256("6529STREAM_PRIMARY_TERMS_V1");
    PrimarySaleTermsHarness private harness = new PrimarySaleTermsHarness();

    function test_ErrorSelectorMatchesCompactDecoder() public pure {
        assertEq(PrimarySaleTerms.InvalidPrimarySaleTerms.selector, bytes4(0x3c416120));
    }

    function test_EmptyRetainsLegacyShare() public view {
        (uint32 share, bytes memory adapterParams, bool explicitShare) =
            harness.decode(bytes(""), 17_000, false);
        assertEq(share, 17_000);
        assertEq(adapterParams.length, 0);
        assertFalse(explicitShare);
    }

    function test_UntaggedParamsReachLegacyAdapterUnchanged() public view {
        _assertLegacy(hex"0102");
        _assertLegacy(abi.encode(bytes32("OTHER"), uint32(25_000), bytes("")));
    }

    function test_ExplicitCuratedAndIndependentBounds() public view {
        _assertShare(25_000, false);
        _assertShare(100_000, false);
        _assertShare(10_000, true);
        _assertShare(100_000, true);
    }

    function test_AdapterParamsArePreserved() public view {
        bytes memory adapterParams = hex"0102030405";
        (uint32 share, bytes memory decoded, bool explicitShare) =
            harness.decode(abi.encode(TAG, uint32(42_000), adapterParams), 25_000, false);
        assertEq(share, 42_000);
        assertEq(decoded, adapterParams);
        assertTrue(explicitShare);
    }

    function test_AdapterParamsAtWordBoundaries() public view {
        _assertAdapterLength(31);
        _assertAdapterLength(32);
        _assertAdapterLength(33);
    }

    function testFuzz_RejectsNonzeroAdapterPadding(uint8 rawLength) public {
        uint256 length = bound(rawLength, 1, 31);
        bytes memory encoded = abi.encode(TAG, uint32(25_000), new bytes(length));
        encoded[encoded.length - 1] = 0x01;
        _reject(encoded, false);
    }

    function testFuzz_ValidShares(uint32 raw, bytes memory adapterParams, bool independent)
        public
        view
    {
        uint32 minimum = independent ? 10_000 : 25_000;
        uint32 share = uint32(bound(raw, minimum, 100_000));
        (uint32 decoded, bytes memory params, bool explicitShare) =
            harness.decode(abi.encode(TAG, share, adapterParams), 0, independent);
        assertEq(decoded, share);
        assertEq(params, adapterParams);
        assertTrue(explicitShare);
    }

    function test_RejectsShareBelowProductMinimumOrAboveTotal() public {
        _reject(abi.encode(TAG, uint32(24_999), bytes("")), false);
        _reject(abi.encode(TAG, uint32(9_999), bytes("")), true);
        _reject(abi.encode(TAG, uint32(100_001), bytes("")), false);
        _reject(abi.encode(TAG, uint32(100_001), bytes("")), true);
    }

    function test_RejectsMalformedTaggedParams() public {
        _reject(abi.encodePacked(TAG, hex"01"), false);
        bytes memory valid = abi.encode(TAG, uint32(25_000), bytes(""));
        _reject(abi.encodePacked(valid, hex"00"), false);
        _reject(abi.encodePacked(valid, bytes32(0)), false);

        bytes memory badOffset = abi.encode(TAG, uint32(25_000), bytes(""));
        badOffset[95] = 0x40;
        _reject(badOffset, false);

        bytes memory badPadding = abi.encode(TAG, uint32(25_000), hex"01");
        badPadding[159] = 0x01;
        _reject(badPadding, false);

        bytes memory evenLengthPadding = abi.encode(TAG, uint32(25_000), hex"0102");
        evenLengthPadding[159] = 0x01;
        _reject(evenLengthPadding, false);

        bytes memory badWidth = abi.encode(TAG, uint32(25_000), bytes(""));
        badWidth[32] = 0x01;
        _reject(badWidth, false);
    }

    function _assertShare(uint32 expected, bool independent) private view {
        (uint32 share, bytes memory adapterParams, bool explicitShare) =
            harness.decode(abi.encode(TAG, expected, bytes("")), 0, independent);
        assertEq(share, expected);
        assertEq(adapterParams.length, 0);
        assertTrue(explicitShare);
    }

    function _assertAdapterLength(uint256 length) private view {
        bytes memory expected = new bytes(length);
        for (uint256 i; i < length; ++i) {
            expected[i] = bytes1(uint8(i + 1));
        }
        (uint32 share, bytes memory adapterParams, bool explicitShare) =
            harness.decode(abi.encode(TAG, uint32(25_000), expected), 0, false);
        assertEq(share, 25_000);
        assertEq(adapterParams, expected);
        assertTrue(explicitShare);
    }

    function _assertLegacy(bytes memory expectedParams) private view {
        (uint32 share, bytes memory adapterParams, bool explicitShare) =
            harness.decode(expectedParams, 17_000, false);
        assertEq(share, 17_000);
        assertEq(adapterParams, expectedParams);
        assertFalse(explicitShare);
    }

    function _reject(bytes memory params, bool independent) private {
        vm.expectRevert(PrimarySaleTerms.InvalidPrimarySaleTerms.selector);
        harness.decode(params, 25_000, independent);
    }
}
