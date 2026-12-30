# Sepolia r14 deployment handoff

This handoff describes the isolated, opt-in `sepolia-r14` instance on Sepolia (chain ID `11155111`); the r13 instance and its defaults are unchanged, and this work has not been merged or deployed to mainnet.

## Deployment record

The confirmed record is [`core-1798592364.json`](core-1798592364.json), recorded at source commit [`0532918`](https://github.com/6529-Collections/6529-stream/tree/053291842d7eacdb6e29c484f36c1e36f476d21a) and record commit [`15cd614`](https://github.com/6529-Collections/6529-stream/blob/15cd6141275cde2cef3e8fe2105f9da05843511d/deployments/11155111/core-1798592364.json).

All 37 deployment transactions succeeded in blocks `12439917` through `12439954`; the network Safe acceptance receipt is [`0x8285d0a8ce93fd46499b20083b67b1cbf3e6eb8b78e4d6f982e25f7b940299dc`](https://sepolia.etherscan.io/tx/0x8285d0a8ce93fd46499b20083b67b1cbf3e6eb8b78e4d6f982e25f7b940299dc). The deployment used `728,006,054` gas and `0.009399` test ETH in fees.

Strict readback at block `12439956` verified 35 runtime code entries and an exact genesis match against `config/sepolia-r14/genesis.json` with SHA-256 `0xd88cfb6ac5034fecd942bf275ce32483a37e1367cb3ae27fd319d3550dbdef15`. Sourcify verified exact creation and runtime bytecode for all 38 r14 contracts: 35 core contracts, the open gate, and two Independent Stream contracts.

## Deployed endpoints

| Contract | Sepolia address |
| --- | --- |
| `Stream6529` | [`0xc790Bf3D97CC946B116711395E48F9FF3C58101C`](https://sepolia.etherscan.io/address/0xc790Bf3D97CC946B116711395E48F9FF3C58101C) |
| `StreamEditions6529` | [`0x4BC65b4C0a8990CC688BE92D032660737Ec47009`](https://sepolia.etherscan.io/address/0x4BC65b4C0a8990CC688BE92D032660737Ec47009) |
| `PackageRegistry` | [`0xA6285d971f58fe96A70746D1DC47f571CFd81c73`](https://sepolia.etherscan.io/address/0xA6285d971f58fe96A70746D1DC47f571CFd81c73) |
| `IndependentStreamRegistry` | [`0xA52C503E7c1d7AD6A2c16AAdcba9Af7E5F32097c`](https://sepolia.etherscan.io/address/0xA52C503E7c1d7AD6A2c16AAdcba9Af7E5F32097c) |
| `EnglishAuction` | [`0xe7a1D978df8a14479CE6Bf33aBC87C1bC36A4FA2`](https://sepolia.etherscan.io/address/0xe7a1D978df8a14479CE6Bf33aBC87C1bC36A4FA2) |
| `UniformEditionAuction` | [`0x131bc4B8d3eE75625C8b3d2B6006F383576D195C`](https://sepolia.etherscan.io/address/0x131bc4B8d3eE75625C8b3d2B6006F383576D195C) |
| `IndependentEditionAuction` | [`0x9868F5490E98bEbaF94cDD363DA83907263BA502`](https://sepolia.etherscan.io/address/0x9868F5490E98bEbaF94cDD363DA83907263BA502) |
| `SaleStarter` | [`0x2F8Cf03D7B59932F4FAb5Aa82928A654723F0F80`](https://sepolia.etherscan.io/address/0x2F8Cf03D7B59932F4FAb5Aa82928A654723F0F80) |

The complete address inventory is in the deployment record; these links are convenience references for the primary-sale and edition-sale interfaces.

## Source interfaces

The following source files are pinned to the deployed source commit: [`IStream.sol`](https://github.com/6529-Collections/6529-stream/blob/053291842d7eacdb6e29c484f36c1e36f476d21a/src/interfaces/core/IStream.sol), [`IPackageRegistry.sol`](https://github.com/6529-Collections/6529-stream/blob/053291842d7eacdb6e29c484f36c1e36f476d21a/src/interfaces/IPackageRegistry.sol), [`IIndependentStreamRegistry.sol`](https://github.com/6529-Collections/6529-stream/blob/053291842d7eacdb6e29c484f36c1e36f476d21a/src/interfaces/IIndependentStreamRegistry.sol), [`IEnglishAuction.sol`](https://github.com/6529-Collections/6529-stream/blob/053291842d7eacdb6e29c484f36c1e36f476d21a/src/interfaces/IEnglishAuction.sol), [`IUniformEditionAuction.sol`](https://github.com/6529-Collections/6529-stream/blob/053291842d7eacdb6e29c484f36c1e36f476d21a/src/interfaces/IUniformEditionAuction.sol), and [`PrimarySaleTerms.sol`](https://github.com/6529-Collections/6529-stream/blob/053291842d7eacdb6e29c484f36c1e36f476d21a/src/libraries/PrimarySaleTerms.sol).


SDK support is published at [`394cc1919df6398559f59788ee75e210f8d98ee8`](https://github.com/6529-Collections/6529-stream-sdk/commit/394cc1919df6398559f59788ee75e210f8d98ee8); its opt-in guard covers the eight item-bearing writes and rejects unsupported instances before wallet or RPC access, while r13 remains the default.

The live rehearsal used an ordered-pair/carry Merkle layout, while the SDK canonical `packageTree` sorts leaves and builds a complete tree. Both roots and proofs verified, but the roots differ; this is a layout interoperability detail, not a contract bug. Main Stage must build, sign and preview the same SDK-canonical root and preserve already-approved roots and proofs rather than recomputing them with another layout.

## Instance scope and remaining checks

The opt-in r14 instance is configured for a one-hour primary auction, with edition auctions closing fifteen minutes later; it does not replace or alter r13.

All eight original sales and eight edition sales are settled. Eight claim transactions completed the 16 edition copies, and the 48-step journal is complete.

The verifier confirms nine negative cases: three curated refusals with invalid roots, three corrected curated historical calls that change only the signed share, and three Independent refusals that change only the signed share. These are authorization/refusal checks, not payout totals. The live payout fixture uses a single seller payee; collaborator proportions have local test coverage but are not represented in this live fixture.

Paid verification passed with 16 sale outcomes and 56 snapshot matches. All eight original sales had paid outcomes, and all eight edition claim balances were 2. Across the sales, `0.401600000000000024` ETH was paid: `0.195780000000000008` ETH in creator proceeds and `0.205820000000000016` ETH to the network. The 100% network-share cases paid creators zero primary proceeds, and secondary royalties were unchanged.

Withdrawal verification passed. The creator received gross proceeds of `0.195780000000000008` ETH, verified by balance increase plus transaction gas; network Test Safe [`0x54a769fe591c3F47CF83d30b69e576497CE34454`](https://sepolia.etherscan.io/address/0x54a769fe591c3F47CF83d30b69e576497CE34454) received `0.205820000000000016` ETH. The seller and fee recipient vault balances are zero, escrow debt is zero, and the split was released exactly. The check used pre-block `12440438` and post-block `12440441`; creator release [`0xc825ce3da101fda459d1494fc8e1ff97a0673297e2bfefdbf035ddbda1c8750f`](https://sepolia.etherscan.io/tx/0xc825ce3da101fda459d1494fc8e1ff97a0673297e2bfefdbf035ddbda1c8750f) and network forwarding [`0xf7b68a41840403a1c4cfa634d295367f24634c934a6d31c2fecc3ce8ace1f237`](https://sepolia.etherscan.io/tx/0xf7b68a41840403a1c4cfa634d295367f24634c934a6d31c2fecc3ce8ace1f237) are verified.

Public evidence files are [r14-withdrawals.json](flows/r14-withdrawals.json), [r14-payout-preflight.json](flows/r14-payout-preflight.json), [r14-items.json](flows/r14-items.json), and [r14-paid-outcomes.json](flows/r14-paid-outcomes.json). These checks used the public Tenderly endpoint; reproducing them requires historical `eth_call` at the recorded blocks. The `--sdk ../SDK` argument must resolve to the built SDK checkout at commit `394cc1919df6398559f59788ee75e210f8d98ee8`. Set `$env:PUBLIC_HTTPS_RPC` to an endpoint that serves those historical calls before running the three verifiers from the repository root.

```powershell
node script/sepolia/verify_primary_share_items.mjs --sdk ../SDK --flow deployments/11155111/flows/r14.json --rpc $env:PUBLIC_HTTPS_RPC --out deployments/11155111/flows/r14-items.json
python script/sepolia/verify_primary_share_receipts.py --record deployments/11155111/core-1798592364.json --curated-state deployments/11155111/flows/r14.json --independent-state deployments/11155111/flows/r14.json --rpc $env:PUBLIC_HTTPS_RPC --out deployments/11155111/flows/r14-paid-outcomes.json
python script/sepolia/verify_primary_share_withdrawals.py --record deployments/11155111/core-1798592364.json --flow deployments/11155111/flows/r14.json --preflight deployments/11155111/flows/r14-payout-preflight.json --paid-outcomes deployments/11155111/flows/r14-paid-outcomes.json --rpc $env:PUBLIC_HTTPS_RPC --out deployments/11155111/flows/r14-withdrawals.json
```

The open test gate at [`0x268345c4d440220e27CEAF8dc682c19449a36846`](https://sepolia.etherscan.io/address/0x268345c4d440220e27CEAF8dc682c19449a36846) is deployed. Its public governance and gate receipts are in [`flows/r14.json`](flows/r14.json): the gate deployment and both role grants succeeded, and post-gate readback at block `12440042` found the same 35 runtime codes plus exactly the two intended role differences (`CURATION_SIGNER=4` and `PLATFORM=8`). This open test gate approves any test package and does not prove Main Stage voting or consent integration.

The VRF consumer has not yet been registered for r14, and secondary royalty behavior remains unchanged.

No merge or mainnet deployment is included in this handoff.