---
name: studio-team-qa
description: "为指定界面、采集系统或英雄演出组织 QA。选择功能断言、真实窗口、画面走查，明确通过、失败及未测范围。"
---

# QA 小组

`qa-lead` 按本次目标选择验收范围与风险，`qa-tester` 运行并提供原始证据。使用[工作室说明](../../studio/README.md)区分独立调度和单执行者顺序复核。

1. 记录版本、场景、分辨率、测试设备、预置数据、预期与失败条件。按功能、可见表现、交互、性能分类，明确每一类适合哪些证据。已有录像需注明来源提交与场景。
2. 先从常规入口启动，留下真机或引擎窗口的截图、录像时间点、复现步骤。按需要核对两侧独立、暂停、重开、时代切换及异常路径。临时夹具若直接设置状态，标明它跳过的步骤。
3. 只运行相关专项。示例：在项目根运行 `godot --headless --path . --script res://tests/collection_art_smoke.gd` 检查采集资源和状态，`tests/hero_arrival_smoke.gd` 检查英雄登场逻辑。核对输出、引擎错误及退出码。无窗口脚本能支持的范围限于其实际断言。
4. 汇总复现步骤、期望/观察、严重度、证据、通过/失败/未测数和剩余风险。独立美术审查在真实运行证据上给出意见，最终美术验收由项目方试玩确认。

[固定版本的上游工作流](https://github.com/WebWork-rrs/Codex-Game-Studios/blob/8d1a915d1d230bfb687f38cabfa48374e369a51b/.agents/skills/studio-team-qa/SKILL.md)
