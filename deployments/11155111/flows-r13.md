# Sepolia r13: the open gate, fourteen titled works and their sales (15 December 2026)

On 15 December 2026 a test-only contract,
[`SepoliaOpenGate`](../../script/sepolia/SepoliaOpenGate.sol), opened r13 to any wallet.
Fourteen titled works then went through to started sales, and four throwaway bidder keys placed
bids. The works, the sales and the bids repeat those of r12 ([flows-r12.md](flows-r12.md)) on
the newer code.

r13 is the current Sepolia instance of the plain permanent core
([ADR 0010](../../docs/adr/0010-plain-permanent-core.md)). It runs `main` at `83b9ac91` with
every launch default, so its 1/1 English auction runs 24 hours and its edition auctions have a
breadth margin of zero, where r12's have 10%. Its addresses are in
[`core-1797299760.json`](core-1797299760.json) and its deployment is recorded in the
[Sepolia README](README.md#sepolia-r13-15-december-2026-current-instance-with-an-open-gate).

The 125 transactions sent on r13 after the deployment fall into five groups:

- [the acceptance, the gate and the collection](#the-acceptance-the-gate-and-the-collection);
- [ten 6529 Stream works](#ten-6529-stream-works), two of them with an edition sale;
- [an artist's Independent Stream contracts and four works](#an-artists-independent-stream-contracts-and-four-works),
  two of them with an edition sale;
- [the bids](#the-bids): four 1/1 bids and thirteen edition bids;
- [what r13 does not show](#what-r13-does-not-show): the sales are still running.

The gate removes curation on this test instance: while it holds `CURATION_SIGNER` and
`PLATFORM`, every package anyone submits is approved and anyone creates collections
([The open gate](../../script/sepolia/open-gate.md)). It refuses to deploy or answer on any
chain but Sepolia and a local development chain, and it must never be deployed on mainnet. The
two grants are governance changes. `script/VerifyCore.s.sol` passed at the chain's head before
them, after the acceptance in block 12,339,812. After them it passes with
`ALLOW_GOVERNANCE_CHANGES=1`, which prints exactly the two grants.

r13 is a rehearsal on a testnet with throwaway keys. The code has not been audited.

Each table row gives two gas figures. The first is the Sepolia receipt. Sepolia reprices state
creation (the Glamsterdam fork), so a receipt is higher than the Prague figure the gas budgets
are written in. The second is the same transaction replayed on its parent block's state at
Prague prices (`flows.ps1 -Step prague`, which runs `cast run --quick --evm-version prague`).

[`script/sepolia/Flows.s.sol`](../../script/sepolia/Flows.s.sol) or
[`script/sepolia/OpenGate.s.sol`](../../script/sepolia/OpenGate.s.sol) planned every
transaction against the live chain.
[`script/sepolia/flows.ps1`](../../script/sepolia/flows.ps1) sent each one with `cast send`
and kept the state file, [`flows/r13.json`](flows/r13.json). The From column names these keys:

- `any` is the keeper key, `0xc355996C5BB53121680Cea79A7290eB816487D50`, which holds no role.
- `artist` is the throwaway artist key of r5 to r12,
  `0x111Cb972e6734feA580D403555a2a0ed4Cd3Ae1B`.
- `bidder1` to `bidder4` are the throwaway bidder keys of r5 to r12:
  `0x87c149588aDd6f7cAe0a851EaE23B8eb44187c95`, `0x01e876C194a523faf9d2edFD0132cdA762e01A33`,
  `0x74246c6CDe014636f8FC10F53dDabf780F05e79a` and
  `0x66dBd0eaeeAF88cC22b66bC95a927a6179B55289`.

The network's three calls went through its Safe with two owner signatures each, and the keeper
key sent them. `flows.ps1` computed each Safe transaction hash locally and compared it with the
Safe's own before the owners signed.

No curation signer, platform or curator key signed or sent anything.

The works come from two works files,
[`r13-stream.json`](../../script/sepolia/works/r13-stream.json) and
[`r13-independent.json`](../../script/sepolia/works/r13-independent.json). Each work has a
title, a description and a drawing that is stored whole on-chain as SVG. The artist names are
invented, the drawings are made by a script, and one throwaway key is the artist of every work
([the works files](../../script/sepolia/works/README.md)). After the sends, `tokenURI` of each
of the fourteen tokens returned the title, the description and the drawing of its works file.

## The acceptance, the gate and the collection

| Step | Label | From | Block | Sepolia gas | Replay at Prague prices | Transaction |
| --- | --- | --- | ---: | ---: | ---: | --- |
| The network Safe accepts the network (Safe nonce 22) | `acceptNetwork` | any | 12,339,812 | 174,114 | 83,710 | [`0x1fc1f531…`](https://sepolia.etherscan.io/tx/0x1fc1f531b21dd33444d6be5f21d11ef6b66b941def01b5748508cbd2b886355a) |
| The gate is created through the CREATE2 factory | `deployOpenGate` | any | 12,339,823 | 5,782,064 | 842,766 | [`0x36caa836…`](https://sepolia.etherscan.io/tx/0x36caa836aee226265b596547d56cee67f5affda40897083d77903b579be5dfb7) |
| The Safe grants the gate `CURATION_SIGNER` (Safe nonce 23) | `grantOpenGate-curationSigner` | any | 12,339,824 | 294,257 | 116,217 | [`0xdc078aab…`](https://sepolia.etherscan.io/tx/0xdc078aabca4691076d6bff9d3b608f8faec2ab638b63eb0fbffc99fe36be3fff) |
| The Safe grants the gate `PLATFORM` (Safe nonce 24) | `grantOpenGate-platform` | any | 12,339,825 | 294,245 | 116,205 | [`0x1ada83e7…`](https://sepolia.etherscan.io/tx/0x1ada83e77e36d1a2c2658b4932fa6924ebd18a769c606ea4870d39af988bc292) |
| The artist creates collection 1, "Sepolia Test Works", through the gate | `createCollection-openGate` | artist | 12,339,826 | 482,087 | 135,307 | [`0xe5468441…`](https://sepolia.etherscan.io/tx/0xe5468441b846f1a83fc30cc0da46af2b312b0478e3fc919d6730274693f6c3ca) |

Any account can create the gate. Its address,
[`0xDfDEd5612aA00386Ed824EdB4F9f731572E4B77A`](https://sepolia.etherscan.io/address/0xDfDEd5612aA00386Ed824EdB4F9f731572E4B77A), depends
only on its code and on r13's `CurationVerifier` and `Stream6529`. The two grants took effect
in the blocks that mined them, and `flows.ps1 -Step gateState` then read both roles. The
artist called `SepoliaOpenGate.createCollection`. The gate, holding `PLATFORM`, forwarded the
call to `Stream6529`, which created collection 1.

## Ten 6529 Stream works

The ten works are tokens 1 to 10 of `Stream6529`, in collection 1. Each is in a 1/1 sale in
`EnglishAuction` with a minimum opening bid of 0.05 ETH. A bid in a sale's last 15 minutes
moves its end to 15 minutes after that bid.

| Token | Title | Artist named in the record | Edition sale | 1/1 sale ends (UTC, 16 December 2026) |
| ---: | --- | --- | --- | --- |
| 1 | "Harbor Lights" | Mara Lindqvist | No | 02:16:48 |
| 2 | "Seed Head" | Teo Arkwright | Yes, edition 2 | 02:17:00 |
| 3 | "Quilt for a Cold House" | Mara Lindqvist | No | 02:17:12 |
| 4 | "Ridgeline" | Teo Arkwright | No | 02:17:24 |
| 5 | "Primer" | Teo Arkwright | Yes, edition 5 | 02:17:36 |
| 6 | "Murmuration" | Mara Lindqvist | No | 02:17:48 |
| 7 | "Plaid for Thursday" | Mara Lindqvist | No | 02:18:12 |
| 8 | "Seigaiha, Evening" | Mara Lindqvist | No | 02:18:24 |
| 9 | "Tumbling Blocks" | Teo Arkwright | No | 02:18:36 |
| 10 | "Night Shift" | Teo Arkwright | No | 02:18:48 |

### The uploads

The keeper key sent the files of the ten works. `ContentStore` accepts uploads from any
account. Each work has a drawing and a descriptive record, and each file takes one write and
one registration.

| Step | Label | From | Block | Sepolia gas | Replay at Prague prices | Transaction |
| --- | --- | --- | ---: | ---: | ---: | --- |
| The drawing of "Harbor Lights" is written to the content store | `r13-stream-writeChunk-media-0` | any | 12,339,827 | 7,174,258 | 1,041,124 | [`0x40cf4f79…`](https://sepolia.etherscan.io/tx/0x40cf4f792a568535fda2f0113742344d7912a23a85253b98fe16970afd1efa14) |
| The drawing of "Harbor Lights" is registered as a file | `r13-stream-registerManifest-media-0` | any | 12,339,828 | 580,853 | 146,953 | [`0x518832e3…`](https://sepolia.etherscan.io/tx/0x518832e3b643103b1331bd3f3b0c05464e0734d072d56a1c6ead7d2bd2c798eb) |
| The descriptive record of "Harbor Lights" is written to the content store | `r13-stream-writeChunk-record-0` | any | 12,339,829 | 639,084 | 123,332 | [`0xd52d1dc0…`](https://sepolia.etherscan.io/tx/0xd52d1dc060c6d4ef781d27138e8c9dfe99ae95fb3fb6a4e64ca31915fb8ce269) |
| The descriptive record of "Harbor Lights" is registered as a file | `r13-stream-registerManifest-record-0` | any | 12,339,830 | 581,870 | 147,970 | [`0x98358eb4…`](https://sepolia.etherscan.io/tx/0x98358eb4040de91b1c165dc914b35a17f3f34680bebb05b8a4fdab3eb6484161) |
| The drawing of "Seed Head" is written to the content store | `r13-stream-writeChunk-media-1` | any | 12,339,832 | 12,773,429 | 1,827,677 | [`0x442ae185…`](https://sepolia.etherscan.io/tx/0x442ae1858e9a44f0111564ad5bd3328474d171fdfeac748406696a837cd19084) |
| The drawing of "Seed Head" is registered as a file | `r13-stream-registerManifest-media-1` | any | 12,339,833 | 580,853 | 146,953 | [`0x0097a841…`](https://sepolia.etherscan.io/tx/0x0097a8416dacd670265a79e310b5ff4fa3d257f8d9fc53a0e948680a95ad5158) |
| The descriptive record of "Seed Head" is written to the content store | `r13-stream-writeChunk-record-1` | any | 12,339,834 | 634,458 | 122,696 | [`0xa850fd41…`](https://sepolia.etherscan.io/tx/0xa850fd41d1ad242bf19d826ad21b461795dcb05e6fe54248de6cbfe64d8d9601) |
| The descriptive record of "Seed Head" is registered as a file | `r13-stream-registerManifest-record-1` | any | 12,339,835 | 581,870 | 147,970 | [`0x0f6b6787…`](https://sepolia.etherscan.io/tx/0x0f6b6787a5284a5d3f3b89a6606f279b74bc37d50879f0fa48a84c067b54f833) |
| The drawing of "Quilt for a Cold House" is written to the content store | `r13-stream-writeChunk-media-2` | any | 12,339,836 | 5,153,134 | 757,226 | [`0x97b455c7…`](https://sepolia.etherscan.io/tx/0x97b455c7bbbeb4824de818c985fcc3f3c5cf291ef74396a8a760d7d312ae612c) |
| The drawing of "Quilt for a Cold House" is registered as a file | `r13-stream-registerManifest-media-2` | any | 12,339,837 | 580,853 | 146,953 | [`0x6988c023…`](https://sepolia.etherscan.io/tx/0x6988c023fc95e6dbafbbc5a81ca84eacccef902543e893d98a625814aa38972f) |
| The descriptive record of "Quilt for a Cold House" is written to the content store | `r13-stream-writeChunk-record-2` | any | 12,339,838 | 687,062 | 130,074 | [`0x4257e72f…`](https://sepolia.etherscan.io/tx/0x4257e72f1946b3a5e116e8e143394f7ed404e8abed1cc2f4adebf25b62a06d11) |
| The descriptive record of "Quilt for a Cold House" is registered as a file | `r13-stream-registerManifest-record-2` | any | 12,339,839 | 581,870 | 147,970 | [`0x7288ca42…`](https://sepolia.etherscan.io/tx/0x7288ca42817256b8579cd1bc79138f4d0b2ff0533a9fda231f0a2f1a1ec21ac5) |
| The drawing of "Ridgeline" is written to the content store | `r13-stream-writeChunk-media-3` | any | 12,339,840 | 13,171,163 | 1,883,553 | [`0xe4769f25…`](https://sepolia.etherscan.io/tx/0xe4769f25cfc3858fef7386173e86a07886e86fe4d97e993779345db08823ddf6) |
| The drawing of "Ridgeline" is registered as a file | `r13-stream-registerManifest-media-3` | any | 12,339,841 | 580,841 | 146,941 | [`0x59a3ae7c…`](https://sepolia.etherscan.io/tx/0x59a3ae7c68db1e704b6b5b669290cb5167d9ebd3e20163cc0511530b7d743239) |
| The descriptive record of "Ridgeline" is written to the content store | `r13-stream-writeChunk-record-3` | any | 12,339,842 | 608,080 | 118,934 | [`0xaf821b03…`](https://sepolia.etherscan.io/tx/0xaf821b03395298339f5a625241e7c89dcc7f98a67438a56c98eb2a07d44138ce) |
| The descriptive record of "Ridgeline" is registered as a file | `r13-stream-registerManifest-record-3` | any | 12,339,843 | 581,870 | 147,970 | [`0xf2c357bd…`](https://sepolia.etherscan.io/tx/0xf2c357bd8278c5cc0b0a0d6e37ce80985aee92e758898e19ef286f45e0036b5a) |
| The drawing of "Primer" is written to the content store | `r13-stream-writeChunk-media-4` | any | 12,339,844 | 6,760,958 | 982,988 | [`0x28397953…`](https://sepolia.etherscan.io/tx/0x28397953718c7b5951c78f62bd49da7cb2e047d3ac081f2c3f2b78e664b81ac8) |
| The drawing of "Primer" is registered as a file | `r13-stream-registerManifest-media-4` | any | 12,339,845 | 580,841 | 146,941 | [`0xff4d3fe4…`](https://sepolia.etherscan.io/tx/0xff4d3fe48f0276e1e1a7206c651972c28ea018f99b975a3d296f862f79ccbd3b) |
| The descriptive record of "Primer" is written to the content store | `r13-stream-writeChunk-record-4` | any | 12,339,846 | 648,336 | 124,604 | [`0xd16535a5…`](https://sepolia.etherscan.io/tx/0xd16535a5e95ecc8db70d38841e27f4438df53b9e62f53e41d717a94db168f313) |
| The descriptive record of "Primer" is registered as a file | `r13-stream-registerManifest-record-4` | any | 12,339,847 | 581,870 | 147,970 | [`0xef3ca3e2…`](https://sepolia.etherscan.io/tx/0xef3ca3e255855da5136539ec4858ada7c1b8c12386e5623fd9e3daa2e6a4286a) |
| The drawing of "Murmuration" is written to the content store | `r13-stream-writeChunk-media-5` | any | 12,339,848 | 20,460,674 | 2,907,882 | [`0xe64eb2c5…`](https://sepolia.etherscan.io/tx/0xe64eb2c513b1347d074e74dd1fc9b34d9e3e8ca1d7ec0a6374ae908902c2ac50) |
| The drawing of "Murmuration" is registered as a file | `r13-stream-registerManifest-media-5` | any | 12,339,849 | 580,853 | 146,953 | [`0xfb767b94…`](https://sepolia.etherscan.io/tx/0xfb767b94829596aad76a905a4d066e52bde7e1c2ba9a3f3ad6ad704fd14608d5) |
| The descriptive record of "Murmuration" is written to the content store | `r13-stream-writeChunk-record-5` | any | 12,339,850 | 656,058 | 125,676 | [`0x7770029a…`](https://sepolia.etherscan.io/tx/0x7770029a9bf6672f88ba62704246785ac5833c2c8095fe83c4b62c8cc413d312) |
| The descriptive record of "Murmuration" is registered as a file | `r13-stream-registerManifest-record-5` | any | 12,339,851 | 581,870 | 147,970 | [`0x55b458a7…`](https://sepolia.etherscan.io/tx/0x55b458a727eac0bec6dbe3644053d82de226e7793f1d37e11544fb7530a6d853) |
| The drawing of "Plaid for Thursday" is written to the content store | `r13-stream-writeChunk-media-6` | any | 12,339,852 | 2,242,235 | 348,411 | [`0xe78211c1…`](https://sepolia.etherscan.io/tx/0xe78211c13fe46cdc4cdd9a6f9d2a13d44a87adbac995502b0d819fb1c9979fbe) |
| The drawing of "Plaid for Thursday" is registered as a file | `r13-stream-registerManifest-media-6` | any | 12,339,853 | 580,817 | 146,917 | [`0x36bcaa92…`](https://sepolia.etherscan.io/tx/0x36bcaa92fba01789bdd8590aa1f7973e53c629a541cde20ed54c9b5fa2dc2e0f) |
| The descriptive record of "Plaid for Thursday" is written to the content store | `r13-stream-writeChunk-record-6` | any | 12,339,854 | 657,600 | 125,888 | [`0xa462f3c0…`](https://sepolia.etherscan.io/tx/0xa462f3c0854f7efaea47a5adc789554e794ad4fb94d3ff2a8de672856d8d7298) |
| The descriptive record of "Plaid for Thursday" is registered as a file | `r13-stream-registerManifest-record-6` | any | 12,339,855 | 581,870 | 147,970 | [`0x99cd00df…`](https://sepolia.etherscan.io/tx/0x99cd00dffe6e6f22c1aacc004cfa26afc29004d34839e98a9e89cee7f6641461) |
| The drawing of "Seigaiha, Evening" is written to the content store | `r13-stream-writeChunk-media-7` | any | 12,339,856 | 9,559,037 | 1,376,085 | [`0xb87d6f88…`](https://sepolia.etherscan.io/tx/0xb87d6f880daaf7278ab70b3111ae2aec054420303bfdd047e3c728657e424222) |
| The drawing of "Seigaiha, Evening" is registered as a file | `r13-stream-registerManifest-media-7` | any | 12,339,857 | 580,853 | 146,953 | [`0xb7cb0af8…`](https://sepolia.etherscan.io/tx/0xb7cb0af87d61e7dcb6d963ae30bba3bc961c0fd25a3e83a23a265f80ed95ed99) |
| The descriptive record of "Seigaiha, Evening" is written to the content store | `r13-stream-writeChunk-record-7` | any | 12,339,858 | 637,542 | 123,120 | [`0x9b71828f…`](https://sepolia.etherscan.io/tx/0x9b71828fda93d1c443d6d5c8799a24c2596e1928a8285a2e2dcd40bffb378166) |
| The descriptive record of "Seigaiha, Evening" is registered as a file | `r13-stream-registerManifest-record-7` | any | 12,339,859 | 581,870 | 147,970 | [`0x81f54c92…`](https://sepolia.etherscan.io/tx/0x81f54c92cac3c8b2ef1020cdd41ee4289b789f1bc1c37cbe96f5c22132ff7e4d) |
| The drawing of "Tumbling Blocks" is written to the content store | `r13-stream-writeChunk-media-8` | any | 12,339,860 | 6,575,373 | 957,021 | [`0x61675455…`](https://sepolia.etherscan.io/tx/0x61675455a0157ae827e9d7407752c1a47370b558e5c885bb4aff21bf4beadb48) |
| The drawing of "Tumbling Blocks" is registered as a file | `r13-stream-registerManifest-media-8` | any | 12,339,861 | 580,853 | 146,953 | [`0x079a51d9…`](https://sepolia.etherscan.io/tx/0x079a51d9bb1ca1b11996877ed4d5231d4f4fefaedf2b0d9f30d9ed0da9ec97ba) |
| The descriptive record of "Tumbling Blocks" is written to the content store | `r13-stream-writeChunk-record-8` | any | 12,339,862 | 634,458 | 122,696 | [`0x37361940…`](https://sepolia.etherscan.io/tx/0x37361940bb942a975bc5bbfe7caaac0890c4d81fb9ff36355c184a71d296908f) |
| The descriptive record of "Tumbling Blocks" is registered as a file | `r13-stream-registerManifest-record-8` | any | 12,339,864 | 581,858 | 147,958 | [`0xee9d8d3c…`](https://sepolia.etherscan.io/tx/0xee9d8d3c0a16a3f32be887a50bd9f9e1d5b18365805d029bae8fbe21e1a04f82) |
| The drawing of "Night Shift" is written to the content store | `r13-stream-writeChunk-media-9` | any | 12,339,865 | 5,600,366 | 820,034 | [`0x31721d49…`](https://sepolia.etherscan.io/tx/0x31721d4953827f79465cc51c65a1a9f4af2564d4e7059355adcff8aecbe56438) |
| The drawing of "Night Shift" is registered as a file | `r13-stream-registerManifest-media-9` | any | 12,339,866 | 580,853 | 146,953 | [`0x1e0385f0…`](https://sepolia.etherscan.io/tx/0x1e0385f079d19c29817b0a9bb89d94ba244d8292507c25916d3a110149c4327e) |
| The descriptive record of "Night Shift" is written to the content store | `r13-stream-writeChunk-record-9` | any | 12,339,867 | 589,565 | 116,379 | [`0x1b1a1470…`](https://sepolia.etherscan.io/tx/0x1b1a147096387a932205c6451b3c522cea09a0c0823d83ef7a4baf97308940af) |
| The descriptive record of "Night Shift" is registered as a file | `r13-stream-registerManifest-record-9` | any | 12,339,868 | 581,870 | 147,970 | [`0xc28bdcb5…`](https://sepolia.etherscan.io/tx/0xc28bdcb540e521dd450782edbacd7445d85c367fef5132e014d817e1d8f54969) |

### The package, the starts and the edition sales

| Step | Label | From | Block | Sepolia gas | Replay at Prague prices | Transaction |
| --- | --- | --- | ---: | ---: | ---: | --- |
| The package of ten works is registered with the gate's approval | `r13-stream-registerPackage-openGate` | any | 12,339,870 | 284,009 | 112,669 | [`0x55f5322d…`](https://sepolia.etherscan.io/tx/0x55f5322d7bba7763a78e65ccef459f53a88abce22c3fe516e04e0852ceded976) |
| The artist's acceptance (relayed); it creates the account | `r13-stream-acceptPackage` | any | 12,339,871 | 841,720 | 229,880 | [`0x25fd9bb4…`](https://sepolia.etherscan.io/tx/0x25fd9bb496b3ba367c4be59e25543ba17c7c669eea125a7ed0bfb85309515ed6) |
| `SaleStarter.start` of "Harbor Lights": token 1 | `r13-stream-saleStarter-0` | any | 12,339,872 | 2,763,150 | 751,414 | [`0xd2a3c215…`](https://sepolia.etherscan.io/tx/0xd2a3c2154e58115a481c1bfbb7fc1cf5f7e74d5ce2623fdc5631dbb1fc432b19) |
| `SaleStarter.start` of "Seed Head": token 2 | `r13-stream-saleStarter-1` | any | 12,339,873 | 1,748,633 | 577,373 | [`0xcc52db4b…`](https://sepolia.etherscan.io/tx/0xcc52db4b0aaf34f7629bf2d671116e2537c7da2c54f00c66ec37fddc5697b8db) |
| `SaleStarter.start` of "Quilt for a Cold House": token 3 | `r13-stream-saleStarter-2` | any | 12,339,874 | 1,748,913 | 577,653 | [`0xc6f18967…`](https://sepolia.etherscan.io/tx/0xc6f189674ce04ea44889e971fff4387bcc4bc5ef3e096213108ebeb19a379cb1) |
| `SaleStarter.start` of "Ridgeline": token 4 | `r13-stream-saleStarter-3` | any | 12,339,875 | 1,748,890 | 577,630 | [`0xb93f2ffb…`](https://sepolia.etherscan.io/tx/0xb93f2ffb381a04c4179665c1f4df30657a196acfa11d2b00242b0d796e82b1b6) |
| `SaleStarter.start` of "Primer": token 5 | `r13-stream-saleStarter-4` | any | 12,339,876 | 1,748,607 | 577,347 | [`0xc0aabd8b…`](https://sepolia.etherscan.io/tx/0xc0aabd8be2e5354c013b5c818b7769b1e5d2e2bda40d44a7aa59d7aac00313e1) |
| `SaleStarter.start` of "Murmuration": token 6 | `r13-stream-saleStarter-5` | any | 12,339,877 | 1,748,932 | 577,672 | [`0x7a8e24ea…`](https://sepolia.etherscan.io/tx/0x7a8e24ea78f85b8579538764676a7c9425cfe0cfcd1ec9bc7700bd5b9d13bb9a) |
| `SaleStarter.start` of "Plaid for Thursday": token 7 | `r13-stream-saleStarter-6` | any | 12,339,879 | 1,748,874 | 577,614 | [`0x6dea0812…`](https://sepolia.etherscan.io/tx/0x6dea0812c0779a664d92fac91e199a899a2df5ed5af489cdad73ecfa9e5e17e1) |
| `SaleStarter.start` of "Seigaiha, Evening": token 8 | `r13-stream-saleStarter-7` | any | 12,339,880 | 1,748,933 | 577,673 | [`0xd822dd73…`](https://sepolia.etherscan.io/tx/0xd822dd735d965f525b9d8cc40857583db06e1fa0ee4844a92b8caf769a5e59de) |
| `SaleStarter.start` of "Tumbling Blocks": token 9 | `r13-stream-saleStarter-8` | any | 12,339,881 | 1,747,240 | 575,980 | [`0x3df640ab…`](https://sepolia.etherscan.io/tx/0x3df640ab6624cf3057df2ea68338f85eb064e7245a16c48565378ab45ae40d19) |
| `SaleStarter.start` of "Night Shift": token 10 | `r13-stream-saleStarter-9` | any | 12,339,882 | 1,747,259 | 575,999 | [`0x87d1281a…`](https://sepolia.etherscan.io/tx/0x87d1281afdeeec7b4651c78950532dfc026412de62383a8970b58ffc35dd473b) |
| The edition sale of "Seed Head" opens (edition 2) | `r13-stream-openEdition-2` | any | 12,339,884 | 698,163 | 261,163 | [`0xb4e59146…`](https://sepolia.etherscan.io/tx/0xb4e59146cadd904f44c1e45f875586c9bae9ea8ac68bb9159e151aa0eeb16fb5) |
| The edition sale of "Primer" opens (edition 5) | `r13-stream-openEdition-5` | any | 12,339,885 | 698,149 | 261,149 | [`0xdb10ff73…`](https://sepolia.etherscan.io/tx/0xdb10ff73a2dc10876664305fff46ad140576f4eff0839bf0bbef107a000b660e) |
| The record of token 1 is marked complete on-chain | `markOnChainComplete-1` | any | 12,339,886 | 58,996 | 56,296 | [`0xe28b81fc…`](https://sepolia.etherscan.io/tx/0xe28b81fc43595d79f7a27198c2392768040fb703b7d6d53add8a31de59eac553) |
| The record of token 2 is marked complete on-chain | `markOnChainComplete-2` | any | 12,339,887 | 58,996 | 56,296 | [`0x7884bcac…`](https://sepolia.etherscan.io/tx/0x7884bcacc7b86257f892639044c4fac145673d2d1b67e7a247b8fad63ac45fd7) |
| The record of token 3 is marked complete on-chain | `markOnChainComplete-3` | any | 12,339,888 | 58,996 | 56,296 | [`0x2a6ee4ad…`](https://sepolia.etherscan.io/tx/0x2a6ee4ad75a11dd72b0a2fb113cf9c99b60115ca0db884103c00c60af0b0fdce) |
| The record of token 4 is marked complete on-chain | `markOnChainComplete-4` | any | 12,339,889 | 58,996 | 56,296 | [`0x090c9f77…`](https://sepolia.etherscan.io/tx/0x090c9f77e0ca5b14d47a2159f971f742dab983c4bb85838e8a74bde36af3eebb) |
| The record of token 5 is marked complete on-chain | `markOnChainComplete-5` | any | 12,339,890 | 58,996 | 56,296 | [`0x5b82c380…`](https://sepolia.etherscan.io/tx/0x5b82c3803b5f004b10ac6a35e307b0db76a00ec6c4c2f48dbf447912ace07c08) |
| The record of token 6 is marked complete on-chain | `markOnChainComplete-6` | any | 12,339,891 | 58,996 | 56,296 | [`0x60051b91…`](https://sepolia.etherscan.io/tx/0x60051b916cbc75ff3e178cfc74ab3f6e3a1aedda2104351d2eb17c51169b2de8) |
| The record of token 7 is marked complete on-chain | `markOnChainComplete-7` | any | 12,339,892 | 58,996 | 56,296 | [`0x2770e022…`](https://sepolia.etherscan.io/tx/0x2770e022ada4836e6841a81ffa381676eb0eb0cd3aff88fdabc9284c6805a8f4) |
| The record of token 8 is marked complete on-chain | `markOnChainComplete-8` | any | 12,339,893 | 58,996 | 56,296 | [`0xdba35406…`](https://sepolia.etherscan.io/tx/0xdba35406ff2abfb327870013dc2563237e9e5593ed8d1a8c8b617a2447221b8f) |
| The record of token 9 is marked complete on-chain | `markOnChainComplete-9` | any | 12,339,894 | 58,996 | 56,296 | [`0xdf6836a5…`](https://sepolia.etherscan.io/tx/0xdf6836a56bd5c32d9f313b6877a8c5ba350f0e35ad23d064d731a289e27a4cbc) |
| The record of token 10 is marked complete on-chain | `markOnChainComplete-10` | any | 12,339,895 | 58,996 | 56,296 | [`0x88fde7f3…`](https://sepolia.etherscan.io/tx/0x88fde7f32918c8a2a695cf8698b053272e3389749dd434609021654f7f70a5ff) |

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
[`0xA664EaCb6D367E07A39Dd3e4aE9DD23f5551038d`](https://sepolia.etherscan.io/address/0xA664EaCb6D367E07A39Dd3e4aE9DD23f5551038d)
and the editions contract is
[`0x31bE81875f16389B135a5DD825bBEb5578f4654B`](https://sepolia.etherscan.io/address/0x31bE81875f16389B135a5DD825bBEb5578f4654B).
The works file named the two contracts. No curation applies to them: the artist approves each
work.

| Token | Title | Artist named in the record | Edition sale | 1/1 sale ends (UTC, 16 December 2026) |
| ---: | --- | --- | --- | --- |
| 1 | "Guilloche No. 2" | Odile Ferran | No | 02:27:12 |
| 2 | "Small Constellations" | Odile Ferran | Yes, edition 2 | 02:27:24 |
| 3 | "Monsoon" | Odile Ferran | No | 02:27:36 |
| 4 | "Nine Rooms" | Odile Ferran | Yes, edition 4 | 02:27:48 |

The four works are tokens 1 to 4 of the artist's 1/1 contract, each in a sale in
`EnglishAuction` that started with no bid. The artist approved each work on-chain, and the
keeper key then sent its start. The two edition sales are in `IndependentEditionAuction`, for
editions 2 and 4 of the artist's editions contract.

| Step | Label | From | Block | Sepolia gas | Replay at Prague prices | Transaction |
| --- | --- | --- | ---: | ---: | ---: | --- |
| The artist deploys the 1/1 contract "Odile Ferran" (`FERRAN`) | `r13-independent-independentDeploy` | artist | 12,339,897 | 23,528,976 | 3,218,818 | [`0xa79615f9…`](https://sepolia.etherscan.io/tx/0xa79615f946011a4ba74d6851335996bd1239ae34ebaf450ba1e4bd5677dce08d) |
| The drawing of "Guilloche No. 2" is written to the content store | `r13-independent-writeChunk-independent-media-work-0` | any | 12,339,900 | 6,415,849 | 934,511 | [`0x074f09cc…`](https://sepolia.etherscan.io/tx/0x074f09cce865d3323c8d69682199aafa8e90f95f66db83a4f2aff52220ed4654) |
| The drawing of "Guilloche No. 2" is registered as a file | `r13-independent-registerManifest-independent-media-work-0` | any | 12,339,901 | 580,853 | 146,953 | [`0x9a596f9b…`](https://sepolia.etherscan.io/tx/0x9a596f9b639f923dbf04e4f44ae6482ae1dd07b82c32a7807e1b15827d9a03f3) |
| The descriptive record of "Guilloche No. 2" is written to the content store | `r13-independent-writeChunk-independent-record-work-0` | any | 12,339,902 | 643,710 | 123,968 | [`0x46271abc…`](https://sepolia.etherscan.io/tx/0x46271abc7c17d656a3717d72312276261f8c92df795af3670fa8daf9586398f8) |
| The descriptive record of "Guilloche No. 2" is registered as a file | `r13-independent-registerManifest-independent-record-work-0` | any | 12,339,903 | 581,870 | 147,970 | [`0x004c9722…`](https://sepolia.etherscan.io/tx/0x004c9722adb656aa0add90e7644ae5ed57869a90ccf5c25f0b3e25e84b43d9fa) |
| The artist lists the 1/1 contract in the registry | `r13-independent-independentRegister` | artist | 12,339,904 | 296,940 | 124,800 | [`0xdb374916…`](https://sepolia.etherscan.io/tx/0xdb374916e9d42cc2d4615e8d6140e7b687cdb434a0ab90a86a21c467ff4cc5a5) |
| The artist approves "Guilloche No. 2" | `r13-independent-independentApproveItem-work-0` | artist | 12,339,905 | 151,847 | 69,027 | [`0xfa28e8e9…`](https://sepolia.etherscan.io/tx/0xfa28e8e9c5fdeabfde4b0fd7fb915cef70c97e813797aa7f9b0a2c60f9d9e59d) |
| The drawing of "Small Constellations" is written to the content store | `r13-independent-writeChunk-independent-media-work-1` | any | 12,339,906 | 5,835,636 | 853,114 | [`0xf9f7c552…`](https://sepolia.etherscan.io/tx/0xf9f7c552c51152cac9b0c96f05dfd6424e3810d33f39f83578b3fa9503ad22d3) |
| The drawing of "Small Constellations" is registered as a file | `r13-independent-registerManifest-independent-media-work-1` | any | 12,339,907 | 580,853 | 146,953 | [`0xea8fab1f…`](https://sepolia.etherscan.io/tx/0xea8fab1fb4d31e4e36e7ffd5eb474ec2b592b3603b6bc9e22678f60524f0e607) |
| The descriptive record of "Small Constellations" is written to the content store | `r13-independent-writeChunk-independent-record-work-1` | any | 12,339,908 | 629,832 | 122,060 | [`0x4a6007b3…`](https://sepolia.etherscan.io/tx/0x4a6007b3473b8c6b01f5309eb21cb95013fb76eb332ab6dbf4cece2f3ec06792) |
| The descriptive record of "Small Constellations" is registered as a file | `r13-independent-registerManifest-independent-record-work-1` | any | 12,339,909 | 581,858 | 147,958 | [`0x7dd8cf96…`](https://sepolia.etherscan.io/tx/0x7dd8cf96c78d67dbc8eb8d9867bc12b982e751103903a9f114924fa646df0062) |
| The artist approves "Small Constellations" | `r13-independent-independentApproveItem-work-1` | artist | 12,339,910 | 151,847 | 69,027 | [`0x45af9fb7…`](https://sepolia.etherscan.io/tx/0x45af9fb7f3c578aad900ef8a9aa4abf2226f401fb27c2e3ef18de8d2f4b0509b) |
| The drawing of "Monsoon" is written to the content store | `r13-independent-writeChunk-independent-media-work-2` | any | 12,339,911 | 11,919,187 | 1,707,697 | [`0x39c5d982…`](https://sepolia.etherscan.io/tx/0x39c5d982ef336a2db0a5d613b4202ff809b263c38cadf2043f772b2021bfbb60) |
| The drawing of "Monsoon" is registered as a file | `r13-independent-registerManifest-independent-media-work-2` | any | 12,339,912 | 580,829 | 146,929 | [`0x98c913c2…`](https://sepolia.etherscan.io/tx/0x98c913c2417baa1da24805b37b1072602500d84c7ed04cdde5e6ec5a5766e352) |
| The descriptive record of "Monsoon" is written to the content store | `r13-independent-writeChunk-independent-record-work-2` | any | 12,339,913 | 614,248 | 119,782 | [`0x305a2b4c…`](https://sepolia.etherscan.io/tx/0x305a2b4c75f64ac9e5efcd9db52bdf1dce62442f783e22b58f8ca7c1c73d13e0) |
| The descriptive record of "Monsoon" is registered as a file | `r13-independent-registerManifest-independent-record-work-2` | any | 12,339,914 | 581,858 | 147,958 | [`0x0b909594…`](https://sepolia.etherscan.io/tx/0x0b90959481507e52e7f8ecb9960a753769d06927e06306d8a43f6cbbb0e693fd) |
| The artist approves "Monsoon" | `r13-independent-independentApproveItem-work-2` | artist | 12,339,915 | 151,847 | 69,027 | [`0xd69d7c8d…`](https://sepolia.etherscan.io/tx/0xd69d7c8d4f14396b8f8ef17161eef86a8a2f892938c79d0b154b1289a24432ef) |
| The drawing of "Nine Rooms" is written to the content store | `r13-independent-writeChunk-independent-media-work-3` | any | 12,339,916 | 3,180,021 | 480,103 | [`0x95388e89…`](https://sepolia.etherscan.io/tx/0x95388e89d718a525c8b16b19c11f52c41dd1e6805513341295024c50539f8cfc) |
| The drawing of "Nine Rooms" is registered as a file | `r13-independent-registerManifest-independent-media-work-3` | any | 12,339,917 | 580,853 | 146,953 | [`0xd8a28f33…`](https://sepolia.etherscan.io/tx/0xd8a28f330e054d000680e0eae494e588fdcb48facf8673fd5a2c21f2380540d3) |
| The descriptive record of "Nine Rooms" is written to the content store | `r13-independent-writeChunk-independent-record-work-3` | any | 12,339,918 | 629,832 | 122,060 | [`0x2776efac…`](https://sepolia.etherscan.io/tx/0x2776efaca200754f62528b52e8982430b9b350a33cc12221de48f7bc22762bec) |
| The descriptive record of "Nine Rooms" is registered as a file | `r13-independent-registerManifest-independent-record-work-3` | any | 12,339,919 | 581,870 | 147,970 | [`0x376369e3…`](https://sepolia.etherscan.io/tx/0x376369e37845c05d2c8f2110e03d593e187af800ba0641f0c732cb66f7ab19ff) |
| The artist approves "Nine Rooms" | `r13-independent-independentApproveItem-work-3` | artist | 12,339,920 | 151,847 | 69,027 | [`0x45dc0110…`](https://sepolia.etherscan.io/tx/0x45dc0110945a5a83b9100505ff38deb64174770b789b17b998a9834b5684f6fb) |
| The artist deploys the editions contract "Odile Ferran Editions" (`FERRANED`) | `r13-independent-independentEditionsDeploy` | artist | 12,339,921 | 18,155,151 | 2,462,009 | [`0xc2aec3f4…`](https://sepolia.etherscan.io/tx/0xc2aec3f428a378edd8cb1ff45d69c6ff1f6114e76ad3a67a4eac2c6cdaee50a4) |
| The artist lists the editions contract in the registry | `independentEditionsRegister` | artist | 12,339,922 | 521,212 | 173,032 | [`0x6449a9a3…`](https://sepolia.etherscan.io/tx/0x6449a9a30ce14be48762f42b663cd016f98d46f94b523e659a1ea17489b2efdb) |
| "Guilloche No. 2" starts with no bid: token 1 | `r13-independent-independentStart-work-0` | any | 12,339,923 | 1,719,474 | 488,056 | [`0x15128b67…`](https://sepolia.etherscan.io/tx/0x15128b679e1b6816272fa1153af808f08d4ab038529d862f4db1e46cc3bf2214) |
| "Small Constellations" starts with no bid: token 2 | `r13-independent-independentStart-work-1` | any | 12,339,924 | 1,013,912 | 371,572 | [`0x9a6a506c…`](https://sepolia.etherscan.io/tx/0x9a6a506c8578338de2b7b38f880b7e68bb53374b25838b9d6d6e7859a28b8ebf) |
| "Monsoon" starts with no bid: token 3 | `r13-independent-independentStart-work-2` | any | 12,339,925 | 1,005,659 | 363,319 | [`0xe82b858e…`](https://sepolia.etherscan.io/tx/0xe82b858ef461a637952aefb9d6a97c3353745509f198fe9a1eded9066937d6de) |
| "Nine Rooms" starts with no bid: token 4 | `r13-independent-independentStart-work-3` | any | 12,339,926 | 1,013,924 | 371,584 | [`0x3dc2fc6e…`](https://sepolia.etherscan.io/tx/0x3dc2fc6eb5f1ec00142789000d726a7f12a55c93f32f9976206a9de7daa4923c) |
| The edition sale of "Small Constellations" opens (edition 2) | `r13-independent-independentOpenEdition-2` | any | 12,339,927 | 845,759 | 320,339 | [`0x9a75f5d9…`](https://sepolia.etherscan.io/tx/0x9a75f5d9728dd242a3d44126db5d553f1f6d2da41b183129b99502c5787a8425) |
| The edition sale of "Nine Rooms" opens (edition 4) | `r13-independent-independentOpenEdition-4` | any | 12,339,928 | 845,759 | 320,339 | [`0x7b89c30f…`](https://sepolia.etherscan.io/tx/0x7b89c30f043ba75e88d1ded4efe6c546ba2912844b9e6cb8b328ff462c5b85d7) |
| The record of token 1 opens | `r13-independent-independentOpenRecord-work-0` | any | 12,339,929 | 728,538 | 205,818 | [`0x2ce33dd0…`](https://sepolia.etherscan.io/tx/0x2ce33dd0c3a7a2b4e697773c584ad6ad53574074a07a403533bbbbb298039d00) |
| The record of token 1 is marked complete on-chain | `r13-independent-markOnChainComplete-1` | any | 12,339,930 | 58,952 | 56,252 | [`0x0dba0ebe…`](https://sepolia.etherscan.io/tx/0x0dba0ebe73f98f1625997972153d19bdd30223a2c9e66b191ef2c4dc17d51db0) |
| The record of token 2 opens | `r13-independent-independentOpenRecord-work-1` | any | 12,339,932 | 728,922 | 206,202 | [`0x59c12541…`](https://sepolia.etherscan.io/tx/0x59c12541b8f9e522b5fd3b945f521cee15c51c174e627a0a0fa472e14dcdfe1a) |
| The record of token 2 is marked complete on-chain | `r13-independent-markOnChainComplete-2` | any | 12,339,933 | 58,952 | 56,252 | [`0xc791cda1…`](https://sepolia.etherscan.io/tx/0xc791cda18f18a2f641e483a7455dd76c9fa9450853ba4c14c6a07f8f8d379796) |
| The record of token 3 opens | `r13-independent-independentOpenRecord-work-2` | any | 12,339,934 | 728,514 | 205,794 | [`0xcc194d17…`](https://sepolia.etherscan.io/tx/0xcc194d17362561828e3c927f0d64fad296bceae16d9cace0133b8ef15e7d14a1) |
| The record of token 3 is marked complete on-chain | `r13-independent-markOnChainComplete-3` | any | 12,339,935 | 58,952 | 56,252 | [`0xcec4618f…`](https://sepolia.etherscan.io/tx/0xcec4618f52b5898b5632761e79fcd65cdaab498d7541d44a8d7315b7b9756206) |
| The record of token 4 opens | `r13-independent-independentOpenRecord-work-3` | any | 12,339,936 | 728,934 | 206,214 | [`0x79ea454d…`](https://sepolia.etherscan.io/tx/0x79ea454da6361af4ff3da83ed8cb63d7314c12e0af97a3fd75bebe09fa96ad9b) |
| The record of token 4 is marked complete on-chain | `r13-independent-markOnChainComplete-4` | any | 12,339,937 | 58,952 | 56,252 | [`0xfa805526…`](https://sepolia.etherscan.io/tx/0xfa805526a4c6038d778194df1769d49c20b13731f6a67ed5d305f41a8a5758e4) |

## The bids

| Step | Label | From | Block | Sepolia gas | Replay at Prague prices | Transaction |
| --- | --- | --- | ---: | ---: | ---: | --- |
| Bidder 1 bids 0.05 ETH on "Harbor Lights" (token 1) | `bid-1-harbor-lights-bidder1` | bidder1 | 12,339,940 | 151,467 | 63,047 | [`0x6cd0d44a…`](https://sepolia.etherscan.io/tx/0x6cd0d44ad6c23152447d348a8612f909795cd36651af58a62f41689cf78958af) |
| Bidder 4 outbids it with 0.0525 ETH, the minimum next bid | `bid-1-harbor-lights-bidder4` | bidder4 | 12,339,941 | 169,802 | 74,182 | [`0xe2301a1a…`](https://sepolia.etherscan.io/tx/0xe2301a1aaaae835f522610b18989c2cfb6f18978a9ddb106858dabb8f51a9b54) |
| Bidder 3 bids 0.05 ETH on "Murmuration" (token 6) | `bid-6-murmuration-bidder3` | bidder3 | 12,339,942 | 151,467 | 63,047 | [`0x66522400…`](https://sepolia.etherscan.io/tx/0x66522400b7daaaebdefd79a9c48ad6e1b5cb5163fe89e07b191071b0e6835842) |
| Bidder 1 claims its refunded 0.05 ETH | `claimCredits` | bidder1 | 12,339,943 | 32,237 | 31,996 | [`0xe728c54e…`](https://sepolia.etherscan.io/tx/0xe728c54eed49d3f843e05e65b3b939f75c34152a53499ab099b3faadff40e673) |
| Bidder 1 bids 0.05 ETH on "Guilloche No. 2" (the artist's token 1) | `bid-independent-1-guilloche-bidder1` | bidder1 | 12,339,944 | 173,954 | 84,734 | [`0x44c5be66…`](https://sepolia.etherscan.io/tx/0x44c5be6600026da02942d99a30d52c2fa4da0f0b6c98eb966f090f7bb4b44592) |
| Bidder 2 bids for 3 copies of "Seed Head" at ladder step 20, sending 0.000783 ETH | `stream-editionBid-2-1` | bidder2 | 12,339,945 | 269,429 | 86,189 | [`0x3d1a1a8a…`](https://sepolia.etherscan.io/tx/0x3d1a1a8a65829ae59511b1f10bcb31f4b29b49c42f887fdb34dde1ed5e55c236) |
| Bidder 1 bids for 1 copy of "Seed Head" at ladder step 28, sending 0.000383 ETH | `stream-editionBid-2-2` | bidder1 | 12,339,946 | 269,482 | 86,242 | [`0xa4210be0…`](https://sepolia.etherscan.io/tx/0xa4210be0cb1a71a85ca1025bbfb99cfed3d3ca7bf272e2a8c30d5750be9398fc) |
| Bidder 3 bids for 2 copies of "Seed Head" at ladder step 12, sending 0.000356 ETH | `stream-editionBid-2-3` | bidder3 | 12,339,947 | 269,452 | 86,212 | [`0x02b60134…`](https://sepolia.etherscan.io/tx/0x02b601340d6c2b97b8e8e88aa677c9ff19f10c7355e0c11190dae196dc38b9f9) |
| Bidder 4 bids for 1 copy of "Seed Head" at ladder step 34, sending 0.000511 ETH | `stream-editionBid-2-4` | bidder4 | 12,339,948 | 269,482 | 86,242 | [`0xb43f184a…`](https://sepolia.etherscan.io/tx/0xb43f184a2a937edc9f6fb57cef3efb1c6c3a881a80339eded47df529ebab3e25) |
| Bidder 2 bids for 2 copies of "Primer" at ladder step 16, sending 0.00043 ETH | `stream-editionBid-5-1` | bidder2 | 12,339,949 | 269,429 | 86,189 | [`0x6a0a97ea…`](https://sepolia.etherscan.io/tx/0x6a0a97ea698d800896ec3f1e6be82fd728cb8b717db7fc4b095eafac11634e32) |
| Bidder 3 bids for 1 copy of "Primer" at ladder step 24, sending 0.000316 ETH | `stream-editionBid-5-2` | bidder3 | 12,339,950 | 269,482 | 86,242 | [`0x9bf6165d…`](https://sepolia.etherscan.io/tx/0x9bf6165d35c34767de5f6903297d78281b3eaa48ed0dd8186d542ee1250b8619) |
| Bidder 4 bids for 2 copies of "Primer" at ladder step 8, sending 0.000294 ETH | `stream-editionBid-5-3` | bidder4 | 12,339,951 | 269,452 | 86,212 | [`0x78535ab0…`](https://sepolia.etherscan.io/tx/0x78535ab0b9bcb92da506f0d293f3b700c22e229f336d181259ece51957366ac6) |
| Bidder 2 bids for 2 copies of "Small Constellations" at ladder step 14, sending 0.000392 ETH | `independent-editionBid-2-1` | bidder2 | 12,339,952 | 313,283 | 128,443 | [`0x1233b263…`](https://sepolia.etherscan.io/tx/0x1233b2638d8a6479617c3457c902ce7440ddb2e3f4afb01b047b10f32193dda0) |
| Bidder 1 bids for 1 copy of "Small Constellations" at ladder step 22, sending 0.000287 ETH | `independent-editionBid-2-2` | bidder1 | 12,339,953 | 313,336 | 128,496 | [`0x218d5564…`](https://sepolia.etherscan.io/tx/0x218d55643ebd7bf585177e530263f943c6357d7c5396d8232328787a32c8e252) |
| Bidder 3 bids for 1 copy of "Small Constellations" at ladder step 6, sending 0.000133 ETH | `independent-editionBid-2-3` | bidder3 | 12,339,954 | 313,306 | 128,466 | [`0xccd48b96…`](https://sepolia.etherscan.io/tx/0xccd48b9687f2bc23d8d13f5a330fedbf25b877d4c585123ce0964cff99608483) |
| Bidder 2 bids for 1 copy of "Nine Rooms" at ladder step 18, sending 0.000237 ETH | `independent-editionBid-4-1` | bidder2 | 12,339,955 | 313,283 | 128,443 | [`0x8d8b5559…`](https://sepolia.etherscan.io/tx/0x8d8b55596a1d1676cf12f61f6487930acb276fd44e5b33f1bf8f798181c53acc) |
| Bidder 4 bids for 1 copy of "Nine Rooms" at ladder step 10, sending 0.000162 ETH | `independent-editionBid-4-2` | bidder4 | 12,339,956 | 313,306 | 128,466 | [`0x8877456d…`](https://sepolia.etherscan.io/tx/0x8877456d1ad69d80fc6f1bc26b9420ee723d64a9ddb89f684d29e05e41afeabd) |
| Bidder 3 bids for 2 copies of "Nine Rooms" at ladder step 12, sending 0.000356 ETH | `independent-editionBid-4-3` | bidder3 | 12,339,957 | 215,395 | 111,375 | [`0xe331aeb5…`](https://sepolia.etherscan.io/tx/0xe331aeb5e8a0020d89fc665eb97126c6f48f2a2ea4db9b3ff080feebdd8f33bc) |

Bidder 4's bid on "Harbor Lights" refunded bidder 1's 0.05 ETH as a credit in `EnglishAuction`,
which bidder 1 claimed and bid again on "Guilloche No. 2". At block 12,339,962 the three sales
with a bid read a minimum next bid of 0.055125 ETH for "Harbor Lights" and 0.0525 ETH for
"Murmuration" and "Guilloche No. 2". The other eleven read 0.05 ETH. All fourteen were active,
and `EnglishAuction` held every token.

An edition bid names a step of the sale's price ladder and a number of copies, and sends the
step's price for each copy. The four edition sales took thirteen bids.

## Gas

The 125 transactions used 227,699,300 gas on Sepolia: 98 from the keeper key, 9 from the artist
key and 18 from the four bidder keys.

Replayed at Prague prices the same 125 transactions use 42,609,113 gas, so Sepolia's pricing
made them cost 5.3 times as much.

## What r13 does not show

- **No sale has ended.** The fourteen 1/1 sales end between 02:16:48 and
  02:27:48 UTC on 16 December 2026, or later if a late bid extends one.
  Each edition sale closes 15 minutes after its 1/1 sale ends. As the sales stand, the four
  close between 02:32:00 and 02:42:48 UTC.
- **No settlement and no payout.** The operator runs the reference keeper
  ([keeper/README.md](../../keeper/README.md)) against r13 every five minutes. It settles a
  sale once that sale has ended. No copy of an edition is minted, no payee has released a
  share and no vault has forwarded anything. The one claim so far is bidder 1's refunded bid.
- **No unsold outcome.** A 6529 Stream work that ends with no bid goes to `MuseumVault`. An
  Independent Stream work that ends with no bid stays in `EnglishAuction`. Neither has happened
  on r13 yet.
- **No restart, dispute, pause or cancellation.**
- **No VRF request.** None of the fourteen works asks for a seed.
- **No finalized record and no module change.** The gate's two grants are the only governance
  changes.
