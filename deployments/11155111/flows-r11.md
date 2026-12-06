# Sepolia r11: the open gate, and one work taken through it (6 December 2026)

On 6 December 2026 a test-only contract,
[`SepoliaOpenGate`](../../script/sepolia/SepoliaOpenGate.sol), opened r11 to any wallet, and one
curated work went through it to a started sale. r11 is the current Sepolia instance of the plain
permanent core ([ADR 0010](../../docs/adr/0010-plain-permanent-core.md)). It runs `main` at
`aa6fa59b` with every launch default, so its 1/1 English auction runs 24 hours. Its addresses
are in [`core-1796556948.json`](core-1796556948.json) and its deployment is recorded in the
[Sepolia README](README.md#sepolia-r11-6-december-2026-current-instance-with-an-open-gate).
r10 ran the same flows with a 1-hour auction ([flows-r10.md](flows-r10.md)).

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
column names two keys:

- `any` is the keeper key, `0xc355996C5BB53121680Cea79A7290eB816487D50`, which holds no role.
- `artist` is the throwaway artist key of r5 to r10,
  `0x111Cb972e6734feA580D403555a2a0ed4Cd3Ae1B`.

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

## Totals and what did not run

The two tables hold 44 transactions, which used 82,705,507 gas on Sepolia. The 37 deployment
transactions are counted in the
[Sepolia README](README.md#sepolia-r11-6-december-2026-current-instance-with-an-open-gate).

r11 ran no bid, settlement, edition sale, Independent Stream sale, VRF work, dispute or
finalized record. A local fork of Sepolia ran the deployment, the Safe's three calls, the gate and
this same curated start before the broadcast. The sale of token 1 was left running
with no bid, and any account can settle it after its end. The revocation that closes the gate
(`flows.ps1 -Step gateRevoke`) was not sent.
