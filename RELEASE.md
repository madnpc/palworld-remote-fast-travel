# Remote Fast Travel 发布资料

## 基本信息 / Basic information

- 标题 / Title: `Remote Fast Travel`
- 当前版本 / Version: `1.2.0`
- 类型 / Category: Gameplay / Utilities
- 平台 / Platform: Windows Steam
- 依赖 / Requirement: UE4SS Experimental for Palworld

## 简短简介 / Short summary

### 中文

无需站在传送点旁，即可在开放世界打开地图传送到任意已解锁的传送点。

### English

Fast travel from anywhere in the open world to any destination you have already unlocked.

## 完整说明 / Full description

### 中文

Remote Fast Travel 允许玩家在开放世界的任意位置打开地图，并传送到已经解锁的传送塔或其他原生快速传送目的地。

功能：

- 在开放世界任意位置打开地图发起快速传送
- 在洞窟、Boss 塔、竞技场等副本内以及多人匹配排队期间保持游戏原本规则，离开后恢复
- 仅允许选择已经解锁的目的地
- 不修改死亡重生地图
- 目的地检查与实际传送继续使用游戏原生逻辑
- 轻量级 UE4SS Lua Mod，不修改 Pak、蓝图或存档

安装（Steam 创意工坊）：

1. 订阅本 Mod 及其必需物品 **UE4SS Experimental (Palworld)**。
2. 启动《幻兽帕鲁》。
3. 在 `选项 -> Mod 管理` 中启用 `Remote Fast Travel` 与 `UE4SS Experimental`。
4. 完全退出游戏后重新启动。

安装（Nexus Mods）：

1. （可选）备份存档。
2. 下载 Palworld 专用版 [UE4SS-Palworld.zip](https://github.com/Okaetsu/RE-UE4SS/releases/download/experimental-palworld/UE4SS-Palworld.zip)。
3. 解压 UE4SS 压缩包。
4. 将其中的 `dwmapi.dll` 和 `ue4ss` 文件夹复制到：

```text
Palworld/Pal/Binaries/Win64
```

5. 下载并解压本 Mod。
6. 将 `RemoteFastTravel` 文件夹复制到：

```text
Palworld/Pal/Binaries/Win64/ue4ss/Mods
```

7. 启动游戏。

正确结构：

```text
Palworld/
└── Pal/
    └── Binaries/
        └── Win64/
            └── ue4ss/
                └── Mods/
                    └── RemoteFastTravel/
                        ├── enabled.txt
                        └── Scripts/
                            └── main.lua
```

兼容性：

- 面向 Palworld `1.1.1`、Windows Steam 客户端
- 客户端 Mod
- 可能与其他修改世界地图快速传送权限的 Mod 冲突
- 不要同时安装两套 UE4SS

重要：如果已经使用 Steam 创意工坊版 UE4SS，请直接订阅本 Mod 的创意工坊版本，不要再保留或安装 Nexus 教程中的手动版 UE4SS（`Pal\Binaries\Win64` 下的 `dwmapi.dll` 和 `ue4ss` 文件夹），否则两套 UE4SS 同时加载会导致游戏启动崩溃。

卸载：删除 `Palworld/Pal/Binaries/Win64/ue4ss/Mods/RemoteFastTravel` 文件夹（或取消订阅创意工坊）。本 Mod 不修改存档。

### English

Remote Fast Travel lets you open the world map anywhere in the open world and travel to fast-travel towers or other native destinations you have already unlocked.

Features:

- Start fast travel from anywhere in the open world
- Follows native game rules inside dungeons, boss towers, arenas, and during multiplayer matchmaking, and resumes once you return to the open world or leave the queue
- Only destinations already unlocked by the player remain available
- Does not alter the death-respawn map
- Destination validation and teleportation remain handled by the game
- Lightweight UE4SS Lua mod; no Pak, Blueprint, or save-file changes

Installation (Steam Workshop):

1. Subscribe to this mod and its required item, UE4SS Experimental (Palworld).
2. Launch Palworld.
3. Enable Remote Fast Travel and UE4SS Experimental under `Options -> Mod Management`.
4. Exit the game completely and launch it again.

Installation (Nexus Mods):

1. (Optional) Back up your save files.
2. Download the Palworld-specific [UE4SS-Palworld.zip](https://github.com/Okaetsu/RE-UE4SS/releases/download/experimental-palworld/UE4SS-Palworld.zip).
3. Extract the UE4SS archive.
4. Copy `dwmapi.dll` and the `ue4ss` folder into:

```text
Palworld/Pal/Binaries/Win64
```

5. Download and extract this mod.
6. Copy the `RemoteFastTravel` folder into:

```text
Palworld/Pal/Binaries/Win64/ue4ss/Mods
```

7. Launch the game.

Expected layout:

```text
Palworld/
└── Pal/
    └── Binaries/
        └── Win64/
            └── ue4ss/
                └── Mods/
                    └── RemoteFastTravel/
                        ├── enabled.txt
                        └── Scripts/
                            └── main.lua
```

Compatibility:

- For Palworld `1.1.1` on the Windows Steam client
- Client-side mod
- May conflict with other mods that change world-map fast-travel permissions
- Do not install multiple UE4SS distributions at the same time

Important: if you already use the Steam Workshop version of UE4SS, subscribe to the Steam Workshop version of this mod instead. Do not keep or install the manual UE4SS build (`dwmapi.dll` and the `ue4ss` folder under `Pal\Binaries\Win64`) at the same time, as loading two UE4SS distributions at once will crash the game on startup.

Uninstallation: remove `Palworld/Pal/Binaries/Win64/ue4ss/Mods/RemoteFastTravel` (or unsubscribe on Steam Workshop). This mod does not modify save files.

## 版本记录 / Changelog

### 1.2.0

#### 中文

- 刚进存档就打开地图，偶尔会用不了远程传送，这个问题修好了；传送塔总算按时上班了。
- 在洞窟、Boss 塔、竞技场等副本内，或处于多人匹配排队中打开地图时，改为按游戏原本规则处理，不再弹出点了也传不了的确认框；离开副本或取消排队回到大世界后正常使用。
- 移除了之前的距离限制和 `config.json` 配置，回到打开地图就能传到已解锁传送塔的简单用法。用过旧配置的玩家不用手动清理，不影响存档；未解锁的传送塔和死亡重生地图保持原样。
- 面向《幻兽帕鲁》`1.1.1` 与 `UE4SS Experimental`。
- **防崩溃提醒**：请勿同时保留两套 UE4SS。如果改用创意工坊版 UE4SS，请先移走游戏目录 `Pal\Binaries\Win64` 下的 `dwmapi.dll` 和 `ue4ss` 文件夹，否则会启动崩溃。

#### English

- Fixed an issue where opening the world map right after loading a save sometimes did not allow remote fast travel. The fast-travel towers are clocking in on time now.
- Opening the map inside dungeons, boss towers, arenas, or while queued for multiplayer matchmaking now follows the game's normal rules instead of showing a teleport confirmation prompt that cannot work there. Remote fast travel resumes once you return to the open world or leave the queue.
- Removed the optional distance limit and `config.json` settings to keep the mod simple: open the map and travel to any destination you have already unlocked. Existing `config.json` files are ignored and do not need manual cleanup. Save files, locked destinations, and the death-respawn map remain untouched.
- Targeted at Palworld `1.1.1` and `UE4SS Experimental`.
- **Crash warning**: Do not keep two UE4SS installs at once. If you use the Steam Workshop version of UE4SS, remove any old manual `dwmapi.dll` and `ue4ss` folder from `Pal\Binaries\Win64`, or the game will crash on startup.

### 1.1.1

- Players inside a base can start fast travel from anywhere in that base.
- The configured distance radius continues to apply outside base areas.

### 1.1.0

- Added an optional distance limit for starting fast travel near an available fast-travel point.
- Added `Scripts/config.json` with a configurable activation radius in meters.
- Distance limiting is disabled by default to preserve the existing unrestricted behavior.
- Missing or invalid configuration safely falls back to unrestricted behavior.

### 1.0.3

- Added map lifecycle guards for world loading and teardown.
- UI hook parameters are no longer accessed while the world is transitioning.
- Cleared transient hook state before loading another map.
- Improved stability during repeated fast travel.
- Respawn maps and Palworld's native teleport logic remain unchanged.

### 1.0.2

- Verified with Palworld 1.0.
- Simplified the implementation to the native world-map permission hook.
- Added death-respawn map protection and runtime logging.

## Nexus 文件信息 / Nexus file metadata

- File name: `Remote Fast Travel 1.2.0`
- Version: `1.2.0`
- Category: Main Files
- Description: `Main UE4SS Lua mod for Palworld 1.1.1. Requires a compatible UE4SS Experimental installation.`
