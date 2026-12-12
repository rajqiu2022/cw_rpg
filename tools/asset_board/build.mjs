#!/usr/bin/env node
// Independent local implementation. No copied ohmygame code and no generation API.
import { createHash } from 'node:crypto';
import { createReadStream } from 'node:fs';
import { readFile, writeFile, stat, lstat, realpath } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { isDeepStrictEqual } from 'node:util';

export const REPO_ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..');
export const INPUTS = Object.freeze({ catalogPath: 'assets/catalog/luoyang-assets.json', boardPath: 'assets/catalog/luoyang-board.json', contractsPath: 'assets/catalog/sprite-contracts.json' });
export const OUTPUTS = Object.freeze({ html: 'docs/luoyang-asset-board.html', report: 'assets/catalog/catalog-report.json' });
const MAX_JSON_BYTES = 1024 * 1024;
const MAX_ASSETS = 500;
const ID = /^[a-z][a-z0-9_-]{1,95}$/;
const FORBIDDEN_KEYS = new Set(['__proto__', 'prototype', 'constructor']);

function requireTrue(condition, message) { if (!condition) throw new Error(message); }
function text(value, label, max = 20000) { requireTrue(typeof value === 'string' && value.length <= max, `${label}必须是长度不超过${max}的字符串`); return value; }
function record(value, label) { requireTrue(value !== null && typeof value === 'object' && !Array.isArray(value), `${label}必须是对象`); }
function keys(value, allowed, label) { record(value, label); for (const key of Object.keys(value)) requireTrue(allowed.includes(key), `${label}不允许字段：${key}`); }
function strings(value, label, max = MAX_ASSETS) { requireTrue(Array.isArray(value) && value.length <= max && value.every(x => typeof x === 'string' && x.length <= 2000), `${label}必须是有限字符串列表`); }
export function rejectUnsafeKeys(value, depth = 0) {
  requireTrue(depth <= 32, 'JSON嵌套过深');
  if (value && typeof value === 'object') for (const [key, child] of Object.entries(value)) {
    requireTrue(!FORBIDDEN_KEYS.has(key), `JSON禁止字段：${key}`);
    rejectUnsafeKeys(child, depth + 1);
  }
}

export function validateRelativePath(relative) {
  text(relative, '路径', 2000);
  requireTrue(relative.length > 0 && !relative.includes('\\') && !/[\x00-\x1f:#?]/.test(relative), `无效仓库路径：${relative}`);
  requireTrue(!path.posix.isAbsolute(relative) && relative.split('/').every(segment => segment && segment !== '.' && segment !== '..'), `禁止绝对/越界路径：${relative}`);
  return relative;
}

export async function resolveSafe(root, relative, allowMissing = false) {
  validateRelativePath(relative);
  const canonicalRoot = await realpath(root);
  let target = canonicalRoot;
  const segments = relative.split('/');
  for (let i = 0; i < segments.length; i++) {
    target = path.join(target, segments[i]);
    try {
      const info = await lstat(target);
      requireTrue(!info.isSymbolicLink(), `禁止符号链接：${relative}`);
      if (i < segments.length - 1) requireTrue(info.isDirectory(), `路径父级不是目录：${relative}`);
      const canonical = await realpath(target);
      const difference = path.relative(canonicalRoot, canonical);
      requireTrue(difference !== '..' && !difference.startsWith(`..${path.sep}`) && !path.isAbsolute(difference), `真实路径越出仓库：${relative}`);
    } catch (error) {
      if (error.code === 'ENOENT' && allowMissing) return { path: path.join(canonicalRoot, ...segments), exists: false };
      throw error;
    }
  }
  return { path: target, exists: true };
}

async function readJson(root, relative) {
  const resolved = await resolveSafe(root, relative);
  const info = await stat(resolved.path);
  requireTrue(info.isFile() && info.size <= MAX_JSON_BYTES, `${relative}必须是≤1MiB普通JSON文件`);
  const source = await readFile(resolved.path, 'utf8');
  const value = JSON.parse(source);
  rejectUnsafeKeys(value);
  return { value, sha256: createHash('sha256').update(source).digest('hex') };
}

async function sha256File(file) {
  const hash = createHash('sha256');
  for await (const chunk of createReadStream(file)) hash.update(chunk);
  return hash.digest('hex');
}

export function imageDimensions(bytes) {
  if (bytes.length >= 33 && bytes.subarray(0, 8).equals(Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]))) {
    requireTrue(bytes.readUInt32BE(8) === 13 && bytes.toString('ascii', 12, 16) === 'IHDR', 'PNG头缺少合法IHDR');
    const width = bytes.readUInt32BE(16), height = bytes.readUInt32BE(20);
    requireTrue(width > 0 && height > 0 && width <= 131072 && height <= 131072, 'PNG尺寸无效');
    return { format: 'png', width, height, measurement: 'header-only' };
  }
  if (bytes.length >= 4 && bytes[0] === 0xff && bytes[1] === 0xd8) {
    let offset = 2;
    const sof = new Set([0xc0, 0xc1, 0xc2, 0xc3, 0xc5, 0xc6, 0xc7, 0xc9, 0xca, 0xcb, 0xcd, 0xce, 0xcf]);
    while (offset < bytes.length) {
      requireTrue(bytes[offset] === 0xff, 'JPEG标记无效');
      while (bytes[offset] === 0xff) offset++;
      const marker = bytes[offset++];
      if (marker === 0xd9 || marker === 0xda) break;
      if (marker === 0x01 || marker >= 0xd0 && marker <= 0xd7) continue;
      requireTrue(offset + 2 <= bytes.length, 'JPEG段长度缺失');
      const length = bytes.readUInt16BE(offset);
      requireTrue(length >= 2 && offset + length <= bytes.length, 'JPEG段截断');
      if (sof.has(marker)) {
        requireTrue(length >= 8, 'JPEG SOF过短');
        const height = bytes.readUInt16BE(offset + 3), width = bytes.readUInt16BE(offset + 5);
        requireTrue(width > 0 && height > 0, 'JPEG尺寸无效');
        return { format: 'jpeg', width, height, measurement: 'header-only' };
      }
      offset += length;
    }
    throw new Error('JPEG未找到SOF尺寸');
  }
  throw new Error('只支持PNG或JPEG头检查');
}

async function inspectFile(root, relative, image, diagnostics, assetId, role) {
  const row = { path: relative, exists: false, bytes: null, sha256: null, dimensions: null };
  try {
    const resolved = await resolveSafe(root, relative, true);
    if (!resolved.exists) throw new Error('文件缺失');
    const info = await stat(resolved.path);
    requireTrue(info.isFile(), '不是普通文件');
    row.exists = true; row.bytes = info.size; row.sha256 = await sha256File(resolved.path);
    if (image) {
      requireTrue(info.size <= 128 * 1024 * 1024, '单张预览超过128MiB');
      row.dimensions = imageDimensions(await readFile(resolved.path));
    }
  } catch (error) { diagnostics.push({ severity: 'error', asset_id: assetId, role, path: relative, message: error.message }); }
  return row;
}

export async function inspectCatalog(options = {}) {
  const { root = REPO_ROOT, ...inputOverrides } = options;
  const inputs = { ...INPUTS, ...inputOverrides };
  keys(inputs, Object.keys(INPUTS), '输入配置');
  const [catalogRead, boardRead, contractsRead] = await Promise.all(Object.values(inputs).map(p => readJson(root, p)));
  const catalog = catalogRead.value, board = boardRead.value, spriteContracts = contractsRead.value;
  keys(catalog, ['version', 'scope', 'assets'], '素材索引');
  requireTrue(catalog.version === 1 && Array.isArray(catalog.assets) && catalog.assets.length <= MAX_ASSETS, '素材索引版本或条目数无效');
  text(catalog.scope ?? '', '索引范围');
  keys(board, ['version', 'id', 'title', 'description', 'asset_ids', 'reference_asset_ids', 'generation_brief'], '素材板');
  requireTrue(board.version === 1 && ID.test(board.id), '素材板版本/ID无效');
  text(board.title, '素材板标题'); text(board.description, '素材板说明'); text(board.generation_brief, '制作说明', 12000);
  strings(board.asset_ids, '素材板ID'); strings(board.reference_asset_ids, '默认参考ID', 20);
  keys(spriteContracts, ['version', 'notes', 'contracts'], '精灵规范');
  requireTrue(spriteContracts.version === 1 && Array.isArray(spriteContracts.contracts) && spriteContracts.contracts.length <= 100, '精灵规范版本或数量无效');
  const contractIds = new Set();
  for (const contract of spriteContracts.contracts) {
    record(contract, '精灵合同'); requireTrue(ID.test(contract.id) && !contractIds.has(contract.id), '精灵规范ID无效/重复');
    text(contract.name, '精灵规范名称'); strings(contract.evidence_paths, '精灵证据路径');
    contract.evidence_paths.forEach(validateRelativePath); contractIds.add(contract.id);
  }
  const ids = new Set(), diagnostics = [], assets = [];
  for (const asset of catalog.assets) {
    keys(asset, ['id', 'name', 'category', 'path', 'preview_path', 'declared_status', 'source', 'formal_references', 'tags', 'notes', 'sprite_contract_id'], '素材条目');
    requireTrue(ID.test(asset.id) && !ids.has(asset.id), `素材ID无效/重复：${asset.id}`); ids.add(asset.id);
    text(asset.name, '素材名称'); text(asset.category, '素材类别', 80); text(asset.notes, '素材备注');
    validateRelativePath(asset.path); if (asset.preview_path !== undefined) validateRelativePath(asset.preview_path);
    requireTrue(['adopted', 'candidate', 'reference'].includes(asset.declared_status), `状态无效：${asset.id}`);
    keys(asset.source, ['kind', 'evidence_paths', 'license_note', 'notes'], '素材来源');
    text(asset.source.kind, '来源类型', 80); text(asset.source.license_note, '许可说明'); if (asset.source.notes !== undefined) text(asset.source.notes, '来源备注');
    strings(asset.source.evidence_paths, '来源证据'); strings(asset.formal_references, '现役引用'); strings(asset.tags, '标签', 40);
    [...asset.source.evidence_paths, ...asset.formal_references].forEach(validateRelativePath);
    if (asset.sprite_contract_id !== undefined) requireTrue(contractIds.has(asset.sprite_contract_id), `未知精灵规范：${asset.sprite_contract_id}`);
    const file = await inspectFile(root, asset.path, true, diagnostics, asset.id, 'asset');
    const preview = asset.preview_path ? await inspectFile(root, asset.preview_path, true, diagnostics, asset.id, 'preview') : file;
    const evidence = [];
    for (const p of asset.source.evidence_paths) evidence.push(await inspectFile(root, p, false, diagnostics, asset.id, 'source_evidence'));
    const formal = [];
    for (const p of asset.formal_references) formal.push(await inspectFile(root, p, false, diagnostics, asset.id, 'formal_reference'));
    if (asset.declared_status === 'adopted' && formal.length === 0) diagnostics.push({ severity: 'error', asset_id: asset.id, role: 'formal_reference', message: '已采用登记没有现役引用路径' });
    assets.push({ ...asset, observed: { file, preview, evidence, formal }, sprite_contract: asset.sprite_contract_id ? spriteContracts.contracts.find(c => c.id === asset.sprite_contract_id) : null });
  }
  for (const [label, list] of [['素材板ID', board.asset_ids], ['默认参考ID', board.reference_asset_ids]]) {
    requireTrue(new Set(list).size === list.length && list.every(id => ids.has(id)), `${label}存在重复或未知ID`);
  }
  requireTrue(board.reference_asset_ids.every(id => board.asset_ids.includes(id)), '默认参考不在素材板中');
  const contractEvidence = [];
  for (const c of spriteContracts.contracts) for (const p of c.evidence_paths) contractEvidence.push(await inspectFile(root, p, false, diagnostics, c.id, 'sprite_contract_evidence'));
  for (const asset of assets) asset.observed.sprite_contract_evidence = asset.sprite_contract ? contractEvidence.filter(row => asset.sprite_contract.evidence_paths.includes(row.path)) : [];
  return {
    version: 1, generated_at: new Date().toISOString(), scope: catalog.scope, board, assets, sprite_contracts: spriteContracts.contracts,
    input_shas: { catalog: catalogRead.sha256, board: boardRead.sha256, sprite_contracts: contractsRead.sha256 },
    summary: { total: assets.length, adopted: assets.filter(a => a.declared_status === 'adopted').length, candidate: assets.filter(a => a.declared_status === 'candidate').length, reference: assets.filter(a => a.declared_status === 'reference').length, errors: diagnostics.length },
    diagnostics, contract_evidence: contractEvidence,
    limitations: ['已采用只登记索引声明的现役源码引用，不自动证明引用语义、艺术质量或商业许可。', 'PNG/JPEG只核文件SHA和头尺寸，不做解码、透明像素、帧锚点或Godot运行验收。', '本地草稿和参考包不修改索引、正式地图或付费任务。']
  };
}

export function validateDraft(draft, index) {
  rejectUnsafeKeys(draft);
  requireTrue(Buffer.byteLength(JSON.stringify(draft)) <= MAX_JSON_BYTES, '草稿超过1MiB');
  keys(draft, ['version', 'board_id', 'selected_ids', 'brief', 'notes'], '工作草稿');
  requireTrue(draft.version === 1 && draft.board_id === index.board.id, '草稿版本或素材板ID不匹配');
  strings(draft.selected_ids, '草稿选择', 20);
  requireTrue(new Set(draft.selected_ids).size === draft.selected_ids.length && draft.selected_ids.every(id => index.board.asset_ids.includes(id)), '草稿有重复/未知素材ID');
  text(draft.brief, '草稿制作说明', 12000); record(draft.notes, '草稿备注');
  for (const [id, note] of Object.entries(draft.notes)) { requireTrue(index.board.asset_ids.includes(id), `备注有未知ID：${id}`); text(note, '素材备注', 4000); }
  return JSON.parse(JSON.stringify(draft));
}

export function referenceFacts(asset) {
  return { id: asset.id, name: asset.name, category: asset.category, path: asset.path, preview_path: asset.preview_path ?? asset.path, sha256: asset.observed.file.sha256, preview_sha256: asset.observed.preview.sha256, dimensions: asset.observed.file.dimensions, declared_status: asset.declared_status, source: asset.source, source_evidence: asset.observed.evidence, formal_references: asset.formal_references, formal_evidence: asset.observed.formal, sprite_contract: asset.sprite_contract, sprite_contract_evidence: asset.observed.sprite_contract_evidence };
}
export function validateReferencePackage(bundle, index) {
  rejectUnsafeKeys(bundle);
  requireTrue(Buffer.byteLength(JSON.stringify(bundle)) <= MAX_JSON_BYTES, '参考包超过1MiB');
  keys(bundle, ['version', 'kind', 'board_id', 'catalog_sha256', 'brief', 'assets'], '参考包');
  requireTrue(bundle.version === 1 && bundle.kind === 'asset-reference-package' && bundle.board_id === index.board.id, '参考包版本/类型/素材板不匹配');
  requireTrue(bundle.catalog_sha256 === index.input_shas.catalog, '素材索引已变化，请重新构建/导出');
  text(bundle.brief, '参考包制作说明', 12000);
  requireTrue(Array.isArray(bundle.assets) && bundle.assets.length >= 1 && bundle.assets.length <= 14, '参考包必须包含1–14张素材');
  const seen = new Set();
  for (const item of bundle.assets) {
    record(item, '参考素材'); requireTrue(!seen.has(item.id), '参考包有重复ID'); seen.add(item.id);
    const asset = index.assets.find(a => a.id === item.id && index.board.asset_ids.includes(a.id));
    requireTrue(asset && asset.observed.file.exists && asset.observed.file.dimensions && asset.observed.preview.exists && asset.observed.preview.dimensions, `参考素材不可用：${item.id}`);
    requireTrue(asset.observed.evidence.every(row => row.exists && row.sha256) && asset.observed.formal.every(row => row.exists && row.sha256), `参考素材证据/引用缺失：${item.id}`);
    if (asset.sprite_contract) requireTrue(index.contract_evidence.filter(row => asset.sprite_contract.evidence_paths.includes(row.path)).every(row => row.exists && row.sha256), `参考精灵规范证据缺失：${item.id}`);
    requireTrue(isDeepStrictEqual(item, referenceFacts(asset)), `参考素材事实/SHA不一致：${item.id}`);
  }
  return { valid: true, count: bundle.assets.length, brief: bundle.brief, reference_images: bundle.assets.map(a => a.path), assets: bundle.assets };
}

async function writeOutput(root, relative, content) {
  requireTrue(Object.values(OUTPUTS).includes(relative), '输出不在固定白名单');
  const parent = await resolveSafe(root, path.posix.dirname(relative));
  requireTrue((await stat(parent.path)).isDirectory(), '输出父级不存在');
  const resolved = await resolveSafe(root, relative, true);
  if (resolved.exists) requireTrue((await stat(resolved.path)).isFile(), '输出不是普通文件');
  await writeFile(resolved.path, content, 'utf8');
}
export function embedJson(value) { return JSON.stringify(value).replace(/</g, '\\u003c').replace(/\u2028/g, '\\u2028').replace(/\u2029/g, '\\u2029'); }
export async function buildBoard(root = REPO_ROOT) {
  const index = await inspectCatalog({ root });
  const template = await readFile((await resolveSafe(root, 'tools/asset_board/board.template.html')).path, 'utf8');
  requireTrue(template.split('__ASSET_BOARD_DATA__').length === 2, '模板必须有且只有一个数据插槽');
  const html = template.replace('__ASSET_BOARD_DATA__', () => embedJson(index));
  await writeOutput(root, OUTPUTS.html, html);
  await writeOutput(root, OUTPUTS.report, JSON.stringify(index, null, 2) + '\n');
  return index;
}

export async function main(argv = process.argv.slice(2)) {
  const [command = 'check', ...rest] = argv;
  requireTrue(['check', 'build', 'refs'].includes(command), '用法：node tools/asset_board/build.mjs [check|build|refs <仓库内参考包.json>]');
  requireTrue(command === 'refs' ? rest.length === 1 : rest.length === 0, '参数数量不正确；不支持任意输出路径');
  const index = command === 'build' ? await buildBoard() : await inspectCatalog();
  if (command === 'refs') {
    const bundle = (await readJson(REPO_ROOT, rest[0])).value;
    const verified = validateReferencePackage(bundle, index);
    console.log(JSON.stringify({ ...verified, catalog_diagnostics: index.diagnostics, note: '仅准备参考资料，不授整个目录无错误。下一步人工配置原有生成任务并先dry-run，本命令不会生成/付费/采用。' }, null, 2));
  } else console.log(JSON.stringify({ command, ...index.summary, output: command === 'build' ? OUTPUTS : null, diagnostics: index.diagnostics }, null, 2));
  if (command !== 'refs' && index.summary.errors) process.exitCode = 1;
}
if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) main().catch(error => { console.error(`素材板检查失败：${error.message}`); process.exitCode = 1; });
