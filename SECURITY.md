# Security policy

6529 Stream is pre-audit: AI agents have reviewed the code, and no external audit has taken
place. Do not use these contracts to custody value.

[Known limitations](docs/audit/known-limitations.md) lists every known limit and accepted risk.

## Reporting a vulnerability

Do not open a public issue for an exploitable vulnerability.

1. Report it through GitHub private vulnerability reporting:
   <https://github.com/6529-Collections/6529-stream/security/advisories/new>
2. If that is unavailable, contact a maintainer privately and keep exploit details out of
   public channels.

Include:
- the affected contract or script path;
- the impact and preconditions;
- a minimal proof of concept where safe;
- the commit you tested.

Never include private keys or secrets.

## Scope

In scope:
- Solidity under `src/`;
- deployment scripts under `script/`;
- CI workflows.
