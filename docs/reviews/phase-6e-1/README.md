# 骑士时代八种兵种 · 实战审片

本页录像取自 Godot 4.7.2 的实际双人战斗场景。八场分别部署不同对手，让相应职业有机会走到、瞄准或保护真实目标。录像截取固定战场区域，以每秒 30 帧播放。帧板中每张图的数字是 60 Hz 物理步号。战斗事件表同时给出原始生命和敌堡耐久，可辨别出手、普通命中、实际特殊技能与退场。

| 蓝方 | 固定实战取景与观察点 | 实战录像 | 命中前后关键帧 | 原始记录 |
| --- | --- | --- | --- | --- |
| 盾骑士 | 迎战剑士，举盾、持刃近击，承受普通物理伤害后收势 | [播放](knight.mp4) | [6 帧](knight-frames.webp) | [事件](knight-events.tsv) |
| 弓箭手 | 独立接近岩石巨怪，搭箭、开弓、松弦 | [播放](archer.mp4) | [6 帧](archer-frames.webp) | [事件](archer-events.tsv) |
| 长枪兵 | 两手持枪随步推进，瞄准大型岩石巨怪前刺并回收 | [播放](spearman.mp4) | [6 帧](spearman-frames.webp) | [事件](spearman-events.tsv) |
| 轻骑兵 | 马匹独立跑足 140 px，第 181 步冲锋命中造成 18 伤害，第 271 步普通命中造成 12 伤害 | [播放](light_cavalry.mp4) | [6 帧](light_cavalry-frames.webp) | [事件](light_cavalry-events.tsv) |
| 重弩手 | 举弩、释放、装填；目标的生命在第 134 步扣除 18 | [播放](crossbowman.mp4) | [6 帧](crossbowman-frames.webp) | [事件](crossbowman-events.tsv) |
| 投石车 | 车轮推进、摆臂蓄能，真实攻城命中使红堡从 300 降至 270 | [播放](catapult.mp4) | [6 帧](catapult-frames.webp) · [1080p 全景](catapult-full.webp) | [事件](catapult-events.tsv) |
| 皇家骑士长 | 攻击及物理保护光环。第 214 步友军盾骑士承受巨怪 18 点攻击，盾骑士的 25% 固有护甲加上 10% 光环，生命从 100 变为 88.3 | [播放](captain.mp4) | [6 帧](captain-frames.webp) · [1080p 全景](captain-full.webp) | [事件](captain-events.tsv) |
| 神射手 | 普攻与穿透箭各自结算。穿透箭自然等待八秒，第 516 步穿过三名岩石巨怪，各扣 18 点生命 | [播放](sharpshooter.mp4) | [6 帧](sharpshooter-frames.webp) | [事件](sharpshooter-events.tsv) |

## 红方受击及退场

额外八场分别部署一个红方样板单位，对阵六个蓝方重弩手，直到其生命耗尽。合成片的每格来自独立一局，以真实阵亡相对时刻对齐，底部标注各自的实际物理步。两排分别观察普通单位、骑兵、攻城机械和两名英雄的受击及退场。记录同时验证其从模型移除后红方占用人口归零。[八场并排录像](red-departures.mp4) · [阵亡后姿态帧](red-departures.webp) · [生命及退场事件](red-departures.tsv)

## 采集口径与复现

- 使用单一固定种子。短暂备战后，模型依正式战场的物理步推进；每名兵种的原始属性、目标选择、实际移动、伤害结果及技能计时直接由战斗模型给出。为清楚观察神射手的贯穿，脚本在第 490 步把两名后续增援部署于既有目标后方，随后它们自行寻敌行军。模拟不会预充穿透箭、改动生命或人为触发死亡。
- 录像按每两个物理步读回一次真实 1920×1080 窗口像素。普通交战固定裁切为 690×318，攻城镜头为 720×410。指定关键步也独立取图，供核对真实命中所在的单一步。红方退场按每名角色足底取原始 360×190 像素。录影片段用于检查动作，实时设备帧率见压力测量。
- 在 Linux Bash / 带显示设备的 Godot 环境，从工程根目录运行下列命令。Windows 可用同名环境变量。输出指定到工程外，八名样板读取各自的配置并使用同一实际对战场景。[战斗采集脚本](capture.gd) · [红方采集脚本](exits.gd) · [打包工具](package.py)

```sh
export SV_REVIEW_MODE=capture SV_REVIEW_OUT=/tmp/knight-live
godot --path . --resolution 1920x1080 --audio-driver Dummy --script docs/reviews/phase-6e-1/capture.gd
python docs/reviews/phase-6e-1/package.py /tmp/knight-live /tmp/knight-films

export SV_REVIEW_OUT=/tmp/knight-exits SV_REVIEW_MODE=trace
godot --headless --path . --script docs/reviews/phase-6e-1/exits.gd
export SV_REVIEW_MODE=capture
godot --path . --resolution 1920x1080 --audio-driver Dummy --script docs/reviews/phase-6e-1/exits.gd
python docs/reviews/phase-6e-1/package_exits.py /tmp/knight-exits /tmp/knight-films
```

设置 `SV_REVIEW_UNIT=archer` 单独拍摄某一个兵种。直接运行 `SV_REVIEW_MODE=trace` 可生成逐物理步事件表，用于核对同一部署在不同候选版本上的结果。图表只排版已有窗口像素。Xorg/llvmpipe 上提示 speech-dispatcher 库和垂直同步不可用，拍摄使用 Dummy 音频驱动。


## 满人口及回归

压力部署保留双方各 60 名单位及独立教学答题。每侧含本批所有职业、两名骑士时代英雄和一名独立剑仙，测试两侧同步释放剑阵时的渲染与输入。可从工程根目录将 `SV_REVIEW_MODE` 设为 `stress`、`SV_REVIEW_OUT` 指向工程外目录，按上面的原生窗口命令运行 `stress.gd`；用 `SV_REVIEW_QUALITY=0/1/2` 选择装饰层档位。[场景与测量口径](performance.md) · [逐帧原始样本](frame-times.tsv)

## 原画、测试与试玩复核

八张近景姿态板可逐一对照定稿、行走、命中、受击和退场。每个角色另有蓝红镜像检测与实战关键帧。[逐兵种姿态、缺图与 F5/F6 操作](art-review.md) · [全部回归和固定输入对照](verification.md) · [逐测试通过数及退出状态](headless-results.tsv) · [本批逐文件清单](files.tsv)

终稿贴图重导入后单独复拍了长枪兵 9 张、轻骑兵 11 张、重弩手 8 张和投石车 9 张指定步号关键图。在各自实际录像取景区域逐像素复核，全数与这些单位已录影片的同一步原生采样一致。盾骑士、弓箭手、皇家骑士长、神射手的交战，以及红方八场退场，均用最终导入的纹理重新录制。

八场蓝方战斗的 77 行事件与八场红方退场的 31 行事件，分别在既有候选 `b9054dd` 与本版实际执行并逐字节对照，全部相同。蓝方八场所有关键帧的步号与屏幕脚点坐标也逐字节一致。每条 MP4 在交付前经 FFmpeg 完整解码。
