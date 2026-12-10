# Sepolia r11: the open gate, the works taken through it and their sales (6 and 7 December 2026)

On 6 December 2026 a test-only contract,
[`SepoliaOpenGate`](../../script/sepolia/SepoliaOpenGate.sol), opened r11 to any wallet, and one
curated work went through it to a started sale. r11 is an instance of the plain permanent core
([ADR 0010](../../docs/adr/0010-plain-permanent-core.md)). It was the current Sepolia instance
until r12 was deployed on 10 December 2026 ([flows-r12.md](flows-r12.md)). It runs `main` at
`aa6fa59b` with every launch default, so its 1/1 English auction runs 24 hours. Its addresses
are in [`core-1796556948.json`](core-1796556948.json) and its deployment is recorded in the
[Sepolia README](README.md#sepolia-r11-6-december-2026-earlier-instance-with-an-open-gate).
r10 ran the gate and the first work with a 1-hour auction ([flows-r10.md](flows-r10.md)).
Later the same day four more 6529 Stream works, an artist's Independent Stream contracts, two
edition sales and seven edition bids followed
([More works and live sales](#more-works-and-live-sales-6-december-2026-after-the-smoke)).
Seven titled works with on-chain SVG art followed
([Titled works with on-chain SVG art](#titled-works-with-on-chain-svg-art-6-december-2026)).
Every sale ended on 7 December 2026, and the reference keeper settled all eighteen: fourteen 1/1
sales and four edition sales
([The later bids and the settlements](#the-later-bids-and-the-settlements-6-and-7-december-2026)).
One 1/1 sold, and nothing has been claimed or released since
([What r11 does not show](#what-r11-does-not-show)).

The gate removes curation on this test instance: while it holds `CURATION_SIGNER` and
`PLATFORM`, every package anyone submits is approved and anyone creates collections
([The open gate](../../script/sepolia/open-gate.md)). It refuses to deploy or answer on any
chain but Sepolia and a local development chain, and it must never be deployed on mainnet. The
two grants are governance changes. `script/VerifyCore.s.sol` passed at the chain's head before
them (block 12,282,076). After them it passes with `ALLOW_GOVERNANCE_CHANGES=1`, which
prints exactly the two grants (block 12,282,135).

r11 is a rehearsal on a testnet with throwaway keys. The code has not been audited.

Each table row gives two gas figures. The first is the Sepolia receipt. Sepolia reprices state
creation (the Glamsterdam fork), so a receipt is higher than the Prague figure the gas budgets
are written in. The second is the same transaction replayed on its parent block's state at
Prague prices (`flows.ps1 -Step prague`, which runs `cast run --quick --evm-version prague`).

[`script/sepolia/Flows.s.sol`](../../script/sepolia/Flows.s.sol) or
[`script/sepolia/OpenGate.s.sol`](../../script/sepolia/OpenGate.s.sol) planned every transaction
against the live chain. [`script/sepolia/flows.ps1`](../../script/sepolia/flows.ps1) sent each
one with `cast send` and kept the state file, [`flows/r11.json`](flows/r11.json). The rows
marked `keeper.py` and `frontend` are the exceptions: the driver did not send them, and
`flows.ps1 -Step record` added each from its receipt. The From column names these keys:

- `any` is the keeper key, `0xc355996C5BB53121680Cea79A7290eB816487D50`, which holds no role.
- `artist` is the throwaway artist key of r5 to r10,
  `0x111Cb972e6734feA580D403555a2a0ed4Cd3Ae1B`.
- `bidder1` to `bidder4` are the throwaway bidder keys of r5 to r8:
  `0x87c149588aDd6f7cAe0a851EaE23B8eb44187c95`, `0x01e876C194a523faf9d2edFD0132cdA762e01A33`,
  `0x74246c6CDe014636f8FC10F53dDabf780F05e79a` and `0x66dBd0eaeeAF88cC22b66bC95a927a6179B55289`.
  They sent the edition bids of the later flows, and bidder 1 sent the one 1/1 bid.
- `keeper.py` is the keeper key again. It marks a transaction that the reference keeper
  ([`keeper/keeper.py`](../../keeper/README.md)) decided and sent itself.
- `frontend` is a throwaway wallet, `0x4B4Ca0901354E01D62E0d1208EEa8E19585B909B`, that placed
  two edition bids on 7 December 2026.

The network's three calls went through its Safe with two owner signatures each, and the keeper
key sent them. `flows.ps1` computed each Safe transaction hash locally and compared it with the
Safe's own before the owners signed.

No curation signer, platform or curator key signed or sent anything.

## The gate and the work

| Step | Label | From | Block | Sepolia gas | Replay at Prague prices | Transaction |
| --- | --- | --- | ---: | ---: | ---: | --- |
| The network Safe accepts the network (Safe nonce 16) | `acceptNetwork` | any | 12,282,076 | 174,102 | 83,698 | [`0xf65101f5…`](https://sepolia.etherscan.io/tx/0xf65101f551e3de4b4a030c7c5b803132b4368253e1c6027ca65b11694b016c53) |
| The gate is created through the CREATE2 factory | `deployOpenGate` | any | 12,282,132 | 5,782,064 | 842,766 | [`0x2b655ba1…`](https://sepolia.etherscan.io/tx/0x2b655ba1de2721c820b8aba19ded2a7063c0566a82ce5dfcd19b594d2b03169c) |
| The Safe grants the gate `CURATION_SIGNER` (Safe nonce 17) | `grantOpenGate-curationSigner` | any | 12,282,133 | 294,245 | 116,205 | [`0xdd21d6ec…`](https://sepolia.etherscan.io/tx/0xdd21d6ecf60fd45c777426593d709ec2211277d18f6cbf51d11926f31d7b0908) |
| The Safe grants the gate `PLATFORM` (Safe nonce 18) | `grantOpenGate-platform` | any | 12,282,134 | 294,245 | 116,205 | [`0x48690fc3…`](https://sepolia.etherscan.io/tx/0x48690fc31cbec764296e5f3c2007b9b586a59be77815275d71714603efa436f8) |
| The artist creates collection 1 through the gate | `createCollection-openGate` | artist | 12,282,140 | 481,930 | 135,150 | [`0x439736f1…`](https://sepolia.etherscan.io/tx/0x439736f199ea89e4dc0788f4adfe383416c6e140763119569c4e3a48ae08ccae) |
| The package is registered with the gate's approval | `registerPackage-openGate` | any | 12,282,178 | 284,033 | 112,693 | [`0x50bc2f84…`](https://sepolia.etherscan.io/tx/0x50bc2f8498e35acb01c57753d1d8691a457816d07d6aea0e28aca9477f0bf74f) |
| The artist's acceptance (relayed); it creates the account | `acceptPackage` | any | 12,282,179 | 841,732 | 229,892 | [`0xe49aa430…`](https://sepolia.etherscan.io/tx/0xe49aa430d31d8d2f7f00819bc24bcab90dd60f71255879bd4975fe7f89157ad1) |
| `SaleStarter.start` of item 3: auction, vaults and record | `saleStarter-3` | any | 12,282,180 | 2,763,059 | 751,323 | [`0xe0acde6e…`](https://sepolia.etherscan.io/tx/0xe0acde6e42aa08351c599ef510e1a0a9ca2daacabcb5988d84ca99056385b568) |

1. Any account can create the gate. Its address,
   [`0x6AF9db18fbcA636e4b88C2Dc62a4C6010F962435`](https://sepolia.etherscan.io/address/0x6AF9db18fbcA636e4b88C2Dc62a4C6010F962435), depends only on its code and on
   r11's `CurationVerifier` and `Stream6529`. The two grants took effect in the blocks that
   mined them. `flows.ps1 -Step gateState`, which prints the gate's address and its roles, then
   read both roles.
2. The artist called `SepoliaOpenGate.createCollection("Open gate", …)`. The gate, holding
   `PLATFORM`, forwarded the call to `Stream6529`, which created collection 1.
3. The keeper registered the flows' package of ten items (root
   `0xa2ca5e2e552241e4f8a5e2f8aecb4dce7cec682db353dce6023bcaadffe7d27d`) with the
   attestation that `gate.attestationOf(root)` returned. `PackageRegistered` names the gate as
   the signer. No curator statement was appended, and no contract requires one.
4. The artist signed its acceptance and the move of item 3, and the keeper relayed both.
   `SaleStarter.start` minted token 1 into the English auction's custody, deployed the seller
   and royalty vaults and opened the record. At block 12,282,180 the sale read state ACTIVE, no
   bid and a minimum bid of 0.05 ETH. Its end is 12:09:36 UTC on 7 December 2026 (`endTime`
   1796645376), 24 hours after the start.

## The uploads

The keeper key sent the files of the ten-item package. `ContentStore` accepts uploads from any
account.

| Label | From | Block | Sepolia gas | Replay at Prague prices | Transaction |
| --- | --- | ---: | ---: | ---: | --- |
| `writeChunk-b64-1024` | any | 12,282,142 | 1,911,018 | 301,850 | [`0x8f1f1d74…`](https://sepolia.etherscan.io/tx/0x8f1f1d74c0288d28c2634b18314c561d62c48aa2c55e84834221224001a95976) |
| `registerManifest-b64-1024` | any | 12,282,143 | 579,348 | 145,448 | [`0xb378e059…`](https://sepolia.etherscan.io/tx/0xb378e059a954a157357f751610c28f5deeb41862882965e8ecba12042064fb17) |
| `attestBase64-1024` | any | 12,282,144 | 154,240 | 71,220 | [`0xff90835f…`](https://sepolia.etherscan.io/tx/0xff90835fbde55aefa911e771f848baf0c8c729097bc13c9af100691926cf3a9c) |
| `writeChunk-b64-8192` | any | 12,282,145 | 13,003,921 | 1,859,969 | [`0x1611e18e…`](https://sepolia.etherscan.io/tx/0x1611e18e81a989258876ac1af08e0cb29ec1f21626e32630e67526a49db63a86) |
| `registerManifest-b64-8192` | any | 12,282,146 | 579,348 | 145,448 | [`0xe469f18b…`](https://sepolia.etherscan.io/tx/0xe469f18b6b4b389ab1c92dc706127e96d3442f868f26265e0de2afba06dfdf1e) |
| `attestBase64-8192` | any | 12,282,147 | 206,341 | 123,321 | [`0x93e932f7…`](https://sepolia.etherscan.io/tx/0x93e932f7cfd0a75b1e0b98a5012b2f7b9b0394890533c8ab17619ac32132010e) |
| `writeChunk-b64-24572` | any | 12,282,148 | 38,356,636 | 5,424,218 | [`0x7a7b5cf9…`](https://sepolia.etherscan.io/tx/0x7a7b5cf91d5433d7dbe0f3da7d94f638558df26cd6a3446593815aafb90c96d7) |
| `registerManifest-b64-24572` | any | 12,282,149 | 579,360 | 145,460 | [`0xe4c77959…`](https://sepolia.etherscan.io/tx/0xe4c77959e3db431206046781d808c452c27c913ecb17f4ec17f8f30e4a4c1cc4) |
| `attestBase64-24572` | any | 12,282,150 | 326,265 | 243,245 | [`0xe1cce8cc…`](https://sepolia.etherscan.io/tx/0xe1cce8cc56d39e4640beb6aaa609ee136be70e68d35e4b1267437c98aae8b2d6) |
| `writeChunk-record-0` | any | 12,282,151 | 621,958 | 120,842 | [`0x212a67c0…`](https://sepolia.etherscan.io/tx/0x212a67c0d3a24a47dfe7d67d2921344c8000e6db6966441e3ebdf73b2befd1b1) |
| `registerManifest-record-0` | any | 12,282,152 | 581,870 | 147,970 | [`0xcb2baa15…`](https://sepolia.etherscan.io/tx/0xcb2baa155b1a8c52e1299777f1ddde91794f117ae71d7cbe8ec2fbf0c392f4ae) |
| `writeChunk-record-1` | any | 12,282,153 | 621,958 | 120,842 | [`0x361372b0…`](https://sepolia.etherscan.io/tx/0x361372b07818745fbec498a97641365f56362f14b13a9edbdbefbfabf11f6b71) |
| `registerManifest-record-1` | any | 12,282,154 | 581,870 | 147,970 | [`0xc0842e6f…`](https://sepolia.etherscan.io/tx/0xc0842e6f3fffe835ddcd888aa1be4548f0b123a0e7b7f245192fa62606993888) |
| `writeChunk-record-2` | any | 12,282,155 | 621,958 | 120,842 | [`0x8a4dfb45…`](https://sepolia.etherscan.io/tx/0x8a4dfb4513b05eb4b5f1f872367f238402d39b284f2e5cec8b4cb947cc888350) |
| `registerManifest-record-2` | any | 12,282,156 | 581,858 | 147,958 | [`0x302b2823…`](https://sepolia.etherscan.io/tx/0x302b282367b1c88150a5fbf2aa6fc4e11720f2c21b53321681db43bf65d5cc27) |
| `registerManifest-media-2` | any | 12,282,157 | 579,336 | 145,436 | [`0x49705ef2…`](https://sepolia.etherscan.io/tx/0x49705ef231c67b0a1d7e39d4a1a403095344d2d217636917822108b31caa813e) |
| `writeChunk-record-3` | any | 12,282,158 | 621,958 | 120,842 | [`0xf89096fd…`](https://sepolia.etherscan.io/tx/0xf89096fd5c20890b30c1f42f15318478989bbddd906344870a9790340e2e1297) |
| `registerManifest-record-3` | any | 12,282,159 | 581,870 | 147,970 | [`0xf46e624f…`](https://sepolia.etherscan.io/tx/0xf46e624f2ef7fc6eff30dbd58d3e466276ac19912747c9731cb05ffe51f23e1a) |
| `registerManifest-media-3` | any | 12,282,160 | 579,336 | 145,436 | [`0x5e119426…`](https://sepolia.etherscan.io/tx/0x5e119426db5723140549a96a69aa741faceea37715843aad7833a8cc39fa8035) |
| `writeChunk-record-4` | any | 12,282,161 | 621,958 | 120,842 | [`0x39c6a10b…`](https://sepolia.etherscan.io/tx/0x39c6a10bbbb3af078256fff1cd367b8ff63140715b65c6c69deef1832bc07c38) |
| `registerManifest-record-4` | any | 12,282,162 | 581,870 | 147,970 | [`0x3898097f…`](https://sepolia.etherscan.io/tx/0x3898097f38bc2039051e1febec7a0067343ec3f914a5b2bd6998a155479ae651) |
| `writeChunk-record-5` | any | 12,282,163 | 621,958 | 120,842 | [`0xa02afa7b…`](https://sepolia.etherscan.io/tx/0xa02afa7b94fc29220b82c322e99269a90f042a7654197873b0cf5caa44e15ffb) |
| `registerManifest-record-5` | any | 12,282,164 | 581,870 | 147,970 | [`0x6493c2b3…`](https://sepolia.etherscan.io/tx/0x6493c2b32e5f2bd69678404523eaa00522d52ac283667dfbe7fbf47031b8eb3b) |
| `registerManifest-media-5` | any | 12,282,165 | 579,336 | 145,436 | [`0xdafb3305…`](https://sepolia.etherscan.io/tx/0xdafb3305230628d7e919672fbf3e03762ed7881f8564090db4b7f1f3548a9ce3) |
| `writeChunk-record-6` | any | 12,282,166 | 621,958 | 120,842 | [`0x0c9b6aa2…`](https://sepolia.etherscan.io/tx/0x0c9b6aa24f64c65a04c32e64423c9a32115c297fd9c5abf2fdef963b0137ffbc) |
| `registerManifest-record-6` | any | 12,282,167 | 581,870 | 147,970 | [`0x4eecff77…`](https://sepolia.etherscan.io/tx/0x4eecff77e88f99c38ef0a5079ac297ea4a89a3d9b49c01e4b8796b43d0d00a45) |
| `registerManifest-media-6` | any | 12,282,168 | 579,336 | 145,436 | [`0xb9fa6865…`](https://sepolia.etherscan.io/tx/0xb9fa68659a8a520df308ac8f3d64139e1daec236ee88130fc5ac4a42db7d5247) |
| `writeChunk-record-7` | any | 12,282,169 | 621,958 | 120,842 | [`0xc9da7902…`](https://sepolia.etherscan.io/tx/0xc9da79029cdbd909a94a38eca5ffb11fecc4b6ed8220c5ca11f8032a993e270a) |
| `registerManifest-record-7` | any | 12,282,170 | 581,870 | 147,970 | [`0xe36ab997…`](https://sepolia.etherscan.io/tx/0xe36ab997cfc61002dd2d92a166bf139e22077512f2414232c252efbe6058bb1b) |
| `registerManifest-media-7` | any | 12,282,171 | 579,336 | 145,436 | [`0x04ab72b2…`](https://sepolia.etherscan.io/tx/0x04ab72b2365bd1790b59c1cd1a052d1294273152cc9a435bfa10cecac06da16b) |
| `writeChunk-record-8` | any | 12,282,172 | 621,958 | 120,842 | [`0xd52dbf38…`](https://sepolia.etherscan.io/tx/0xd52dbf38c9d6a5a03019f91ea6839f49660487fddac64392f2e8502d9a78516b) |
| `registerManifest-record-8` | any | 12,282,173 | 581,870 | 147,970 | [`0x3fbbf42b…`](https://sepolia.etherscan.io/tx/0x3fbbf42bb8fdac8d8669d1b54e44798e71db0e6a56065097aff5c9187657475a) |
| `registerManifest-media-8` | any | 12,282,174 | 579,336 | 145,436 | [`0x9c94e10f…`](https://sepolia.etherscan.io/tx/0x9c94e10f8423266e3d16b7a88bc2cc73ddcf4b2a6382b660dcd5ba73e7ebd5ca) |
| `writeChunk-record-9` | any | 12,282,175 | 621,958 | 120,842 | [`0x83d9785c…`](https://sepolia.etherscan.io/tx/0x83d9785c9bbc0ed312a27d0089004cff557a7ceb3264eb6a38742fd22428b463) |
| `registerManifest-record-9` | any | 12,282,176 | 581,870 | 147,970 | [`0xd1bc3d95…`](https://sepolia.etherscan.io/tx/0xd1bc3d958cbc2d84bf63203fb5b86cc977896e74c968d090eca409a996eb92b0) |
| `registerManifest-media-9` | any | 12,282,177 | 579,336 | 145,436 | [`0x5bf607f8…`](https://sepolia.etherscan.io/tx/0x5bf607f8da64181d4684f8ac939e13c66b9dbc684a864b83701a83f9d4077ff4) |

## More works and live sales (6 December 2026, after the smoke)

The same day, the driver put a small set of works and live sales on r11 for the product site to
show. Nothing was settled, cancelled or closed, and no governance changed. The works are the
package's and the driver's built-in ones, so their titles are the driver's: "r1 flows #N" and
"Flows Independent #N".

### 6529 Stream: four more 1/1 sales and one edition sale

| Step | Label | From | Block | Sepolia gas | Replay at Prague prices | Transaction |
| --- | --- | --- | ---: | ---: | ---: | --- |
| `SaleStarter.start` of item 0: token 2, "r1 flows #0" | `saleStarter-0` | any | 12,282,212 | 1,748,856 | 577,596 | [`0xfd959f6a…`](https://sepolia.etherscan.io/tx/0xfd959f6af81c5e881dbf237dfdf48666ac54c5ec5a2f3a5c021e64f70426da37) |
| `SaleStarter.start` of item 1: token 3, "r1 flows #1" | `saleStarter-1` | any | 12,282,214 | 1,748,835 | 577,575 | [`0xa5a0053d…`](https://sepolia.etherscan.io/tx/0xa5a0053d352ddf1b609c145a2f2689568edfa966a806afbe825cf47e42e4fea5) |
| `SaleStarter.start` of item 5, an edition master: token 4, "r1 flows #5" | `saleStarter-5` | any | 12,282,216 | 1,748,552 | 577,292 | [`0x5de51d21…`](https://sepolia.etherscan.io/tx/0x5de51d218959a956491e3fe3b55acd6dcea7e4d7d52d691f2e709ebbb18f90fa) |
| The edition sale beside token 4 is opened | `openEdition-4` | any | 12,282,217 | 698,051 | 261,051 | [`0xbd96bd7f…`](https://sepolia.etherscan.io/tx/0xbd96bd7fd063c4c361394f2ffefdb58292ee7fb31f014dde1bbec5dc6929bd5d) |
| `SaleStarter.start` of item 2: token 5, "r1 flows #2" | `saleStarter-2` | any | 12,282,219 | 1,748,842 | 577,582 | [`0x372db9c0…`](https://sepolia.etherscan.io/tx/0x372db9c0d444250f112b7feec864b39e524103281c81c6dad688238d1f33c6f7) |
| Bidder 2 bids 2 units at step 8 (0.000147 ETH each) | `stream-editionBid-4-1` | bidder2 | 12,282,221 | 269,367 | 86,127 | [`0x6efefceb…`](https://sepolia.etherscan.io/tx/0x6efefceb1c1c416699a8732260dc237e0af2ee7965d69e5c53875dc609f41389) |
| Bidder 3 bids 1 unit at step 16 (0.000215 ETH) | `stream-editionBid-4-2` | bidder3 | 12,282,222 | 269,420 | 86,180 | [`0xa7bd9e0b…`](https://sepolia.etherscan.io/tx/0xa7bd9e0ba0949de9185be3b99ea848b31f4eb2d59c32dfeed07a9cabb0c5387c) |
| Bidder 4 bids 3 units at step 24 (0.000316 ETH each) | `stream-editionBid-4-3` | bidder4 | 12,282,223 | 269,420 | 86,180 | [`0xd4ce82e9…`](https://sepolia.etherscan.io/tx/0xd4ce82e963fa4e2fe8388ee325212d00886f4116ca6507078b4ca3d81a401db0) |
| Bidder 1 bids 1 unit at step 32 (0.000464 ETH) | `stream-editionBid-4-4` | bidder1 | 12,282,224 | 269,420 | 86,180 | [`0xe5e9a4b2…`](https://sepolia.etherscan.io/tx/0xe5e9a4b2648756a48154659f39fc23ef40ca8892b7159f931eb94ff0bd2991db) |

1. Items 0, 1, 5 and 2 of the package registered above were started with `SaleStarter.start`,
   each with its own move signed by the artist (move nonces 1 to 4). They are tokens 2 to 5 of
   `Stream6529`, in the English auction's custody, with open records. Each sale was set to run
   24 hours and had no bid when this run ended.
2. Token 4 is an edition master with no cap. The keeper opened its edition sale in
   `UniformEditionAuction` right after the start. The edition's ID in `StreamEditions6529` is 4.
   The sale closes 15 minutes after the 1/1 ends.
3. Four bidders bid on the edition. At block 12,282,224 the sale read 4 bids, 7 live units and a
   live result of 4 copies at step 24 (0.000316 ETH each).

| Token | Title | 1/1 sale ID (`EnglishAuction`) | Ends (UTC, 7 December 2026) | `endTime` |
| ---: | --- | --- | --- | ---: |
| 1 | r1 flows #3 | `23022621060465324817028671477804361274476747449396589857685864084259847959645` | 12:09:36 | 1796645376 |
| 2 | r1 flows #0 | `47449384672003250815144650060119624474362065063100209691868844140973665419208` | 12:16:36 | 1796645796 |
| 3 | r1 flows #1 | `62646103374486732298987223920557993530409085415608417241063428316312740623463` | 12:17:00 | 1796645820 |
| 4 | r1 flows #5 (edition master) | `60370668130522803812090031184482507490980777142002699660607469216372747625058` | 12:17:24 | 1796645844 |
| 5 | r1 flows #2 | `66938490035737458576785208073669849847276344073565636085742409603153858919783` | 12:18:00 | 1796645880 |

The edition sale of token 4 has ID
`38499332198125733739327074249856048606097902620433959925450763229215167591505` in
`UniformEditionAuction` and closed at 12:32:24 UTC on 7 December 2026 (`closeAt` 1796646744).

### Independent Stream: one pair of contracts, two 1/1 sales and one edition sale

The gate does not touch this path. The artist key deployed its own contracts from the approved
templates and listed them with its signed consent. No Safe call was needed.

| | |
| --- | --- |
| The artist's 1/1 contract ("Flows Independent", `FLOWSIND`) | [`0xa23Fb4781dD3780c509DeE8E51d2480E0674C48B`](https://sepolia.etherscan.io/address/0xa23Fb4781dD3780c509DeE8E51d2480E0674C48B), block 12,282,234 |
| Its editions contract ("Flows Independent Editions", `FLOWSINDED`) | [`0x16022d1c783AAa98d1D323e7d914FF4351Cda574`](https://sepolia.etherscan.io/address/0x16022d1c783AAa98d1D323e7d914FF4351Cda574), block 12,282,238 |

| Step | Label | From | Block | Sepolia gas | Replay at Prague prices | Transaction |
| --- | --- | --- | ---: | ---: | ---: | --- |
| The original's media (an SVG) is stored | `writeChunk-independent-media` | any | 12,282,226 | 496,695 | 103,321 | [`0xd46406a9…`](https://sepolia.etherscan.io/tx/0xd46406a9e53f794afb96664a233349b567e4372f7689f295201151627bbf3660) |
| and registered | `registerManifest-independent-media` | any | 12,282,227 | 580,841 | 146,941 | [`0xaa90ea6a…`](https://sepolia.etherscan.io/tx/0xaa90ea6a2e7bc73f05c876b2ae5325065350b99871e09e5d8949ac8602cb33fc) |
| The original's record is stored | `writeChunk-independent-record` | any | 12,282,228 | 543,130 | 109,850 | [`0xf5506f2d…`](https://sepolia.etherscan.io/tx/0xf5506f2d23659c74a4696f50b8715eaf0b031958fd1c63a6b21b371333d91643) |
| and registered | `registerManifest-independent-record` | any | 12,282,229 | 581,870 | 147,970 | [`0xf18c7fde…`](https://sepolia.etherscan.io/tx/0xf18c7fde121db981b6fb2651a217072bf7db0c5bab0d8665b734908f8b5d36cd) |
| The master's media (an SVG) is stored | `writeChunk-independent-media-master` | any | 12,282,230 | 513,668 | 105,664 | [`0xecd26c5a…`](https://sepolia.etherscan.io/tx/0xecd26c5ae29bdc0bd338253b7f2f42bf6557743e01ecec0482e7b537d17f21b2) |
| and registered | `registerManifest-independent-media-master` | any | 12,282,231 | 580,841 | 146,941 | [`0x0dc450e6…`](https://sepolia.etherscan.io/tx/0x0dc450e6d4c3d4cdb6e692e8ae1a1934e91505aa0636c503a0c51eae7db6a0ab) |
| The master's record is stored | `writeChunk-independent-record-master` | any | 12,282,232 | 558,561 | 111,981 | [`0x9ae75adf…`](https://sepolia.etherscan.io/tx/0x9ae75adf626598d9c1f6a3fd07b4814b6fd81fd7ad201846240566335a446f80) |
| and registered | `registerManifest-independent-record-master` | any | 12,282,233 | 581,870 | 147,970 | [`0x73ceeeee…`](https://sepolia.etherscan.io/tx/0x73ceeeee8285a092440d3890e69b5d0300b066790f26564bf73a17011cd7c86b) |
| The artist deploys its 1/1 contract from the approved template | `independentDeploy` | artist | 12,282,234 | 23,025,286 | 3,152,758 | [`0x766618c9…`](https://sepolia.etherscan.io/tx/0x766618c91be98737cca1a10fda9a85927a57f063a46aa9b27abf60c1d1d91feb) |
| The artist lists it, with its signed consent | `independentRegister` | artist | 12,282,235 | 296,920 | 124,780 | [`0x9be1fe34…`](https://sepolia.etherscan.io/tx/0x9be1fe34b55af2871b5d9c3686693218565a76db6d55e409d982777c96aa3926) |
| The artist approves the original (royalty 5%) | `independentApproveItem` | artist | 12,282,236 | 151,326 | 68,506 | [`0xcd5027d2…`](https://sepolia.etherscan.io/tx/0xcd5027d2a5189a2bf748104486964a1e9b38f805447f79491b1b27dea50a820a) |
| The artist approves the edition master (royalty 5%) | `independentApproveItem-master` | artist | 12,282,237 | 151,326 | 68,506 | [`0x91a24c57…`](https://sepolia.etherscan.io/tx/0x91a24c576dabb5e93d624a9301eac0135db9022c96d2fc2f4fc27acab7e56100) |
| The artist deploys the editions contract of its 1/1 contract | `independentEditionsDeploy` | artist | 12,282,238 | 17,806,172 | 2,416,312 | [`0x13b8c695…`](https://sepolia.etherscan.io/tx/0x13b8c69537bae4b01876e2bf229388739372d52ce48772a7611574dd656d7c6a) |
| The artist lists it as the 1/1 contract's partner | `independentEditionsRegister` | artist | 12,282,240 | 521,220 | 173,040 | [`0x6581ae5d…`](https://sepolia.etherscan.io/tx/0x6581ae5dd455c7a47116f8d3aedafdd8655f3610435ded5edff226687b5d1666) |
| `EnglishAuction.start` of the original: token 1, "Flows Independent #1" | `independentStart` | any | 12,282,241 | 1,716,477 | 485,059 | [`0x2c988d7c…`](https://sepolia.etherscan.io/tx/0x2c988d7c39f99a6d1e59ddb2dfcdcd7a7800f908ca6a40d87a99dc79d2ad3a4b) |
| `EnglishAuction.start` of the master: token 2, "Flows Independent #2" | `independentStart-master` | any | 12,282,242 | 1,010,927 | 368,587 | [`0x66506364…`](https://sepolia.etherscan.io/tx/0x66506364095a10a1d841029180ae38d7ab3affd4b056dc3cc90cc4d46379e8a1) |
| The edition sale beside token 2 is opened | `independentOpenEdition-2` | any | 12,282,244 | 845,693 | 320,273 | [`0xbdab2bd8…`](https://sepolia.etherscan.io/tx/0xbdab2bd8036bd9c52f5bc56565ca85ec1c8b88145f3a871e799a7cdc25c902ab) |
| Bidder 1 bids 2 units at step 12 (0.000178 ETH each) | `independent-editionBid-2-1` | bidder1 | 12,282,245 | 313,209 | 128,369 | [`0x384d543b…`](https://sepolia.etherscan.io/tx/0x384d543b6ac8682f0035b6422ca91fd325ed8e32b80318ed3dded922be54592e) |
| Bidder 4 bids 1 unit at step 20 (0.000261 ETH) | `independent-editionBid-2-2` | bidder4 | 12,282,246 | 313,262 | 128,422 | [`0x99ea3c5e…`](https://sepolia.etherscan.io/tx/0x99ea3c5eddca32c7209fbebd07c76e801e415f14af015e08406061b074557bde) |
| Bidder 3 bids 1 unit at step 4 (0.000121 ETH) | `independent-editionBid-2-3` | bidder3 | 12,282,247 | 313,232 | 128,392 | [`0xbf597f39…`](https://sepolia.etherscan.io/tx/0xbf597f39fd1332fa39bc99a64d758989a54fd8d1e89ed730937769fba06e4826) |
| Token 1's record is opened | `independentOpenRecord` | any | 12,282,249 | 728,526 | 205,806 | [`0x87d65e58…`](https://sepolia.etherscan.io/tx/0x87d65e5865ab706ffe622015534ec2895563b606725fd8cb3a1257d80dc1eb0e) |
| Token 2's record is opened | `independentOpenRecord-master` | any | 12,282,250 | 728,922 | 206,202 | [`0x4de81774…`](https://sepolia.etherscan.io/tx/0x4de81774f596cf70cc056678e3e6ba0797b42a74575ecf0ad9ad70a461ed3618) |

1. Both works were started with `EnglishAuction.start` and no bid, by the keeper. The original
   is token 1 and the edition master is token 2 of the artist's 1/1 contract.
2. The keeper opened the master's edition sale in `IndependentEditionAuction`. Three bidders bid.
   At block 12,282,247 the sale read 3 bids, 4 live units and a live result of 4 copies at
   step 4 (0.000121 ETH each).
3. `tokenURI` answered `record_status` `not_open` for both tokens after the starts, so the keeper
   opened both records in `StreamWorkFacts6529`.

| Token | Title | 1/1 sale ID (`EnglishAuction`) | Ends (UTC, 7 December 2026) | `endTime` |
| ---: | --- | --- | --- | ---: |
| 1 | Flows Independent #1 | `21502573709948863093981743638498173682448319065807551559255943124735281909397` | 12:23:24 | 1796646204 |
| 2 | Flows Independent #2 (edition master) | `64106273274285848587206120170519987282362809026754773862075765716185037083125` | 12:23:36 | 1796646216 |

The edition sale of token 2 has ID
`4837773330018452709000556445538772939429289548731792521557620850962047861168` in
`IndependentEditionAuction` and closed at 12:38:36 UTC on 7 December 2026 (`closeAt` 1796647116).

### What these flows left out

No 1/1 sale had a bid when this run ended. The opening bid of every 1/1 sale on r11 is 0.05 ETH
(`EnglishAuction.minimumBid`), and this run kept its whole spend, gas and bids, under 0.05 ETH.
The seven edition bids escrowed 0.002659 ETH, and the run's gas cost about 0.0031 ETH.

## Titled works with on-chain SVG art (6 December 2026)

Later the same day the driver minted seven more works for the product site: five on 6529
Stream and two on the artist's Independent Stream contract. Unlike the works above, each has
its own title, description and artist name, and its art is an SVG file stored whole in
`ContentStore` as the work's primary file. Nothing was settled, cancelled or closed, and no
governance changed.

The works come from two works files,
[`r11-stream.json`](../../script/sepolia/works/r11-stream.json) and
[`r11-independent.json`](../../script/sepolia/works/r11-independent.json). `flows.ps1` takes a
works file with `-Works` ([Works files](../../script/sepolia/works/README.md)).
A label that starts with `r11-stream-` or `r11-independent-` is a transaction planned from that
works file. The driver recorded these labels without the file's name at the time, and they were
renamed in the state file afterwards so that every label in it is unique.
[`make_art.py`](../../script/sepolia/works/make_art.py) drew the seven SVG files in
[`script/sepolia/works/art`](../../script/sepolia/works/art). This is test content: the three
artist names are invented, and the one throwaway artist key signed for every work.

### 6529 Stream: five works, five 1/1 sales and one edition sale

| Step | Label | From | Block | Sepolia gas | Replay at Prague prices | Transaction |
| --- | --- | --- | ---: | ---: | ---: | --- |
| The SVG of "Tidewater" is stored | `r11-stream-writeChunk-media-0` | any | 12,282,326 | 3,259,016 | 491,256 | [`0x4225d11a…`](https://sepolia.etherscan.io/tx/0x4225d11a97b1a2eabf6007ddddf6c0fda50af67fc16129bc10f19fc3b3781da8) |
| and registered | `r11-stream-registerManifest-media-0` | any | 12,282,327 | 580,853 | 146,953 | [`0x6b400e75…`](https://sepolia.etherscan.io/tx/0x6b400e7508898d4b0e044fc5c8990fae09aac49d686e989050c195660979317e) |
| Its record is stored | `r11-stream-writeChunk-record-0` | any | 12,282,328 | 677,810 | 128,802 | [`0x52bdc832…`](https://sepolia.etherscan.io/tx/0x52bdc832bc6531ef604a13252ebff2a7a586a104411fb0524c5ad183fcd6e703) |
| and registered | `r11-stream-registerManifest-record-0` | any | 12,282,329 | 581,870 | 147,970 | [`0x07cadfec…`](https://sepolia.etherscan.io/tx/0x07cadfecda4f852c0b1c429bea8250ee30d6d5f8a57279fa25836463cbaef63d) |
| The SVG of "Meridian Drift" is stored | `r11-stream-writeChunk-media-1` | any | 12,282,330 | 8,254,490 | 1,192,884 | [`0x521432b5…`](https://sepolia.etherscan.io/tx/0x521432b528ffea7ade248a6558fa9428c58fe779476256a1231b05e998180686) |
| and registered | `r11-stream-registerManifest-media-1` | any | 12,282,331 | 580,853 | 146,953 | [`0x919e66e0…`](https://sepolia.etherscan.io/tx/0x919e66e01f5b3fd82bdcd555131cdb28b9cdf7e29f97012db965b36eb2e1f174) |
| Its record is stored | `r11-stream-writeChunk-record-1` | any | 12,282,332 | 631,374 | 122,272 | [`0x0fcb7a12…`](https://sepolia.etherscan.io/tx/0x0fcb7a1287061668b6281e2faba58420a5e01e8c8dfe2f49bfee97128778a331) |
| and registered | `r11-stream-registerManifest-record-1` | any | 12,282,333 | 581,870 | 147,970 | [`0x99bc6ddb…`](https://sepolia.etherscan.io/tx/0x99bc6ddb01943da1824e726ed318fbb7b018c9048068f4994d456b7c0f3b6e58) |
| The SVG of "Loom No. 4" is stored | `r11-stream-writeChunk-media-2` | any | 12,282,334 | 6,617,185 | 962,917 | [`0xd7a58fff…`](https://sepolia.etherscan.io/tx/0xd7a58fff1d70de6894ee102798b5880a4ad5a02024cc8a8eb2479ec4c37c943d) |
| and registered | `r11-stream-registerManifest-media-2` | any | 12,282,335 | 580,853 | 146,953 | [`0xe74595ac…`](https://sepolia.etherscan.io/tx/0xe74595acad9421ab5053a86e7cf505c86d2b02094c6629aecaf7c13aa264a624) |
| Its record is stored | `r11-stream-writeChunk-record-2` | any | 12,282,336 | 671,478 | 127,796 | [`0x7b8febf8…`](https://sepolia.etherscan.io/tx/0x7b8febf82e5d42ded270449d4ee9c3d3af8740a7163804b12ddbde9c03eb423c) |
| and registered | `r11-stream-registerManifest-record-2` | any | 12,282,337 | 581,870 | 147,970 | [`0x29c66ac5…`](https://sepolia.etherscan.io/tx/0x29c66ac52d48cf1250973fead0f7caf25147fb48fd1660567575b9f7ec1a3351) |
| The SVG of "Growth Rings" is stored | `r11-stream-writeChunk-media-3` | any | 12,282,338 | 11,830,934 | 1,695,266 | [`0x23449913…`](https://sepolia.etherscan.io/tx/0x234499136fc3cbb9aecc8334522f0d63ccd5854102a3795d403e2abf59832856) |
| and registered | `r11-stream-registerManifest-media-3` | any | 12,282,339 | 580,853 | 146,953 | [`0x9dc6fbf6…`](https://sepolia.etherscan.io/tx/0x9dc6fbf60031dc1ef9f1a805f41a4ff6530b86cdf995f44648524b2f64c99861) |
| Its record is stored | `r11-stream-writeChunk-record-3` | any | 12,282,340 | 618,874 | 120,418 | [`0x5dfb317a…`](https://sepolia.etherscan.io/tx/0x5dfb317a972daf297e60a1c5e9f9cdc37c26e985b5bab87d2f480aade3efd31a) |
| and registered | `r11-stream-registerManifest-record-3` | any | 12,282,341 | 581,870 | 147,970 | [`0xbc9267d3…`](https://sepolia.etherscan.io/tx/0xbc9267d381f2315ecf1977847634ee1c818e3cb98c9041618224416d87c79de0) |
| The SVG of "Paper Moons" is stored | `r11-stream-writeChunk-media-4` | any | 12,282,342 | 15,779,008 | 2,250,030 | [`0x9e14da07…`](https://sepolia.etherscan.io/tx/0x9e14da07dd37617c545511a7a5af8fa97214f8676bad74d8ea783083cfbca926) |
| and registered | `r11-stream-registerManifest-media-4` | any | 12,282,343 | 580,853 | 146,953 | [`0x9d95dfce…`](https://sepolia.etherscan.io/tx/0x9d95dfcebcc759a09b561d7ea3057613e5742c87aba0e9b0ba06a9196d34ec24) |
| Its record is stored | `r11-stream-writeChunk-record-4` | any | 12,282,344 | 636,000 | 122,908 | [`0x0fe6b7ea…`](https://sepolia.etherscan.io/tx/0x0fe6b7ea5212c43dabce358bc16c1035bb4a8561300833d1394377c8391ab94c) |
| and registered | `r11-stream-registerManifest-record-4` | any | 12,282,345 | 581,858 | 147,958 | [`0x01588e64…`](https://sepolia.etherscan.io/tx/0x01588e64a57d4c6053e9b4690edd84eda606fc2281f009e4060671bf29b0679d) |

| Step | Label | From | Block | Sepolia gas | Replay at Prague prices | Transaction |
| --- | --- | --- | ---: | ---: | ---: | --- |
| The package of five works is registered with the gate's approval | `r11-stream-registerPackage-openGate` | any | 12,282,347 | 284,033 | 112,693 | [`0x2ece9703…`](https://sepolia.etherscan.io/tx/0x2ece9703c6a8a738c03722d363eeb093bdd8644e8c0ebb0ccb098fe116333f0b) |
| The artist's acceptance (relayed) | `r11-stream-acceptPackage` | any | 12,282,348 | 170,217 | 86,897 | [`0x7c2c8033…`](https://sepolia.etherscan.io/tx/0x7c2c80336d885af0ebc13cdf693abec8b9fa3dcc98115879b3b6eb2d68017d17) |
| `SaleStarter.start` of work 0: token 6, "Tidewater" | `r11-stream-saleStarter-0` | any | 12,282,349 | 1,747,960 | 576,700 | [`0xab7119f5…`](https://sepolia.etherscan.io/tx/0xab7119f5787cb4382775ab9d2a0bebbfa0d54e32b771bb8d46fba0ccef42b161) |
| `SaleStarter.start` of work 1, an edition master: token 7, "Meridian Drift" | `r11-stream-saleStarter-1` | any | 12,282,353 | 1,747,659 | 576,399 | [`0x124a2f15…`](https://sepolia.etherscan.io/tx/0x124a2f15a7e73338bdabbf10499ff9303eee0c31e5ba37a94ee9cf21c1a667d4) |
| `SaleStarter.start` of work 2: token 8, "Loom No. 4" | `r11-stream-saleStarter-2` | any | 12,282,354 | 1,747,993 | 576,733 | [`0x6fad2fc7…`](https://sepolia.etherscan.io/tx/0x6fad2fc71b9781896d5cd048f6e45db794f45c6d4cc624f873d511c0aef0f309) |
| `SaleStarter.start` of work 3: token 9, "Growth Rings" | `r11-stream-saleStarter-3` | any | 12,282,355 | 1,747,974 | 576,714 | [`0xadad4a2c…`](https://sepolia.etherscan.io/tx/0xadad4a2cbd629d92306f05545864659f7cb55de3c8178f3e67f49ffeadf6f39b) |
| `SaleStarter.start` of work 4: token 10, "Paper Moons" | `r11-stream-saleStarter-4` | any | 12,282,356 | 1,746,323 | 575,063 | [`0x27b4a634…`](https://sepolia.etherscan.io/tx/0x27b4a634478a9678ea65a2d4165e291b679b73b37dbefcff0e5285ad35aa9e1c) |
| Token 6 is marked complete on-chain | `markOnChainComplete-6` | any | 12,282,351 | 58,996 | 56,296 | [`0x9a58738a…`](https://sepolia.etherscan.io/tx/0x9a58738ad56b62b05cb00ca7d70214c731cb9a433eca73ae163d31b2d42c9e54) |
| Token 7 is marked complete on-chain | `markOnChainComplete-7` | any | 12,282,357 | 58,996 | 56,296 | [`0x6e838c92…`](https://sepolia.etherscan.io/tx/0x6e838c920f4b64933505a1e284692766055b04bdaa5892fdd2e90d234170f9fb) |
| Token 8 is marked complete on-chain | `markOnChainComplete-8` | any | 12,282,358 | 58,996 | 56,296 | [`0xe802e5db…`](https://sepolia.etherscan.io/tx/0xe802e5db0093c86c94b8138c67bd5e49b69d964c34eeb0df3e2ef85e70af89f0) |
| Token 9 is marked complete on-chain | `markOnChainComplete-9` | any | 12,282,359 | 58,996 | 56,296 | [`0x415a0cd8…`](https://sepolia.etherscan.io/tx/0x415a0cd8779a2edafaadedc7fcfa1a2f7e717b74685640578e6593ee50942841) |
| Token 10 is marked complete on-chain | `markOnChainComplete-10` | any | 12,282,360 | 58,996 | 56,296 | [`0x2b9a1d9a…`](https://sepolia.etherscan.io/tx/0x2b9a1d9a241ed332681ca3a5d6bb7da2483e6b01e19ac3a68bdd4f51f6649529) |
| The edition sale beside token 7 is opened | `r11-stream-openEdition-7` | any | 12,282,362 | 697,139 | 260,139 | [`0xe55a839a…`](https://sepolia.etherscan.io/tx/0xe55a839a4773c321cbffb7baa945ca033b634054da0054c79658456f0d51b379) |
| Bidder 1 bids 2 units at step 10 (0.000162 ETH each) | `works-editionBid-7-1` | bidder1 | 12,282,363 | 269,367 | 86,127 | [`0x1e6df53a…`](https://sepolia.etherscan.io/tx/0x1e6df53af0eed15e16c42dd9ee4f78473f21e7075580f0bb31cac033f10121e3) |
| Bidder 3 bids 1 unit at step 18 (0.000237 ETH) | `works-editionBid-7-2` | bidder3 | 12,282,363 | 269,420 | 86,127 | [`0x7d942432…`](https://sepolia.etherscan.io/tx/0x7d9424328e4979cc5a4c257390bb453a900e6f2af08241213be4dc877f5d51f3) |
| Bidder 2 bids 2 units at step 26 (0.000348 ETH each) | `works-editionBid-7-3` | bidder2 | 12,282,364 | 269,420 | 86,180 | [`0xa6c9a225…`](https://sepolia.etherscan.io/tx/0xa6c9a2255636b3adf1d57009c3bece609cff11c92a56658119296fecb82a4931) |
| Bidder 4 bids 1 unit at step 30 (0.000422 ETH) | `works-editionBid-7-4` | bidder4 | 12,282,365 | 171,500 | 69,080 | [`0xf2ccfb2f…`](https://sepolia.etherscan.io/tx/0xf2ccfb2f930c6918d269ed7a5a9f55347f650e19f7058af732ac3968489a5ab2) |

1. The five works are a new package (root
   `0xa9a6227142dd42b56c3b5821a59b52a4f5424dd27ab8c5fc9b24d7f4d7f24fc9`), registered through
   the gate like the first one. The artist's account existed already, so the acceptance cost
   less than the first.
2. Each work was started with `SaleStarter.start` and its own move signed by the artist (move
   nonces 5 to 9). They are tokens 6 to 10 of `Stream6529`, in the English auction's custody,
   with open records. Each sale was set to run 24 hours and had no bid when this run ended.
3. The keeper called `StreamWorkFacts6529.markOnChainComplete` for each token. From then on
   `tokenURI` gives the SVG itself as the `image`, a `data:image/svg+xml;base64,` URI built
   from the stored file.
4. Token 7 is an edition master with no cap. The keeper opened its edition sale in
   `UniformEditionAuction`, and four bidders bid. At block 12,282,365 the sale read 4 bids,
   6 live units and a live result of 6 copies at step 10 (0.000162 ETH each).

| Token | Title | Artist name | 1/1 sale ID (`EnglishAuction`) | Ends (UTC, 7 December 2026) | `endTime` |
| ---: | --- | --- | --- | --- | ---: |
| 6 | Tidewater | Mara Lindqvist | `84202822099954423965474240015150369886428495357124164478367106388738354858176` | 12:47:48 | 1796647668 |
| 7 | Meridian Drift (edition master) | Teo Arkwright | `35977789665866088922204732562221218230281380183241079113505227736625435274694` | 12:48:36 | 1796647716 |
| 8 | Loom No. 4 | Mara Lindqvist | `45974312831134999732454533886973725654634502344323784230214809384581242331263` | 12:48:48 | 1796647728 |
| 9 | Growth Rings | Teo Arkwright | `81489835839275022510872964357531497749278312211085436637784662813931153292738` | 12:49:00 | 1796647740 |
| 10 | Paper Moons | Mara Lindqvist | `19990777572033795254833465798272780501409729279532760165468220490188308646229` | 12:49:12 | 1796647752 |

The edition sale of token 7 has ID
`59440562231668010469212481881403366591550693505685053316675919919385996633985` in
`UniformEditionAuction` and closed at 13:03:36 UTC on 7 December 2026 (`closeAt` 1796648616).

### Independent Stream: two more works, two 1/1 sales and one edition sale

Both works are on the artist's existing 1/1 contract,
`0xa23Fb4781dD3780c509DeE8E51d2480E0674C48B`, and the edition is on its editions contract,
`0x16022d1c783AAa98d1D323e7d914FF4351Cda574`.

| Step | Label | From | Block | Sepolia gas | Replay at Prague prices | Transaction |
| --- | --- | --- | ---: | ---: | ---: | --- |
| The SVG of "Sundial" is stored | `r11-independent-writeChunk-independent-media-work-0` | any | 12,282,368 | 7,715,915 | 1,117,215 | [`0xf2f1bae4…`](https://sepolia.etherscan.io/tx/0xf2f1bae481a9c23c0a95ac8c16ddd847b37d60ab232ebb30f2a60ec7be30086e) |
| and registered | `r11-independent-registerManifest-independent-media-work-0` | any | 12,282,369 | 580,853 | 146,953 | [`0x639a6f62…`](https://sepolia.etherscan.io/tx/0x639a6f6231b64eaa531698590830df979c17648b01e996a8c00fc04cf00923f6) |
| Its record is stored | `r11-independent-writeChunk-independent-record-work-0` | any | 12,282,370 | 625,206 | 121,424 | [`0x3af306d1…`](https://sepolia.etherscan.io/tx/0x3af306d1f66a0709e9c3ee2f541ad1df0891d906f9fc1a0afe3a600844379f31) |
| and registered | `r11-independent-registerManifest-independent-record-work-0` | any | 12,282,371 | 581,858 | 147,958 | [`0x8a369a30…`](https://sepolia.etherscan.io/tx/0x8a369a30fa79814a93d1d90c54b3c862a2de7ca65d48bb9511fa3f8e3bc3a43b) |
| The artist approves the original (royalty 5%) | `r11-independent-independentApproveItem-work-0` | artist | 12,282,372 | 151,326 | 68,506 | [`0xfebd253f…`](https://sepolia.etherscan.io/tx/0xfebd253fd54657f335d6e14d075fe51ec58122b7c3066b0726d4a9a82620fe51) |
| `EnglishAuction.start` of the original: token 3, "Sundial" | `r11-independent-independentStart-work-0` | any | 12,282,373 | 1,002,686 | 360,346 | [`0x0efcdb45…`](https://sepolia.etherscan.io/tx/0x0efcdb45cc24b3c0330868be68c418b293a8bda7a669859d9da959bfc87c6192) |
| The SVG of "Interference" is stored | `r11-independent-writeChunk-independent-media-work-1` | any | 12,282,374 | 2,237,598 | 347,764 | [`0xf52d30f6…`](https://sepolia.etherscan.io/tx/0xf52d30f6336a97bef387ce3ea62c6e4024b8fabc7bfc71d87d14f6957bc3a7f3) |
| and registered | `r11-independent-registerManifest-independent-media-work-1` | any | 12,282,375 | 580,841 | 146,941 | [`0x3d672f1a…`](https://sepolia.etherscan.io/tx/0x3d672f1ae4334c872fb54cf2330432475c751cfa55a0f701576a6f0084ad3e0d) |
| Its record is stored | `r11-independent-writeChunk-independent-record-work-1` | any | 12,282,376 | 648,336 | 124,604 | [`0xe0a553f3…`](https://sepolia.etherscan.io/tx/0xe0a553f3bc8adc70fba2f5a0ed008cf647d4087c1de1c8d849d0425f431c0b63) |
| and registered | `r11-independent-registerManifest-independent-record-work-1` | any | 12,282,377 | 581,846 | 147,946 | [`0xe192096a…`](https://sepolia.etherscan.io/tx/0xe192096a9d656803c736696aaec9f8bbf41f1f5c030eefa80a83ca8a51580d52) |
| The artist approves the edition master (royalty 5%) | `r11-independent-independentApproveItem-work-1` | artist | 12,282,378 | 151,326 | 68,506 | [`0xb3596259…`](https://sepolia.etherscan.io/tx/0xb3596259cc09bfab559babbaf08d7d03ffffe2330ef142316c7bf7d41b08474d) |
| `EnglishAuction.start` of the edition master: token 4, "Interference" | `r11-independent-independentStart-work-1` | any | 12,282,379 | 1,010,903 | 368,563 | [`0x93f0b684…`](https://sepolia.etherscan.io/tx/0x93f0b68447aea7cbf473b5b047ac9fd753f05d46a573584098df9e475117e890) |
| The edition sale beside token 4 is opened | `r11-independent-independentOpenEdition-4` | any | 12,282,381 | 845,693 | 320,273 | [`0xd787faf2…`](https://sepolia.etherscan.io/tx/0xd787faf24796896c2b0dc6110daf32a86e6258d33b318d3e5c6c821785026bab) |
| Token 3's record is opened | `r11-independent-independentOpenRecord-work-0` | any | 12,282,382 | 728,526 | 205,806 | [`0xe8611425…`](https://sepolia.etherscan.io/tx/0xe86114255bfbda117f1ea776f6e91c57e37b4d487ef6037f0973268dec2966f2) |
| Token 4's record is opened | `r11-independent-independentOpenRecord-work-1` | any | 12,282,383 | 728,898 | 206,178 | [`0x42228e91…`](https://sepolia.etherscan.io/tx/0x42228e91616c7599a553702194b89383940825483e4311e8a759d32543c03f5c) |
| Token 3 is marked complete on-chain | `markOnChainComplete-3` | any | 12,282,384 | 58,952 | 56,252 | [`0x1910d564…`](https://sepolia.etherscan.io/tx/0x1910d5646ab1a9834ae9498656cf93fd3ff797365fe6ebca067cfb201b1fc396) |
| Token 4 is marked complete on-chain | `markOnChainComplete-4` | any | 12,282,385 | 58,952 | 56,252 | [`0xc4a36745…`](https://sepolia.etherscan.io/tx/0xc4a3674528dd910d4b29b35706504ceb7c76fd4f08db3d4a028f1f749023e9ca) |
| Bidder 2 bids 2 units at step 14 (0.000196 ETH each) | `works-independent-editionBid-4-1` | bidder2 | 12,282,387 | 313,221 | 128,381 | [`0xb3cc0ea9…`](https://sepolia.etherscan.io/tx/0xb3cc0ea956dd0d7c1cf9da0e4bc13f95dda68b188cb6ee64df59e69ce90186c9) |
| Bidder 4 bids 1 unit at step 22 (0.000287 ETH) | `works-independent-editionBid-4-2` | bidder4 | 12,282,388 | 313,274 | 128,434 | [`0x255dad3a…`](https://sepolia.etherscan.io/tx/0x255dad3a4b2c8e70834cf2deacd7664eabca2ad735b7e6092ac11b926314791c) |
| Bidder 1 bids 1 unit at step 6 (0.000133 ETH) | `works-independent-editionBid-4-3` | bidder1 | 12,282,389 | 313,244 | 128,404 | [`0x45f001e6…`](https://sepolia.etherscan.io/tx/0x45f001e64f0d55b9890698783571c226848e7897647db0b05e499f4434d49b1d) |

1. The artist approved each work for one mint, and the keeper started both with
   `EnglishAuction.start` and no bid. "Sundial" is token 3 and "Interference", the edition
   master, is token 4.
2. The keeper opened both records and marked both tokens complete on-chain, so `tokenURI`
   gives each SVG as the `image`.
3. The keeper opened the edition sale of token 4 in `IndependentEditionAuction`, and three
   bidders bid. At block 12,282,389 the sale read 3 bids, 4 live units and a live result of
   4 copies at step 6 (0.000133 ETH each).

| Token | Title | Artist name | 1/1 sale ID (`EnglishAuction`) | Ends (UTC, 7 December 2026) | `endTime` |
| ---: | --- | --- | --- | --- | ---: |
| 3 | Sundial | Odile Ferran | `17593633098757085292375649956881757858721076741506077660982175861339030463575` | 12:52:48 | 1796647968 |
| 4 | Interference (edition master) | Odile Ferran | `23835836482987654792085175865094881631108591774178959487960025288470275516748` | 12:54:12 | 1796648052 |

The edition sale of token 4 has ID
`96818666337911633248095619027895660373814506084003931440886404705195265741736` in
`IndependentEditionAuction` and closed at 13:09:12 UTC on 7 December 2026 (`closeAt`
1796648952).

### What was checked, and what it cost

After the last transaction, `tokenURI` of each of the seven tokens was read and decoded. Each
gave the title, the description and the artist name of its works file, no `record_status`, and
an `image` whose decoded bytes equal the committed SVG file, whose SHA-256 is the token's
`content_hash`.

No 1/1 sale had a bid when this run ended. The seven edition bids escrowed 0.002491 ETH, and
the 57 transactions used 85,183,211 gas, which cost about 0.0043 ETH.

## The later bids and the settlements (6 and 7 December 2026)

After the titled works r11 received one 1/1 bid and two more edition bids. Every sale then
ended on 7 December 2026, and the reference keeper settled each one. No governance changed.
In the table, a token or an edition with no contract named is on `Stream6529` or
`StreamEditions6529`.

| Step | Label | From | Block | Sepolia gas | Replay at Prague prices | Transaction |
| --- | --- | --- | ---: | ---: | ---: | --- |
| Bidder 1 bids 0.05 ETH on token 6, "Tidewater" | `works-bid-6-tidewater` | bidder1 | 12,283,387 | 151,693 | 63,273 | [`0x924a9236…`](https://sepolia.etherscan.io/tx/0x924a923697e5a5c2f2d6c6cb648b191f6753472a69b9df92e1617d419d938bb8) |
| Token 2 is marked complete on-chain | `keeper-markOnChainComplete-stream-2` | keeper.py | 12,284,514 | 58,996 | 56,296 | [`0xbe45752d…`](https://sepolia.etherscan.io/tx/0xbe45752de4c9a2eaf5cbc5d263f244afc534a75420d6bacb8944b1d4a49f9993) |
| Token 3 is marked complete on-chain | `keeper-markOnChainComplete-stream-3` | keeper.py | 12,284,515 | 58,996 | 56,296 | [`0x64f311c0…`](https://sepolia.etherscan.io/tx/0x64f311c0789f00d5035abc1e8fd2aa5474929ba0896081b66292d704370d262e) |
| The frontend wallet bids 1 unit of edition 7 at step 10 (0.000162 ETH) | `frontend-editionBid-7-5` | frontend | 12,286,339 | 171,479 | 69,059 | [`0x4469e0e9…`](https://sepolia.etherscan.io/tx/0x4469e0e9df8349cc9833ce1f885b02dc56fcb3d94fffdcae36c2b88f89eb401a) |
| The frontend wallet bids 1 more unit of edition 7 at step 10 (0.000162 ETH) | `frontend-editionBid-7-6` | frontend | 12,286,342 | 171,479 | 69,059 | [`0x8182e67c…`](https://sepolia.etherscan.io/tx/0x8182e67c221a67ba7d121f0dd02f889d75d56f3b9ae06a9336b63468e94cca19) |
| `EnglishAuction.settle` of token 1: no bid, to the museum vault | `keeper-settle-1-unbid` | keeper.py | 12,288,610 | 220,211 | 108,391 | [`0xe1e689da…`](https://sepolia.etherscan.io/tx/0xe1e689da919a1f3cc06e937114c9b24e7d86c2215141fc60c393a90247f07e17) |
| `EnglishAuction.settle` of token 2: no bid, to the museum vault | `keeper-settle-2-unbid` | keeper.py | 12,288,632 | 122,291 | 91,291 | [`0xee4e0870…`](https://sepolia.etherscan.io/tx/0xee4e08701f789b9f29a1f1852e75d2222ce043f143bf9882c6717c890fde3135) |
| `EnglishAuction.settle` of token 3: no bid, to the museum vault | `keeper-settle-3-unbid` | keeper.py | 12,288,633 | 122,291 | 91,291 | [`0x34922b4c…`](https://sepolia.etherscan.io/tx/0x34922b4cc0a07566feb048ffdc207fbfe021144a15ffaa91f955e542de8090d9) |
| `EnglishAuction.settle` of token 4, an edition master: no bid, to the museum vault | `keeper-settle-4-unbid` | keeper.py | 12,288,634 | 122,291 | 91,291 | [`0x31243a26…`](https://sepolia.etherscan.io/tx/0x31243a26e57c9a8536c91bb6d52ad7cad31b9301a49be6e64dd17a16eab5dce9) |
| `EnglishAuction.settle` of token 5: no bid, to the museum vault | `keeper-settle-5-unbid` | keeper.py | 12,288,635 | 122,291 | 91,291 | [`0x0192225a…`](https://sepolia.etherscan.io/tx/0x0192225a5d57572bedacf8e994986a96a7f8b00c0883dab7baa0405aeef938ab) |
| `EnglishAuction.settle` of Independent Stream token 1: no bid, the token stays in the auction | `keeper-settle-independent-1-unbid` | keeper.py | 12,288,654 | 81,318 | 78,918 | [`0x0289603c…`](https://sepolia.etherscan.io/tx/0x0289603cc3a13bd09dbc924474135509cea565310793b742f9ddaeac5b25aa49) |
| `EnglishAuction.settle` of Independent Stream token 2, an edition master: no bid, the token stays in the auction | `keeper-settle-independent-2-unbid` | keeper.py | 12,288,655 | 81,306 | 78,906 | [`0x1af13217…`](https://sepolia.etherscan.io/tx/0x1af1321788650f8c42063763bf9e275027b2ef66fbe844a94056797bda4dd393) |
| `UniformEditionAuction.settle` of edition 4: 4 copies clear at step 24 (0.000316 ETH each) | `keeper-editionSettle-4` | keeper.py | 12,288,703 | 256,848 | 153,328 | [`0x24532aac…`](https://sepolia.etherscan.io/tx/0x24532aac6e6209995381a6f2ba46f55f5f3aae2ba2e2706e5b7823a642e368d1) |
| `IndependentEditionAuction.settle` of Independent Stream edition 2: 4 copies clear at step 4 (0.000121 ETH each) | `keeper-editionSettle-independent-2` | keeper.py | 12,288,725 | 299,737 | 195,417 | [`0x210ae716…`](https://sepolia.etherscan.io/tx/0x210ae716a987da2b345075a90d136727e7742134e6f3fbf1057a6b04f91e4685) |
| `EnglishAuction.settle` of token 6: sold to bidder 1 for 0.05 ETH | `keeper-settle-6-sold` | keeper.py | 12,288,769 | 254,806 | 137,186 | [`0x3d01c3dc…`](https://sepolia.etherscan.io/tx/0x3d01c3dc86fb9a431595758321656230cd07e54d05aed4ffe227d39f092f11d1) |
| `EnglishAuction.settle` of token 7, an edition master: no bid, to the museum vault | `keeper-settle-7-unbid` | keeper.py | 12,288,770 | 122,291 | 91,291 | [`0xb59202d6…`](https://sepolia.etherscan.io/tx/0xb59202d6402e34a4bbbfae009f866ab0869e9de30a719bb340129d8008912dcb) |
| `EnglishAuction.settle` of token 8: no bid, to the museum vault | `keeper-settle-8-unbid` | keeper.py | 12,288,772 | 122,291 | 91,291 | [`0xf431b2f7…`](https://sepolia.etherscan.io/tx/0xf431b2f7317a765bf18bd0950a84082fe52635246d6cc699fa9ab8c9c6af0639) |
| `EnglishAuction.settle` of token 9: no bid, to the museum vault | `keeper-settle-9-unbid` | keeper.py | 12,288,773 | 122,291 | 91,291 | [`0x53c71b3c…`](https://sepolia.etherscan.io/tx/0x53c71b3ce19be6ce47b9bc6ee4da8e5b48f8ed34a29fb9a9f6460f6f29909d4d) |
| `EnglishAuction.settle` of token 10: no bid, to the museum vault | `keeper-settle-10-unbid` | keeper.py | 12,288,774 | 110,675 | 86,491 | [`0xe078b7e8…`](https://sepolia.etherscan.io/tx/0xe078b7e877db0a85a0ede7d26d29f5d154b3710e465cb3ba9c0bae59a2de3677) |
| `EnglishAuction.settle` of Independent Stream token 3: no bid, the token stays in the auction | `keeper-settle-independent-3-unbid` | keeper.py | 12,288,792 | 81,318 | 78,918 | [`0x93e9ab20…`](https://sepolia.etherscan.io/tx/0x93e9ab201aa074a9fa12e99e9f8cfa740243be068e6de259e9858f0f9562b67d) |
| `EnglishAuction.settle` of Independent Stream token 4, an edition master: no bid, the token stays in the auction | `keeper-settle-independent-4-unbid` | keeper.py | 12,288,817 | 81,318 | 78,918 | [`0xf2c93aad…`](https://sepolia.etherscan.io/tx/0xf2c93aad6367a727979b171f717f9ea04d97ba5455ba0288f5acb78ec1a8346c) |
| `UniformEditionAuction.settle` of edition 7: 8 copies clear at step 10 (0.000162 ETH each) | `keeper-editionSettle-7` | keeper.py | 12,288,842 | 254,037 | 150,517 | [`0x0233eb38…`](https://sepolia.etherscan.io/tx/0x0233eb3818ce9d217b6a88b15d84ca6c74ac1ba88f656ee25ea4a2e8f36cc4b8) |
| `IndependentEditionAuction.settle` of Independent Stream edition 4: 4 copies clear at step 6 (0.000133 ETH each) | `keeper-editionSettle-independent-4` | keeper.py | 12,288,889 | 299,749 | 195,429 | [`0x9ad86c64…`](https://sepolia.etherscan.io/tx/0x9ad86c6400317c29183a3b280f65335bf80d43f1fd06aba97368918b261026b3) |

1. Bidder 1 bid 0.05 ETH, the opening bid, on token 6 at 16:38:00 UTC on 6 December 2026. The
   bid came more than 15 minutes before the sale's end, so the end stayed at 12:47:48 UTC on
   7 December. It is the only 1/1 bid on r11.
2. At 20:51 UTC on 6 December the keeper marked tokens 2 and 3 of `Stream6529` complete
   on-chain. `ContentStore.isComplete` answers true for the media file of each. Tokens 1, 4
   and 5 stay unmarked: their media files are registered and not stored (`isComplete` answers
   false), and the keeper skips such a file.
3. The frontend wallet bid for one copy of edition 7 at step 10 twice, at 03:39:00 and
   03:39:48 UTC on 7 December 2026. They are bids 5 and 6 of that sale, and the wallet's only
   two transactions. The operator reports that it placed both through the 6529.io test
   frontend; the chain shows the two calls and their sender. The deployer key sent the wallet
   0.03 ETH in block 12,286,307
   ([`0xc163a75e…`](https://sepolia.etherscan.io/tx/0xc163a75e39701a62fccd5bc1ce769227c0cfa80c75f8d74a3fd9c61ccc6cd474)).
   That transfer calls no contract of r11 and is not in the table.
4. The keeper ran every 5 minutes with the keeper key. On 7 December it sent the 18
   settlements between 12:13:48 and 13:14:00 UTC, each within 5 minutes of its sale's end or
   close. With the two marks they are the keeper key's 20 transactions of nonces 508 to 527.

### The 1/1 sales

At block 12,310,227 (17:07:12 UTC on 10 December 2026) `EnglishAuction.auction` reads state
`SETTLED` for all fourteen sales.

| Contract | Token | Title | Outcome | `ownerOf` at block 12,310,227 |
| --- | ---: | --- | --- | --- |
| `Stream6529` | 1 | r1 flows #3 | Unsold: no bid | `MuseumVault` |
| `Stream6529` | 2 | r1 flows #0 | Unsold: no bid | `MuseumVault` |
| `Stream6529` | 3 | r1 flows #1 | Unsold: no bid | `MuseumVault` |
| `Stream6529` | 4 | r1 flows #5 (edition master) | Unsold: no bid | `MuseumVault` |
| `Stream6529` | 5 | r1 flows #2 | Unsold: no bid | `MuseumVault` |
| `Stream6529` | 6 | Tidewater | Sold to bidder 1 for 0.05 ETH | Bidder 1 |
| `Stream6529` | 7 | Meridian Drift (edition master) | Unsold: no bid | `MuseumVault` |
| `Stream6529` | 8 | Loom No. 4 | Unsold: no bid | `MuseumVault` |
| `Stream6529` | 9 | Growth Rings | Unsold: no bid | `MuseumVault` |
| `Stream6529` | 10 | Paper Moons | Unsold: no bid | `MuseumVault` |
| The artist's Independent Stream contract | 1 | Flows Independent #1 | No bid: the token stays in the sale contract | `EnglishAuction` |
| The artist's Independent Stream contract | 2 | Flows Independent #2 (edition master) | No bid: the token stays in the sale contract | `EnglishAuction` |
| The artist's Independent Stream contract | 3 | Sundial | No bid: the token stays in the sale contract | `EnglishAuction` |
| The artist's Independent Stream contract | 4 | Interference (edition master) | No bid: the token stays in the sale contract | `EnglishAuction` |

1. Token 6 sold for its one bid. `SaleSettled` reports a price of 0.05 ETH, 0.0375 ETH to the
   seller and a fee of 0.0125 ETH. `Stream6529` logged `PrimarySale` with outcome `SOLD`, and
   the auction transferred the token to bidder 1,
   `0x87c149588aDd6f7cAe0a851EaE23B8eb44187c95`.
2. The nine other 6529 Stream sales had no bid. `Stream6529` logged `PrimarySale` with outcome
   `UNSOLD` for each, and the auction transferred each token to `MuseumVault`,
   `0x3bDb2171124F72D1290A3C4D1A4eb391Bc037Eb4`. The vault has forwarded none of them.
3. The four Independent Stream sales had no bid. `SaleSettled` names no buyer and the auction
   itself as the recipient, and no token moved. `workOf` reads outcome `NONE` for each token.
   `EnglishAuction.restart` offers such a work again, and nobody has called it.

### The edition sales

| Edition | Sale contract | Bids | Units bid | Copies cleared | Step | Price per copy | Revenue | To the seller | To the network |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 4 of `StreamEditions6529` ("r1 flows #5") | `UniformEditionAuction` | 4 | 7 | 4 | 24 | 0.000316 ETH | 0.001264 ETH | 0.000948 ETH | 0.000316 ETH |
| 7 of `StreamEditions6529` ("Meridian Drift") | `UniformEditionAuction` | 6 | 8 | 8 | 10 | 0.000162 ETH | 0.001296 ETH | 0.000972 ETH | 0.000324 ETH |
| 2 of the artist's editions contract ("Flows Independent #2") | `IndependentEditionAuction` | 3 | 4 | 4 | 4 | 0.000121 ETH | 0.000484 ETH | 0.0004356 ETH | 0.0000484 ETH |
| 4 of the artist's editions contract ("Interference") | `IndependentEditionAuction` | 3 | 4 | 4 | 6 | 0.000133 ETH | 0.000532 ETH | 0.0004788 ETH | 0.0000532 ETH |

1. Each settlement cleared the sale (`AuctionCleared`), sealed the edition's supply at the
   cleared count (`EditionSupplySealed`) and paid the seller and the network. All four sales
   read status `SETTLED`. No edition had a cap, and no result was rationed.
2. `bidOutcome` is final for all sixteen bids. Edition 4 of `StreamEditions6529` cleared 4 of
   the 7 units bid: bidder 4 won 3 copies and bidder 1 won 1. The bids of bidders 2 and 3,
   below step 24, won nothing. In the three other sales every bid won every unit it asked
   for. The frontend wallet's two bids won one copy each of edition 7.
3. **No copy has been claimed.** No sale has a `BidClaimed` log, `editionOf` reads `minted` 0
   for all four editions, and each bidder's balance is 0. The 20 copies are minted when their
   bids are claimed.
4. `UniformEditionAuction` still holds 0.001364 ETH and `IndependentEditionAuction`
   0.000534 ETH. The two amounts equal the refunds `bidOutcome` reports: the whole escrow of
   the two bids that won nothing, and the escrow above the clearing price of eight winning
   bids.

### Where the proceeds are

The sales raised 0.053576 ETH: 0.05 ETH for token 6 and 0.003576 ETH for the 20 edition
copies. Each settlement paid the seller's share to the artist's seller vault,
[`0x67e18df86412981Fc5Da48D82F3766AB96Aa5b40`](https://sepolia.etherscan.io/address/0x67e18df86412981Fc5Da48D82F3766AB96Aa5b40),
and the network's share to `FeeRecipientVault`,
[`0x5372AE56848aB944DBE0ecc3B70d7519c322D134`](https://sepolia.etherscan.io/address/0x5372AE56848aB944DBE0ecc3B70d7519c322D134).
The network's share was 25% of each 6529 Stream sale and 10% of each Independent Stream
edition sale.

At block 12,310,227 the seller vault holds 0.0403344 ETH and the fee vault 0.0132416 ETH, the
whole of every share paid to them. Both balances were 0 at block 12,288,609, the block before
the first settlement. The split ledger reads `totalReleased` 0 for the seller vault, and the
balance of `EnglishAuction` is 0.

## Totals

The tables hold 155 transactions, which used 232,509,458 gas on Sepolia. The 37 deployment
transactions are counted in the
[Sepolia README](README.md#sepolia-r11-6-december-2026-earlier-instance-with-an-open-gate).

| Part | Transactions | Sepolia gas |
| --- | ---: | ---: |
| The gate, the first work and the uploads | 44 | 82,705,507 |
| The later works and sales | 31 | 61,130,737 |
| The titled works | 57 | 85,183,211 |
| The later bids and the settlements | 23 | 3,490,003 |

From block 12,282,074 to block 12,310,227, every log of r11's 35 contracts, the gate, the
artist's two contracts and the three split vaults belongs to a transaction in these tables.
Blockscout's index of Sepolia lists no other transaction sent to any of those addresses in
that range, failed ones included. The two sources show no transaction to r11 from a wallet
outside this record.

## What r11 does not show

r11's record ends at settlement. One path reached its end: token 6 was minted, sold and
delivered to its buyer. The proceeds stop in the seller vault and the network fee vault, and
no payee has been paid from either. At block 12,310,227 r11 has run none of these:

- a release from a split vault, or a forward from the network fee vault or the museum vault;
- an edition claim: no copy is minted, and the refunds are still in the two edition auctions;
- a second bid on a 1/1, so no outbid bidder, no credit and no anti-snipe extension;
- a restart of an unsold Independent Stream work;
- a dispute: no pause, no bid withdrawal and no cancel;
- a finalized record: `factsOf` reads `finalized` false for all fourteen works;
- a VRF request;
- a royalty payment or a transfer after a sale: both royalty vaults hold nothing, and bidder 1
  still holds token 6;
- a step behind a long wait, such as `expireCredit`, `forfeit`, `rescue` or `rebind`;
- a governance change after the gate's two grants.

The gate still holds `CURATION_SIGNER` and `PLATFORM`. The revocation that closes it
(`flows.ps1 -Step gateRevoke`) was not sent.

A local fork of Sepolia ran the deployment, the Safe's three calls, the gate and the first
curated start before the broadcast. The later flows were not rehearsed on a fork.
[r7's flows](flows-r7.md) show an edition claim, a release, a forward, a dispute and a
finalized record, on the code of `5de6abaa`.
