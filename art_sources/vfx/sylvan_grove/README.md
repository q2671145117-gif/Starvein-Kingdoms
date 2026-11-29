# 精灵花叶特效母版

`master.png` 是阶段 6E-2 为本项目使用 ImageGen 创作的透明四色块图集。生成时以本项目已定稿的精灵祭司和精灵女王外观作风格参照，仅生成独立粒子和能量纹理。人物、花杖、手和掌上叶种仍直接取自正式角色原画。

| 母图位置 | 运行时纹理 | 用途 |
| --- | --- | --- |
| 左上 | `restorative_anemone.png` | 奶油白花瓣、金色花蕊与绿叶，实际恢复生命时在受益者身上开放 |
| 右上 | `leafward.png` | 淡金枝脉与叶片，庇护施放与有效减伤的体侧标记 |
| 左下 | `seed_comet.png` | 朝右的绿金种核、叶纹与细丝，精灵女王的普通魔法攻击 |
| 右下 | `germination.png` | 一簇散开的细枝与金色落叶，法力汇聚与命中散开 |

向后续美术师提供的复现提示词：

> Four individually painted transparent sprite illustrations on one transparent 2×2 sheet, each fully inside its own quadrant. Match soft cel-painted chibi fantasy mobile art. Top left: a small cream anemone with warm gold stamens, paired emerald leaves and one curling gold filament. Top right: an asymmetric upward bough of pale green and warm silver-gold, with separated veined leaves. Bottom left: a right-facing compact green seed comet, bright tip on the right, thin elegant golden curling filaments and emerald leaves streaming to the left. Bottom right: a short botanical burst of emerald petals and branching champagne-gold light. Each motif must read at a small size, with shaped highlights and quiet dark accents. Transparent outside the individual motifs, no characters, weapons, text, panels, glyphs or backdrop.

从仓库根目录运行 `python3 tools/art/split_sylvan_grove.py` 可重新分离两位精灵的原画部件、按透明边界从母图提取运行时纹理。导入贴图后在 Godot 中开启 mipmaps。最终候选中包含生成后的贴图，运行时没有对 Python 或生成工具的依赖。
