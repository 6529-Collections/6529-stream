# Documentation

The documentation of 6529 Stream has one page per job, and each fact has one owner page that
the others link to. If you are new to the system, start with the
[overview](overview.md).

> Pre-audit. See the [project status](../README.md#status).

| You want to | Read |
| --- | --- |
| Know what the system is and what is permanent | [Overview](overview.md) |
| See everything the contracts do, area by area | [Features](features.md) |
| See the contracts and how they call each other | [Architecture](architecture.md) |
| Look up a rule | The [specification](spec/README.md), by rule ID |
| Look up a term | The [glossary](glossary.md) |
| Build, test and run locally | [Quickstart](quickstart.md) and [Testing](testing/README.md) |
| Integrate a marketplace, wallet or indexer | [Integrator guide](integrators/README.md) |
| Review or audit | [Auditor pack](audit/README.md) |
| Know why a decision was made | [Architecture decision records](adr/README.md) (ADRs) |
| Deploy | The [runbook](../script/README.md) and the [genesis configuration](../config/README.md) |
| Replace a module or hand the network over | [Replacing a module](operations/replacing-modules.md) and [Handing the network over](operations/network-handover.md) |
| Report a vulnerability | [SECURITY.md](../SECURITY.md) |
| See what a release contains | The [release notes of `v1.0.0-rc.3`](releases/v1.0.0-rc.3.md), the current release candidate, and the [changelog](../CHANGELOG.md) |

## Where each fact lives

| Fact | Owner |
| --- | --- |
| Rules and parameters | The [specification](spec/README.md) page of the area, by rule ID |
| Event signatures and topic0 values | [Events and indexing](integrators/events-and-indexing.md) |
| Selector, role and delay | The generated [role matrix](audit/roles.md) |
| Gas budgets and measured gas | The table in [ADR 0004, gas budgets under Glamsterdam](adr/0004-gas-budgets-under-glamsterdam.md#the-table) |
| Accepted risks and known gaps | [Known limitations](audit/known-limitations.md) |
| Deployed addresses | [Addresses](integrators/addresses.md) and [`deployments/`](../deployments/11155111/README.md) |

The protocol was named "6529 Works" until 28 November 2026. Records dated before that day keep
the earlier name: the ADRs, the release notes, the earlier changelog entries, the validation
records and the deployment records.

[`tools/gen_facts.py`](../tools/gen_facts.py) generates [`facts.json`](facts.json) from these
owners for the 6529.io site.

## Checks on the documentation

The `CI` workflow runs the first six commands on every pull request. The `Writing` workflow
checks the lines a pull request changes, as the last command does; it is not a required check.

| Command | What it checks |
| --- | --- |
| `python tools/check_markdown_links.py` | Every link and anchor resolves |
| `python tools/gen_role_matrix.py --check` | The role matrix matches the genesis configuration |
| `python tools/check_docs_facts.py` | Test names, interface IDs, topic0 values and sizes match the code |
| `python tools/check_rules.py --uncovered` | Every rule names a test that exists, or is listed as known uncovered |
| `python tools/check_natspec.py` | NatSpec is complete |
| `python tools/check_comment_codes.py src script` | Comments cite only what a reader can look up |
| `6529-writer check --diff origin/main` | The changed lines follow the [6529 Writer](https://github.com/6529-Collections/6529-writer) guide |
