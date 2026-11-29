# 传奇时代正式动作验证

Godot 4.7.2 Standard（`ed1daf0bf`）在全新导入的 Linux 工程副本启动了正式主场景。**61 个 headless 入口全部退出 0，10,128 项断言通过，0 项失败，0 个引擎或脚本错误。** 四个纯模拟入口按对局数据和退出码验收，未将“成功退出”冒计为断言。每个入口的计数见[逐项记录](headless-results.tsv)。

| 范围 | 入口数 | 通过 | 失败 |
| --- | ---: | ---: | ---: |
| 6E-2 验收基准 `a771a11` | 54 | 9,502 | 0 |
| 原有入口运行本次版本 | 54 | 9,520 | 0 |
| 本阶段新增入口 | 7 | 608 | 0 |

原 `pilot_presentation_smoke` 由 19 个已接入 ID 扩到 28 个，增加 9 组双侧正式原图与绘制器有效性检查。原 `magic_feedback_smoke` 保留较弱迟缓不覆盖法师迟缓的检查，首次有效泰坦迟缓现在必须解析到独立的泰坦画师。这项原断言仍计 1 项。此前通过的胜负、经济和技能金额断言保持原值。

| 新增入口 | 通过 |
| --- | ---: |
| `legend_feedback_smoke.gd` | 60 |
| `legendary_aerial_crowd_smoke.gd` | 38 |
| `legendary_astral_motion_smoke.gd` | 39 |
| `legendary_painted_timing_smoke.gd` | 292 |
| `legendary_sentinel_motion_smoke.gd` | 42 |
| `legendary_sky_motion_smoke.gd` | 66 |
| `legendary_titan_motion_smoke.gd` | 71 |

## 起手、释放与真实结算

以 60 Hz 按物理步推进同一个战斗模型和战场绘制控制器。在红、蓝两侧，让九种兵分别对固定陪练做一次正常起手，再测一次原目标在释放前离场。每次测量紧邻释放前暂停 12 步，校验画面、攻击时钟、生命、事件次数与下一步收势。以下是从已经合法起手算起的首次释放步。完整名单、普通攻击步数和各自画师见[28 种单位覆盖表](roster-coverage.md)。

| 圣谕骑士 | 永冻泰坦 | 苍穹翼龙 | 神谕天卫 | 雷霆泰坦 | 曜日神凰 | 天穹裁决者 | 太古龙神 | 永恒星神 |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 17 | 44 | 21 | 23 | 40 | 32 | 72 | 42 | 32 |

实测蓝红双方的已蓄力俯冲造成 18 点，对空枪击造成 15 点，连锁在主击 13 后精确命中两名邻敌 9、6 点。两秒泰坦冰霜从实际命中步开始。蓄能炮命中城门一次合计 44 点。太古龙神、圣谕骑士和永恒星神在普通攻击前摇内独立释放龙息、护盾及祝福，暂停后仍在原定步完成普通攻击。神凰一次涅槃保留人口、取消旧攻击，第二次致死才离场释放人口。[实战专项](../../../tests/legendary_painted_timing_smoke.gd)

飞行专项另外在红蓝两侧同时触发龙息与普通前摇，连续检查 16 个物理步。喷流紧随实际参与绘制的下颌，原模型给出的锥形方向及长度保持一致。密阵入口对三种飞行单位逐层检查所有原图非透明像素均落入保留三角形。它还验证网格切换时的武器锚点与攻击命中姿态。[龙息专项](../../../tests/legendary_sky_motion_smoke.gd) · [密阵网格专项](../../../tests/legendary_aerial_crowd_smoke.gd)

## 与基准的同输入复现

从 `a771a11` 独立导出项目，与本次候选各运行一次 120 人、720 物理步回放。记录包括生命、位置、目标、投射物、经验、星晶及既有模型事件。两个版本的签名完全一致。[回放脚本](../phase-6d-1/model_trace.gd)

```text
720 steps, 322 events, 2 arrows / 2 swords peak, 91 survivors, SHA-256 174592572f63377a588b7f8479fb95f40d2d4c8d43c177881279adffd7e58ccb
```

基准与候选分别实际执行了全部四个耗时纯模拟。48 局 `MATCH` 记录逐行一致，每边的账目及答题错误均为 0。48 行的 SHA-256 为 `57fd5646cf358788273406ee9ea7d80cf404350f41f6e71d595def67a77e459f`。骑士对阵、时代进程及传奇对阵输出也逐项比较一致。传奇脚本的壁钟耗时和每步性能读数受机器负载影响，仅比较确定性的战斗部分。

本轮城防、胜负、兵种配置、能力资源与 38 张既有正式立绘逐文件核对。70 份纯模拟递归依赖中有两份模型代码发生变化。`magic_abilities.gd` 在原有盾成功应用后发送只读通知，`simulation.gd` 提供施术者与实际受益者信号。新通知的正负条件由专项另测，历史回放仍比较同一组原有事件。180 秒混战两版均有 28 种单位参战，峰值 120、平均 93.5，蓝红攻击数为 637 与 746。四项长模拟先在冻结模型上运行，最终工程的 70 份模型输入哈希与其逐份一致，其余入口用最终工程运行。

## 复验方式

在独立检出的 Godot 工程根目录执行下列命令。先导入引擎资源，再运行带有退出状态的实际生产启动、仿真回放和名册审查。每个测试入口都可按相同方式单独启动，完整入口见[逐脚本清单](headless-results.tsv)。

```sh
godot --headless --editor --import
godot --headless --quit-after 60
godot --headless --script res://docs/reviews/phase-6d-1/model_trace.gd
godot --headless --script res://docs/reviews/phase-6e-3/roster_audit.gd
godot --headless --script res://tests/legendary_painted_timing_smoke.gd
godot --headless --script res://tests/legendary_aerial_crowd_smoke.gd
godot --headless --script res://tests/match_tempo_sim.gd
```

图形验收及帧率来自 Linux 原生渲染窗口。Windows 教室设备的实际多点输入延迟、最大人口下的帧率和远距离技能辨识仍需实机复验。
