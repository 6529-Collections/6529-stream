# Protocol specification

The specification states how the 6529 Stream v1 contracts behave, in twelve pages, one for each
area. Each page names the area's contracts (permanent or module), says how the area works, lists
its settings and fixed numbers, and gives its rules with the tests that check them. The
[overview](../overview.md) introduces the system.

> The contracts have not been audited ([project status](../../README.md#status)).

Where an architecture decision record (ADR) and a page differ, the page follows the code.
[ADR 0010](../adr/0010-plain-permanent-core.md) is the current design: a small plain permanent
core and replaceable modules.

## Pages

| Page | Prefix | Covers |
| --- | --- | --- |
| [Stream and auctions](stream-and-auctions.md) | `AUC` | The permanent ERC-721, the seam with its modules, rescue, and the English auction from start to settlement |
| [Works and storage](works-and-storage.md) | `WS` | A work's facts (`StreamWorkFacts6529`, permanent) and rules (`WorkRules`, module); locators; the content store |
| [Editions and sales](editions-and-sales.md) | `ED`, `EA` | The permanent ERC-1155, rebind, and the uniform-price edition auction |
| [Curation](curation.md) | `CUR` | Package items and roots, approval, consent, the move signature, consume-once, content release |
| [Rendering and tokenURI](rendering-and-tokenuri.md) | `RND` | Which renderer draws a token, the metadata format, inline media |
| [Economics and payouts](economics-and-payouts.md) | `ECO` | Terms, split vaults, the escrow, releases, the unclaimed period |
| [Identity and recovery](identity-and-recovery.md) | `ID` | The accounts module: wallets, changes, contests, freezes, payouts |
| [Independent Stream](independent-stream.md) | `IND` | The Independent Stream token pair and the Independent Stream module |
| [Disputes and statements](disputes-and-statements.md) | `DSP` | The dispute pause, outcomes, content release, the statement log |
| [Entropy](entropy.md) | `ENT` | Optional VRF seeds |
| [Declarations and conventions](declarations-and-conventions.md) | `DCL` | Off-chain conventions for readers and tools |
| [Governance](governance.md) | `GV` | The network address, roles, settings and genesis |

Terms are in the [glossary](../glossary.md). Every governed function, with its role, is in the
generated [role matrix](../audit/roles.md).

## The pages for each step of a work

| Step | Page |
| --- | --- |
| Upload content, build and approve the package | [Works and storage](works-and-storage.md), [Curation](curation.md) |
| Seed a VRF work | [Entropy](entropy.md) |
| Start, bid, settle; royalties | [Stream and auctions](stream-and-auctions.md) |
| Pay the seller, the network and the payees | [Economics and payouts](economics-and-payouts.md) |
| Pause and cancel on an upheld dispute | [Disputes and statements](disputes-and-statements.md) |
| Open the record, amend it, finalize | [Works and storage](works-and-storage.md) |
| Draw the metadata | [Rendering and tokenURI](rendering-and-tokenuri.md) |
| Sell editions beside the 1/1 | [Editions and sales](editions-and-sales.md) |
| Change an account's wallets | [Identity and recovery](identity-and-recovery.md) |

## Conventions

- A permanent contract is deployed once and never replaced. A module is replaceable, in one of
  two ways. The network adds the module of a module slot, or a minter, after `moduleDelay`, and
  removes one at once. A dependency that a module names is swapped by a governed setter of that
  module. Examples are the mint policy in the sale contract, the curation verifier, the entropy
  module, the VRF coordinator and wrapper, and the statement log's artist resolver. Each of these
  has a compare-and-set setter under `SUCCESSOR_SETTER`, 7 days in the example genesis. The
  [role matrix](../audit/roles.md) lists every governed setter with its role and delay.
- The waiting periods in permanent contracts are the network's settings. The network changes each
  at once, and zero is allowed, so no period is a guarantee. The launch values are `moduleDelay`
  7 days, `rescueDelay` 14 days, `rebindDelay` 14 days and `unclaimedPeriod` 180 days. The one
  exception is `unclaimedPeriod`, which is never under 30 days.
- Numbers inside modules (auction timers, the accounts module's notices, the 14-day finalize
  notice) are compiled or governed values of those modules.
- Rates and shares are out of 100,000, so the 6.529% royalty is exactly 6,529.
- Sales are in ETH only. The split ledger and the escrow also hold ERC-20 royalties.
- A gas figure is Prague gas unless it says otherwise
  ([ADR 0004](../adr/0004-gas-budgets-under-glamsterdam.md)).
- "Anyone" means the function is permissionless.
- Rule IDs are each page's own. A retired ID stays in its table, marked "Retired", and is never
  reused.

## Differences from the ADRs

[ADR 0010](../adr/0010-plain-permanent-core.md) amends five earlier ADRs:
[0001 (v1 scope)](../adr/0001-v1-scope.md),
[0004 (gas budgets under Glamsterdam)](../adr/0004-gas-budgets-under-glamsterdam.md),
[0007 (permanence)](../adr/0007-permanence.md),
[0008 (Independent Stream)](../adr/0008-independent-stream.md) and
[0009 (the second permanence pass)](../adr/0009-second-permanence-pass.md). It changes four points:

- which contracts are permanent;
- the start budget: 370,000 Prague gas and 8 new slots, or 400,000 and 9 for a start with a bid of
  a VRF work;
- the Independent Stream templates;
- the waits in permanent contracts, which are now the network's settings.

The earlier register of smaller differences is in [the version of 17 November
2026](https://github.com/6529-Collections/6529-stream/blob/fd360599794f42f9ab4f9bea9119de9da9c1a02f/docs/spec/README.md#differences-from-the-adrs).

## Reporting a mismatch

If the code and a page disagree, the code is what runs. Open an issue that names the page, the
rule ID and the code. If the mismatch is exploitable, report it privately as
[SECURITY.md](../../SECURITY.md) describes.
