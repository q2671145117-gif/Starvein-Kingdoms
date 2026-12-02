# 三个样板的攻击表现

| 样板 | 动作与战斗事件 | 特效 |
|---|---|---|
| 剑士 | 普通攻击结算当帧，从真实受击点沿来向展开 | 银钢斩痕、中心白金火星、约 29 毫秒后飞散的小火花。密集交战时最先省去火花 |
| 魔法师 | 前摇最初约 4% 后开始杖尖蓄能。最后 37% 从当帧杖尖飞到目标，攻击结算帧出现命中 | 紫月旋纹收束成带尾迹的晶光弹。命中在受击点开花，真实范围伤害另在地表展开透视涟漪 |
| 苍穹翼龙 | 普通爪击使用小风刃。只有真实冲锋加伤触发时，才展开额外的风涡 | 下游风涡在爪击之后展开。独立复核发现第一版挡住龙眼和喙，已缩窄、移到受击点外侧，并在相同攻击第 268、270、272 个模拟 tick 复看头颈轮廓 |

原画与 Shader 烘焙源在 `art_sources/pilot_strikes/`。九幅原创画面各输出八个阶段，组成一张 1152 × 1296 透明图集。三位角色分别从现有的 `swordsman_motion.gd`、`mage_motion.gd`、`sky_wyvern.gd` 调用 `scripts/visuals/pilots/painted_strikes.gd`。游戏中的特效复用单张纹理和现有事件、质量分档及视觉时钟，不增加每次命中的材质、粒子节点或独立计时器。

## 实测

`pilot_strike_ink_smoke` 的 44 项检查通过，覆盖图集软透明、渐隐差异、两方真实伤害事件、实际受击锚点、溅射、充能和普通攻击的分流、暂停与清理。`attack_timing_smoke` 的 136 项检查通过。

| 24 组特效独立显示，1920 × 1080 | 原版平均 / P95 | 候选平均 / P95 | 平均绘制调用，原版 → 候选 |
|---|---|---|---|
| 中等，战场在此密度的最高自动档位 | 14.22 / 28.25 ms | 14.05 / 23.97 ms | 49.67 → 1.00 |
| 强制最高，测试额外墨迹叠层 | 16.38 / 33.86 ms | 15.54 / 33.90 ms | 49.67 → 1.00 |

Godot 4.7.2、Linux X11 OpenGL Compatibility、Mesa llvmpipe 双线程、关闭垂直同步、1920 × 1080。24 组效果交错左右朝向，每类各 8 组，法师包含杖尖、受击及地表的组合。两种品质分别按原版、候选、候选、原版的顺序采样。每块预热 12 帧，记录后续 72 帧，每种品质为新旧版本各收集 144 帧。纹理批处理降低了独立测试的绘制调用。共享软件渲染设备的帧间隔波动较大，Windows 触控一体机的整场表现仍需实测。原始数据见同目录 `fx-measurements.json`。

## 复现

在带图形显示的开发机，进入仓库根目录，执行以下命令。旧版脚本仅读取基线提交，用作相同位置和进度的绘制对照。

```sh
godot --headless --path . --script res://tests/pilot_strike_ink_smoke.gd
godot --headless --path . --script res://tests/attack_timing_smoke.gd
baseline=80f9321518b84198ccc04de6dc34d97b2a9d2e69
reference_dir="$(mktemp -d)"
git show "$baseline:scripts/visuals/pilots/swordsman_motion.gd" > "$reference_dir/sword.gd"
git show "$baseline:scripts/visuals/pilots/mage_motion.gd" > "$reference_dir/mage.gd"
git show "$baseline:scripts/visuals/legendary_age/sky_wyvern.gd" > "$reference_dir/wyvern.gd"
benchmark=res://docs/reviews/animation-collection-polish-v1/fx-benchmark.gd
LP_NUM_THREADS=2 LIBGL_ALWAYS_SOFTWARE=1 taskset -c 2-4 godot --path . --display-driver x11 --rendering-method gl_compatibility --disable-vsync --audio-driver Dummy --script "$benchmark" -- "$reference_dir" --dense
LP_NUM_THREADS=2 LIBGL_ALWAYS_SOFTWARE=1 taskset -c 2-4 godot --path . --display-driver x11 --rendering-method gl_compatibility --disable-vsync --audio-driver Dummy --script "$benchmark" -- "$reference_dir"
```
