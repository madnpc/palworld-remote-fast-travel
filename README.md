# Remote Fast Travel

一个面向《幻兽帕鲁》客户端的 UE4SS Lua Mod。玩家可以在开放世界任意地点打开地图，并使用已经解锁的传送塔。

## 当前状态

这是面向 Palworld 1.0 的首个实验版本。代码依据当前 `PalworldModdingKit` 中的 `UPalHUDDispatchParameter_WorldMap` 和 `UPalHUDService::ShowCommonUI` 接口编写，但仍需在 Windows 游戏客户端中完成实机验证。

Mod 只在普通世界地图打开前把 `CanFastTravel` 设为 `true`。重生地图不会被修改；传送目标、解锁状态、骑乘处理和实际传送仍由游戏原生逻辑负责。

## Steam Workshop 开发包

1. 在 Steam 库中启动 **Palworld Mod Uploader**。
2. 创建 `Lua (Scripts)` 类型的本地测试项目或隐藏 Workshop 项目。
3. 将本仓库的 `Scripts` 目录复制到上传工具生成的项目目录。
4. 在上传工具中填写：
   - Mod Name：`Remote Fast Travel`
   - Package Name：`RemoteFastTravel`
   - Version：`0.1.0`
   - Tags：`UE4SS`、`Gameplay`、`Utilities`
   - Min Revision：当前游戏标题版本号的最后五位
5. 在 Workshop 项目页面把 **UE4SS Experimental (Palworld)** 添加为 Required Item。
6. 启动游戏，在 `Options -> Mod Management` 中启用该 Mod。

`Info.json.example` 是元数据参考。请优先使用 Palworld Mod Uploader 生成并维护真正的 `Info.json`，不要直接上传带占位作者和空 `MinRevision` 的示例文件。

## 验证重点

- 步行、地面骑乘、飞行骑乘和游泳时，已解锁传送塔应保持可选。
- 未解锁的传送塔不应变为可用。
- 死亡重生地图不应受到影响。
- 多次打开地图不应重复注册 Hook，也不应产生明显卡顿。

如果 UE4SS 日志中没有出现 `[RemoteFastTravel] Loaded`，请先确认 Workshop 版 UE4SS 已安装并在游戏 Mod 管理页面启用。
