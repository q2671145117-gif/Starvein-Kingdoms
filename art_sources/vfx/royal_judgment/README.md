# 王者裁决特效制作记录

本轮可读取的附件提供角色、UI 立绘、矿工和城堡原稿。王者裁决正式特效原稿未找到。当前白金能量美术使用本会话内置 Codex 图像工具生成，未调用外部服务。生成时用皇家骑士长正式角色、百合勋章及既有刀光截面作配色和材质参考。绘制要求是透明的 2×2 原画，分为向前展开的金白月牙、贴地扩张的金砂气浪、窄而锐利的纵向爆发和带百合纹章的低位镂空徽记。所有拍摄与技能监听沿用游戏现有相机与时钟。

`painted_source.png` 是实际生成的 1254×1254 RGBA 图。它与既有普通攻击刀光分开。四个色板简化为三层动态曝光及独立常驻纹章。刀身流光取自冲击原稿中向上的细长光簇。原始 Forge 0.6.0 检查测得跨格实色和跨格可见组件均为 0。原始检查 `safe_frame` 为 2，阈值 0，右上与右下两格触及 7% 边带。`faint_specks` 为 `floor_px=525315, detached_components=458`，阈值 0。拆分时清理低透明尘点并逐层留出边距。源 PNG 原件保留供复核。

## 复现

使用 Python 3 与 Pillow 切分并配准，再在 Godot 4.7.2 Compatibility 图形环境烘焙。资源路径以 Godot 工程根目录为准。

```sh
python3 art_sources/vfx/royal_judgment/prepare.py /tmp/royal-judgment-plates
cp /tmp/royal-judgment-plates/standard.png /tmp/royal-judgment-plates/blade_glint.png assets/art/vfx/royal_judgment/
godot --path . --script res://art_sources/vfx/royal_judgment/bake.gd -- /tmp/royal-judgment-plates
```

Shader 分别沿刃面、地面波前与靶点爆发方向改写 UV、揭露亮面和溶解。三个纹理条带每条包含十个有相同画格坐标的曝光。运行时从同一张 1600×480 图集中采样，残影有独立时间偏移并依据画面密度减少层数。放置和旋转以双方真实朝向、脚底、手中剑尖与命中目标的身体锚点为准。常驻纹章画于骑士长脚下，受减伤光环的友军仍使用原先百合标记。

## 时序

技能结算的同一战斗步呈现剑锋和命中核心。原技能没有前摇，刀身汇光、剑气与地波在技能确认后并行展开，短暂挥剑姿态在 0.28 秒完成。每个已经被选中的合法目标各有一层接触爆发。伤害飘字始终由原生命扣减事件发出。气浪和余辉最多持续 0.69 秒。
