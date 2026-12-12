import fs from "node:fs/promises";
import path from "node:path";

const root = "F:/Code/RPG_GAME";
const questCatalogPath = `${root}/docs/quest-catalog.html`;
const storylinePath = `${root}/docs/storyline-data.json`;
const outputPath = `${root}/docs/chapter-progression-snapshot-v1.json`;

const qualityNames = ["白", "绿", "蓝", "紫", "橙"];
const implementationByChapter = new Map();
const recommendedLevels = {
  1: [1, 3], 2: [3, 4], 3: [4, 5], 4: [5, 7],
  5: [7, 9], 6: [9, 11], 7: [11, 13], 8: [13, 15],
};
const shopChapter = {
  linxi_apothecary: 1, linxi_shenbanzhan: 1, linxi_vendor: 1, qingfeng_merchant: 1,
  zhuwei_apothecary: 2, zhuwei_gear_vendor: 2,
  wulin_trade_hall: 3, wudang_supply: 3, huashan_supply: 3, lingyue_pavilion: 3, mingwu_supply: 3,
  luoyang_armory: 4, gufeng_smithy: 5, liuyun_secret_shop: 6, mingwu_ruins_vendor: 7,
};
const factionSkills = {
  武当: ["wudang_xuanwu_ge"],
  华山: ["huashan_yijian"],
  古峰: ["gufeng_kaishan_yidao"],
  凌月: ["lingyue_lingbo_yizhi"],
  茗雾: ["mingwu_saofeng"],
  无门派: [],
};

function rhs(source, key) {
  const match = source.match(new RegExp(`^${key}\\s*=\\s*(.+)$`, "m"));
  return match ? match[1].trim() : "";
}

function stringValue(source, key, fallback = "") {
  const raw = rhs(source, key);
  const match = raw.match(/^&?"(.*)"$/);
  return match ? match[1].replaceAll('\\"', '"') : fallback;
}

function numberValue(source, key, fallback = 0) {
  const value = Number(rhs(source, key));
  return Number.isFinite(value) ? value : fallback;
}

function boolValue(source, key, fallback = false) {
  const raw = rhs(source, key);
  if (raw === "true") return true;
  if (raw === "false") return false;
  return fallback;
}

function stringArray(source, key) {
  return [...rhs(source, key).matchAll(/&?"([^"]+)"/g)].map((m) => m[1]);
}

async function loadResources(relativeDir, idField) {
  const directory = `${root}/${relativeDir}`;
  const files = (await fs.readdir(directory)).filter((name) => name.endsWith(".tres")).sort();
  const result = new Map();
  for (const file of files) {
    const source = await fs.readFile(`${directory}/${file}`, "utf8");
    const id = stringValue(source, idField, path.basename(file, ".tres"));
    result.set(id, { id, file: `${relativeDir}/${file}`, source });
  }
  return result;
}

function extractQuestData(html) {
  const match = html.match(/<script type="application\/json" id="questData">([\s\S]*?)<\/script>/);
  if (!match) throw new Error("questData is missing from quest-catalog.html");
  return JSON.parse(match[1]);
}

function chapterFromQuest(quest, quests) {
  if (quest.chapterSort >= 1 && quest.chapterSort <= 8) return quest.chapterSort;
  const def = quests.get(quest.id);
  if (!def) return 0;
  const completes = numberValue(def.source, "completes_in_chapter", 0);
  if (completes >= 1 && completes <= 8) return completes;
  const prefix = quest.id.match(/^q_ch([1-8])_/);
  return prefix ? Number(prefix[1]) : 0;
}

function rewardMeta(id, equipment, skills) {
  if (equipment.has(id)) {
    const def = equipment.get(id);
    return {
      rewardKind: "装备", rewardId: id, rewardName: stringValue(def.source, "display_name", id),
      quality: numberValue(def.source, "quality", 0), qualityName: qualityNames[numberValue(def.source, "quality", 0)] ?? "白",
      weaponType: stringValue(def.source, "weapon_type", stringValue(def.source, "martial_style", "")),
      isInternalArt: false, resource: def.file,
    };
  }
  if (skills.has(id)) {
    const def = skills.get(id);
    const internal = boolValue(def.source, "is_internal_art", false);
    return {
      rewardKind: internal ? "心法" : "武功", rewardId: id, rewardName: stringValue(def.source, "display_name", id),
      quality: numberValue(def.source, "quality", 0), qualityName: qualityNames[numberValue(def.source, "quality", 0)] ?? "白",
      weaponType: stringValue(def.source, "required_weapon_type", ""), isInternalArt: internal, resource: def.file,
    };
  }
  return null;
}

function addEntry(entries, chapter, implementation, acquisition, sourceKind, sourceId, sourceName, meta, note = "") {
  if (!meta || chapter < 1 || chapter > 8) return;
  entries.push({
    chapter, implementation, acquisition, sourceKind, sourceId, sourceName,
    ...meta, note,
  });
}

async function formalBattleAnchorInfo(chapter, enemies) {
  const planPath = `${root}/game/data/chapters/chapter_${chapter}_content_plan.tres`;
  try {
    const source = await fs.readFile(planPath, "utf8");
    const block = source.match(/story_battle_groups\s*=\s*Array\[Dictionary\]\(\[([\s\S]*?)\]\)/)?.[1] ?? "";
    const groupCount = (block.match(/"id"\s*:/g) ?? []).length;
    const enemyIds = [...block.matchAll(/&"([^"]+)"/g)].map((match) => match[1]);
    return {
      groupCount,
      enemyIds,
      valid: groupCount >= 4 && enemyIds.length >= groupCount && enemyIds.every((id) => enemies.has(id)),
    };
  } catch {
    return { groupCount: 0, enemyIds: [], valid: false };
  }
}

const storyline = JSON.parse(await fs.readFile(storylinePath, "utf8"));
for (const chapter of storyline.chapters) implementationByChapter.set(chapter.number, chapter.implementation === "implemented" ? "已实装" : "规划");
const branchQuestIds = new Set(storyline.chapters.flatMap((chapter) => chapter.branchQuestIds ?? []));
const quests = await loadResources("game/data/quests", "quest_id");
const equipment = await loadResources("game/data/equipment", "item_id");
const skills = await loadResources("game/data/skills", "skill_id");
const shops = await loadResources("game/data/shops", "shop_id");
const enemies = await loadResources("game/data/enemies", "enemy_id");
const battleAnchorsByChapter = new Map();
for (let chapter = 1; chapter <= 8; chapter++) battleAnchorsByChapter.set(chapter, await formalBattleAnchorInfo(chapter, enemies));
const questCatalog = extractQuestData(await fs.readFile(questCatalogPath, "utf8"));
const entries = [];

for (const quest of questCatalog) {
  if (!quest.linked || quest.retired || quest.resolved) continue;
  const chapter = chapterFromQuest(quest, quests);
  if (!chapter) continue;
  const implementation = implementationByChapter.get(chapter) ?? "规划";
  const acquisition = branchQuestIds.has(quest.id) ? "门派分支" : (quest.kind === "主线" ? "主线必得" : (quest.kind === "秘闻" ? "跨章秘闻" : "支线可选"));
  for (const item of quest.rewards.items ?? []) {
    addEntry(entries, chapter, implementation, acquisition, "任务", quest.id, quest.title, rewardMeta(item.id, equipment, skills));
  }
  for (const skill of quest.rewards.skills ?? []) {
    addEntry(entries, chapter, implementation, skill.faction ? "门派分支" : acquisition, "任务", quest.id, quest.title, rewardMeta(skill.id, equipment, skills), skill.faction ? `限定${skill.faction}` : "");
  }
}

for (const [shopId, chapter] of Object.entries(shopChapter)) {
  const shop = shops.get(shopId);
  if (!shop) continue;
  for (const itemId of stringArray(shop.source, "stock")) {
    addEntry(entries, chapter, implementationByChapter.get(chapter) ?? "规划", "商店可购", "商店", shopId, stringValue(shop.source, "display_name", shopId), rewardMeta(itemId, equipment, skills));
  }
}

const systemRewards = [
  [1, "初始", "初始武学", "basic_attack", "新游戏默认"],
  [1, "初始", "初始武学", "defend", "新游戏默认"],
  [1, "初始", "初始武学", "linxi_basic_sword_one", "师门起始"],
  [1, "主线必得", "杜青衫授剑", "linxi_iron_sword", "对话直接获得"],
  [1, "主线必得", "师门授艺", "linxi_basic_sword_two", "剧情旗标授予"],
  [1, "主线必得", "师门授艺", "linxi_inner_breath", "剧情旗标授予"],
  [4, "跨章秘闻", "三页合卷", "canglong_three_turns", "三页残卷合成"],
  [8, "终境蜕变", "回师门突破", "wanxiang_breaking_sword", "林西剑法九重后蜕变"],
  [8, "终境蜕变", "回师门突破", "xuanshuang_hidden_current", "林西吐纳九重后蜕变"],
];
for (const [chapter, acquisition, sourceName, rewardId, note] of systemRewards) {
  addEntry(entries, chapter, implementationByChapter.get(chapter) ?? "规划", acquisition, "系统剧情", `system_ch${chapter}_${rewardId}`, sourceName, rewardMeta(rewardId, equipment, skills), note);
}

for (const [faction, rewardIds] of Object.entries(factionSkills)) {
  for (const rewardId of rewardIds) {
    addEntry(entries, 3, implementationByChapter.get(3), "门派分支", "道路选择", `faction_${faction}`, `选择${faction}`, rewardMeta(rewardId, equipment, skills), "选择道路时只授一门根基；考校、门派调查和后续章节逐步发放进阶武学");
  }
}

entries.sort((a, b) => a.chapter - b.chapter || String(a.acquisition ?? "").localeCompare(String(b.acquisition ?? ""), "zh-CN") || String(a.rewardName ?? a.rewardId ?? "").localeCompare(String(b.rewardName ?? b.rewardId ?? ""), "zh-CN"));

const chapters = [];
for (let chapter = 1; chapter <= 8; chapter++) {
  const rows = entries.filter((entry) => entry.chapter === chapter);
  const guaranteed = rows.filter((entry) => ["初始", "主线必得", "终境蜕变"].includes(entry.acquisition));
  const branch = rows.filter((entry) => entry.acquisition === "门派分支");
  const optional = rows.filter((entry) => ["支线可选", "商店可购", "跨章秘闻"].includes(entry.acquisition));
  const gaps = [];
  if (!guaranteed.some((entry) => entry.rewardKind === "装备") && !branch.some((entry) => entry.rewardKind === "装备")) gaps.push("缺主线/必选分支装备成长");
  if (!guaranteed.some((entry) => entry.rewardKind === "武功") && !branch.some((entry) => entry.rewardKind === "武功")) gaps.push("缺主线/必选分支武功成长");
  if (!guaranteed.some((entry) => entry.rewardKind === "心法") && !branch.some((entry) => entry.rewardKind === "心法")) gaps.push("缺主线/必选分支心法成长");
  const battleAnchors = battleAnchorsByChapter.get(chapter) ?? { groupCount: 0, enemyIds: [], valid: false };
  if (chapter >= 5 && !battleAnchors.valid) gaps.push("缺正式战斗锚点");
  if ((implementationByChapter.get(chapter) ?? "规划") !== "已实装") gaps.push("章节仍为规划");
  chapters.push({
    chapter,
    title: storyline.chapters.find((x) => x.number === chapter)?.title ?? `第${chapter}章`,
    implementation: implementationByChapter.get(chapter) ?? "规划",
    recommendedLevelMin: recommendedLevels[chapter][0],
    recommendedLevelMax: recommendedLevels[chapter][1],
    entryCount: rows.length,
    guaranteedEquipment: guaranteed.filter((x) => x.rewardKind === "装备").map((x) => x.rewardId),
    guaranteedSkills: guaranteed.filter((x) => x.rewardKind === "武功").map((x) => x.rewardId),
    guaranteedInternalArts: guaranteed.filter((x) => x.rewardKind === "心法").map((x) => x.rewardId),
    branchEquipment: branch.filter((x) => x.rewardKind === "装备").map((x) => x.rewardId),
    branchSkills: branch.filter((x) => x.rewardKind === "武功").map((x) => x.rewardId),
    branchInternalArts: branch.filter((x) => x.rewardKind === "心法").map((x) => x.rewardId),
    optionalEquipment: optional.filter((x) => x.rewardKind === "装备").map((x) => x.rewardId),
    optionalSkills: optional.filter((x) => x.rewardKind === "武功").map((x) => x.rewardId),
    optionalInternalArts: optional.filter((x) => x.rewardKind === "心法").map((x) => x.rewardId),
    maxEquipmentQuality: Math.max(-1, ...rows.filter((x) => x.rewardKind === "装备").map((x) => x.quality)),
    maxSkillQuality: Math.max(-1, ...rows.filter((x) => x.rewardKind !== "装备").map((x) => x.quality)),
    formalBattleAnchorCount: battleAnchors.groupCount,
    gaps,
    coverageStatus: gaps.length === 0 ? "完整" : (implementationByChapter.get(chapter) === "已实装" ? "需补" : "规划中"),
  });
}

const payload = {
  schemaVersion: 1,
  generatedDate: "2026-08-24",
  rules: {
    canon: "只统计任务卷宗标记为已接入的任务；排除规划已处理与兼容旧线。",
    guaranteed: "初始、主线必得、终境蜕变；门派分支单独统计，五派只能取一套。",
    optional: "支线可选、商店可购、跨章秘闻不进入主线保底。",
    levelRange: "第八章目标13～15级，Lv16～20保留给终局支线、隐藏绝学与高难挑战。",
  },
  chapters,
  entries,
};

await fs.writeFile(outputPath, JSON.stringify(payload, null, 2), "utf8");
console.log(JSON.stringify({ output: outputPath, chapters: chapters.length, entries: entries.length, gaps: chapters.reduce((sum, x) => sum + x.gaps.length, 0) }, null, 2));
