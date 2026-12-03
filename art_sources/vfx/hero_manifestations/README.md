# 英雄动作与特效原稿

本目录保存三张独立绘制的透明特效母版。角色技能姿态母版分别保存在各英雄自己的 `art_sources` 目录。特效和角色姿态使用本次 Codex 内置生图能力制作。六套具名角色姿态以项目内对应兵种的正式 Q 版原画作为图像参考，保留人像与召唤栏立绘的现有分工。

- `royal_and_arcane_master.png` 包含皇家旗章、暴风羽箭、奥术天体仪、玉兰枝与灵蝶。
- `mythic_master.png` 包含西方龙神虚影、御剑巡阵、星穹护盾及龙焰命中。
- `ordinary_contacts_master.png` 分别绘制神射手羽光、大魔导师彗核、精灵女王棘种及永恒星神引力星核的接触、破裂与余迹。每行四张独立画稿。
- 既有皇家裁决、贯星神箭、剑仙飞剑实物和永恒星神六轨登场继续使用项目中对应的专属美术。

## 本地复现

在工程根目录使用 Python、Pillow、NumPy、SciPy。四个脚本只处理本地 PNG。两个武器阵营从已定稿红蓝原画提取衣料、盾面、弓身的阵营色映射。

```sh
python -B art_sources/vfx/hero_manifestations/register.py
python -B art_sources/vfx/hero_manifestations/register_casts.py
python -B art_sources/vfx/hero_manifestations/register_knight_casts.py
python -B art_sources/vfx/hero_manifestations/register_legend_casts.py
godot --headless --import
```

角色整身关键姿势使用共同的脚底、衣摆或悬浮基准。皇家骑士长四张图上的钢刃使用同一张原稿的固定刃体修正长度，剑尖与剑格逐帧登记。神射手的神箭从满弓图中实际箭尖发出。龙神四张全身图分别登记张嘴位置，剑仙施术手势由战斗中真实的出剑轮次驱动。精灵女王与永恒星神的两套资源分别用于治疗及护盾。大魔导师的专业姿态在同批魔法时代角色画稿中。

四幅画按顺序在独立透明格中展开。登场用局部 UV 流动过渡到各英雄的持续图样。事件源提供施术者、受击者、获得实际治疗或护盾者。伤害、治疗、护盾强度与技能时钟由原有结算产生。

项目测试可单独运行 `tests/hero_arrival_smoke.gd` 和 `tests/hero_recipient_art_smoke.gd`。Forge 的 `sheet_qc.py spill` 可复查角色边界。图层边缘保留了 alpha 极低的柔和抗锯齿、发丝和星辉。
