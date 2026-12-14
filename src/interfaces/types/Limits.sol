// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.37;

/// @title Limits
/// @notice Bounds on every user-supplied array or blob the interfaces accept. Each bound keeps
///         the worst-case transaction well inside the EIP-7825 (Fusaka) cap of 16,777,216 gas
///         per transaction, and keeps loops over user data bounded (ADR 0001 engineering rules).
/// @dev Constants only; nothing here is linked bytecode. Content-store bounds (`CHUNK_SIZE`,
///      `MAX_CHUNKS`) are defined by `IContentStore`, and the split-vault payee bound by
///      `Splits.MAX_PAYEES`. Worst cases, at 22,100 gas per new storage word:
///      - `PackageRegistry.authorize`: one `acceptedAs` read per party and one check per payee
///        (at most one payee per party), so at most 16 cold reads of acceptances on the start
///        path;
///      - `IWorkFacts.open`: per media file, one content-store read and two stored words (the
///        file ID and its role): under 2,000,000 Prague gas of execution at 32 files, 16
///        parties and a 64-byte license ID, called cold, which
///        `WorkGasCapTest.test_txCap_openRecordAtEveryBound` asserts (the descriptive record is
///        a content-store file, so only its ID is stored);
///      - locators: under 1M gas at this bound, and `preferredLocator` scans at most 16
///        locators inside `tokenURI`'s 8M budget.
library Limits {
    /// @notice Parties (artists and collaborators) per package item, and so payees per item.
    uint256 internal constant MAX_PARTIES = 16;
    /// @notice Media files per work.
    uint256 internal constant MAX_MEDIA_FILES = 32;
    /// @notice Bytes of a license's SPDX identifier.
    uint256 internal constant MAX_LICENSE_ID_BYTES = 64;
    /// @notice Locators per file of a work.
    uint256 internal constant MAX_LOCATORS_PER_FILE = 16;
    /// @notice Bytes of a locator URI the renderer prints. A locator URI is a content address
    ///         of at most 66 bytes (`Locator`), well inside it. The statement log has its own
    ///         bound (`StatementLog.MAX_URI_BYTES`).
    uint256 internal constant MAX_URI_BYTES = 2_048;
    /// @notice Bytes of a descriptive record file (12 KiB, about half of a content-store chunk,
    ///         so one chunk always holds it): the renderer's cost per byte of a record is
    ///         bounded by it.
    uint256 internal constant MAX_RECORD_BYTES = 12_288;
    /// @notice Artists listed in a descriptive record.
    uint256 internal constant MAX_ARTISTS = 16;
    /// @notice Stored bytes of a PREVIEW media file the renderer can inline, an `Identity` file
    ///         counting eight times (`Renderer._weight`): a preview is a small image the renderer
    ///         inlines next to a primary file, so an `Identity` preview is at most 2 KiB and a
    ///         `Base64` one 16 KiB of text. `Gzip` and `GzipBase64` files are never inlined.
    ///         The renderer applies this bound (`Renderer.PREVIEW_LIMIT`), which is what keeps
    ///         `tokenURI` within its 8M budget with every other cap reached as well; no contract
    ///         refuses a larger preview, which the renderer serves by locator. A larger preview
    ///         (a video, say) belongs in the media list as an AUXILIARY file.
    uint256 internal constant MAX_PREVIEW_BYTES = 16_384;
    /// @notice Bytes of a collection's name. The token contracts refuse a longer name when the
    ///         collection is created (`IStream.CollectionNameTooLong`), so the cost of reading a
    ///         collection, which `tokenURI` pays for every work in it, is bounded. An Independent
    ///         Stream token's one collection carries the token's name, so the bound holds for
    ///         that name too.
    uint256 internal constant MAX_COLLECTION_NAME_BYTES = 128;
    /// @notice Nodes in a Merkle proof (package items and allowlists): enough for 2^32 leaves.
    uint256 internal constant MAX_PROOF_DEPTH = 32;
}
