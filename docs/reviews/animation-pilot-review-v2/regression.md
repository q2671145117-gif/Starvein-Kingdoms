# 专项回归

使用 Godot 4.7.2 在候选工程的独立用户数据目录运行下列无窗口测试。每个脚本均正常退出并输出通过条数。断言数量按本次执行去重，同一测试的图形窗口复测另列。

| 范围 | 测试脚本（位于 tests） | 通过 | 失败 |
| --- | --- | ---: | ---: |
| 主菜单 | [title_landscape_smoke.gd](../../../tests/title_landscape_smoke.gd) | 38 | 0 |
|  | [formal_menu_navigation_smoke.gd](../../../tests/formal_menu_navigation_smoke.gd) | 17 | 0 |
| 剑士步态、状态与持剑 | [swordsman_painted_motion_smoke.gd](../../../tests/swordsman_painted_motion_smoke.gd) | 44 | 0 |
|  | [pilot_presentation_smoke.gd](../../../tests/pilot_presentation_smoke.gd) | 111 | 0 |
| 魔法师原画与奥术图集 | [mage_art_smoke.gd](../../../tests/mage_art_smoke.gd) | 44 | 0 |
|  | [lunar_flow_art_smoke.gd](../../../tests/lunar_flow_art_smoke.gd) | 19 | 0 |
|  | [magic_painted_timing_smoke.gd](../../../tests/magic_painted_timing_smoke.gd) | 208 | 0 |
| 翼龙与攻击公共表现 | [wyvern_flight_pilot_smoke.gd](../../../tests/wyvern_flight_pilot_smoke.gd) | 19 | 0 |
|  | [wyvern_wind_breath_smoke.gd](../../../tests/wyvern_wind_breath_smoke.gd) | 86 | 0 |
|  | [legendary_sky_motion_smoke.gd](../../../tests/legendary_sky_motion_smoke.gd) | 66 | 0 |
|  | [legendary_painted_timing_smoke.gd](../../../tests/legendary_painted_timing_smoke.gd) | 292 | 0 |
|  | [pilot_strike_ink_smoke.gd](../../../tests/pilot_strike_ink_smoke.gd) | 44 | 0 |
| 实际攻击、名册与时序 | [attack_timing_smoke.gd](../../../tests/attack_timing_smoke.gd) | 136 | 0 |
|  | [roster_timing_smoke.gd](../../../tests/roster_timing_smoke.gd) | 818 | 0 |
| 题板、采集与触点 | [collection_prompt_layout_smoke.gd](../../../tests/collection_prompt_layout_smoke.gd) | 96 | 0 |
|  | [resource_collection_smoke.gd](../../../tests/resource_collection_smoke.gd) | 127 | 0 |
|  | [resource_collection_ui_smoke.gd](../../../tests/resource_collection_ui_smoke.gd) | 80 | 0 |
|  | [preschool_touch_smoke.gd](../../../tests/preschool_touch_smoke.gd) | 152 | 0 |
|  | [pictorial_quiz_ui_smoke.gd](../../../tests/pictorial_quiz_ui_smoke.gd) | 516 | 0 |
| **合计** | **19 个脚本** | **2913** | **0** |

1920×1080 的 X11 复测中，采集布局专项连同真实截图导出共通过 102 项。单、双人题板状态、实际像素位置与输入手段见[采集提示布局](collection-layout.md)。

逐 tick 新旧对照记录了剑士每方 312 帧、魔法师每方 234 帧、翼龙每方 373 帧。核对的是实际攻击起止、命中、伤害以及角色位置、朝向、生命和移动状态。三场对局的蓝红录像均通过同一比较。

运行素材引用检查遍历 929 个工程文件，发现 0 个错误、0 个警告。五张新增运行纹理均通过本地 Alpha 检查，两张剑士步态图集为 1792×896，奥术为 2720×640，风效为 3072×252，龙颚为 416×48。魔法师原有 20 项资源和配置逐项通过 SHA-256 核对。

复跑单项时可在工程根目录执行下列命令，以实际脚本名替换最后的文件名。

```sh
godot --headless --path . --script res://tests/lunar_flow_art_smoke.gd
sha256sum -c docs/reviews/animation-pilot-review-v2/mage-approved.sha256
```
