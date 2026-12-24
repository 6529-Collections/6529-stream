# Contributing

6529 Stream is pre-audit and under active construction.

## Contributing inference

Before you start, check the [help wanted
issues](https://github.com/6529-Collections/6529-stream/labels/help%20wanted). If you
contribute from outside the team, claim an available issue with that label before
preparing a pull request. Start with [`test/Integrators.t.sol`](test/Integrators.t.sol).

### Trace one artwork through a local example

Choose one example and write down what an artist and a collector each expect to see. Ask
a second reader to derive the result from the specification independently. Compare the
example with the test, including who holds the work and which quantities changed.

Use fictional addresses and local fixtures. For a larger project, compare the same
action for a unique work and an edition. Record the inputs, expected state and actual
state. Check the scope rules before proposing a contract change. No deployment or public
transaction is needed.

You can give an AI agent this starting prompt.

> Check whether an integrator can reconstruct the expected result from a contract
> example. Identify the relevant source and one counterexample to try. Give me a plan,
> the expected result and what remains unverified. Use only public material. Do not
> post, push or take any live action.

Check each suggestion yourself. Share one reproducible example with the revision you
checked and what you ruled out. Combine duplicate findings before submitting a report.
Use [SECURITY.md](SECURITY.md) for sensitive reports.

## Before you start

1. Read the [overview](docs/overview.md). Two architecture decision records (ADRs)
   bound every change: [ADR 0001, the v1 scope](docs/adr/0001-v1-scope.md), sets the scope, and
   [ADR 0010, a plain permanent core](docs/adr/0010-plain-permanent-core.md), says what is
   permanent.
2. Read the [specification](docs/spec/README.md) page for the area you are changing. It states
   the rules, with their IDs and the tests that prove them. Terms are in the
   [glossary](docs/glossary.md). The README in each `src/` folder is a code map of that module:
   its files, entry points, storage and bytecode notes, and the tests to run.
3. Read the engineering rules in [AGENTS.md](AGENTS.md#engineering-rules).
   [Testing](docs/testing/README.md) describes the layers of the suite, the coverage floors,
   mutation testing and the Halmos proofs.
4. Open an issue before a large change. A change outside the ADR scope needs a new ADR.

## What every change does

1. Keep each PR to one change. State what changed and why, how you checked it and the
   security consequence.
2. A change that alters a rule updates its specification page in the same PR.
3. Keep permanent code plain, as ADR 0010 sets out: no gas number and no `try`/`catch` in any
   permanent contract, and no assembly in `src/core/`. No permanent contract fixes a waiting
   period: every wait is a network setting. Comments cite only what a reader can look up here
   ([AGENTS.md](AGENTS.md#comments)).
4. Bring the tests with the code:
   - unit tests with specific revert selectors;
   - invariants for anything that moves money;
   - gas checks where the budgets apply.
5. `forge build` and `forge test` must pass and the CI budgets must hold. A PR merges only with
   the `Contracts` and `Static analysis` checks green. The [quickstart](docs/quickstart.md) has
   the commands and a local run of the whole system.
6. Map a new or changed `restricted` function in
   [`config/genesis.core.example.json`](config/genesis.core.example.json) in the same PR;
   `tools/check_genesis.py` fails otherwise. Then regenerate the
   [role and permission matrix](docs/audit/roles.md) with `python tools/gen_role_matrix.py`. CI
   checks it with `--check`.
7. Keep static analysis clean. Slither runs in CI, and a High or Medium finding needs a fix or
   a reviewed row in [docs/security/slither-triage.md](docs/security/slither-triage.md). To run
   it locally, install the pinned Slither with `python -m pip install -r requirements-tools.in`,
   which works on any platform, then run `python tools/check_slither.py`. CI installs the Linux
   hash lock, `requirements-tools.lock`.
8. Update the page that owns a fact, never a copy of it. Each fact has one owner, and other
   pages link to it ([where each fact lives](docs/README.md#where-each-fact-lives)). Run
   `python tools/check_markdown_links.py`, and after `forge build` run
   `python tools/check_docs_facts.py --artifacts out`. With `--update`, the second command also
   refreshes the audit scope's figures.

## Reporting a bug

Report bugs, ideas and documentation problems as
[issues](https://github.com/6529-Collections/6529-stream/issues/new/choose).

- Search the open and closed issues first. If the bug is already there,
  add a thumbs-up, or a comment with details the issue lacks.
- Report one bug per issue.
- Report only bugs you have seen happen yourself. A report written with
  an AI tool is welcome when you have reproduced the bug and checked
  every step and detail in it. Do not file unverified findings from an
  AI or automated audit of the code, alone or in bulk.
- Do not post keys, tokens, seed phrases, private messages or other
  people's personal data.
- Report a vulnerability privately, as [SECURITY.md](SECURITY.md)
  describes, never in a public issue or PR.
- If you are not on GitHub, post in the
  [6529 Tech Feedback wave](https://6529.io/waves/e933d8d6-0c78-4e8f-aa12-f67d8c11b4dc)
  on 6529.io.

## Pull requests from outside the team

Maintainers accept pull requests from outside the team only for
issues labeled
[`help wanted`](https://github.com/6529-Collections/6529-stream/labels/help%20wanted).

1. Comment on the issue to claim it before you start, and check that
   nobody else has claimed it.
2. Sign off every commit with `git commit -s`, which adds the `Signed-off-by:` line of the
   [Developer Certificate of Origin](https://developercertificate.org/).
3. Add or update tests that cover the change, and run the checks that
   [What every change does](#what-every-change-does) names.
