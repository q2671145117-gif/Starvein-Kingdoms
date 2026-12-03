# 皇家骑士长与神射手实战复核

每位英雄各录一场蓝方和一场红方，共四场。每场保留一次普通攻击和同一对局里连续三次自然触发的技能。前后两个版本各自使用同一组正式兵种和布阵，夹具只在开局及固定时间放置原有兵种，由原对局规则完成移动、寻敌、技能冷却、攻击、伤害及离场。四场中的主测英雄均存活至第三次技能结束。

| 兵种 | 原速录像 | 半速录像 | 每侧技能结算步与实际目标数 |
| --- | --- | --- | --- |
| 皇家骑士长 | [原速](captain-original.mp4) | [半速](captain-half-speed.mp4) | 199、919、1639 步，1、3、3 个敌人。 |
| 神射手 | [原速](sharpshooter-original.mp4) | [半速](sharpshooter-half-speed.mp4) | 563、1103、1643 步，4、4、2 个敌人。 |

原版场景以 1920×1080 绘制。近景从原生画面裁切，顶部标出模型结算步。模型以每秒 60 步运行，原速录像每两步取一帧，半速录像每步取一帧，两种录像均以 30 FPS 封装。音轨来自同一确定性场景独立复跑时的 Godot Master 实际混音，普通攻击片段按录制采样位置剪辑。技能片段再用已导入的音源波形定位真实录音里的起声点，与模型释放画格对齐。半速版用 `atempo` 保持音高。技能音轨相关的录音授权详见仓库归属说明。[技能音效归属](../../../assets/audio/licenses/Knight-Hero-Skill-Credits.txt)

## 运行检查

四场实际渲染与 `4653d1a` 的 **6,888 个模型步和 850 条原有战斗事件完全一致**。对照项目包括位置、朝向、生命、攻击阶段、普通攻击序号、技能计时与城堡耐久。12 次技能的视觉目标与真实结算对象逐次一致，每个目标在单次技能里只列一次。骑士长对盾骑士的实际扣血为 17–22.5，取决于物理减伤后的伤害和目标剩余生命。神射手对岩石巨怪每次实际扣血 32。骑士长场景所有单位的最大吸收盾值始终为 0。12 次技能均在模型释放步各触发一次新音效，四段 H.264／AAC 录像均通过完整解码。每位英雄的原速片长 13.20 秒，半速片长 26.13 秒。[时序与目标明细](hero-combat-events.json)

王者裁决的金白月牙、贴地冲击和受击数字在绿色地面上可辨，连在一起的敌军仍可能遮住骑士长的靴部。贯星神箭发射方向和普通弓击容易区分，四个巨怪挤在同一路线上时，部分箭头与晚段尾迹仍会和巨怪轮廓重合。1080p 全景中两套技能均留在战场区，数学题板及召唤操作区清楚可见。[双方普通攻击与技能近景](hero-skill-comparison.webp) · [蓝方骑士长全景](captain-blue-1080.webp) · [红方骑士长全景](captain-red-1080.webp) · [蓝方神射手全景](sharpshooter-blue-1080.webp) · [红方神射手全景](sharpshooter-red-1080.webp)

## 复跑

先将基线 `4653d1a` 和候选工程各自导入，使用候选里的脚本绝对路径执行。每批对 `captain`、`sharpshooter` 和 `blue`、`red` 的四种组合分别运行。`trace` 执行确定性时序，`film` 需要 1920×1080 实际图形输出，`sound` 使用同一时钟录制实际 Godot 混音。

```sh
godot --headless --path "$baseline" --script "$capture" -- "$baseline_output" trace blue captain

mkdir -p "$film_output/captain/blue" "$sound_output/captain/blue"
cp "$baseline_output/captain/blue/trace.json" "$film_output/captain/blue/reference.json"
cp "$baseline_output/captain/blue/trace.json" "$sound_output/captain/blue/reference.json"

godot --path "$candidate" --resolution 1920x1080 --audio-driver Dummy \
  --script "$capture" -- "$film_output" film blue captain
godot --headless --max-fps 120 --path "$candidate" --audio-driver Dummy \
  --script "$capture" -- "$sound_output" sound blue captain

python3 hero-fixture/package.py --baseline "$baseline_output" --candidate "$film_output" \
  --audio "$sound_output" --audio-assets "$candidate/assets/audio/heroes" --output "$review"
```

[录制脚本](hero-fixture/capture.gd) · [封装与一致性校验](hero-fixture/package.py)
