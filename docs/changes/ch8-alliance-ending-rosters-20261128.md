# 终章 · 按实际名单播放结局插画

三地回访且已决定接印或辞印后，信纸提供单人邀约、多人邀约和独行。多人名单仅列出符合原邀约条件、没有明确表示只做朋友的女主，至少选两位。入队记录、上阵位置和江湖声望不决定名单。会面时只由所选的人依次答复；确认前可以返回改名单，确认后才写入原关系类型和 `jianghu.relationship_epilogue_members`。单人和独行仍走原对白。早期只记 `together` 的旧档仍只认沈青禾、悦无姮、赵思颖。

两种归宿各有原开场，接着按确认名单播放 4 种单女主、6 种双女主、4 种三女主或 1 种四女主插画。独行不加女主画面。原青禾、无姮、思颖的三女主路线保留既有的林西四盏茶和拧耳小记；洗衣彩蛋仅在四位女主同时确认时追加，约 4.5 秒。全幅画面和字幕不重叠，支持自动播放、空格下一幕以及 Esc 跳过。结算显示实际姓名和总人数；终章自动存档仍在播放前完成。

- 名单、兼容读取：[relationship_state.gd](../../game/scripts/autoload/relationship_state.gd)
- 邀约和归家：[story_dialog_player.gd](../../game/scripts/autoload/story_dialog_player.gd)
- 播放配置与标题：[alliance_ending_reel.gd](../../game/scripts/ui/alliance_ending_reel.gd)
- 已接资源：[alliance_rosters_20261128](../../game/art/cinematics/alliance_rosters_20261128)
- 隔离原生 Windows 验收：[ending_rosters_windows_release.gd](../../scripts/qa/ending_rosters_windows_release.gd)

## PC 发行包验收

最终独立包：`C:/Users/rajqiu/Documents/YunYing-Ending-Rosters-Windows-x64-20261128-r2`（Windows x64，约 7.19 GB），`YunYing.exe` 与 `YunYing.pck` 放在同一目录。完整 PCK 核验 38,301 路径，零失败；工程结局回归 70 项通过。

- [名单矩阵](../../reports/alliance_ending_rosters_20261128/matrix.log)：原生 Release 中核对两种归宿各 15 种组合及独行，共 32 套轮播；另验旧档三女主读法。只有实际四女主组合含洗衣。
- [四位邀约](../../reports/alliance_ending_rosters_20261128/accept-four/roster-picker.jpg)：从隔离第八章检查点实际接印、选全四位、听四人答复、退回再确认，经林西师父交差。空格播到[洗衣彩蛋](../../reports/alliance_ending_rosters_20261128/accept-four/reel-4-16_laundry_bonus.jpg)，Esc 回到[五人相守结算](../../reports/alliance_ending_rosters_20261128/accept-four/08-settlement.jpg)；[日志](../../reports/alliance_ending_rosters_20261128/accept-four.log)。
- 辞印分开实跑青禾／云笙、无姮／思颖；两趟均自动播完，分别只播放[渡边解缆](../../reports/alliance_ending_rosters_20261128/decline-pair/reel-3-07_qinghe_yunsheng.jpg)和[雨歇灯关](../../reports/alliance_ending_rosters_20261128/decline-rain/reel-3-08_yue_zhao.jpg)，没有洗衣彩蛋，字幕未遮腿脚。[渡口日志](../../reports/alliance_ending_rosters_20261128/decline-pair.log) · [驿门日志](../../reports/alliance_ending_rosters_20261128/decline-rain.log)。
- 三路分别重新启动并从首页继续，章数、归宿和实际名单保留。[接印冷读](../../reports/alliance_ending_rosters_20261128/cold-accept-four.log) · [渡口冷读](../../reports/alliance_ending_rosters_20261128/cold-decline-pair.log) · [驿门冷读](../../reports/alliance_ending_rosters_20261128/cold-decline-rain.log)。用隔离档设置候选前置，跨图长途通过测试定位，不是从第一章重玩；未读取或改动正式存档。原退出对象警告仍在。
