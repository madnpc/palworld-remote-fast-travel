# Remote Fast Travel

一个面向《幻兽帕鲁》客户端的 UE4SS Lua Mod。玩家可以在开放世界任意地点打开地图，并传送到已经解锁的传送塔。

## 当前状态

这是面向 Palworld `1.1.1`（Windows Steam 客户端）的 `1.2.0` 版本。代码基于 `UPalHUDDispatchParameter_WorldMap`、`UPalHUDService::ShowCommonUI` 与本地玩家状态检查编写，已完成离线审查、Lua 自动化测试及基础实机验证。

- 在大世界打开普通世界地图时，允许直接传送到已解锁的传送塔或原生快速传送目的地。
- 在洞窟、Boss 塔、竞技场等副本内，以及多人匹配排队期间，按游戏原本规则处理，不强行开放传送；离开副本或取消排队回到大世界后恢复。
- 死亡重生地图不会被修改；目的地解锁状态、骑乘处理与实际传送继续由游戏原生逻辑负责。
- `1.2.0` 回归极简版，已移除之前的可选距离限制与 `Scripts/config.json` 配置。旧的 `config.json` 会被自动忽略，无需手动清理，也不会影响存档。

## 打包

在项目根目录运行（需要 Python 3，无其他依赖）：

```text
python tools/package.py
```

脚本以 `Scripts/main.lua` 为唯一来源，在 `dist/` 下生成两个包：

- Workshop：`dist/workshop-1.2.0/Scripts`
- Nexus：`dist/RemoteFastTravel-1.2.0-nexus.zip`

升级版本时，同时修改 `Scripts/main.lua` 里的 `VERSION` 和 `Info.json.example` 里的 `Version`；两处不一致时脚本会报错停止。

## Steam Workshop 开发包

1. 在 Steam 库中启动 **Palworld Mod Uploader**。
2. 创建或打开 `Lua (Scripts)` 类型的 Workshop 项目。
3. 先按上文打包，再将 `dist/workshop-1.2.0/Scripts` 目录复制到上传工具生成的项目目录。封面图用根目录的 `thumbnail.jpg`。
4. 在上传工具中填写：
   - Mod Name：`Remote Fast Travel`
   - Package Name：`RemoteFastTravel`
   - Version：`1.2.0`
   - Tags：`UE4SS`、`Gameplay`、`Utilities`
   - Min Revision：按当前游戏标题版本号在上传工具中填写
5. 在 Workshop 项目页面把 **UE4SS Experimental (Palworld)** 添加为 Required Item。
6. 启动游戏，在 `Options -> Mod Management` 中启用该 Mod。

正式公开前，可先保持 Workshop 可见性为“隐藏”完成实机抽检，再在页面补充说明与依赖项后公开。

`Info.json.example` 是元数据参考。请优先使用 Palworld Mod Uploader 生成并维护真正的 `Info.json`，不要直接上传带占位作者和空 `MinRevision` 的示例文件。

## 验证重点

- 刚进存档首次打开世界地图即可远程传送。
- 步行、地面骑乘、飞行骑乘和游泳时，已解锁传送塔保持可选；未解锁传送塔保持不可选。
- 进入洞窟、Boss 塔、竞技场等副本或多人匹配排队中打开地图时，保持游戏原生限制，不弹出无效传送确认框；离开副本或取消排队后立即恢复。
- 死亡重生地图不受影响。
- 多次打开地图或切图后不应重复注册 Hook，也不应产生明显卡顿。

如果 mod 已加载但传送没有开放，请在 UE4SS 日志中查找 `[RemoteFastTravel] Warning`，每种问题每次启动只记录一次。

如果 UE4SS 日志中没有出现 `[RemoteFastTravel] Loaded`，请先确认 Workshop 版 UE4SS 已安装并在游戏 Mod 管理页面启用，且未同时残留手动版 `Pal\Binaries\Win64\dwmapi.dll` 与 `ue4ss` 文件夹（两套 UE4SS 同时存在会导致启动崩溃）。
