# 会盟祭台第三版 · 2026-11-27

上一版用通用石坪、民宅、院墙和桌凳拼装，地面、立面、边缘和使用功能不在一套设计里。第三版用内置 imagegen 新画三张专用素材。原整景插画仍只用于该场景的加载屏。

- [台基、排水沟和南阶](../../game/art/modules/mingwu_alliance_court_20261127/courtyard_ground.png)：单独的可走地表，含石刻、排水、低挡墙与林脚，不包含厅堂或家具。
- [北侧主厅与两翼观礼廊](../../game/art/modules/mingwu_alliance_court_20261127/north_court.png)：一体建筑，透明底，厅门与南阶同轴。
- [公示签押案](../../game/art/modules/mingwu_alliance_court_20261127/seal_station.png)：透明底单独深度渲染，移到西侧，总录面对主场，中央通路无桌案。

沿现稿内排水线、台基立面、南阶栏边和北厅台阶重标走区。保留祭台场景 ID、机关廊和主厅互通、剧情门禁以及接印／辞印数据。主厅的回程落点更新到新门阶下；旧加载插画未改。

## PC 实测

使用隔离档跑 Godot Windows 有画面工程。庭院用真实方向键从南阶走到庭心，核对 10 处可走、7 处阻挡，再走接印和辞印两条流程至第八章结算，共 67 项通过。入口另测 10 项：南阶与机关廊双向按空格通行，北阶先锁后开，从主厅折回落在北阶，不会跳回南入口。入口覆盖剧情门禁和实际按键，解锁前置用隔离任务状态，并非从第一章完整打到此处。

[南阶实景](../../reports/alliance_court_v3_20261127/final-court-entrance.png) · [庭心实景](../../reports/alliance_court_v3_20261127/final-court-center.png) · [北厅实景](../../reports/alliance_court_v3_20261127/verified-court-north.png) · [步行与两种结局](../../reports/alliance_court_v3_20261127/walk-seal-final.log) · [门槛往返](../../reports/alliance_court_v3_20261127/doorways-final-check.log)。发行版另见[打包及验收记录](ch8-alliance-windows-release-20261127.md)。

## 素材提示词

### 庭院地表

```text
Use case: stylized-concept. Production bitmap for ONE permanent walkable GROUND layer of a 2.5D Chinese wuxia RPG, not a loading painting. Landscape aspect approximately 8:5, high detail orthographic game-map view, camera facing straight north with horizontal east-west lines level, approximately 57 degrees down; no vanishing point, no iso-diamond. Draw one beautifully integrated late-imperial mountain alliance court PLATFORM and earth around it, only knee-height and lower structures. Composition coordinates: a large walkable court, from 13% to 87% of width, starts at 23% height and its straight south retaining lip is at 85%; a broad central stair (14% of canvas width) is visibly built into that lip, from 85% to 95% height, leading into a small continuation stone landing to the bottom center. This is an uninterrupted pathway, no fences or obstacles across the middle. Flat upper area has multiple fitted courses of medium-small aged dark gray-green granite flagstones, worn central axial runner, a subdued round interlace medallion inlaid flush with the paving around x50%, y59%, stone-lined narrow flush drainage on both sides running straight with the site, deep gray granite curbs. Earth outside the terrace is quiet muted montane moss, damp brown forest soil, bamboo leaf mulch and low natural rocks, in irregular clusters with no bright saturated green. Harmonious charcoal roof-gray stone/muted jade and amber-brown color notes, soft overcast daylight subtly from upper left, detailed realistic 3D-rendered handcrafted game environment texture. No buildings, high walls, roofs, people, furniture, flags, columns, overhead vegetation, paths emerging from the sides, lens, haze obscuring floor, letters or UI. The upper central area should be quiet same stone so a separately rendered hall can be placed over it. Edge-to-edge opaque ground substrate; do not render a floating diorama. Keep future character silhouettes easy to read. In the foreground integrate the south step and retaining walls into the ONE masonry structure; no puzzle-piece texture seam.
```

### 主厅与两翼

```text
Use case: stylized-concept. Transparent production architecture sprite for a Chinese wuxia 2.5D RPG. One complete linked ensemble of a northern Ming-era mountain alliance main hall with attached lower west and east covered viewing wings, same construction. True orthographic, facing directly straight-on from south, centered head-on, camera pitch about 57 degrees down for a top-down RPG, absolutely horizontal east-west roof ridges and step nosings, no diagonally rotated or trapezoidal ground plane. Very wide and low landscape silhouette approximately 3:1 for the actual non-transparent architecture; put the entire joined ensemble within the canvas and give it 6% safe space including roof tips. Tall five-bay central hall with restrained charcoal blue-gray double ceramic tiled roof and elegant ridge, a single obvious centered DARK OPEN walk-through doorway easily taller than a human, broad built-in six-step straight shallow granite stair below it. Both lower three-bay gallery arms truly connect to the hall wings, angled end return walls are short, actual eaves overlap. Muted grey-green granite plinth, aged walnut beams, chalk-gray mineral walls, carved dark-celadon trim and very restrained amber lanterns, rain-washed muted materials, soft overcast daylight from upper left, premium realistic handcrafted game sprite. No ground patch except its own structurally integrated stone plinth and stairs, no other scene, no exterior background, no fog, no trees, no people, no lettering, no drop shadow outside structural base. Transparent alpha surrounding the architectural sprite; no floor continuation. Keep the center door and stair exactly under the middle grid line so the game can place its entrance there. Viewing galleries are visually part of the same compound, not loose benches.
```

### 签押案

```text
Use case: stylized-concept. Transparent game asset for Chinese wuxia 2.5D RPG; ONE coherent connected public-affairs seal station furniture sprite for the alliance ceremonial court. Orthographic head-on from the south with 57-degree elevated angle, horizontal east-west edges, not diagonally rotated. Silhouette includes one long low ceremonial walnut signing table, two matching small low bronze hooded lamps on the table, a few folded ivory documents and one carved jade seal resting centered on top, no clutter around feet. Real handcrafted dark weathered walnut matching a Ming charcoal-roof mountain main hall, restrained oxidized bronze and desaturated celadon carvings, soft overcast daylight from upper left, seal and documents readable at game scale. Full asset isolated and centered with true transparency; no floor patch, person, characters, lettering, external cast shadow or UI.
```

