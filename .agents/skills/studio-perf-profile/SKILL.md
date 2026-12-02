---
name: studio-perf-profile
description: "对特定 Godot 场景做性能画像。复用现有测量与真实图形采样，区分瓶颈假设、预算比较及目标硬件的未知项。"
---

# 性能画像

`performance-analyst` 与 `godot-specialist` 选择场景、帧时窗口和一次可比较的负载。参考[主菜单数据](../../../docs/reviews/environment-collection/menu-performance.json)和[战场数据](../../../docs/reviews/environment-collection/battle-performance.json)的测量字段。

1. 记录实际引擎版本、渲染器、硬件/软件渲染、线程、分辨率、单位数、输入、垂直同步和帧限。仅在项目确有相应指标时判预算达成，区分软件渲染采样与 Windows 触控一体机实测。
2. 使用相同设置和负载，预热后收集完整帧间隔。测量前后版本时交错采样，收集平均、P95、绘制调用和可获取的内存，注明样本量；性能计时与录像编码分开。保存输入与数据源。
3. 将结果关联可能的透明叠层、纹理、Shader 采样、每帧分配或临时节点。仅有代码痕迹时标为假设，在获准的独立实验中每次只改变一个因素。历史数据以原提交和原条件引用。
4. 返回测量表、限制、可优先验证的热点及复测标准。无法用硬件验证或找不到预算时，保留待测项；技术数据与人工画面判断分别给结论。

[固定版本的上游工作流](https://github.com/WebWork-rrs/Codex-Game-Studios/blob/8d1a915d1d230bfb687f38cabfa48374e369a51b/.agents/skills/studio-perf-profile/SKILL.md)
