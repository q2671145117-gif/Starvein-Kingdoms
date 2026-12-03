# 七位英雄的登场音效

七段独立立体声提示均在本轮编排，44.1 kHz Ogg Vorbis。试听建议先用同一系统音量播放前三个短句，再比较女王与星神的人声、龙神的低音与剑仙的高频轮廓。表中响度与真峰值由 FFmpeg loudnorm 解码成品测得，正式对局还会经过教师总线、电平和并发控制。

| 角色及独立试听文件 | 时长 | LUFS-I | dBTP | 听辨线索 |
| --- | ---: | ---: | ---: | --- |
| [皇家骑士长](../assets/audio/heroes/captain.ogg) | 2.95 s | −17.8 | −11.2 | 拔刃启动，短圆号上行后展开 D 大调和弦。低音提琴与实录管弦大鼓支撑斩击重音。 |
| [神射手](../assets/audio/heroes/sharpshooter.ogg) | 2.53 s | −18.3 | −9.6 | 向中心聚拢的风声与绷弦感先出现。真实放箭录音、低音拨弦和横过声场的箭声构成释放，远端用一截高音长笛收尾。 |
| [大魔导师](../assets/audio/heroes/archmage.ogg) | 3.28 s | −18.1 | −7.0 | 竖琴颗粒从左右交错向上攀升，倒放的泛音倒吸入中心。大鼓与悬置和弦在一个落点绽开，尾部逐音回落。 |
| [精灵女王](../assets/audio/heroes/elf_queen.ogg) | 3.38 s | −17.8 | −10.5 | 暖竖琴起句，真实女声从轻柔的「乌」元音交叠到「啊」。长笛与微弱布料摩擦在两侧交替，模拟花叶舒展。 |
| [太古龙神](../assets/audio/heroes/dragon_king.ogg) | 3.40 s | −17.8 | −9.2 | 野外录制的狮吼剪成呼入、长吟和尾部应答，降调后叠加低音弦乐颤弓、圆号和两次大鼓。低通限制吼声的尖锐上沿。 |
| [永恒星神](../assets/audio/heroes/star_queen.ogg) | 3.92 s | −17.8 | −9.1 | 较低的男声先进入，女中音和女高音分次展开。低音踏音、开阔和弦、反向竖琴光带和延迟到达的大鼓形成登场顶点。 |
| [无极剑仙](../assets/audio/heroes/wuji_sword_immortal.ogg) | 3.10 s | −17.9 | −7.2 | 五声音列拨弦和长笛先行。八次独立定位的抽刃、切风之声由疏到密，最后一次配低鼓与轻微金属余振。 |

## 来源、署名与修改

- **真人乐器。** VS Chamber Orchestra 2 Community Edition，Versilian Studios / Sam Gossner、Ivy Audio / Simon Dalzell 录制，Elan Hickler / Soundemote 剪辑，CC0 1.0。本轮重新演奏与分层，调整音高、声像、包络和混响。使用的录音为圆号 `MOHorn_stac_C3_v3_rr1`、`MOHorn_sus_C3_v3_1`，竖琴 `KSHarp_D4_mf`、`KSHarp_E5_mf`、`KSHarp_A6_mf`，低音提琴 `BKCtbss_Trem_C1_v2_rr1`，长笛 `LDFlute_susvib_E4_v1_1`，打击乐 `BDrumNewhit_v6_rr2_Sum`、`Anvil_Hit1_v2_Sum`。[乐库主页](https://vis.versilstudios.com/vsco-community.html) · [锁定源码与许可证](https://github.com/sgossner/VSCO-2-CE/tree/440300901dfe9275fd84e0b7763af1f8443ae62e)
- **无词人声。** Choir samples derived from VocalSet (Wilkins, Seetharaman, Wahl, Pardo 2018), CC BY 4.0. 采用 thepok 的 epic-choir v1.0 合唱分部取样。剪去前导、按声部分配音高、重新编写和声、混合元音与加入房间尾响。实际使用 `A_ah_mf_D4`、`A_ah_mf_E4`、`B_oh_mf_C3`、`S_ah_mf_C5`、`S_oo_mf_C5`、`S_oo_mf_D5`、`T_oh_mf_C4`、`T_oh_mf_E3`。使用此人声的为精灵女王和永恒星神。两段作品的工程文件名下均嵌有来源说明。[原始数据与作者](https://doi.org/10.5281/zenodo.1442513) · [合唱分部版本](https://github.com/thepok/epic-choir/releases/tag/v1.0) · [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)
- **拔剑与衣料。** Kenney，RPG Audio，CC0 1.0。使用 `draw_knife_1/2/3`、`knife_slice`、`knife_slice_2` 和 `cloth_2`，分别剪短、移调、滤波并定位至左右声像。[Kenney 原项目](https://kenney.nl/assets/rpg-audio) · [已核对的 Godot 移植来源](https://github.com/Boyquotes/kenney-rpg-audio-for-godot/tree/22eb79bb843bbcadcaa6ed119353a33265ffad11)
- **弓弦与箭飞。** Wildfire Games，© 2009，0 A.D. 音频。本轮截取 `attack/weapon/bow_attack_05.ogg` 的释放段，对 `attack/weapon/arrowfly_01.ogg` 变速、滤波、声像处理，再叠加原创乐句。衍生文件 `sharpshooter.ogg` 按 CC BY-SA 3.0 分发，署名及许可链接已写入 OGG 注释。[Wildfire Games](https://www.wildfiregames.com/) · [上游样本](https://github.com/0ad/0ad/tree/61a3b9507d974084e6badb88a0826bd89a6d5b8b/binaries/data/mods/public/audio/attack/weapon) · [上游授权](../assets/audio/licenses/Wildfire-Games-Audio.txt) · [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/)
- **龙吟拟音。** Wildfire Games，© 2009，0 A.D. 音频，`actor/fauna/animal/lion_attack2.ogg` 的录音作者标签为 Bidone。经选段、降调、分层、滤波，与原创低音管弦动机混音。衍生文件 `dragon_king.ogg` 按 CC BY-SA 3.0 分发，署名及许可链接已写入 OGG 注释。[Wildfire Games](https://www.wildfiregames.com/) · [上游样本](https://github.com/0ad/0ad/blob/61a3b9507d974084e6badb88a0826bd89a6d5b8b/binaries/data/mods/public/audio/actor/fauna/animal/lion_attack2.ogg) · [上游授权](../assets/audio/licenses/Wildfire-Games-Audio.txt) · [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/)

七段均为一次性登场音频。低频在教室小扬声器上的再现、龙吟的刺激程度、人声与现场童声之间的辨识度需在目标设备试听后判断。

## 骑士时代专属技能试听

两段 44.1 kHz 立体声拟音分别从原始武器、环境及乐器录音重新剪辑。技能实际触发时播放一次。每个真实命中目标有独立画面反馈，声音以一次整体释放和冲击呈现。音量随现有 Combat 总线，优先级高于普通攻击，两方同帧释放也可分别播放。

| 技能 | 声音层次 | 时长 | LUFS-I | dBTP |
| --- | --- | ---: | ---: | ---: |
| [王者裁决](../assets/audio/heroes/royal_judgment.ogg) | 钢刃和切风从出招帧起音，石材和实录大鼓迅速接入，圆号与火焰纹理渐退。 | 1.26 s | −22.26 | −4.41 |
| [贯星神箭](../assets/audio/heroes/star_piercing.ogg) | 双弓弦录音支撑首个瞬态，错向穿行的气流构成风压，从石击、低频雷鸣过渡为短余风。 | 1.15 s | −21.49 | −3.92 |

成品共 51,893 字节。逐轨来源、锁定版本和修改范围随包分发，音频采用 CC BY-SA 3.0。表内数据由 FFmpeg 对成品解码测得，实机听感仍需在目标设备验收。[技能音频署名](../assets/audio/licenses/Knight-Hero-Skill-Credits.txt)
