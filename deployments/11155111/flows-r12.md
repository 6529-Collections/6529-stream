# Sepolia r12: the open gate, fourteen titled works and their sales (10 December 2026)

On 10 December 2026 a test-only contract,
[`SepoliaOpenGate`](../../script/sepolia/SepoliaOpenGate.sol), opened r12 to any wallet.
Fourteen titled works then went through to started sales, and four throwaway bidder keys placed
bids.

r12 is an instance of the plain permanent core
([ADR 0010](../../docs/adr/0010-plain-permanent-core.md)). It was the current Sepolia instance
until r13 was deployed on 15 December 2026 ([flows-r13.md](flows-r13.md)). It runs `main` at
`75eb6977` with that commit's launch defaults, so its 1/1 English auction runs 24 hours. Its
addresses are in [`core-1796927916.json`](core-1796927916.json) and its deployment is recorded in the
[Sepolia README](README.md#sepolia-r12-10-december-2026-earlier-instance-with-an-open-gate).
The record dates from 10 December 2026. The fourteen 1/1 sales have since ended, and on
15 December 2026 `EnglishAuction` reported each of them `SETTLED`.

The 125 transactions sent on r12 after the deployment fall into five groups:

- [the acceptance, the gate and the collection](#the-acceptance-the-gate-and-the-collection);
- [ten 6529 Stream works](#ten-6529-stream-works), two of them with an edition sale;
- [an artist's Independent Stream contracts and four works](#an-artists-independent-stream-contracts-and-four-works),
  two of them with an edition sale;
- [the bids](#the-bids): four 1/1 bids and thirteen edition bids;
- [what r12 does not show](#what-r12-does-not-show): the sales are still running.

The gate removes curation on this test instance: while it holds `CURATION_SIGNER` and
`PLATFORM`, every package anyone submits is approved and anyone creates collections
([The open gate](../../script/sepolia/open-gate.md)). It refuses to deploy or answer on any
chain but Sepolia and a local development chain, and it must never be deployed on mainnet. The
two grants are governance changes. `script/VerifyCore.s.sol` passed at the chain's head before
them, after the acceptance in block 12,310,692. After them it passes with
`ALLOW_GOVERNANCE_CHANGES=1`, which prints exactly the two grants.

r12 is a rehearsal on a testnet with throwaway keys. The code has not been audited.

Each table row gives two gas figures. The first is the Sepolia receipt. Sepolia reprices state
creation (the Glamsterdam fork), so a receipt is higher than the Prague figure the gas budgets
are written in. The second is the same transaction replayed on its parent block's state at
Prague prices (`flows.ps1 -Step prague`, which runs `cast run --quick --evm-version prague`).

[`script/sepolia/Flows.s.sol`](../../script/sepolia/Flows.s.sol) or
[`script/sepolia/OpenGate.s.sol`](../../script/sepolia/OpenGate.s.sol) planned every
transaction against the live chain.
[`script/sepolia/flows.ps1`](../../script/sepolia/flows.ps1) sent each one with `cast send`
and kept the state file, [`flows/r12.json`](flows/r12.json). The From column names these keys:

- `any` is the keeper key, `0xc355996C5BB53121680Cea79A7290eB816487D50`, which holds no role.
- `artist` is the throwaway artist key of r5 to r11,
  `0x111Cb972e6734feA580D403555a2a0ed4Cd3Ae1B`.
- `bidder1` to `bidder4` are the throwaway bidder keys of r5 to r11:
  `0x87c149588aDd6f7cAe0a851EaE23B8eb44187c95`, `0x01e876C194a523faf9d2edFD0132cdA762e01A33`,
  `0x74246c6CDe014636f8FC10F53dDabf780F05e79a` and
  `0x66dBd0eaeeAF88cC22b66bC95a927a6179B55289`.

The network's three calls went through its Safe with two owner signatures each, and the keeper
key sent them. `flows.ps1` computed each Safe transaction hash locally and compared it with the
Safe's own before the owners signed.

No curation signer, platform or curator key signed or sent anything.

The works come from two works files,
[`r12-stream.json`](../../script/sepolia/works/r12-stream.json) and
[`r12-independent.json`](../../script/sepolia/works/r12-independent.json). Each work has a
title, a description and a drawing that is stored whole on-chain as SVG. The artist names are
invented, the drawings are made by a script, and one throwaway key is the artist of every work
([the works files](../../script/sepolia/works/README.md)). After the sends, `tokenURI` of each
of the fourteen tokens returned the title, the description and the drawing of its works file.

## The acceptance, the gate and the collection

| Step | Label | From | Block | Sepolia gas | Replay at Prague prices | Transaction |
| --- | --- | --- | ---: | ---: | ---: | --- |
| The network Safe accepts the network (Safe nonce 19) | `acceptNetwork` | any | 12,310,692 | 174,114 | 83,710 | [`0x2275cb33…`](https://sepolia.etherscan.io/tx/0x2275cb336255e80f4aecdcbcefde5f67bfff1a918a9d40fd42c122311f65c751) |
| The gate is created through the CREATE2 factory | `deployOpenGate` | any | 12,310,702 | 5,782,064 | 842,766 | [`0x0eaacc70…`](https://sepolia.etherscan.io/tx/0x0eaacc7007efdf82eb57b01104c7ed0ce50bfd9aa58a0c76685fab47aa122bdd) |
| The Safe grants the gate `CURATION_SIGNER` (Safe nonce 20) | `grantOpenGate-curationSigner` | any | 12,310,703 | 294,257 | 116,217 | [`0xc144af89…`](https://sepolia.etherscan.io/tx/0xc144af899d2dbc57f607769943f05f32d2bd00b5048aaf822fea450364bb0a51) |
| The Safe grants the gate `PLATFORM` (Safe nonce 21) | `grantOpenGate-platform` | any | 12,310,704 | 294,257 | 116,217 | [`0xe2f08b9d…`](https://sepolia.etherscan.io/tx/0xe2f08b9d71ca445616f0400dc888fcf9c32f7ae69d340a522199930e8d2ba63e) |
| The artist creates collection 1, "Sepolia Test Works", through the gate | `createCollection-openGate` | artist | 12,310,709 | 482,050 | 135,270 | [`0xd352a7f4…`](https://sepolia.etherscan.io/tx/0xd352a7f44f96fe022ce5b7cbea436507abf070956cf02ef7554afa1266ffbf8b) |

Any account can create the gate. Its address,
[`0x247c07467B9bcEC064b7cC9E0836381DC96DCE02`](https://sepolia.etherscan.io/address/0x247c07467B9bcEC064b7cC9E0836381DC96DCE02), depends
only on its code and on r12's `CurationVerifier` and `Stream6529`. The two grants took effect
in the blocks that mined them, and `flows.ps1 -Step gateState` then read both roles. The
artist called `SepoliaOpenGate.createCollection`. The gate, holding `PLATFORM`, forwarded the
call to `Stream6529`, which created collection 1.

## Ten 6529 Stream works

The ten works are tokens 1 to 10 of `Stream6529`, in collection 1. Each is in a 1/1 sale in
`EnglishAuction` with a minimum opening bid of 0.05 ETH. A bid in a sale's last 15 minutes
moves its end to 15 minutes after that bid.

| Token | Title | Artist named in the record | Edition sale | 1/1 sale ends (UTC, 11 December 2026) |
| ---: | --- | --- | --- | --- |
| 1 | "Harbor Lights" | Mara Lindqvist | No | 19:00:36 |
| 2 | "Seed Head" | Teo Arkwright | Yes, edition 2 | 19:00:48 |
| 3 | "Quilt for a Cold House" | Mara Lindqvist | No | 19:01:00 |
| 4 | "Ridgeline" | Teo Arkwright | No | 19:01:12 |
| 5 | "Primer" | Teo Arkwright | Yes, edition 5 | 19:01:24 |
| 6 | "Murmuration" | Mara Lindqvist | No | 19:01:48 |
| 7 | "Plaid for Thursday" | Mara Lindqvist | No | 19:02:00 |
| 8 | "Seigaiha, Evening" | Mara Lindqvist | No | 19:02:12 |
| 9 | "Tumbling Blocks" | Teo Arkwright | No | 19:02:24 |
| 10 | "Night Shift" | Teo Arkwright | No | 19:02:36 |

### The uploads

The keeper key sent the files of the ten works. `ContentStore` accepts uploads from any
account. Each work has a drawing and a descriptive record, and each file takes one write and
one registration.

| Step | Label | From | Block | Sepolia gas | Replay at Prague prices | Transaction |
| --- | --- | --- | ---: | ---: | ---: | --- |
| The drawing of "Harbor Lights" is written to the content store | `r12-stream-writeChunk-media-0` | any | 12,310,710 | 7,174,258 | 1,041,124 | [`0xf1a9bd20…`](https://sepolia.etherscan.io/tx/0xf1a9bd20adb9064bd3ea651056bd4d0dae9201e255bb65aa56586b72d8b41f37) |
| The drawing of "Harbor Lights" is registered as a file | `r12-stream-registerManifest-media-0` | any | 12,310,711 | 580,853 | 146,953 | [`0xc8a1a830…`](https://sepolia.etherscan.io/tx/0xc8a1a830cc9f497a44adac99e7f9bd74d571f40522ecf9bfa1754ea95412df6c) |
| The descriptive record of "Harbor Lights" is written to the content store | `r12-stream-writeChunk-record-0` | any | 12,310,712 | 639,084 | 123,332 | [`0x553b4fc8…`](https://sepolia.etherscan.io/tx/0x553b4fc8bd74cc8f70ec2c8dbd44da8d3d84ff6e46fb1f521f95a822f02fe3cb) |
| The descriptive record of "Harbor Lights" is registered as a file | `r12-stream-registerManifest-record-0` | any | 12,310,713 | 581,870 | 147,970 | [`0x89738eb2…`](https://sepolia.etherscan.io/tx/0x89738eb2f316f1248d658028769b210dcb1eb455cd5f1978ea2197cf5e8fc070) |
| The drawing of "Seed Head" is written to the content store | `r12-stream-writeChunk-media-1` | any | 12,310,715 | 12,773,429 | 1,827,677 | [`0x915ec587…`](https://sepolia.etherscan.io/tx/0x915ec5879aa8fa8bcad19bf6f35ea7106bc07e6e993029ca048736869065b66a) |
| The drawing of "Seed Head" is registered as a file | `r12-stream-registerManifest-media-1` | any | 12,310,716 | 580,853 | 146,953 | [`0xc7c6615a…`](https://sepolia.etherscan.io/tx/0xc7c6615a75b94f1ff42c0a4b2e7b77c5814f4f87f58a5a1d7fde94c48e62716a) |
| The descriptive record of "Seed Head" is written to the content store | `r12-stream-writeChunk-record-1` | any | 12,310,717 | 634,458 | 122,696 | [`0x5ecfd4fe…`](https://sepolia.etherscan.io/tx/0x5ecfd4fee054ee083904e2ef0647371feaea57c7d2f3e00ac9af2f65d175254d) |
| The descriptive record of "Seed Head" is registered as a file | `r12-stream-registerManifest-record-1` | any | 12,310,718 | 581,870 | 147,970 | [`0x1a86105c…`](https://sepolia.etherscan.io/tx/0x1a86105c4f44982c167d655d96f7470fd20fc4b93844be1cbbb583308f12518d) |
| The drawing of "Quilt for a Cold House" is written to the content store | `r12-stream-writeChunk-media-2` | any | 12,310,719 | 5,153,134 | 757,226 | [`0x47ec5711…`](https://sepolia.etherscan.io/tx/0x47ec57113477ad0eafb8fa6c9fe29ae1eaa973d90fe5855d46136744854263f8) |
| The drawing of "Quilt for a Cold House" is registered as a file | `r12-stream-registerManifest-media-2` | any | 12,310,720 | 580,853 | 146,953 | [`0xcb081c8b…`](https://sepolia.etherscan.io/tx/0xcb081c8b1da90d7b7c9dffc8f151d3212a4900f4bc4f84c33b49dbc36b983943) |
| The descriptive record of "Quilt for a Cold House" is written to the content store | `r12-stream-writeChunk-record-2` | any | 12,310,721 | 687,062 | 130,074 | [`0x626399e5…`](https://sepolia.etherscan.io/tx/0x626399e57526c022369e17c3a7ef9051a31f2622cb3790fe91154068229e4272) |
| The descriptive record of "Quilt for a Cold House" is registered as a file | `r12-stream-registerManifest-record-2` | any | 12,310,722 | 581,870 | 147,970 | [`0xafd2f845…`](https://sepolia.etherscan.io/tx/0xafd2f8455a3f49f927fb04ac24a5c936a44812d524974c394929acebb81cb784) |
| The drawing of "Ridgeline" is written to the content store | `r12-stream-writeChunk-media-3` | any | 12,310,723 | 13,171,163 | 1,883,553 | [`0x75e7a65d…`](https://sepolia.etherscan.io/tx/0x75e7a65d6478faf69dff42e121faa72e238388719e85d90938250573c986b341) |
| The drawing of "Ridgeline" is registered as a file | `r12-stream-registerManifest-media-3` | any | 12,310,724 | 580,841 | 146,941 | [`0x585f7db0…`](https://sepolia.etherscan.io/tx/0x585f7db0c4ca6b9b46c6aaebfc122b4d8d9fd9f713ab91ebdac3ea1fb4b94973) |
| The descriptive record of "Ridgeline" is written to the content store | `r12-stream-writeChunk-record-3` | any | 12,310,725 | 608,080 | 118,934 | [`0x3ec1b060…`](https://sepolia.etherscan.io/tx/0x3ec1b060b137972dbfb18e1860163b04194a50d049a50b6296ab6f598685dc80) |
| The descriptive record of "Ridgeline" is registered as a file | `r12-stream-registerManifest-record-3` | any | 12,310,726 | 581,870 | 147,970 | [`0x10b10ea6…`](https://sepolia.etherscan.io/tx/0x10b10ea6acdf7ea3b5e7142b00fcc12ff34a5421fa9dc8bcfaaae3618c569b20) |
| The drawing of "Primer" is written to the content store | `r12-stream-writeChunk-media-4` | any | 12,310,727 | 6,760,958 | 982,988 | [`0x883395e5…`](https://sepolia.etherscan.io/tx/0x883395e5562adfd61159d44de9ee80acde529c5b7f6eb7197f111364ca035cc7) |
| The drawing of "Primer" is registered as a file | `r12-stream-registerManifest-media-4` | any | 12,310,728 | 580,841 | 146,941 | [`0x0c88c8f3…`](https://sepolia.etherscan.io/tx/0x0c88c8f3f6bd6727efa5795a3478b11de08d300efb86eb71549b5cfbd4762984) |
| The descriptive record of "Primer" is written to the content store | `r12-stream-writeChunk-record-4` | any | 12,310,729 | 648,336 | 124,604 | [`0x4c07631c…`](https://sepolia.etherscan.io/tx/0x4c07631cf711e414967aa93795e1102b04dd919aeae07d84221c581194497424) |
| The descriptive record of "Primer" is registered as a file | `r12-stream-registerManifest-record-4` | any | 12,310,730 | 581,870 | 147,970 | [`0x15b7fc58…`](https://sepolia.etherscan.io/tx/0x15b7fc587ec3b223c452d03d08db9df35ba6480a4f9704dbe19f83ee72eb7d32) |
| The drawing of "Murmuration" is written to the content store | `r12-stream-writeChunk-media-5` | any | 12,310,731 | 20,460,674 | 2,907,882 | [`0x181c2049…`](https://sepolia.etherscan.io/tx/0x181c20490415ee228cafa80ef1c037693e7537c7e2eaf9f21c745da959f6275e) |
| The drawing of "Murmuration" is registered as a file | `r12-stream-registerManifest-media-5` | any | 12,310,732 | 580,853 | 146,953 | [`0x6a9be928…`](https://sepolia.etherscan.io/tx/0x6a9be92873f68106f63a56a25eb89ebd65cfa793d466bed36c8b6c1ba51ab800) |
| The descriptive record of "Murmuration" is written to the content store | `r12-stream-writeChunk-record-5` | any | 12,310,733 | 656,058 | 125,676 | [`0xdd649fcf…`](https://sepolia.etherscan.io/tx/0xdd649fcfdcfa1f788c014ae89b33ba3b2c84258bea1f5e6736969e534d80b934) |
| The descriptive record of "Murmuration" is registered as a file | `r12-stream-registerManifest-record-5` | any | 12,310,734 | 581,870 | 147,970 | [`0xbe13e091…`](https://sepolia.etherscan.io/tx/0xbe13e0911975a9c17b00d9170a404f891305c97cd831a2224e55d27dc07e26b5) |
| The drawing of "Plaid for Thursday" is written to the content store | `r12-stream-writeChunk-media-6` | any | 12,310,735 | 2,242,235 | 348,411 | [`0x82f61016…`](https://sepolia.etherscan.io/tx/0x82f610168fd76ca7bb67abbb601a91b39858d5a7afbc730b1ce31f7b7f4244b6) |
| The drawing of "Plaid for Thursday" is registered as a file | `r12-stream-registerManifest-media-6` | any | 12,310,736 | 580,817 | 146,917 | [`0xbd638650…`](https://sepolia.etherscan.io/tx/0xbd638650c2c3ccb5e17e218c858196c29166b4ef3786bbd781806ddd615ebc71) |
| The descriptive record of "Plaid for Thursday" is written to the content store | `r12-stream-writeChunk-record-6` | any | 12,310,737 | 657,600 | 125,888 | [`0xa1fb410c…`](https://sepolia.etherscan.io/tx/0xa1fb410c549c4bbe0f1b020878b07b57e95efd098afe7acb704e7ab4d4840ace) |
| The descriptive record of "Plaid for Thursday" is registered as a file | `r12-stream-registerManifest-record-6` | any | 12,310,738 | 581,870 | 147,970 | [`0xafcb4010…`](https://sepolia.etherscan.io/tx/0xafcb401019c82957cc7946bcc243d1d621f5228a556dfcea9c5008d829c56d3f) |
| The drawing of "Seigaiha, Evening" is written to the content store | `r12-stream-writeChunk-media-7` | any | 12,310,739 | 9,559,037 | 1,376,085 | [`0xc6829b31…`](https://sepolia.etherscan.io/tx/0xc6829b315385c9034d0efc4c444096718bf3fca7b3a3ad9ba2d8eb743d6cd915) |
| The drawing of "Seigaiha, Evening" is registered as a file | `r12-stream-registerManifest-media-7` | any | 12,310,740 | 580,853 | 146,953 | [`0x76ff05b0…`](https://sepolia.etherscan.io/tx/0x76ff05b0f57b49fa5e68a2f3516e1272544ff3fa84c216b05519cffe45dfb680) |
| The descriptive record of "Seigaiha, Evening" is written to the content store | `r12-stream-writeChunk-record-7` | any | 12,310,741 | 637,542 | 123,120 | [`0x8ba472eb…`](https://sepolia.etherscan.io/tx/0x8ba472eb3ac8220cb16272308b1f3aec965b552289c23eaa9c10a590a2d93bff) |
| The descriptive record of "Seigaiha, Evening" is registered as a file | `r12-stream-registerManifest-record-7` | any | 12,310,742 | 581,870 | 147,970 | [`0xa480af88…`](https://sepolia.etherscan.io/tx/0xa480af88b7435b38d0847eb0e8a4afd3b291dc72e8330f8cb1ee685046ad5d3f) |
| The drawing of "Tumbling Blocks" is written to the content store | `r12-stream-writeChunk-media-8` | any | 12,310,743 | 6,575,373 | 957,021 | [`0x4097ac8e…`](https://sepolia.etherscan.io/tx/0x4097ac8eb63611026aef1c701350257f57b1d8c6307e2db8811d089b01988595) |
| The drawing of "Tumbling Blocks" is registered as a file | `r12-stream-registerManifest-media-8` | any | 12,310,744 | 580,853 | 146,953 | [`0xbb29cd34…`](https://sepolia.etherscan.io/tx/0xbb29cd34043307f9f05524f89177d82590a48adbe45e4f10d3e05ba9f61ed409) |
| The descriptive record of "Tumbling Blocks" is written to the content store | `r12-stream-writeChunk-record-8` | any | 12,310,745 | 634,458 | 122,696 | [`0xcd9e3b54…`](https://sepolia.etherscan.io/tx/0xcd9e3b54b361ac67c83e69c5a0457f51c5d43e5bf98258da3fd4e04c9beda74f) |
| The descriptive record of "Tumbling Blocks" is registered as a file | `r12-stream-registerManifest-record-8` | any | 12,310,746 | 581,858 | 147,958 | [`0x62ab3916…`](https://sepolia.etherscan.io/tx/0x62ab39168a5769d294c6b16410046ada7f31adec91bb0043c7a6e4f3fc85f6c8) |
| The drawing of "Night Shift" is written to the content store | `r12-stream-writeChunk-media-9` | any | 12,310,747 | 5,600,366 | 820,034 | [`0xa16aea10…`](https://sepolia.etherscan.io/tx/0xa16aea10b5ca7a94f652c03afaeed6e5101da88b5c6985916034818528e6ec05) |
| The drawing of "Night Shift" is registered as a file | `r12-stream-registerManifest-media-9` | any | 12,310,748 | 580,853 | 146,953 | [`0x3037c0c2…`](https://sepolia.etherscan.io/tx/0x3037c0c2f97f55256ae9d86508d3b897b6cc046035b99735079ad9fb3ac901df) |
| The descriptive record of "Night Shift" is written to the content store | `r12-stream-writeChunk-record-9` | any | 12,310,749 | 589,565 | 116,379 | [`0xb07cc427…`](https://sepolia.etherscan.io/tx/0xb07cc427fe44f93e0d58fd0a59dd67146ecbc850e009c249efee0dde30459f4d) |
| The descriptive record of "Night Shift" is registered as a file | `r12-stream-registerManifest-record-9` | any | 12,310,750 | 581,870 | 147,970 | [`0xa3251d0f…`](https://sepolia.etherscan.io/tx/0xa3251d0fc05a04da29c8a850e1dfbe5dd3a7a974bbba125f81475b1dea0c4ab7) |

### The package, the starts and the edition sales

| Step | Label | From | Block | Sepolia gas | Replay at Prague prices | Transaction |
| --- | --- | --- | ---: | ---: | ---: | --- |
| The package of ten works is registered with the gate's approval | `r12-stream-registerPackage-openGate` | any | 12,310,751 | 284,009 | 112,669 | [`0xf0dd6bcb…`](https://sepolia.etherscan.io/tx/0xf0dd6bcb4ec4779175aa2bb58e69bae04a38cb66a0d5b90fd7d1fe0fe5b85295) |
| The artist's acceptance (relayed); it creates the account | `r12-stream-acceptPackage` | any | 12,310,752 | 841,740 | 229,900 | [`0xa3f6295e…`](https://sepolia.etherscan.io/tx/0xa3f6295eb7c758f8752ca94a9207f54433c57199b240a2b626fe9b618748b57f) |
| `SaleStarter.start` of "Harbor Lights": token 1 | `r12-stream-saleStarter-0` | any | 12,310,754 | 2,763,059 | 751,323 | [`0x0bed454a…`](https://sepolia.etherscan.io/tx/0x0bed454abbb745c7d84e55d32b896bd8b840310b167094ed4545a6f91cb3840d) |
| `SaleStarter.start` of "Seed Head": token 2 | `r12-stream-saleStarter-1` | any | 12,310,755 | 1,748,522 | 577,262 | [`0x9ebe03f0…`](https://sepolia.etherscan.io/tx/0x9ebe03f034d4d0ef40a2a2d094bcc0e58ccdc11d4808c4cf4fa0bc297c832b9d) |
| `SaleStarter.start` of "Quilt for a Cold House": token 3 | `r12-stream-saleStarter-2` | any | 12,310,756 | 1,748,822 | 577,562 | [`0x6846472e…`](https://sepolia.etherscan.io/tx/0x6846472e66696db99b9ca20796113e1d388b6e4243d4dcd94122dd4440337df5) |
| `SaleStarter.start` of "Ridgeline": token 4 | `r12-stream-saleStarter-3` | any | 12,310,757 | 1,748,775 | 577,515 | [`0x433e21b6…`](https://sepolia.etherscan.io/tx/0x433e21b644fddcfd65f879f1f27dd2c8c1f02ac6eb812a1bc127a031766abd84) |
| `SaleStarter.start` of "Primer": token 5 | `r12-stream-saleStarter-4` | any | 12,310,758 | 1,748,496 | 577,236 | [`0xc3becabc…`](https://sepolia.etherscan.io/tx/0xc3becabc43da3c04de1eec0fa3a9d433581a20622ea75726e166e1718dac4200) |
| `SaleStarter.start` of "Murmuration": token 6 | `r12-stream-saleStarter-5` | any | 12,310,760 | 1,748,841 | 577,581 | [`0x2742a9d6…`](https://sepolia.etherscan.io/tx/0x2742a9d67689a355e1140c644f7781fee17637bcd3f0b057c940dee6a791a888) |
| `SaleStarter.start` of "Plaid for Thursday": token 7 | `r12-stream-saleStarter-6` | any | 12,310,761 | 1,748,795 | 577,535 | [`0x0ed18b12…`](https://sepolia.etherscan.io/tx/0x0ed18b12b83904085b7771c4a474db8316f6ca454f3b73f3b75c41c7e6941171) |
| `SaleStarter.start` of "Seigaiha, Evening": token 8 | `r12-stream-saleStarter-7` | any | 12,310,762 | 1,748,822 | 577,562 | [`0xdd17b1f0…`](https://sepolia.etherscan.io/tx/0xdd17b1f0f63a8c1ffbccefbf70301bcbe37bc76f5cb339aad436f60aa1d649c6) |
| `SaleStarter.start` of "Tumbling Blocks": token 9 | `r12-stream-saleStarter-8` | any | 12,310,763 | 1,747,149 | 575,889 | [`0x6ef3590e…`](https://sepolia.etherscan.io/tx/0x6ef3590ea0a803167a32d9ab4788f6efd347588944950a21d7090d523e69591b) |
| `SaleStarter.start` of "Night Shift": token 10 | `r12-stream-saleStarter-9` | any | 12,310,764 | 1,747,148 | 575,888 | [`0xd56e8328…`](https://sepolia.etherscan.io/tx/0xd56e83285f6ec1888e80f60932c3e17a8d5267312b817b7ba6e65f39dedaa427) |
| The edition sale of "Seed Head" opens (edition 2) | `r12-stream-openEdition-2` | any | 12,310,765 | 698,041 | 261,041 | [`0x9036cf1b…`](https://sepolia.etherscan.io/tx/0x9036cf1bf59b3d700a50bcc73efe84a1d0bfabfee8ead3ccb78940dca29b1a1b) |
| The edition sale of "Primer" opens (edition 5) | `r12-stream-openEdition-5` | any | 12,310,766 | 698,027 | 261,027 | [`0x2d59f136…`](https://sepolia.etherscan.io/tx/0x2d59f1368b99a2460c4de7029b3f7ae74d6a65d7519784d811bf791de5384bc2) |
| The record of token 1 is marked complete on-chain | `markOnChainComplete-1` | any | 12,310,767 | 58,996 | 56,296 | [`0x309823dd…`](https://sepolia.etherscan.io/tx/0x309823dd0f5461f3421734aa1668258deecc4d8e356fc1c1e65555e691d3f988) |
| The record of token 2 is marked complete on-chain | `markOnChainComplete-2` | any | 12,310,768 | 58,996 | 56,296 | [`0xb4d781c8…`](https://sepolia.etherscan.io/tx/0xb4d781c88b2ec0a572300eaa6d593821202f18200d0d5cf145ea0fbfeaa755dc) |
| The record of token 3 is marked complete on-chain | `markOnChainComplete-3` | any | 12,310,769 | 58,996 | 56,296 | [`0x4990e72f…`](https://sepolia.etherscan.io/tx/0x4990e72fb4fc80043125e1f35a701527110b0de30eb012c8f20834605dd66fd2) |
| The record of token 4 is marked complete on-chain | `markOnChainComplete-4` | any | 12,310,770 | 58,996 | 56,296 | [`0x63718073…`](https://sepolia.etherscan.io/tx/0x63718073a83d9c91e99d751a7042ff2bcc3ff6158f46ddca7bcc41d3558ed601) |
| The record of token 5 is marked complete on-chain | `markOnChainComplete-5` | any | 12,310,771 | 58,996 | 56,296 | [`0x7d10d52c…`](https://sepolia.etherscan.io/tx/0x7d10d52cf190a5aedbfa936b41b6d0f95055650000305f2a665f9030e5ec677d) |
| The record of token 6 is marked complete on-chain | `markOnChainComplete-6` | any | 12,310,772 | 58,996 | 56,296 | [`0x3431fd52…`](https://sepolia.etherscan.io/tx/0x3431fd52ca3807d655df1cef28ced4296c0162082c841502453d4da3ca7ea7ae) |
| The record of token 7 is marked complete on-chain | `markOnChainComplete-7` | any | 12,310,773 | 58,996 | 56,296 | [`0x5866ee9a…`](https://sepolia.etherscan.io/tx/0x5866ee9a350523f0bd955aaaceb97792599afed0959fa76043e54f9a1cb08a70) |
| The record of token 8 is marked complete on-chain | `markOnChainComplete-8` | any | 12,310,774 | 58,996 | 56,296 | [`0x195eba16…`](https://sepolia.etherscan.io/tx/0x195eba16ed3b8ab176ad67be79d526d1520c017ed3c30949446383aadb438c76) |
| The record of token 9 is marked complete on-chain | `markOnChainComplete-9` | any | 12,310,775 | 58,996 | 56,296 | [`0xb1b4de01…`](https://sepolia.etherscan.io/tx/0xb1b4de010c92306145cfc46898814af764e5a416ed39812252d51b775ec61fc1) |
| The record of token 10 is marked complete on-chain | `markOnChainComplete-10` | any | 12,310,776 | 58,996 | 56,296 | [`0xd86f1ccc…`](https://sepolia.etherscan.io/tx/0xd86f1ccce7f557f1904a59360f492e40d828d13f02dcaee19e97567a6fac355d) |

The keeper registered the package of ten works (root
`0x641fba592647a12a3fbf93d74dab24c20e1528007e54baed94407b63e727c921`) with the attestation that
`gate.attestationOf(root)` returned. `PackageRegistered` names the gate as the signer. The
artist signed its acceptance and each work's move, and the keeper relayed them. Each
`SaleStarter.start` minted one token into the English auction's custody and opened its record.
The two edition sales are in `UniformEditionAuction`, for editions 2 and 5 of
`StreamEditions6529`. Neither edition has a cap.

## An artist's Independent Stream contracts and four works

The artist key deployed its own pair of Independent Stream contracts and listed both. The 1/1
contract is
[`0xf38A299b6eF9854eCec557636a09266Bc05cE85F`](https://sepolia.etherscan.io/address/0xf38A299b6eF9854eCec557636a09266Bc05cE85F)
and the editions contract is
[`0x6f9952412E889DDCaA2488ed6D871058d4127A3a`](https://sepolia.etherscan.io/address/0x6f9952412E889DDCaA2488ed6D871058d4127A3a).
The works file named the two contracts. No curation applies to them: the artist approves each
work.

| Token | Title | Artist named in the record | Edition sale | 1/1 sale ends (UTC, 11 December 2026) |
| ---: | --- | --- | --- | --- |
| 1 | "Guilloche No. 2" | Odile Ferran | No | 19:10:48 |
| 2 | "Small Constellations" | Odile Ferran | Yes, edition 2 | 19:11:00 |
| 3 | "Monsoon" | Odile Ferran | No | 19:11:12 |
| 4 | "Nine Rooms" | Odile Ferran | Yes, edition 4 | 19:11:24 |

The four works are tokens 1 to 4 of the artist's 1/1 contract, each in a sale in
`EnglishAuction` that started with no bid. The artist approved each work on-chain, and the
keeper key then sent its start. The two edition sales are in `IndependentEditionAuction`, for
editions 2 and 4 of the artist's editions contract.

| Step | Label | From | Block | Sepolia gas | Replay at Prague prices | Transaction |
| --- | --- | --- | ---: | ---: | ---: | --- |
| The artist deploys the 1/1 contract "Odile Ferran" (`FERRAN`) | `r12-independent-independentDeploy` | artist | 12,310,778 | 23,025,202 | 3,152,674 | [`0x290ff205…`](https://sepolia.etherscan.io/tx/0x290ff205547b81587ecd440e6072c972b5e1891142b82817feaf441179b321c2) |
| The drawing of "Guilloche No. 2" is written to the content store | `r12-independent-writeChunk-independent-media-work-0` | any | 12,310,779 | 6,415,849 | 934,511 | [`0x68d13215…`](https://sepolia.etherscan.io/tx/0x68d132151526cb5a051d66f4420f4e4e1ad5656ab09a797d903ed42d51a055ef) |
| The drawing of "Guilloche No. 2" is registered as a file | `r12-independent-registerManifest-independent-media-work-0` | any | 12,310,780 | 580,853 | 146,953 | [`0x643990f4…`](https://sepolia.etherscan.io/tx/0x643990f498a9b4f420b4f165483acd25dab81322cc13156718e9860fed8ab728) |
| The descriptive record of "Guilloche No. 2" is written to the content store | `r12-independent-writeChunk-independent-record-work-0` | any | 12,310,781 | 643,710 | 123,968 | [`0xff46e106…`](https://sepolia.etherscan.io/tx/0xff46e106e406e2bba44f4eb49d3d2b0705fb0de4d3ed9283acdb9e9e28994649) |
| The descriptive record of "Guilloche No. 2" is registered as a file | `r12-independent-registerManifest-independent-record-work-0` | any | 12,310,782 | 581,870 | 147,970 | [`0x04214076…`](https://sepolia.etherscan.io/tx/0x04214076647fbd4b775076aebab8c41ab0d4ec50654dedb5b812f19159f46be2) |
| The artist lists the 1/1 contract in the registry | `r12-independent-independentRegister` | artist | 12,310,783 | 296,920 | 124,780 | [`0x89738e64…`](https://sepolia.etherscan.io/tx/0x89738e6469ce63a49ad78d382d224bf951ac374c935104ab0cc279095a703fc2) |
| The artist approves "Guilloche No. 2" | `r12-independent-independentApproveItem-work-0` | artist | 12,310,784 | 151,326 | 68,506 | [`0xfbeaf2e5…`](https://sepolia.etherscan.io/tx/0xfbeaf2e5637cfad90b3be92b369adb7b721171d8717d0524f4d0ec53c78a8066) |
| The drawing of "Small Constellations" is written to the content store | `r12-independent-writeChunk-independent-media-work-1` | any | 12,310,785 | 5,835,636 | 853,114 | [`0x90c2a39c…`](https://sepolia.etherscan.io/tx/0x90c2a39cb9defdc6f006abd4835a45778da5e306b505c8ade8804048d354e851) |
| The drawing of "Small Constellations" is registered as a file | `r12-independent-registerManifest-independent-media-work-1` | any | 12,310,786 | 580,853 | 146,953 | [`0xf8fdff34…`](https://sepolia.etherscan.io/tx/0xf8fdff3406c92ce4f3be79005615a661c88cd17ae8a38c02450e13a46078f4c5) |
| The descriptive record of "Small Constellations" is written to the content store | `r12-independent-writeChunk-independent-record-work-1` | any | 12,310,787 | 629,832 | 122,060 | [`0x45bb5570…`](https://sepolia.etherscan.io/tx/0x45bb55707df3ce4f7a880dfc853755e3f95cf498d7bac798d8938307a6b35972) |
| The descriptive record of "Small Constellations" is registered as a file | `r12-independent-registerManifest-independent-record-work-1` | any | 12,310,788 | 581,858 | 147,958 | [`0x07bb0588…`](https://sepolia.etherscan.io/tx/0x07bb058837404dae83caddb6ab122ab600e59d4a4813975eea80ac3bb65df20d) |
| The artist approves "Small Constellations" | `r12-independent-independentApproveItem-work-1` | artist | 12,310,789 | 151,326 | 68,506 | [`0x14e1bc53…`](https://sepolia.etherscan.io/tx/0x14e1bc53773d92df2a452e39d4cf66e091a1f4ab7f806f53a6938ed383f21ee9) |
| The drawing of "Monsoon" is written to the content store | `r12-independent-writeChunk-independent-media-work-2` | any | 12,310,790 | 11,919,187 | 1,707,697 | [`0x0488675f…`](https://sepolia.etherscan.io/tx/0x0488675f553aef01a6324077387888fc9303fb8ffe35e9aa3565b0e93523f57e) |
| The drawing of "Monsoon" is registered as a file | `r12-independent-registerManifest-independent-media-work-2` | any | 12,310,791 | 580,829 | 146,929 | [`0x110db1a6…`](https://sepolia.etherscan.io/tx/0x110db1a6031eccad4a698133602b7081fed06f3241c88dc643138b4765a481bf) |
| The descriptive record of "Monsoon" is written to the content store | `r12-independent-writeChunk-independent-record-work-2` | any | 12,310,792 | 614,248 | 119,782 | [`0x7283a872…`](https://sepolia.etherscan.io/tx/0x7283a8721455ff11f73111d2b0f33578ff2a7f32be6270229669474f6358ccb8) |
| The descriptive record of "Monsoon" is registered as a file | `r12-independent-registerManifest-independent-record-work-2` | any | 12,310,793 | 581,858 | 147,958 | [`0xb97e2c5e…`](https://sepolia.etherscan.io/tx/0xb97e2c5ee87aa8081750ef2ad5f6b2dadf7178474682763fc9b4f76789645cdf) |
| The artist approves "Monsoon" | `r12-independent-independentApproveItem-work-2` | artist | 12,310,794 | 151,326 | 68,506 | [`0x80125dc0…`](https://sepolia.etherscan.io/tx/0x80125dc024942b3acefe9420766e78cd717f6cf69b16e6f1126d8653fd739442) |
| The drawing of "Nine Rooms" is written to the content store | `r12-independent-writeChunk-independent-media-work-3` | any | 12,310,795 | 3,180,021 | 480,103 | [`0x62c2b7d4…`](https://sepolia.etherscan.io/tx/0x62c2b7d4b4912da2e035dcca44bb4f2dd6b8548795543c5ab29de8fdf627259a) |
| The drawing of "Nine Rooms" is registered as a file | `r12-independent-registerManifest-independent-media-work-3` | any | 12,310,796 | 580,853 | 146,953 | [`0xaf5a099e…`](https://sepolia.etherscan.io/tx/0xaf5a099e6e62da21a808152aa46aeca266611d8d6b23076beff66fa22e973b40) |
| The descriptive record of "Nine Rooms" is written to the content store | `r12-independent-writeChunk-independent-record-work-3` | any | 12,310,797 | 629,832 | 122,060 | [`0xcc27b549…`](https://sepolia.etherscan.io/tx/0xcc27b5498f660d09d8481812a67c0e74d79dc1c0edf32fba39945bb2a37a0eb7) |
| The descriptive record of "Nine Rooms" is registered as a file | `r12-independent-registerManifest-independent-record-work-3` | any | 12,310,798 | 581,870 | 147,970 | [`0x2746e866…`](https://sepolia.etherscan.io/tx/0x2746e8665a4dca65532cddf75b4e4e5c4b147fd65d19f8b7e61a0242dfe01d0f) |
| The artist approves "Nine Rooms" | `r12-independent-independentApproveItem-work-3` | artist | 12,310,799 | 151,326 | 68,506 | [`0x52c2da3d…`](https://sepolia.etherscan.io/tx/0x52c2da3d7c0060633fc3fb9998fcbe769e86e4007fa18719d08833eda1c75b2d) |
| The artist deploys the editions contract "Odile Ferran Editions" (`FERRANED`) | `r12-independent-independentEditionsDeploy` | artist | 12,310,800 | 17,806,088 | 2,416,228 | [`0x4ac51125…`](https://sepolia.etherscan.io/tx/0x4ac51125edd723b99566c3c7ca95ed6772b1a6f5cf0e572d84fa7a8afd41b072) |
| The artist lists the editions contract in the registry | `independentEditionsRegister` | artist | 12,310,801 | 521,232 | 173,052 | [`0x58f87a0b…`](https://sepolia.etherscan.io/tx/0x58f87a0b31c677075b8032fa14cf94ee17c8d4668bff007f5797036469de3530) |
| "Guilloche No. 2" starts with no bid: token 1 | `r12-independent-independentStart-work-0` | any | 12,310,802 | 1,716,489 | 485,071 | [`0x8fa3bdb8…`](https://sepolia.etherscan.io/tx/0x8fa3bdb85ffba323ebcf33df710939e8ef252206b171c4550862f434ca371b7a) |
| "Small Constellations" starts with no bid: token 2 | `r12-independent-independentStart-work-1` | any | 12,310,803 | 1,010,927 | 368,587 | [`0x65ee6822…`](https://sepolia.etherscan.io/tx/0x65ee6822bb95cd6beef665d8437213e160920ab946a5d2e4d189e0902ce12f78) |
| "Monsoon" starts with no bid: token 3 | `r12-independent-independentStart-work-2` | any | 12,310,804 | 1,002,674 | 360,334 | [`0x5e205953…`](https://sepolia.etherscan.io/tx/0x5e205953d312314ba6b76db6e86db420a79214e179e88e1eed6869c3c20cf680) |
| "Nine Rooms" starts with no bid: token 4 | `r12-independent-independentStart-work-3` | any | 12,310,805 | 1,010,939 | 368,599 | [`0xcb1d3ae0…`](https://sepolia.etherscan.io/tx/0xcb1d3ae08ebf75e741521fb1f165640b82b961edcc4f9cc064efc963b293c977) |
| The edition sale of "Small Constellations" opens (edition 2) | `r12-independent-independentOpenEdition-2` | any | 12,310,806 | 845,705 | 320,285 | [`0x4dc9e812…`](https://sepolia.etherscan.io/tx/0x4dc9e812c143f352af729a4cdc5270ab03a4aa69619a8a1ab4cc38c1cf626e14) |
| The edition sale of "Nine Rooms" opens (edition 4) | `r12-independent-independentOpenEdition-4` | any | 12,310,807 | 845,705 | 320,285 | [`0x4db9ca48…`](https://sepolia.etherscan.io/tx/0x4db9ca484ad63cae8eb69d5aefbb9cc3f76eb3ab1847c6ee24f792a4a5b51506) |
| The record of token 1 opens | `r12-independent-independentOpenRecord-work-0` | any | 12,310,808 | 728,538 | 205,818 | [`0xdff84c03…`](https://sepolia.etherscan.io/tx/0xdff84c0319c8c07b3930062b78bdb126e04e3e7d065c944b59dcc0c53d11828d) |
| The record of token 1 is marked complete on-chain | `r12-independent-markOnChainComplete-1` | any | 12,310,809 | 58,952 | 56,252 | [`0xe63ebc50…`](https://sepolia.etherscan.io/tx/0xe63ebc505a9290d619bbacc11a1f4aec2e5d1225287bcfa83646aa89263ab302) |
| The record of token 2 opens | `r12-independent-independentOpenRecord-work-1` | any | 12,310,810 | 728,922 | 206,202 | [`0xa8b558bc…`](https://sepolia.etherscan.io/tx/0xa8b558bcf34ef7cf2c08c0226e991e82ee2efe6b3aade194b2667b324f59bd00) |
| The record of token 2 is marked complete on-chain | `r12-independent-markOnChainComplete-2` | any | 12,310,811 | 58,952 | 56,252 | [`0x9f7d2af6…`](https://sepolia.etherscan.io/tx/0x9f7d2af6750c1b263b117abc571627b85281149d76343f826c11ad6846cabbe8) |
| The record of token 3 opens | `r12-independent-independentOpenRecord-work-2` | any | 12,310,812 | 728,514 | 205,794 | [`0x9e2de1e1…`](https://sepolia.etherscan.io/tx/0x9e2de1e14cb0a496195a0cbaae24f1d08a0f3e9dd44a3a1f74c8b72e07dd0aa6) |
| The record of token 3 is marked complete on-chain | `r12-independent-markOnChainComplete-3` | any | 12,310,813 | 58,952 | 56,252 | [`0xb18cca3d…`](https://sepolia.etherscan.io/tx/0xb18cca3d2061403a91d0dd120ba4d8b60c57458d21cf2afba7ffde52c788e142) |
| The record of token 4 opens | `r12-independent-independentOpenRecord-work-3` | any | 12,310,814 | 728,934 | 206,214 | [`0x986a3687…`](https://sepolia.etherscan.io/tx/0x986a368727a8122438cb14855bcf5b42ee9f7fd00804f6c39091ab573ff9f64c) |
| The record of token 4 is marked complete on-chain | `r12-independent-markOnChainComplete-4` | any | 12,310,815 | 58,952 | 56,252 | [`0x7c87580c…`](https://sepolia.etherscan.io/tx/0x7c87580c29ef4d3cb1e3f8d60b6cd58decc119ebc31139618bb47613a7e8ad96) |

## The bids

| Step | Label | From | Block | Sepolia gas | Replay at Prague prices | Transaction |
| --- | --- | --- | ---: | ---: | ---: | --- |
| Bidder 1 bids 0.05 ETH on "Harbor Lights" (token 1) | `bid-1-harbor-lights-bidder1` | bidder1 | 12,310,818 | 151,693 | 63,273 | [`0x53645b92…`](https://sepolia.etherscan.io/tx/0x53645b926fa7513f70a119de36424ae6fa3f6567fc69fdf7466267eded292fb6) |
| Bidder 4 outbids it with 0.0525 ETH, the minimum next bid | `bid-1-harbor-lights-bidder4` | bidder4 | 12,310,819 | 169,802 | 74,182 | [`0xe87c7754…`](https://sepolia.etherscan.io/tx/0xe87c7754f05391e31fc4c49028da662216d2615a5b54b02802acd66df52ac6fb) |
| Bidder 3 bids 0.05 ETH on "Murmuration" (token 6) | `bid-6-murmuration-bidder3` | bidder3 | 12,310,820 | 151,693 | 63,273 | [`0x4ff6ad20…`](https://sepolia.etherscan.io/tx/0x4ff6ad20accb27f42d6074fd0e49f248abde3ac5c9994a9dc6a225f35a566045) |
| Bidder 1 claims its refunded 0.05 ETH | `claimCredits` | bidder1 | 12,310,821 | 32,237 | 31,996 | [`0xd47063fa…`](https://sepolia.etherscan.io/tx/0xd47063faffb5c9cbb429a7a8609328e76a58a14e0e4fdd151b3831dfd4f5f262) |
| Bidder 1 bids 0.05 ETH on "Guilloche No. 2" (the artist's token 1) | `bid-independent-1-guilloche-bidder1` | bidder1 | 12,310,822 | 174,180 | 84,960 | [`0xec9ea055…`](https://sepolia.etherscan.io/tx/0xec9ea0557329f1b342e4fbcd52b4ae9c6fb4314d3ab714149a986308945588c3) |
| Bidder 2 bids for 3 copies of "Seed Head" at ladder step 20, sending 0.000783 ETH | `stream-editionBid-2-1` | bidder2 | 12,310,823 | 269,367 | 86,127 | [`0xc59ef2c2…`](https://sepolia.etherscan.io/tx/0xc59ef2c22df3659f67c32adb7b50c8f3e035774d783cf7acc7e31f9287da4366) |
| Bidder 1 bids for 1 copy of "Seed Head" at ladder step 28, sending 0.000383 ETH | `stream-editionBid-2-2` | bidder1 | 12,310,824 | 269,420 | 86,180 | [`0x5f1e4354…`](https://sepolia.etherscan.io/tx/0x5f1e435456ef5944e327fdff96421b0a1bc1867e58f664e1fb71b04372e39b17) |
| Bidder 3 bids for 2 copies of "Seed Head" at ladder step 12, sending 0.000356 ETH | `stream-editionBid-2-3` | bidder3 | 12,310,825 | 269,390 | 86,150 | [`0x6d7325f2…`](https://sepolia.etherscan.io/tx/0x6d7325f29d4cfcf50efdf1500ab83794241d20ba1e6e9c5034b118f007e297c4) |
| Bidder 4 bids for 1 copy of "Seed Head" at ladder step 34, sending 0.000511 ETH | `stream-editionBid-2-4` | bidder4 | 12,310,826 | 269,420 | 86,180 | [`0x14fca442…`](https://sepolia.etherscan.io/tx/0x14fca442584f372c64b8f8bfaa4ad20bd8f1be976f7319c04e00a3b932109c17) |
| Bidder 2 bids for 2 copies of "Primer" at ladder step 16, sending 0.00043 ETH | `stream-editionBid-5-1` | bidder2 | 12,310,827 | 269,367 | 86,127 | [`0x4b5b2d38…`](https://sepolia.etherscan.io/tx/0x4b5b2d38d6d9c7114255c6f61425f234b3f37238973780c7241c5a658f3dd6a4) |
| Bidder 3 bids for 1 copy of "Primer" at ladder step 24, sending 0.000316 ETH | `stream-editionBid-5-2` | bidder3 | 12,310,828 | 269,420 | 86,180 | [`0xf888952c…`](https://sepolia.etherscan.io/tx/0xf888952ce3ca9c7423597a1a2e27a44b539a47ae827414f851b353aec7954f36) |
| Bidder 4 bids for 2 copies of "Primer" at ladder step 8, sending 0.000294 ETH | `stream-editionBid-5-3` | bidder4 | 12,310,829 | 269,390 | 86,150 | [`0x68b25577…`](https://sepolia.etherscan.io/tx/0x68b2557749f83c7606043e7d358b8cd0562431e468573f41780de13a0c5efc9e) |
| Bidder 2 bids for 2 copies of "Small Constellations" at ladder step 14, sending 0.000392 ETH | `independent-editionBid-2-1` | bidder2 | 12,310,830 | 313,221 | 128,381 | [`0x56f29fa4…`](https://sepolia.etherscan.io/tx/0x56f29fa416f3f231ea4d081f0bb6c60ac3fd1e112cac9cf493a1bcc74cd8d46f) |
| Bidder 1 bids for 1 copy of "Small Constellations" at ladder step 22, sending 0.000287 ETH | `independent-editionBid-2-2` | bidder1 | 12,310,831 | 313,274 | 128,434 | [`0x72684bf0…`](https://sepolia.etherscan.io/tx/0x72684bf0fdc90e862bb778b4c5cb512b9fc3759cafd8b74486ba73d9992d98d6) |
| Bidder 3 bids for 1 copy of "Small Constellations" at ladder step 6, sending 0.000133 ETH | `independent-editionBid-2-3` | bidder3 | 12,310,832 | 313,244 | 128,404 | [`0x91fb3bcd…`](https://sepolia.etherscan.io/tx/0x91fb3bcd26c96b6d7cf37c53e72dcbbcdc9f9fe5eb19b444165b08cd6d26fc94) |
| Bidder 2 bids for 1 copy of "Nine Rooms" at ladder step 18, sending 0.000237 ETH | `independent-editionBid-4-1` | bidder2 | 12,310,833 | 313,221 | 128,381 | [`0xbe2c4f3b…`](https://sepolia.etherscan.io/tx/0xbe2c4f3b3ba43301e21be81607752c13ba9a52c4ce4eba3cb312f9a857101f84) |
| Bidder 4 bids for 1 copy of "Nine Rooms" at ladder step 10, sending 0.000162 ETH | `independent-editionBid-4-2` | bidder4 | 12,310,834 | 313,244 | 128,404 | [`0x6a09ed1d…`](https://sepolia.etherscan.io/tx/0x6a09ed1dec966ec7c2e6af74a612e820682fc1b0753ee1d1bbb8c1940153968d) |
| Bidder 3 bids for 2 copies of "Nine Rooms" at ladder step 12, sending 0.000356 ETH | `independent-editionBid-4-3` | bidder3 | 12,310,835 | 215,333 | 111,313 | [`0x063c1bcc…`](https://sepolia.etherscan.io/tx/0x063c1bcceeeabae3edd4cbc6d6a2684fe80765b2d5ff9a1b9a79b6f4dc0bafcd) |

Bidder 4's bid on "Harbor Lights" refunded bidder 1's 0.05 ETH as a credit in `EnglishAuction`,
which bidder 1 claimed and bid again on "Guilloche No. 2". At block 12,310,844 the three sales
with a bid read a minimum next bid of 0.055125 ETH for "Harbor Lights" and 0.0525 ETH for
"Murmuration" and "Guilloche No. 2". The other eleven read 0.05 ETH. All fourteen were active,
and `EnglishAuction` held every token.

An edition bid names a step of the sale's price ladder and a number of copies, and sends the
step's price for each copy. The four edition sales took thirteen bids.

## Gas

The 125 transactions used 226,830,952 gas on Sepolia: 98 from the keeper key, 9 from the artist
key and 18 from the four bidder keys.

Replayed at Prague prices the same 125 transactions use 42,481,677 gas, so Sepolia's pricing
made them cost 5.3 times as much.

## What r12 does not show

- **No sale has ended.** The fourteen 1/1 sales end between 19:00:36 and
  19:11:24 UTC on 11 December 2026, or later if a late bid extends one.
  Each edition sale closes 15 minutes after its 1/1 sale ends. As the sales stand, the four
  close between 19:15:48 and 19:26:24 UTC.
- **No settlement and no payout.** The operator runs the reference keeper
  ([keeper/README.md](../../keeper/README.md)) against r12 every five minutes. It settles a
  sale once that sale has ended. No copy of an edition is minted, no payee has released a
  share and no vault has forwarded anything. The one claim so far is bidder 1's refunded bid.
- **No unsold outcome.** A 6529 Stream work that ends with no bid goes to `MuseumVault`. An
  Independent Stream work that ends with no bid stays in `EnglishAuction`. Neither has happened
  on r12 yet.
- **No restart, dispute, pause or cancellation.**
- **No VRF request.** None of the fourteen works asks for a seed.
- **No finalized record and no module change.** The gate's two grants are the only governance
  changes.
