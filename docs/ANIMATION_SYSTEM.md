# 移动单位动作与战斗时钟

## 三层职责

1. 战斗模型选定目标，按模拟步推进同一个经冰霜修正的普通攻击时钟。命中步调用原有的伤害、治疗、范围与条件加成结算。同一步交付的有效攻击可互击。独立技能保持各自的触发条件和冷却，守军羽箭沿用原来的飞行与命中机制。[模拟](../scripts/combat/simulation.gd) · [时序数据](../scripts/combat/attack_timing.gd) · [单位状态](../scripts/combat/unit.gd)
2. 战场将模型的攻击阶段、进度、起手朝向、移动、受击、技能和死亡转换为只读动作。攻击在前摇与后摇期间占据身体姿势，真实技能特效和受击反馈可同时出现。身姿优先顺序是死亡、活动挥击、技能、受击、冲锋、飞行、行走与待机。恢复阶段重新允许普通移动。暂停冻结模型与显示时钟，重开清空演出。弱引用锁定原目标；战斗模型不读取帧图、武器位置或动画回调。[动画控制](../scripts/visuals/unit_animation.gd) · [战场绘制](../scripts/combat/battle_figures.gd)
3. 每个单位按稳定的资源 ID 查找自己的外观配置。程序姿态、正式素材的动作、锚点与阵营遮罩均在这一层配置。[外观目录](../resources/visuals/units) · [程序化绘制](../scripts/combat/unit_portrait.gd) · [各动作曲线](../scripts/combat/procedural_pose.gd)

## 如何读取时序

下表单位为秒，命中和恢复均从本次起手计。基础列取自各单位原有资源，周期为基础值乘以 1.25，治疗为 1.5 秒。前摇始于 0，达到命中列的时钟位置时结算。后摇持续到恢复列。剩余时间属于同一周期。在固定 60 Hz 下，跨越边界的第一个物理步结算。缓速、目标死亡和攻击中断会影响实战结果。

“接触”要求原目标全程存活、留场、层级正确并处于射程，短暂离开也会落空。“释放”在发射时检查原目标射程，死亡和离场都会使锁定失效。“友疗”在释放时还要求原友军存活且受伤。“追近”只预测是否起手。“驻足”表示前摇和后摇时暂停主动移动，实际碰撞分离继续执行。“可移动”表示这段时间也可正常移动。所有移动单位的普通攻击和治疗均在释放步生效，视觉箭迹与施法均由模型事件驱动。精灵女王与星辉女王的普通动作对应对敌攻击，治疗为独立技能。

| 批次 | 单位 | 模板 | 基础 | 周期 | 命中 | 恢复 | 锁定与移动 | 能力衔接 |
|---|---|---|---:|---:|---:|---:|---|---|
| A | [剑士](../resources/units/swordsman.tres) | sword_slash | 0.8 | 1 | 0.3 | 0.65 | 接触、追近、驻足 | 第五姿态命中 |
| A | [盾骑士](../resources/units/knight.tres) | shield | 1.2 | 1.5 | 0.3 | 0.75 | 接触、追近、驻足 | 物理减伤 |
| A | [长枪兵](../resources/units/spearman.tres) | spear | 1.1 | 1.375 | 0.3025 | 0.66 | 接触、追近、驻足 | 长枪克制大型、骑兵 |
| A | [皇家骑士长](../resources/units/captain.tres) | shield | 1.2 | 1.5 | 0.36 | 0.78 | 接触、追近、驻足 | 光环 |
| B | [弓箭手](../resources/units/archer.tres) | bow | 1.2 | 1.5 | 0.42 | 0.825 | 释放、驻足 | 空地弓箭 |
| B | [重弩手](../resources/units/crossbowman.tres) | crossbow | 2 | 2.5 | 0.6 | 1.55 | 释放、驻足 | 破甲弩箭 |
| B | [轻骑兵](../resources/units/light_cavalry.tres) | cavalry | 1.2 | 1.5 | 0.27 | 0.72 | 接触、可移动 | 条件冲锋 |
| B | [投石车](../resources/units/catapult.tres) | siege | 3 | 3.75 | 1.275 | 2.55 | 释放、驻足 | 投石攻城 |
| B | [神射手](../resources/units/sharpshooter.tres) | bow | 1.1 | 1.375 | 0.3575 | 0.75625 | 释放、驻足 | 独立穿透箭 |
| C | [魔法师](../resources/units/mage.tres) | cast | 2 | 2.5 | 0.7 | 1.45 | 释放、驻足 | 范围法术 |
| C | [岩石巨怪](../resources/units/golem.tres) | heavy | 2 | 2.5 | 0.85 | 1.65 | 接触、追近、驻足 | 攻城倍率 |
| C | [精灵祭司](../resources/units/priest.tres) | heal | 1.5 | 1.5 | 0.45 | 0.825 | 友疗、驻足 | 伤友治疗 |
| C | [魔剑士](../resources/units/magic_swordsman.tres) | sword_slash | 1.2 | 1.5 | 0.36 | 0.825 | 接触、追近、驻足 | 周期横扫 |
| C | [冰霜术士](../resources/units/frost_mage.tres) | cast | 1.8 | 2.25 | 0.585 | 1.26 | 释放、驻足 | 减速 |
| C | [狮鹫](../resources/units/griffin.tres) | flight | 1.5 | 1.875 | 0.4125 | 0.975 | 接触、可移动 | 飞行近击 |
| C | [火焰精灵](../resources/units/fire_spirit.tres) | cast | 1.8 | 2.25 | 0.495 | 1.125 | 释放、驻足 | 灼烧、次级目标 |
| C | [大魔导师](../resources/units/archmage.tres) | cast | 1.8 | 2.25 | 0.675 | 1.35 | 释放、驻足 | 风暴、屏障 |
| C | [精灵女王](../resources/units/elf_queen.tres) | cast | 1.8 | 2.25 | 0.5625 | 1.2375 | 释放、驻足 | 祝福、防护 |
| D | [圣殿骑士](../resources/units/templar.tres) | shield | 1.1 | 1.375 | 0.275 | 0.715 | 接触、追近、驻足 | 前排护卫 |
| D | [冰霜巨人](../resources/units/frost_giant.tres) | heavy | 1.8 | 2.25 | 0.72 | 1.4625 | 接触、追近、驻足 | 近击迟缓 |
| D | [飞龙](../resources/units/wyvern.tres) | flight | 1.4 | 1.75 | 0.35 | 0.875 | 接触、可移动 | 飞行冲锋 |
| D | [天翼战士](../resources/units/sky_warrior.tres) | spear | 1.25 | 1.5625 | 0.375 | 0.8125 | 释放、驻足 | 地面对空优先 |
| D | [雷霆巨人](../resources/units/thunder_giant.tres) | cast | 1.9 | 2.375 | 0.665 | 1.425 | 释放、驻足 | 链击 |
| D | [凤凰](../resources/units/phoenix.tres) | flight | 1.7 | 2.125 | 0.53125 | 1.16875 | 释放、可移动 | 一次涅槃 |
| D | [星辉魔炮](../resources/units/star_cannon.tres) | siege | 2.8 | 3.5 | 1.19 | 2.38 | 释放、驻足 | 攻城蓄能 |
| D | [远古龙王](../resources/units/dragon_king.tres) | breath | 2 | 2.5 | 0.7 | 1.5 | 释放、可移动 | 独立扇形吐息 |
| D | [星辉女王](../resources/units/star_queen.tres) | cast | 1.7 | 2.125 | 0.53125 | 1.16875 | 释放、驻足 | 限次祝福、护盾 |

## 更换一个单位的动作

1. 打开对应的外观资源，例如 `resources/visuals/units/archer.tres`。保留战斗资源中的 `hit_ratio` 和 `follow_through_end_ratio`。它们分别表示释放与动作结束在原周期中的位置。
2. 在 Godot 新建 SpriteFrames，建立如 `attack` 的动画。独立 PNG 可按顺序拖入帧区。规则网格使用 SpriteFrames 编辑器的“从精灵表添加帧”，设置水平与垂直格数，按动作顺序选取格子。可按需要调整各帧权重。逐帧图中角色默认面向右，锚定脚底。
3. 新建使用 `scripts/visuals/unit_visual_clip.gd` 的 Resource，填写 `action`、`frames`、`animation`、`hit_frame`、`foot_anchor`。命中帧从 **0** 开始。普通攻击有前摇，图集须有至少一帧位于命中姿态之前；仅首帧就是击中的剪辑会回退。八帧剑士填 4、十六帧剑士填 8、十二帧弓手填 6。攻击按命中前、命中后两段映射，权重改变动作节奏，模型继续决定实际命中步。其他动作按 SpriteFrames 的帧率、帧权重与循环选项播放。
4. 将剪辑加入该单位外观的 `clips`，或将独立剪辑的资源路径填入 `clip_paths` 的相应动作项。在检查器调整 `scale_factor`、`foot_offset`，并用局部坐标设定 `weapon_anchor`、`effect_anchor`。可提供同名、同帧数、同尺寸的 `team_mask` 动画。只在队服或徽章区域绘制白色或灰度，其余透明。遮罩分别使用 `blue_tint` 和 `red_tint`，左右朝向同时镜像角色和锚点。
5. 移除某个动作的配置即可使用对应的程序姿态。缺帧、无效纹理、错误命中索引等情况同样走该动作的回退。使用独立剪辑路径，可以隔离意外丢失的单个素材。已有兵牌保持静态姿势。
6. 在开发预览中选择单位、动作与阵营，选择素材优先或强制矢量，并跳到命中点比较。最后在实际对局观察首次起手、受击、击空和暂停。

### 程序模板与未来适配

外观的 `template`、`amplitude`、`pose_times`、`hit_pose` 定义动作类型、幅度、程序关键姿态的相对时刻与命中姿态索引；`effect_color` 控制效果颜色。姿态时间严格递增。新增模板需为绘制器定义武器、身体或机械关节的局部曲线，在外观资源引用模板并设置姿态节奏。动作库支持 idle、walk、attack、hit、die、cast、skill、charge 和 fly。日后骨骼渲染器可复用相同的只读动作、进度、朝向和命中点；当前已接入的素材形式为程序绘制和 SpriteFrames。

## 独立技能与兵牌头像

在 `resources/visuals/units/<单位 ID>.tres` 的外观资源中，使用 `skill_visuals` 字典为技能 ID 新建或引用 `unit_skill_visual.gd` Resource。可分别挂入一个 `body_clip` 和一个 `effect_clip`。两种剪辑均使用 `unit_visual_clip.gd` 和加权 SpriteFrames。技能剪辑通过字典键匹配，选择自己的 `animation`；`hit_frame` 仅用于普通攻击。只给一种素材时，另一种仍用通用动作或程序效果。

| 单位 | F6 选单及配置键 |
| --- | --- |
| 神射手 | `piercing`（贯穿箭） |
| 魔剑士 | `cleave`（横扫） |
| 大魔导师 | `barrier`（自盾）、`storm`（风暴） |
| 精灵女王 | `blessing`（祝福）、`ward`（庇护） |
| 圣殿骑士 | `barrier`（自盾） |
| 雷霆巨人 | `chain`（连锁闪电） |
| 凤凰 | `rebirth`（涅槃） |
| 星辉魔炮 | `siege`（蓄能攻城） |
| 远古龙王 | `breath`（龙息） |
| 星辉女王 | `blessing`（祝福） |

世界剪辑的 `foot_anchor` 是纹理支点。以右向绘制素材，再在技能资源中选择锚点、方向和缩放。

- `anchor` 可用事件起点、事件终点、施法者脚底或路径中点。范围技能的事件起点与终点均在实际圆心；雷链逐段使用两个真实命中端点。
- `direction` 支持固定方向、按施法者镜像、沿路径旋转。沿路径用于范围圈时，起终点重合，按施法者朝向镜像。
- `offset` 在效果局部坐标按逻辑像素偏移；`scale` 分别缩放横纵轴。特效按帧图像素尺寸绘制，多段雷链每段各采样一份。
- 特效从真实事件起播放一次，时长来自帧率和帧权重。专属身体剪辑遇到普通攻击前后摇时排队，释放点和收势照常。施法者退场清除未播的身体动作；已经播出的场地效果仍按自身时长收尾。暂停冻结表现时钟，重开清空状态。
- 兵牌用外观资源的 `summon_portrait`，可填透明 PNG 或 AtlasTexture。按右向绘制，红方自动镜像，在兵牌和幼儿自动目标图中等比居中。空资源或损坏图集使用原程序形象。

F6 的动作选单包含具名技能、普通动作和标注“测试用”的试演入口。选择具名技能可同时查看身体剪辑与效果。选择“强制矢量绘制”可查两种回退。预览使用示例几何，实际冷却、目标、伤害与治疗仍在正式对局中验收。祭司治疗、普通火球及普攻附加状态继续使用普通攻击和原有反馈。

## 验证入口

- 在 Godot 4.7.2 打开 [开发预览场景](../scenes/dev/unit_animation_preview.tscn)，按 F6。选择单位、蓝红阵营与动作，调整速度或拖动时间线，点“查看命中点”。预览有自己的时钟。F5 运行正式游戏时仍从主菜单开始。
- 在正式对局观察补兵动作时，按 F5 进入“进入模式选择”→“本地双人”，关闭两侧自动召唤。开局先只购买一名剑士，等守军将其击败。两城仍有耐久时，分别回答两侧题目，再各点一张可购买的兵牌。核对实际扣费，观察新兵前进、起手、命中和收势。固定阵容的两种颜色及密阵逐步记录可用专项回归重现。[对阵复盘](reviews/phase-1b-matchups.md)
- 单批运行示例为 `godot --headless --path . --script res://tests/roster_timing_smoke.gd -- --batch=C`。省略批次参数即可验证三个时代的全部单位。素材、遮罩和时钟映射运行 `tests/visual_profile_smoke.gd`，开发场景运行 `tests/animation_preview_smoke.gd`，两者均使用相同的 headless 命令格式。
- 触屏上一眼能否辨认攻击方向、远程释放是否清楚、多人混战中动作是否可读，需在实际教室的大屏和正常观看距离验收。

Godot 实际渲染的预览与三时代的蓄力、命中、收势采样供审阅。[预览界面](reviews/starvein-1b-preview-contact.png) · [骑士时代](reviews/starvein-1b-poses-1.png) · [魔法时代](reviews/starvein-1b-poses-2.png) · [传奇时代](reviews/starvein-1b-poses-3.png)
