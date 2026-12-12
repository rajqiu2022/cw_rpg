# 第八章女主与同队回忆插画 · 2026-11-28

五幅 16:9 插画均由内置 imagegen 绘制，沿用现役立绘的脸、服装和发饰。四幅双人图同时适用于接印和辞印，不改变实际结局或既有感情选择。

| 插画 | 原图 |
|---|---|
| 冷孤云、沈青禾：晨光药囊 | [原图](../../game/art/cinematics/alliance_companions_20261128/shen_qinghe.png) |
| 冷孤云、悦无姮：竹桥夜话 | [原图](../../game/art/cinematics/alliance_companions_20261128/yuewuheng.png) |
| 冷孤云、赵思颖：灯下验卷 | [原图](../../game/art/cinematics/alliance_companions_20261128/zhao_siying.png) |
| 冷孤云、戚云笙：驿亭家书 | [原图](../../game/art/cinematics/alliance_companions_20261128/qi_yunsheng.png) |
| 冷孤云、沈青禾、悦无姮：路亭小聚 | [原图](../../game/art/cinematics/alliance_companions_20261128/companions_qinghe_yue.png) |

正式结局页从 `relationship_epilogue` 获取唯一的所选伴侣，追加为最后一幕。沈青禾、悦无姮均在队伍名单（含后备）时另播多人回忆。两者都有时为「归宿开场 → 三人小聚 → 所选伴侣」；只有多人回忆时保留归宿收尾；都没有时仍是原来的两幕。缺失的附加图片安全降级，不改变自动存档、结算和快进。多人回忆不是多人感情路线，不会新增或覆盖感情标记。

## 实机验证

Windows x64 发行包：`C:/Users/rajqiu/Documents/YunYing-Companion-Endings-Windows-x64-20261128`，约 7.10 GB。38,237 个包内路径校验通过；工程 88 项通过，覆盖两条归宿各四种伴侣、无伴侣、多人回忆和实际播放。原生 Release 在隔离档中两条各 43 项通过：接印用已有赵思颖旧验收档，保留盟主两幕并追加双人图；辞印的验收夹具加入悦无姮，自动播放三人小聚后仍接到赵思颖的双人图。两种结算与自动存档通过，未修改真实存档。

[三人小聚实景](../../reports/alliance_companions_20261128/decline-06-ending-second.jpg) · [所选赵思颖实景](../../reports/alliance_companions_20261128/decline-07-ending-third.jpg) · [工程日志](../../reports/alliance_companions_20261128/desktop.log) · [接印发行版](../../reports/alliance_companions_20261128/accept-release.log) · [辞印发行版](../../reports/alliance_companions_20261128/decline-release.log)

## 实际使用的提示词

### shen_qinghe

参考：`game/art/characters/hero_dialogue/easy_smile.png`、`game/art/characters/companion_dialogue/shen_qinghe/portrait.png`。

```text
Use case: illustration-story. Asset type: one wide 16:9 full-screen ending illustration for the PC historical Chinese wuxia RPG Yunying Xia Zhuan. New scene, not an edit. Image 1 is the exact design reference for Leng Guyun, young adult man in indigo robe, ivory collar and plain brass hairpin; preserve his face, age, indigo travel clothing and tied hair. Other attached portraits are exact identity, clothing, hair accessory and adult age references for the women. Do not repaint their outfits to match one another or borrow poses from the portraits. Medium: richly painted cinematic realism, grounded old China, matte stone, readable faces and linen, naturally proportioned bodies. One continuous physical scene and consistent light; no collage, no text, no lettering, no logo or watermark; no costume redesign, excessive jewelry, glamour posing or explicit romance. Low unobtrusive bottom 16 percent for captions, no cropped faces. No joint anatomical twisting or hand overlap; each person's head, shoulders and hips follow the same natural axis. Image 2 is Shen Qinghe: preserve the jade-green village physician outfit and her specific face and hair ornaments from the portrait. Scene: warm first sunlight from a timber window at a quiet rural stop, two adult childhood friends at a working table. Qinghe is closest to the window, with her warm familiar smile; she wraps a small medicinal pouch on the table. Leng Guyun has just laid a folded travel document beside two simple tea cups and returns a restrained smile. They share attention rather than posing for camera, enough space to distinguish hands. Chest-to-waist framing, both seated, light amber and fresh green washed light, modest and affectionate.
```

### yuewuheng

参考：`game/art/characters/hero_dialogue/easy_smile.png`、`game/art/characters/companion_dialogue/yuewuheng/portrait.png`。

```text
Use case: illustration-story. Asset type: one wide 16:9 full-screen ending illustration for the PC historical Chinese wuxia RPG Yunying Xia Zhuan. New scene, not an edit. Image 1 is the exact design reference for Leng Guyun, young adult man in indigo robe, ivory collar and plain brass hairpin; preserve his face, age, indigo travel clothing and tied hair. Other attached portraits are exact identity, clothing, hair accessory and adult age references for the women. Do not repaint their outfits to match one another or borrow poses from the portraits. Medium: richly painted cinematic realism, grounded old China, matte stone, readable faces and linen, naturally proportioned bodies. One continuous physical scene and consistent light; no collage, no text, no lettering, no logo or watermark; no costume redesign, excessive jewelry, glamour posing or explicit romance. Low unobtrusive bottom 16 percent for captions, no cropped faces. No joint anatomical twisting or hand overlap; each person's head, shoulders and hips follow the same natural axis. Image 2 is Yue Wuheng: preserve her exact face, costume palette, long hair and distinct ornaments. Scene: bamboo after dark beside a rural stone bridge; on a modest wayfarers' bench two warm ceramic bowls sit on a simple table, a small lantern. The two adults have finished escorting travelers and sit next to one another, shoulders parallel with a slight natural glance. Yue is cool and reserved, closed-lipped very slight smile earned after a long journey; Leng Guyun relaxed and attentive, no embrace, faces fully readable in understated lantern light. Do not turn the heroine into a different person or change her clothing. Rich cool bamboo blue and warm amber.
```

### zhao_siying

参考：`game/art/characters/hero_dialogue/easy_smile.png`、`game/art/characters/companion_dialogue/zhao_siying/portrait.png`。

```text
Use case: illustration-story. Asset type: one wide 16:9 full-screen ending illustration for the PC historical Chinese wuxia RPG Yunying Xia Zhuan. New scene, not an edit. Image 1 is the exact design reference for Leng Guyun, young adult man in indigo robe, ivory collar and plain brass hairpin; preserve his face, age, indigo travel clothing and tied hair. Other attached portraits are exact identity, clothing, hair accessory and adult age references for the women. Do not repaint their outfits to match one another or borrow poses from the portraits. Medium: richly painted cinematic realism, grounded old China, matte stone, readable faces and linen, naturally proportioned bodies. One continuous physical scene and consistent light; no collage, no text, no lettering, no logo or watermark; no costume redesign, excessive jewelry, glamour posing or explicit romance. Low unobtrusive bottom 16 percent for captions, no cropped faces. No joint anatomical twisting or hand overlap; each person's head, shoulders and hips follow the same natural axis. Image 2 is Zhao Siying: preserve her exact distinct face, original attire and hair arrangement. Scene: peaceful evening by a lane-side record table under an old elm next to an open doorway. Zhao remains intent and precise, checking an open file with a single finger near the edge. Leng Guyun sets his own simple bowl of warm soup down next to hers, then sits nearby. Two adults shown from mid-torso up, both clear, quiet everyday closeness and her own agency as an investigator. Use the visual shape of papers with no legible or fake writing, soft dusk greens and warm courtyard lamp light.
```

### qi_yunsheng

参考：`game/art/characters/hero_dialogue/easy_smile.png`、`game/art/characters/companion_dialogue/qi_yunsheng/portrait.png`。

```text
Use case: illustration-story. Asset type: one wide 16:9 full-screen ending illustration for the PC historical Chinese wuxia RPG Yunying Xia Zhuan. New scene, not an edit. Image 1 is the exact design reference for Leng Guyun, young adult man in indigo robe, ivory collar and plain brass hairpin; preserve his face, age, indigo travel clothing and tied hair. Other attached portraits are exact identity, clothing, hair accessory and adult age references for the women. Do not repaint their outfits to match one another or borrow poses from the portraits. Medium: richly painted cinematic realism, grounded old China, matte stone, readable faces and linen, naturally proportioned bodies. One continuous physical scene and consistent light; no collage, no text, no lettering, no logo or watermark; no costume redesign, excessive jewelry, glamour posing or explicit romance. Low unobtrusive bottom 16 percent for captions, no cropped faces. No joint anatomical twisting or hand overlap; each person's head, shoulders and hips follow the same natural axis. Image 2 is Qi Yunsheng: preserve her exact face, original palette, hair shaping and accessories, mature calm presence. Scene: a timber relay lodge terrace at blue hour overlooking layered foothills. Two adults are seated equally at a small table with paper folded for a letter plus a sealed handover ledger. Qi quietly sets her brush down, Leng stands or sits at her height and turns toward the route they will take tomorrow; choose natural seated side-by-side eye-level composition, with cups below hands. Slightly warm local light and distant indigo, quiet restraint rather than a farewell in tears. No fake characters on the closed ledger.
```

### companions_qinghe_yue

参考：`game/art/characters/hero_dialogue/easy_smile.png`、`game/art/characters/companion_dialogue/shen_qinghe/portrait.png`、`game/art/characters/companion_dialogue/yuewuheng/portrait.png`。

```text
Use case: illustration-story. Asset type: one wide 16:9 full-screen ending illustration for the PC historical Chinese wuxia RPG Yunying Xia Zhuan. New scene, not an edit. Image 1 is the exact design reference for Leng Guyun, young adult man in indigo robe, ivory collar and plain brass hairpin; preserve his face, age, indigo travel clothing and tied hair. Other attached portraits are exact identity, clothing, hair accessory and adult age references for the women. Do not repaint their outfits to match one another or borrow poses from the portraits. Medium: richly painted cinematic realism, grounded old China, matte stone, readable faces and linen, naturally proportioned bodies. One continuous physical scene and consistent light; no collage, no text, no lettering, no logo or watermark; no costume redesign, excessive jewelry, glamour posing or explicit romance. Low unobtrusive bottom 16 percent for captions, no cropped faces. No joint anatomical twisting or hand overlap; each person's head, shoulders and hips follow the same natural axis. Image 2 is Shen Qinghe and Image 3 is Yue Wuheng. Match their individual faces and outfits exactly; do not swap clothes, repeat either face, or add a fourth figure. Scene: a clear small roadside pavilion looking out to the hills at morning. Three friends who have fought together briefly meet again before their paths diverge. Exactly 3 adults, eye-level waist-up or seated shot, a loose triangle around one plain travel table: Shen Qinghe in her distinct green at left with a friendly smile and her small medicine satchel, Leng Guyun centered with indigo clothing, Yue Wuheng at right in her reference clothing, composed, softly listening. Three cups, no touching or public display of romance, no kneeling or hierarchy, this is a shared road memory. Use natural separate silhouettes, stable anatomy, morning amber and muted greens; neither woman blends into the background.
```
