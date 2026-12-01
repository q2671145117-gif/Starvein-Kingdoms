# 战斗音效制作与授权

本批 14 个战斗音效均由真实素材分层编辑。挥剑与剑击命中分别用独立的声音，弓与弩各有自己的释力瞬态，投石机起手和石弹击中也分别取样。城堡崩塌保留结构断裂到碎石落定的过程。普通召唤声继续使用第一阶段已选的脚步素材。

## 成品与原片

路径均相对于对应的来源根目录。表内列出每一层实际使用的原片。最后两列是对最终文件以 FFmpeg 解码、4 倍重采样所得真峰值以及文件字节数。

| 成品与时长 | 素材 | 声音处理 | 峰值 dBTP | 字节 |
| --- | --- | --- | ---: | ---: |
| `sword_attack.ogg` · 0.471 秒 | RPG `knife_slice_2.ogg`<br>0 A.D. `attack/weapon/sword_attack_01.ogg` | 剑锋的空气运动为主体，刀片擦动只保留短促的高频边缘。 | -3.16 | 11,564 |
| `sword_hit.ogg` · 0.344 秒 | Impact `impact_punch_heavy_003.ogg`<br>RPG `knife_slice.ogg`<br>0 A.D. `attack/impact/shield_wood_03.ogg` | 有重量的近场触击先到，随后是短木质反馈和刀刃收尾。 | -3.29 | 8,374 |
| `shield_block.ogg` · 0.365 秒 | Impact `impact_wood_heavy_003.ogg`<br>0 A.D. `attack/impact/shield_metal_02.ogg`<br>0 A.D. `attack/impact/shield_wood_03.ogg` | 以木盾冲击和低沉木材共振承托短金属胄片。 | -3.01 | 9,357 |
| `spear_attack.ogg` · 0.352 秒 | 0 A.D. `attack/weapon/arrowfly_03.ogg`<br>RPG `cloth_belt.ogg`<br>0 A.D. `attack/weapon/pike_attack_02.ogg` | 布带摩擦起手后快速推近枪头气流。 | -3.66 | 10,285 |
| `arrow_release.wav` · 0.372 秒 | 0 A.D. `attack/weapon/arrowfly_03.ogg`<br>0 A.D. `attack/weapon/bow_attack_01.ogg` | 截取弓弦发射瞬态，延后 31 毫秒进入箭身飞越声。 | -3.03 | 65,886 |
| `crossbow_release.ogg` · 0.453 秒 | 0 A.D. `attack/weapon/arrowfly_03.ogg`<br>0 A.D. `attack/siege/ballist_attack_01.ogg`<br>0 A.D. `attack/weapon/bow_attack_01.ogg`<br>RPG `metal_latch.ogg` | 扳机、弩臂释力、弦击与箭风依次错开。 | -3.14 | 10,982 |
| `siege_fire.ogg` · 0.875 秒 | RPG `creak_2.ogg`<br>Impact `impact_plank_medium_002.ogg`<br>0 A.D. `attack/siege/onager_shooting_11.ogg` | 木架吱响、绳索释力与投掷臂回弹组成前摇动作。 | -3.17 | 16,952 |
| `siege_impact.ogg` · 0.851 秒 | 0 A.D. `attack/impact/siegeprojectilehit_03.ogg`<br>0 A.D. `attack/impact/sling_stone_03.ogg` | 近场石弹撞地后落下两组不同距离的碎石。 | -2.96 | 14,992 |
| `heavy_impact.ogg` · 0.563 秒 | Impact `impact_punch_heavy_002.ogg`<br>0 A.D. `attack/impact/sling_stone_03.ogg`<br>0 A.D. `ambient/weather/thunder_10.ogg` | 闷击起音下面叠入压低的真实雷鸣，石材二次接触提供颗粒感。 | -3.11 | 9,157 |
| `magic_charge.ogg` · 0.820 秒 | VSCO 2 CE `Woodwinds/Flute/susvib/LDFlute_susvib_E4_v1_1.wav`<br>VSCO 2 CE `Strings/Harp/KSHarp_D4_mf.wav`<br>0 A.D. `attack/fire/sp_11.ogg` | 用带气息的持续长笛、反向竖琴衰减和火纹构成上升层。 | -3.05 | 15,846 |
| `magic_cast.wav` · 0.750 秒 | 0 A.D. `attack/weapon/arrowfly_03.ogg`<br>VSCO 2 CE `Woodwinds/Flute/susvib/LDFlute_susvib_E4_v1_1.wav`<br>VSCO 2 CE `Strings/Harp/KSHarp_D4_mf.wav` | 截取竖琴开弦、圆润长笛和短空气纹理表现治疗或庇护释放。 | -3.17 | 132,588 |
| `magic_hit.ogg` · 0.624 秒 | VSCO 2 CE `Strings/Harp/KSHarp_D4_mf.wav`<br>0 A.D. `attack/fire/sp_11.ogg`<br>0 A.D. `ambient/weather/thunder_10.ogg` | 真实火焰纹理打开，雷鸣与竖琴余振形成中低频爆发和收尾。 | -3.20 | 15,270 |
| `castle_hit.ogg` · 0.503 秒 | Impact `impact_wood_heavy_004.ogg`<br>0 A.D. `attack/impact/siegeprojectilehit_03.ogg`<br>0 A.D. `attack/impact/sling_stone_03.ogg` | 硬木与沉石快速接触，低频砖石在后方跟进。 | -3.09 | 9,546 |
| `castle_destroyed.ogg` · 2.995 秒 | 0 A.D. `attack/destruction/building_collapse_large_02.ogg`<br>0 A.D. `attack/destruction/explode_debris_20.ogg`<br>Impact `impact_plank_medium_003.ogg`<br>0 A.D. `attack/impact/sling_stone_03.ogg` | 建筑断裂后出现主体倒塌、松散瓦砾和多层碎石回落。 | -3.31 | 40,676 |

整体采用 44.1 kHz 双声道。两个已有的 WAV 入口使用 16 位 PCM，其余为 Ogg Vorbis。成品共 371,475 字节，约 0.35 MiB。各片先裁切头尾静音，分层调整音高与瞬态，低频滚降、弱立体声反射和软限制用于保留峰值余量。14 份均通过解码、非静音、时长和峰值检查。课堂扬声器上的听感与对话清晰度仍需人工试听。

## 来源与署名

- **Wildfire Games · 0 A.D.** 使用仓库 `61a3b9507d974084e6badb88a0826bd89a6d5b8b` 的 `binaries/data/mods/public/audio/`，作者为 Wildfire Games，版权 © 2009。该目录明示允许商业使用、修改和分发，要求署名及相同许可。上表所列 14 个混音成品均以 CC BY-SA 3.0 分发。分发试听或包含这些音频的录制时请附音频署名及相应许可。[原作者](http://www.wildfiregames.com/) · [锁定版本和逐文件目录](https://github.com/0ad/0ad/tree/61a3b9507d974084e6badb88a0826bd89a6d5b8b/binaries/data/mods/public/audio) · [原始声明](../assets/audio/licenses/Wildfire-Games-Audio.txt) · [许可链接](https://creativecommons.org/licenses/by-sa/3.0/)
- **Kenney · RPG Audio / Impact Sounds**。使用已核对的 CC0 素材库，分别为提交 `22eb79bb843bbcadcaa6ed119353a33265ffad11`、`999dd1684873f8b020a3aa5b26e713da21688924` 的音效目录。只将上表所列刀刃、木材、布带、闩扣及钝击局部用于混音。[RPG 包](https://github.com/Boyquotes/kenney-rpg-audio-for-godot/tree/22eb79bb843bbcadcaa6ed119353a33265ffad11) · [Impact 包](https://github.com/Boyquotes/kenney-impact-sounds-for-godot/tree/999dd1684873f8b020a3aa5b26e713da21688924) · [CC0 原文](../assets/audio/licenses/CC0-1.0.txt)
- **Versilian Studios · Chamber Orchestra 2 Community Edition**。魔法音效使用 CC0 的长笛及竖琴原声录音片段，固定提交 `440300901dfe9275fd84e0b7763af1f8443ae62e`。来源表保留相对路径。[源库与授权](https://github.com/sgossner/VSCO-2-CE/tree/440300901dfe9275fd84e0b7763af1f8443ae62e)

导出或单独分发的项目可使用随音频附带的简版署名。[Combat-Polish-Credits.txt](../assets/audio/licenses/Combat-Polish-Credits.txt)
