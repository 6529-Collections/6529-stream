// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.37;

import { IERC2981 } from "@openzeppelin/contracts/interfaces/IERC2981.sol";
import { IERC1155 } from "@openzeppelin/contracts/token/ERC1155/IERC1155.sol";
import { Edition } from "./CoreTypes.sol";

/// @title IEditions
/// @notice A permanent ERC-1155 of editions: 6529 Stream Editions, and each Independent Stream
///         artist's own. It holds who owns each copy and each edition's supply. An edition's ID is
///         its master's token ID in `stream()`.
/// @dev The seam (ADR 0010). A minter creates the edition of an existing master and becomes
///      its only minter, until the network rebinds the edition; it mints within the maximum and
///      seals the supply once. A sealed maximum never grows. The TERMS module sets royalties.
///      No module can move a copy.
///      Caller checks. On 6529 Stream Editions every function "for the network only" or "for
///      the contract's admin only" is restricted (role and delay: docs/audit/roles.md): it
///      reverts with OpenZeppelin's `AccessManagedUnauthorized` for a caller the authority
///      refuses, or the authority's own error (`AccessManagerNotScheduled`,
///      `AccessManagerNotReady`, `AccessManagerExpired`) for a delayed caller whose call is not
///      scheduled and ready. On an Independent Stream editions contract the network's
///      functions take a direct call by an account the directory's AccessManager lets call
///      the same function on the directory with no delay
///      (`IIndependentStreamMembership.NotNetwork` otherwise), and the admin's functions a
///      call by a wallet of the artist's account (`NotArtist` otherwise).
interface IEditions is IERC1155, IERC2981 {
    /// @notice An edition was created.
    /// @param editionId The edition (its master's token ID).
    /// @param minter Its one minter.
    /// @param maxSupply The maximum until the seal (`type(uint40).max`: no cap).
    /// @param royaltyReceiver The royalty receiver; nonzero unless the rate is zero.
    /// @param royaltyRate The royalty rate, out of 100,000.
    event EditionCreated(
        uint256 indexed editionId,
        address indexed minter,
        uint40 maxSupply,
        address royaltyReceiver,
        uint24 royaltyRate
    );
    /// @notice Copies were minted in a primary sale.
    /// @param editionId The edition.
    /// @param to The buyer.
    /// @param amount The copies.
    /// @param unitPrice The price per copy in wei, as the minter reports it.
    event EditionMinted(
        uint256 indexed editionId, address indexed to, uint256 amount, uint256 unitPrice
    );
    /// @notice The edition's supply was fixed for good.
    /// @param editionId The edition.
    /// @param supply The final maximum.
    event EditionSupplySealed(uint256 indexed editionId, uint256 supply);
    /// @notice The network moved an edition with no seal to another minter.
    /// @param editionId The edition.
    /// @param previous The removed minter.
    /// @param minter The new minter.
    event EditionRebound(
        uint256 indexed editionId, address indexed previous, address indexed minter
    );
    /// @notice An edition's royalty receiver or rate was set by the TERMS module. Not emitted
    ///         when the edition is created: `EditionCreated` carries the first receiver and rate.
    /// @param editionId The edition.
    /// @param receiver The receiver now.
    /// @param rate The rate now.
    event RoyaltySet(uint256 indexed editionId, address receiver, uint24 rate);
    /// @notice An edition's royalty rate was fixed for good. Emitted by every `lockRoyaltyRate`
    ///         call, a repeated one included.
    /// @param editionId The edition.
    event RoyaltyRateLocked(uint256 indexed editionId);
    /// @notice ERC-4906: an edition's metadata changed.
    /// @param _tokenId The edition.
    event MetadataUpdate(uint256 _tokenId);
    /// @notice ERC-4906: a range of editions' metadata changed.
    /// @param _fromTokenId The first.
    /// @param _toTokenId The last.
    event BatchMetadataUpdate(uint256 _fromTokenId, uint256 _toTokenId);
    /// @notice The marketplace owner changed.
    /// @param previousOwner The owner before.
    /// @param newOwner The owner now.
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);
    /// @notice ERC-7572: the contract-level metadata changed.
    event ContractURIUpdated();
    /// @notice The contract-level metadata URI was set; carries the value, which ERC-7572's
    ///         `ContractURIUpdated` does not, so the URI can be rebuilt from logs alone.
    /// @param uri The URI now.
    event ContractURISet(string uri);
    /// @notice The wait before a rebind was set: by the network, or at deployment with its
    ///         launch value (`previous` zero).
    /// @param previous The wait before.
    /// @param next The wait now.
    event RebindDelaySet(uint48 previous, uint48 next);

    /// @notice The edition already exists.
    error EditionExists(uint256 editionId);
    /// @notice The edition does not exist.
    error UnknownEdition(uint256 editionId);
    /// @notice The caller is not the edition's minter; or, to seal, it is removed or waiting to
    ///         become active; or, to mint an edition that is not sealed, it is not an active
    ///         minter.
    error NotEditionMinter(uint256 editionId, address caller);
    /// @notice The mint would pass the maximum.
    error SupplyExceeded(uint256 editionId);
    /// @notice The edition is sealed, or the seal is below the count minted or above the maximum.
    error InvalidSeal(uint256 editionId);
    /// @notice The edition does not exist or has a seal, its minter is not removed for
    ///         `rebindDelay`, or the new minter is not active.
    error NotRebindable(uint256 editionId);
    /// @notice The rate is over 100,000, is nonzero with a zero receiver, or is locked and would
    ///         change.
    error InvalidRoyalty();
    /// @notice The caller may not emit metadata updates.
    error NotMetadataSource(address caller);

    /// @notice How long after a minter's removal the network may rebind its unsealed editions.
    ///         A setting of the network, 14 days at deployment; not a fixed promise. Read when a
    ///         rebind is attempted.
    /// @return The wait, in seconds.
    function rebindDelay() external view returns (uint48);

    /// @notice Sets `rebindDelay`, at once. The network only. Zero is allowed.
    /// @param next The new wait, in seconds.
    function setRebindDelay(uint48 next) external;

    /// @notice The ERC-721 of masters (`IStream`).
    /// @return The master token contract.
    function stream() external view returns (address);

    /// @notice Creates the edition of an existing, live master. An active minter only; it
    ///         becomes the edition's only minter. An edition ID is used once: the master's
    ///         token ID can never get a second edition, so whichever active minter creates it
    ///         first holds it (until a rebind), and a seal at zero closes that master's edition
    ///         forever.
    /// @dev Reverts with `IModules.NotMinter` unless the caller may mint now, then as the
    ///      master contract's `ownerOf` does for a token that is burned or was never minted
    ///      (`ERC721NonexistentToken`), then with `EditionExists`, then `InvalidRoyalty`.
    /// @param editionId The master's token ID.
    /// @param maxSupply The creator's cap, or zero for none until the seal.
    /// @param royaltyReceiver The royalty receiver.
    /// @param royaltyRate The royalty rate, out of 100,000.
    function create(
        uint256 editionId,
        uint40 maxSupply,
        address royaltyReceiver,
        uint24 royaltyRate
    ) external;

    /// @notice Mints copies within the maximum. The edition's minter only; a removed minter
    ///         mints only an edition it sealed before its removal. The master is not read here:
    ///         an edition whose master was burned (its sale canceled) can still be minted by its
    ///         minter. Burning the master does not by itself stop `uri`: the burned master's
    ///         renderer draws the edition from the record the master keeps, and `uri` reverts
    ///         only where it would for a live master (no renderer, a failing one, or a pinned one
    ///         whose code changed).
    /// @dev Reverts with `NotEditionMinter`, then `SupplyExceeded`, then as OpenZeppelin's
    ///      ERC-1155 mint does for a zero `to` or a receiver contract that does not accept the
    ///      copies (`ERC1155InvalidReceiver`, or the receiver's own revert).
    /// @param to The buyer.
    /// @param editionId The edition.
    /// @param amount The copies.
    /// @param unitPrice The price per copy in wei (logged).
    function mint(address to, uint256 editionId, uint256 amount, uint256 unitPrice) external;

    /// @notice Fixes the supply, once, between the count minted and the maximum. The edition's
    ///         minter only, while it is not removed: a removed minter seals nothing, so an
    ///         edition still open at its removal waits for the network's `rebind`. On 6529
    ///         Stream Editions a minter added again after a removal seals nothing until it is
    ///         active again, and until then mints only editions sealed before its removal; an
    ///         Independent Stream sale contract seals whenever the contract does not read it as
    ///         removed (`minterRemovedAt`). A seal is one-way; a seal at zero closes the edition
    ///         for good.
    /// @dev Reverts with `NotEditionMinter`, then `InvalidSeal`.
    /// @param editionId The edition.
    /// @param supply The final maximum.
    function seal(uint256 editionId, uint40 supply) external;

    /// @notice Moves an edition with no seal to another active minter, `rebindDelay` after its
    ///         own minter was removed. The network only. Copies already minted stay and count
    ///         toward the maximum; the new minter seals at or above them.
    /// @dev Reverts as the caller check does, then with `NotRebindable`.
    /// @param editionId The edition.
    /// @param minter The new minter.
    function rebind(uint256 editionId, address minter) external;

    /// @notice Burns the caller's own copies. They still count toward the maximum. Reverts as
    ///         OpenZeppelin's ERC-1155 burn does when the caller holds fewer copies
    ///         (`ERC1155InsufficientBalance`).
    /// @param editionId The edition.
    /// @param amount The copies.
    function burn(uint256 editionId, uint256 amount) external;

    /// @notice Sets an edition's royalty receiver and rate. The TERMS module only. A locked rate
    ///         cannot change; the receiver still can. A nonzero rate needs a nonzero receiver.
    /// @dev Reverts with `IModuleSlots.NotModule` for any other caller, then `UnknownEdition`,
    ///      then `InvalidRoyalty`.
    /// @param editionId An existing edition.
    /// @param receiver The receiver.
    /// @param rate The rate, out of 100,000.
    function setRoyalty(uint256 editionId, address receiver, uint24 rate) external;

    /// @notice Fixes an edition's royalty rate for good. The TERMS module only. The lock is the
    ///         edition's own: `IStream.lockRoyaltyRate` on its master does not set it.
    /// @dev Reverts with `IModuleSlots.NotModule` for any other caller, then `UnknownEdition`.
    /// @param editionId An existing edition.
    function lockRoyaltyRate(uint256 editionId) external;

    /// @notice Emits ERC-4906 for an edition or a range. Only the TERMS module and the master
    ///         token's RECORDS module; any other caller reverts with `NotMetadataSource`. The
    ///         IDs are not checked: a range may name editions that do not exist.
    /// @param fromEditionId The first edition.
    /// @param toEditionId The last (equal to the first for one).
    function emitMetadataUpdate(uint256 fromEditionId, uint256 toEditionId) external;

    /// @notice Sets the marketplace owner. The contract's admin only.
    /// @param next The new owner.
    function setOwner(address next) external;

    /// @notice Sets the contract-level metadata URI. The contract's admin only.
    /// @param uri The URI.
    function setContractURI(string calldata uri) external;

    /// @notice An edition (empty, with a zero minter, if it does not exist).
    /// @dev `maxSupply` changes meaning at the seal: while the sale runs (`supplySealed` false)
    ///      it is the creator's cap, `type(uint40).max` when there is none; once sealed it is
    ///      the final maximum the minter fixed (`EditionSupplySealed`), which `minted` may still
    ///      be below. The original cap can then be read only from the `EditionCreated` event.
    /// @param editionId The edition.
    /// @return The edition.
    function editionOf(uint256 editionId) external view returns (Edition memory);

    /// @notice When `account` was removed as a minter of this contract; zero while it is not
    ///         removed. A removed minter seals nothing. An Independent Stream editions contract
    ///         answers the current time for every account while the directory's
    ///         INDEPENDENT_STREAM slot is empty.
    /// @param account The account.
    /// @return The removal time, or zero.
    function minterRemovedAt(address account) external view returns (uint256);

    /// @notice The marketplace owner.
    /// @return The owner.
    function owner() external view returns (address);

    /// @notice ERC-7572 contract-level metadata URI.
    /// @return The URI.
    function contractURI() external view returns (string memory);
}
