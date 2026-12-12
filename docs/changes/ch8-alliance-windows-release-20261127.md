# 会盟祭台 · Windows x64 发行包验收

完整游戏 Windows x64 安装目录：`C:/Users/rajqiu/Documents/YunYing-Alliance-Windows-x64-20261127`。运行 `YunYing.exe`，保留同目录的 `YunYing.pck`。三项文件共 7,079,285,777 字节（7.08 GB）；38,228 个路径校验通过，包括 2,237 项音乐与语音。未上传 Steam，也未覆盖任何旧包或正式存档。

## 实机结果

同一份第八章旧验收档已完公示和三处回访、尚未拜别师父。两次均用隔离的存档副本，只改初始位置到机关廊、清除旧的门槛坐标缓存，不改任务、人物或结局状态。Windows Release EXE 在 AppContainer 中有画面运行，确认为非 Debug，且进程无法读工程目录。QA 使用与交付包 SHA-256 相同的 EXE/PCK，测试副本的外置配置负责输入与取证；无测试配置的副本另验到主菜单。

- 两条路线各 35 项通过：按空格从机关廊登台，确认 PCK 内的新版地面、北厅和签押案，选择后往返机关廊，步行穿过庭心往返主厅，返程落在北阶且选择不重复。长路省略，在林西师父旁定位后以空格交谈；接印以「武林盟主」、辞印以「江湖游侠」结算并分别写出自动保存。
- 各退出再用新进程从主菜单「继续游戏」读自动存档，确认结局与第八章通关标志保留，各 5 项通过。

[新版祭台](../../reports/alliance_release_20261127/accept-03-central-court.jpg) · [主厅返程](../../reports/alliance_release_20261127/accept-04-north-steps.jpg) · [接印结算](../../reports/alliance_release_20261127/accept-05-settlement.jpg) · [辞印结算](../../reports/alliance_release_20261127/decline-05-settlement.jpg)

[打包日志](../../reports/alliance_release_20261127/build.log) · [交付与测试 SHA-256](../../reports/alliance_release_20261127/sha256.txt) · [接印验收](../../reports/alliance_release_20261127/accept-verified.log) · [辞印验收](../../reports/alliance_release_20261127/decline-verified.log) · [接印冷读](../../reports/alliance_release_20261127/accept-resume.log) · [辞印冷读](../../reports/alliance_release_20261127/decline-resume.log)

## 不在本轮通过范围

第一次额外尝试从公示后的更早旧档重走回访。竹尾回访通过，但直接前往洛阳府衙被 `REGION_MODULES_UNSEALED` 阻挡。对照工程原文件、打包清单和现役区域清单，`audio_manager.gd`、`character_panel.gd`、`equipment_tooltip_button.gd`、`inventory_panel.gd`、`item_detail_tip.gd` 五项封存摘要与源码不一致；打包没有把这五项字节替换错。未绕过或重写洛阳来源校验；不能把两种最终结算通过当作整章自然流程已通过。[额外回访日志](../../reports/alliance_release_20261127/accept-r2.log)
