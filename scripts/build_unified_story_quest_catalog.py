#!/usr/bin/env python3
"""生成合并后的唯一权威版《江湖全录 · 任务剧情与大世界卷宗》(docs/story-media-catalog.html)，
并将原重复的 docs/quest-catalog.html 替换为无损锚点跳转页。"""

from __future__ import annotations

import json
import re
import sys
from datetime import datetime
from html import escape
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))

from build_quest_catalog import build as build_quests, read, rhs, string_value
from build_storyline_catalog import STORYLINE, string_array

DOCS = ROOT / "docs"
GAME = ROOT / "game"
STORY_HTML = DOCS / "story-media-catalog.html"
QUEST_HTML = DOCS / "quest-catalog.html"


def extract_existing_media_sections(html_text: str) -> str:
    """保留既有语音/音乐/战斗音效/现场演出核查段落，避免丢失既有试听数据。"""
    m = re.search(r'(<section id="voice">.*?</main>)', html_text, re.DOTALL)
    if not m:
        return ""
    body = m.group(1)
    body = re.sub(r"</main>\s*$", "", body)
    body = re.sub(r"<footer>.*?</footer>", "", body, flags=re.DOTALL)
    return body


def parse_bounties() -> list[dict]:
    rows = []
    bdir = GAME / "data/bounties"
    for p in sorted(bdir.glob("*.tres")):
        src = read(p)
        bid = string_value(src, "bounty_id", p.stem)
        name = string_value(src, "display_name", bid)
        title = string_value(src, "title", "")
        city = string_value(src, "city_id", "luoyang")
        lv_min = int(rhs(src, "recommended_level_min") or 1)
        lv_max = int(rhs(src, "recommended_level_max") or lv_min)
        gold = int(rhs(src, "reward_gold") or 0)
        rep = int(rhs(src, "reward_reputation") or 0)
        desc = string_value(src, "description", "")
        if lv_min >= 20:
            tier = "四阶 · 江湖绝杀"
        elif lv_min >= 15:
            tier = "三阶 · 钦点巨寇"
        elif lv_min >= 9:
            tier = "二阶 · 府衙重案"
        else:
            tier = "一阶 · 州镇新案"
        rows.append(dict(id=bid, name=name, title=title, city=city, lv_min=lv_min, lv_max=lv_max,
                         tier=tier, gold=gold, rep=rep, desc=desc))
    rows.sort(key=lambda r: (r["lv_min"], r["city"], r["id"]))
    return rows


def parse_new_skills() -> list[dict]:
    wanted = [
        "split_mind_twin_arts", "secret_five_venom_palm",
        "wanderer_canglang_art", "wanderer_surging_rod", "wanderer_armor_breaker",
        "wanderer_vajra_mind", "wanderer_shatter_palm", "wanderer_wandering_dragon",
        "wanderer_heaven_earth_art",
    ]
    out = []
    for sid in wanted:
        p = GAME / "data/skills" / f"{sid}.tres"
        if not p.exists():
            continue
        src = read(p)
        out.append(dict(
            id=sid,
            name=string_value(src, "display_name", sid),
            school=string_value(src, "school", "generic"),
            mp=int(rhs(src, "mp_cost") or 0),
            desc=string_value(src, "description", ""),
            origin=string_value(src, "origin", ""),
            is_internal=(rhs(src, "is_internal_art") == "true"),
        ))
    return out


def render_quest_card(q: dict) -> str:
    qid = escape(q["id"])
    kind_badge = "主线" if q.get("kind") == "main" else "支线"
    hard_badge = " · 高难" if q.get("isHighDifficulty") else ""
    lv = q.get("recommendedLevel") or 0
    lv_text = f"推荐 {lv} 级" if lv else ""
    rewards = []
    if q.get("rewardGold"):
        rewards.append(f'{q["rewardGold"]} 两')
    if q.get("rewardExp"):
        rewards.append(f'{q["rewardExp"]} 经验')
    for it in q.get("rewardItems", []):
        rewards.append(f'{it.get("name", it.get("id", ""))}×{it.get("count", 1)}')
    reward_str = " / ".join(rewards) if rewards else "剧情推进"
    desc = q.get("descInProgress") or q.get("descNotStarted") or ""
    done = q.get("descCompleted") or ""
    return (
        f'<article class="qcard" id="{qid}">'
        f'<div class="qhead"><span class="badge">{kind_badge}{hard_badge}</span>'
        f'<strong>{escape(q["title"])}</strong>'
        f'<small>{escape(lv_text)} · <code>{qid}</code></small></div>'
        f'<p>{escape(desc)}</p>'
        + (f'<p class="muted">结案：{escape(done)}</p>' if done else "")
        + f'<div class="qmeta"><span>奖励：{escape(reward_str)}</span>'
        + (f'<span>指引：{escape(q.get("trackerHint", ""))}</span>' if q.get("trackerHint") else "")
        + '</div></article>'
    )


def load_live_chapters() -> list[dict]:
    """直接读取 storylines.json 并以实机 chapter_*_content_plan.tres 的主/支线列表为准。"""
    payload = json.loads(read(STORYLINE))
    out = []
    for raw in payload.get("chapters", []):
        ch = dict(raw)
        num = int(ch["number"])
        plan_path = GAME / "data/chapters" / f"chapter_{num}_content_plan.tres"
        if plan_path.exists():
            plan = read(plan_path)
            plan_main = string_array(plan, "main_quest_ids")
            if plan_main:
                # 保留 storylines.json 里已排序的顺序，补全 plan 里新增的主线
                ordered = [q for q in ch.get("mainQuestIds", []) if q in plan_main]
                for q in plan_main:
                    if q not in ordered:
                        ordered.append(q)
                ch["mainQuestIds"] = ordered
            ch["sideQuestIds"] = string_array(plan, "side_quest_ids")
        out.append(ch)
    return out


def build_unified_html() -> None:
    existing = read(STORY_HTML) if STORY_HTML.exists() else ""
    media_sections = extract_existing_media_sections(existing)
    chapters = load_live_chapters()
    all_quests = build_quests()
    by_id = {q["id"]: q for q in all_quests}
    bounties = parse_bounties()
    new_skills = parse_new_skills()

    # 按章节归类新增门派/茗雾/散修任务
    extra_sect_quests = [q for q in all_quests if q["id"].startswith(("q_sect_", "q_mingwu_", "q_wanderer_"))]
    chapter_blocks = []
    linked_ids = set()
    for ch in chapters:
        m_ids = [qid for qid in ch["mainQuestIds"] if qid in by_id]
        s_ids = [qid for qid in ch["sideQuestIds"] if qid in by_id]
        b_ids = [qid for qid in ch.get("branchQuestIds", []) if qid in by_id]
        ch_extra = [q["id"] for q in extra_sect_quests if q.get("startsInChapter") == ch["number"] and q["id"] not in s_ids]
        for qid in m_ids + s_ids + b_ids + ch_extra:
            linked_ids.add(qid)
        main_html = "".join(render_quest_card(by_id[qid]) for qid in m_ids)
        side_html = "".join(render_quest_card(by_id[qid]) for qid in s_ids + ch_extra)
        branch_html = "".join(render_quest_card(by_id[qid]) for qid in b_ids)
        choices = "、".join(x["title"] for x in ch.get("choices", []))
        chapter_blocks.append(
            f'<details class="chapter" open>'
            f'<summary><span>第 {ch["number"]} 章</span><strong>{escape(ch["title"])}</strong>'
            f'<small>{len(m_ids)} 主线 · {len(s_ids) + len(ch_extra)} 支线</small></summary>'
            f'<p class="objective">{escape(ch["objective"])}</p>'
            + (f'<p class="choices">关键抉择：{escape(choices)}</p>' if choices else "")
            + f'<h3>主线任务</h3><div class="qgrid">{main_html}</div>'
            + (f'<h3>章内支线与门派/散修分流</h3><div class="qgrid">{side_html}</div>' if side_html else "")
            + (f'<h3>门派与分支替代线</h3><div class="qgrid">{branch_html}</div>' if branch_html else "")
            + '</details>'
        )

    unassigned = [q for q in all_quests if q["id"] not in linked_ids and not q.get("retired")]
    if unassigned:
        chapter_blocks.append(
            f'<details class="chapter"><summary><span>大世界 / 跨章</span><strong>自由奇遇与悬赏相关任务</strong>'
            f'<small>{len(unassigned)} 项</small></summary>'
            f'<div class="qgrid">{"".join(render_quest_card(q) for q in unassigned)}</div></details>'
        )

    # 六条门路与茗雾双结局专题表
    faction_rows = [
        ("武当派（正派）", "悬脉辨毒、借道门旧籍核验死名活账", "《观脉辨毒》《太极清源》", "汇入武林会盟正义主结局"),
        ("华山派（正派）", "剑痕辨伪烈云变招、雪岭追查外叛", "《孤峰验剑痕》《追回紫霞残谱》", "汇入武林会盟正义主结局"),
        ("古峰堡（正派）", "雪岭重甲先锋护粮、持信物与烈云旧部核账停火", "《重甲护赈粮》《断崖立盟誓》", "汇入武林会盟正义主结局"),
        ("凌月阁（正派）", "暗码追截假讯、掩护证人暗渡抵营", "《月夜追密信》《清扫暗桩网》", "汇入武林会盟正义主结局"),
        ("茗雾山庄（高难潜伏线）", "3 道挑拨暗令（洛阳离间 / 雪岭嫁祸 / 林西夜袭），均可在【照令执行】与【将计就计·暗度陈仓（高难）】间抉择", "《暗令一～三》《清雾守道》+ 刑樊天生死的抉择", "<b>特殊好结局「清雾守道」</b>（里应外合掀翻苏雾笙、刑樊天幸存） / <b>悲壮结局「雾尽残灯」</b>（醒悟太迟、正道重创、刑樊天牺牲）"),
        ("江湖散修（自由探索线）", "无门墙拘束，收齐 3/5 份《江湖秘闻录》可提前揭穿茗雾与薛影阴谋；四位奇人专属传艺，秘闻绝学无冲突直学", "《五录揭雾》+ 沧浪钓叟 / 独臂刀客 / 古碑盲僧 / 绝壁剑隐（7 门散修武学心法）", "提前揭雾汇入终局，兼具最高自由度"),
    ]
    faction_table = (
        '<div class="scroll"><table><thead><tr><th>门路</th><th>主线差异与核心体验</th><th>专属支线与奇遇</th><th>终局走向</th></tr></thead><tbody>'
        + "".join(f"<tr><td><b>{a}</b></td><td>{b}</td><td>{c}</td><td>{d}</td></tr>" for a, b, c, d in faction_rows)
        + "</tbody></table></div>"
    )

    # 散修武学与秘闻绝学表
    skill_rows = "".join(
        f'<tr><td><b>{escape(s["name"])}</b><br><code>{escape(s["id"])}</code></td>'
        f'<td>{"心法" if s["is_internal"] else "招式"} · 内力 {s["mp"]}</td>'
        f'<td>{"散修专属" if s["school"] == "wanderer" else "秘闻绝学（散修直学 / 五派须自废冲突旧功）"}</td>'
        f'<td>{escape(s["desc"])}</td></tr>'
        for s in new_skills
    )
    skill_table = f'<div class="scroll"><table><thead><tr><th>武学 / 心法</th><th>类别与消耗</th><th>习得规则</th><th>战术效果</th></tr></thead><tbody>{skill_rows}</tbody></table></div>'

    # 四阶通缉榜表
    city_zh = {"luoyang": "洛阳府", "bianzhou": "汴州府", "xiangzhou": "襄州城", "jinling": "金陵府", "qinghe": "清河镇", "redrock": "赤岩镇"}
    bounty_rows = "".join(
        f'<tr><td><b>{escape(b["tier"])}</b></td><td>{escape(city_zh.get(b["city"], b["city"]))}</td>'
        f'<td><b>{escape(b["name"])}</b>「{escape(b["title"])}」</td>'
        f'<td>{b["lv_min"]}～{b["lv_max"]} 级</td>'
        f'<td>{b["gold"]} 两 · 声望 +{b["rep"]}</td><td>{escape(b["desc"])}</td></tr>'
        for b in bounties
    )
    bounty_table = f'<div class="scroll"><table><thead><tr><th>阶位</th><th>发榜州府</th><th>通缉要犯</th><th>建议等级</th><th>赏格</th><th>案情与战术提示</th></tr></thead><tbody>{bounty_rows}</tbody></table></div>'

    # 五座恶名山寨表
    strongholds = [
        ("黑风岭山寨", "中原北麓山林", "8～10 级", "铁臂阎罗·雷震山（重甲守势）", "先破甲再重外功爆发", "180 两 · 声望 +35 · 解锁药方《活血散》"),
        ("青蟒坞水寨", "江南芦荡深处", "12～14 级", "翻江蛟·戚横舟（真气护体＋毒兵）", "内功叠内伤震脉破盾，备解毒丹", "280 两 · 声望 +45 · 解锁药方《凝气丹》"),
        ("赤煞崖匪巢", "赤岩西域戈壁", "15～17 级", "沙狼王·巴图尔（重甲连斩）", "破甲外功集火，留意高伤重劈", "420 两 · 声望 +60 · 玄铁重甲＋铁矿"),
        ("断魂谷恶人窟", "南疆毒瘴幽谷", "18～20 级", "五毒散人·娄孤煞（真气＋烈毒封脉）", "内功震脉速破，佩丹砂佩/冰心玉", "560 两 · 声望 +80 · 解锁药方《大还丹》"),
        ("鬼哭峰血寨", "东海绝险雪崖", "22～24 级", "血刀狂魔·厉沧海（双态宗师切换）", "外破甲/内震脉/叠毒多系协同破局", "800 两 · 声望 +120 · 虎啸刀＋立碑传颂"),
    ]
    stronghold_table = (
        '<div class="scroll"><table><thead><tr><th>山寨</th><th>地域</th><th>推荐等级</th><th>寨主与守势</th><th>推荐战术</th><th>拔寨奖励</th></tr></thead><tbody>'
        + "".join(f"<tr><td><b>{a}</b></td><td>{b}</td><td>{c}</td><td>{d}</td><td>{e}</td><td>{f}</td></tr>" for a, b, c, d, e, f in strongholds)
        + "</tbody></table></div>"
    )

    total_main = sum(len(c["mainQuestIds"]) for c in chapters)
    total_side = len([q for q in all_quests if q.get("kind") != "main" and not q.get("retired")])
    now_str = datetime.now().strftime("%Y-%m-%d")

    html = f'''<!doctype html>
<html lang="zh-CN"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>江湖全录 · 任务卷宗与剧情演出（统一权威版）</title>
<style>
:root{{color-scheme:light;--ink:#23372f;--green:#205d51;--paper:#f6f2e6;--edge:#c9c3ad;--muted:#535e52;--red:#873b2b;--gold:#9c6f22}}
*{{box-sizing:border-box}}body{{margin:0;background:var(--paper);color:var(--ink);font:16px/1.7 "Microsoft YaHei",sans-serif}}
h1,h2,h3,strong,summary{{font-family:"Noto Serif SC","Songti SC","SimSun",serif}}
h1{{font-size:clamp(34px,5vw,56px);letter-spacing:.06em;margin:.3em 0 .1em}}
h2{{font-size:clamp(25px,3.6vw,34px);margin:0 0 .4em}}
h3{{font-size:20px;margin:1.1em 0 .4em;color:var(--green)}}
p{{margin:.45em 0 .9em}}a{{color:var(--green);text-underline-offset:3px}}
header{{background:#173e35;color:#fff9e8;border-bottom:5px solid #b79962}}header a{{color:#e5dcc2}}
header nav,.wrap,main{{width:min(1200px,94%);margin:auto}}
header nav{{display:flex;flex-wrap:wrap;gap:1.3em;padding:16px 0;border-bottom:1px solid #527064}}
header nav a[aria-current]{{color:#fff;font-weight:bold}}
.wrap{{padding:16px 0 28px}}.wrap p{{color:#e4e3d2;max-width:56em}}
.stats{{display:flex;flex-wrap:wrap;gap:18px 42px}}.stats div{{display:grid}}.stats b{{font:34px Georgia,serif;color:#f0d398}}.stats span{{font-size:14px}}
.sections{{display:flex;gap:14px 20px;flex-wrap:wrap;margin:20px 0;padding:10px 14px;background:#efe9d8;border:1px solid var(--edge);border-radius:4px}}
.sections a{{font-weight:bold}}
main>section{{margin:32px 0;border-top:2px solid var(--edge);padding-top:18px}}
details{{border-bottom:1px solid var(--edge);padding:10px 0}}summary{{cursor:pointer;font-weight:bold}}summary:hover{{color:var(--green)}}
.chapter summary span{{font-size:14px;color:var(--muted);margin-right:14px}}.chapter strong{{font-size:21px}}.chapter small{{display:inline;margin-left:14px;color:var(--muted)}}
.qgrid{{display:grid;grid-template-columns:repeat(auto-fill,minmax(330px,1fr));gap:12px;margin:8px 0 14px}}
.qcard{{background:#fbf8ee;border:1px solid var(--edge);border-left:4px solid var(--green);border-radius:4px;padding:10px 12px}}
.qhead{{display:flex;flex-wrap:wrap;align-items:baseline;gap:8px;margin-bottom:4px}}
.badge{{background:#1f584d;color:#fff;font-size:12px;padding:1px 7px;border-radius:3px}}
.qmeta{{display:flex;flex-wrap:wrap;gap:10px 18px;font-size:13px;color:var(--gold)}}
.muted{{color:var(--muted);font-size:14px}}
small,code{{color:var(--muted);font-size:13px;overflow-wrap:anywhere}}
.filters{{display:flex;flex-wrap:wrap;align-items:end;gap:12px}}.filters label{{display:grid;font-size:14px}}
.filters input,.filters select,button{{font:inherit;color:var(--ink);background:#fffdf3;border:1px solid var(--edge);border-radius:3px;padding:5px 10px}}
.line{{display:grid;grid-template-columns:minmax(110px,18%) 1fr;border-bottom:1px solid var(--edge);padding:12px 0;gap:16px}}
.line p{{margin:0}}.listen{{cursor:pointer;font-size:13px;margin:5px 5px 0 0;color:var(--green)}}
.scroll{{overflow:auto;max-width:100%}}table{{width:100%;border-collapse:collapse;font-size:14px;background:#fbf8ee}}
th,td{{padding:9px;text-align:left;border-bottom:1px solid var(--edge);vertical-align:top}}th{{color:var(--green);background:#ede6d3}}
.player{{position:sticky;bottom:0;background:#e6e7d5;border:1px solid var(--edge);padding:8px 12px;z-index:3}}
.player audio{{vertical-align:middle;height:35px;max-width:100%}}.player button{{float:right;cursor:pointer}}
.callout{{background:#eef4ef;border-left:4px solid var(--green);padding:12px 16px;margin:12px 0}}
[hidden]{{display:none!important}}footer{{padding:22px 0 42px;color:var(--muted)}}
</style></head><body><header>
<nav aria-label="资料页导航"><a href="equipment-skill-catalog.html">装备与武学</a><a aria-current="page" href="story-media-catalog.html">江湖全录（任务·门路·剧情统一版）</a><a href="stage-progression-catalog.html">阶段成长</a></nav>
<div class="wrap"><h1>江湖全录 · 任务剧情与大世界卷宗</h1>
<p>已将原「任务卷宗」与「剧情与演出」合并为唯一权威卷宗：完整收录八章主支线、六条门路（四大正派/茗雾高难潜伏双结局/散修奇遇）、三系战术战斗与《分心双运诀》、四阶州府通缉榜、五座恶名山寨及语音演出核查。</p>
<div class="stats">
<div><b>{total_main}</b><span>八章主线任务</span></div>
<div><b>{total_side}</b><span>支线与门派/散修任务</span></div>
<div><b>{len(bounties)}</b><span>四阶州府通缉案（2～24级）</span></div>
<div><b>5</b><span>大世界恶名山寨（三章开放）</span></div>
<div><b>6</b><span>门派与散修路线（含茗雾双终局）</span></div>
</div></div></header><main>
<nav class="sections" aria-label="本页目录">
<a href="#chapters">八章主线与支线</a>
<a href="#factions">六条门路与茗雾双结局</a>
<a href="#combat">三系破局战斗与分心双运诀</a>
<a href="#bounties">四阶通缉榜与五座山寨</a>
<a href="#voice">对白配音核查</a>
<a href="#music">场景音乐</a>
<a href="#staging">现场演出</a>
</nav>

<section id="chapters"><h2>一、八章主线与支线任务全录</h2>
<div class="callout"><b>江湖格局对照：</b>烈云盟外霸内乱（类日月神教，实有正统旧部与被嫁祸冤情）；茗雾山庄表面名门正派实则暗中构陷（类嵩山派）；武当、华山、古峰、凌月为四大正派；另有无门无派的「散修」自由探索之路。</div>
{"".join(chapter_blocks)}
</section>

<section id="factions"><h2>二、六条门路差异、散修奇遇与茗雾双结局</h2>
{faction_table}
<h3>散修专属七门武学与江湖秘闻绝学（含五派自废散功规则）</h3>
<div class="callout"><b>经脉冲突机制：</b>《分心双运诀》与《五毒蚀骨掌》均可通过收集《江湖秘闻录》参悟。<b>散修</b>无门墙束缚可直接兼修；<b>五大门派弟子</b>亦可学习，但须在确认界面主动<b>自废散功</b>一门已学本门冲突武功/心法（已耗阅历不返还），重塑经脉后方可习得。</div>
{skill_table}
</section>

<section id="combat"><h2>三、三系战术破局体系与《分心双运诀》</h2>
<div class="callout">
<p><b>1. 外功破甲链：</b>面对【重甲护身】强敌（如铁臂阎罗、沙狼王、曲影），未破甲时外功受阻；先施破甲招式（如《破门一棍》《无门破锋斩》）挂上 <code>armor_break</code>，后续外功直击触发 <b>+35% 破甲外伤</b>。</p>
<p><b>2. 内功震脉链：</b>面对【真气护体】强敌（如翻江蛟、娄孤煞、玄尘子），纯外功被卸力 35%；先以内功/点穴叠【内伤】至 30/65 层，再以内功爆发触发 <b>+30% / +50% 震脉内爆</b>。</p>
<p><b>3. 无视防御叠层毒伤：</b>普通毒与烈毒（如《五毒蚀骨掌》）均<b>无视目标防御</b>每回合固定掉血，最高叠加 3 层，最宜多人拉锯与超高防 Boss 战。</p>
<p><b>4. 原创绝学《分心双运诀》：</b>当回合防御 +50%，下一自身回合获得 <b>2 次连续行动</b>（如破甲→外功爆发或叠内伤→内功绝杀），冷却 3 回合、用毕即消，避免无脑连动失衡。</p>
</div>
</section>

<section id="bounties"><h2>四、四阶州府通缉榜与第三章后五座恶名山寨</h2>
<p>在任意大世界/城镇按 <code>M</code> 打开舆图，即可直接从底部活动栏进入<b>【州府通缉榜】</b>（洛阳府榜进入即可揭单，不再受查案门槛锁死）或<b>【恶名山寨】</b>（第三章择定门路后开放）。</p>
<h3>四阶州府通缉榜（全 {len(bounties)} 案）</h3>
{bounty_table}
<h3>大世界五座恶名山寨（第三章后开放 · 锄强扶弱）</h3>
{stronghold_table}
</section>

{media_sections}

<footer>云影侠传 · 江湖全录统一权威版 · 更新于 {now_str}</footer></main>
<script>
const rows=Array.from(document.querySelectorAll('.line'));
const search=document.querySelector('#voice-search'),filter=document.querySelector('#voice-filter'),played=document.querySelector('#played'),more=document.querySelector('#more');
if(search&&filter&&played&&more){{
let limit=30;
function showLines(){{const q=search.value.trim().toLowerCase();let count=0;for(const row of rows){{const ok=(!played.checked||row.dataset.played==='1')&&(!filter.value||row.dataset.status===filter.value||row.dataset.proof===filter.value)&&(!q||row.textContent.toLowerCase().includes(q));if(ok)count++;row.hidden=!ok||count>limit;}}
const vc=document.querySelector('#voice-count');if(vc)vc.textContent='共 '+count+' 条，当前显示 '+Math.min(limit,count)+' 条';more.hidden=count<=limit;}}
search.addEventListener('input',()=>{{limit=30;showLines()}});for(const control of [filter,played])control.addEventListener('change',()=>{{limit=30;showLines()}});more.addEventListener('click',()=>{{limit+=30;showLines()}});showLines();
}}
const panel=document.querySelector('#player');
if(panel){{
const audio=panel.querySelector('audio'),now=panel.querySelector('#now');
document.addEventListener('click',event=>{{const button=event.target.closest('.listen');if(!button)return;audio.src=button.dataset.src;now.textContent=decodeURIComponent(button.dataset.src.split('/').pop());panel.hidden=false;audio.play().catch(()=>{{now.textContent='音频未播放，请检查项目音频路径或点播放重试。'}});}});
const cp=document.querySelector('#close-player');if(cp)cp.addEventListener('click',()=>{{audio.pause();panel.hidden=true;}});
}}
</script></body></html>'''

    STORY_HTML.write_text(html, encoding="utf-8")

    # 原 quest-catalog.html 保留为轻量锚点跳转页，避免历史链接 404
    redirect_html = '''<!doctype html>
<html lang="zh-CN"><head><meta charset="utf-8">
<title>任务卷宗已并入江湖全录</title>
<meta http-equiv="refresh" content="0;url=story-media-catalog.html">
<script>location.replace("story-media-catalog.html" + (location.hash || "#chapters"));</script>
</head><body style="font:16px/1.8 'Microsoft YaHei',sans-serif;padding:40px;background:#f6f2e6;color:#23372f;">
<p>原「任务卷宗」与「剧情与演出」已合并为唯一权威版《江湖全录》。若未自动跳转，请点击：<a href="story-media-catalog.html#chapters">前往江湖全录 · 任务剧情与大世界卷宗</a>。</p>
</body></html>'''
    QUEST_HTML.write_text(redirect_html, encoding="utf-8")
    print(f"Unified catalog built: {STORY_HTML} ({len(html)} bytes), main={total_main}, side={total_side}, bounties={len(bounties)}, new_skills={len(new_skills)}")
    print(f"Redirect written: {QUEST_HTML}")


if __name__ == "__main__":
    build_unified_html()
