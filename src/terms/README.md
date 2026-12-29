# src/terms

`StreamTerms` is the royalty policy of existing works. It is a replaceable module behind the tokens, and the only caller of their royalty setters.

| File | What it is |
| --- | --- |
| `StreamTerms.sol` | The TERMS module ([`ITerms`](../interfaces/core/ITerms.sol)) of 6529 Stream and 6529 Stream Editions. Independent Stream tokens reach it through the directory's `INDEPENDENT_TERMS` slot. |

## Rules it holds

### The royalty rate

Only the token's RECORDS module (`WorkRules`) can change a work's royalty rate, through `setRoyaltyRate`. `WorkRules` calls it after it has checked every party's consent and the network's call. The receiver stays as it is. If the work has an edition, the edition takes the same rate.

Only the RECORDS module can lock a rate, through `lockRoyaltyRate`. `WorkRules` calls it when the lead creator renounces the royalty power, which also needs the network's call. The lock is stored in the ERC-721 token, which then refuses any other rate. The edition, if one exists and is not locked yet, takes the work's rate and is locked in the editions contract by the same call. An edition already locked keeps its rate. For an edition created later, anyone calls `lockEditionRoyaltyRate`.

`setRoyaltyRate` sets the master's rate first, so a call with any other rate reverts at the master before it reaches the edition. A call with the locked rate passes and sets the edition to that rate. It reverts at the edition only if another TERMS module locked the edition at a different rate.

### The network's share of royalties

`lowerFeeShare` lowers the network's share of a work's royalties and never raises it. Only the network can call it. The [role matrix](../../docs/audit/roles.md#streamterms) sets a 24-hour delay on the call.

The module stores nothing per work. The caller states the seller, the fee recipient and the share in force, and the call reverts unless those three derive the receiver the token stores. That receiver is the seller at a zero share, and otherwise the split vault at `ISplitFactory.walletFor(Splits.royaltyPayees(...), 0)`.

The fee recipient must be the split ledger's network fee vault, `ISplitFactory.network()`. The share that goes down is therefore the network's, and the caller cannot state the two parties the other way round. A work whose vault names another fee recipient cannot be lowered here.

At a nonzero share the module deploys the new split vault with `createWallet` before it sets it as receiver, so that receiver has code. At a zero share the receiver is the seller, which the module neither deploys nor checks for code.

### Editions

When a master's share is lowered, its edition moves with it if the edition's receiver is the master's old receiver. An edition with a receiver of its own is lowered by a call that names the editions contract as the token.

The constructor pairs 6529 Stream with 6529 Stream Editions, unless it is given the zero address for the editions. The network can pair a token with its editions contract through `setEditions`, which replaces any earlier pairing of the token. The call reverts with `InvalidEditions` unless the editions contract names the token as its `stream()` and is not paired already. The role matrix sets a 7-day delay on the call. An Independent Stream token needs no pairing. Unless the network paired it, its partner is the one the Independent Stream module lists, and that partner counts only if it names the token as its `stream()`.

That listing is read from the module in the directory's `INDEPENDENT_STREAM` slot. While the slot is empty the view `editionsOf` answers zero for a token the network did not pair. A call that needs the listing then reverts with `IndependentStreamModuleMissing`, and neither the master nor its edition changes (`ECO-48`). `setRoyaltyRate` needs it for a token the network did not pair. `lowerFeeShare` needs it for every Independent Stream token, because it reads the token's share there. A pair the network set with `setEditions` is read from this module, so its rate change needs no listing.

### Independent Stream tokens

Any token other than 6529 Stream and its editions counts as Independent Stream. A new share for a work or an edition of such a contract cannot exceed the share the Independent Stream module holds for the contract the call names (`IIndependentStreamGate.feeShareOf`). An Independent Stream editions contract has its own listing, so its own share bounds its editions, whatever the share of its 1/1 contract. An editions contract that module does not list, which the network paired with `setEditions`, is bound by the share of its 1/1 contract (`ECO-49`). That module only lowers a share.

## What it cannot do

`StreamTerms` has no function that moves a token or moves money held in a vault. Its only writes to a token are the royalty receiver, the royalty rate and the rate lock. Whatever it asks, the tokens refuse a rate over 100,000 and refuse to change a locked rate. If the network removes the module, the last receiver and rate stand: `royaltyInfo` reads only the token's own storage.

## Tests

`forge test --match-path "test/terms/*"` runs three test files with 28 tests, 2 of them fuzz tests. They cover rate changes through the RECORDS module only, the fee share that only goes down and the deployed receiver. They also cover an edition's share lowered with its master's or on its own, the bound an editions contract's own share sets, and the pairing of an Independent Stream token through its module. Three tests cover a royalty change while that module's slot is empty. No invariant suite covers this module.
