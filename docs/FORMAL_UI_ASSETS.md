# 正式 UI 美术接入清单

资源包内的 103 张 PNG 和 35 个预设全部位于项目根目录的 `starvein-ui/`。以下清单以当前候选工程的资源依赖为依据，统计包括鼠标按下、键盘焦点、禁用、胜利等条件状态。

从 `project.godot` 的启动场景、自动加载脚本及其场景跳转、脚本和 Theme 依赖递归追踪源码中的资源路径。PNG 可由场景或脚本直接使用，也可由已绑定的九宫格预设间接使用。若两者同时成立，该图在统计表的“直接”列计一次。只随素材库分发的预设不计入已接入量。

| 分组 | 总数 | 直接 | 仅经预设 | 预留 |
|---|---:|---:|---:|---:|
| 主菜单 | 14 | 4 | 0 | 10 |
| 通用按钮 | 36 | 4 | 19 | 13 |
| 通用组件 | 13 | 8 | 3 | 2 |
| 战斗 HUD | 25 | 25 | 0 | 0 |
| 徽章与结算 | 15 | 12 | 1 | 2 |
| Godot 九宫格预设 | 35 | 26 | 0 | 9 |

## 主菜单

目录 `res://starvein-ui/stage1_menu/`。

| 文件 | 源尺寸 / 边距 | 接入 | 工程使用位置或预留用途 |
|---|---|---|---|
| `background.png` | 1920×1080 | 直接 | `scenes/ui/main_menu.tscn`、`scenes/ui/mode_select.tscn`、`scenes/ui/teacher_settings.tscn` |
| `card_codex.png` | 496×880 | 预留 | 本版没有可交互图鉴入口 |
| `card_codex_selected_glow.png` | 496×880 | 预留 | 本版没有可交互图鉴入口 |
| `card_codex_selected_rim.png` | 496×880 | 预留 | 本版没有可交互图鉴入口 |
| `card_start.png` | 656×1024 | 预留 | 开始游戏使用横向主入口 |
| `card_start_selected_glow.png` | 656×1024 | 预留 | 开始游戏使用横向主入口 |
| `card_start_selected_rim.png` | 656×1024 | 预留 | 开始游戏使用横向主入口 |
| `card_teacher.png` | 496×880 | 预留 | 教师设置使用较轻的独立入口 |
| `card_teacher_selected_glow.png` | 496×880 | 预留 | 教师设置使用较轻的独立入口 |
| `card_teacher_selected_rim.png` | 496×880 | 预留 | 教师设置使用较轻的独立入口 |
| `emblem_codex.png` | 680×680 | 预留 | 本版没有可交互图鉴入口 |
| `emblem_start.png` | 680×680 | 直接 | `scenes/ui/main_menu.tscn` |
| `emblem_teacher.png` | 680×680 | 直接 | `scenes/ui/main_menu.tscn`、`scenes/ui/mode_select.tscn`、`scenes/ui/teacher_settings.tscn` |
| `logo.png` | 2196×748 | 直接 | `scenes/ui/main_menu.tscn` |

## 通用按钮

目录 `res://starvein-ui/stage2_buttons/`。

| 文件 | 源尺寸 / 边距 | 接入 | 工程使用位置或预留用途 |
|---|---|---|---|
| `button_back_disabled.png` | 336×112 | 经预设 | 经 `godot_styles/stage2_buttons/button_back_disabled.tres` |
| `button_back_normal.png` | 336×112 | 经预设 | 经 `godot_styles/stage2_buttons/button_back_normal.tres` |
| `button_back_pressed.png` | 336×112 | 经预设 | 经 `godot_styles/stage2_buttons/button_back_pressed.tres` |
| `button_back_selected.png` | 336×112 | 经预设 | 经 `godot_styles/stage2_buttons/button_back_selected.tres` |
| `button_cancel_disabled.png` | 336×112 | 经预设 | 经 `godot_styles/stage2_buttons/button_cancel_disabled.tres` |
| `button_cancel_normal.png` | 336×112 | 经预设 | 经 `godot_styles/stage2_buttons/button_cancel_normal.tres` |
| `button_cancel_pressed.png` | 336×112 | 经预设 | 经 `godot_styles/stage2_buttons/button_cancel_pressed.tres` |
| `button_cancel_selected.png` | 336×112 | 经预设 | 经 `godot_styles/stage2_buttons/button_cancel_selected.tres` |
| `button_close_disabled.png` | 144×144 | 预留 | 当前关闭操作使用独立关闭图标或普通按钮 |
| `button_close_normal.png` | 144×144 | 预留 | 当前关闭操作使用独立关闭图标或普通按钮 |
| `button_close_pressed.png` | 144×144 | 预留 | 当前关闭操作使用独立关闭图标或普通按钮 |
| `button_close_selected.png` | 144×144 | 预留 | 当前关闭操作使用独立关闭图标或普通按钮 |
| `button_confirm_disabled.png` | 336×112 | 经预设 | 经 `godot_styles/stage2_buttons/button_confirm_disabled.tres` |
| `button_confirm_normal.png` | 336×112 | 经预设 | 经 `godot_styles/stage2_buttons/button_confirm_normal.tres` |
| `button_confirm_pressed.png` | 336×112 | 经预设 | 经 `godot_styles/stage2_buttons/button_confirm_pressed.tres` |
| `button_confirm_selected.png` | 336×112 | 经预设 | 经 `godot_styles/stage2_buttons/button_confirm_selected.tres` |
| `button_large_disabled.png` | 640×144 | 经预设 | 经 `godot_styles/stage2_buttons/button_large_disabled.tres` |
| `button_large_normal.png` | 640×144 | 经预设 | 经 `godot_styles/stage2_buttons/button_large_normal.tres` |
| `button_large_pressed.png` | 640×144 | 经预设 | 经 `godot_styles/stage2_buttons/button_large_pressed.tres` |
| `button_large_selected.png` | 640×144 | 经预设 | 经 `godot_styles/stage2_buttons/button_large_selected.tres` |
| `button_regular_disabled.png` | 448×120 | 经预设 | 经 `godot_styles/stage2_buttons/button_regular_disabled.tres` |
| `button_regular_normal.png` | 448×120 | 直接 | `scenes/combat/kingdom_battle.tscn`；经 `godot_styles/stage2_buttons/button_regular_normal.tres` |
| `button_regular_pressed.png` | 448×120 | 经预设 | 经 `godot_styles/stage2_buttons/button_regular_pressed.tres` |
| `button_regular_selected.png` | 448×120 | 经预设 | 经 `godot_styles/stage2_buttons/button_regular_selected.tres` |
| `button_round_disabled.png` | 144×144 | 预留 | 当前界面使用横向按钮和独立图标 |
| `button_round_normal.png` | 144×144 | 预留 | 当前界面使用横向按钮和独立图标 |
| `button_round_pressed.png` | 144×144 | 预留 | 当前界面使用横向按钮和独立图标 |
| `button_round_selected.png` | 144×144 | 预留 | 当前界面使用横向按钮和独立图标 |
| `button_square_disabled.png` | 144×144 | 预留 | 当前界面使用横向按钮和独立图标 |
| `button_square_normal.png` | 144×144 | 预留 | 当前界面使用横向按钮和独立图标 |
| `button_square_pressed.png` | 144×144 | 预留 | 当前界面使用横向按钮和独立图标 |
| `button_square_selected.png` | 144×144 | 预留 | 当前界面使用横向按钮和独立图标 |
| `glyph_back.png` | 256×256 | 直接 | `scenes/ui/mode_select.tscn`、`scripts/combat/battle_command.gd` |
| `glyph_cancel.png` | 256×256 | 直接 | `scripts/combat/battle_command.gd` |
| `glyph_close.png` | 256×256 | 直接 | `scenes/ui/main_menu.tscn` |
| `glyph_confirm.png` | 256×256 | 预留 | 确认按钮使用文字标签 |

## 通用组件

目录 `res://starvein-ui/stage3_controls/`。

| 文件 | 源尺寸 / 边距 | 接入 | 工程使用位置或预留用途 |
|---|---|---|---|
| `card_mode.png` | 496×960 | 直接 | `scenes/ui/mode_card.tscn` |
| `checkbox_off.png` | 154×154 | 直接 | `resources/ui/formal.tres` |
| `checkbox_on.png` | 154×154 | 直接 | `resources/ui/formal.tres` |
| `divider.png` | 968×96 | 直接 | `scenes/combat/kingdom_battle.tscn`、`scenes/ui/mode_card.tscn`、`scenes/ui/teacher_settings.tscn` |
| `dropdown.png` | 749×149 | 经预设 | 经 `godot_styles/stage3_controls/dropdown.tres` |
| `dropdown_arrow.png` | 158×88 | 直接 | `resources/ui/formal.tres` |
| `panel_popup.png` | 580×420 | 直接 | `scenes/combat/kingdom_battle.tscn`；经 `godot_styles/stage3_controls/panel_popup.tres` |
| `panel_settings.png` | 900×600 | 经预设 | 经 `godot_styles/stage3_controls/panel_settings.tres` |
| `slider_thumb.png` | 155×207 | 直接 | `resources/ui/formal.tres` |
| `slider_track.png` | 759×47 | 经预设 | 经 `godot_styles/stage3_controls/slider_track.tres` |
| `tab_normal.png` | 718×143 | 预留 | 教师设置按原有选项分组展示 |
| `tab_selected.png` | 718×143 | 预留 | 教师设置按原有选项分组展示 |
| `title_frame.png` | 972×200 | 直接 | `scenes/ui/mode_select.tscn` |

## 战斗 HUD

目录 `res://starvein-ui/stage4_hud/`。

| 文件 | 源尺寸 / 边距 | 接入 | 工程使用位置或预留用途 |
|---|---|---|---|
| `answer_correct.png` | 272×212 | 直接 | `resources/ui/interface.tres` |
| `answer_disabled.png` | 272×212 | 直接 | `resources/ui/interface.tres` |
| `answer_normal.png` | 272×212 | 直接 | `resources/ui/interface.tres` |
| `answer_pressed.png` | 272×212 | 直接 | `resources/ui/interface.tres` |
| `answer_wrong.png` | 272×212 | 直接 | `resources/ui/interface.tres` |
| `castle_hp_fill.png` | 540×60 | 直接 | `scripts/ui/components/kingdom_gauge.gd` |
| `castle_hp_fill_blue.png` | 540×60 | 直接 | `scripts/ui/components/kingdom_gauge.gd` |
| `castle_hp_frame.png` | 540×60 | 直接 | `scripts/ui/components/kingdom_gauge.gd` |
| `castle_hp_track.png` | 540×60 | 直接 | `scripts/ui/components/kingdom_gauge.gd` |
| `civil_xp_fill.png` | 768×48 | 直接 | `scripts/ui/components/kingdom_gauge.gd` |
| `civil_xp_frame.png` | 768×48 | 直接 | `scripts/ui/components/kingdom_gauge.gd` |
| `civil_xp_track.png` | 768×48 | 直接 | `scripts/ui/components/kingdom_gauge.gd` |
| `energy_divisions.png` | 1120×68 | 直接 | `scripts/ui/components/crystal_energy_bar.gd` |
| `energy_fill.png` | 1120×68 | 直接 | `scripts/ui/components/crystal_energy_bar.gd` |
| `energy_frame.png` | 1120×68 | 直接 | `scripts/ui/components/crystal_energy_bar.gd` |
| `energy_track.png` | 1120×68 | 直接 | `scripts/ui/components/crystal_energy_bar.gd` |
| `icon_crystal.png` | 192×192 | 直接 | `scripts/ui/components/crystal_icon.gd` |
| `icon_hero_progress.png` | 192×192 | 直接 | `scripts/combat/summon_symbol.gd`、`scripts/ui/components/hero_progress.gd` |
| `icon_population.png` | 192×192 | 直接 | `scripts/combat/summon_symbol.gd` |
| `math_panel.png` | 1904×256 | 直接 | `scenes/combat/kingdom_battle.tscn`；经 `godot_styles/stage4_hud/math_panel.tres` |
| `question_unknown.png` | 144×144 | 直接 | `scripts/math/question_graphic.gd` |
| `slot_hero_10.png` | 118×206 | 直接 | `scripts/ui/recruit_slot.gd` |
| `slot_hero_9.png` | 129×206 | 直接 | `scripts/ui/recruit_slot.gd` |
| `slot_normal_10.png` | 118×206 | 直接 | `scripts/ui/recruit_slot.gd` |
| `slot_normal_9.png` | 129×206 | 直接 | `scripts/ui/recruit_slot.gd` |

## 徽章与结算

目录 `res://starvein-ui/stage5_badges/`。

| 文件 | 源尺寸 / 边距 | 接入 | 工程使用位置或预留用途 |
|---|---|---|---|
| `age_junior.png` | 512×512 | 直接 | `scripts/ui/teacher_settings.gd` |
| `age_middle.png` | 512×512 | 直接 | `scripts/ui/teacher_settings.gd` |
| `age_senior.png` | 512×512 | 直接 | `scripts/ui/teacher_settings.gd` |
| `difficulty_easy.png` | 512×512 | 直接 | `scripts/ui/teacher_settings.gd` |
| `difficulty_hard.png` | 512×512 | 直接 | `scripts/ui/teacher_settings.gd` |
| `difficulty_normal.png` | 512×512 | 直接 | `scripts/ui/teacher_settings.gd` |
| `era_knight.png` | 384×384 | 直接 | `scripts/visuals/combat_text.gd` |
| `era_legendary.png` | 384×384 | 预留 | 当前时代由 HUD 文字、经验和城堡外观呈现 |
| `era_magic.png` | 384×384 | 预留 | 当前时代由 HUD 文字、经验和城堡外观呈现 |
| `faction_blue.png` | 384×384 | 直接 | `scenes/combat/kingdom_battle.tscn`、`scripts/combat/match_results.gd` |
| `faction_red.png` | 384×384 | 直接 | `scenes/combat/kingdom_battle.tscn`、`scripts/combat/match_results.gd` |
| `mode_cpu.png` | 512×512 | 直接 | `scenes/ui/mode_select.tscn` |
| `mode_duel.png` | 512×512 | 直接 | `scenes/ui/mode_select.tscn` |
| `victory_crown.png` | 512×227 | 直接 | `scripts/combat/match_results.gd` |
| `victory_frame.png` | 1076×432 | 经预设 | 经 `godot_styles/stage5_badges/victory_frame.tres` |

## Godot 九宫格预设

目录 `res://starvein-ui/godot_styles/`。

| 文件 | 源尺寸 / 边距 | 接入 | 工程使用位置或预留用途 |
|---|---|---|---|
| `stage2_buttons/button_back_disabled.tres` | 62 / 40 / 62 / 40 | 直接 | `resources/ui/formal.tres` |
| `stage2_buttons/button_back_normal.tres` | 62 / 40 / 62 / 40 | 直接 | `resources/ui/formal.tres` |
| `stage2_buttons/button_back_pressed.tres` | 62 / 40 / 62 / 40 | 直接 | `resources/ui/formal.tres` |
| `stage2_buttons/button_back_selected.tres` | 62 / 40 / 62 / 40 | 直接 | `resources/ui/formal.tres` |
| `stage2_buttons/button_cancel_disabled.tres` | 58 / 40 / 58 / 40 | 直接 | `resources/ui/formal.tres` |
| `stage2_buttons/button_cancel_normal.tres` | 58 / 40 / 58 / 40 | 直接 | `resources/ui/formal.tres` |
| `stage2_buttons/button_cancel_pressed.tres` | 58 / 40 / 58 / 40 | 直接 | `resources/ui/formal.tres` |
| `stage2_buttons/button_cancel_selected.tres` | 58 / 40 / 58 / 40 | 直接 | `resources/ui/formal.tres` |
| `stage2_buttons/button_confirm_disabled.tres` | 58 / 40 / 58 / 40 | 直接 | `resources/ui/formal.tres` |
| `stage2_buttons/button_confirm_normal.tres` | 58 / 40 / 58 / 40 | 直接 | `resources/ui/formal.tres` |
| `stage2_buttons/button_confirm_pressed.tres` | 58 / 40 / 58 / 40 | 直接 | `resources/ui/formal.tres` |
| `stage2_buttons/button_confirm_selected.tres` | 58 / 40 / 58 / 40 | 直接 | `resources/ui/formal.tres` |
| `stage2_buttons/button_large_disabled.tres` | 128 / 51 / 128 / 51 | 直接 | `scenes/ui/main_menu.tscn` |
| `stage2_buttons/button_large_normal.tres` | 128 / 51 / 128 / 51 | 直接 | `scenes/ui/main_menu.tscn` |
| `stage2_buttons/button_large_pressed.tres` | 128 / 51 / 128 / 51 | 直接 | `scenes/ui/main_menu.tscn` |
| `stage2_buttons/button_large_selected.tres` | 128 / 51 / 128 / 51 | 直接 | `scenes/ui/main_menu.tscn` |
| `stage2_buttons/button_regular_disabled.tres` | 84 / 43 / 84 / 43 | 直接 | `resources/ui/formal.tres` |
| `stage2_buttons/button_regular_normal.tres` | 84 / 43 / 84 / 43 | 直接 | `resources/ui/formal.tres` |
| `stage2_buttons/button_regular_pressed.tres` | 84 / 43 / 84 / 43 | 直接 | `resources/ui/formal.tres` |
| `stage2_buttons/button_regular_selected.tres` | 84 / 43 / 84 / 43 | 直接 | `resources/ui/formal.tres` |
| `stage3_controls/dropdown.tres` | 72 / 33 / 72 / 33 | 直接 | `resources/ui/formal.tres` |
| `stage3_controls/panel_popup.tres` | 76 / 68 / 76 / 68 | 直接 | `resources/ui/formal.tres`、`scripts/combat/match_results.gd` |
| `stage3_controls/panel_settings.tres` | 180 / 140 / 180 / 140 | 直接 | `resources/ui/formal.tres` |
| `stage3_controls/slider_track.tres` | 49 / 12 / 49 / 12 | 直接 | `resources/ui/formal.tres` |
| `stage3_controls/tab_normal.tres` | 100 / 43 / 100 / 24 | 预留 | 教师设置按原有选项分组展示 |
| `stage3_controls/tab_selected.tres` | 100 / 43 / 100 / 24 | 预留 | 教师设置按原有选项分组展示 |
| `stage3_controls/title_frame.tres` | 216 / 98 / 216 / 99 | 预留 | 界面按设定矩形直接绘制同名正式边框 |
| `stage4_hud/answer_correct.tres` | 40 / 39 / 56 / 48 | 预留 | 题板按逻辑尺寸使用同名 PNG 及项目密度设置 |
| `stage4_hud/answer_disabled.tres` | 40 / 39 / 56 / 48 | 预留 | 题板按逻辑尺寸使用同名 PNG 及项目密度设置 |
| `stage4_hud/answer_normal.tres` | 40 / 39 / 56 / 48 | 预留 | 题板按逻辑尺寸使用同名 PNG 及项目密度设置 |
| `stage4_hud/answer_pressed.tres` | 40 / 39 / 56 / 48 | 预留 | 题板按逻辑尺寸使用同名 PNG 及项目密度设置 |
| `stage4_hud/answer_wrong.tres` | 40 / 39 / 56 / 48 | 预留 | 题板按逻辑尺寸使用同名 PNG 及项目密度设置 |
| `stage4_hud/math_panel.tres` | 84 / 65 / 84 / 65 | 直接 | `scripts/math/question_panel.gd` |
| `stage4_hud/question_unknown.tres` | 28 / 28 / 28 / 28 | 预留 | 题板按逻辑尺寸使用同名 PNG 及项目密度设置 |
| `stage5_badges/victory_frame.tres` | 170 / 108 / 170 / 108 | 直接 | `scripts/combat/match_results.gd` |
