# 兵种能力与独立表现配置

## 给一个已有单位挂载、替换或移除能力

1. 在 Godot 文件系统打开 `resources/units/frost_mage.tres`，在检查器展开 **Abilities**。冰霜术士只有一个 `StarveinFrostOnHit` 子资源。持续时间 3 秒、移速倍率 0.75、普通攻击间隔倍率 1.2 均在这里。冰霜巨人引用同一脚本类型，使用自己的参数。
2. 在目标兵种的 **Abilities** 中添加元素，从 Resource 类型选择器选相应的 `Starvein…` 类，填写参数；也可将已有能力另存为外部 `.tres`，拖到其他单位的槽中。共享外部资源会让所有引用它的单位采用同一套参数；只想改一个兵种时先将子资源设为唯一。新开一局读取修改后的名册。
3. 替换能力时直接换槽中的 Resource。移除时删除整个数组元素。一个单位里每种能力 ID 唯一，空槽、重复、字段冲突、越界数值会在校验中报错。已迁移的生产资源只在子资源中保存该组参数。导入早期手写资源时，新定义优先，删除该定义会回到该文件仍显式保存的旧值；完成迁移应同时删掉同组旧值。不要把运行时解析出的名册另存成制作资源。
4. 能力沿用兵种已有的目标与动作契约。例如为治疗普攻配置治疗者角色，以友军为目标；启用了 AttackTiming 时选择 `PATIENT`。生命赞歌与森林庇护共用友军搜索范围及触发所需的最少人数。生命赞歌的治疗上限由 `blessing_limit` 配置，森林庇护和独立的星穹护盾使用所在兵种的 `support_limit`。普通范围沿用单位的地空掩码，横扫和火焰精灵的次级攻击沿用原地面目标规则。多个能力的数组顺序不决定生效顺序。
5. 修改后运行 `ability_definition_smoke.gd` 检查装配、数值和共享隔离，运行 `ability_parity_smoke.gd` 及对应兵种专项检查真实效果。对于以后另行批准的玩法改动，先审查逐步差异，再单独评审新期望值。[能力脚本](../scripts/combat/abilities/) · [数值及定义验收](../tests/ability_definition_smoke.gd) · [逐步回放](../tests/ability_parity_smoke.gd)

已有定义可直接复用。若以后批准全新的能力行为，应在独立 Resource 导出静态参数，在模拟中明确它位于普通命中、独立主动、受击或致命伤的哪一环。剩余冷却、层数和来源弱引用属于每个单位。涉及新画面时由结算代码发出事件，表现层决定怎样播放。现有的参数解析和兵种登记入口见[技术架构](TECHNICAL_ARCHITECTURE.md)。

## 给一个已有单位更换美术和动画

**已实现并经过测试。** 每个单位已有一份以稳定 ID 命名的外观资源。同一单位的各个动作可以分别提供原创素材。下面以剑士的八帧挥剑为例，其他单位同样从自己的外观资源开始。[剑士外观](../resources/visuals/units/swordsman.tres) · [全部 27 份外观](../resources/visuals/units) · [素材回归](../tests/visual_profile_smoke.gd)

1. 在 Godot 的 FileSystem 打开 `resources/visuals/units/swordsman.tres`，核对 `unit_id = swordsman`。准备面向右的原创透明 PNG 序列或一张网格图集，所有帧脚底位置一致。若要按阵营换色，再做一套只含白色或灰度衣料、徽章的透明遮罩。红方由渲染器镜像。[外观查找](../scripts/visuals/unit_animation.gd#L12) · [双阵营绘制](../scripts/visuals/unit_animation.gd#L111)
2. 新建 Godot 原生 `SpriteFrames`，创建名为 `attack` 的动画。序列帧按顺序拖入。图集用“从精灵表添加帧”，填行列数，依挥剑顺序选择格子。创建带 `unit_visual_clip.gd` 脚本的 Resource，保存为独立的 `.tres`。将 `action` 和 `animation` 均设为 `attack`，`frames` 指向该动画，`foot_anchor` 例如填 `(0.5, 1.0)` 表示底边中央。需要队色时将同名、同帧数、同尺寸的遮罩动画填入 `team_mask`。[剪辑字段与校验](../scripts/visuals/unit_visual_clip.gd#L5)
3. 把 `hit_frame` 填为第一次接触敌人的画面索引，从 0 计。剑士八帧示例的第 5 张图填 `4`，命中前至少有一张准备图。画面会随战斗时钟对齐这张图，保留单位原有起手、伤害和恢复时刻。攻速、伤害与攻击时序继续由战斗数据控制。[逐帧映射](../scripts/visuals/unit_visual_clip.gd#L51) · [剑士战斗配置](../resources/units/swordsman.tres)
4. 在剑士外观的 `clip_paths` 添加键 `attack`，值填上一步的完整 `res://` 剪辑路径。也可把剪辑直接放入 `clips`，同一动作优先采用其中有效的配置。调 `scale_factor` 和 `foot_offset` 对齐脚底，调 `weapon_anchor` 和 `effect_anchor` 对齐武器和特效。其他动作如 `idle`、`walk`、`hit`、`die` 可逐项添加。缺失或损坏的独立剪辑只使相应动作使用程序姿态。单帧队色遮罩无效时该帧仍绘制主图。[外观字段与加载顺序](../scripts/visuals/unit_visual_profile.gd#L5) · [动作键](../scripts/visuals/unit_animation.gd#L8)
5. 打开开发预览，按 F6，选“剑士”、动作和阵营。先选“优先正式素材”，点“查看命中点”，检查读数、脚底和刀锋，再切“强制矢量绘制”复核回退。切红方验证朝向与队色。按 F5 →“进入模式选择”→“本地双人”，分别出剑士，观察双方接敌、挥剑、受击、暂停与继续。[F6 预览场景](../scenes/dev/unit_animation_preview.tscn) · [战场与全部动作的验收方法](ANIMATION_SYSTEM.md#验证入口)

本入口替换战场单位的身体动作。兵牌目前另绘静态形象。独立技能特效由战斗信号触发，表现层读取事件，模型决定命中及伤害。设计新效果时应先确认已有动作键和事件能否表达所需画面。正式美术素材和幼儿在实体大屏上的辨识度仍待验收。[现有战斗事件订阅](../scripts/combat/battle_figures.gd#L48) · [兵牌形象](../scripts/combat/summon_dock.gd#L329)

## 给技能换特效

在对应的 `resources/visuals/units/<id>.tres` 中调整 `effect_anchor`、`effect_color` 和该动作的剪辑。独立技能名称由 `UnitAnimation.skill_action` 映射至动作，战场在 `BattleFigures._on_skill` 订阅。要替换风暴圆环、闪电路径等专属画法，改表现层相应的 `_on_cast`、`_on_spell_path` 或绘制分支，使用事件携带的位置、阵营、半径等数据。模型先决定哪些目标受到多少影响。独立技能已有事件键和效果模板见[战场绘制](../scripts/combat/battle_figures.gd)与[动作选择](../scripts/visuals/unit_animation.gd)。
