"""可断点续传、支持并发的海外本地化批量翻译管线：读取 extracted_catalog.csv，
结合武侠术语表 wuxia_glossary.csv，分批调用 .env 中配置的 OpenAI/OKRouter 兼容接口
生成 game/data/i18n/catalog_en.csv（启动游戏即由 LocalizationManager 自动加载）。"""

import argparse
import concurrent.futures
import csv
import json
import os
import time
import urllib.error
import urllib.request

GAME_ROOT = r"f:\Code\RPG_GAME\game"
IN_CSV = os.path.join(GAME_ROOT, "data", "i18n", "extracted_catalog.csv")
GLOSSARY_CSV = os.path.join(GAME_ROOT, "data", "i18n", "wuxia_glossary.csv")
OUT_CSV = os.path.join(GAME_ROOT, "data", "i18n", "catalog_en.csv")


def load_env_map() -> dict[str, str]:
    env: dict[str, str] = {}
    for fname in (".env", ".env.local"):
        p = os.path.join(r"f:\Code\RPG_GAME", fname)
        if not os.path.isfile(p):
            continue
        for line in open(p, encoding="utf-8", errors="ignore"):
            s = line.strip()
            if not s or s.startswith("#") or "=" not in s:
                continue
            k, v = s.split("=", 1)
            env[k.strip()] = v.strip().strip('"').strip("'")
    return env


def load_glossary() -> str:
    if not os.path.isfile(GLOSSARY_CSV):
        return ""
    lines = []
    for r in csv.DictReader(open(GLOSSARY_CSV, encoding="utf-8-sig")):
        if r.get("zh_CN") and r.get("en"):
            lines.append(f"- {r['zh_CN']} => {r['en']}")
    return "\n".join(lines)


def translate_batch(
    items: list[dict], glossary: str, api_key: str, base_url: str, model: str, retries: int = 3
) -> dict[str, str]:
    payload_map = {r["key"]: r["zh_CN"] for r in items}
    system_prompt = (
        "You are a professional literary translator localizing a classic Chinese Wuxia RPG "
        "(Chronicles of Cloud & Shadow / 云影侠传) for overseas Steam English players.\n"
        "Rules:\n"
        "1. Preserve ALL BBCode tags ([color=#...], [/color], [b], [font_size=...]) and format placeholders (%s, %d, %%.1f, \\n) verbatim.\n"
        "2. Keep UI labels concise so they fit game buttons/panels.\n"
        "3. Use atmospheric, natural Wuxia English and follow this glossary:\n" + glossary + "\n"
        "4. Return ONLY a valid JSON object mapping each input key to its English translation."
    )
    body = json.dumps(
        {
            "model": model,
            "temperature": 0.2,
            "response_format": {"type": "json_object"},
            "messages": [
                {"role": "system", "content": system_prompt},
                {"role": "user", "content": json.dumps(payload_map, ensure_ascii=False)},
            ],
        }
    ).encode("utf-8")
    url = base_url.rstrip("/")
    if not url.endswith("/chat/completions"):
        url += "/chat/completions"

    last_err = ""
    for attempt in range(retries):
        try:
            req = urllib.request.Request(
                url,
                data=body,
                headers={"Authorization": f"Bearer {api_key}", "Content-Type": "application/json"},
            )
            with urllib.request.urlopen(req, timeout=120) as resp:
                data = json.loads(resp.read().decode("utf-8"))
                content = data["choices"][0]["message"]["content"].strip()
                if content.startswith("```"):
                    content = content.split("\n", 1)[1].rsplit("```", 1)[0].strip()
                parsed = json.loads(content)
                if isinstance(parsed, dict):
                    return {str(k): str(v) for k, v in parsed.items() if str(v).strip()}
        except Exception as e:
            last_err = str(e)
            time.sleep(1.5 * (attempt + 1))
    raise RuntimeError(f"Batch failed after {retries} attempts: {last_err}")


def save_output(rows: list[dict], existing: dict[str, str]) -> None:
    tmp = OUT_CSV + ".tmp"
    with open(tmp, "w", encoding="utf-8", newline="") as f:
        w = csv.writer(f)
        w.writerow(["key", "zh_CN", "en"])
        for r in rows:
            k = r["key"]
            if k in existing and existing[k].strip():
                w.writerow([k, r["zh_CN"], existing[k].strip()])
    os.replace(tmp, OUT_CSV)


def main() -> None:
    env = load_env_map()
    default_url = os.environ.get("OPENAI_BASE_URL") or env.get("OPENAI_BASE_URL") or "https://api.openai.com/v1"
    default_key = os.environ.get("OPENAI_API_KEY") or env.get("OPENAI_API_KEY") or ""

    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--batch-size", type=int, default=55)
    ap.add_argument("--concurrency", type=int, default=6)
    ap.add_argument("--limit", type=int, default=0)
    ap.add_argument("--model", default="gpt-4o-mini")
    ap.add_argument("--base-url", default=default_url)
    ap.add_argument("--use-okrouter", action="store_true")
    args = ap.parse_args()

    api_key = default_key
    base_url = args.base_url
    if args.use_okrouter:
        api_key = os.environ.get("OKROUTER_API_KEY") or env.get("OKROUTER_API_KEY") or api_key
        base_url = os.environ.get("OKROUTER_BASE_URL") or env.get("OKROUTER_BASE_URL") or base_url

    rows = list(csv.DictReader(open(IN_CSV, encoding="utf-8-sig")))
    rows = [r for r in rows if not r.get("source", "").startswith("scenes/drafts/")]

    existing: dict[str, str] = {}
    if os.path.isfile(OUT_CSV):
        for r in csv.DictReader(open(OUT_CSV, encoding="utf-8-sig")):
            if r.get("key") and (r.get("en") or "").strip():
                existing[r["key"]] = r["en"].strip()

    pending = [r for r in rows if r["key"] not in existing]
    if args.limit > 0:
        pending = pending[: args.limit]
    print(f"Total shippable={len(rows)} | Already translated={len(existing)} | Pending={len(pending)} | model={args.model}")
    if args.dry_run or not pending:
        return
    if not api_key:
        raise SystemExit("ERROR: API key missing")

    glossary = load_glossary()
    chunks = [pending[i : i + args.batch_size] for i in range(0, len(pending), args.batch_size)]
    done_batches = 0
    failed_batches = 0

    with concurrent.futures.ThreadPoolExecutor(max_workers=args.concurrency) as ex:
        fut_map = {
            ex.submit(translate_batch, ch, glossary, api_key, base_url, args.model): idx
            for idx, ch in enumerate(chunks)
        }
        for fut in concurrent.futures.as_completed(fut_map):
            idx = fut_map[fut]
            try:
                res = fut.result()
                existing.update(res)
                done_batches += 1
                if done_batches % 4 == 0 or done_batches == len(chunks):
                    save_output(rows, existing)
                    print(f"Progress: {done_batches}/{len(chunks)} batches | translated={len(existing)}/{len(rows)}", flush=True)
            except Exception as e:
                failed_batches += 1
                print(f"WARN batch {idx} failed: {e}", flush=True)

    save_output(rows, existing)
    print(f"DONE: translated={len(existing)}/{len(rows)} | failed_batches={failed_batches} -> {OUT_CSV}")


if __name__ == "__main__":
    main()
