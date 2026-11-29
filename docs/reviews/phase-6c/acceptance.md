# 阶段 6C 验收记录

Godot 4.7.2，33 个 headless 脚本全部退出 0。30 个计数脚本共 8345 项断言通过、0 项失败，另有 3 个模拟脚本正常完成。 6B 基线为 32 个脚本、8176 项通过。

| 脚本 | 通过 | 失败 | 退出码 |
| --- | ---: | ---: | ---: |
| `smoke` | 23 | 0 | 0 |
| `combat_smoke` | 99 | 0 | 0 |
| `roster_smoke` | 108 | 0 | 0 |
| `math_smoke` | 181 | 0 | 0 |
| `classroom_smoke` | 88 | 0 | 0 |
| `quiz_economy_sim` | 4 | 0 | 0 |
| `starwell_smoke` | 68 | 0 | 0 |
| `progression_smoke` | 81 | 0 | 0 |
| `era_dock_smoke` | 274 | 0 | 0 |
| `magic_transition_smoke` | 34 | 0 | 0 |
| `magic_units_smoke` | 98 | 0 | 0 |
| `legendary_units_smoke` | 152 | 0 | 0 |
| `knight_units_smoke` | 55 | 0 | 0 |
| `kingdom_framework_smoke` | 45 | 0 | 0 |
| `progression_balance_sim` | 模拟输出 | — | 0 |
| `knight_matchups_sim` | 模拟输出 | — | 0 |
| `legendary_matchups_sim` | 模拟输出 | — | 0 |
| `attack_timing_smoke` | 138 | 0 | 0 |
| `roster_timing_smoke` | 818 | 0 | 0 |
| `visual_profile_smoke` | 88 | 0 | 0 |
| `knight_standee_smoke` | 974 | 0 | 0 |
| `animation_preview_smoke` | 474 | 0 | 0 |
| `teacher_preset_smoke` | 73 | 0 | 0 |
| `preschool_touch_smoke` | 130 | 0 | 0 |
| `teaching_results_smoke` | 197 | 0 | 0 |
| `play_guide_smoke` | 25 | 0 | 0 |
| `ability_parity_smoke` | 147 | 0 | 0 |
| `ability_definition_smoke` | 2626 | 0 | 0 |
| `formation_cooperation_smoke` | 215 | 0 | 0 |
| `flank_steering_smoke` | 33 | 0 | 0 |
| `formation_contact_smoke` | 17 | 0 | 0 |
| `stage6b_art_smoke` | 987 | 0 | 0 |
| `wuji_sword_smoke` | 93 | 0 | 0 |

原 27 席仍逐字段核对冻结的单位参数，使用历史移动夹具逐步比对 540 步冰霜回放和 660 步混编回放；既有对阵的严格预期保留。综合增援模拟使用完整 28 席。兵牌门禁测试随新英雄正式开放，核对传奇时代付费、单人名额、同名限制和电脑选兵。

另外从干净源码目录重新导入，启动主菜单 60 帧并重跑剑仙专项，93 项通过、0 项失败。180 秒增援模拟共部署 28 种单位，峰值 120 人。

## 同条件数值对照

城门位于 (1690, 600)，蓝方仅部署一名剑仙，起点 (1300, 600)。红方使用满耐久 300 的骑士时代城堡及两名正常守军，双方无增援，60 Hz。另在 210 px 间距放置单个静止、高生命且不还击的地面目标，记录 30 个战斗秒的实际命中。两套配置只变更剑仙。

| 剑仙测试值 | 单独攻城 | 静止目标 30 秒 |
| --- | --- | --- |
| 首次试玩确认值，220 生命、24 普攻、1.2 秒、280 px、每剑 18 | 20.13 秒红堡归零，剑仙剩 220 生命 | 20 次普攻、2 次完整剑阵，合计 912 点伤害 |
| 适配对照值，165 生命、18 普攻、1.6 秒、230 px、每剑 9 | 29.02 秒剑仙阵亡，红堡剩 48 耐久 | 15 次普攻、2 次完整剑阵，合计 486 点伤害 |

专项脚本另从两套配置各自的射程边缘开始，4.5 秒内分别对城门造成 72、36 点伤害，受到守军反击 0、30 点。单次三轮剑阵集中命中同一目标各造成 216、108 点。集中攻城与固定靶试验用于解释首轮参数的取舍，混编对局的胜率与课堂可读性待试玩。

## 实战与文件

在 Godot 原生窗口进入本地双人对局，通过答题完成升级、付费召唤，在 1280×720 和 1920×1080 两种分辨率分别通过 25 项画面与场景检查。场景按 60 Hz 运行，截图取自实际战斗。

[对空普攻](wuji-flight.png) · [剑意点亮](wuji-intent.png) · [万剑归宗第二轮](wuji-volley.png) · [修改文件清单](changed-files.txt)
