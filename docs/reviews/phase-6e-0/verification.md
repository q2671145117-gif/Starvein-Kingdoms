# 阶段 6E-0 回归与固定输入复验

Godot 4.7.2 Standard（`ed1daf0bf`）在 Linux 云机的干净候选快照完成导入及主场景启动，两项均退出 0。全部 **41 个 headless 入口**退出 0，**8,624 项通过、0 项失败**。每个调用均独立读取临时教师配置和缓存，检查了退出码、断言输出及引擎错误。四个只报告模拟数据的脚本在表中计为“—”。[逐脚本实测表](headless-results.tsv)

| 来源 | 入口 | 计数断言 |
| --- | ---: | ---: |
| 6D-1 稳定基准 `f02a276` | 37 | 8,493 |
| 原有入口在候选版本运行 | 37 | 8,495 |
| 本批四个专项 | 4 | 129 |

原 F6 动作预览回归增加了两项检查，原画动作与归档、矢量预览分别核对。四项专项均以 0 退出。

- `mage_art_smoke.gd`　16 项。
- `pilot_presentation_smoke.gd`　36 项。
- `swordsman_painted_motion_smoke.gd`　46 项。
- `wuji_painted_motion_smoke.gd`　31 项。

## 相同输入复验

从基准提交导出独立工程，并在候选快照执行相同的项目内回放。回放从双方各 60 人开始，覆盖三个时代、双方答题、暂停恢复、城防箭、飞剑和技能事件。对 720 个物理步的未取整位置、生命、目标、冷却、投射物、事件顺序及经济状态逐步编码。两版得到完全相同的输出。[回放脚本](../phase-6d-1/model_trace.gd)

```text
720 steps, 322 events, 2 arrows / 2 swords peak, 91 survivors, SHA-256 174592572f63377a588b7f8479fb95f40d2d4c8d43c177881279adffd7e58ccb
```

原版与候选分别运行 `match_tempo_sim.gd`。48 局的 `MATCH` JSON 行逐字一致（包含种子、双侧库存、召唤数量、时代时间、胜方和时长），两个版本的账目及答题错误均为 0。以原输出顺序带换行计算的 SHA-256 为 `57fd5646cf358788273406ee9ea7d80cf404350f41f6e71d595def67a77e459f`。纯模型四项模拟从候选工程先行启动，对照终版检查了 70 份递归依赖与项目设置的 SHA-256，全数一致。

## 复现

在项目根目录运行，先调用 `godot --headless --editor --path . --import`。按 [技术架构](../../TECHNICAL_ARCHITECTURE.md) 的逐脚本命令或将下面的文件名替换为 TSV 中任一入口。

```sh
godot --headless --path . --script res://tests/pilot_presentation_smoke.gd
godot --headless --path . --script res://docs/reviews/phase-6d-1/model_trace.gd
godot --headless --path . --script res://tests/match_tempo_sim.gd
```

headless 验证用于覆盖规则、坐标、计时、资源、界面程序状态。实际着色结果、固定窗口录像和带渲染的帧时记录见[实战审片](README.md)。Windows 触控一体机的实体触点、教室环境下的观看辨识和美术质量留待真机验收。
