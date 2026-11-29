# 传奇时代实战审片

每条战斗录像使用 Godot 4.7.2 的真实双人战斗场景。固定初始部署和种子后，军队自行行进、选敌、施法、承伤及退场。每秒 60 个物理步，每两步采集一次原生窗口画面，以 30 FPS 播放。关键事件发生在偶数步时另行截取准确窗口帧。表中步号与事件 TSV 一一对应。


[28 种兵种动画表](roster-coverage.md) · [原画、动作、左右对照与补图提示词](art-review.md) · [60 Hz 行为对照](verification.md) · [逐脚本测试成绩](headless-results.tsv) · [满人口帧时](performance.md) · [逐文件修改清单](files.tsv)

| 单位 | 本场能实际观察到的行为 | 录像 | 六帧对照 | 实际事件 |
|---|---|---|---|---|
| 圣谕骑士 | 对岩怪近战。第 482 步在真实威胁下开启 16 点、3 秒的自护盾。 | [播放](templar.mp4) | [关键帧](templar-frames.webp) | [记录](templar-events.tsv) |
| 永冻泰坦 | 第 191 步击中岩怪，造成 10 点伤害。冰霜持续 2 秒，移动倍率为 0.75，普通攻击间隔倍率为 1.10。 | [播放](frost_giant.mp4) | [关键帧](frost_giant-frames.webp) | [记录](frost_giant-events.tsv) |
| 苍穹翼龙 | 展翼逼近后排弓手，第 86 步达到冲锋距离，第 187 步对弓手造成 18 点伤害。 | [播放](wyvern.mp4) | [关键帧](wyvern-frames.webp) | [记录](wyvern-events.tsv) |
| 神谕天卫 | 保持地面战斗判定，在地面岩怪同时存在时对空中狮鹫出手，第 77 步凭对空加成命中 15 点。 | [播放](sky_warrior.mp4) | [关键帧](sky_warrior-frames.webp) | [记录](sky_warrior-events.tsv) |
| 雷霆泰坦 | 第 140 步普攻 13 点，雷电连续跳至另外两个不同目标，依次造成 9 和 6 点。 | [播放](thunder_giant.mp4) | [关键帧](thunder_giant-frames.webp) | [记录](thunder_giant-events.tsv) |
| 曜日神凰 | 第 371 步受到致命攻击并重生至 18 HP，第 531 步以剩余 3 HP 再次命中，第 559 步最终退场。 | [播放](phoenix.mp4) | [关键帧](phoenix-frames.webp) | [记录](phoenix-events.tsv) |
| 天穹裁决者 | 临门悬停，第 213、423 步各削去 28 耐久，第 633 步叠加合法的攻城蓄能，城堡由 244 降至 200。 | [播放](star_cannon.mp4) | [关键帧](star_cannon-frames.webp) | [记录](star_cannon-events.tsv) |
| 太古龙神 | 向岩怪接近，释放真实龙息，随后完成普通攻击。另有三个敌人全部处于扇形内的专项实录。 | [播放](dragon_king.mp4) | [关键帧](dragon_king-frames.webp) | [记录](dragon_king-events.tsv) |
| 永恒星神 | 第 38 步为三位受奥术风暴影响的盾骑士各恢复 26 点，并给一人 20 点、4 秒的护盾。第 90 步普通攻击另行命中。 | [播放](star_queen.mp4) | [关键帧](star_queen-frames.webp) | [记录](star_queen-events.tsv) |

## 英雄、重生和混合军团

- 太古龙神的独立扇形专场中，第 37 步一次真实龙息使三名岩怪各损失 26 HP，第 79 步另有一次 21 点普通攻击。[三目标龙息](dragon_breath.mp4) · [关键帧](dragon_breath-frames.webp) · [结算与扇形方向](dragon_breath-events.tsv)
- 从星神原生战斗片中截出连续施法段，重点观察星辰祝福、治疗对象和获盾者。[星神祝福专场](star-blessing.mp4)
- 从神凰原生战斗片中截出致命命中前至最终退场的连续段，包含涅槃和新生命周期的下一次真实攻击。[涅槃与再攻击](phoenix-rebirth.mp4)
- 双方各九人，包含本批全部角色和双方英雄。完整视口同时呈现两侧城堡、数学题板和召唤栏。[1920×1080 混合军团录像](mixed.mp4) · [完整截图](mixed-full.webp) · [战场过程](mixed-frames.webp) · [双方技能与生命](mixed-events.tsv)
- 九个红方单位分别面对蓝方重弩齐射，各自按最终移除的物理步对齐，查看正常人口释放之后的退场表现。[九场红方受击与退场合辑](red-departures.mp4) · [同一退场阶段截帧](red-departures.webp) · [模型事件](red-departures.tsv)

## 双分辨率满人口

相同阵容分别在 1920×1080 与 1280×720 原生窗口测量。每方各 60 人，包含三名传奇英雄及七种普通传奇单位。两侧剑仙在测量开始时同时开阵，双侧答题触点分别按下、逆序松开。[帧耗时、draw calls 与触点核验](performance.md) · [1080p 密阵实拍](crowd-1080.webp) · [720p 密阵实拍](crowd-720.webp)

## 复现

在项目根目录运行 `godot --headless --editor --path . --import`。使用以下命令采集高清游戏窗口并打包。可用 `SV_REVIEW_UNIT=phoenix` 筛选一场，`SV_REVIEW_MODE=trace` 在 headless 下只导出模型事件与关键帧步号。截图、近景及帧板都来自窗口像素。部署与剪辑步骤可分别查看 [采集入口](capture.gd) 与 [打包工具](package.py)。

```sh
export SV_REVIEW_OUT=/tmp/legend-film SV_REVIEW_MODE=capture
godot --path . --resolution 1920x1080 --audio-driver Dummy --script docs/reviews/phase-6e-3/capture.gd
python docs/reviews/phase-6e-3/package.py /tmp/legend-film /tmp/legend-audit
export SV_REVIEW_OUT=/tmp/legend-exits SV_REVIEW_MODE=exit-trace
godot --headless --path . --script docs/reviews/phase-6e-3/capture.gd
export SV_REVIEW_MODE=exit-capture
godot --path . --resolution 1920x1080 --audio-driver Dummy --script docs/reviews/phase-6e-3/capture.gd
python docs/reviews/phase-6e-3/package.py /tmp/legend-exits /tmp/legend-audit red-departures
```

以 `SV_REVIEW_MODE=stress` 运行 [压力入口](stress.gd)。游戏画面展示使用 [独立满人口截图入口](crowd.gd)，图像回读不参与帧时采样。教室内真实 Windows GPU 的帧时、实体大屏双人触点延迟与密阵视觉辨认度仍需上机验证。

## 同一输入的版本对照

同一采集脚本在独立导出的 6E-2 基线 `a771a11` 与传奇候选分别运行。十一个部署中，269 行技能、伤害和治疗等事件，以及 136 个关键帧的步号和屏幕脚点坐标逐字节相同。九场红方阵亡合计 47 行事件一致。每个独立视频均用 FFprobe 解码逐帧计数。[14 条影片的尺寸、实解帧数与模型记录签名](capture-verification.tsv)
