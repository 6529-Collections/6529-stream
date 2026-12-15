// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.37;

import { AccessManaged } from "@openzeppelin/contracts/access/manager/AccessManaged.sol";
import { ISplitFactory } from "../economics/interfaces/ISplitFactory.sol";
import { Splits } from "../economics/Splits.sol";
import { Edition, Slots, Work } from "../interfaces/core/CoreTypes.sol";
import { IEditions } from "../interfaces/core/IEditions.sol";
import { IIndependentStreamGate } from "../interfaces/core/IIndependentStreamGate.sol";
import { IModuleSlots } from "../interfaces/core/IModules.sol";
import { IStream } from "../interfaces/core/IStream.sol";
import { ITerms } from "../interfaces/core/ITerms.sol";
import { IIndependentStreamRegistry } from "../interfaces/IIndependentStreamRegistry.sol";

/// @title StreamTerms
/// @notice The TERMS module (replaceable): the royalty policy of existing works, for 6529 Stream
///         and its editions and, through the directory's `INDEPENDENT_TERMS` slot, for Independent
///         Stream tokens. It is the only caller of the tokens' royalty setters.
///         - The royalty rate changes only through the token's RECORDS module, which checked
///           every party's consent and the network's call; a master's edition follows it.
///         - The rate is locked for good only through the RECORDS module; an edition not
///           locked yet is locked with its master, at the master's rate. Anyone can lock the
///           edition of a work whose rate is already locked ({lockEditionRoyaltyRate}).
///         - The network alone lowers its share of a work's royalties, never raises it. The
///           caller states the seller, fee recipient and current share; they must derive the
///           receiver the token stores, so this module stores nothing per work. The fee
///           recipient must be the split ledger's network fee vault (`ISplitFactory.network`,
///           fixed in permanent code), so the share that goes down is always the network's:
///           the two parties cannot be stated the other way round. The new split vault is
///           deployed before it is set, so royalties never point at an address without code.
/// @dev For an Independent Stream token (any token but `stream` and its editions) the new share may
///      not exceed the Independent Stream module's current share for that token
///      (`IIndependentStreamGate.feeShareOf`), which only ever goes down. An Independent Stream
///      pair needs no pairing here: unless the network paired a token itself (`setEditions`), a
///      token's partner is the one the Independent Stream module lists
///      (`IIndependentStreamRegistry.entry(token).partner`), read when it is needed, so a
///      master's rate change reaches its edition and the share of an Independent Stream edition
///      can be lowered. While the directory's INDEPENDENT_STREAM slot is empty that listing
///      cannot be read. A call that changes the royalty of a token whose partner or share would
///      come from it then reverts with `IndependentStreamModuleMissing`, and neither the master
///      nor its edition changes. The view {editionsOf} answers zero in that case.
contract StreamTerms is AccessManaged, ITerms {
    /// @notice The network paired an editions contract with a token contract.
    /// @param token The ERC-721 token contract.
    /// @param editions The editions contract.
    event EditionsSet(address indexed token, address editions);

    /// @notice The editions contract's `stream()` is not the token, or it is already paired.
    /// @param token The token contract.
    /// @param editions The editions contract.
    error InvalidEditions(address token, address editions);
    /// @notice The work or edition does not exist.
    error UnknownWork(address token, uint256 tokenId);
    /// @notice The directory's INDEPENDENT_STREAM slot is empty, so the Independent Stream
    ///         module's listing of the token (its partner, its fee share) cannot be read and the
    ///         token's royalty is not changed.
    /// @param token The token contract whose listing was needed.
    error IndependentStreamModuleMissing(address token);

    /// @notice The split factory that deploys royalty vaults.
    address public immutable splitFactory;
    /// @notice 6529 Stream, the one token that is not Independent Stream.
    address public immutable stream;
    /// @notice The directory, through which the Independent Stream module is found.
    address public immutable directory;

    mapping(address token => address editions) private _editionsOf;
    mapping(address editions => address token) private _tokenOfEditions;

    /// @notice Deploys the module and pairs a nonzero `editions_` with `stream_`. Reverts with
    ///         `InvalidEditions` when a nonzero `editions_` answers `stream()` with another
    ///         address, and without that error when its `stream()` call itself fails (an
    ///         `editions_` without code included). A zero `editions_` pairs nothing.
    /// @param authority_ The AccessManager (the network).
    /// @param splitFactory_ The split factory.
    /// @param stream_ 6529 Stream.
    /// @param editions_ 6529 Stream Editions, paired with `stream_` (or zero).
    /// @param directory_ The directory.
    constructor(
        address authority_,
        address splitFactory_,
        address stream_,
        address editions_,
        address directory_
    ) AccessManaged(authority_) {
        splitFactory = splitFactory_;
        stream = stream_;
        directory = directory_;
        if (editions_ != address(0)) _pair(stream_, editions_);
    }

    // ------------------------------------------------------------------ the RECORDS module

    /// @inheritdoc ITerms
    /// @dev The receiver stays as it is. The edition, if one exists, takes the same rate. For a
    ///      token other than 6529 Stream that the network paired with no editions contract
    ///      here, the edition is found through the Independent Stream module: while the
    ///      INDEPENDENT_STREAM slot is empty the call reverts with
    ///      `IndependentStreamModuleMissing` and neither rate changes.
    function setRoyaltyRate(address token, uint256 tokenId, uint24 rate) external {
        _onlyRecords(token);
        address editions = _editionsToFollow(token);
        Work memory w = IStream(token).workOf(tokenId);
        IStream(token).setRoyalty(tokenId, w.royaltyReceiver, rate);
        if (editions == address(0)) return;
        Edition memory e = IEditions(editions).editionOf(tokenId);
        if (e.minter != address(0)) {
            IEditions(editions).setRoyalty(tokenId, e.royaltyReceiver, rate);
        }
    }

    /// @inheritdoc ITerms
    /// @dev The edition is found as in {setRoyaltyRate}: where that call reverts with
    ///      `IndependentStreamModuleMissing`, this one does too and nothing is locked.
    function lockRoyaltyRate(address token, uint256 tokenId) external {
        _onlyRecords(token);
        address editions = _editionsToFollow(token);
        IStream(token).lockRoyaltyRate(tokenId);
        if (editions == address(0)) return;
        Edition memory e = IEditions(editions).editionOf(tokenId);
        if (e.minter != address(0)) {
            _lockEdition(editions, tokenId, e, IStream(token).workOf(tokenId));
        }
    }

    // --------------------------------------------------------------------------------- anyone

    /// @inheritdoc ITerms
    /// @dev The work's state is read from `token`, and the edition from the editions contract
    ///      paired with it ({editionsOf}), which names `token` as its `stream()`. So a token
    ///      contract can lock only its own editions. Where {setRoyaltyRate} reverts with
    ///      `IndependentStreamModuleMissing`, this call does too.
    function lockEditionRoyaltyRate(address token, uint256 tokenId) external {
        address editions = _editionsToFollow(token);
        if (editions == address(0)) revert NoEdition(token, tokenId);
        Edition memory e = IEditions(editions).editionOf(tokenId);
        if (e.minter == address(0)) revert NoEdition(token, tokenId);
        Work memory w = IStream(token).workOf(tokenId);
        if (!w.royaltyRateLocked) revert RoyaltyRateNotLocked(token, tokenId);
        _lockEdition(editions, tokenId, e, w);
    }

    // ------------------------------------------------------------------------- the network

    /// @inheritdoc ITerms
    /// @dev `token` is an ERC-721 token contract or a paired editions contract. For a work, the
    ///      edition moves with it when the edition's receiver is the work's old receiver; an
    ///      edition with its own receiver is lowered by naming the editions contract as
    ///      `token`. The rate never changes here. A work whose fee recipient is not the split
    ///      ledger's network fee vault is not lowered by this module. For a token other than
    ///      6529 Stream and its paired editions, the new share may not exceed
    ///      `feeShareOf(token)`: an Independent Stream editions contract is bound by the share of
    ///      its own listing, whatever the share of its 1/1 contract. An editions contract the
    ///      module does not list, which the network paired with `setEditions`, is bound by the
    ///      share of its 1/1 contract. For such a token the call
    ///      reverts with `IndependentStreamModuleMissing` while the INDEPENDENT_STREAM slot is
    ///      empty: the module's share for the token and the token's partner cannot be read.
    function lowerFeeShare(
        address token,
        uint256 tokenId,
        address seller,
        address feeRecipient,
        uint32 currentShare,
        uint32 newShare
    ) external restricted {
        address master = tokenOfEditions(token);
        bool isEdition = master != address(0);
        if (!isEdition) master = token;
        if (newShare >= currentShare) revert InvalidFeeShare();
        // The party whose share goes down is the network's fee vault, which permanent code names.
        if (feeRecipient != ISplitFactory(splitFactory).network()) revert InvalidFeeShare();
        if (master != stream) {
            // The share of the contract named: an editions contract has its own listing. One
            // the module does not list was paired by the network and takes its 1/1 contract's.
            address gate = _gate(token);
            address listed = token;
            if (isEdition && _entry(token).status == IIndependentStreamRegistry.Status.NONE) {
                listed = master;
            }
            if (newShare > IIndependentStreamGate(gate).feeShareOf(listed)) {
                revert InvalidFeeShare();
            }
        }
        address previous;
        uint24 rate;
        if (isEdition) {
            Edition memory e = IEditions(token).editionOf(tokenId);
            if (e.minter == address(0)) revert UnknownWork(token, tokenId);
            (previous, rate) = (e.royaltyReceiver, e.royaltyRate);
        } else {
            IStream(token).ownerOf(tokenId);
            Work memory w = IStream(token).workOf(tokenId);
            (previous, rate) = (w.royaltyReceiver, w.royaltyRate);
        }
        if (_receiver(seller, feeRecipient, currentShare, false) != previous) {
            revert InvalidFeeShare();
        }
        address receiver = _receiver(seller, feeRecipient, newShare, true);
        if (isEdition) {
            IEditions(token).setRoyalty(tokenId, receiver, rate);
        } else {
            IStream(token).setRoyalty(tokenId, receiver, rate);
            address editions = editionsOf(token);
            if (editions != address(0)) {
                Edition memory e = IEditions(editions).editionOf(tokenId);
                if (e.minter != address(0) && e.royaltyReceiver == previous) {
                    IEditions(editions).setRoyalty(tokenId, receiver, e.royaltyRate);
                }
            }
        }
        emit FeeShareLowered(token, tokenId, currentShare, newShare, receiver);
    }

    /// @notice Pairs an editions contract with its token contract, so the editions follow
    ///         their masters, replacing any earlier pairing of the token. The network only.
    ///         The editions contract must name the token as its `stream()` and must not be
    ///         paired already.
    /// @param token The ERC-721 token contract.
    /// @param editions The editions contract.
    function setEditions(address token, address editions) external restricted {
        _pair(token, editions);
    }

    /// @inheritdoc ITerms
    /// @dev The pairing the network set here, else, for a token other than 6529 Stream, the
    ///      ERC1155 partner the Independent Stream module lists for it (zero while none is listed
    ///      or the INDEPENDENT_STREAM slot is empty). A listed partner counts only if it names
    ///      `token` as its `stream()`, the same rule as a pairing set here, so that module can
    ///      never point a token at another token's editions.
    function editionsOf(address token) public view returns (address editions) {
        editions = _editionsOf[token];
        if (editions == address(0) && token != stream) {
            IIndependentStreamRegistry.Entry memory e = _entry(token);
            if (
                e.form == IIndependentStreamRegistry.Form.ERC721 && e.partner != address(0)
                    && IEditions(e.partner).stream() == token
            ) editions = e.partner;
        }
    }

    /// @notice The ERC-721 token contract an editions contract is paired with, or zero: the
    ///         pairing the network set here, else the ERC721 partner the Independent Stream module
    ///         lists (never for 6529 Stream, which is no editions contract), and only if the
    ///         editions contract names that partner as its `stream()`.
    /// @param editions The editions contract.
    /// @return token The token contract.
    function tokenOfEditions(address editions) public view returns (address token) {
        token = _tokenOfEditions[editions];
        if (token == address(0) && editions != stream) {
            IIndependentStreamRegistry.Entry memory e = _entry(editions);
            if (
                e.form == IIndependentStreamRegistry.Form.ERC1155 && e.partner != address(0)
                    && IEditions(editions).stream() == e.partner
            ) token = e.partner;
        }
    }

    // ---------------------------------------------------------------------------- internal

    function _pair(address token, address editions) private {
        if (_tokenOfEditions[editions] != address(0) || IEditions(editions).stream() != token) {
            revert InvalidEditions(token, editions);
        }
        delete _tokenOfEditions[_editionsOf[token]];
        _editionsOf[token] = editions;
        _tokenOfEditions[editions] = token;
        emit EditionsSet(token, editions);
    }

    /// @dev {editionsOf} for a call that changes a master's royalty, which its edition follows.
    ///      Where {editionsOf} would answer zero only because the INDEPENDENT_STREAM slot is
    ///      empty, the pairing cannot be read and this reverts, so the call changes neither
    ///      rate.
    function _editionsToFollow(address token) private view returns (address) {
        if (_editionsOf[token] == address(0) && token != stream) _gate(token);
        return editionsOf(token);
    }

    /// @dev The Independent Stream module. Reverts with `IndependentStreamModuleMissing` while
    ///      the INDEPENDENT_STREAM slot is empty.
    function _gate(address token) private view returns (address gate) {
        gate = IModuleSlots(directory).moduleOf(Slots.INDEPENDENT_STREAM);
        if (gate == address(0)) revert IndependentStreamModuleMissing(token);
    }

    /// @dev The Independent Stream module's entry for `token` (empty while it is unlisted or the
    ///      INDEPENDENT_STREAM slot is empty).
    function _entry(address token)
        private
        view
        returns (IIndependentStreamRegistry.Entry memory e)
    {
        address gate = IModuleSlots(directory).moduleOf(Slots.INDEPENDENT_STREAM);
        if (gate != address(0)) e = IIndependentStreamRegistry(gate).entry(token);
    }

    /// @dev Gives an edition its work's royalty rate and locks it. An edition with no receiver
    ///      takes the work's, so a nonzero rate always has one. An edition already locked is
    ///      left as it is.
    function _lockEdition(address editions, uint256 tokenId, Edition memory e, Work memory w)
        private
    {
        if (e.royaltyRateLocked) return;
        if (e.royaltyRate != w.royaltyRate) {
            address receiver =
                e.royaltyReceiver == address(0) ? w.royaltyReceiver : e.royaltyReceiver;
            IEditions(editions).setRoyalty(tokenId, receiver, w.royaltyRate);
        }
        IEditions(editions).lockRoyaltyRate(tokenId);
    }

    /// @dev Only the token's RECORDS module.
    function _onlyRecords(address token) private view {
        if (msg.sender != IModuleSlots(token).moduleOf(Slots.RECORDS)) {
            revert NotRecordsModule(token, msg.sender);
        }
    }

    /// @dev The royalty receiver of (seller, fee recipient) at `share`: the seller at a zero
    ///      share, else the split vault of the two, deployed first when `deploy`.
    function _receiver(address seller, address feeRecipient, uint32 share, bool deploy)
        private
        returns (address)
    {
        if (share == 0) return seller;
        ISplitFactory factory = ISplitFactory(splitFactory);
        if (deploy) {
            return factory.createWallet(Splits.royaltyPayees(seller, feeRecipient, share), 0);
        }
        return factory.walletFor(Splits.royaltyPayees(seller, feeRecipient, share), 0);
    }
}
