# 第二阶段背景音乐与录音授权

五首配乐为本次候选原创编曲。旋律、和声、乐句分工、打击乐节奏与场景收束均分别编写。器乐取自实际录制的乐器多采样，传奇时代的四部无词合唱取自授权的真人歌声。本次访问指定的 OpenGameArt 曲目页面时服务器返回 403，未从这些页面取得或使用原曲。

## 分曲试听

| 场景与曲名 | 速度与乐器 | 长度 | 综合响度 | 真峰值 |
| --- | --- | ---: | ---: | ---: |
| [主菜单 · 双冠之上](../assets/audio/bgm/menu.ogg) | D 大调，约 90 BPM，圆号陈述主题，弦乐接答，末段以长笛及高音弦乐扩大音域。 | 64.314 秒 | −17.99 LUFS | −6.26 dBTP |
| [骑士 · 迎风的旗帜](../assets/audio/bgm/knight.ogg) | E 小调，约 130 BPM，短弓与大小鼓形成行进律动，中段换双簧管，再由长笛与弦乐应答。 | 44.525 秒 | −18.00 LUFS | −5.27 dBTP |
| [魔法 · 月光观星台](../assets/audio/bgm/magic.ogg) | C 小调三拍子，约 94 BPM，竖琴分解和弦支撑长笛主题，弦乐接唱，过门处加入错位琶音。 | 46.183 秒 | −17.99 LUFS | −6.05 dBTP |
| [传奇 · 星穹圣咏](../assets/audio/bgm/legendary.ogg) | D 小调，约 92 BPM，圆号、弦群与后段小号带动主题。女高、女低、男高、男低四声部唱出 oo、oh、ah 元音，大鼓、锣、铜钹标出长句落点。 | 62.915 秒 | −18.01 LUFS | −5.52 dBTP |
| [胜利 · 并举双冠](../assets/audio/bgm/victory.ogg) | D 大调，约 118 BPM。小号与圆号的凯旋号奏、竖琴上行和终止和弦。末两小节渐慢，留出演奏尾响。 | 19.686 秒 | −16.99 LUFS | −5.60 dBTP |

全部为 44.1 kHz 立体声 Ogg Vorbis，编码质量档 5。五个文件共 4,214,042 字节（约 4.02 MiB）。菜单及三个时代均将上一遍演奏的尾响加入循环起点。四首正式编码解码后，循环接点的最大单样本跨界幅差依次为 −64.5、−46.1、−65.0、−51.6 dBFS。胜利曲为有终止和弦的单次播放。上表响度为文件直接解码后 EBU R128 测量值，实际游戏音量还受教师设置和英雄登场的自动混音影响。

## 采样来源与处理

- **Versilian Studios Chamber Orchestra 2 Community Edition**。录音 Sam Gossner、Simon Dalzell，剪辑 Elan Hickler / Soundemote。授权为 CC0 1.0。采用弦群持续弓与跳弓、圆号、小号、长笛、双簧管、竖琴、音乐会大鼓、鼓击、锣与钹等实录。按音区选择采样，逐音编写力度、时值、奏法、声部位置及乐句速度，混入立体声房间反射与尾响。[上游固定版本](https://github.com/sgossner/VSCO-2-CE/tree/440300901dfe9275fd84e0b7763af1f8443ae62e) · [CC0 授权记录](../assets/audio/licenses/VSCO2-CE-CC0.txt)
- **AgentSound VocalSet Choir / epic-choir v1.0**，由 thepok 基于 *VocalSet: A Singing Voice Dataset*, Version 1.2 制作。数据集作者 Julia Wilkins、Prem Seetharaman、Alison Wahl、Bryan Pardo（2018），CC BY 4.0。使用四个声部的 mf 元音录音按和声排列，做近邻音高移调、起音错开、独立声部包络、平移声像及混响，再与传奇器乐分轨混音。上游署名文件列有歌手编号及上游对原录音所作的剪辑、分组与变调。[采样发行版](https://github.com/thepok/epic-choir/releases/tag/v1.0) · [原始数据集](https://doi.org/10.5281/zenodo.1442513) · [署名](../assets/audio/licenses/VocalSet-epic-choir-ATTRIBUTION.txt) · [许可](../assets/audio/licenses/VocalSet-epic-choir-LICENSE.txt)

最终混音实际采纳的样本在清单中逐项记录原路径、源文件 SHA-256 与所用场景。[逐文件来源清单](../assets/audio/licenses/Orchestral-Music-Samples.tsv)

本阶段交付的是分声部采样编曲，细节与教室扬声器上的听感留待人工试听。各时代主题长度为一段完整乐句循环，多分钟战斗中会再次听到主题。
