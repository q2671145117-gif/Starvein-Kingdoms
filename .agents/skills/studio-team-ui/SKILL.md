---
name: studio-team-ui
description: "需要共同审查或开发一个游戏界面时使用。协调 UI、Godot、美术与实机 QA，保持双人触控和游戏状态边界。"
---

# UI 小组

由 `ui-programmer` 主持。先看[工作室说明](../../studio/README.md)，按当前会话实际能力分派职责。若只能顺序执行，明确记录由同一执行者切换角色。

1. 定义一个玩家操作、成功结果及现有行为约束。列出画布、双方触区、状态来源、状态切换和屏幕位置；将任务限定为审查或经授权的实现。
2. `ui-programmer` 运行 [studio-ux-review](../studio-ux-review/SKILL.md) 检查输入与反馈；`art-director` 独立检查比例、边框、透明层、图标和排版。需要接入判断时由 `godot-specialist` 核对 Control 层级、裁切和信号。
3. 实现类任务依已批准的设计复用 Theme、纹理与场景组件。UI 从模拟层读数，输入送回既有入口；审查类任务只列最小修改位置。独立执行者用同一输入、同一状态截图，找出与预想不符的地方。
4. 交付实际参与角色、场景/截图、触区与三组相关状态、排序后的问题和复验动作。优先处理会点错对象或读错资源的问题，视觉争议归入独立美术审查和人工试玩。

[固定版本的上游工作流](https://github.com/WebWork-rrs/Codex-Game-Studios/blob/8d1a915d1d230bfb687f38cabfa48374e369a51b/.agents/skills/studio-team-ui/SKILL.md)
