# 6529 Stream architecture

A permanent contract of [6529 Stream](overview.md) finds each replaceable module in a named
slot and each sale contract in its list of minters. The network, one address acting through the
AccessManager, announces and removes modules and minters, under the rules the
[specification](spec/README.md) states by rule ID.

> Pre-audit. See the [project status](../README.md#status).

## The contracts

```
                         network (one address, through the AccessManager)
                                  |  announces / removes modules and minters, settings
        +-------------------------+---------------------------+
        |                         |                           |
   PERMANENT                 PERMANENT                    PERMANENT
   Stream6529           <--- StreamEditions6529           StreamDirectory6529
   (ERC-721)                 (ERC-1155)                     slots: ACCOUNTS, INDEPENDENT_STREAM,
     slots: TERMS,             slots: TERMS                 INDEPENDENT_TERMS, INDEPENDENT_RECORDS
     RENDERER, RECORDS         minters: edition auctions    setting: unclaimedPeriod
     minters: EnglishAuction                                    |
        |                                                       |
   PERMANENT StreamWorkFacts6529                           PERMANENT SplitLedger + vaults
   (records of Stream6529 and every                        (asks StreamDirectory6529 for payout
   Independent Stream token)                               addresses)
   PERMANENT ContentStore          PERMANENT RevenueEscrow
                                   (reads unclaimedPeriod from StreamDirectory6529)
   PERMANENT governed vaults (FeeRecipientVault, MuseumVault)

   MODULES (replaceable): EnglishAuction, PackageRegistry, UniformEditionAuction,
   UniformEditionAuctionLens, StreamTerms, WorkRules, WorkDelivery, Renderer, Accounts,
   IndependentStreamRegistry, EconomicsResolver, StatementLog, DependencyRegistry,
   entropy module
```

## Modules

A permanent contract reads a slot with `moduleOf(slot)` and its list of minters with
`isMinter`. Both change only as
[`Modules`](../src/core/Modules.sol) allows: the network announces an addition, anyone installs
it after `moduleDelay`, and the network removes a module or a minter at once.

| Slot or list | In | Module | What the permanent contract accepts from it |
| --- | --- | --- | --- |
| minters | `Stream6529` | `EnglishAuction` | `mint`, then once `recordPrimarySale` or `burn` while it holds the token unsold |
| minters | `StreamEditions6529` | `UniformEditionAuction` | `create` (once per edition), `mint` up to the maximum, `seal` |
| `TERMS` | `Stream6529`, `StreamEditions6529` | `StreamTerms` | `setRoyalty`, `lockRoyaltyRate` |
| `RENDERER` | `Stream6529` | `Renderer` | Read by `tokenURI` for a work that is not finalized |
| `RECORDS` | `Stream6529` | `WorkRules` | Calls `StreamWorkFacts6529.setRecord`, `setLicense`, `finalize`, `repin`, `lock` for that token |
| `ACCOUNTS` | `StreamDirectory6529` | `Accounts` | Answers `payoutAddress` for the split ledger |
| `INDEPENDENT_STREAM` | `StreamDirectory6529` | `IndependentStreamRegistry` | Answers which sale contracts may mint for an Independent Stream token |
| `INDEPENDENT_TERMS`, `INDEPENDENT_RECORDS` | `StreamDirectory6529` | `StreamTerms`, `WorkRules` (token-keyed) | As TERMS and RECORDS, for every Independent Stream token |

No permanent contract calls the mint policy, the economics resolver, the statement log or the
entropy module. The network wires them to the sale contracts and to each other through the
AccessManager's governed setters.

## Deployment order

[`script/DeployCore.sol`](../script/DeployCore.sol) predicts every address before it deploys, so
the token contracts and `StreamDirectory6529` take their genesis modules and minters as
constructor arguments. Every later addition waits `moduleDelay`. The script deploys in this
order:

1. `GovernanceConfigurator`, which creates the AccessManager;
2. `ContentStore`;
3. `StreamWorkFacts6529`;
4. `StreamDirectory6529`;
5. the two governed vaults, `FeeRecipientVault` and `MuseumVault`;
6. `SplitLedger`, with `StreamDirectory6529` as its payout resolver (`DeployCore` lists it as
   `SplitFactory`, and it implements `ISplitFactory`);
7. `ClaimRouter`, for batch claims across vaults, which is deployed here but is neither a
   [permanent contract](glossary.md#permanent-contract) nor a [module](glossary.md#module);
8. `RevenueEscrow`;
9. `Stream6529`;
10. `StreamEditions6529`;
11. the modules.

`VerifyCore` then reads back every slot, minter and setting, and the configuration the modules'
constructors stored. It also requires the tokens' `MinterAdded` logs to name only the two
genesis minters. The genesis policy is
[`config/genesis.core.example.json`](../config/genesis.core.example.json).

## Identifiers and hashes

Package hashes are keccak256 over `abi.encode` with a domain label per type and no chain ID, so
they are the same on every chain. EIP-712 signatures are bound to their contract's domain.

| Identifier | Definition |
| --- | --- |
| item hash | `keccak256(abi.encode(PACKAGE_ITEM_DOMAIN, item))`; stored in `Work.itemHash` |
| package root | OpenZeppelin `MerkleProof` root over leaves `keccak256(bytes.concat(itemHash))` |
| content hash | The SHA-256 of the primary media; one live token per content hash |
| file ID | `IContentStore.manifestId(chunkHashes, length, encoding, mimeType, sha256Hash)` |
| artist ID | The address the artist first registered with, as a number; never changes |
| token ID | One sequence on `Stream6529`, from 1, never reused |
| edition ID | Equal to its master's Stream token ID |
| sale ID | `uint256(keccak256(abi.encode(token, tokenId)))` in both auctions |
| split vault | The ledger's CREATE2 address over a canonical payee list and a salt |

Shares and rates are out of 100,000 (6.529% is 6,529). Sales are in ETH only. A split vault
also accepts any ERC-20 sent to it.

## Call flows

### Curated sale

1. Anyone calls `EnglishAuction.start`.
2. The auction calls `PackageRegistry.authorize`, which checks and consumes the item and
   answers `MintFacts` and `MintTerms`.
3. The auction calls `Stream6529.mint(auction, facts)` and takes bids.
4. Anyone calls `settle`. The auction calls `Stream6529.recordPrimarySale`, transfers the token
   to the buyer, and pays the seller's split vault and the fee recipient. A payment that is
   refused goes to `RevenueEscrow`. If the work is unsold, the auction transfers the token to
   the museum instead.

### Edition

`UniformEditionAuction.open` checks the master on `Stream6529`, deploys the vaults and calls
`StreamEditions6529.create`. After clearing, the auction calls `seal` and mints to each winner
who claims.

### Records

Anyone calls `StreamWorkFacts6529.open`, which checks the call against the token's item and
fixes the media. `WorkRules` edits the record and finalizes it, and
`StreamWorkFacts6529.finalize` pins the token's RENDERER module and its code hash.
Anyone calls `ContentStore.attestComplete`. Anyone then calls
`StreamWorkFacts6529.markOnChainComplete`, which records that every file is on-chain.

### Payout

`SplitLedger.release` pays a payee's share out of a vault. Anyone may release the share of a
fixed payee, and it goes to that payee's own account. Only an artist's current payout address
releases the artist's share, directly or by a signature the ledger checks. To find that
address the ledger asks `StreamDirectory6529.payoutAddress`, which asks the ACCOUNTS module.
If that call fails, the money stays in the vault.

### Dispute pause

A pauser key pauses one sale, once per sale and for at most 3 days, citing a dispute, under
the rules of [stream and auctions](spec/stream-and-auctions.md). If the dispute is upheld, by a dispute
outcome statement recorded in `StatementLog` after the pause, the network cancels the sale: the
bid is credited back and the auction burns the token. Otherwise the sale resumes.

## Trust boundaries

- Owning and transferring a collector's token depends on no module and on no other contract
  of the protocol. `transferFrom`, approvals and `ownerOf` call nothing outside the token, and
  `royaltyInfo` reads two values of the token's own storage. `safeTransferFrom` of a work and
  every transfer of edition copies make one outside call when the receiver has code: the
  standard ERC-721 or ERC-1155 acceptance check. A receiver that refuses reverts that transfer
  and no other.
- `tokenURI` depends on the renderer: the pinned one for a finalized work, the RENDERER module
  otherwise. It never falls back to another renderer: when the renderer is missing or fails, `tokenURI`
  reverts.
- An artist's payout depends on the ACCOUNTS module. A missing or failing module leaves the
  money in the vault. A share that someone marked, and that is still unreleased once
  `unclaimedPeriod` has passed, goes to the network. The period is 180 days at launch. The
  network changes it at once, with no floor and zero allowed, and a change applies to marks
  already running.
- The network chooses the modules and the minters. The [role matrix](audit/roles.md) lists its
  powers, and [trust assumptions](audit/trust-assumptions.md) says what it can do, to whom and
  how fast. One slot is not the network's: an Independent Stream artist chooses their own
  token's RENDERER module, after that token's `moduleDelay`, which the network sets.
  `moduleDelay` is 7 days at launch. The network changes it at once, with no floor and zero
  allowed, and an addition already announced keeps the time it was given.
