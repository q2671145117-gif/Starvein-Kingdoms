# 星庭特效母版

该目录保留为本项目使用 ImageGen 生成的原创透明母图 `celestial_prints.png`（1536 × 1024，RGBA）。生成时以已经定稿的永恒星神、天穹裁决者为线条、镶金、紫蓝色阶与高光的参照。母图只含四件特效。两位角色的脸、器械、手、天体和金环仍来自游戏内各自的正式原画。

| 母版区域 | 运行纹理 | 画面用途 |
| --- | --- | --- |
| 左上 | `galaxy.png` | 带白金星尘的靛蓝银河，掌心汇聚、流动轨迹及星神退场 |
| 右上 | `corona.png` | 留出角色可读空间的月冕，用于真实星盾和短暂的发射光晕 |
| 左下 | `lance.png` | 有白色轴心和金色环流的水平棱光，用于普通短矢与有效攻城的贯通光束 |
| 右下 | `prism_impact.png` | 有方向的紫晶碎屑与镶金星火，短暂标出结算位置 |

取框使用手绘内容的实际边界，以保留左上银河的长尾和左下光束的右端。运行贴图使用透明 PNG 及 mipmap。运行时直接加载导出的图像。

复绘提示词：

> Make four separate transparent fantasy spell stamps matched to the approved chibi astral heroine and floating crystal siege engine. Ivory filigree, amethyst facets, indigo and lavender nebula clouds, pale gold brush accents. A curled river of indigo stardust; an open scalloped lunar crown with an empty middle; a horizontal pale crystal beam with a long right-facing point and fine braided golden glints; one short prismatic impact with escaped gem fragments. Give each silhouette tapered ends, room around its full shape, and sharp illustrated highlights that can read over grass. No character, scenery, labels or frame.

重建源图分层与输出贴图：

```sh
python tools/art/separate_astral_court.py
```

工具依赖 Pillow、NumPy 与 SciPy。请保留原始角色图与此母版；更换原画构图后，需重新标定取框、UV 与锚点。
