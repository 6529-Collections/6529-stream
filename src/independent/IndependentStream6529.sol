// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.37;

import { IERC165 } from "@openzeppelin/contracts/utils/introspection/IERC165.sol";
import { Installable } from "../core/Installable.sol";
import { StreamBase } from "../core/StreamBase.sol";
import { IIndependentStreamMembership } from "../interfaces/IIndependentStreamMembership.sol";
import { IIndependentStream } from "../interfaces/IIndependentStream.sol";
import { PendingModule, Slots } from "../interfaces/core/CoreTypes.sol";
import { IModuleSlots } from "../interfaces/core/IModules.sol";
import { IStream } from "../interfaces/core/IStream.sol";
import { IndependentStreamMembership } from "./IndependentStreamMembership.sol";

/// @title IndependentStream6529
/// @notice An Independent Stream artist's own ERC-721 of 1/1s: the same plain permanent token as
///         6529 Stream (`StreamBase`) with a different gate (ADR 0010). Permanent once deployed: a
///         full contract, never behind a proxy or a clone.
/// @dev What differs from 6529 Stream, through the hooks of `StreamBase` and one `_update`
///      override that records who minted:
///      - Minters: whoever the Independent Stream module the directory names says may mint for this
///        token (`IIndependentStreamGate.canMint`). A delisted artist's token stops minting at
///        once. An empty INDEPENDENT_STREAM slot stops minting here, and more elsewhere: the
///        partner editions contract creates and seals no edition and rebinds none, `rescue`
///        waits, and in `EnglishAuction` a bid on a running sale of this token and `restart`
///        revert with `TargetNotAllowed`, and `settle` credits the high bid back and leaves the
///        work unsold. Transfers, and finishing a sale by an account that minted here, do not
///        read the INDEPENDENT_STREAM slot.
///      - Finishing a sale: an account that minted here (`hasMinted`) records the outcome of, or
///        burns, a token it still holds with no outcome, whatever the Independent Stream module
///        says later. A hostile Independent Stream module can therefore mint junk into this token,
///        but it can never move, burn or re-record a token another account holds or one that is
///        sold.
///      - Rescue: the network moves a token that an account which minted here still holds with no
///        outcome, once `rescueDelay` (the network's setting) has passed since the Independent
///        Stream module removed that account.
///      - Modules: TERMS and RECORDS are the directory's shared `INDEPENDENT_TERMS` and
///        `INDEPENDENT_RECORDS`; RENDERER is this token's own slot, administered by the artist,
///        with the waiting period `moduleDelay` (the network's setting, 7 days at deployment).
///        An announced renderer is installed only while the wallet that announced it is still a
///        wallet of the artist's account, so a freeze or a pending replacement of the account
///        holds the announcement, and an announcement by a wallet that has left the account
///        stays held for as long as that wallet is outside the account.
///      - Admin: any wallet of the artist's account (the collection page and the renderer).
///      - Network: whoever the directory's AccessManager lets call the same function on the
///        directory at once (`rescue`, `setRescueDelay`, `setModuleDelay`): only a direct call
///        by a member of a role with no execution delay; a call through the manager's `execute`,
///        or by a role with a delay, is refused.
///      - Artist: every work minted here names this token's artist (`InvalidMint` otherwise).
///      One collection, created at deployment and named by the token. No records, items,
///      locators, vaults or custody live here: records are in the shared `StreamWorkFacts6529`, the
///      rules in the shared modules, and an unsold work stays in the network's sale contract.
contract IndependentStream6529 is StreamBase, IndependentStreamMembership, IIndependentStream {
    /// @inheritdoc IModuleSlots
    uint48 public moduleDelay = 7 days;
    /// @inheritdoc IIndependentStream
    mapping(address account => bool) public hasMinted;

    address private _renderer;
    PendingModule private _pendingRenderer;
    /// @dev The wallet that announced `_pendingRenderer`; zero while nothing is announced.
    address private _pendingRendererBy;

    /// @notice Deploys the artist's token with its one collection and, if given, its renderer.
    ///         Reverts with `InvalidConfig` for a zero record contract or directory, or an artist
    ///         ID that is zero or over 160 bits, and with `IStream.CollectionNameTooLong` for a
    ///         name over `Limits.MAX_COLLECTION_NAME_BYTES` bytes (the collection carries it).
    /// @param name_ The ERC-721 name, also the one collection's name.
    /// @param symbol_ The ERC-721 symbol.
    /// @param facts_ The permanent record contract (`IWorkFacts`), nonzero.
    /// @param directory_ The permanent directory, nonzero.
    /// @param artistId_ The artist, nonzero and at most 160 bits.
    /// @param owner_ The first marketplace owner.
    /// @param renderer_ The first RENDERER module (zero for none), installed at once and not
    ///        checked for code.
    constructor(
        string memory name_,
        string memory symbol_,
        address facts_,
        address directory_,
        uint256 artistId_,
        address owner_,
        address renderer_
    )
        StreamBase(name_, symbol_, facts_, owner_)
        IndependentStreamMembership(directory_, artistId_)
    {
        if (facts_ == address(0)) {
            revert InvalidConfig();
        }
        emit ModuleDelaySet(0, moduleDelay);
        _createCollection(name_, bytes32(0));
        if (renderer_ != address(0)) _setRenderer(renderer_);
    }

    // ------------------------------------------------------------------------- module slots

    /// @inheritdoc IModuleSlots
    function moduleOf(bytes32 slot) public view returns (address) {
        return slot == Slots.RENDERER ? _renderer : _sharedModule(slot);
    }

    /// @inheritdoc IModuleSlots
    function pendingModule(bytes32 slot) external view returns (PendingModule memory p) {
        if (slot == Slots.RENDERER) p = _pendingRenderer;
    }

    /// @inheritdoc IIndependentStream
    function pendingModuleAnnouncer(bytes32 slot) external view returns (address announcer) {
        if (slot == Slots.RENDERER) announcer = _pendingRendererBy;
    }

    /// @inheritdoc IModuleSlots
    /// @dev The network, not the artist: the wait protects the token's collectors.
    function setModuleDelay(uint48 next) external {
        _requireNetwork();
        emit ModuleDelaySet(moduleDelay, next);
        moduleDelay = next;
    }

    /// @inheritdoc IModuleSlots
    /// @dev Any wallet of the artist's account; RENDERER only (`NotLocalSlot`).
    function proposeModule(bytes32 slot, address module) external {
        _requireArtist();
        _requireLocal(slot);
        if (!Installable.isInstallable(module)) revert InvalidModule(module);
        uint48 readyAt = uint48(block.timestamp) + moduleDelay;
        _pendingRenderer = PendingModule(module, readyAt);
        _pendingRendererBy = msg.sender;
        emit ModuleProposed(slot, module, readyAt);
    }

    /// @inheritdoc IModuleSlots
    /// @dev Anyone, once the wait has passed and while the wallet that announced the module is a
    ///      wallet of the artist's account (`AnnouncerNotArtist` otherwise). The account's
    ///      wallets are asked at this call: none answers while the account is frozen or being
    ///      replaced, and a wallet that has left the account does not answer.
    function activateModule(bytes32 slot) external {
        _requireLocal(slot);
        PendingModule memory p = _pendingRenderer;
        if (p.readyAt == 0 || block.timestamp < p.readyAt) revert ModuleNotReady(slot);
        address announcer = _pendingRendererBy;
        if (!_isArtist(announcer)) revert AnnouncerNotArtist(announcer);
        _clearPending();
        _setRenderer(p.module);
    }

    /// @inheritdoc IModuleSlots
    /// @dev Any wallet of the artist's account; RENDERER only (`NotLocalSlot`).
    function cancelModule(bytes32 slot) external {
        _requireArtist();
        _requireLocal(slot);
        PendingModule memory p = _pendingRenderer;
        if (p.readyAt == 0) revert ModuleNotReady(slot);
        _clearPending();
        emit ModuleCancelled(slot, p.module);
    }

    /// @inheritdoc IModuleSlots
    /// @dev Any wallet of the artist's account; RENDERER only (`NotLocalSlot`).
    function removeModule(bytes32 slot) external {
        _requireArtist();
        _requireLocal(slot);
        _clearPending();
        _setRenderer(address(0));
    }

    /// @inheritdoc IIndependentStreamMembership
    function isMinter(address account) external view returns (bool) {
        return _gateCanMint(account);
    }

    /// @inheritdoc IERC165
    /// @dev `IModuleSlots`, `IIndependentStream`, `IIndependentStreamMembership`, and what
    ///      `StreamBase` answers.
    function supportsInterface(bytes4 interfaceId) public view override returns (bool) {
        return interfaceId == type(IModuleSlots).interfaceId
            || interfaceId == type(IIndependentStream).interfaceId
            || interfaceId == type(IIndependentStreamMembership).interfaceId
            || super.supportsInterface(interfaceId);
    }

    // ------------------------------------------------------------------------------ internal

    /// @dev Records the minter of every new token (`hasMinted`); transfers and burns are
    ///      OpenZeppelin's, unchanged.
    function _update(address to, uint256 tokenId, address auth)
        internal
        override
        returns (address from)
    {
        from = super._update(to, tokenId, auth);
        if (from == address(0) && !hasMinted[msg.sender]) hasMinted[msg.sender] = true;
    }

    function _requireLocal(bytes32 slot) private pure {
        if (slot != Slots.RENDERER) revert NotLocalSlot(slot);
    }

    /// @dev Forgets the announced renderer and the wallet that announced it.
    function _clearPending() private {
        delete _pendingRenderer;
        delete _pendingRendererBy;
    }

    function _setRenderer(address module) private {
        emit ModuleSet(Slots.RENDERER, _renderer, module);
        _renderer = module;
    }

    // ------------------------------------------------------------------------------- hooks

    function _moduleOf(bytes32 slot) internal view override returns (address) {
        return moduleOf(slot);
    }

    function _isMinter(address account) internal view override returns (bool) {
        return _gateCanMint(account);
    }

    function _wasMinter(address account) internal view override returns (bool) {
        return hasMinted[account];
    }

    function _minterRemovedAt(address account) internal view override returns (uint256) {
        return hasMinted[account] ? _gateRemovedAt(account) : 0;
    }

    /// @dev Only this token's own artist.
    function _takesArtist(uint256 artistId_) internal view override returns (bool) {
        return artistId_ == artistId;
    }

    /// @dev The artist; `createCollection` is refused for everyone (one collection).
    function _checkAdmin() internal view override {
        if (msg.sig == IStream.createCollection.selector) revert OneCollection();
        _requireArtist();
    }

    function _checkNetwork() internal view override {
        _requireNetwork();
    }
}
