# 音频系统第一阶段素材清单

本候选使用 Kenney 制作的 23 个通用音效，共 405,162 字节。2026-12-01 从 GitHub 上逐包下载并锁定提交。当前开发环境访问 Kenney 官方下载页收到代理 403。下列仓库是对应素材包的公开 Godot 移植版，保留随包分发的 CC0 声明。三套包的文件均已实际取得。

| 素材包 | 来源与锁定版本 | 授权 |
| --- | --- | --- |
| RPG Audio | [Kenney 发布页](https://kenney.nl/assets/rpg-audio) · [Boyquotes 的 Godot 移植版](https://github.com/Boyquotes/kenney-rpg-audio-for-godot/tree/22eb79bb843bbcadcaa6ed119353a33265ffad11) | [CC0 1.0](../assets/audio/licenses/CC0-1.0.txt) |
| Impact Sounds | [Kenney 发布页](https://kenney.nl/assets/impact-sounds) · [Boyquotes 的 Godot 移植版](https://github.com/Boyquotes/kenney-impact-sounds-for-godot/tree/999dd1684873f8b020a3aa5b26e713da21688924) | [CC0 1.0](../assets/audio/licenses/CC0-1.0.txt) |
| Interface Sounds | [Kenney 发布页](https://kenney.nl/assets/interface-sounds) · [Calinou 的 Godot 移植版](https://github.com/Calinou/kenney-interface-sounds/tree/4596a49eaf5a533948d49a47467f606bcdea70ff) | [Kenney 的 CC0 声明](../assets/audio/licenses/Kenney-Interface-Sounds-LICENSE.txt) |

## 当前选用

| 项目音频（相对于 `assets/audio/`） | 事件 | 素材包与原文件 | 时长 |
| --- | --- | --- | ---: |
| `ui/button_click.wav` | 按钮短触 | Interface Sounds · `click_005.wav` | 0.019 秒 |
| `ui/answer_correct.wav` | 首答正确 | Interface Sounds · `confirmation_004.wav` | 0.501 秒 |
| `ui/answer_corrected.wav` | 纠错成功 | Interface Sounds · `confirmation_001.wav` | 0.295 秒 |
| `ui/answer_wrong.wav` | 答错后的短促、温和提示 | Interface Sounds · `back_002.wav` | 0.091 秒 |
| `ui/crystal_gain.wav` | 星晶正式入账（包含自然恢复和运矿结算） | Interface Sounds · `glass_006.wav` | 0.132 秒 |
| `ui/energy_full.wav` | 能量槽充满 | Interface Sounds · `maximize_007.wav` | 0.193 秒 |
| `ui/hero_progress_full.wav` | 英雄进度充满 | Interface Sounds · `question_001.wav` | 0.501 秒 |
| `ui/era_advanced.wav` | 文明时代进化 | Interface Sounds · `maximize_009.wav` | 0.228 秒 |
| `ui/castle_danger.wav` | 城堡濒危 | Interface Sounds · `question_004.wav` | 0.338 秒 |
| `ui/victory.wav` | 胜利 | Interface Sounds · `confirmation_002.wav` | 0.562 秒 |
| `collection/mining.ogg` | 矿工开始采集 | Impact Sounds · `impact_mining_002.ogg` | 0.805 秒 |
| `collection/ore_acquired.ogg` | 取得原矿、魔法基础命中 | Impact Sounds · `impact_glass_light_003.ogg` | 0.210 秒 |
| `collection/ore_delivered.ogg` | 水晶抵达城堡 | RPG Audio · `book_place_2.ogg` | 0.354 秒 |
| `combat/summon.ogg` | 普通单位成功召唤 | RPG Audio · `footstep_5.ogg` | 0.276 秒 |
| `combat/sword_attack.ogg` | 剑类攻击 | Impact Sounds · `impact_metal_light_001.ogg` | 0.252 秒 |
| `combat/spear_attack.ogg` | 枪类攻击 | RPG Audio · `chop.ogg` | 0.240 秒 |
| `combat/arrow_release.wav` | 弓弦与弩弦发射 | Interface Sounds · `pluck_002.wav` | 0.181 秒 |
| `combat/heavy_impact.ogg` | 重型攻击 | Impact Sounds · `impact_soft_heavy_004.ogg` | 0.501 秒 |
| `combat/siege_fire.ogg` | 攻城发射 | Impact Sounds · `impact_metal_heavy_003.ogg` | 0.207 秒 |
| `combat/magic_cast.wav` | 魔法施放 | Interface Sounds · `maximize_008.wav` | 0.245 秒 |
| `combat/castle_hit.ogg` | 城堡受击 | Impact Sounds · `impact_wood_heavy_004.ogg` | 0.313 秒 |
| `combat/castle_destroyed.ogg` | 城堡摧毁 | RPG Audio · `door_close_4.ogg` | 0.603 秒 |
| `heroes/summon.ogg` | 七位英雄共用登场声 | Impact Sounds · `impact_bell_heavy_003.ogg` | 0.654 秒 |

原片与工程文件的 SHA-256、包内路径、时长、增益和解码峰值列在校验表。直接复制 1 个音效。其余 22 个只降低增益，WAV 写回 PCM，OGG 重新以 Vorbis 编码。全部片段保持原时长、采样率和声道，96 kHz 解码峰值在 −4.2 至 −3.0 dBTP。答错选用短促的 `back_002.wav`，约 91 毫秒，主能量位于较低频段。均衡、强弱和集体环境中的可听效果留待人工试听。[校验表](../assets/audio/source-checksums.tsv)

## 后续资源接口

- 更新音效时，在统一目录替换相应文件或修改音频目录资源中的路径与音量。每条事件可独立调整增益、播放间隔及优先级。[音频目录资源](../resources/audio/audio_catalog.tres)
- 背景音乐预留 `bgm/menu.ogg`、`bgm/knight.ogg`、`bgm/magic.ogg`、`bgm/legendary.ogg` 和 `bgm/victory.ogg`。主菜单与战斗时代曲默认循环，胜利曲默认播放一次。
- 各英雄已有独立路径。依次为 `heroes/captain.ogg`（皇家骑士长）、`heroes/sharpshooter.ogg`（神射手）、`heroes/archmage.ogg`（大魔导师）、`heroes/elf_queen.ogg`（精灵女王）、`heroes/dragon_king.ogg`（太古龙神）、`heroes/star_queen.ogg`（永恒星神）、`heroes/wuji_sword_immortal.ogg`（无极剑仙）。当前使用同一个登场片段。
- `voice/` 为录制语音预留。当前题板保留系统语音接口，目录可空置。
