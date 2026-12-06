// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.37;

/// @title IChunkStore
/// @notice The one function an on-chain store must offer for its copy of a content-store file
///         to be checked chunk by chunk: the bytes of a chunk, looked up by their keccak256
///         hash.
/// @dev The interface is the store-adapter contract between storage media and the RECORDS
///      module (`WorkRules`). A store is never trusted for bytes: the checker
///      (`ContentStore.firstMissing` with the store as `source`) hashes what comes back and
///      compares the hash and length with the file's manifest, so a store can only answer
///      correctly or fail. `ContentStore` implements it for its own chunks, whole or linked.
///
///      A missing chunk: a store either reverts (as `ContentStore` does, `ContentChunkUnknown`)
///      or returns empty bytes; both are conforming and both count as missing.
///      `WorkRules.setFileStore` checks every chunk of the file in one call and reverts with
///      `FileNotServed` at a missing one either way, except that a store whose failed call
///      leaves the check at most 1/8 of the gas it held reverts the call with
///      `BoundedCall.BoundedCallShortfall` instead.
///
///      Serving duty: a store must never serve other bytes for a hash (they would fail the check
///      anyway), should answer with bounded gas and return data, and should keep serving every
///      chunk it once served, for good. Nothing on-chain enforces the last two: a file recorded
///      complete in a store stays recorded so even if the store stops serving (its
///      `FileStoreSet` event names the store), so a store's governance review must establish
///      that its bytes cannot be removed, and readers should prefer the content store's copy.
interface IChunkStore {
    /// @notice The bytes whose keccak256 hash is `chunkHash`. Reverts, or returns empty bytes,
    ///         when the store does not hold them; never returns other bytes.
    /// @param chunkHash The keccak256 hash of the chunk's bytes.
    /// @return data The chunk's bytes, or empty for a chunk the store does not hold.
    function chunkData(bytes32 chunkHash) external view returns (bytes memory data);
}
