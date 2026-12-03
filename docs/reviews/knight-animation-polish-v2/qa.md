# 实战录制与时序复核

Godot 4.7.2 的正式双人战斗场景按固定种子运行。脚本使用数据表的现有单位，在镜头范围内分别布置蓝红两方。模型从寻敌、移动、前摇一直推进到攻击与结算。除开局部署及神射手的普通增援外，均由原战斗模型接管。两侧各自独立录制，图像取自 1920×1080 窗口，裁切区域跟随同一投影脚点。合成片左为基线 `64b3281`，右为本轮候选。原速每两个模型步保留一图，半速每步保留一图，两者均以 30 FPS 编码。

| 兵种 | 首次普通攻击起手／命中／收势，60 Hz 模型步 | 观察用实战对照 |
| --- | --- | --- |
| 盾骑士 | 166／184／256 | [盾枪](01-front-line.mp4) |
| 长枪兵 | 189／208／272 | [盾枪](01-front-line.mp4) |
| 轻骑兵 | 177／194／267，首击实际冲锋伤害 19.5 | [骑兵与骑士长](02-cavalry-and-captain.mp4) |
| 皇家骑士长 | 241／263／331，王者裁决另在第 209 步命中 | [骑兵与骑士长](02-cavalry-and-captain.mp4) |
| 弓箭手 | 132／158／222 | [双弓](03-bow-and-piercing.mp4) |
| 神射手 | 111／133／194，贯穿在第 574 步命中四个合法敌军 | [双弓](03-bow-and-piercing.mp4) |
| 重弩手 | 137／173／287，画面第 162 步弩箭离槽 | [工作坊](04-machines.mp4) |
| 投石车 | 272／349／497，第 323 步石弹离杯，第 349 步城堡扣除 36 | [工作坊](04-machines.mp4) · [机件与飞行关键帧](workshop-launch.webp) |

上述时间为蓝方记录。红蓝的完整事件、实际生命或城堡扣减以及逐场复核范围见 [实战事件数据](combat-events.json)。骑士长另有可见的友军承伤记录。盾骑士与皇家骑士长在调整命中特效朝向后，用同一脚点和步号补录普通命中及技能窗口。其余镜头沿用同一动作资产及之前已拍的画格。重弩在罩布修正后重新录制。

## 复跑

在两份已导入的工程中，使用带实际图形输出的 Godot 4.7.2。对基线和候选都使用本页 [capture.gd](capture.gd) 的绝对路径。第二个参数选择 `film-blue` 或 `film-red`。最后一个参数可指定一个或多个以逗号分隔的兵种 ID。保留全部场次时省略 `knight`。

```sh
godot --path "$project" --resolution 1920x1080 --audio-driver Dummy \
  --script "$candidate/docs/reviews/knight-animation-polish-v2/capture.gd" \
  -- "$output" film-blue knight

python3 docs/reviews/knight-animation-polish-v2/package.py "$deliverables" \
  --baseline "$baseline_capture" --candidate "$candidate_capture"
```

两份采集输出根下各含 `blue`、`red`，对应录像脚本的实际输出目录。编码前会拒绝模型状态、战斗事件或真实命中步骤有差异的场次。本轮运行画面、独立美术复核与 Windows 目标硬件的现场验收有不同覆盖范围。
