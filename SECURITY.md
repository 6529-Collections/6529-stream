# Security policy

6529 Stream has had no external audit. AI agents have reviewed the code. Do not use these
contracts to hold value.

The known limits and accepted risks are listed in
[known limitations](docs/audit/known-limitations.md).

## Reporting a vulnerability

Do not open a public issue for an exploitable vulnerability.

1. Report it through GitHub private vulnerability reporting, which is enabled for this
   repository: <https://github.com/6529-Collections/6529-stream/security/advisories/new>
2. If you cannot use that form, contact a maintainer listed in
   [CODEOWNERS](.github/CODEOWNERS) privately. Keep exploit details out of public channels.

Include:
- the affected contract or script path;
- the impact and preconditions;
- the steps to reproduce it, with a minimal proof of concept if you have one;
- the commit you tested.

Never include private keys or secrets.

## Scope

In scope:
- Solidity under `src/`;
- deployment scripts under `script/`;
- CI workflows.
