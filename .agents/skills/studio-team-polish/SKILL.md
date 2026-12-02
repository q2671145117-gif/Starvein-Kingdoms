---
name: studio-team-polish
description: "小范围提升或审查游戏手感与美术表现时使用。协调镜头、动作、特效与帧时评估，把建议落实到可复现画面。"
---

# 表现与手感小组

`producer` 指明要观察的一个场景和反馈事件。`technical-artist` 与 `performance-analyst` 分别看动作和成本；涉及风格时交给独立 `art-director`。按[工作室说明](../../studio/README.md)记录实际分工。

1. 从当前提交录制正常速度和逐帧样本，注明事件开始、预备、命中、恢复或余辉。采集者同时观察脚底与接触面，英雄同时观察本人剪影与周围普通单位。
2. 区分静态整图移动、局部网格、独立部件和原画逐帧；观察关节传递、脚滑、武器刚性、翼根及循环接缝。对环境检查移动边界和速度差，对特效检查叠层、遮挡和停止时机。将画面现象与代码实现作为两类证据。
3. 使用 [studio-perf-profile](../studio-perf-profile/SKILL.md) 核对采样条件和代价。按影响、证据强度及调整风险排列改进方案；每项附最小验证镜头与应保留的原有表现。
4. 审查任务就此汇总。如另获授权实施，则只改获准范围，在相同镜头重测，交 `qa-tester` 核对功能与时序，再作独立美术审查。当前未涉及音频时沿用既有配乐。

[固定版本的上游工作流](https://github.com/WebWork-rrs/Codex-Game-Studios/blob/8d1a915d1d230bfb687f38cabfa48374e369a51b/.agents/skills/studio-team-polish/SKILL.md)
