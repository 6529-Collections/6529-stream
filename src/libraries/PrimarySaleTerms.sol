// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.37;

/// @title PrimarySaleTerms
/// @notice Reads a creator's signed primary-sale share from a package item's sale parameters.
/// @dev Parameters without the tag retain the legacy share and reach the sale adapter unchanged.
///      Tagged values have one canonical form:
///      `abi.encode(TAG, uint32 primaryNetworkShare, bytes adapterParams)`.
library PrimarySaleTerms {
    bytes32 internal constant TAG = keccak256("6529STREAM_PRIMARY_TERMS_V1");
    uint32 internal constant DENOMINATOR = 100_000;
    uint32 internal constant CURATED_MINIMUM = 25_000;
    uint32 internal constant INDEPENDENT_MINIMUM = 10_000;

    /// @notice Tagged parameters are malformed or name a share outside the product's range.
    error InvalidPrimarySaleTerms();

    /// @notice Reads the signed primary share and the parameters for the sale adapter.
    /// @param params The item's signed sale parameters.
    /// @param legacyShare The share used when the parameters have no envelope tag.
    /// @param independent Whether the work is an Independent Stream work.
    /// @return primaryNetworkShare The network's share of primary sale proceeds, out of 100,000.
    /// @return adapterParams The adapter's own parameters, unchanged for a legacy item.
    /// @return explicitShare True when the item signed a share.
    function decode(bytes memory params, uint32 legacyShare, bool independent)
        internal
        pure
        returns (uint32 primaryNetworkShare, bytes memory adapterParams, bool explicitShare)
    {
        primaryNetworkShare = legacyShare;
        adapterParams = params;
        bytes32 expectedTag = TAG;
        bool malformed;
        // An untagged value is opaque. A tagged ABI head has the share at +64, offset at +96,
        // bytes length at +128 and adapter data at +160. The returned bytes view is read-only.
        assembly ("memory-safe") {
            let n := mload(params)
            if gt(n, 31) {
                if eq(mload(add(params, 0x20)), expectedTag) {
                    let bad := lt(n, 128)
                    if iszero(bad) {
                        let share := mload(add(params, 0x40))
                        let dataLength := mload(add(params, 0x80))
                        bad := iszero(eq(mload(add(params, 0x60)), 96))
                        bad := or(bad, gt(share, DENOMINATOR))
                        let minimum :=
                            sub(
                                CURATED_MINIMUM,
                                mul(
                                    iszero(iszero(independent)),
                                    sub(CURATED_MINIMUM, INDEPENDENT_MINIMUM)
                                )
                            )
                        bad := or(bad, lt(share, minimum))
                        // The rounded extent enforces word alignment; the bound also rejects overflow.
                        bad := or(bad, gt(dataLength, sub(n, 128)))
                        bad := or(bad, iszero(eq(and(add(dataLength, 31), not(31)), sub(n, 128))))
                        let remainder := and(dataLength, 31)
                        if remainder {
                            // n is the allocated buffer length, regardless of its declared data length.
                            bad := or(bad, shl(mul(remainder, 8), mload(add(params, n))))
                        }
                        primaryNetworkShare := share
                    }
                    malformed := iszero(iszero(bad))
                    adapterParams := add(params, 0x80)
                    explicitShare := 1
                }
            }
        }
        if (malformed) revert InvalidPrimarySaleTerms();
    }
}
