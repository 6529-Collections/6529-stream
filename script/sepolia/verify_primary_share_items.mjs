// SPDX-License-Identifier: Apache-2.0
// Read-only verifier of the eight recorded Sepolia starts. No signer or transaction method is used.
import { readFile, writeFile } from 'node:fs/promises';
import { createRequire } from 'node:module';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const options = {};
for (let i = 2; i < process.argv.length; i++) {
  const name = process.argv[i];
  if (name === '--layout-test') { options.layoutTest = true; continue; }
  if (!['--sdk', '--states', '--flow', '--rpc', '--out'].includes(name) || options[name]) throw new Error(`Unknown or repeated option: ${name}`);
  if (++i >= process.argv.length) throw new Error(`Missing value for ${name}`);
  options[name] = process.argv[i];
}
if (!options['--sdk']) throw new Error('Usage: node verify_primary_share_items.mjs --sdk SDK_CHECKOUT (--states STATE_DIR | --flow FILE) --out RESULT_JSON [--rpc PUBLIC_URL] [--layout-test]');
if (options['--states'] && options['--flow']) throw new Error('Use either --states or --flow');
if (!options.layoutTest && ((!options['--states'] && !options['--flow']) || !options['--out'])) throw new Error('--states or --flow, and --out are required for Sepolia verification');
const taskDir = options['--states'] && resolve(options['--states']);
const contractsDir = resolve(dirname(fileURLToPath(import.meta.url)), '../..');
const sdkDir = resolve(options['--sdk']);
const sdk = await import(pathToFileURL(join(sdkDir, 'dist/index.js')).href);
const require = createRequire(join(sdkDir, 'package.json'));
const { createPublicClient, http, decodeEventLog, decodeFunctionData, decodeAbiParameters, decodeErrorResult, encodeAbiParameters, encodeFunctionData, concat, keccak256 } = require('viem');
const readJson = async (path) => JSON.parse(await readFile(path, 'utf8'));
const lower = (value) => value?.toLowerCase();
const same = (a, b) => lower(a) === lower(b);
const fail = (message) => { throw new Error(message); };
const assert = (ok, message) => { if (!ok) fail(message); };
const hashPair = (left, right) => keccak256(concat(lower(left) < lower(right) ? [left, right] : [right, left]));
const orderedTree = (hashes) => {
  const levels = [hashes.map((hash) => sdk.itemLeaf(hash))];
  assert(levels[0].length > 0, 'Ordered package has no items');
  while (levels.at(-1).length > 1) {
    const level = levels.at(-1);
    const next = [];
    for (let i = 0; i < level.length; i += 2) next.push(i + 1 < level.length ? hashPair(level[i], level[i + 1]) : level[i]);
    levels.push(next);
  }
  return {
    root: levels.at(-1)[0],
    proofOf(index) {
      const proof = [];
      for (const level of levels.slice(0, -1)) {
        if ((index ^ 1) < level.length) proof.push(level[index ^ 1]);
        index = Math.floor(index / 2);
      }
      return proof;
    },
  };
};
const layoutFixture = () => {
  const hashes = [1n, 2n, 3n, 4n].map((n) => `0x${n.toString(16).padStart(64, '0')}`);
  const ordered = orderedTree(hashes);
  const canonical = sdk.packageTree(hashes);
  assert(!same(ordered.root, canonical.root), 'Layout fixture did not distinguish the two valid roots');
  for (let i = 0; i < hashes.length; i++) {
    assert(sdk.isPackageItem(ordered.proofOf(i), ordered.root, hashes[i]), `Ordered layout fixture proof ${i} failed`);
    assert(sdk.isPackageItem(canonical.proofOf(hashes[i]), canonical.root, hashes[i]), `SDK layout fixture proof ${i} failed`);
  }
  return { orderedRoot: ordered.root, sdkCanonicalRoot: canonical.root };
};
const fixture = layoutFixture();
if (process.argv.includes('--layout-test')) {
  console.log(JSON.stringify({ status: 'verified_local_layouts', ...fixture, note: 'Both roots have valid proofs; tree layouts differ.' }, null, 2));
  process.exit(0);
}
const emit = async (result) => {
  await writeFile(resolve(options['--out']), `${JSON.stringify(result, null, 2)}\n`, 'utf8');
  console.log(JSON.stringify({ status: result.status }));
};
const row = (state, part) => {
  const matches = state.txs.filter((tx) => tx.label.endsWith(part));
  assert(matches.length === 1, `Expected one transaction labeled *${part}; got ${matches.length}`);
  return matches[0];
};
const complete = (journal) => {
  for (const product of ['curated', 'independent']) {
    for (let index = 0; index < 4; index++) {
      for (const step of product === 'curated'
        ? ['starter', 'bid', 'open', 'edition-bid']
        : ['start', 'open', 'edition-bid']) {
        if (journal.steps[`${product}-${index}-${step}`] !== 'done') return false;
      }
      if (index && journal.steps[`${product}-${index}-tampered-open`] !== 'done') return false;
    }
  }
  return true;
};

let curated;
let independent;
if (options['--flow']) {
  curated = independent = await readJson(resolve(options['--flow']));
} else {
  const journal = await readJson(join(taskDir, 'start-live-sales.progress.json'));
  if (!complete(journal)) {
    await emit({ status: 'not_ready', reason: 'Eight starts and edition refusal steps are not all done', steps: journal.steps });
    process.exit(0);
  }
  curated = await readJson(join(taskDir, 'r14-curated-state.json'));
  independent = await readJson(join(taskDir, 'r14-independent-state.json'));
}
const record = await readJson(join(contractsDir, 'deployments/11155111/core-1798592364.json'));
assert(record.confirmed && record.chainId === 11155111, 'Deployment record is not confirmed Sepolia');
assert(record.sourceCommit === '053291842d7eacdb6e29c484f36c1e36f476d21a', 'Deployment source changed');
const instance = sdk.sepoliaR14;
assert(instance.chainId === record.chainId && instance.sourceCommit === record.sourceCommit, 'SDK chain or source differs');
assert(instance.record === 'deployments/11155111/core-1798592364.json', 'SDK record path differs');
for (const [key, address] of Object.entries(instance.addresses)) {
  const name = instance.recordNames[key];
  const deployed = record.contracts[name];
  const mapped = instance.contracts[name];
  assert(deployed && mapped && same(address, deployed.address) && same(address, mapped.address), `SDK address differs for ${name}`);
  if (record[name] !== undefined) assert(same(address, record[name]), `Deployment alias differs for ${name}`);
  assert(same(deployed.codehash, mapped.codeHash), `SDK codehash differs for ${name}`);
}
const independentToken = independent.notes.independentToken;
assert(/^0x[0-9a-f]{40}$/i.test(independentToken ?? ''), 'Independent token missing');

const rpc = options['--rpc'] || 'https://sepolia.gateway.tenderly.co';
const rpcUrl = new URL(rpc);
assert(rpcUrl.protocol === 'https:' && !rpcUrl.username && !rpcUrl.password, 'RPC must be a public HTTPS URL');
const client = createPublicClient({ transport: http(rpc) });
assert(await client.getChainId() === 11155111, 'RPC is not Sepolia');
const streamAbi = await readJson(join(contractsDir, 'abi/Stream6529.json'));
const independentAbi = await readJson(join(contractsDir, 'abi/IndependentStream6529.json'));
const registryAbi = await readJson(join(contractsDir, 'abi/PackageRegistry.json'));
const independentRegistryAbi = await readJson(join(contractsDir, 'abi/IndependentStreamRegistry.json'));
const deployerAbi = await readJson(join(contractsDir, 'abi/IndependentStreamDeployer.json'));
const curatedAdapterAbi = await readJson(join(contractsDir, 'abi/UniformEditionAuction.json'));
const independentAdapterAbi = await readJson(join(contractsDir, 'abi/IndependentEditionAuction.json'));
const invalidSaleTermsAbi = [{ type: 'error', name: 'InvalidSaleTerms', inputs: [{ name: 'token', type: 'address' }, { name: 'id', type: 'uint256' }] }];

const startRows = [
  ...Array.from({ length: 4 }, (_, i) => row(curated, `saleStarter-${i}`)),
  ...Array.from({ length: 4 }, (_, i) => row(independent, `independentStartWithBid-work-${i}`)),
];
const tamperRows = [
  ...Array.from({ length: 3 }, (_, i) => row(curated, `tamperedOpenEdition-${i + 2}`)),
  ...Array.from({ length: 3 }, (_, i) => row(independent, `tamperedIndependentOpenEdition-${i + 2}`)),
];
const allRows = [...curated.txs, ...independent.txs];
assert(allRows.every((tx) => Number.isSafeInteger(tx.block) && /^0x[0-9a-f]{64}$/i.test(tx.hash)), 'Incomplete transaction rows');
const snapshotBlock = BigInt(Math.max(...allRows.map((tx) => tx.block)));
await client.getBlock({ blockNumber: snapshotBlock });
const independentEditions = independent.notes.independentEditions;
assert(/^0x[0-9a-f]{40}$/i.test(independentEditions ?? ''), 'Independent editions token missing');
const membership = [];
for (const [token, partner, form, deployer] of [
  [independentToken, independentEditions, 0, record.IndependentStream721Deployer],
  [independentEditions, independentToken, 1, record.IndependentStreamEditionsDeployer],
]) {
  const listing = await client.readContract({ address: record.IndependentStreamRegistry, abi: independentRegistryAbi, functionName: 'listingOf', args: [token], blockNumber: snapshotBlock });
  const entry = await client.readContract({ address: record.IndependentStreamRegistry, abi: independentRegistryAbi, functionName: 'entry', args: [token], blockNumber: snapshotBlock });
  const template = await client.readContract({ address: record.IndependentStreamRegistry, abi: independentRegistryAbi, functionName: 'templateOf', args: [deployer], blockNumber: snapshotBlock });
  const deployed = await client.readContract({ address: deployer, abi: deployerAbi, functionName: 'deployed', args: [token], blockNumber: snapshotBlock });
  const code = await client.getCode({ address: token, blockNumber: snapshotBlock });
  assert(Number(listing.status) === 1 && Number(entry.status) === 1 && Number(listing.form) === form && Number(entry.form) === form, 'Independent token is not active in the r14 registry');
  assert(same(listing.partner, partner) && same(entry.partner, partner) && same(listing.deployer, deployer), 'Independent pair or deployer differs');
  assert(deployed && Number(template.status) === 1 && Number(template.form) === form && Number(template.version) === Number(entry.templateVersion) && Number(template.version) > 0, 'Independent token is not from an approved r14 template');
  assert(code && same(keccak256(code), entry.codeHash), 'Independent runtime codehash differs from registry');
  membership.push({ token, partner, form, deployer, templateVersion: Number(template.version) });
}
assert((await client.readContract({ address: record.IndependentStreamRegistry, abi: independentRegistryAbi, functionName: 'listingOf', args: [independentToken], blockNumber: snapshotBlock })).artistId
  === (await client.readContract({ address: record.IndependentStreamRegistry, abi: independentRegistryAbi, functionName: 'listingOf', args: [independentEditions], blockNumber: snapshotBlock })).artistId,
  'Independent pair has different creator accounts');
const results = [];
const originals = { curated: [], independent: [] };
const curatedHashes = [];
let recordedRoot;

for (const [product, state, token, abi] of [
  ['curated', curated, record.Stream6529, streamAbi],
  ['independent', independent, independentToken, independentAbi],
]) {
  for (let index = 0; index < 4; index++) {
    const txRow = product === 'curated'
      ? row(state, `saleStarter-${index}`)
      : row(state, `independentStartWithBid-work-${index}`);
    assert(txRow.status === '0x1', `${product} ${index}: start did not succeed`);
    const tx = await client.getTransaction({ hash: txRow.hash });
    assert(same(tx.to, product === 'curated' ? record.SaleStarter : record.EnglishAuction), `${product} ${index}: start target differs`);
    const receipt = await client.getTransactionReceipt({ hash: txRow.hash });
    assert(receipt.status === 'success' && receipt.blockNumber === BigInt(txRow.block), `${product} ${index}: receipt mismatch`);
    const decoded = sdk.decodeStartCalldata(tx.input);
    assert(decoded && same(decoded.token, token), `${product} ${index}: SDK did not decode the recorded start`);
    const hash = sdk.itemHash(sdk.sepoliaR14.protocol, decoded.item);
    originals[product][index] = decoded.item;
    const onChainHash = await client.readContract({ address: token, abi, functionName: 'itemHashOf', args: [BigInt(index + 1)], blockNumber: snapshotBlock });
    assert(same(hash, onChainHash), `${product} ${index}: signed item hash differs from token`);
    const mintLog = receipt.logs
      .filter((log) => same(log.address, token))
      .map((log) => { try { return decodeEventLog({ abi, ...log }); } catch { return null; } })
      .find((event) => event?.eventName === 'WorkMinted');
    assert(mintLog && same(mintLog.args.facts.itemHash, hash), `${product} ${index}: mint event hash mismatch`);
    const expected = index === 0 ? 'legacy' : index === 1 ? (product === 'curated' ? 25000 : 10000) : index === 2 ? 70000 : 100000;
    const terms = sdk.decodePrimaryTerms(decoded.item.sale.params, product);
    assert(index === 0 ? terms.kind === 'legacy' : terms.kind === 'signed' && terms.primaryNetworkShare === expected,
      `${product} ${index}: primary share mismatch`);
    if (product === 'curated') {
      curatedHashes.push(hash);
      assert(decoded.packageRoot && decoded.proof, `curated ${index}: missing package proof`);
      assert(sdk.isPackageItem(decoded.proof, decoded.packageRoot, hash), `curated ${index}: invalid package proof`);
      assert(same(mintLog.args.facts.packageRoot, decoded.packageRoot), `curated ${index}: recorded root mismatch`);
      recordedRoot ??= decoded.packageRoot;
      assert(same(recordedRoot, decoded.packageRoot), 'Curated starts used different package roots');
      const approved = await client.readContract({ address: record.PackageRegistry, abi: registryAbi, functionName: 'isApprovedItem', args: [decoded.packageRoot, hash, decoded.proof], blockNumber: snapshotBlock });
      assert(approved, `curated ${index}: registry does not approve original item`);
    } else {
      assert(same(mintLog.args.facts.packageRoot, `0x${'0'.repeat(64)}`), `independent ${index}: unexpected package root`);
    }
    results.push({ product, index, tokenId: index + 1, tx: txRow.hash, itemHash: hash, primaryTerms: terms.kind === 'legacy' ? 'legacy' : terms.primaryNetworkShare });
  }
}

const ordered = orderedTree(curatedHashes);
const canonical = sdk.packageTree(curatedHashes);
assert(same(ordered.root, recordedRoot), 'Ordered rehearsal package tree differs from recorded root');
for (const hash of curatedHashes) assert(sdk.isPackageItem(canonical.proofOf(hash), canonical.root, hash), 'SDK canonical proof failed');
const notedRoots = Object.entries(curated.notes).filter(([key]) => key.startsWith('root-')).map(([, value]) => value);
assert(notedRoots.some((root) => same(root, ordered.root)), 'Curated state has no matching recorded root');
for (let i = 0; i < 4; i++) {
  const tx = await client.getTransaction({ hash: row(curated, `saleStarter-${i}`).hash });
  const decoded = sdk.decodeStartCalldata(tx.input);
  assert(JSON.stringify(ordered.proofOf(i).map(lower)) === JSON.stringify(decoded.proof.map(lower)), `curated ${i}: rehearsal package proof mismatch`);
}

const expectInvalidSaleTerms = async (tx, data, beforeBlock, editionToken, tokenId, label) => {
  let refusal;
  try {
    await client.call({ account: tx.from, to: tx.to, data, value: tx.value, gas: tx.gas, blockNumber: beforeBlock });
    fail(`${label}: historical call unexpectedly succeeded`);
  } catch (error) {
    if (String(error.message).includes('historical call unexpectedly succeeded')) throw error;
    const cause = error.walk?.((e) => typeof e.data === 'string' && /^0x[0-9a-f]{8,}$/i.test(e.data));
    refusal = cause?.data;
  }
  assert(refusal, `${label}: historical call has no contract revert data`);
  const decodedError = decodeErrorResult({ abi: invalidSaleTermsAbi, data: refusal });
  assert(decodedError.errorName === 'InvalidSaleTerms' && same(decodedError.args[0], editionToken) && decodedError.args[1] === BigInt(tokenId), `${label}: unexpected refusal`);
};
const refusals = [];
for (const txRow of tamperRows) {
  assert(txRow.status === '0x0' && txRow.expectedRevert, `${txRow.label}: refusal not recorded`);
  const product = txRow.label.includes('tamperedIndependentOpenEdition-') ? 'independent' : 'curated';
  const index = Number(txRow.label.match(/-(\d+)$/)?.[1]) - 1;
  assert(Number.isInteger(index) && index >= 1 && index <= 3, `${txRow.label}: unexpected item index`);
  const adapter = product === 'curated' ? record.UniformEditionAuction : record.IndependentEditionAuction;
  const editionToken = product === 'curated' ? record.StreamEditions6529 : independentEditions;
  const abi = product === 'curated' ? curatedAdapterAbi : independentAdapterAbi;
  const tx = await client.getTransaction({ hash: txRow.hash });
  assert(same(tx.to, adapter) && tx.value === 0n, `${txRow.label}: wrong adapter or payment`);
  const call = decodeFunctionData({ abi, data: tx.input });
  assert(call.functionName === 'open' && same(call.args[0], editionToken) && call.args[1] === BigInt(index + 1), `${txRow.label}: wrong edition open`);
  const decoded = product === 'curated'
    ? decodeAbiParameters([sdk.PACKAGE_ITEM_ABI, { type: 'bytes32' }, { type: 'bytes32[]' }], call.args[2])
    : decodeAbiParameters([sdk.PACKAGE_ITEM_ABI], call.args[2]);
  const item = decoded[0];
  const expectedShare = index === 3 ? 70000 : 100000;
  const changed = sdk.decodePrimaryTerms(item.sale.params, product);
  assert(changed.kind === 'signed' && changed.primaryNetworkShare === expectedShare, `${txRow.label}: wrong changed share`);
  const original = originals[product][index];
  const originalTerms = sdk.decodePrimaryTerms(original.sale.params, product);
  assert(originalTerms.kind === 'signed' && same(changed.adapterParams, originalTerms.adapterParams), `${txRow.label}: adapter parameters changed`);
  assert(!same(item.sale.params, original.sale.params), `${txRow.label}: sale params were not changed`);
  assert(same(sdk.itemHash(instance.protocol, { ...item, sale: { ...item.sale, params: original.sale.params } }), results.find((r) => r.product === product && r.index === index).itemHash), `${txRow.label}: fields other than sale.params changed`);
  assert(!same(sdk.itemHash(instance.protocol, item), results.find((r) => r.product === product && r.index === index).itemHash), `${txRow.label}: tampered item hash did not change`);
  const changedHash = sdk.itemHash(instance.protocol, item);
  if (product === 'curated') {
    const changedHashes = [...curatedHashes];
    changedHashes[index] = changedHash;
    const changedTree = orderedTree(changedHashes);
    assert(!same(changedTree.root, recordedRoot) && same(decoded[1], changedTree.root), `${txRow.label}: actual changed package root differs`);
    assert(JSON.stringify(decoded[2].map(lower)) === JSON.stringify(changedTree.proofOf(index).map(lower)), `${txRow.label}: actual changed package proof differs`);
  }
  const receipt = await client.getTransactionReceipt({ hash: txRow.hash });
  assert(receipt.status === 'reverted' && receipt.blockNumber === BigInt(txRow.block), `${txRow.label}: receipt did not revert`);
  const beforeBlock = receipt.blockNumber - 1n;
  await expectInvalidSaleTerms(tx, tx.input, beforeBlock, editionToken, index + 1, txRow.label);
  if (product === 'curated') {
    const originalApproved = await client.readContract({ address: record.PackageRegistry, abi: registryAbi, functionName: 'isApprovedItem', args: [recordedRoot, curatedHashes[index], ordered.proofOf(index)], blockNumber: beforeBlock });
    const actualRootApproved = await client.readContract({ address: record.PackageRegistry, abi: registryAbi, functionName: 'isApprovedItem', args: [decoded[1], changedHash, decoded[2]], blockNumber: beforeBlock });
    assert(originalApproved && !actualRootApproved, `${txRow.label}: original/changed root approval differs`);
    const correctedData = encodeAbiParameters([sdk.PACKAGE_ITEM_ABI, { type: 'bytes32' }, { type: 'bytes32[]' }], [item, recordedRoot, ordered.proofOf(index)]);
    const correctedCall = encodeFunctionData({ abi, functionName: 'open', args: [editionToken, BigInt(index + 1), correctedData] });
    await expectInvalidSaleTerms(tx, correctedCall, beforeBlock, editionToken, index + 1, `${txRow.label} share-only simulation`);
    refusals.push({ label: txRow.label, hash: txRow.hash, status: 'reverted', actual: 'changed-unapproved-root', shareOnlyHistoricalCall: 'InvalidSaleTerms' });
  } else {
    refusals.push({ label: txRow.label, hash: txRow.hash, status: 'reverted', actual: 'share-only', historicalCall: 'InvalidSaleTerms' });
  }
}
await emit({ status: 'verified', chainId: 11155111, sourceCommit: record.sourceCommit,
  snapshotBlock: snapshotBlock.toString(), sdkRecordCommit: sdk.sepoliaR14.recordCommit,
  curatedRecordedRoot: ordered.root, sdkCanonicalRoot: canonical.root,
  layoutNote: 'Recorded package uses ordered pair/carry; SDK canonical root uses sorted leaves and a complete tree. Both admit valid proofs.',
  independentMembership: membership,
  starts: results, tamperedEditionReceipts: refusals,
  legacyInputsUsable: true, originalHashesUnchangedAtSnapshot: true });
