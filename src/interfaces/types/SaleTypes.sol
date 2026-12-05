// SPDX-License-Identifier: Apache-2.0
pragma solidity 0.8.37;

/// @title SaleKind
/// @notice Sale-kind labels carried by package sale terms and reported by each sale adapter
///         (ADR 0001 section 5 "Sale extensibility"). A kind is a `bytes32` label so a new
///         adapter needs no change to the token contracts or to the package format.
/// @dev Constants only; nothing here is linked bytecode.
///      Adding a sale method (ADR 0005) needs no new token contract: a new
///      adapter claims a fresh label, `keccak256("<NAME>")`, and reports it (an edition adapter
///      from `ISaleAdapter.saleKind()`); packages approved afterwards name it in their terms; and
///      the network adds the adapter as a minter of 6529 Stream or 6529 Stream Editions
///      (`IModules.addMinter`, active after the token's `moduleDelay`); an Independent Stream
///      token asks the Independent Stream module instead (`IIndependentStreamGate.canMint`).
///      Each adapter sells only items whose terms name its own kind, and no token hard-wires
///      one minter.
///      Labels are never reused for a different method. FIXED_PRICE and DUTCH name the adapters
///      of an earlier release, which ADR 0005 removes; FIXED_PRICE stays reserved for a restored
///      fixed-price sale.
library SaleKind {
    /// @notice The English auction: 6529 Stream's 1/1 sale method at genesis.
    bytes32 internal constant ENGLISH_AUCTION = keccak256("ENGLISH_AUCTION");
    /// @notice The fixed-price sale of an earlier release, removed by ADR 0005; reserved for a
    ///         restored fixed-price adapter. No adapter in this repository reports it.
    bytes32 internal constant FIXED_PRICE = keccak256("FIXED_PRICE");
    /// @notice The descending-price sale of an earlier release, removed by ADR 0005. No adapter
    ///         in this repository reports it.
    bytes32 internal constant DUTCH = keccak256("DUTCH");
    /// @notice The uniform-price edition auction (`IUniformEditionAuction`, ADR 0005): one
    ///         auction per edition decides how many copies exist and their one price.
    bytes32 internal constant UNIFORM_AUCTION = keccak256("UNIFORM_AUCTION");
}

/// @notice Primary-sale terms in the shape an earlier token interface returned. No contract in
///         this repository uses the type: a mint policy answers `MintTerms`
///         (`IMintPolicy.authorize`, CoreTypes.sol), and the edition auction's lens answers
///         `IUniformEditionAuctionLens.MasterTerms`.
/// @dev `saleKind` is a `SaleKind` label, `currency` the sale's currency (zero for ETH), `price`
///      a price for a sale method that has one, and `params` the sale method's own parameters.
///      `seller` receives the artist portion and `feeRecipient` the network portion, `feeShare`
///      out of `Splits.DENOMINATOR` (100,000). `creator` is the lead artist's wallet.
struct PrimaryTerms {
    bytes32 saleKind;
    address currency;
    uint256 price;
    bytes params;
    address seller;
    address feeRecipient;
    uint32 feeShare;
    address creator;
}

/// @notice The settlement answer of an earlier token interface. No contract in this repository
///         uses the type: the English auction records a sale with `IStream.recordPrimarySale`
///         and pays by the seller and fee share it stored at the start.
/// @dev `seller`, `feeRecipient` and `feeShare` are as in `PrimaryTerms`; `holder` is an
///      address that holds the work.
struct PrimarySettlement {
    address seller;
    address feeRecipient;
    uint32 feeShare;
    address holder;
}

/// @notice One sale's locked terms in the shape of an earlier adapter interface. No contract
///         in this repository uses the type: each auction keeps its own storage layout
///         (`EnglishAuction.Sale`, `IUniformEditionAuctionStorage`).
/// @dev `id` is the token ID (an edition ID for 6529 Stream Editions), `currency` zero for ETH.
struct LockedTerms {
    address token;
    uint256 id;
    address currency;
    uint256 price;
    address seller;
    address feeRecipient;
    uint32 feeShare;
}
