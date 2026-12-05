// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.37;

import { IERC165 } from "@openzeppelin/contracts/utils/introspection/IERC165.sol";

/// @title ISaleAdapter
/// @notice The surface the edition auction adapters share (ADR 0001 sections 5 and 16), which
///         `IUniformEditionAuction` extends: the start, settlement and credit events, the sale
///         kind, the token contracts an adapter serves, the pause, and pull-based credits in
///         ETH. The English auction does not implement it; `IEnglishAuction` declares its own
///         events with the same signatures.
/// @dev An adapter mints through `IEditions.mint` and locks its sale's terms when the sale
///      opens. Proceeds are pushed to the seller's split wallet (the edition auction deploys it,
///      and the royalty wallet, at open, so it never pays an undeployed wallet, EA-20) and to
///      the fee recipient; a push that fails is deposited in the revenue escrow instead
///      (`RevenuePayment.payETH`). A refund claimed for a bidder (`claimBidFor`) is credited
///      here and claimed by the account. A token is served when the network listed it (6529
///      Stream Editions) or when the directory's Independent Stream module serves it, in which
///      case the network fee share comes from that module.
interface ISaleAdapter is IERC165 {
    /// @notice A sale started: an edition sale opened. `IEnglishAuction.SaleStarted` has the
    ///         same signature, so one topic covers both auctions.
    /// @param saleId The new sale's ID.
    /// @param token The token contract the sale mints from.
    /// @param tokenId The edition ID.
    /// @param saleKind The adapter's `SaleKind` label.
    /// @param currency The locked currency, zero for ETH.
    /// @param price The opening price; each sale method defines its own (the edition auction's
    ///        is its base step price).
    /// @param startTime When the sale starts, in Unix seconds.
    /// @param endTime The end as known at the start, in Unix seconds; each sale method defines
    ///        its own (the edition auction's is its close then, which later bids and the 1/1 may
    ///        move).
    event SaleStarted(
        uint256 indexed saleId,
        address indexed token,
        uint256 indexed tokenId,
        bytes32 saleKind,
        address currency,
        uint256 price,
        uint64 startTime,
        uint64 endTime
    );

    /// @notice A sale settled: an edition sale was cleared and paid.
    ///         `IEnglishAuction.SaleSettled` has the same signature.
    /// @param saleId The sale's ID.
    /// @param token The token contract.
    /// @param tokenId The edition ID.
    /// @param buyer Zero for an edition auction, whose winners claim later
    ///        (`IUniformEditionAuction.BidClaimed`).
    /// @param recipient Zero for an edition auction.
    /// @param quantity The copies sold (an edition auction's count, possibly zero).
    /// @param currency The locked currency, zero for ETH.
    /// @param price The realized total price, equal to `sellerProceeds + fee`.
    /// @param seller The seller split wallet.
    /// @param sellerProceeds The seller's share of the price, `price - fee`: `price` times the
    ///        seller's share out of 100,000, rounded down.
    /// @param feeRecipient The network fee recipient paid, or zero when the fee is zero.
    /// @param fee The network fee: the rest of the price, so it takes the leftover wei.
    event SaleSettled(
        uint256 indexed saleId,
        address indexed token,
        uint256 indexed tokenId,
        address buyer,
        address recipient,
        uint256 quantity,
        address currency,
        uint256 price,
        address seller,
        uint256 sellerProceeds,
        address feeRecipient,
        uint256 fee
    );

    /// @notice `amount` was credited to `account` and is claimable: for the edition auction, a
    ///         bid's refund claimed for its bidder (`IUniformEditionAuction.claimBidFor`).
    /// @param account The account credited: the bidder.
    /// @param currency The credit's currency, zero for ETH.
    /// @param saleId The sale the credit comes from.
    /// @param amount The amount credited, in the currency's base units.
    event Credited(
        address indexed account, address indexed currency, uint256 indexed saleId, uint256 amount
    );
    /// @notice `account` claimed `amount` of its credits to `to`.
    /// @param account The account whose credits were paid out.
    /// @param currency The currency claimed, zero for ETH.
    /// @param to The address the credits were sent to.
    /// @param amount The amount sent: all of the account's credits in `currency`, in base units.
    event Claimed(
        address indexed account, address indexed currency, address indexed to, uint256 amount
    );
    /// @notice The part of `account`'s credits that waited the unclaimed period went to the
    ///         network; the rest stays the account's.
    /// @param account The credited account.
    /// @param currency The currency, zero for ETH.
    /// @param to The network's fee recipient.
    /// @param amount The amount sent, in base units.
    event CreditExpired(
        address indexed account, address indexed currency, address indexed to, uint256 amount
    );
    /// @notice Governance listed or unlisted a token contract.
    /// @param token The token contract.
    /// @param listed Whether the token is now listed.
    event TargetSet(address indexed token, bool listed);
    /// @notice The Independent Stream registry changed. No adapter in this repository emits
    ///         it: both deployments refuse `setIndependentStreamRegistry`.
    /// @param previous The registry before the change, or zero.
    /// @param next The registry after the change, or zero when none is installed.
    event IndependentStreamRegistrySet(address previous, address next);
    /// @notice `account` paused the adapter.
    /// @param account The caller that paused it.
    event Paused(address account);
    /// @notice `account` unpaused the adapter.
    /// @param account The caller that unpaused it.
    event Unpaused(address account);

    /// @notice The adapter does not serve this token contract; also the answer of a `setTarget`
    ///         or `setIndependentStreamRegistry` the deployment refuses.
    error TargetNotAllowed(address token);
    /// @notice The account has no credit in this currency.
    error NothingToClaim(address account, address currency);
    /// @notice The payment does not match the method, the amount, `msg.value` or the payer. The
    ///         edition auction does not raise it: a bid or raise with the wrong `msg.value`
    ///         reverts with `IUniformEditionAuction.IncorrectPayment`.
    error InvalidPayment();
    /// @notice No sale has this ID. The edition auction does not raise it: it reverts with
    ///         `IUniformEditionAuction.UnknownAuction`.
    error UnknownSale(uint256 saleId);
    /// @notice The adapter is paused, so no sale may open; also a repeated `pause`.
    error SalePaused();
    /// @notice `unpause` was called while the adapter is not paused.
    error NotPaused();
    /// @notice A credit may be sent to the network's fee recipient only from `expiresAt`, once
    ///         the network's unclaimed period (`IDirectory.unclaimedPeriod`, 180 days at launch)
    ///         has passed.
    error CreditNotExpired(address account, uint256 expiresAt);
    /// @notice The address cannot receive the copies or the money: zero for `claim`; zero or
    ///         the adapter for `IUniformEditionAuction.claimBid`; for `expireCredit`, no network
    ///         fee recipient is named.
    error InvalidRecipient(address recipient);
    /// @notice An ETH claim could not be delivered to `to`; the credit is kept.
    error ClaimFailed(address to);
    /// @notice A compare-and-set setter's expected current value is stale.
    error ExpectedValueMismatch();
    /// @notice The sale cannot open on these terms. The edition auction
    ///         (`IUniformEditionAuctionLens.masterTerms`): a token the deployment does not sell,
    ///         an item that is not the master's stored item or not an edition master's, edition
    ///         terms of another sale kind or currency or with sale parameters, an item its
    ///         package registry no longer approves, no seller, the revenue escrow as seller or
    ///         fee recipient, no fee recipient for a nonzero fee share, a fee share above the
    ///         denominator, a split wallet the factory derives at another address, an ID or a
    ///         time of 2^32 or more, or an edition `adopt` cannot take.
    error InvalidSaleTerms(address token, uint256 id);

    /// @notice This adapter's `SaleKind` label: the adapter opens a sale only for an item whose
    ///         edition terms name it. A new sale method claims a new label (ADR 0005).
    /// @return `SaleKind.UNIFORM_AUCTION` for the edition auction; a later adapter's own label.
    function saleKind() external view returns (bytes32);
    /// @notice Pauses the adapter: no new opens (`open`, `adopt`). Bids, settlements and claims
    ///         of open sales continue. Restricted (role and delay: docs/audit/roles.md). Reverts
    ///         with `SalePaused` when already paused.
    function pause() external;
    /// @notice Unpauses the adapter. Restricted (role and delay: docs/audit/roles.md). Reverts
    ///         with `NotPaused` when not paused.
    function unpause() external;
    /// @notice Whether the adapter is paused.
    /// @return True from `pause` until `unpause`.
    function paused() external view returns (bool);
    /// @notice Whether the adapter serves `token`: 6529 Stream Editions while listed
    ///         (`setTarget`), for its deployment; for the Independent Stream deployment, a
    ///         contract the directory's Independent Stream module serves, with its master.
    /// @param token The token contract.
    /// @return True if served.
    function isTarget(address token) external view returns (bool);
    /// @notice Lists or unlists the adapter's token for new opens. Restricted (role and delay:
    ///         docs/audit/roles.md). Open sales finish. 6529 Stream Editions' deployment lists only
    ///         its own Editions contract, which its constructor checked, and reverts with
    ///         `TargetNotAllowed` for any other token; while that contract is unlisted,
    ///         `closeEdition` reverts with it too. The Independent Stream deployment always reverts
    ///         with it, because the Independent Stream module decides what it serves.
    /// @param token The token contract.
    /// @param listed True to list the token, false to unlist it.
    function setTarget(address token, bool listed) external;
    /// @notice The Independent Stream module the adapter reads: zero for 6529 Stream Editions'
    ///         deployment; for the Independent Stream deployment, the directory's
    ///         INDEPENDENT_STREAM module now.
    /// @return The module's address, or zero.
    function independentStreamRegistry() external view returns (address);
    /// @notice Always reverts with `TargetNotAllowed(next)`: neither deployment stores a
    ///         registry.
    /// @param expected Ignored.
    /// @param next The registry asked for, carried in the error.
    function setIndependentStreamRegistry(address expected, address next) external;
    /// @notice What `account` may claim in `currency`. Only ETH is ever credited.
    /// @param account The credited account.
    /// @param currency The currency, zero for ETH.
    /// @return The account's credits in `currency`, in base units.
    function claimable(address account, address currency) external view returns (uint256);
    /// @notice Sends all of the caller's credits in `currency` to `to`. Reverts with
    ///         `NothingToClaim` when there are none, and `ClaimFailed` when `to` refuses the ETH.
    /// @param currency The currency to claim, zero for ETH.
    /// @param to The address that receives the credits; zero reverts with `InvalidRecipient`.
    /// @return amount The amount sent, in the currency's base units.
    function claim(address currency, address to) external returns (uint256 amount);
}
