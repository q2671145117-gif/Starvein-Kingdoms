# 采集表现与三个战场动作样板

对比基线为 `80f9321518b84198ccc04de6dc34d97b2a9d2e69`。游戏运行截图来自 1920×1080 的 Godot 战斗视口。每段动作对比的左侧为基线，右侧为候选；另有同一模拟时钟下只显示样板角色的局部录像，便于看清交战时相互遮住的手脚。待机、移动、起手、接触、受击、退场均有分段。录像采用受控开场条件，战斗中的攻击、伤害和死亡由原模拟器运行。

| 兵种 | 实战前后对比 | 遮挡部位审查 | 关键帧 |
|---|---|---|---|
| 剑士 | [实战](swordsman-comparison.mp4) | [握剑、脚步和退场](swordsman-inspection.mp4) | [按状态对照](swordsman-keyframes.webp) |
| 魔法师 | [实战](mage-comparison.mp4) | [持杖、出手和受击](mage-inspection.mp4) | [按状态对照](mage-keyframes.webp) |
| 苍穹翼龙 | [实战](wyvern-comparison.mp4) | [翼根、头颈和俯冲](wyvern-inspection.mp4) | [按状态对照](wyvern-keyframes.webp) |

## 采集链路

两个阵营、三个时代从矿点往返城堡均在本轮候选工作树复跑。六条去程和运回动作、矿山贴边位置与正式提示组件已包含在基线。本轮沿用经实机验证的位置和尺寸。传奇采集者与高亮矿口之间的轮廓对比仍值得在教室实际显示器上检查。

[本轮三时代矿区与采集/运回提示对照](collection-eras-detail.webp) · [本轮传奇双人全屏](collection-legendary-return.webp) · [三时代六段采矿移动录像及各阵营全屏图](../collection-polish-v2/README.md)

## 实际使用的技能与工作室分工

本项目 37 项已安装技能中，本轮针对制作与验收使用以下 23 项。

| 技能 | 在本轮承担的工作 |
|---|---|
| generate2dsprite、sprite-gen、create-game-assets | 正式角色参考、姿势与武器拆分、透明边缘、锚点和图集检查。原始角色立绘保留。 |
| video2dsprite、generate2dmedia | 离线处理实机捕获、提取关键帧及检查录像编码；素材生成使用会话内置工具，视频来自实际引擎。 |
| godot-animation、godot-gdscript、godot-nodes-scenes、godot-resources、godot-signals-groups | 使用现有生产绘制入口、带缓存的动作资源及战斗信号，将动作时间映射到原有前摇、命中与退场时间；验证项目路径与事件。 |
| game-ui-ux、godot-ui-control、studio-team-ui、studio-ux-review | 逐时代检查矿工携带物、提示图标、进度、城门和题板，结合模拟双人触控核对控件边界。 |
| game-feel、godot-shaders、shader-programming | 受力与恢复、挥击与法术接触时机、带透明边缘的纹理。特效纹理离线烘焙，游戏按实际事件取帧。 |
| studio-art-bible、studio-asset-spec、studio-asset-audit | 先建立全兵种质量规范，固定样板所需动作、方向和画面证据，分别核查身份、武器、透明边、脚底及翼根。 |
| studio-team-polish、studio-team-qa、studio-perf-profile | 独立审查可见缺陷，退回局部修正；固定模拟输入和旧版对照，比较受击、退场、画面耗时及着色开销。 |

角色制作、特效接入、取证和美术复核分工并行。三名动作制作者分别负责剑士、魔法师和苍穹翼龙，承担 Technical Artist 与 Godot Specialist 职责；独立特效制作者负责纹理与事件对齐。另一位代理以 QA Tester 和 Performance Analyst 职责拍摄和测量，独立审查者分别以 Art Director、UI Programmer 和 QA Lead 职责复核画面、提示与证据；另有一位独立 QA Lead 交叉核对最终素材、夹具和审图警告。职责可由同一代理兼任；采集录制、角色制作和最终美术复核相互分开。

[战场动画质量规范](../../BATTLEFIELD_ANIMATION_QUALITY.md) · [独立美术、界面与 QA 观察](art-review.md)


## 样板范围和演出差异

| 时代 | 本轮样板 | 待样板人工确认后逐种重制 |
|---|---|---|
| 骑士 | 剑士。按行进距离取十种步态，掌心注册刚性剑身，银白斩痕和火星出现在真实接触点。 | 盾骑士、弓箭手、长枪兵、轻骑兵、重弩手、投石车、皇家骑士长、神射手 |
| 魔法 | 魔法师。54 个画格覆盖五类动作，沿实绘杖端聚能、前送月辉，真实溅射结算时在落点展开。 | 魔剑士、岩石巨怪、冰霜术士、狮鹫、精灵祭司、火焰精灵、大魔导师、精灵女王 |
| 传奇 | 苍穹翼龙。悬停、前飞、冲锋、俯冲、受击和退场各自取样；翼根、腕、颈和尾分开运动。消耗真实冲锋时出现加强气流。 | 圣谕骑士、永冻泰坦、神谕天卫、雷霆泰坦、曜日神凰、天穹裁决者、太古龙神、永恒星神、无极剑仙 |

基线中的其余 25 种原有动画继续在游戏中使用。七位英雄的专属强化、骑乘动作、机件与弓弦的表现应分别验收。上述三场的主角均为普通兵种。

[实际双阵营朝向对照](team-facing.webp) · [1920×1080 战斗全图](mage-battle-1920.webp) · [首击、受击与死亡事件记录](combat-events.json) · [特效设计和独立绘制基准](fx-notes.md)

## 回归与人工审查范围

本轮最终 Godot 无窗口专项共 16 套，2,449 项通过，0 项失败。各套计数列在下表。另行图形运行三时代采集共 330 项通过；实机视频、启发式审图与美术判断单独记录。

| 专项脚本 | 通过数 |
|---|---:|
| `attack_timing_smoke` | 136 |
| `collection_art_smoke` | 69 |
| `knight_painted_timing_smoke` | 160 |
| `legendary_painted_timing_smoke` | 292 |
| `legendary_sky_motion_smoke` | 66 |
| `mage_art_smoke` | 44 |
| `magic_painted_timing_smoke` | 208 |
| `pilot_presentation_smoke` | 104 |
| `pilot_strike_ink_smoke` | 44 |
| `preschool_touch_smoke` | 152 |
| `resource_collection_smoke` | 127 |
| `resource_collection_ui_smoke` | 80 |
| `roster_timing_smoke` | 818 |
| `swordsman_painted_motion_smoke` | 42 |
| `visual_profile_smoke` | 88 |
| `wyvern_flight_pilot_smoke` | 19 |

在原基线复现两处过时测试假设。旧样板用 14/24 检查已经按 V3 调整的魔法师与仙剑伤害，4 项失败；现用施法者配置和实际飞剑的伤害值对照 HP。骑士普攻用例同时触发了皇家骑士长的独立裁决，16 项失败；现只在该用例中冻结裁决时钟。两处修复都只改测试。

已使用 Godot 场景依赖检查器检查本轮交付的运行目录，并核对新增的 11 张运行纹理均保留透明通道。[独立测试与审图警告](qa-gate.md) · [录像设置和整场绘制基准](capture-notes.md) · [逐帧耗时](frame-cost.json)

## 本轮结论

三项样板完成了方向复核。剑士和魔法师都曾因为两次跨步由同一只靴子领先而退回，翼龙也因冲锋风痕挡眼而返修。剑士相反支撑已可见；法师末拍到第一拍略有停留，翼龙大幅翻翼时缺另一面绘稿。自动审图对双足明暗和翼展包围框仍有未通过项。保留双方实机图和原始诊断供人工审查。[最终步态局部](ground-gait.webp)

18 名单位、1920×1080、四轮交替共 720 帧。云端 llvmpipe 软件渲染中，基线与候选平均为 55.56 / 55.18 ms，P95 为 76.22 / 89.88 ms，候选最慢一帧为 155.44 ms。候选的慢帧尚未得到改善。其余 25 种维持基线表现，本轮停在样板供人工试玩。目标 Windows 触屏的表现、英雄的新版专属演出以及其他身体结构的动作质量待验证。

用 Godot 4.7.2 的同一 Windows Desktop 预设导出运行数据包。基线 109,990,996 字节，候选 115,178,096 字节，增加 4.95 MiB（4.72%）。从隔离目录回读 PCK，11 张新增运行纹理全部加载，抽查开发原稿和验收影片均已排除。
