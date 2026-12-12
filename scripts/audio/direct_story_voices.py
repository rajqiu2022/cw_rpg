"""Direct Mandarin takes from Godot's audit_story_media.gd snapshot.

Run with the project's Edge 7.3.1 runtime, PyAV and numpy. Output is staged
outside the project. Existing AudioManager segment order and bus routing apply.
"""

import argparse
import asyncio
import hashlib
import io
import json
import re
import sys
from pathlib import Path

import av
import numpy as np

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(
    0,
    str(
        ROOT
        / "assets/processed/audio/wuxia_voice_sfx_expansion_20261022/runtime/edge_tts_731"
    ),
)
import edge_tts

sys.path.insert(0, str(ROOT / "scripts"))
from gen_dialog_voices import VOICE_MAP

# Rate (%), pitch (Hz), volume (%). Direct each beat relative to its actor.
DELIVERY = {
    "嘉许": (5, 3, 2),
    "怀念": (-7, -1, -4),
    "试探": (-4, 2, -3),
    "爽朗": (9, 4, 3),
    "亲近": (-2, 2, -2),
    "交谈": (0, 0, 0),
    "探问": (-2, 2, -1),
    "推证": (-4, -1, -1),
    "警觉": (5, 2, -2),
    "急救": (12, 4, 3),
    "截令": (9, 3, 5),
    "宣威": (-4, -4, 5),
    "压迫": (-8, -5, 2),
    "低诉": (-9, -3, -5),
    "坦白": (-7, -2, -3),
    "释然": (-3, 2, -2),
    "宽慰": (-6, 1, -3),
    "坚决": (0, -3, 2),
    "指路": (2, 1, 0),
    "静叙": (-6, -2, -3),
    "悬念": (-8, -3, -4),
    "奔急": (7, 1, 1),
    "温叙": (-3, 1, -2),
}
# Scene cues take precedence over vocabulary shared by different story beats.
SCENES = {
    "ch1_s3_bound_man": "低诉",
    "ch1_side_caravan_victory": "释然",
    "ch2_moon_guqin_turnin": "怀念",
    "ch2_hideout_intro": "推证",
    "ch2_forest_ambush_intro": "试探",
    "ch3_assembly_review": "推证",
    "ch4_heal_veteran_turnin": "宽慰",
    "ch5_patrol_pay": "嘉许",
    "ch6_qiyun_letter": "低诉",
    "ch7_su_signed_directive": "推证",
    "ch8_aftermath_zhuwei": "释然",
    "ch8_aftermath_lieyun": "坦白",
    "ch8_aftermath_luoyang": "推证",
    "ch8_su_first_confrontation": "试探",
    "ch8_su_final_common": "压迫",
    "ch1_road_intro": "悬念",
    "ch1_road_corpse": "警觉",
    "ch1_corpse_examine": "警觉",
    "ch1_s2_crying_woman": "急救",
    "ch1_s2_crying_woman_waiting": "低诉",
    "ch1_s2_crying_woman_turnin": "释然",
    "ch1_s2_crying_woman_done": "宽慰",
    "ch2_rescue_yue_intro": "警觉",
    "ch2_rescue_victory": "推证",
    "ch3_tomb_battle": "压迫",
    "ch3_tomb_result": "推证",
    "ch4_temple_ambush": "警觉",
    "ch4_canal_battle": "奔急",
    "ch4_canal_result": "推证",
    "ch5_false_banner_boss_prebattle": "宣威",
    "ch5_mine_survivor_testimony": "低诉",
    "ch6_archive_prebattle": "压迫",
    "ch6_master_confrontation": "坦白",
    "ch6_master_after_choice": "宽慰",
    "ch7_witness_protection_choice": "坚决",
    "ch7_mingwu_clerk_witness_alerted": "低诉",
    "ch7_mingwu_clerk_witness_direct": "坦白",
    "ch8_false_order_prebattle": "警觉",
    "ch8_su_final_victory": "坦白",
    "ch8_linxi_final_return": "温叙",
}
LINES = {
    "ch1_return_to_master": {"n10": "宽慰"},
    "ch2_forest_ambush_intro": {"start": "压迫", "n2": "试探"},
    "ch5_false_banner_boss_prebattle": {"b": "坚决", "c": "压迫"},
    "ch8_su_first_confrontation": {"converge": "坚决"},
    "ch8_relationship_qi_yunsheng": {"together": "亲近", "independent": "释然"},
    "ch8_relationship_yuewuheng": {"together": "亲近", "independent": "释然"},
    "ch8_relationship_zhao_siying": {"together": "亲近", "independent": "释然"},
    "ch1_intro_narration": {"n3": "悬念", "n4": "温叙", "n5": "静叙"},
    "ch1_road_corpse": {
        "discover": "急救",
        "start": "悬念",
        "n2": "推证",
        "n4": "压迫",
        "n5": "探问",
        "n6": "压迫",
        "n7": "坚决",
    },
    "ch1_s2_crying_woman": {"accept": "宽慰"},
    "ch2_rescue_yue_intro": {"start": "悬念", "n2": "坚决", "n3": "急救"},
    "ch2_rescue_victory": {
        "start": "释然",
        "rescue_first": "急救",
        "courier_first": "坚决",
    },
    "ch4_canal_result": {"b": "急救", "rescue_first": "释然", "pursue_first": "坚决"},
    "ch6_master_confrontation": {"protect": "坚决", "converge": "宽慰"},
    "ch8_false_order_prebattle": {
        "assembly": "警觉",
        "declare": "宣威",
        "challenge": "截令",
        "draw": "压迫",
        "shield": "坚决",
    },
    "ch8_su_final_victory": {
        "start": "悬念",
        "su": "压迫",
        "player": "坚决",
        "master": "坦白",
        "end": "静叙",
    },
    "ch8_linxi_final_return": {
        "start": "探问",
        "report": "释然",
        "master": "宽慰",
        "end": "温叙",
    },
}
# For changes of intention inside a line, articulate both halves separately.
TURNS = {
    ("ch1_road_corpse", "discover"): ("过去看看", "警觉", "急救", 95),
    ("ch1_road_corpse", "start"): ("不——", "静叙", "悬念", 310),
    ("ch1_road_corpse", "n2"): ("凶手没走远", "推证", "警觉", 220),
    ("ch1_road_corpse", "n6"): ("最后给你三息", "压迫", "宣威", 260),
    ("ch1_s2_crying_woman", "start"): ("他们往城西", "急救", "坚决", 180),
    ("ch1_s2_crying_woman_turnin", "start"): ("这些银两", "释然", "宽慰", 180),
    ("ch2_rescue_yue_intro", "n2"): ("我封他退路", "警觉", "坚决", 120),
    ("ch2_rescue_yue_intro", "n3"): ("一起上", "宽慰", "截令", 150),
    ("ch2_rescue_victory", "start"): ("若你晚来", "释然", "低诉", 200),
    ("ch3_tomb_battle", "b"): ("一个也不能", "压迫", "坚决", 160),
    ("ch4_canal_result", "b"): ("东岸", "急救", "坚决", 120),
    ("ch5_false_banner_boss_prebattle", "start"): ("山下的人", "探问", "压迫", 210),
    ("ch5_false_banner_boss_prebattle", "b"): ("谁给你的密令", "坚决", "截令", 185),
    ("ch5_mine_survivor_testimony", "start"): ("旗是烈云的样子", "低诉", "推证", 230),
    ("ch6_master_confrontation", "start"): ("我要听你", "推证", "坚决", 215),
    ("ch6_master_confrontation", "master"): ("可我也", "坦白", "低诉", 320),
    ("ch7_pulse_case", "start"): ("少侠若往档房去", "低诉", "探问", 200),
    ("ch7_pulse_case", "accept"): ("巡守一人", "指路", "警觉", 150),
    ("ch6_master_confrontation", "converge"): ("拿着它", "坦白", "警觉", 220),
    ("ch8_false_order_prebattle", "declare"): ("五派若再袒护", "宣威", "压迫", 230),
    ("ch8_false_order_prebattle", "challenge"): ("副卷上", "截令", "推证", 130),
    ("ch8_false_order_prebattle", "draw"): ("让开", "压迫", "截令", 245),
    ("ch8_false_order_prebattle", "shield"): ("要动他们", "宽慰", "坚决", 210),
    ("ch8_su_final_victory", "start"): ("第三声没有响", "奔急", "悬念", 350),
    ("ch8_linxi_final_return", "master"): ("往后若有人", "坦白", "宽慰", 230),
}


def direction(scene, node, actor, words):
    if node in LINES.get(scene, {}):
        return LINES[scene][node]
    if scene in SCENES:
        return SCENES[scene]
    if actor == "旁白":
        if re.search("伏击|尸体|血迹|黑影|脚步声|杀气", words):
            return "悬念"
        if re.search("冲出|追来|起火|火光|逼近", words):
            return "奔急"
        return "静叙"
    if re.search("救命|快走|快救|来不及|撑不住", words):
        return "急救"
    if re.search("住手|且慢|放肆|休想", words):
        return "截令"
    if re.search("别出声|有人来了|小心|当心", words):
        return "警觉"
    if re.search("灭口|受死|一个不留|别想活|封口", words):
        return "压迫"
    if re.search("是我改|是我的错|瞒了|愧对|不敢说", words):
        return "坦白"
    if re.search("别怕|放心|保重|莫急|慢慢来", words):
        return "宽慰"
    if "哈哈" in words:
        return "爽朗"
    if re.search("多谢|幸好|总算|太好了", words):
        return "释然"
    if re.search("不见了|未归|失踪|熬不住", words):
        return "低诉"
    if "？" in words or "?" in words:
        return "探问"
    if re.search("印泥|证词|落款|笔迹|货单|封签|墨迹|账册", words):
        return "推证"
    if re.search("往东|往西|去找|带去|到那", words):
        return "指路"
    # Consider what each side is doing in this scene, including lines that
    # never explicitly say how the speaker feels.
    if re.search(r"_(?:prebattle|battle|ambush|sentries|forced_battle)(?:_|$)", scene):
        return (
            "坚决"
            if actor in ("冷孤云", "唐行舟", "沈青禾", "悦无姮", "赵思颖", "戚云笙")
            else "压迫"
        )
    if re.search(r"_(?:testimony|witness|confession|disclosure)(?:_|$)", scene):
        return "推证" if actor == "冷孤云" else "坦白"
    if re.search(
        r"_(?:evidence|clue|inquiry|investigation|trace|ledger|register|roll|tally|check|receipt)(?:_|$)",
        scene,
    ):
        return "推证"
    if re.search(r"_(?:victory|aftermath|reward|complete|turnin|won)(?:_|$)", scene):
        return "宽慰" if actor in ("刑樊天", "凌霜", "沈青禾", "赵思颖") else "释然"
    if re.search(r"_(?:evacuation|protection|muster|roles)(?:_|$)", scene):
        return "坚决"
    if "_relationship_" in scene:
        return "亲近"
    if "祭师父" in words or "遗愿" in words:
        return "怀念"
    return "交谈"


def casting(actor):
    if actor in ("旁白", "旧船单"):
        return "zh-CN-XiaoxiaoNeural", -2, -5
    if actor == "戚云笙":
        return VOICE_MAP[actor], 0, 0
    if actor == "沈青禾":
        return "zh-CN-XiaoyiNeural", 4, 2
    if actor == "焦急妇人":
        return VOICE_MAP[actor], 0, -3
    if actor == "悦无姮":
        return VOICE_MAP[actor], -1, -2
    if actor == "冷孤云":
        return VOICE_MAP[actor], 1, 1
    if actor == "茗雾假令传使":
        return "zh-CN-YunyangNeural", -1, -3
    if actor in ("杜青衫", "蒙面杀手首领", "茗雾护令客", "江湖散兵"):
        return "zh-CN-YunjianNeural", -2, -6
    if actor in VOICE_MAP:
        return VOICE_MAP[actor], 0, 0
    if re.search("婆|妇|娘|女|姑娘", actor):
        return "zh-CN-XiaoyiNeural", -1, -1
    if re.search("老|道长|僧|师傅|沈伯|先生|棋叟", actor):
        return "zh-CN-YunjianNeural", -4, -3
    if re.search("录|官|书办|吏|府尹|管事|执事|账房|总管|代表|巡捕", actor):
        return "zh-CN-YunyangNeural", -1, -1
    if re.search("护|守|哨|巡|匪|首领|杀手|统领|黑衣|截|焚|蒙面|教习|掌柜|脚夫", actor):
        return "zh-CN-YunjianNeural", 0, -3
    return "zh-CN-YunxiNeural", 0, 1


def segments(text, actor):
    # Preserve the player's actual segment numbering, including BBCode spans.
    text = text.strip()
    if actor == "旁白":
        return [("narr", text)]
    pieces = []
    end = 0
    for m in re.finditer(r"[（(]([^）)]*)[）)]", text, re.DOTALL):
        if text[end : m.start()].strip():
            pieces.append(("dialog", text[end : m.start()]))
        pieces.append(("narr", m[1]))
        end = m.end()
    if text[end:].strip():
        pieces.append(("dialog", text[end:]))
    return pieces


def plan(snapshot):
    jobs = {}
    for dialog in snapshot["dialogs"]:
        scene = dialog["id"]
        if scene in {
            "shop_thanks",
            "sparring_farewell",
            "interior_inn_guest_chatter",
            "interior_inn_traveler_chatter",
        } or scene.endswith("_daily"):
            continue
        for row in dialog["rows"]:
            speakers = (
                [row["speaker"]]
                if row["speaker"]
                else ["旁白"] + [c["speaker"] for c in row.get("candidates", [])]
            )
            for actor in set(speakers):
                for idx, (kind, raw) in enumerate(segments(row["text"], actor), 1):
                    words = re.sub(r"\[[^\]]+\]", "", raw).strip(" （）()\t\r\n")
                    words = re.sub(r"(?<=[。！？；，、…])\s*\n\s*", "", words).replace(
                        "\n", "，"
                    )
                    # The final sentence on screen is a progression hint. Leave
                    # the father's goodbye room to land before showing that hint.
                    if scene == "ch8_linxi_final_return" and row["id"] == "end":
                        words = words.partition("若林西两式")[0]
                    if scene == "ch1_corpse_examine" and row["id"] == "warn":
                        words = words.removeprefix("警觉。")
                    speaker = "旁白" if kind == "narr" else actor
                    if not row["speaker"] and row["text"].lstrip().startswith("[i]"):
                        speaker = "旁白"
                    mood = direction(scene, row["id"], speaker, words)
                    beats = [(words, mood)]
                    gap = 0
                    turn = TURNS.get((scene, row["id"]))
                    if turn and turn[0] in words and not words.startswith(turn[0]):
                        split = words.index(turn[0])
                        beats = [(words[:split], turn[1]), (words[split:], turn[2])]
                        gap = turn[3]
                    # Short parenthetical acting directions are performed by the
                    # adjacent voice. Leave the caption and a brief audible-line gap.
                    if not re.search(r"[\w\u3400-\u9fff]", words) or (
                        kind == "narr"
                        and actor != "旁白"
                        and re.fullmatch(
                            "嗓音沙哑|低声|压低声音|沉吟|轻声|叹气|冷笑|一字一顿|低声道",
                            words.strip("。"),
                        )
                    ):
                        beats = []
                        gap = 160
                    file = f"{scene[:3]}/{scene}/{actor}_{row['id']}_seg{idx:02d}_{kind}.mp3"
                    jobs[file] = {
                        "scene": scene,
                        "node": row["id"],
                        "actor": actor,
                        "speaker": speaker,
                        "beats": beats,
                        "gap": gap,
                    }
    return jobs


def decode(data):
    with av.open(io.BytesIO(data)) as container:
        res = av.AudioResampler(format="flt", layout="mono", rate=24000)
        return np.concatenate(
            [
                y.to_ndarray().ravel()
                for x in [*container.decode(audio=0), None]
                for y in res.resample(x)
            ]
        )


def join(parts, gap):
    silence = np.zeros(round(gap * 24), np.float32)
    samples = []
    for data in parts:
        pcm = decode(data)
        voiced = np.nonzero(np.abs(pcm) > 0.001)[0]
        if not len(voiced):
            raise ValueError("silent take")
        samples.append(pcm[max(0, voiced[0] - 480) : voiced[-1] + 721])
    data = np.concatenate([samples[0], silence, samples[1]]) if samples else silence
    buffer = io.BytesIO()
    with av.open(buffer, "w", format="mp3") as out:
        stream = out.add_stream("libmp3lame", rate=24000)
        stream.layout = "mono"
        stream.bit_rate = 96000
        frame = av.AudioFrame.from_ndarray(
            data.reshape(1, -1), format="flt", layout="mono"
        )
        frame.sample_rate = 24000
        for pkt in stream.encode(frame):
            out.mux(pkt)
        for pkt in stream.encode(None):
            out.mux(pkt)
    return buffer.getvalue()


async def produce(jobs, work):
    sem = asyncio.Semaphore(12)

    async def render(file, job):
        signature = hashlib.sha256(
            json.dumps(
                [job, casting(job["speaker"]), [DELIVERY[b[1]] for b in job["beats"]]],
                ensure_ascii=False,
            ).encode()
        ).hexdigest()
        target = work / "voices" / file
        stamp = work / "state" / (file + ".sha")
        if target.exists() and stamp.exists() and stamp.read_text() == signature:
            return
        voice, base_rate, base_pitch = casting(job["speaker"])
        async with sem:
            for attempt in range(5):
                try:
                    parts = []
                    for words, mood in job["beats"]:
                        rate, pitch, vol = DELIVERY[mood]
                        speech = edge_tts.Communicate(
                            words,
                            voice,
                            rate=f"{base_rate + rate:+d}%",
                            pitch=f"{base_pitch + pitch:+d}Hz",
                            volume=f"{vol:+d}%",
                        )
                        chunks = [
                            c["data"]
                            async for c in speech.stream()
                            if c["type"] == "audio"
                        ]
                        raw = b"".join(chunks)
                        if not raw or np.max(np.abs(decode(raw))) < 0.003:
                            raise ValueError("empty take")
                        parts.append(raw)
                    data = parts[0] if len(parts) == 1 else join(parts, job["gap"])
                    target.parent.mkdir(parents=True, exist_ok=True)
                    target.write_bytes(data)
                    stamp.parent.mkdir(parents=True, exist_ok=True)
                    stamp.write_text(signature)
                    return
                except Exception as exc:
                    if attempt == 4:
                        raise RuntimeError(f"{file}: {exc}") from exc
                    await asyncio.sleep(1 + attempt * 2)

    tasks = [render(k, v) for k, v in jobs.items()]
    errors = []
    for idx, task in enumerate(asyncio.as_completed(tasks), 1):
        try:
            await task
        except RuntimeError as exc:
            errors.append(str(exc))
            print(exc, flush=True)
        if idx % 100 == 0:
            print(f"{idx}/{len(tasks)}", flush=True)
    if errors:
        raise RuntimeError(f"{len(errors)} unfinished takes")


def dynamic_plan(snapshot):
    """Enumerate spoken quest text independently of transient city graph IDs."""
    data = ROOT / "game/data"
    runtime = ROOT / "game/scripts"
    read = lambda path: json.loads(path.read_bytes())
    talks = read(data / "luoyang_culture_integration_20261019x/text_contract.json")
    quests = read(data / "luoyang_culture_candidates_20261019w/manifest.json")["quests"]
    actors = {
        "district_life_yamen_petitioner": "候见乡民",
        "harbour_life_gate_supply_attendant": "货担主人",
        "district_life_yamen_clerk": "书办",
        "luoyang_paper_scholar": "南市书生",
        "harbour_life_docks_booking_attendant": "记货伙计",
        "district_life_market_buyer": "采买妇人",
    }
    jobs = {}

    def add(actor, text):
        if not actor or not text:
            return
        key = hashlib.sha256((actor + "\n" + text).encode()).hexdigest()
        words = re.sub(r"\[[^\]]+\]", "", text).strip()
        mood = direction("", "", actor, words)
        jobs["runtime_story/" + key + ".mp3"] = {
            "scene": "runtime_story",
            "node": key,
            "actor": actor,
            "speaker": actor,
            "beats": [(words, mood)],
            "gap": 0,
        }

    by_path = {d["source"]: d for d in snapshot["dialogs"]}
    inquiries = (runtime / "city/luoyang_cultural_inquiries.gd").read_text("utf8")
    for quest, copy in zip(quests, talks["quests"], strict=True):
        assert copy["quest_id"] == quest["id"]
        for who in quest["actors"]:
            actor = actors[who["npc_id"]]
            for text in [
                *copy["phase_lines"].values(),
                *copy["missing_clue_lines"].values(),
                *copy["wrong_feedback"].values(),
                copy["decline_reply"],
                copy["report_reply"],
                copy["after_reply"],
                copy["after_other_actor"],
                *(
                    talks["common"][k]
                    for k in (
                        "greeting",
                        "culture_topics",
                        "non_issuer_not_started",
                        "accept_confirmation",
                        "report_confirmation",
                        "solve_confirmation",
                    )
                ),
            ]:
                add(actor, text)
            for text in re.findall(r'"' + who["npc_id"] + r'": "([^"]+)"', inquiries):
                add(actor, text)
            for text in re.findall(
                r'(?:RECEIPT|NUMBERS|"q_ch4_side_10_luoshui_letter"): "([^"]+)"',
                inquiries,
            ):
                add(actor, text)
            for name in (
                "offer",
                "clue_1",
                "clue_2",
                "clue_3",
                "solve",
                "report",
                "after",
            ):
                for row in by_path[quest["dialog_paths"][name]]["rows"]:
                    add(row["speaker"] or actor, row["text"])
        for row in copy.get("pickup_sequence", []):
            add(row["speaker"], row["text"])
    add("采买妇人", "我按约亲自来领。请和原记货伙计一起核对，别代我接信。")
    add("记货伙计", "请先核对本人、原条与未拆外封，交接完成后再确认。")
    add(
        "货担主人",
        "你把九数摆出来啦？回南市告诉纸铺的书生，让他把验过的解法记在题板旁吧。",
    )
    cases = (runtime / "bounty/city_warrants.gd").read_text("utf8")
    for case, text in re.findall(
        r'&"([^"]+)": \{\s*"companion":[^\n]+\s*"testimony": "([^"]+)"', cases
    ):
        definition = (data / "bounties" / (case + ".tres")).read_text("utf8")
        add(re.search(r'^display_name = "([^"]+)"', definition, re.MULTILINE)[1], text)
    add("冷孤云", "大人，我来查验榜案。")
    for name in re.findall(
        r',"([^"\n]+)"\],',
        cases.split("const OFFICES :=")[1].split("const OFFICER_ART")[0],
    ):
        add(name, "若已揭榜，按线报找人。取得物证再来本衙验缴；只有口供，不能销案。")
    add("冷孤云", "还在查找。等有了结果，我会回来告诉你。")
    titles = {}
    for path in (data / "quests").rglob("*.tres"):
        source = path.read_text("utf8")
        title = re.search(r'^title = "(.*?)"', source, re.MULTILINE)
        qid = re.search(r'^quest_id = &?"(.*?)"', source, re.MULTILINE)
        if title and qid:
            titles[qid[1]] = title[1]
    for d in snapshot["dialogs"]:
        source = (ROOT / "game" / d["source"][6:]).read_text("utf8")
        for chunk in source.split("[sub_resource"):
            for qid in re.findall(r'accept_quest = &"([^"]+)"', chunk):
                for row in d["rows"]:
                    if qid in titles:
                        for actor in [
                            row["speaker"],
                            *[c["speaker"] for c in row.get("candidates", [])],
                        ]:
                            if actor and actor not in ("旁白", "冷孤云"):
                                add(actor, "“" + titles[qid] + "”有进展了吗？")
    return jobs


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("snapshot", type=Path)
    parser.add_argument("work", type=Path)
    args = parser.parse_args()
    snapshot = json.loads(args.snapshot.read_bytes())
    jobs = plan(snapshot)
    jobs.update(dynamic_plan(snapshot))
    # The protagonist's dedicated recording must survive an NPC voice rebuild.
    jobs = {path: job for path, job in jobs.items() if job["speaker"] != "冷孤云"}
    args.work.mkdir(parents=True, exist_ok=True)
    (args.work / "direction.json").write_text(
        json.dumps(jobs, ensure_ascii=False, indent=1), encoding="utf8"
    )
    print(f"{len(jobs)} takes", flush=True)
    asyncio.run(produce(jobs, args.work))
