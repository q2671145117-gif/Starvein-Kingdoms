# 《双王国：星脉之战》技术架构

## 运行环境

工程使用 Godot 4.7.2 标准版、GDScript 和 GL Compatibility 渲染器。根目录的 `project.godot` 定义主场景、输入动作和自动加载节点。逻辑画布是 1920×1080，桌面默认窗口为 1280×720。采用 `canvas_items` 等比缩放，宽高比不同时留边。

## 可挂载能力与表现

每个制作期 `UnitStats` 可引用一组 `StarveinAbilityDefinition`。每个子类声明稳定 ID 和自己消费的导出参数。建局时 `Simulation._init` 解析名册；`Unit._init` 同样支持直接传入制作资源。带定义的单位会生成单独的有效配置，旧格式可直接沿用。所有调用方继续读取相同参数。既有配置检查范围、配套角色和目标约束，重复 ID 或参数冲突可由 `ability_errors()` 定位。单位引用、护盾余量、持续时间、弱来源、冷却与重生次数属于该单位的运行数据。[单位资源](../scripts/combat/unit_stats.gd) · [能力基类及各定义](../scripts/combat/abilities/) · [运行状态](../scripts/combat/unit_effects.gd)

战场保留原物理步和信号顺序。主动能力、普通攻击、附加伤害以及伤亡/治疗仍由模型的既有函数结算。表现层按单位 ID 取独立外观，由 `attack_impact`、`skill_performed`、`magic_cast` 等信号播放动作与特效。空数组兼容旧数据；没有独立技能的兵种可继续使用基础规则。[配置与更换美术](ABILITY_AUTHORING.md) · [逐席能力](ABILITY_INVENTORY.md) · [批次及回退](ABILITY_MODULARIZATION.md)

## 阶段 4B 军团掩护与回归验证

每个物理子步先按阵营筛选前排，再为每名单位求一次主动位移。后排只读取同层掩护、上一步主动速度、交战或受击状态。安静行军的等待上限为 1.5 秒；接敌后可在本步位移预算内回到已配置的掩护间距。位置误差小于等于一步行程时允许停步。快速单位沿用同层邻域绕行，伤害与治疗继续在移动和实体分离结束后判定。[行军](../scripts/combat/simulation.gd) · [侧向绕行](../scripts/combat/local_formation.gd)

能力等价测试在同一套生产能力实现上运行两次。第一轮通过仅用于测试的历史移动夹具逐步核对原始 SHA-256；第二轮使用正式军团移动，核对真实能力触发、暂停、死亡与结算，输出全状态首次差异。复核军团站位可运行下方三个 formation/flank 脚本。原版、旧候选和本候选的固定条件见验收记录。[历史移动夹具](../tests/fixtures/ability_parity_movement_7495f1a.gd) · [混战复核](reviews/phase-4b-cover.md)

项目方已接受 `db27fd0` 的协同行为和固定对阵结果。阶段 4B 验收时，30 个 headless 脚本正常退出，5,867 项断言通过、0 项失败。能力回放隔离用例继续逐步核对阶段四原始记录，覆盖冰霜与生命周期 540 步、全名册 660 步。[回放测试](../tests/ability_parity_smoke.gd)

后续复测沿用同一口径。掩护率取 120 人固定开局前 6 秒的站位样本，增援落空率取整场普通攻击和治疗的有效与落空释放。满员模型性能取前 84 个物理步、6 次运行的单步 P95 中位数，另在目标 Windows 一体机测绘制帧率。[采样方法与历史数据](reviews/phase-4b-cover.md)

## 阶段五美术接入检查

阶段五的 27 份单位外观按动作读取 SpriteFrames。独立技能可在同一份外观里按事件 ID 分别挂角色剪辑和世界特效。模型用 `skill_performed` 公布技能动作，用 `skill_effect` 为每个圈或路径段提供施法者和真实端点。原范围、路径和贯穿信号继续供既有观察者使用。世界效果随事件开始。遇到普通攻击前摇或后摇，角色专属技能剪辑等身体动作空闲再从首帧播放，保持普通攻击的命中姿势。F6 使用同一份素材选择和绘制逻辑。三时代兵牌的正式插画另见下文。[素材配置](ANIMATION_SYSTEM.md#独立技能与兵牌头像) · [战场绘制](../scripts/combat/battle_figures.gd)

## 战斗画面的可见范围

在 1920×1080 逻辑坐标中，顶栏占 y=0–64，战场可见范围为 y=64–730。战场原点在屏幕 y=−58，中央为连续草地。答题区从 y=732 起，召唤区从 y=860 起。城堡耐久与时代经验并排展示，备战和暂停提示使用顶栏下方的中央位置。

双人题卡各占 952×128，三枚答案按钮各为 136×106。每方召唤区左端为星晶和人口，右侧沿一条横排显示当前时代的兵牌。卡槽高度为 206，水平斜切为 30，水平相邻边间隔为 3，单位为逻辑像素。双方均为九席时，各席的水平有效触宽约为 90.6。任意一方为传奇时代时，两侧触宽均为 81.2，另一方有九席时保留末端余量。[战斗场景](../scenes/combat/kingdom_battle.tscn) · [兵牌布局](../scripts/combat/summon_dock.gd) · [战场角色显示倍率](ANIMATION_SYSTEM.md)

战场地面坐标统一由 `battlefield_projection.gd` 转成 BattleView 本地坐标。x 保持世界值，局部 y 为 `552 + 1.20 × (世界 y − 590)`，再加场景偏移 −58 得到屏幕位置。两座城门之间的可通行范围由模拟管理。画面中的地面跨度为 1470×300，飞行抬升、脚锚、武器和受击点在投影后的身体坐标上计算。人物按原宽高比取样，兵牌和 F6 仍使用各自的本地画布。[地面投影](../scripts/visuals/battlefield_projection.gd) · [单位与特效](../scripts/combat/battle_figures.gd)

正式全景按覆盖战场的最小等比倍率绘制。两方共用三套城堡的原画坐标，红方镜像。在 1920×1080 下，骑士、魔法、传奇三座建筑的完整画幅宽分别约 799、813、848，战场裁切后单侧可见横向范围约为 515、528、572。门槛仍显示于屏幕 x=230／1690、y≈516。守军取本时代可见的塔台，在途箭取发射时代的弓口和当前目标身体点，飞行进度继续读取模型。城门受击标记落在门洞低处。局部耐久条和提示使用画内锚点，顶栏继续显示两城的准确耐久。[地景](../scripts/combat/kingdom_landscape.gd) · [城堡定位](../scripts/visuals/castle_visual_layout.gd) · [城防箭](../scripts/combat/castle_defense_view.gd)

城门前的绘制落脚点以三个时代的最大墙脚范围为基准，再在向内场的 96 个逻辑像素内平滑恢复浅盆地投影。三时代共用这段投影，城堡进化时地面脚点保持连续。出门轨迹、单位阴影、在途箭的视觉落点及城门前的绘制顺序共用画面坐标。城堡碰撞边线、士兵落位、命中和飞行结算依旧读取原模型坐标。[城门前绘制和出兵](../scripts/combat/battle_figures.gd)

正式静态绘制按稳定 ID 接入战场，各外观配置维护自己的尺寸和锚点，悬浮偏移只进入绘制和效果坐标。兵牌同样使用兵种 ID，独立加载 UI 立绘并随本方时代切为九席或十席。无极剑仙按传奇英雄的现有门禁付费入场。教师设置按稳定 ID 读写。[正式静态资源](ART_BIBLE_PHASE_6B.md)


## 6E-0 样板动作采样

只有三份外观配置挂接 `pilot_motion`。战场与 F6 共用 `UnitAnimation.draw_actor`。正式素材优先模式选择可用的专属剪辑，再尝试当前正式立绘的动作脚本。脚本取不到匹配图像时仍可回到原立绘。F6 另有「静态定稿对照」和旧素材检查入口。兵牌继续读取静态立绘。[动作接入](ANIMATION_SYSTEM.md#6e-0-原画动作候选)

每个战斗个体仅保存动作时间、实际行军相位与短时反馈状态；纹理与已经采样的姿态网格按角色共享。行军相位累加本步沿自主移动方向的净位移，并限制在该步自主移动预算内。完整左右脚循环距离取自外观资源，剑士 56 世界像素、魔法师 71。沿朝向后撤时反向采样，挤压造成的额外位移不会让步态快进。命中采样直接读取模拟的普攻进度、有效释放或飞剑落点。死亡身体进入既有淡出列表，人口由原移除事件释放。战场的 `Figures.effect_quality` 控制装饰纹理层数。即使处于低档，每一柄真实在途的剑仍然显示。[表现层](../scripts/combat/battle_figures.gd) · [制作及分档说明](ART_ANIMATION_PILOTS_6E.md)

## 6E-1 骑士时代动作接入

战场及 F6 继续通过 `UnitAnimation` 采样。动作配置描述实际绘画中的肩、手、弓弦、车轴、马蹄和武器锚点，模型仍在物理步自行结算。`weapon_point` 使用本单位的局部握持或释放位置，落空时不会创建命中特效。待机、行军、骑乘、受击、退场都读取各单位自己的外观配置；骑乘攻击允许马蹄读取行距相位，同时枪杆读取模拟攻击进度。单独的技能帧图优先于纹理绘制器。F6 可使用原画之外的动作取景边界。[表现入口](../scripts/visuals/unit_animation.gd) · [战场绘制](../scripts/combat/battle_figures.gd) · [动作配置](../resources/visuals/knight_age)

皇家骑士长的护卫纹样按存活同侧来源、距离和物理减伤上限筛选，画在受保护友军的脚边。同一名受益者只取最强来源，不给队长显示自身的光环。神射手的独立视觉取自 `skill_effect(piercing)` 的实际路径。原图局部和透明特效用于所有八位单位，已导入的红方纹理随既有朝向矩阵镜像。运行时实测、回归及缺图需求见[本批审片资料](reviews/phase-6e-1/README.md)。

## 6E-2 魔法时代动作接入

八种外观各引用自己的动作脚本。各学派分别保存本色原画网格、武器和效果纹理，按真实姿态和局部武器锚点取样。艺术家可以单独替换一个技能的 SpriteFrames。已登记的施法姿势由 `draw_named_actor` 接收技能名与独立播放时间；同一步发动两种技能时，两种效果立即出现在模型通知的位置，身体在当前普通攻击收势后依次演出。F6 的独立效果层承载预览缩放与位移，技能贴图可在自己的局部坐标内绘制。 [动作读取接口](../scripts/visuals/unit_animation.gd) · [预览画布](../scripts/dev/preview_canvas.gd)

正式战场绘制队列中的角色数达到 96 时，八种新角色改用内部顶点较少的身体贴图网格。人数低于 80 时恢复普通精度，退场中仍然可见的角色计入队列。两档独立缓存同一动作的姿态，完整使用同一张正式纹理、相同攻击采样和武器锚点。F6、兵牌及普通小规模交战保留原画精度。精度选择只作用于绘制该场战斗的画布。[密阵显示配置](../scripts/visuals/magic_age/crowd_detail.gd) · [帧时和双人输入测量](reviews/phase-6e-2/performance.md)

普通攻击、附加状态和净治疗具有不同的取样来源。只在魔剑士发出实际 `cleave` 时显示范围剑气。冰霜受击点由 `attacked` 决定，持续结霜使用敌人身上已接受的减速计时。燃烧、庇护与屏障读取各自剩余时间。恢复花瓣跟随 `health_restored` 的实际病人，目标死亡或涅槃即结束。该信号合并同一步同一人的净恢复量，画面不会为每个可能的治疗者再增加一份目标特效。 [战场表现](../scripts/combat/battle_figures.gd) · [反馈回归](../tests/magic_feedback_smoke.gd)


## 6E-3 传奇技能的表现事件

近战接触、减速、连锁的各段端点、冲锋加成、涅槃、攻城蓄能、龙息扇形和星神祝福沿用模拟的原有事件。绘制层将武器局部坐标经过蓝红朝向、单位脚锚和战场投影，取得实际画面中的出手点。神谕天卫使用同一姿态计算画中枪尖和枪芒起点。释放后保留当次枪杆的方向，下一次起手重新取样。龙息从本角色的龙口沿释放时锁定的方向与长度绘制。普通攻击前摇和吐息同一步触发时，使用实际正在显示的颈部姿态逐步采样嘴唇；已发出的短暂余辉在死亡时留在最后的位置淡出。[画面采样](../scripts/visuals/unit_animation.gd) · [战场事件与锚点](../scripts/combat/battle_figures.gd)

星神的祝福区域由原有 `skill_effect` 公布。新增只读通知 `blessing_shield_applied(caster, recipient)`，在既有的护盾应用函数返回成功时发出，允许绘制层区分获得治疗与实际获盾的人。较强护盾拒绝覆盖时没有新的星神盾纹。神凰每次召唤的第一次致命命中立即进入新生命周期，之后的短暂太阳神火特效随存活神凰移动。新生命周期结束或重新开局即移除残留特效。装饰与技能纹理读取暂停感知的表现时钟。[祝福结算](../scripts/combat/magic_abilities.gd) · [专项验证](../tests/legend_feedback_smoke.gd)


### 传奇飞行角色的密阵绘制

三种飞行生物按动作与姿态缓存已变形的原画网格。密阵分支复用现有 96/80 人数阈值，读取各部件离线生成的透明区三角形掩码，压缩未引用顶点。原有普通、近景和武器位置使用精细版本。角色朝向、图像比例、地面投影和世界坐标独立于这次显示精度切换。[飞行网格与缓存](../scripts/visuals/legendary_age/sky_motion.gd) · [原画核查](reviews/phase-6e-3/sky-art.md)

## 无极剑仙的飞剑与结算

- 三个制作资源分别记录御剑术的飞行速度和剑意上限、阵的轮次和伤害、护体的生命阈值和吸收量。单位在部署时创建独立的剑意、施法进度、技能冷却和护盾触发记录。[剑仙数据](../resources/units/wuji_sword_immortal.tres) · [个体状态](../scripts/combat/wuji_sword_state.gd)
- 普攻沿用释放型攻击时钟，在周期 25% 处核对原目标与射程并发剑，55% 处结束收势。飞剑按发射时的距离、760 px/s 和最短 0.12 秒确定飞行时间。已发射的飞剑跟随同一有效目标，目标在途离场或涅槃时失效，发射者阵亡后在途飞剑仍可到达。阵亡剑仙不再积累剑意。每物理步先更新位置，再推进已释放的飞剑，单位伤害与其他来源一起结算。动画读取出手进度，命中反馈订阅实际到达事件。[物理步与受击结算](../scripts/combat/simulation.gd) · [投射物与分波](../scripts/combat/wuji_sword_flight.gd)
- 满六层且有射程内敌兵时锁定其地面投影。按 0.0、0.6、1.2 秒发送三轮，每轮重新按距阵心的距离、单位序号和轮转顺序将四柄剑分给有效敌兵。只剩一个目标时可以集中四柄；整轮无人时飞剑落空。场上可以同时存在双方的独立剑阵。施法至 1.8 秒结束并进入 12 秒冷却。普攻沿用自己的时钟，阵中飞剑不产生剑意。
- 战场按原画的局部坐标点亮六柄剑身。飞剑轨迹、着点和目标阵圈均取自模型，暂停时一起冻结。F6 中选择 `sword_array`（万剑归宗）或 `sword_guard`（剑气护体）可单独预览。正式人物序列帧与可拆分的背剑美术仍待提供。[剑位与锚点](../resources/visuals/units/wuji_sword_immortal.tres) · [程序化特效](../scripts/visuals/wuji_sword_view.gd) · [专项测试](../tests/wuji_sword_smoke.gd)

## 场景与资源

| 入口或组件 | 职责 |
| --- | --- |
| `scenes/ui/main_menu.tscn` | 默认启动场景，支持进入模式选择和退出程序。 |
| `scenes/ui/mode_select.tscn` | 提供单人对战、本地双人、教师设置和输入测试入口。 |
| `scenes/battlefield/test_battlefield.tscn` | 显示测试地图、指针坐标和返回按钮。 |
| `scripts/ui/` | 两个菜单控制器处理按钮与焦点。星图脚本通过 Godot 2D 绘图生成菜单背景。 |
| `scripts/battlefield/` | 场景控制器接收输入。地形控件绘制等高线和标记。 |
| `scripts/input/input_router.gd` | 常驻节点 `InputRouter` 归一化指针事件，并分发表意为“返回”的输入动作。 |
| `resources/ui/interface.tres` | 场景共享的原生 Theme，包括标题、按钮状态和键盘焦点样式。 |
| `assets/fonts/` | 随工程分发的简体中文字体子集、导入设置和 OFL 许可。新增界面文字时检查字形覆盖。 |
| `scenes/combat/kingdom_battle.tscn` | 对战控制器连接模拟、城堡、士兵表现、召唤面板与胜负提示。 |
| `scripts/combat/` | 战斗模拟、单位与配置类型、场景控制器、召唤面板及可替换的角色和地形绘制。 |
| `resources/units/`、`resources/combat/` | 28 个作战单位及双方共用的经济、经验、城防参数。 |
| `tests/classroom_smoke.gd` | 检查可配置备战、战斗倍率、自动召唤及储备、冷却、锁定、提醒、暂停和重开。 |
| `tests/progression_smoke.gd` | 验证经验来源、两档过渡门槛、锁定与解锁、AI、触控及教师配置。 |
| `scripts/combat/legendary_abilities.gd` | 连锁技能按上一次命中点跳转，锥形龙息按几何范围截取实际敌军。雷链接收逐跳端点，龙息表现接收起点、方向、长度和半角。 |
| `tests/legendary_units_smoke.gd` | 校验 27 种单位的人机购买、传奇技能、英雄限制和电脑战术选择。 |
| `tests/legendary_matchups_sim.gd` | 复用镜像阵型的等预算野战，对照兵种组合并测量三时代持续增援的模型耗时。 |
| `tests/magic_units_smoke.gd` | 验证魔法时代六种新增单位、地空命中、时限状态与英雄技能。 |
| `tests/magic_transition_smoke.gd` | 验证各方自动进化、跨时代经验衔接、旧兵协战、自动目标迁移、人口释放、电脑跨代和地空目标。 |
| `tests/progression_balance_sim.gd` | 固定种子比较答题节奏、经验来源、时代差和先手效应。 |
| `tests/open_battlefield_smoke.gd` | 验证中央通行、旧资源机制已移除、收入结算及旧教师配置兼容。 |
| `tests/match_tempo_sim.gd` | 以固定答题输入运行本地双人及三档电脑对战，报告收入、出兵、升级时间和对局节奏。 |
| `tests/quiz_economy_sim.gd` | 用固定种子模拟五种答题行为，记录星晶收入、正确率和已付费出兵数。 |
| `tests/roster_smoke.gd` | 检查护卫与站位、分型伤害、治疗、攻城、等预算对战、80 个单位的推进及电脑购买。 |
| `tests/combat_smoke.gd` | 两侧召唤、寻敌交战、城堡胜负和完整重开等回归验收。 |
| `tests/smoke.gd` | 通过原生视口输入驱动场景切换和战场交互。 |

场景视图使用 Control 节点。主菜单进入模式选择后，默认选中单人对战。也可以进入原有测试地图。两个战场均可返回模式选择。每次切换由 SceneTree 加载目标场景，当前界面的信号连接随实例释放。战场标记属于单次场景实例。

## 输入接口

菜单使用 Godot Button 的焦点与内置 UI 动作，支持鼠标、Tab、方向键和 Enter。模式页与战场通过 Input Map 中的 `game_back` 处理 Esc。输入路由器在 GUI 处理之后接受指针按下，只跟踪从可交互背景开始的手势。已开始的手势即使移到按钮上也能结束。程序失焦、切换场景或系统取消时清理相关指针。

| 信号 | 参数与约定 |
| --- | --- |
| `pointer_pressed(id, position)` | 鼠标左键编号为 -1，触点沿用 Godot 的独立 index。 |
| `pointer_moved(id, position)` | 活跃指针移动，position 是视口坐标。 |
| `pointer_released(id, position)` | 单个指针正常释放。 |
| `pointer_canceled(id)` | 单个指针取消；接收者可清理该手势。 |
| `back_requested()` | 请求当前界面退回上一级。 |

为兼容原生按钮，开启触屏模拟鼠标。路由器过滤引擎生成的模拟设备事件，避免战场重复响应。输入测试场将视口坐标转换为地形控件的局部坐标，更新一个标记与 X/Y 读数。多个触点均可发出事件，标记显示最近一次按下或拖动的位置。

## 城堡对战

`kingdom_battle.gd` 为每局创建一个 `simulation.gd` 实例，物理帧推进模拟时间。人类玩家通过 `summon(side, kind)` 直接召唤。手动、自动和电脑召唤统一验证开局状态、阵营可用兵种、时代要求、兵种冷却、余额及数量上限，验证成功后一次扣费、出兵及开始冷却。仅自动召唤调用会传入最低储备，其他购买可以使用全部余额。模型使用对局时钟和每方各兵种独立的就绪时刻。

各 `resources/units/*.tres` 分别配置角色类型、生命、伤害种类、间隔、射程、速度、价格、物理减伤、范围半径、治疗量、后排距离、攻城倍率、召唤冷却、所属时代、人口占用和击败经验分类。双方使用相同的资源。具体首轮数值见[本阶段已确认的战斗设计](GDD_V1.0.md#基础兵种)。

每个物理步先以同一组单位位置决定目标与移动意图。近战和攻城单位接近敌军，远程根据射程后撤或在附近盾骑士身后推进。祭司按治疗距离与受伤程度选择友方目标。移动后通过横向排序缩小碰撞候选范围，用实际二维距离分离相交的身体。单位的 `layer` 和 `target_mask` 区分地面与空中，选敌、范围与贯穿命中均检查目标掩码。空地单位可在地面投影上交错。飞行单位视点向上偏移，城防箭矢、受击与阵亡反馈使用对应高度。

行动在移动后重新核对距离。有效攻击先按伤害种类计算每次命中的减免，再同时应用到单位。生命使用浮点数，10 点物理伤害命中盾骑士实扣 7.5 点。法术按目标周围的实际距离筛选敌军。治疗只施加给该步伤害结算后仍存活的友军。攻城使用攻击者配置的倍率。移动士兵的基础攻击、贯穿、治疗与震纹表现使用该步已判定的结果。城堡弓箭单独模拟飞行，命中时结算。

双方城堡初始 300 耐久，双方默认各 4 颗星晶。人类玩家首次答对默认获得 1 颗，纠错成功默认获得 1 颗。人类余额可以积累超过 10 颗。电脑的常规收入在 10 颗时停止。人类开局后的星晶收入来自答题，电脑基础收入仍由其对手控制器管理。兵牌按余额亮起或变暗，点击余额不足的兵牌会提示答题获得星晶。

### 移动单位攻击时钟与动画采样

- 27 种移动单位的 `UnitStats.attack_timing` 配置同一个战斗时钟，普通攻击或治疗在各自的命中点结算。空配置仍支持旧的就绪即行动入口。每个单位的外观单独引用逐动作的矢量或 SpriteFrames 配置。完整的时序表和编辑器接入步骤见[动画系统开发文档](ANIMATION_SYSTEM.md)。
- 每个物理子步从全部单位的主动位移和该步时长求出 `voluntary_velocity`，然后执行碰撞分离。剑士接近后撤目标时可以缩短原有停步距离，仍朝目标的实际位置移动。普攻就绪且目标在原射程内时，按本步目标速度估计其命中时的位置，限制在战场边界内。估算时长为本次普攻周期 × 命中比例 × 当前冰霜间隔倍率。预计仍在原射程内才起手。预测坐标只在起手检查时使用，后续每步按原目标的实际位置验证。城门沿用原有距离判断。[追近与起手](../scripts/combat/simulation.gd) · [换向和场边验证](../tests/attack_timing_smoke.gd)
- 起手记录单位实例、攻击序号、原目标的弱引用或敌方城门，以及本次的标准周期。原有 `cooldown` 每步按 `delta / frost_interval` 递减一次。`attack_progress()` 从剩余冷却计算 0–1 进度。后摇结束后恢复移动，周期到期的同一步可以再次起手。接触攻击每步在移动和避让后核查原目标，首次越界即丢弃引用。远程和治疗在释放点核对射程，治疗另查同队、存活与缺血。命中经过既有伤害减免、同一步伤亡和城堡结算。[单位状态](../scripts/combat/unit.gd) · [模拟结算](../scripts/combat/simulation.gd)
- 表现可读取 `is_attacking()`、`attack_phase`、`attack_cycle`、`attack_progress()`、`attack_result` 与资源的命中比例。模拟事件是 `attack_started(unit, sequence)`、`attack_impact(unit, sequence, did_hit)`、`attack_finished(unit, sequence, cancelled)`。序号属于单个实例。起手时结果为 PENDING，命中点后为 HIT 或 MISS，清除状态后回到 IDLE。对单位的伤害在命中事件所在的模拟步统一扣血。有效普通攻击沿用一次 `attacked` 反馈，落空只发布 `attack_impact(..., false)`。
- 矢量样板按局部时刻 `[0, 6, 12, 16, 18, 24, 33, 39]` 对八个姿态插值，脚底和碰撞位置由模拟提供。兵牌默认取准备姿态。各单位可在 `resources/visuals/units/` 引用动作剪辑，以独立命中帧映射到同一模拟钟。战场及开发预览共用只读绘制入口。[动画控制层](../scripts/visuals/unit_animation.gd) · [单位外观配置](../scripts/visuals/unit_visual_profile.gd) · [原生素材剪辑](../scripts/visuals/unit_visual_clip.gd)
- 独立技能生效时模型发布 `skill_performed(unit, action)`。有效治疗在伤害与生命上限结算后发布 `health_restored(patient, amount)`，用于实际回血反馈。最终死亡时发布 `unit_removed(unit)`，用以结束活动身姿并播放死亡效果。既有 `magic_cast`、`spell_path`、`piercing_fired` 与 `defeated` 仍提供相应战场位置和效果。城堡羽箭由独立防御组件结算。

### 通用能力、英雄与城堡防御

`unit_stats.gd` 定义伤害类型、地空层、角色、重型经验分类及大型、骑兵、重甲、攻城、英雄标签。可叠加的行为由资源中的能力参数开启。`combat_abilities.gd` 根据在场实体查询光环和有界直线命中。物理伤害依次结算命中倍率、目标基础减伤加最强有效友军光环（合计最高 65%）、穿甲。魔法按原值命中。冲锋记录单位自身产生且碰撞分离后真正实现的前进距离。贯穿箭在射程和城门之间按实际相交距离排序、去重并截取目标上限。

英雄和普通兵共用 `_pay_and_spawn`。实例从活跃军队中移除时，英雄重新获得完整召唤冷却，光环随实体立即失效。每个英雄实例保存自己的技能时钟，军队名额和钱包仍由阵营管理。兵牌由资源的 `minimum_age` 与 `is_hero()` 分到各自席位。触点按手指编号持有按下的控件，抬手时再次验证，过滤主指产生的模拟鼠标事件。

`castle_defense.gd` 持有每边两个守军时钟及飞行中的箭。以城门线段为圆角防区的基准，按距离与出生序列选择最近的合法敌人。箭记录发射时代、当时的伤害和目标身份，命中时参加与士兵相同的伤害和死亡结算。`castle_defense_view.gd` 绘制城头守军、时代色与箭矢。备战和暂停不推进这套时钟，结算清除在途箭，重开新建守军组件。

### 魔法技能与状态

单位资源保存普通攻击、独立技能参数、地空掩码以及同价兵牌的席位顺序。`unit_effects.gd` 把迟缓、灼烧节拍、屏障、自然庇护以及各单位的技能就绪时刻保存在各单位实例中。`magic_abilities.gd` 选择合法目标，将攻击及治疗计入本物理步的统一结算。灼烧对来源使用弱引用。叠加的物理与魔法攻击按种类计算护甲后汇总，再经临时减伤和护盾扣除。守军伤害统计按本次实际扣除的生命及其伤害份额计算。

同一物理步先移动和避让，记录在射程内交战的单位，再决定技能、普攻、伤亡和治疗。两秒内曾受击或仍在交战的单位可触发女王庇护。视觉层监听 `attacked`、`magic_cast` 和单位状态，显示冰晶、火球、范围环与屏障。所有数值判定在无图形的模拟中也会运行。

传奇兵种复用既有的护盾、治疗、冲锋和迟缓结算。目标掩码约束普攻和每次技能命中。雷电记录已命中的个体并逐跳选取最近目标，龙息按实际朝向、扇角、距离和人数筛选；模型用 `skill_effect` 发布成立的技能几何。凤凰先尝试一次涅槃，继续沿用原个体与人口；统一伤亡结算此时清除旧生命的状态、未结算治疗及仍在途的城防箭。已经到达的箭照常参与该步伤害。独立施盾在护盾覆盖成功后才写入冷却并发出技能事件。第二次致命伤才触发移除、人口释放和击败经验。图形层不参与技能的命中或结算。

### 数学答题、教师设置与电脑对手

- 在 1920×1080 逻辑画布上，战场可见范围为 y=64–730。常驻答题区从 y=732 开始，召唤区从 y=860 开始。星晶和人口旁的当代兵牌分为两行。单人答题区横跨整行，双人按蓝左红右平分。算式和选项使用 64 像素字号，较长的组合题按可用宽度适配。每个数字按钮高 106 逻辑像素。
- 开局、重开和完成当前题时，场景向模型发起取题。各方题目记录独立题号、答错次数和允许重试的对局时刻。模型验证阵营、题号、选项和锁定时刻。第一次错答保留原题和余额，默认锁 5 秒。开启提示时显示代表已知数量的圆点。第二次错答即注销题号，并按本方对局时钟展示正确答案（默认 1.2 秒）后换题。只要答对，模型先注销题号，然后结算首次正确奖励或纠错奖励。新题立即可操作，绿色结算文字与新题并行展示。触控记录按下时的题号及选项，抬手时仅提交对应题号，避免仍按着上一题的触点提交到新题。
- `scripts/math/question_bank.gd` 按教师指定的难度轮换题型。小班涵盖数点、数字匹配和比较，中班涵盖 10 以内加减与分解，大班涵盖 20 以内加减、规律和数量组合。六类加减式均将运算放在等号左侧，三个数字选项打乱排列。题库尽量避开最近八道原题。有效答题没有时限。
- 作答和纠错期间，另一方的输入及战斗时钟照常运行。手动暂停冻结纠错倒计时、正确答案展示、作答及召唤输入与正确反馈，继续后恢复。结算时锁定双方题目。
- 教师设置存于 `user://teacher_settings.cfg`，支持数学难度、电脑难度、起始星晶、星晶获取速度、城堡防御与时代进化开关、备战时长、数字提示及平台中文朗读。默认中班题、普通电脑、开局 4、奖励 1、开启提示和时代进化、关闭朗读。读取时仅解析受支持字段，缺项采用默认值。重新保存教师档案时，旧 `[teacher]` 和 `[preschool]` 段中的 `spring_enabled` 键会从文件移除。两套档案的其他值按各自现有规则加载和保存。
- 单人模式由蓝方答题，红方通过 `computer_opponent.gd` 管理自己的收入与出兵。活跃经济档下，简单、普通、困难分别每 12、6、4 秒得到 1 颗，最多同时维持 3、5、7 个单位。收入速度随教师奖励适度变化，简单档的最高收入速度为基准值，默认延后到第 20 秒才首次出兵。各难度轮换可用兵种，保留购买英雄的储蓄机会。普通与困难的部分购买根据场上可见的骑兵、大型或重甲敌人选择长枪兵、重弩手等反制单位。所有购买使用实际库存扣费。双人模式双方均通过各自题卡取得星晶。

暂停会冻结模拟、收入、冷却和战斗动画。城堡耐久归零时锁定胜负。双方士兵同归于尽且城堡仍在时，双方可以继续召唤。重开清空单位、出生序列、计时器、受击与星光效果、待答题、奖励动画、电脑时钟和结算面板，恢复初始城堡和余额。地景、城堡与人物分别由表现节点绘制，素材通过模拟的位置、时代、伤害和击败事件驱动。

### 教师对局配置与提醒

`GameSettings.make_match_rules()` 为每局创建 `BattleRules` 副本，使用教师页面的数学难度、电脑难度、开局星晶及首次答对奖励。默认配置集中在 `resources/combat/battle_rules.tres`。按需编辑其中的 `auto_crystal_reserve`、`first_error_lock_seconds`、`retry_correct_reward`、`ai_income_seconds` 与 `ai_easy_recruit_delay`。配置中的 `question_forms` 是题型开关，0 使用各难度的默认题型组合。单位的召唤冷却默认来自各兵种资源，也可在 `summon_cooldown_overrides` 用兵种 ID 单独覆盖。以 `locked_unit_ids` 配置暂不可用的兵种。

对局默认使用标准预设。将 `assist_preset` 设为 0 可使用新手预设，1 是标准，2 是挑战，3 是幼儿。标准与挑战的初始自动召唤由各自的布尔开关决定。战斗规则同时提供 `castle_health`、`movement_scale`、`attack_interval_scale`、`preparation_seconds`、`army_limit` 和 `reminders_enabled`。倍率只在运行时应用一次，保留原始兵种资源。祭司治疗间隔独立于攻击倍率。

备战按对局时钟流逝，部队先在各自城门前避让集结。到时后进入不限时的正式战斗。危险提醒及空闲提醒按各方的对局时钟限频，通过面板、血条和兵牌提示。场景信号 `reminder_voice_requested(side, text)` 提供中文播报接入点。

### 经验与时代

`simulation.gd` 按阵营累计经验，发出 `experience_gained(side, amount, source)`。已被接受的答题结果按质量结算，遇到过期题号或重复提交直接拒绝。战斗先汇总同一物理步的伤害，存活目标从战斗名单移除时只为敌对阵营加一次经验。单位资源通过 `experience_class` 选择普通或重型的规则奖励，`defeat_experience` 可单独覆盖。

`BattleRules` 管理数学经验、击败分类、时代阈值、电脑模拟学习及两方的发展时钟。所有经验经 `_gain_experience` 结算。事件来源分为学习（`math`、`learning_bonus`、`study`）、军事（`summon`、`combat`）和发展（`growth`）。备战时允许学习和付费召唤获得经验，发展时钟只使用有效正式战斗时间。默认阈值为 0、50、150。每次发放经验和每个有效模拟步都通过 `sync_progression` 核对累计值，已达标的阵营可逐级直接到达传奇。逐级达标时先更换当代自动目标及电脑阵容，再发出一次 `age_advanced(side, from_age, to_age)`。场景提供 `age_voice_requested(side, text)` 和 `age_sound_requested(side, age)` 接口。

`is_unlocked` 校验单位所属时代与本方当前时代相同。`evolution_enabled` 关闭时经验继续累计，双方维持骑士阵容。自动召唤从 `auto_successors` 查找前一目标的对应单位，若配置的继任单位被禁用，则选择当代可用且最便宜的普通兵。全部禁用时关闭自动召唤。

`population_used` 按本方在场存活单位的 `population_cost` 求和，城堡组件独立于部队名单。`population_limits_by_age` 可覆盖该时代的 `army_limit`，电脑另受难度上限约束。三种购买入口共用 `can_summon` 及 `_pay_and_spawn`，验证失败保留余额和冷却。

### 中央通行与阵营收入

两城之间的地形绘制、活动边界和单位碰撞分离沿用原有坐标。中央和其他草地共用寻敌、按敌军或城门推进及避让规则。模拟按实际命中、付费召唤和学习事件推进阵营状态。电脑的反制选兵仍以己方可购阵容、库存、冷却及场上敌军为依据。[模拟](../scripts/combat/simulation.gd) · [地景绘制](../scripts/combat/kingdom_landscape.gd) · [电脑对手](../scripts/combat/computer_opponent.gd)

### 教师预设与回归入口

教师页支持 0、15、30、45、60 秒备战和自定义整数 0 至 120 秒。默认 30 秒，修改或恢复默认后点击保存，在进入新局时复制预设。高级参数由 `resources/combat/battle_rules.tres` 管理，守军的独立攻击间隔和发展时钟都不使用士兵攻击倍率。

### 幼儿教学界面与统计

- `scripts/settings/game_settings.gd` 读取旧 `[teacher]` 段，新 `[preschool]` 段单独保存幼儿设置。`teacher_settings.gd` 在内存中暂存两套表单，点击保存才写入 `user://teacher_settings.cfg`。每局复制规则，重开使用该局的规则副本。
- `BattleRules.first_error_lock_seconds`、`answer_reveal_seconds` 分别约束至 0–60、0.2–5 秒。非法格式或非有限值回到 5、1.2 秒。两个期限使用已有对局时钟，暂停冻结。难度的整数及 `question_bank.gd` 的生成器保持兼容。
- `summon_dock.gd` 从原购买条件取得余额、人口、冷却和在场英雄，按实际限制显示对应状态。自动召唤的启用和目标来自教师预设。答案键为 136×106 逻辑像素，幼儿听题键为 96×60。左右区域按触点编号配对按下与释放，题号与所按按钮均需匹配。滑出、失焦、暂停或更换题号会取消有关按压，触控合成的鼠标事件在对应区域被消费。真实鼠标仍可操作。
- `scripts/ui/play_guide.gd` 各绑定一名人类玩家，透明控件忽略触控与焦点。它监听真实出兵与已结算的答题奖励，分步勾勒现有按钮或经验条，等待较久时收起；危险提醒优先，与暂停同步。战斗场景转发 `guide_voice_requested(side, text)`，每侧每步发一次。现有听题沿用系统中文语音。
- `Simulation.teaching_summary(side)` 汇总首次有效作答的题数、首答正确、纠错成功、最终正确、首答百分比、购买数和最高时代。无作答时百分比为 -1，显示层将其转成「未答题」。`match_results.gd` 按模拟的 `winner` 选择可见王国容器。单方胜利时仅胜方卡参与水平布局，平局恢复双卡。统计开关仅控制各可见卡的明细，模型仍保有双方的只读统计，点击再玩一次走原重开入口。原始对阵与伤害由战斗模拟处理。
- 阶段二可单跑四个专项。`teacher_preset_smoke` 检查教师档案及旧文件兼容，`preschool_touch_smoke` 走双指和合成鼠标事件，`teaching_results_smoke` 检查三种赛果及逐题记账，`play_guide_smoke` 检查引导、换代时的自动召唤目标迁移及两套预设的同种子题目序列。完整验收命令见下方。

### 空场与补兵回归

`simulation.gd` 以城堡耐久判定终局。移动单位全部离场且两城尚存时，`winner == -1`，比赛时钟继续推进，本地双人的两侧题卡仍可独立结算。手动补兵经过 `summon` 和 `_pay_and_spawn` 的原有资源、时代、人口、英雄及兵种冷却校验，成功后扣费并生成单位，后续物理步继续寻敌与结算伤害。

`roster_smoke.gd` 对固定八星晶编队交换红蓝，两个方向都要求「两名重弩手配两名剑士」战胜四名魔法师。八十单位密阵覆盖全军阵亡后的城堡耐久、答题入账、付费补兵和重新交战。[实测轨迹与复现方法](reviews/phase-1b-matchups.md)

## 三时代单排斜切兵牌

三份 UI 资源目录含 28 张按稳定兵种 ID 注册的正式图片。`knight.json`、`magic.json` 和 `legendary.json` 为每张图保存取景中心与倍率。着色器以相同倍率采样 x 和 y，在斜边外裁去画面。费用与冷却数字显示在独立绘制层。普通卡用阵营边框，英雄使用金边，卡槽的透明部分露出翡翠平原全景取样。冰霜术士、曜日神凰及永恒星神沿用自带背景的原稿。[资源表](reviews/phase-recruit-ui/portraits.tsv) · [裁切配置](../assets/ui/recruit_portraits)

`recruit_slot.gd` 与着色器共用 30 像素的水平斜切。鼠标与原生触点按同一平行四边形拾取，矩形外框重叠的部分仍各有独立判定。触点必须在同一张卡上完成按下与释放。滑出取消，换代导致卡槽重排时取消已按住的触点。费用、肖像及响应缩放只参与绘制。冷却遮罩读取既有召唤冷却，余额动画读取已结算的实际余额，手动购买继续发送唯一的 `summon_requested`。[兵牌输入](../scripts/ui/recruit_slot.gd) · [操作栏](../scripts/combat/summon_dock.gd) · [触控与资源测试](../tests/recruit_slot_smoke.gd)

## Windows 本地运行

1. 安装 Windows 版 Godot 4.7.2 标准版，取得完整工程并解压到可写目录。
2. 在项目管理器中选择“导入”，打开工程根目录的 `project.godot`，等待首次资源导入完成。
3. 在编辑器按 F6 可运行当前场景。验收整个流程时按 **F5** 从主菜单启动。
4. 选择“进入模式选择”→“本地双人”。进入后直接点击任一方底部的数字答案。答对后，余额足够时点击任一兵牌即可召唤，接着可以回答该方自动出现的下一题。单人模式由电脑操控红方。对局前可在教师设置中选择自动召唤的开局状态。召唤后同一兵牌显示冷却时间。顶部可以暂停、继续、重开或返回。
5. 在「教师设置」切换「时代进化」并保存，再进入一局。启用进化时可观察到达 50 经验的一方自动换牌，另一侧保持自己的时代。让双方从城门向中央连续草地行军，观察部队自由接敌。
6. 在教师页开启「幼儿预设」与「显示教学统计」，保存后进入本地双人。左侧按住答案时用另一指在右侧答题或召唤。再让最终获胜的一方完成一次首答正确和一次纠错成功，攻破敌堡后检查居中胜方卡上的两项次数，点「再玩一次」检查归零。
7. 验证底层指针输入时，模式页仍可进入“测试战场”，拖动地图查看坐标。

如需在 PowerShell 重跑命令行验收，从工程根目录执行，将下方程序路径指向本机 Godot 4.7.2 的控制台可执行文件。

```powershell
$godot = 'C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe'
& $godot --headless --editor --path . --import
& $godot --headless --path . --quit-after 60
& $godot --headless --path . --script res://tests/smoke.gd
& $godot --headless --path . --script res://tests/combat_smoke.gd
& $godot --headless --path . --script res://tests/roster_smoke.gd
& $godot --headless --path . --script res://tests/math_smoke.gd
& $godot --headless --path . --script res://tests/classroom_smoke.gd
& $godot --headless --path . --script res://tests/quiz_economy_sim.gd
& $godot --headless --path . --script res://tests/open_battlefield_smoke.gd
& $godot --headless --path . --script res://tests/progression_smoke.gd
& $godot --headless --path . --script res://tests/era_dock_smoke.gd
& $godot --headless --path . --script res://tests/magic_transition_smoke.gd
& $godot --headless --path . --script res://tests/magic_units_smoke.gd
& $godot --headless --path . --script res://tests/legendary_units_smoke.gd
& $godot --headless --path . --script res://tests/knight_units_smoke.gd
& $godot --headless --path . --script res://tests/kingdom_framework_smoke.gd
& $godot --headless --path . --script res://tests/progression_balance_sim.gd
& $godot --headless --path . --script res://tests/match_tempo_sim.gd
& $godot --headless --path . --script res://tests/knight_matchups_sim.gd
& $godot --headless --path . --script res://tests/legendary_matchups_sim.gd
& $godot --headless --path . --script res://tests/attack_timing_smoke.gd
& $godot --headless --path . --script res://tests/roster_timing_smoke.gd
& $godot --headless --path . --script res://tests/visual_profile_smoke.gd
& $godot --headless --path . --script res://tests/knight_standee_smoke.gd
& $godot --headless --path . --script res://tests/animation_preview_smoke.gd
& $godot --headless --path . --script res://tests/teacher_preset_smoke.gd
& $godot --headless --path . --script res://tests/preschool_touch_smoke.gd
& $godot --headless --path . --script res://tests/teaching_results_smoke.gd
& $godot --headless --path . --script res://tests/play_guide_smoke.gd
& $godot --headless --path . --script res://tests/ability_parity_smoke.gd
& $godot --headless --path . --script res://tests/ability_definition_smoke.gd
& $godot --headless --path . --script res://tests/formation_cooperation_smoke.gd
& $godot --headless --path . --script res://tests/flank_steering_smoke.gd
& $godot --headless --path . --script res://tests/formation_contact_smoke.gd
& $godot --headless --path . --script res://tests/stage6b_art_smoke.gd
& $godot --headless --path . --script res://tests/wuji_sword_smoke.gd
& $godot --headless --path . --script res://tests/basin_layout_smoke.gd
& $godot --headless --path . --script res://tests/castle_art_smoke.gd
& $godot --headless --path . --script res://tests/basin_units_smoke.gd
& $godot --headless --path . --script res://tests/pilot_presentation_smoke.gd
& $godot --headless --path . --script res://tests/swordsman_painted_motion_smoke.gd
& $godot --headless --path . --script res://tests/mage_art_smoke.gd
& $godot --headless --path . --script res://tests/wuji_painted_motion_smoke.gd
& $godot --headless --path . --script res://tests/guard_motion_smoke.gd
& $godot --headless --path . --script res://tests/knight_bows_art_smoke.gd
& $godot --headless --path . --script res://tests/knight_feedback_smoke.gd
& $godot --headless --path . --script res://tests/knight_machine_motion_smoke.gd
& $godot --headless --path . --script res://tests/knight_painted_timing_smoke.gd
& $godot --headless --path . --script res://tests/knight_polearm_art_smoke.gd
& $godot --headless --path . --script res://tests/magic_painted_timing_smoke.gd
& $godot --headless --path . --script res://tests/magic_feedback_smoke.gd
& $godot --headless --path . --script res://tests/magic_crowd_mesh_smoke.gd
& $godot --headless --path . --script res://tests/magic_terra_motion_smoke.gd
& $godot --headless --path . --script res://tests/magic_arcane_motion_smoke.gd
& $godot --headless --path . --script res://tests/magic_wings_motion_smoke.gd
& $godot --headless --path . --script res://tests/magic_grove_motion_smoke.gd
& $godot --headless --path . --script res://tests/legend_feedback_smoke.gd
& $godot --headless --path . --script res://tests/legendary_painted_timing_smoke.gd
& $godot --headless --path . --script res://tests/legendary_titan_motion_smoke.gd
& $godot --headless --path . --script res://tests/legendary_sentinel_motion_smoke.gd
& $godot --headless --path . --script res://tests/legendary_sky_motion_smoke.gd
& $godot --headless --path . --script res://tests/legendary_astral_motion_smoke.gd
& $godot --headless --path . --script res://tests/legendary_aerial_crowd_smoke.gd
& $godot --headless --path . --script res://tests/recruit_slot_smoke.gd
```

骑士原画专项使用工程中的八张定稿原件核对剪影、两侧颜色与透明度，并在实际对局场景测试九个兵种。原件存放在受 `.gdignore` 保护的 `art_sources` 下；Windows 试玩包使用导入后的运行图及其缩小采样层。[素材与外观配置](ANIMATION_SYSTEM.md#骑士时代静态原图)

集成测试会输出通过数、失败数和退出码。排查失败时同时检查引擎日志中的脚本解析或资源加载错误。
