# Sepolia r11: the open gate, the works taken through it and the live sales (6 December 2026)

On 6 December 2026 a test-only contract,
[`SepoliaOpenGate`](../../script/sepolia/SepoliaOpenGate.sol), opened r11 to any wallet, and one
curated work went through it to a started sale. r11 is the current Sepolia instance of the plain
permanent core ([ADR 0010](../../docs/adr/0010-plain-permanent-core.md)). It runs `main` at
`aa6fa59b` with every launch default, so its 1/1 English auction runs 24 hours. Its addresses
are in [`core-1796556948.json`](core-1796556948.json) and its deployment is recorded in the
[Sepolia README](README.md#sepolia-r11-6-december-2026-current-instance-with-an-open-gate).
r10 ran the gate and the first work with a 1-hour auction ([flows-r10.md](flows-r10.md)).
Later the same day four more 6529 Stream works, an artist's Independent Stream contracts, two
edition sales and seven edition bids followed
([More works and live sales](#more-works-and-live-sales-6-december-2026-after-the-smoke)).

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
one with `cast send` and kept the state file, [`flows/r11.json`](flows/r11.json). The From
column names these keys:

- `any` is the keeper key, `0xc355996C5BB53121680Cea79A7290eB816487D50`, which holds no role.
- `artist` is the throwaway artist key of r5 to r10,
  `0x111Cb972e6734feA580D403555a2a0ed4Cd3Ae1B`.
- `bidder1` to `bidder4` are the throwaway bidder keys of r5 to r8:
  `0x87c149588aDd6f7cAe0a851EaE23B8eb44187c95`, `0x01e876C194a523faf9d2edFD0132cdA762e01A33`,
  `0x74246c6CDe014636f8FC10F53dDabf780F05e79a` and `0x66dBd0eaeeAF88cC22b66bC95a927a6179B55289`.
  They sent only the edition bids of the later flows.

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
   `Stream6529`, in the English auction's custody, with open records. Each sale runs 24 hours
   and has no bid.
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
`UniformEditionAuction` and closes at 12:32:24 UTC on 7 December 2026 (`closeAt` 1796646744).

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
`IndependentEditionAuction` and closes at 12:38:36 UTC on 7 December 2026 (`closeAt` 1796647116).

### What these flows left out

No 1/1 sale has a bid. The opening bid of every 1/1 sale on r11 is 0.05 ETH
(`EnglishAuction.minimumBid`), and this run kept its whole spend, gas and bids, under 0.05 ETH.
The seven edition bids escrow 0.002659 ETH, and the run's gas cost about 0.0031 ETH.

## Totals and what did not run

The tables hold 75 transactions, which used 143,836,244 gas on Sepolia: 44 for the gate, the
first work and the uploads (82,705,507 gas) and 31 for the later works and sales
(61,130,737 gas). The 37 deployment transactions are counted in the
[Sepolia README](README.md#sepolia-r11-6-december-2026-current-instance-with-an-open-gate).

r11 ran no 1/1 bid, settlement, claim, release, restart, VRF work, dispute or finalized record.
A local fork of Sepolia ran the deployment, the Safe's three calls, the gate and the first
curated start before the broadcast. The later flows were not rehearsed on a fork. Seven 1/1
sales and two edition sales were left running, and any account can settle each after its end.
The revocation that closes the gate (`flows.ps1 -Step gateRevoke`) was not sent.
