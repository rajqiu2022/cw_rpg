# 刀刃、刀背与握持方向

## 原因与修正

用户截图对应虎啸刀：光滑刃口和带缺口的刀背倒置。原实现只给烬河断岳刀做了 X 轴反射，虎啸刀遗漏；而普通刀图集的刃口原本在相反侧，不能把所有刀统一翻转。

`weapon_carry_data.gd` 明确记录三种刀模的源图刃侧：普通刀 +X，虎啸刀与烬河断岳刀 -X。`layered_pose.gd` 先围绕虎口将刃口归到动作约定的 +X，再应用出刀角度，最后整体镜像角色。不是把刀旋转 180°，不交换刀柄与刀尖；刀鞘使用自己的挂点。武器、手指遮挡与粒子仍在原有层级和挂点上。

每帧从正的缩放量重建 Transform2D，避免 Godot 对负 X 缩放分解出的 180°/负 Y 状态串到下个姿态。没有改出招速度、伤害或武器图片字节。

## 检查范围与证据

- 54 件武器装备全部走正式 `equipment_appearance`，归为 14 种显示身份（含徒手/拳掌/收起的暗器）；所有刀类都必须有明确刃侧记录。[完整绑定表](../../reports/weapon_edges_20261127/after/weapon-bindings.tsv)
- 816 个正式姿态帧/朝向组合，874 项检查通过、0 失败：待机、出招、受击、落败、胜利、双向镜像、重复收鞘再拔出；三类刀额外检查实际刃背采样向量与出刀方向一致。
- GPU 1920×1080 直接用正式 LayeredPose 渲染。三类刀的蓄力、下劈、横挥去掉诊断视图的光效，露出刃口和背齿；右/左总览保留正式武器特效。

[改前刀模](../../reports/weapon_edges_20261127/before/blade-poses.png) · [改后刀模](../../reports/weapon_edges_20261127/after/blade-poses.png) · [全部向右](../../reports/weapon_edges_20261127/after/all-weapons-right.png) · [全部向左](../../reports/weapon_edges_20261127/after/all-weapons-left.png) · [检查日志](../../reports/weapon_edges_20261127/all-weapons-views.log)

这是主角可装备武器的绑定与动作全盘核对，不冒称逐张重审所有 NPC 烘焙武器动作。原始图像载入警告保留；首轮音频设备初始化失败自动降级，后续图像检查显式使用 Dummy，不作为音效验证。

更新后独立 PCK 再跑同一 GPU 检查：816 组姿态、874 项检查、0 失败。[打包资源复测](../../reports/weapon_edges_20261127/packed.log) · [包内三刀实景](../../reports/weapon_edges_20261127/packed/blade-poses.png)。完整资源校验 38,075 项、2,230 项音乐/语音，0 失败。安装目录共 7,049,414,949 字节（约 7.05 GB / 6.57 GiB）。

输出：`C:/Users/rajqiu/Documents/YunYing-Equipment-Windows-x64/YunYing.exe`，与原 F 盘发行目录分开。F 盘余量不足以安全放置打包中间件，故工作目录和新包均使用 C 盘；未删除或覆盖原包与真实存档。

## 同批装备界面

神器/珍稀名器徽记、浅色斜体逸闻及长提示框修复已完成。工程 GPU 与已打包 PCK 各 195 项通过；Windows Release 主程序可正常进入首页。完整资源校验首包 38,073 项、0 失败。独立 Release 模板不接受 `--path`，也未执行外部 `--script`；因此两次命令行尝试不记作 Release 内界面验收，保留日志。最终 Release 用隔离测试档启动到首页，自动化窗口清单未列出隐藏启动的窗口，未对用户正在运行的 DEBUG 客户端操作。界面与武器 GPU 验收使用编辑器运行已打包资源，非声称在原生 Release 内打完一战。
