# 游戏音频素材清单

第二阶段接入五首游戏配乐、七段英雄登场和十四个战斗拟音。下表保留第一阶段仍在使用的 14 个 Kenney 通用音效。2026-12-01 从 GitHub 上逐包下载并锁定提交。当前开发环境访问 Kenney 官方下载页收到代理 403。下列仓库是对应素材包的公开 Godot 移植版，保留随包分发的 CC0 声明。三套包的文件均已实际取得。

| 素材包 | 来源与锁定版本 | 授权 |
| --- | --- | --- |
| RPG Audio | [Kenney 发布页](https://kenney.nl/assets/rpg-audio) · [Boyquotes 的 Godot 移植版](https://github.com/Boyquotes/kenney-rpg-audio-for-godot/tree/22eb79bb843bbcadcaa6ed119353a33265ffad11) | [CC0 1.0](../assets/audio/licenses/CC0-1.0.txt) |
| Impact Sounds | [Kenney 发布页](https://kenney.nl/assets/impact-sounds) · [Boyquotes 的 Godot 移植版](https://github.com/Boyquotes/kenney-impact-sounds-for-godot/tree/999dd1684873f8b020a3aa5b26e713da21688924) | [CC0 1.0](../assets/audio/licenses/CC0-1.0.txt) |
| Interface Sounds | [Kenney 发布页](https://kenney.nl/assets/interface-sounds) · [Calinou 的 Godot 移植版](https://github.com/Calinou/kenney-interface-sounds/tree/4596a49eaf5a533948d49a47467f606bcdea70ff) | [Kenney 的 CC0 声明](../assets/audio/licenses/Kenney-Interface-Sounds-LICENSE.txt) |

## 沿用的界面、采集与普通召唤音效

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
| `collection/ore_acquired.ogg` | 取得原矿 | Impact Sounds · `impact_glass_light_003.ogg` | 0.210 秒 |
| `collection/ore_delivered.ogg` | 水晶抵达城堡 | RPG Audio · `book_place_2.ogg` | 0.354 秒 |
| `combat/summon.ogg` | 普通单位成功召唤 | RPG Audio · `footstep_5.ogg` | 0.276 秒 |

这 14 个沿用片段的源文件、包内路径和成品校验和见[原始采样记录](../assets/audio/source-checksums.tsv)。

## 第二阶段成品及署名

| 音频 | 游戏内用途 | 素材与处理记录 |
| --- | --- | --- |
| 五首背景音乐 | 主菜单、骑士、魔法、传奇、胜利结算 | [编曲和录音来源](AUDIO_POLISH_MUSIC.md) |
| 七段英雄登场音效 | 按成功部署的英雄 ID 播放 | [七英雄音色与署名](AUDIO_POLISH_HEROES.md) |
| 战斗音效 | 近战、弓弩、攻城、魔法、泰坦和建筑受击 | [分事件拟音与许可](AUDIO_POLISH_COMBAT.md) |
| 骑士时代英雄专属技能 | 皇家骑士长的王者裁决及神射手的贯星神箭，各在实际释放时播放一次 | [试听与分层记录](AUDIO_POLISH_HEROES.md#骑士时代专属技能试听) |

声音、事件键、音量、音高变化及重触发间隔集中在[音频配置](../resources/audio/audio_catalog.tres)。前四首音乐循环，胜利曲单次播放。矿工音效使用采集事件。教师可在独立音频面板调整五条总线的音量与静音，Voice 总线保留给引导等语音反馈。题目通过图形和答案键呈现。导出预设包含[音频署名和许可证](../assets/audio/licenses)。
