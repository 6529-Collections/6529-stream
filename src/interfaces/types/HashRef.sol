// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.37;

/// @notice A tagged content hash: which algorithm produced the digest, and the digest itself.
/// @dev Every algorithm v1 recognizes yields exactly 32 bytes, so the digest is a fixed word
///      and the struct hashes without a length prefix. Longer identifiers (a multihash or CID)
///      and locators such as an Arweave transaction ID belong in the statement's URI, not in a
///      digest.
struct HashRef {
    uint16 algorithm;
    bytes32 digest;
}

// `algorithm` values: the statement log records any non-zero ID and never interprets it. IDs 4
// and 5 (a variable-length multihash and a CID) and 6 (an Arweave transaction ID) are kept for
// identifiers a 32-byte digest cannot carry, so conventions do not assign them; the log accepts
// them like any other ID.

// keccak256
uint16 constant HASH_KECCAK256 = 1;
// SHA-256, also the content hash of the IPFS profile
uint16 constant HASH_SHA256 = 2;
// BLAKE3
uint16 constant HASH_BLAKE3 = 3;
