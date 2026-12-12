# 《云影侠传》Steam 成就接入

目前共 18 项成就，含 7 项行旅探索。API 名称、简体中文和英文文案、隐藏状态及判定条件见 `game/config/steam_achievements.json`。游戏上报和 Steamworks 后台共用同一 API 名称。密林营救、终章回访、两张残页和华山观钓设为隐藏。

## Steamworks 后台

1. 导出配置对照表及图标：`python scripts/export_steam_achievement_assets.py steamworks-assets.zip`。
2. 在本作的「统计与成就」中根据 ZIP 里的 `achievements.csv` 建立全部条目。逐项填写对应的 API 名称、Client 设置权限、隐藏状态和两种语言，上传对应的彩色与灰色图标。CSV 用于逐项核对。
3. 发布后台配置到测试应用。用有该应用许可的开发账户，在 Steam 客户端启动测试分支，确认首次获得、客户端弹窗及重启后的个人成就页。

## Windows 发行包

先按原流程运行 `scripts/build_windows_release.py`。准备 [GodotSteam v4.24-gde 官方插件包](https://codeberg.org/godotsteam/godotsteam/releases/tag/v4.24-gde)，用本作正式分配的数字 App ID 运行以下命令。脚本核对上游 ZIP 的 SHA-256，仅提取 Windows x64 运行库和许可证。

```powershell
python scripts/stage_windows_steam.py --package <Windows发行包目录> --godotsteam-zip <官方插件ZIP> --app-id <本作AppID>
```

省略 `--app-id` 可先生成离线预备包。有正式编号后，重跑同一命令即可启用。上传 depot 时包含可执行文件、PCK 和完整的 `steam_runtime` 目录。

## 存档与同步

行旅探索读取当前存档里的实地记录。宝物记在取走它的地点，之后使用、出售物品仍然算数。组合条件可以分次、逆序完成，读档后按已记录的地点续算。东部四地沿用行旅图的到访印记。

游戏从已完成任务、正式入派、已受封的首席标记和实际武学重数判定。场景进入时也会核对当前存档，因此旧档可以补发。散人路线、未交差的支线、60 声望尚未受封和只练到九重的武学各自保留原进度。

Steam 可识别玩家时，待提交项目按 App ID 和 Steam 用户分别写入本机。收到成功的保存回执后清除对应记录。上报失败、换槽或退出后，待提交记录保留。完全脱离 Steam 游玩时，玩家下次从 Steam 启动并读回该存档即可核对。正式账户的解锁以 Steam 客户端及个人成就页为准。[Valve 成就接口说明](https://partner.steamgames.com/doc/api/ISteamUserStats) · [GodotSteam 成就方法与回调](https://godotsteam.com/classes/user_stats/)
