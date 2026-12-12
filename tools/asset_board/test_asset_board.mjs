// Independent QA. Only writes disposable, explicitly owned temp fixtures.
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import { readFile, writeFile, mkdir, mkdtemp, rm, symlink, stat } from 'node:fs/promises';
import path from 'node:path';
import os from 'node:os';
import { inspectCatalog, validateDraft, validateReferencePackage, referenceFacts, validateRelativePath, resolveSafe, imageDimensions, embedJson, buildBoard, REPO_ROOT } from './build.mjs';

const rows = [];
async function test(name, fn) { try { await fn(); rows.push({ name, result: 'PASS' }); } catch (error) { rows.push({ name, result: 'FAIL', message: error.stack }); } }
const clone = value => JSON.parse(JSON.stringify(value));
const guardPaths = ['tools/asset_board/build.mjs', 'tools/asset_board/board.template.html', 'tools/asset_board/README.md', 'assets/catalog/luoyang-assets.json', 'assets/catalog/luoyang-board.json', 'assets/catalog/sprite-contracts.json'];
async function guard() { return Promise.all(guardPaths.map(async relative => { const file = path.join(REPO_ROOT, relative), info = await stat(file, { bigint: true }); return { path: relative, bytes: String(info.size), mtime_ns: String(info.mtimeNs), sha256: createHash('sha256').update(await readFile(file)).digest('hex') }; })); }
const before = await guard();
const ownedRoot = await mkdtemp(path.join(os.tmpdir(), 'rpg-asset-board-qa-'));
const externalRoot = await mkdtemp(path.join(os.tmpdir(), 'rpg-asset-board-outside-'));
const png = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAusB9Wl6vOQAAAAASUVORK5CYII=', 'base64');
await mkdir(path.join(ownedRoot, 'assets/catalog'), { recursive: true });
await mkdir(path.join(ownedRoot, 'pictures'));
await mkdir(path.join(ownedRoot, 'proofs'));
await writeFile(path.join(ownedRoot, 'pictures/a.png'), png);
await writeFile(path.join(ownedRoot, 'proofs/source.json'), '{"kind":"synthetic QA"}');
await writeFile(path.join(ownedRoot, 'proofs/formal.tres'), 'texture_path = "res://pictures/a.png"');
await writeFile(path.join(externalRoot, 'external.png'), png);
const asset = { id: 'qa-asset', name: 'QA sample', category: 'architecture', path: 'pictures/a.png', declared_status: 'adopted', source: { kind: 'fixture', evidence_paths: ['proofs/source.json'], license_note: 'Synthetic fixture only' }, formal_references: ['proofs/formal.tres'], tags: ['test'], notes: 'Not game content' };
const catalog = { version: 1, scope: 'Synthetic QA', assets: [asset] };
const board = { version: 1, id: 'qa-board', title: 'QA', description: 'QA', asset_ids: [asset.id], reference_asset_ids: [asset.id], generation_brief: 'QA' };
const contracts = { version: 1, notes: 'QA', contracts: [] };
async function fixture(c = catalog, b = board, s = contracts) { await Promise.all([writeFile(path.join(ownedRoot, 'assets/catalog/luoyang-assets.json'), JSON.stringify(c)), writeFile(path.join(ownedRoot, 'assets/catalog/luoyang-board.json'), JSON.stringify(b)), writeFile(path.join(ownedRoot, 'assets/catalog/sprite-contracts.json'), JSON.stringify(s))]); return inspectCatalog({ root: ownedRoot }); }
const index = await fixture();
const bundle = { version: 1, kind: 'asset-reference-package', board_id: index.board.id, catalog_sha256: index.input_shas.catalog, brief: 'Test', assets: [referenceFacts(index.assets[0])] };
const draft = { version: 1, board_id: index.board.id, selected_ids: [asset.id], brief: 'QA', notes: { [asset.id]: 'memo' } };

try {
  await test('real pilot: 20 assets, 4 contracts, zero file diagnostics', async () => { const real = await inspectCatalog(); assert.equal(real.summary.total, 20); assert.equal(real.sprite_contracts.length, 4); assert.equal(real.summary.errors, 0); assert.equal(real.summary.adopted, 16); });
  await test('synthetic PNG dimensions and exact SHA', () => { assert.equal(index.summary.errors, 0); assert.deepEqual(index.assets[0].observed.file.dimensions, { format: 'png', width: 1, height: 1, measurement: 'header-only' }); assert.equal(index.assets[0].observed.file.sha256, createHash('sha256').update(png).digest('hex')); });
  await test('missing image retains stable ID and actionable diagnostic', async () => { const c = clone(catalog); c.assets[0].path = 'pictures/missing.png'; const missing = await fixture(c); assert.equal(missing.assets[0].id, asset.id); assert.equal(missing.assets[0].observed.file.exists, false); assert(missing.diagnostics.some(d => d.asset_id === asset.id && d.path === c.assets[0].path)); assert.throws(() => validateReferencePackage({ ...bundle, catalog_sha256: missing.input_shas.catalog, assets: [referenceFacts(missing.assets[0])] }, missing)); });
  await test('unselected missing image does not invalidate available reference', async () => { const c = clone(catalog), b = clone(board); c.assets.push({ ...clone(asset), id: 'qa-missing', path: 'pictures/missing.png', declared_status: 'candidate' }); b.asset_ids.push('qa-missing'); const partial = await fixture(c, b); assert(partial.summary.errors > 0); assert.equal(validateReferencePackage({ ...bundle, catalog_sha256: partial.input_shas.catalog, assets: [referenceFacts(partial.assets[0])] }, partial).valid, true); });
  await test('duplicate asset ID rejected', async () => { const c = clone(catalog); c.assets.push(clone(asset)); await assert.rejects(fixture(c)); });
  await test('bad catalog version and unknown schema field rejected', async () => { await assert.rejects(fixture({ ...catalog, version: 2 })); await assert.rejects(fixture({ ...catalog, extra: true })); });
  await test('unknown and duplicate board IDs rejected', async () => { await assert.rejects(fixture(catalog, { ...board, asset_ids: ['unknown-id'] })); await assert.rejects(fixture(catalog, { ...board, asset_ids: [asset.id, asset.id] })); });
  await test('unknown sprite contract and duplicate contract IDs rejected', async () => { await assert.rejects(fixture({ ...catalog, assets: [{ ...asset, sprite_contract_id: 'unknown-contract' }] })); const contract = { id: 'qa-contract', name: 'QA', evidence_paths: [] }; await assert.rejects(fixture(catalog, board, { ...contracts, contracts: [contract, contract] })); });
  await test('adopted without formal references diagnosed', async () => { const bad = await fixture({ ...catalog, assets: [{ ...asset, formal_references: [] }] }); assert(bad.diagnostics.some(d => d.asset_id === asset.id && d.role === 'formal_reference')); });
  await test('missing source evidence blocks selected reference', async () => { const c = clone(catalog); c.assets[0].source.evidence_paths = ['proofs/missing.json']; const bad = await fixture(c); assert.throws(() => validateReferencePackage({ ...bundle, catalog_sha256: bad.input_shas.catalog, assets: [referenceFacts(bad.assets[0])] }, bad)); });
  await test('missing sprite contract evidence blocks selected reference', async () => { const c = clone(catalog); c.assets[0].sprite_contract_id = 'qa-contract'; const bad = await fixture(c, board, { ...contracts, contracts: [{ id: 'qa-contract', name: 'QA', evidence_paths: ['proofs/missing.json'] }] }); assert.throws(() => validateReferencePackage({ ...bundle, catalog_sha256: bad.input_shas.catalog, assets: [referenceFacts(bad.assets[0])] }, bad)); });
  await test('changing only associated sprite evidence makes old package stale', async () => {
    const c = clone(catalog); c.assets[0].sprite_contract_id = 'qa-contract';
    const s = { ...contracts, contracts: [{ id: 'qa-contract', name: 'QA', evidence_paths: ['proofs/sprite.gd'] }] };
    await writeFile(path.join(ownedRoot, 'proofs/sprite.gd'), '# original sprite contract evidence');
    const first = await fixture(c, board, s);
    const original = { ...bundle, catalog_sha256: first.input_shas.catalog, assets: [referenceFacts(first.assets[0])] };
    assert.equal(validateReferencePackage(original, first).valid, true);
    await writeFile(path.join(ownedRoot, 'proofs/sprite.gd'), '# changed sprite contract evidence only');
    const changed = await inspectCatalog({ root: ownedRoot });
    assert.deepEqual(changed.input_shas, first.input_shas);
    assert.equal(changed.assets[0].observed.file.sha256, first.assets[0].observed.file.sha256);
    assert.throws(() => validateReferencePackage(original, changed));
    assert.equal(validateReferencePackage({ ...original, assets: [referenceFacts(changed.assets[0])] }, changed).valid, true);
  });
  await test('absolute, parent, backslash, URL, and control paths rejected', () => { for (const p of ['/tmp/asset.png', 'C:/asset.png', '../asset.png', 'pictures/../asset.png', 'pictures\\a.png', 'https://x/y', 'pictures/a.png\0', './pictures/a.png', 'pictures//a.png']) assert.throws(() => validateRelativePath(p), p); assert.equal(validateRelativePath('pictures/a.png'), 'pictures/a.png'); });
  await test('malicious catalog path rejected before file read', async () => { await assert.rejects(fixture({ ...catalog, assets: [{ ...asset, path: '../external.png' }] })); });
  try {
    await symlink(externalRoot, path.join(ownedRoot, 'outside-link'), process.platform === 'win32' ? 'junction' : 'dir');
    await test('real symlink/junction escape rejected', async () => { await assert.rejects(resolveSafe(ownedRoot, 'outside-link/external.png')); });
  } catch (error) { rows.push({ name: 'real symlink/junction escape rejected', result: 'SKIP', message: 'OS could not create fixture: ' + error.message }); }
  await test('legitimate reference package passes exact facts', () => { assert.equal(validateReferencePackage(bundle, index).valid, true); assert.deepEqual(validateReferencePackage(bundle, index).reference_images, [asset.path]); });
  await test('stale catalog and stale asset SHA rejected', () => { assert.throws(() => validateReferencePackage({ ...bundle, catalog_sha256: '0'.repeat(64) }, index)); const bad = clone(bundle); bad.assets[0].sha256 = '0'.repeat(64); assert.throws(() => validateReferencePackage(bad, index)); });
  await test('unknown reference, duplicate reference, and path tampering rejected', () => { const unknown = clone(bundle); unknown.assets[0].id = 'unknown-id'; assert.throws(() => validateReferencePackage(unknown, index)); assert.throws(() => validateReferencePackage({ ...bundle, assets: [bundle.assets[0], bundle.assets[0]] }, index)); const bad = clone(bundle); bad.assets[0].path = '../escape.png'; assert.throws(() => validateReferencePackage(bad, index)); });
  await test('source and formal evidence SHA tampering rejected', () => { for (const key of ['source_evidence', 'formal_evidence']) { const bad = clone(bundle); bad.assets[0][key][0].sha256 = '0'.repeat(64); assert.throws(() => validateReferencePackage(bad, index)); } });
  await test('empty reference and above-14 references rejected', () => { assert.throws(() => validateReferencePackage({ ...bundle, assets: [] }, index)); assert.throws(() => validateReferencePackage({ ...bundle, assets: Array(15).fill(bundle.assets[0]) }, index)); });
  await test('reference unknown fields and dangerous prototype keys rejected', () => { assert.throws(() => validateReferencePackage({ ...bundle, extra: true }, index)); const dangerous = JSON.parse(JSON.stringify(bundle).replace('"brief":"Test"', '"brief":"Test","__proto__":{"polluted":true}')); assert.throws(() => validateReferencePackage(dangerous, index)); assert.equal({}.polluted, undefined); });
  await test('valid draft returns independent copy', () => { const copied = validateDraft(draft, index); assert.deepEqual(copied, draft); copied.selected_ids.length = 0; assert.equal(draft.selected_ids.length, 1); });
  await test('draft unknown ID, duplicate IDs, wrong board, over-20 rejected', () => { for (const bad of [{ ...draft, selected_ids: ['unknown-id'] }, { ...draft, selected_ids: [asset.id, asset.id] }, { ...draft, board_id: 'other-board' }, { ...draft, selected_ids: Array(21).fill(asset.id) }]) assert.throws(() => validateDraft(bad, index)); });
  await test('draft unknown path field and prototype keys rejected', () => { assert.throws(() => validateDraft({ ...draft, path: '../escape.png' }, index)); const dangerous = JSON.parse(JSON.stringify(draft).replace('"brief":"QA"', '"brief":"QA","constructor":{}')); assert.throws(() => validateDraft(dangerous, index)); });
  await test('draft malformed notes, oversize brief and 1MiB input rejected', () => { for (const bad of [{ ...draft, notes: [] }, { ...draft, notes: { unknown: 'x' } }, { ...draft, brief: 'x'.repeat(12001) }, { ...draft, brief: 'x'.repeat(1048577) }]) assert.throws(() => validateDraft(bad, index)); });
  await test('catalog JSON larger than 1MiB rejected', async () => { await writeFile(path.join(ownedRoot, 'assets/catalog/luoyang-assets.json'), ' '.repeat(1048577)); await assert.rejects(inspectCatalog({ root: ownedRoot })); });
  await test('PNG bad IHDR, zero dimensions, truncated JPEG rejected', () => { const invalid = Buffer.from(png); invalid.writeUInt32BE(0, 16); assert.throws(() => imageDimensions(invalid)); assert.throws(() => imageDimensions(Buffer.from([255, 216, 255, 192, 0, 20]))); assert.throws(() => imageDimensions(Buffer.from('not-an-image'))); });
  await test('embedded JSON escapes script close and Unicode line separators', () => { const payload = { value: '</script><script>window.injected=true</script>\u2028\u2029' }; const encoded = embedJson(payload); assert(!encoded.includes('<')); assert(!encoded.includes('\u2028')); assert(!encoded.includes('\u2029')); assert.deepEqual(JSON.parse(encoded), payload); });
  await test('fixture build safely embeds hostile display text and fixed outputs', async () => { const c = clone(catalog); c.assets[0].name = '</script><img src=x onerror=alert(1)>'; await fixture(c); await mkdir(path.join(ownedRoot, 'docs')); await mkdir(path.join(ownedRoot, 'tools/asset_board'), { recursive: true }); await writeFile(path.join(ownedRoot, 'tools/asset_board/board.template.html'), await readFile(path.join(REPO_ROOT, 'tools/asset_board/board.template.html'))); await buildBoard(ownedRoot); const html = await readFile(path.join(ownedRoot, 'docs/luoyang-asset-board.html'), 'utf8'); assert(!html.includes(c.assets[0].name)); assert(html.includes('\\u003c/script>')); const embedded = html.match(/<script id="asset-board-data" type="application\/json">([\s\S]*?)<\/script>/); assert.equal(JSON.parse(embedded[1]).assets[0].name, c.assets[0].name); const js = html.slice(html.lastIndexOf('<script>') + 8, html.lastIndexOf('</script>')); new Function(js); assert(!/\.innerHTML\s*=|insertAdjacentHTML\s*\(|\beval\s*\(/.test(js)); });
  await test('production sources and catalogs retain exact SHA/bytes/mtime', async () => assert.deepEqual(await guard(), before));
} finally {
  for (const [directory, prefix] of [[ownedRoot, 'rpg-asset-board-qa-'], [externalRoot, 'rpg-asset-board-outside-']]) {
    const resolved = path.resolve(directory), temp = path.resolve(os.tmpdir());
    assert.equal(path.dirname(resolved), temp); assert(path.basename(resolved).startsWith(prefix));
    await rm(resolved, { recursive: true, force: false });
  }
}
const failures = rows.filter(row => row.result === 'FAIL');
console.log(JSON.stringify({ tests: rows.length, passed: rows.filter(row => row.result === 'PASS').length, failed: failures.length, skipped: rows.filter(row => row.result === 'SKIP').length, scope: 'Node unit/file QA only; no browser, image decoding, Godot, paid task, or adoption approval', protected: before, rows }, null, 2));
process.exitCode = failures.length ? 1 : 0;
