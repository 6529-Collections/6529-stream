# Features

Each bullet states something the 6529 Stream contracts on `main` do. The specification pages
linked under each heading hold the rules by ID and name the tests that check them. A value
given "at launch" is a setting, and the network can change it. The
[README](../README.md#what-the-contracts-do) sets the contracts beside a typical ERC-721 or
ERC-1155 contract in one table.

> Pre-audit. AI agents have reviewed the code and no external auditor has. See the
> [project status](../README.md#status) and the [limits to know first](#limits-to-know-first).

## The token contracts

Rules and tests: [architecture](architecture.md) and [`src/core/`](../src/core/README.md).
Decision record: [ADR 0010](adr/0010-plain-permanent-core.md).

- **Only listed sale contracts mint.** On the shared tokens the network adds a sale contract
  after a wait, 7 days at launch, and removes one at once. A removed one starts nothing new. It
  still finishes its sales and mints the copies of editions it sealed.
- **Facts fixed at mint.** Each token stores its item hash, lead artist ID, collection, serial
  number, kind, seed policy and seed. No function changes them.
- **One live token per content hash.** `mint` refuses content that a live token of the same
  contract already carries.
- **One ID sequence, serial numbers per collection.** Token IDs run from 1 and are never
  reused. The shared 1/1 contract holds numbered collections, and each token has a serial
  number in its collection.
- **The first sale's outcome is on the token.** Each token records at most once how its first
  sale ended: sold, unsold or rescued. An Independent Stream work that draws no bid records
  nothing and stays open for another sale.
- **Transfers call no module.** Transfers, approvals and `ownerOf` are OpenZeppelin 5.7.0 code,
  and the shared tokens override none of it. There is no pause, blocklist, operator filter or
  transfer fee. The only outside calls are the standard receiver checks on a recipient that is
  a contract. A 1/1 makes the ERC-721 check in `safeTransferFrom`. An edition makes the
  ERC-1155 check on every transfer, single or batch. Transfers work with every module slot
  empty.
- **No path to a held token.** Only the holder and the operators it approved can move a token a
  collector holds. On the 1/1 contracts `burn` exists only for a sale contract that holds a
  token with no recorded outcome. An edition holder can burn its own copies.
- **One narrow rescue.** The only admin transfer is `rescue`. The network can move a token only
  when a removed sale contract holds it, no sale outcome was ever recorded and the rescue
  period has passed, 14 days at launch.
- **Royalties from storage.** `royaltyInfo` reads the token's stored receiver and rate and
  calls no other contract. A failing or missing module cannot change or block the answer.
- **A one-way rate lock.** A 1/1's royalty rate can be locked for good, and its edition's
  rate is locked with it. An edition created after that lock stays unlocked until one more
  call, which anyone can make.
- **An event for every change.** Every state change emits an event with the new value, and
  `WorkMinted` carries every mint fact. Tests rebuild each contract's state from its logs
  alone.
- **Marketplace surface.** `owner()` and `contractURI` exist for marketplaces and carry no
  power in the contracts. Changes to a work's record are announced with ERC-4906 events. A new
  renderer module and a new dispute statement change `tokenURI` with no such event.
- **No proxy.** `Stream6529`, `StreamEditions6529`, `StreamDirectory6529` and each Independent
  Stream token are ordinary contracts. Their source has no `delegatecall`, no `selfdestruct`
  and no initializer, so nobody can replace the deployed code.
- **Module slots.** Rules that change live in separate contracts named in slots: TERMS,
  RENDERER and RECORDS on the 1/1 token, TERMS on editions, and four shared slots in the
  directory. The token accepts a fixed list of acts from each slot and nothing else.
- **Announce, wait, install.** The network announces a module with `proposeModule`. The event
  carries the time the module becomes ready, 7 days later at launch. From then anyone installs
  it with `activateModule`. Removing a module takes effect at once. A sale contract is added
  under the same wait.
- **Plain code.** The token files have no assembly, no `try`/`catch` and no gas numbers. A
  module call that fails reverts the caller, and no default is read from a failure. A work's
  facts take three storage slots, or four with a seed.

Editions:

- **An edition's ID is its master's token ID.** A 1/1 minted as an edition master anchors one
  edition in the ERC-1155 contract.
- **One sale contract is each edition's only minter.** It is the contract that created the
  edition. The network can name another only for an edition with no seal whose minter it
  removed, after a wait of 14 days at launch. Each mint logs the unit price paid.
- **A supply that never grows.** A cap can be set at creation. The edition is sealed once, and
  its maximum never rises afterwards. Burned copies still count.
- **Drawn from the master.** An edition's `uri` is built by the master's renderer from the
  master's record. It has no `{id}` template.

## Approval and consent before a mint

Rules and tests: [curation](spec/curation.md).

- **Packages.** The network approves works in packages. A package is a Merkle root of items.
  Each item's hash commits to the work's content hash, media, record file, parties, payees and
  shares, license, seed policy, sale kind and edition terms.
- **Three consents, all checked on-chain.** A curation signer approves the package. Every party
  named in the item signs an acceptance. The lead artist signs the move of that work to its
  sale. The mint policy, a replaceable module, refuses a start without all three. The token's
  `mint` checks only that a listed sale contract calls it.
- **Nobody is named or paid without signing.** On 6529 Stream every payee is a party, and every
  party accepts the package.
- **The artist's move is single-use and revocable.** It carries a nonce and a deadline. Any
  wallet of the artist's account can revoke an unused one.
- **Anyone relays.** The contracts check the signatures, so anyone can submit them and anyone
  can start the sale. The artist sends no transaction.
- **An approval can be cut off at once.** The network can revoke a package, also before it is
  registered. It can disable a signer and stop every package that signer approved earlier.
  Enabling a signer again takes 7 days, and a signer that returns does not bring back the
  approvals it signed before.
- **A stolen curation key cannot mint in an artist's name.** A start also needs that artist's
  own signatures.
- **A replacement registry keeps earlier revocations.** A registry deployed as a replacement
  names the one it replaced and asks it at every use. One deployed with no predecessor inherits
  nothing.
- **Burned content stays blocked.** After a burn, the content mints again only once the network
  releases it to one named artist.
- **Keys, contract wallets and delegated accounts.** One signature check accepts ECDSA
  signatures of 65 and 64 bytes, ERC-1271 contract wallets and EIP-7702 delegated accounts.
  Each message is bound to one contract on one chain by its EIP-712 domain.
- **Replay protection by operation.** A move spends a nonce, an acceptance is recorded once,
  and a consent to change a work is bound to the work's current state. No check is keyed on
  signature bytes.

## Artist accounts and lost keys

Rules and tests: [identity and recovery](spec/identity-and-recovery.md).

- **An artist is an account.** The account has a fixed ID, and tokens store that ID. The ID
  stays when the keys change.
- **The root and its consolidated wallets act.** A wallet acts when it and the account's root
  registered each other for consolidation, for all collections, in the 6529 delegation
  contract. A wallet linked only through a third wallet does not. Any acting wallet can accept
  a package, sign a move or edit a record.
- **A separate payout address.** A share is paid where the account says when the release
  happens. The answer is held while the account is frozen or while a pending change would move
  the payout.
- **An own change takes 2 days.** An account moves its root to another of its wallets, or
  changes its payout address, with a signed change that executes 2 days later. Any wallet of
  the account can cancel it, and so can the network.
- **A lost root can be replaced.** The network replaces a root with 14 days' notice and the new
  root's signature. Any wallet of the account can contest it during the notice, unless the
  account is frozen. A contested replacement runs only with a recorded dispute outcome, and
  lapses after 90 days.
- **Freeze.** The network freezes an account for 14 days and can freeze it again. A freeze
  stops the account's wallets and holds its payout, and the unclaimed period keeps running on a
  held share. It does not touch tokens or running sales.
- **A replacement module serves the existing accounts.** A module deployed as a replacement
  answers from the one it replaced until an account changes. One deployed with no predecessor
  inherits nothing.
- **A pinned source.** The contract that reads consolidations is pinned by code hash and
  replaced only after 7 days.

## The first sale of a 1/1

Rules and tests: [Stream and auctions](spec/stream-and-auctions.md). Integration:
[buying, bidding and settling](integrators/buying-bidding-settling.md).

- **Minted into the auction.** `start` mints the work to the auction and opens the sale in one
  transaction. There is no pre-mint to the artist, no listing and no approval.
- **Anyone starts it.** The request carries the approved item, its Merkle proof and the
  artist's signed move. `startWithBid` also places the first bid.
- **One call sets everything up.** `SaleStarter` starts the sale, deploys the payout vaults and
  opens the work's record, all or nothing.
- **Timing.** An auction runs 24 hours at launch, and the code allows 1 hour to 7 days. At
  launch a bid in the last 15 minutes moves the end to 15 minutes after that bid.
- **Bids.** At launch each bid after the first adds at least 5%, and at least 0.001 ETH. The
  network sets one opening bid for all sales. A bid can name another recipient for the work.
- **An outbid bid is credited, never pushed.** A bidder contract that rejects ETH cannot block
  a higher bid.
- **Anyone settles.** Settlement writes the outcome into the token, pays the seller's vault and
  the network, and delivers the work.
- **A payee that refuses ETH does not block settlement.** The payout goes to the escrow as a
  credit for that payee.
- **A recipient that refuses the token does not block settlement.** The work waits in the
  auction as a pending delivery. The bidder can send it to any address, and the named recipient
  can take it.
- **An unsold 6529 Stream work goes to the network's museum.** It does not return to the
  artist.
- **A starved call reverts.** A fixed-gas call is made only when the caller left enough gas for
  it. Nobody can fake a refusal by sending too little gas.
- **Royalty terms from the first block.** The mint stores the royalty receiver and rate, so
  `royaltyInfo` answers from the start of the sale.
- **One dispute pause.** A sale can be paused once, for at most 3 days, and the pause ends by
  itself. The high bidder can withdraw during the pause.
- **A cancel needs a recorded outcome.** The network can cancel only during the pause, and only
  by citing a dispute outcome recorded after the pause began. A platform key that the network
  appoints writes that outcome. The bid is credited back and the token is burned.
- **A pause of the contract stops new sales only.** Bids, settlement, deliveries and claims
  keep working.
- **ETH only.** Every sale function takes ETH. The sale contracts hold no ERC-20 logic.
- **The books balance.** Invariant tests assert that the auction's ETH equals its standing bids
  plus its credits.

## Editions and their sale

Rules and tests: [editions and sales](spec/editions-and-sales.md).

- **Sold beside the 1/1.** Anyone opens the edition sale from the 1/1's start. Bidding closes
  15 minutes after the 1/1 ends, so it follows the 1/1's extensions.
- **A fixed price ladder.** A bid names a step, not a price. At launch the steps run from
  0.0001 ETH to 953 ETH, 48 to each factor of ten, about 5% apart.
- **Firm bids.** A bid pays its full amount up front for a quantity. It can be raised, and
  never lowered or withdrawn.
- **The bids set the size and the price.** The sale sells the count that brings in the most
  revenue, and the larger count when two tie. Every copy sells at the lowest winning bid's
  price. The network can set a margin, zero at launch: more copies at a lower price then win
  when that costs at most the margin.
- **One price.** Every winner pays the clearing price. The rest of each bid is refunded.
- **An optional cap.** The creator can cap the count. When the cap binds, bids at the clearing
  step fill in order of entry.
- **Sealed supply.** The clearing seals the edition at the count sold. No copy beyond what the
  winners are owed can ever be minted.
- **Claims.** A winner's copies are minted at the claim, together with the refund. Anyone can
  run a claim for a bidder. A receiver that refuses blocks only its own claim.
- **A soft close with a backstop.** At launch a bid in the last 5 minutes moves the end to 5
  minutes after that bid, never later than 24 hours past the close.
- **Tied to the 1/1.** If the 1/1's sale is cancelled, the edition sale is void and every bid
  is refunded in full.
- **An exit.** If the 1/1's auction gives no usable answer, anyone can abandon the edition sale
  after 21 days, with full refunds.
- **Bounded settlement.** Settlement is a series of calls that anyone can make and continue.
  Each call does a bounded amount of work, whatever the number of bids.
- **A wrong settlement order strands only its sender.** Progress is kept for each settler, and
  the first complete pass settles the sale.
- **Live views.** The auction answers the clearing as if the sale closed now, a quote for a
  bid and each bid's result. It also answers the lowest step at which a new bid of a given
  quantity wins at least one copy.
- **Checked against an independent model.** A Python model and a brute-force reference compute
  the same clearing. Golden vectors and fuzz tests compare them with the contract.

## Money

Rules and tests: [economics and payouts](spec/economics-and-payouts.md).

Dividing a sale:

- **A payee list per work.** The item names the artist-side payees and their shares, out of
  100,000. The list is part of the item hash the token stores.
- **Split at settlement.** The price is divided between the work's seller vault and the
  network. At launch that is 75/25 on 6529 Stream and 90/10 on Independent Stream.
- **Terms stored at the start.** A sale stores its seller and its fee share when it starts. A
  later change of the fee share does not reach a running or a settled sale. The address that
  receives the network's fee is read at settlement.

Split vaults:

- **An address known in advance.** Each payee list and salt gives one vault, at an address
  anyone can compute before it is deployed. Sales use salt zero. Anyone deploys the vault, and
  money can arrive first.
- **66 bytes.** A vault is 66 bytes of hand-written EVM code with no storage. It accepts ETH,
  and it makes a call only when the ledger instructs it.
- **Nobody can change a vault.** The address commits to the payee list and the salt. The ledger
  has no owner, no governed function and no function that edits a list.
- **Nothing is pooled.** Each vault holds its own money. A token that breaks one vault affects
  only that vault and that asset.

Releases:

- **Anyone pays a fixed payee, at its own address.**
- **An artist's share is pull-only.** It is paid at the artist's current payout address, and
  only that address can release it or sign for it. A recovered account also recovers money that
  accrued before the recovery.
- **Release by signature.** A payee signs an EIP-712 authorization and anyone submits it, so
  the payee needs no gas. Nonces work in any order and can be revoked.
- **A refusing recipient blocks only its own share.**
- **Batch claims.** A stateless router batches releases and cannot redirect a payment.
- **Any ERC-20.** A vault takes any token, such as a marketplace's royalty currency. A release
  counts only when both balances change by exactly the amount. A token whose `transfer` returns
  nothing is paid. A token that moves another amount fails, for itself only.
- **A shrinking balance stops releases.** The ledger keeps a high-water mark for each vault and
  asset. If a token's balance falls below it, releases of that asset stop, and the last payees
  are not shorted.

Refused and unclaimed money:

- **A refused payment becomes a credit.** The escrow holds it for its account. Anyone can flush
  a credit, and only to that account.
- **The network's `recover` moves a stuck credit in three cases only.** A vault's credit moves
  only to another vault with the identical payee list. The network's own credit moves where the
  network says. Any other credit moves only to a replacement its owner named.
- **The escrow's sweep cannot reach owed money.** It sends only the balance above the total
  owed, counted for each asset address.
- **Unclaimed shares.** Anyone can mark what a payee is due, also while its account is frozen.
  If it is unreleased when the unclaimed period ends, 180 days at launch and never under 30, anyone sends it to
  the network. Money that arrives after the mark is never taken by that mark.
- **Unclaimed credits.** A credit left in the escrow or in an auction for the unclaimed period
  goes to the network, and anyone makes the call. Only money that has itself waited the period
  moves. A later credit neither shortens nor restarts a running wait.
- **The fee recipient and the museum are contracts.** Each can send what it holds to one
  destination only, which the network sets with a delay.

Royalties:

- **ERC-2981 for every work and every edition,** answered from storage.
- **The receiver is a split vault.** It divides each royalty payment between the work's seller
  vault and the network. A marketplace pays one address.
- **Rates.** A 6529 Stream work takes the network's rate when its sale starts, 6.529% at
  launch. An Independent Stream artist sets the rate of each work. An edition takes its
  master's rate.
- **A rate change needs everyone.** Changing an existing work's rate takes a signature from
  every party of the work, and the network's call, which waits 3 days.
- **The rate can be locked for good.** The lead artist signs, the network makes the call, and
  the lock is one-way.
- **The network can lower its own share of a work's royalties.** The terms module has no
  function that raises it.
- **A change of the settings reaches new works only.**
- **No sale, terms or records module reaches money already paid.** Replacing one changes no
  balance in a vault and no credit in the escrow. The accounts module is the exception: it
  names where an artist's unreleased share is paid.

## The work's record

Rules and tests: [works and storage](spec/works-and-storage.md).

- **A record contract nobody owns.** `StreamWorkFacts6529` holds each work's record file,
  license, media list and pinned renderer. It has no owner and no upgrade path.
- **Tied to what was minted.** Anyone can open a work's record, and only with the item whose
  hash the token stores.
- **A fixed media list.** A work has 1 to 32 media files. Each has its SHA-256 and a role:
  primary, preview or auxiliary. No function changes the list.
- **Editable until final.** The lead artist can replace the descriptive record until the work
  is finalized. Each change names the work's current state hash, so a stale or replayed change
  fails.
- **Finalization.** Finalizing freezes the record for good. It also pins the renderer that
  draws the work, by address and code hash. If the code at that address ever differs,
  `tokenURI` reverts and the work is not drawn by other code.
- **Anyone can finalize after the first sale.** Once the first sale has an outcome, anyone can
  give notice and finalize 14 days later.
- **Repin.** Under the current rules module, only the network can point a finalized work at
  another renderer, and the call waits 7 days. The permanent contract refuses every repin once
  the artist locks the pin.
- **On Independent Stream the artist holds the renderer slot.** A wallet of the artist's
  account announces a renderer for the contract, and anyone installs it after the contract's
  `moduleDelay`. The artist can also empty the slot at once, and finalizing reverts while it
  is empty. The artist chooses the renderer that finalizing pins. A pin fixes that renderer's
  address and code hash, not what its code reads.
- **Powers an artist can give up.** The lead artist signs away, for good, the power to change
  the royalty rate, the license or the pinned renderer. Giving up the royalty or license power
  also needs the network's call, which waits 24 hours. The pin locks only after finalization.
  The locks sit in the permanent contracts and survive every module replacement.
- **Limits on a hostile module.** Whatever module holds the RECORDS slot, the permanent
  contract refuses to change the media, a finalized record, a locked license or a locked pin.
  It also refuses to move a work off CC0.
- **The license is a field.** Each work stores an SPDX-style license ID and the file ID of the
  license text. A work cannot be finalized until that text is stored on-chain in full.
- **CC0 is permanent.** A CC0 work names one fixed text per deployment, and it can never leave
  CC0.
- **Relicensing needs everyone.** Any other license change takes a signature from every party
  and the network's call, which waits 3 days.

## Files and storage

Rules and tests: [works and storage](spec/works-and-storage.md). Tools:
[`tools/content/`](../tools/content/README.md).

- **A file store nobody owns.** Anyone writes chunks and registers files in `ContentStore`. It
  has no owner, takes no payment and never deletes or rewrites a chunk.
- **Named by hash.** A chunk is stored as contract code and keyed by its keccak-256. A file's
  ID is the hash of its manifest. The ID holds no chain ID and no address, so a file has the
  same ID in every deployment.
- **Verified reads.** Every read hashes each chunk again and reverts on a missing or altered
  one. It never returns partial data.
- **Files up to about 100 MB.** A file has up to 4,096 chunks of 24,575 bytes. It declares its
  SHA-256, its MIME type and its encoding: plain, gzip, Base64 or both.
- **Anyone attests.** Anyone can attest, in steps that resume, that a file is complete or that
  a Base64 file is valid Base64.
- **Content addresses only.** A work's off-chain locations are `ar://` or `ipfs://` addresses.
  There is no HTTPS kind. Locations are append-only, and one can be marked dead.
- **A preferred-location switch.** A storage operator chooses which registered location is
  served first: for a file, a collection or a contract.
- **On-chain after mint.** Anyone can upload a work's files and mark the work on-chain
  complete. The flag is one-way.
- **Tools.** `tools/content` plans an upload and prints its calldata. It verifies a stored file
  from chain reads, rebuilds the media from the chain and computes the IPFS address offline.

## Metadata

Rules and tests: [rendering and tokenURI](spec/rendering-and-tokenuri.md). Integration:
[reading a work](integrators/reading-a-work.md).

- **Built on-chain at call time.** `tokenURI` returns a `data:` URI of JSON. A renderer
  contract builds it from the token's facts, the record file and the content store. The token
  has no base URI and no setter for one.
- **A validated record.** The renderer accepts a record only if it is valid UTF-8 and strict
  JSON within fixed limits: 12,288 bytes, a depth of 8 and 32 attributes.
- **A bad record does not blank the token.** With a missing or invalid record, `tokenURI` still
  answers the token's own facts and gives the reason in `record_status`.
- **Chain facts cannot be imitated.** The renderer writes the collection, serial, edition, seed
  and dispute traits from the chain. A record whose attributes reuse one of those names, or
  artist, artist ID, year, medium or dimensions, is refused.
- **Media in the token.** When a work is on-chain complete, a small primary file is in the
  metadata itself as a `data:` URI. At launch the limit is 256 KiB of attested Base64 or 32 KiB
  stored plain, and a gzip file is never inlined. Otherwise the metadata carries the preferred
  Arweave or IPFS address.
- **Checkable.** The metadata states the primary file's SHA-256 and MIME type, the license ID
  and the file ID of the license text.
- **The whole work in one call.** The renderer's `fullTokenURI` returns the work with its
  primary file inlined, or reverts. The limit is 1 MiB for a file stored as Base64 and 128 KiB
  for a file stored plain.
- **Script works.** A JavaScript primary is wrapped on-chain in an HTML page when it is stored
  plain, is on-chain complete and declares no dependencies. In `tokenURI` the script is at most
  8,192 bytes. The page sets `window.stream` with the token ID and the seed. The script cannot
  close its own tag.
- **It fails closed.** A failed read of the token, the record contract, the media or the
  statement log reverts. A failed collection-name or location read leaves that field out, and
  an unreadable record file counts as no record. A call with too little gas reverts and does
  not return reduced metadata.
- **Text is escaped.** Every string is checked as UTF-8 and escaped before it enters the JSON.
- **A dispute shows.** The latest dispute outcome recorded for a work appears as a trait, as
  the hash of its log entry. The platform key records outcomes. Other statements do not appear
  in the metadata.

## Randomness

Rules and tests: [entropy](spec/entropy.md).

- **Three seed policies.** A work has no seed, a seed the artist writes in the item, or a
  Chainlink VRF seed. The token stores the seed at mint, and it never changes.
- **The seed exists before the token.** A VRF work cannot start its sale until its seed is
  delivered. No token and no bid waits on the oracle.
- **Anyone requests.** Anyone can request the seed for approved content on 6529 Stream. On
  Independent Stream only a wallet of the artist requests, and pays for it. That path is off at
  launch.
- **One seed per content.** The first delivery is final. A repeat adds a request and leaves the
  earlier ones open, so whoever orders the deliveries chooses among them.
- **The makers see the seed before the start.** A delivered seed is public before the work is
  minted. On 6529 Stream the lead artist can still withhold or revoke the signed move, so the
  makers choose whether a work with that seed starts. On Independent Stream the artist can
  request another seed under a different content hash.
- **Anyone repeats a stalled request,** with a growing wait between repeats.
- **A pinned oracle.** The coordinator is pinned by code hash, checked at every request and
  delivery. The network replaces it after 7 days. Its callback gas limit and confirmation count
  stay inside compiled bounds. Its subscription and key hash do not.

## Statements and disputes

Rules and tests: [disputes and statements](spec/disputes-and-statements.md).

- **A statement log per work.** The log is append-only and hash-chained. It has no edit, delete
  or pause function.
- **Four kinds of writer.** The work's artist, its owner or a holder of a copy, a curator key
  and a platform key. Each can also sign a statement that someone else submits.
- **Governance has no direct path to write as the artist or the owner.** An address that holds
  every governed role is refused. The network can replace the contract that names a work's
  artist, after 7 days, and each artist entry records which one vouched for it.
- **What a dispute can do.** It can pause one running sale once, and cancel it by citing a
  recorded outcome.
- **What it cannot do.** After a sale, no dispute, role or module can move, freeze or burn the
  token. The outcome shows in the metadata.

## Museum records

Rules and schemas: [declarations and conventions](spec/declarations-and-conventions.md) and
[`schemas/`](spec/schemas/). Reference tools:
[`tools/conventions/`](../tools/conventions/README.md).

In the contracts:

- **A museum label in the record.** A work's record has the fields of a museum label: name,
  description, artists, year, medium and dimensions. The renderer validates them and writes
  artists, year, medium and dimensions as traits.
- **Statement kinds for a museum file.** The statement log names kinds for an artist statement,
  an interview, an exhibition, a conservation note, a storage copy, a fixity check and an
  accession. Each entry carries the document's hash, the hash of its schema's identifier, a
  locator and the writer's role. The identifier is the schema's `$id` string, not the schema
  file ([DCL-1](spec/declarations-and-conventions.md#document-format)). The log checks only
  that the field is nonzero.
- **New kinds need no deployment.** A kind is a label hash, and the log accepts any.
- **Declarations travel with the work.** A work can carry one declarations file in its media
  list. The item hash commits to it at approval, and nothing changes it afterwards.
- **Pinned libraries for generative works.** A registry maps a library's name and version to a
  file in the content store. The file must be complete on-chain, and a version is never
  rewritten or removed.

As conventions, each with a JSON Schema. Readers and the curation signer apply them, and no
contract enforces one:

- **A conservation floor.** The declarations state a work's preservation facts. Each file
  names at least two storage copies with distinct providers. The other facts are the format,
  the hash of the license text, display instructions and, for a generative work, its runtime
  and dependencies. When a wave's policy asks for it, the signer's tooling checks them before
  approval and publishes the result.
- **Catalogue raisonné.** The artist records a catalogue entry for a work: catalogue number,
  title, date, medium, dimensions, series, exhibitions and literature. The artist's profile
  names the whole catalogue by hash.
- **Citations.** An artist cites another work, on any chain, with a relation such as "derives
  from", "samples" or "same series".
- **Custody of a physical twin.** A named custodian signs an attestation that the object is
  held, released to a successor, missing or destroyed.
- **Control proof for a venue.** A venue checks by challenge and response that a person
  controls the wallet that holds a work. A hot wallet proves a cold holder through
  consolidation, and nothing is written on-chain.
- **A fact sheet for each work.** A generator builds it from reads at one block. It states what
  is recorded about the work and who can change what.
- **Display changes for a 1/1.** The artist proposes new display content, and the owner accepts
  it or restores the approved content. The token's media, content hash and `tokenURI` do not
  change.
- **No museum ontology on-chain.** The contracts store no vocabulary and no semantic graph.
  Formats such as CIDOC CRM, Linked Art, LIDO, PREMIS and IIIF are for an off-chain exporter to
  derive from the events, the records and the statement log. This repository has no such
  exporter.

## Governance

Rules and tests: [governance](spec/governance.md). Roles and delays: the generated
[role matrix](audit/roles.md) and the [trust assumptions](audit/trust-assumptions.md).
Procedures: [replacing a module](operations/replacing-modules.md),
[handing the network over](operations/network-handover.md).

- **One network address.** A single address holds the five network roles, and none of them can
  be granted to anyone else. It is a Safe today.
- **Four delays, compiled in.** A governed call has no delay, 24 hours, 3 days or 7 days. Which
  delay a function has is configuration: the network moves a function to another class with one
  action that waits 7 days. The role matrix lists each function with its class today.
- **The manager's own functions keep their delay.** They cannot be moved to another class or
  closed, so a handover and a change of brake always wait 7 days.
- **Narrow operational keys.** Pausing, signing approvals, switching storage locations and
  writing curator or platform statements are separate keys. A pauser key stops new sales and
  places the dispute pause on a running sale. The network grants or revokes a key at once.
- **Most setters name what they replace.** Such a scheduled change reverts if the value it
  expected has moved. The handover, the brake, `setOwner`, `setContractURI` and the
  waiting-period setters take no expected value.
- **Scheduled actions are public and expire.**
- **Handover in two steps.** The network proposes a successor, with a 7-day delay. Nothing
  changes until the successor itself accepts.
- **An optional brake.** One address, if set, can make a scheduled action wait 7 more days,
  once. It can never cancel or act. None is installed at launch.
- **Genesis in one transaction.** The configurator installs the roles once and keeps nothing.
- **No pause on the tokens.** A pause of a sale contract stops new sales only. The English
  auction also has the dispute pause, which holds one running sale for at most 3 days.
- **What no role can do.** Move, freeze or burn a token whose first sale has a recorded
  outcome. Change a work's media or maker, a finalized record, a CC0 license or a set lock.
  Change a vault's payees or shares. An unclaimed share still goes to the network after the
  unclaimed period.

## Independent Stream

Rules and tests: [Independent Stream](spec/independent-stream.md).

- **An artist's own contracts.** An ERC-721 and, if the artist wants, an ERC-1155. Each is a
  complete contract built on the same token source as the shared pair, with no proxy and no
  clone.
- **Deployed by anyone.** A deployer with no owner holds the template's creation code and
  records each copy it creates. It takes no fee.
- **One artist per contract.** The artist's ID is fixed at deployment, and the token accepts
  only that artist's works.
- **Listed with the artist's signature.** The Independent Stream registry lists a contract only
  if a deployer the network approved created it and the artist's account signed a consent. The
  consent commits to the fee share.
- **A fee share that only falls.** The network's share is recorded at listing, 10% at launch. A
  later change of the default does not touch it, and it can only be lowered.
- **The artist approves each work** and sets its royalty rate. Each collaborator signs consent
  to the work and the rate.
- **The same auctions.** A work sells in the same English auction contract as a 6529 Stream
  work. An edition sells in a second deployment of the uniform-price auction code, which adds
  the listing checks.
- **An unsold work stays in the auction.** It is not sent to the museum. Anyone can offer it
  again from 15 minutes after the end, while its contract is listed. The artist has no function
  to take it back.
- **An exit if settlement fails.** From 2 days after the end, anyone can close a sale whose
  settlement fails. The bid is refunded and the work stays in the auction.
- **The artist's own controls.** The artist's wallets manage the token's renderer slot, its
  `owner()` and its `contractURI`.
- **Delisting stops new work and ends running sales.** A running auction takes no more bids.
  Settled while its contract is delisted, it ends unsold and its bid is refunded. If the
  network relists the contract before anyone settles, the auction sells to its standing bid.
  An edition sale that has not cleared is void, with full refunds. Ownership, transfers,
  records, royalties and sealed editions are unaffected.
- **A replacement registry keeps the listings.** A new registry reads through to the one it
  replaced, and no artist signs again.
- **A wrong gate cannot reach held tokens.** The token reads the module that admits sale
  contracts for new mints, for editions with no seal and for the removal date a rescue counts
  from. A rescue also needs a holder that minted there and no recorded outcome.

## For integrators and indexers

Start at the [integrator guide](integrators/README.md).

- **State from logs.** Reference indexers in the tests rebuild the token contracts, the record
  contract, the directory, the split ledger, the escrow and the content store from logs alone
  ([events and indexing](integrators/events-and-indexing.md)). Logs carry no balances and no
  chunk bytes, and the two governed vaults have no indexer.
- **ABIs with a manifest.** `abi/` holds one JSON ABI per contract and interface, with its
  SHA-256 and, for an interface, its ERC-165 ID. CI fails when it differs from the build
  ([ABIs and interface IDs](integrators/abis-and-interface-ids.md)).
- **A pinned surface.** ABI and storage-layout snapshots, interface IDs, EIP-712 typehashes and
  event topics are committed, so a change shows in a diff.
- **Routine steps need no role.** Starting, opening, settling, finalizing after notice,
  uploading, attesting and expiring are open to anyone. The
  [reference keeper](../keeper/README.md) holds no role. For 6529 Stream works it sends all of
  these but uploads. For Independent Stream works it sends the settling, finalizing, attesting
  and expiring steps, and it does not start or open a sale. A claim pays only its caller, and
  only an artist's payout address releases that artist's share.
- **Examples that run.** The Foundry files in [`examples/`](../examples/README.md) compile with
  the suite and run in CI.
- **A facts file.** [`facts.json`](facts.json) is generated from the sources: addresses,
  settings with their bounds and the gas table.

## How it is built and checked

Details: [testing](testing/README.md) and the [auditor pack](audit/README.md). The counts below
are from the
[validation record of 28 November 2026](testing/validation-2026-11-28-freeze-candidate.md).

- **Tests.** 3,403 unit, fuzz and integration tests in 289 suites. Line coverage of `src/` was
  99.89% and branch coverage 99.31%, with a floor for each file.
- **Invariants and proofs.** 70 stateful invariant tests with models, 77 symbolic proofs and a
  second fuzzer with its own model.
- **Real external contracts.** Fork tests run the system against the real Safe, the 6529
  delegation contract and the Chainlink VRF coordinator.
- **Hostile modules.** Test suites install a module that lies, reverts, burns gas or re-enters,
  in each slot. They assert that no token moves and no fact or balance changes.
- **Mutation testing.** It runs weekly with a floor for each file
  ([scores](testing/mutation-scores.md)). Every surviving mutant in the permanent contracts and
  in the money and mint modules has a verdict.
- **Rules name tests.** Each on-chain rule in the specification names a test that exists, and
  CI fails when one does not. The 30 declaration rules are off-chain conventions and name no
  test.
- **Documents checked against the code.** CI compares the test names, interface IDs, event
  topics, sizes and line counts in the documentation with the build.
- **Static analysis.** CI fails on any High or Medium Slither finding that has no recorded
  disposition.
- **Budgets.** CI fails above 17,000 code lines of Solidity in `src/`, and on any
  `delegatecall` written there. The access manager inherits one from OpenZeppelin, which the
  scan does not read. It fails when a contract comes within 512 bytes of the size limit, or
  3,000 bytes for a core contract. Tests assert a gas ceiling and a storage-slot count for each
  measured operation.
- **Deployment.** Every address is known before the first transaction. The deploy script
  refuses any chain but a local one and Sepolia. On Sepolia it also refuses a network address
  that is not a plain Safe with a threshold of at least 2.
- **Read-back.** A read-only script compares a live instance with its configuration and replays
  the governance logs. It also compares each contract's runtime code with a fresh build.
- **Verified source.** All 35 contracts of the current
  [Sepolia instance](../deployments/11155111/README.md) are an exact match on Sourcify.
- **Published limits.** The repository lists 150 known limitations by ID, what is not tested
  and what did not run.

## Limits to know first

The full list is in [known limitations](audit/known-limitations.md).

- **Not audited.** No external auditor has reviewed the code, and a defect in permanent code
  cannot be patched.
- **Sepolia only.** The repository has no mainnet deployment path today.
- **The vote is off-chain.** TDH voting happens off-chain and a curation signer attests the
  result. One signer's signature is enough on-chain.
- **The network is one Safe today.**
- **Waiting periods are settings.** The module wait, the rescue period and the unclaimed period
  are network settings. The network changes them at once, so they are no guarantee. The
  module wait and the rescue period can be set to zero. The unclaimed period is never under
  30 days. The delays on governed calls change by one network action that itself waits 7
  days.
- **Some rules live in replaceable modules.** The consents a mint needs, the consents for a
  license or royalty change and the lower-only fee rule are there. So are the identity and
  payout answers, the rules on who edits, finalizes and repins a record, the location rules and
  the metadata. The permanent contracts enforce only the list under "What no role can do".
- **The museum conventions are off-chain.** No contract enforces a schema or a convention rule.
  The chain holds the hashes, and readers apply the rules.
- **An edition's royalty-rate lock is its own.** It is set when its 1/1's rate is locked. An
  edition created after that lock stays unlocked until one more call, which anyone can make.
  Until then a TERMS module can change that edition's rate.
- **Royalties are advisory.** ERC-2981 informs a marketplace and does not make it pay.
- **Media is off-chain until someone uploads it.** The contracts record a file's declared
  SHA-256 and never compute it. A reader checks it off-chain.
- **`tokenURI` costs gas.** The tests hold it to 8 million gas. A caller with a low gas limit
  gets a revert.
- **Auctions.** An English auction has no hard end while bids keep coming. An edition bid is
  locked until settlement.
