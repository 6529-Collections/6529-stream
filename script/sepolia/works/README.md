# Works files for the Sepolia flows

A works file gives [`flows.ps1`](../flows.ps1) titled works to mint on a Sepolia test instance in place of the driver's built-in ones ("r1 flows #3" and the like). The built-in works measure gas. The works here are for a test instance that people look at, such as the one behind a product site.

Everything in this folder is test content for Sepolia. The creator names are invented, and the drawings are made by the script in this folder.

## The file

```json
{
  "works": [
    {
      "title": "Tidewater",
      "artist": "Mara Lindqvist",
      "year": 2026,
      "description": "Seven ridges under a low sun.",
      "media": "script/sepolia/works/art/tidewater.svg",
      "edition": false
    }
  ]
}
```

- `title`, the historical `artist` record key and `description` go into the work's descriptive record as they are. They must not hold a double quote, a backslash or a control character. The planner stops if one does.
- `year` is a whole number.
- `media` is the path of an SVG file inside the repository, from its root. The file is stored whole in the content store as the work's primary file. Keep it under 14,500 bytes, so that its upload fits the one `cast send` that `flows.ps1` can make on Windows.
- `edition` is `true` for an edition master, whose edition has no cap, and `false` for an original.
- Optional `primaryNetworkShare` is an unsigned 32-bit integer out of 100,000. Its presence signs the share into the item as `abi.encode(keccak256("6529STREAM_PRIMARY_TERMS_V1"), uint32 share, bytes(""))`. An omitted member leaves the historical empty sale parameters and legacy share. The curated range begins at 25,000. The Independent range begins at 10,000. Both end at 100,000. The contracts reject a signed value outside the applicable range.

A file for a creator's Independent Stream contracts can also name the two contracts. The `contracts` member is optional, and so is each of its four members:

```json
{
  "contracts": {
    "name": "Odile Ferran",
    "symbol": "FERRAN",
    "editionsName": "Odile Ferran Editions",
    "editionsSymbol": "FERRANED"
  },
  "works": []
}
```

`independentDeploy` gives the 1/1 contract `name` and `symbol`, and `independentEditionsDeploy` gives the editions contract `editionsName` and `editionsSymbol`. Each is printable ASCII with no double quote and no backslash. A member the file leaves out keeps the driver's built-in text: "Flows Independent" (`FLOWSIND`) and "Flows Independent Editions" (`FLOWSINDED`). Pass `-Works` to both deploy steps, or the contracts get the built-in names.

## Using it

Pass `-Works <file>` to every step that acts on the file's works:

```powershell
$w = 'script/sepolia/works/r11-stream.json'
./flows.ps1 ... -Step content -Works $w                 # uploads each work's media and record
./flows.ps1 ... -Step gatePackage -Works $w             # or `package`, with a curation signer
./flows.ps1 ... -Step starter -Index 1 -Works $w        # starts the 1/1 sale of work 1
./flows.ps1 ... -Step openEdition -Index 1 -TokenId <id> -Works $w
./flows.ps1 ... -Step sync -TokenId <id>                # the renderer then serves the SVG on-chain
```

The curated package is the file's works in order, so `-Index` counts from 0 in the file. A different file, or the same file after an edit, is a different package with its own root.

The file's name, without `.json`, keeps a run's records apart. It goes before the label of every transaction planned with `-Works` (`r11-stream-saleStarter-0`), and the state file keeps the package's root under `root-<name>`. One state file holds one package per name. If a file is edited after its package was registered, `package` and `gatePackage` stop before they send anything. Give the edited file a new name. A file with no works also stops the driver.

For a creator's Independent Stream contract, `-Work` is the index of a work of the file, from 0:

```powershell
$w = 'script/sepolia/works/r11-independent.json'
./flows.ps1 ... -Step independentDeploy -Works $w   # when the file names the contracts
./flows.ps1 ... -Step independentEditionsDeploy -Token <token> -Works $w
./flows.ps1 ... -Step independentContent -Works $w -Work 1
./flows.ps1 ... -Step independentList -Token <token> -Works $w -Work 1
./flows.ps1 ... -Step independentStartNoBid -Token <token> -Works $w -Work 1
./flows.ps1 ... -Step independentOpenEdition -Editions <editions> -TokenId <id> -Works $w -Work 1
./flows.ps1 ... -Step independentOpenRecord -Token <token> -TokenId <id> -Works $w -Work 1
./flows.ps1 ... -Step sync -Token <token> -TokenId <id>
```

The steps that take only a token ID (`bid`, `editionBid`, `settle`, `sync` and the state readers) need no `-Works`.

`flows.ps1` reads the file and passes each work to [`Flows.s.sol`](../Flows.s.sol) in an environment variable, with the SVG's text in place of its path. `forge` reads no file for it, so its file permissions in `foundry.toml` stay as they are.

The r14 files each contain four distinct edition masters: a legacy item, a signed default share, a signed 70% network share and a signed 100% network share. Open each edition with its master's original item. To rehearse a changed signed item after mint, use `tamperedOpenEdition` with `-Index`, `-TokenId`, `-Share` and `-ExpectRevert`, or `tamperedIndependentOpenEdition` with `-Editions`, `-TokenId`, `-Work`, `-Share` and `-ExpectRevert`. These steps change only planned calldata. The recorded master keeps its original item hash.

## The files here

| File | Used for |
| --- | --- |
| [`r11-stream.json`](r11-stream.json) | Five 6529 Stream works on Sepolia r11 |
| [`r11-independent.json`](r11-independent.json) | Two works on the artist's Independent Stream contract on r11 |
| [`r12-stream.json`](r12-stream.json) | Ten 6529 Stream works on Sepolia r12, two of them edition masters |
| [`r12-independent.json`](r12-independent.json) | Four works on the artist's Independent Stream contract on r12, two of them edition masters. It names the two contracts |
| [`r13-stream.json`](r13-stream.json) | The ten works of `r12-stream.json`, for Sepolia r13 |
| [`r13-independent.json`](r13-independent.json) | The four works of `r12-independent.json`, for the artist's Independent Stream contract on r13 |
| [`r14-stream.json`](r14-stream.json) | Four curated edition masters with legacy and signed primary shares on a new Sepolia instance |
| [`r14-independent.json`](r14-independent.json) | Four Independent edition masters with legacy and signed primary shares on a new Sepolia instance |
| [`make_art.py`](make_art.py) | Draws the SVG files in [`art/`](art) |

The run that minted the r11 works is recorded in [`flows-r11.md`](../../../deployments/11155111/flows-r11.md#titled-works-with-on-chain-svg-art-6-december-2026). The run that minted the r12 works is recorded in [`flows-r12.md`](../../../deployments/11155111/flows-r12.md), and the run that minted the same works on r13 in [`flows-r13.md`](../../../deployments/11155111/flows-r13.md). The works are on chain as the committed bytes: editing a file here changes what a new run mints, not what r11, r12 or r13 holds.

## The drawings

```powershell
python script/sepolia/works/make_art.py
```

writes the twenty-one files in `art/`: seven for the r11 works files and fourteen for the r12 ones, which the r13 and r14 works files use too. Each drawing has a fixed seed, so the script always writes the same bytes. Each file is one line of ASCII on a 1000 by 1000 canvas with its own background and no text.
