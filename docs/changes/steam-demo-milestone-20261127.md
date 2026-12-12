# Windows 试玩版 M1 · 2026-11-27

首版范围是第一章及第二章「密林援手」。玩家打完营救战、查验伪造令牌，选择先救人或分头追信使，听完竹翎袖弩的对白后结算。任务奖励、线索与选择照常记录，不写入「第二章完成」。结算保存当前试玩槽；关闭后留在密林原位置，可原路返回继续探索。旧矿洞和中原远行不在试玩范围。

构建文件是 `YunYingDemo.exe`、同目录 `YunYingDemo.pck` 及引擎许可。合计 5,172,158,669 字节。试玩存档写到 `%APPDATA%\YunYingSteamDemo`，与正式版分开，目前不承诺导入正式版。试玩仅替换打包后的入口，不修改正式项目配置、场景和剧情。未上传至 Steam。

## 构建与验收

使用 Godot 4.6.2 Windows x64 Release 模板，从项目根目录运行。若工程里缺少导入缓存，可先在隔离 Godot 工程用相同的资源相对路径导入，再传 `--import-overlay <隔离工程根目录>`。拿到完整版 App ID 后，可在构建时传 `--full-game-app-id <数字>` 启用结算页的商店按钮；没有 App ID 时不显示空按钮。

```powershell
python scripts/build_windows_release.py --demo --editor "<Godot console.exe>" --template "<Windows x64 release template>" --work "<独立工作目录>" --output "<独立输出目录>"
```

资源校验：33,345 项文件、1,531 条背景音乐和语音，零失败。后期章节的多数地图定义、任务、对白和语音不进入试玩清单；部分与林西等现役地图共用的来源清单和素材仍须保留，包仍可继续瘦身。

[独立 EXE](../../reports/steam_demo_20261127/standalone.log) 启动到主菜单并以退出码 0 退出，仍有一条退出时资源释放告警。

当前验证用隔离存档目录和实际 Windows PCK，启动新档、加载第一章六个主要地点、走第一章结算按钮进入竹尾晨市，并验证北林入口、两条末段对白、结算自动保存和结束后的返回。两种分支的已完成档都在独立进程中读回密林，袖弩各保留一件，没有重弹结算。共 68 项检查通过。[救人](../../reports/steam_demo_20261127/save-villagers.log) · [追信使（OpenGL）](../../reports/steam_demo_20261127/pursue-courier.log) · [两档重启](../../reports/steam_demo_20261127/cold-villagers.log) / [追信使](../../reports/steam_demo_20261127/cold-courier.log) · [结算实景](../../reports/steam_demo_20261127/ending.png)

途中以路由和前置夹具到达检查点，这不是新玩家从头打到尾的录像，也不能作为试玩时长测量。下一轮在有画面的 Windows 版按玩家路线走全段，确认采集、锻造、两场密林战、出口提示与新玩家节奏。
