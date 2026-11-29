# 魔法时代实战审片

录像在 Godot 4.7.2 中运行双人战斗场景，角色自行移动、选择目标并施放已有技能。各片以初始部署和随机种子复现。每秒推进 60 个物理步，每两步采集一次游戏窗口，按 30 FPS 播放。静帧另在事件所在的精确物理步采集，便于分辨出手、实际生效和余光。事件表里的生命变化取自战斗模拟。

| 角色 | 可以在录像中核对的动作与效果 | 真实录像 | 六个关键帧 | 模型事件 |
| --- | --- | --- | --- | --- |
| 魔剑士 | 接近两名盾骑士。首次起手落空，第四次有效攻击在第 740 步对主目标造成 18 点伤害，相邻盾骑士受到 12 点魔刃伤害。 | [播放](magic_swordsman.mp4) | [查看](magic_swordsman-frames.webp) | [记录](magic_swordsman-events.tsv) |
| 岩石巨怪 | 迎着守军的箭前进，在第 219 步击中城门，耐久由 300 降至 273。红方退场合集另展示岩石碎片。 | [播放](golem.mp4) | [查看](golem-frames.webp) | [记录](golem-events.tsv) |
| 冰霜术士 | 向空中的狮鹫施法，第 121 步使其受到伤害及三秒冰霜。目标移动倍率为 0.75，普通攻击间隔倍率为 1.20。 | [播放](frost_mage.mp4) | [查看](frost_mage-frames.webp) | [记录](frost_mage-events.tsv) |
| 狮鹫 | 展翼接近地面的巨怪，转入俯冲攻击。第 152 步普通攻击命中，收势期间仍有独立地面影子。 | [播放](griffin.mp4) | [查看](griffin-frames.webp) | [记录](griffin-events.tsv) |
| 精灵祭司 | 跟随盾骑士，等其实际承伤后施法，第 194 步将友军生命由 86.5 恢复至 94.5。 | [播放](priest.mp4) | [查看](priest-frames.webp) | [记录](priest-events.tsv) |
| 火焰精灵 | 向地面双目标吐火，第 435 步分别造成 14 和 7 点伤害，第 495 步两人各损失 3 点灼烧生命。 | [播放](fire_spirit.mp4) | [查看](fire_spirit-frames.webp) | [记录](fire_spirit-events.tsv) |
| 大魔导师 | 第 454 步风暴打中四个目标，含三个各承受 32 点伤害的巨怪。之后本人持续承伤，第 877 步得到 60 点屏障。 | [播放](archmage.mp4) | [查看](archmage-frames.webp) | [记录](archmage-events.tsv) |
| 精灵女王 | 第 129 步为参战伙伴提供 5 秒、20% 减伤，第 323 步祝福两名真正受伤的伙伴，各自恢复 30 生命。 | [播放](elf_queen.mp4) | [查看](elf_queen-frames.webp) | [记录](elf_queen-events.tsv) |

**双人战场全景。** 双方各八名本批角色自然交战，两个大魔导师施放风暴，精灵女王为友军祝福和守护，祭司继续治疗。录像保留两座城堡、底部数学题板、时代和召唤栏。近景影片均为原始窗口的固定裁切。[1920×1080 混合军团录像](mixed.mp4) · [完整游戏截图](mixed-full.webp) · [混战关键帧](mixed-frames.webp) · [双方技能及生命记录](mixed-events.tsv)

**红方受击与退场。** 八段独立交战使用相同的六名蓝方重弩手。以各自主体被正常击败的时刻对齐为一组，涵盖死亡前与人口释放后的 34 个电影帧。每个分格注明自己的物理步号。[八种退场录像](red-departures.mp4) · [近景截图](red-departures.webp) · [伤害和移除记录](red-departures.tsv)

**满人口压力。** 每侧 60 人同时部署，含两名魔法英雄和一名无极剑仙。渲染性能与双侧触点测量在单独的压力场景采集，影片采集将模拟按步推进，影片的播放帧率不代表设备实测帧率。[120 人开阵全屏实拍](crowd-120.webp) · [测量方法与结果](performance.md) · [逐帧原始数据](frame-times.tsv) · [两侧答题输入](touch-events.tsv)

## 复现

在项目根目录打开 1920×1080 的 Godot 窗口。Godot 输出目录应位于工程以外，打包使用 FFmpeg、FFprobe、Pillow 与中文字体。可用 `SV_REVIEW_UNIT=frost_mage` 单独采集一个角色；`mixed` 选择 16 人全屏对局。影片、动作板和截取区域均来自真正绘制出的游戏窗口。

```sh
export SV_REVIEW_OUT=/tmp/magic-film SV_REVIEW_MODE=capture
godot --path . --resolution 1920x1080 --audio-driver Dummy --script docs/reviews/phase-6e-2/capture.gd
python docs/reviews/phase-6e-2/package.py /tmp/magic-film /tmp/magic-release

export SV_REVIEW_OUT=/tmp/magic-exits SV_REVIEW_MODE=exit-trace
godot --headless --path . --script docs/reviews/phase-6e-2/capture.gd
export SV_REVIEW_MODE=exit-capture
godot --path . --resolution 1920x1080 --audio-driver Dummy --script docs/reviews/phase-6e-2/capture.gd
python docs/reviews/phase-6e-2/package.py /tmp/magic-exits /tmp/magic-release red-departures
```

用 `SV_REVIEW_MODE=trace` 跑九个正面交战剧本可得到每场事件和帧号/位置表。另以 `SV_REVIEW_MODE=stress` 运行 [压力入口](stress.gd)，用 `SV_REVIEW_QUALITY=0/1/2` 选择低、中、高档。压测时预先建好 `SV_REVIEW_OUT` 目录。

## 同一部署的战斗对照

将相同采集入口用于独立导出的骑士时代候选 `63be9d2` 与本次魔法时代候选。九场的 248 行事件和 109 个关键采样的物理步、双方所跟踪单位的脚点坐标逐字节相同。红方八场有 48 行事件相同，八名红方主体死亡后其一侧人口均为 0。九条战斗片与一条独立退场合辑合计 2,227 个视频帧，交付时完整解码核对。[每片尺寸、解码帧数及对照签名](capture-verification.tsv)

[八种原画、蓝红姿态与五个独立技能截图](art-review.md) · [战斗时序、朝向和完整回归](verification.md) · [本批逐文件修改清单](files.tsv)
