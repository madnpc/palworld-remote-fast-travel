# Remote Fast Travel

Fast travel from anywhere in the open world to any destination you have already unlocked. For Palworld `1.1.1`.

## Features

- Start fast travel from anywhere in the open world.
- Follows native game rules inside dungeons, boss towers, arenas, and during multiplayer matchmaking, and resumes once you return to the open world or leave the queue.
- Only destinations already unlocked by the player remain available.
- Does not alter the death-respawn map.
- Destination validation and teleportation remain handled by the game.
- Lightweight UE4SS Lua mod; no Pak, Blueprint, or save-file changes.

## Steam Installation

1. *(Optional)* Back up your save files.
2. Download the Palworld-specific [UE4SS-Palworld.zip](https://github.com/Okaetsu/RE-UE4SS/releases/download/experimental-palworld/UE4SS-Palworld.zip).
3. Extract the UE4SS archive.
4. Copy `dwmapi.dll` and the `ue4ss` folder into:

```text
\steamapps\common\Palworld\Pal\Binaries\Win64
```

5. Download and extract this mod.
6. Copy the `RemoteFastTravel` folder into:

```text
\steamapps\common\Palworld\Pal\Binaries\Win64\ue4ss\Mods
```

7. Launch the game.

The final layout should be:

```text
Win64/
├── dwmapi.dll
└── ue4ss/
    └── Mods/
        └── RemoteFastTravel/
            ├── enabled.txt
            └── Scripts/
                └── main.lua
```

> Note: `1.2.0` removed the optional `config.json` distance limit to keep the mod simple. If you still have an old `config.json` from `1.1.x`, it is ignored and does not need manual cleanup.

## Compatibility

- For Palworld `1.1.1` on the Windows Steam client.
- Client-side mod.
- May conflict with other mods that change world-map fast-travel permissions.
- Do not install multiple UE4SS distributions at the same time.

> Important: If you already use the Steam Workshop version of UE4SS, do not keep or install the manual UE4SS build (`dwmapi.dll` and the `ue4ss` folder under `Pal\Binaries\Win64`) at the same time. Loading two UE4SS distributions will crash the game on startup.

## Uninstallation

Remove this folder:

```text
\steamapps\common\Palworld\Pal\Binaries\Win64\ue4ss\Mods\RemoteFastTravel
```

This mod does not modify save files.

## 中文说明

无需站在传送点旁，即可在开放世界打开地图传送到任意已解锁的传送点。面向《幻兽帕鲁》`1.1.1` 版本。

### 功能

- 在开放世界任意位置打开地图发起快速传送。
- 在洞窟、Boss 塔、竞技场等副本内以及多人匹配排队期间按游戏原本规则处理，离开副本或取消排队回到大世界后恢复。
- 仅允许选择玩家已经解锁的目的地。
- 不修改死亡重生地图。
- 目的地检查与实际传送继续使用游戏原生逻辑。
- 轻量级 UE4SS Lua Mod，不修改 Pak、蓝图或存档。

### Steam 安装

1. （可选）备份存档。
2. 下载 Palworld 专用版 [UE4SS-Palworld.zip](https://github.com/Okaetsu/RE-UE4SS/releases/download/experimental-palworld/UE4SS-Palworld.zip)。
3. 解压 UE4SS。
4. 将 `dwmapi.dll` 和 `ue4ss` 文件夹复制到：

```text
\steamapps\common\Palworld\Pal\Binaries\Win64
```

5. 下载并解压本 Mod。
6. 将 `RemoteFastTravel` 文件夹复制到：

```text
\steamapps\common\Palworld\Pal\Binaries\Win64\ue4ss\Mods
```

7. 启动游戏。

最终目录结构：

```text
Win64/
├── dwmapi.dll
└── ue4ss/
    └── Mods/
        └── RemoteFastTravel/
            ├── enabled.txt
            └── Scripts/
                └── main.lua
```

> 说明：`1.2.0` 已移除之前可选的距离限制和 `config.json` 配置。如果本地还留有 `1.1.x` 的旧 `config.json`，会被自动忽略，无需手动清理，也不影响存档。

### 兼容性

- 面向 Palworld `1.1.1` Windows Steam 客户端。
- 客户端 Mod。
- 可能与其他修改世界地图快速传送权限的 Mod 冲突。
- 不要同时安装多套 UE4SS。

> 重要：如果已经使用 Steam 创意工坊版 UE4SS，请勿同时保留或安装手动版 UE4SS（`Pal\Binaries\Win64` 下的 `dwmapi.dll` 和 `ue4ss` 文件夹），否则会因重复加载而导致游戏启动崩溃。

### 卸载

删除以下文件夹：

```text
\steamapps\common\Palworld\Pal\Binaries\Win64\ue4ss\Mods\RemoteFastTravel
```

本 Mod 不修改存档。
