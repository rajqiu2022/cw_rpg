"""Build local long-form edition without changing v1 review data or game assets."""
from pathlib import Path
from html import escape as e
import json
import re
from build_opening import OUTPUT, build_opening

out = Path(__file__).resolve().parent / 'dist'
if not OUTPUT.is_file():
    build_opening()
chapters = json.loads((out.parent / 'chapters.json').read_text('utf8'))
blocks = (out / '长篇分集提纲.txt').read_text('utf8').strip().split('\n\n')[1:]
assert len(blocks) == len(chapters) == 8
nav, articles = [], []
number = 0
for arc, (block, ch) in enumerate(zip(blocks, chapters), 1):
    heading, *rows = block.splitlines()
    assert heading.split('　')[1] == ch['title'] and len(rows) % 3 == 0
    nav.append(f'<h3>{e(heading)}</h3>')
    for n in range(0, len(rows), 3):
        number += 1
        match = re.fullmatch(r'(\d+)　(.+?)｜(.+)', rows[n])
        assert match and int(match[1]) == number, rows[n]
        idx, title, cast = map(e, match.groups())
        nav.append(f'<a href="#ep{idx}">{idx}　{title}</a>')
        refs = ''.join(f'<figure><img src="media/{arc:02}-{j}.webp" alt="{e(cap)}"><figcaption>{e(cap)}</figcaption></figure>' for j, (_,cap) in enumerate(ch['images']))
        preview = '<div id="latest-opening"></div>' if number == 1 else ''
        articles.append(f'''<article id="ep{idx}" hidden><small>{e(heading)}　／　拟编 · 单线路线</small>
<h2><em>{idx}</em> {title}</h2><p class="cast">本集人物　{cast}</p>{preview}
<h4>开场与经过</h4><p>{e(rows[n+1])}</p><h4>转折与落点</h4><p>{e(rows[n+2])}</p>
<details><summary>篇章参考画面与改编边界</summary><p>{e(ch['decision'])}</p>
<div class="stills">{refs}</div><p>以上为全篇参考，并非本集成片截图。</p></details></article>''')
assert number == 36
doc = '''<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>云影侠传 · 长篇分集审稿</title><link rel="stylesheet" href="longform.css"><link rel="stylesheet" href="opening-video.css">
<header><span>云影侠传　 /　 编剧室</span><a href="index.html">八章总纲与旧版审稿 ↗</a></header>
<section class="hero"><small>第一季　／　长篇武侠漫剧</small><h1>从林西，到会盟。</h1><p>八篇 · 三十六集 · 一条人物线</p></section>
<main><aside><label for="pick">分集目录</label><select id="pick"></select><nav aria-label="分集目录">NAV</nav></aside>
<section class="read">ARTICLES
<section id="review"><h4>本集审稿</h4><p>正片未制作。先审故事因果与出场人物，再写分场对白；审核状态仅保存在当前浏览器。</p>
<label>剧情 <select id="plot"></select></label>　<label>人物 <select id="cast"></select></label>
<textarea id="note" aria-label="本集修改意见" placeholder="此处记下缺失的戏、人物动机或衔接问题"></textarea><button id="export">导出分集审稿意见</button>　<a href="长篇分集提纲.txt" download>下载完整提纲</a><p id="status" role="status"></p></section>
<div class="turn"><a id="prev">← 上一集</a><a id="next">下一集 →</a></div></section></main>
<script src="opening-video.js"></script><script src="longform.js"></script></html>'''
(out / 'longform.html').write_text(doc.replace('NAV',''.join(nav)).replace('ARTICLES',''.join(articles)), 'utf8')
print(f'Built {len(chapters)} arcs / {number} episodes.')
