---
name: studio-asset-audit
description: "检查现有美术文件与实际运行引用时使用。验证图集、命名、尺寸、透明边缘、漏引、运行画质和包体边界。"
---

# 资源清查

`technical-artist` 与 `godot-specialist` 依据目标资源的规格开展检查。先找出一组运行资源及实际引用它的场景、脚本或 `.tres`；按需使用 [studio-asset-spec](../studio-asset-spec/SKILL.md)。

1. 记录范围和计数，分别列出原稿、Godot 运行图、历史验收证据。在实际文件上读取格式、像素尺寸、字节数、alpha 与图集格数；纹理内存和磁盘体积分开。
2. 检查纹理过滤、导入缩放、路径大小写、透明边缘、跨格截断、脚底和英雄武器。用有色底和正式战场放大观察，再回到原生显示尺寸判断影响。
3. 沿 `.tscn`、`.tres`、`preload` 及动态拼接路径验证引用。静态搜索零命中的文件列为“疑似未用”，在运行实例或导出清单里复核。原始美术、归档证据与运行资源采用各自标准。
4. 用 `qa-tester` 的真实场景画面核对最终显示。记录扫描数、确认缺失/违规数、疑似项、抽样范围及未检查项；有有效测量和依据才判符合。清查结果保留资源，以便独立决定修复。

[固定版本的上游工作流](https://github.com/WebWork-rrs/Codex-Game-Studios/blob/8d1a915d1d230bfb687f38cabfa48374e369a51b/.agents/skills/studio-asset-audit/SKILL.md)
