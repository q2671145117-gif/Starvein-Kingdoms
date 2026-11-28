# 阶段四技术方案 · 单位能力资源与表现

**阶段四已批准并实施，等待项目方验收。** 以稳定提交 `97b682fb7d9253acd90542d3712c104b3e6ad369` 为行为基准。冰霜术士先单独迁移，验证后再迁冰霜巨人和后续批次。正式名册的 18 个单位使用 16 类原生 Resource。制作与回退入口见[配置手册](ABILITY_AUTHORING.md)、[逐单位清单](ABILITY_INVENTORY.md)与[开发日志](DEVELOPMENT_LOG.md)。

## 实施结果与原方案的差异

在单位资源中编辑能力子资源。`resolved_profile()` 在建局时把定义解析到本局有效名册，模型、AI、F6 预览与兵牌共用已有参数接口。直接用制作资源构造单位也走同一入口。这样能保留命中钩子、护盾/治疗的结算顺序和旧资源加载。旧字段作为存储兼容层保留，迁移后的参数只在能力检查器中编辑。普通灼烧新增独立派发入口；旧式孤立灼烧数据仍按稳定版的条件派发。两个女王的支援搜索设置继续由祝福、庇护及跟随共用。运行中逐单位的状态仍保存在 `Unit` 与 `UnitEffects`。[解析与校验](../scripts/combat/unit_stats.gd) · [单位状态](../scripts/combat/unit_effects.gd)

能力数组允许复用同一份静态配置，实际触发顺序由原模型明确规定。命中、恢复、技能、路径及受击事件继续驱动现有表现。名册 ID 和专属特效映射留待另行评审。下文是实施前留存的审查和分批方案，代码行号基于原审查版本。

## 当前代码与接入成本

| 现状与维护成本 | 源码入口 |
| --- | --- |
| 每个兵种有一份 `UnitStats`。基础属性、角色、标签、地空掩码与普攻时序已经数据化。同时，冲锋、光环、贯穿、横扫、冰火、屏障、祝福、链击、涅槃等都声明在同一脚本中，大部分兵种只用其中少数几组。字段还承担启用开关。 | [基础、编号和地空](../scripts/combat/unit_stats.gd#L4) · [条件伤害与冲锋](../scripts/combat/unit_stats.gd#L49) · [冰火与英雄](../scripts/combat/unit_stats.gd#L73) · [传奇](../scripts/combat/unit_stats.gd#L105) |
| 物理减伤、最强友军光环和穿透射线已抽成无状态查询。魔法和传奇脚本已集中实现若干技能算法，模拟按字段委派。能力逻辑大多按角色、目标层或参数启用，并非逐兵种 `match`。当前没有可在编辑器里挂载的能力列表。 | [护甲和射线](../scripts/combat/combat_abilities.gd#L7) · [命中附带效果](../scripts/combat/magic_abilities.gd#L20) · [风暴与屏障](../scripts/combat/magic_abilities.gd#L46) · [祝福与庇护](../scripts/combat/magic_abilities.gd#L83) · [链击和吐息](../scripts/combat/legendary_abilities.gd#L7) |
| 每个 `Unit` 已拥有独立的 `UnitEffects`、弱引用目标和普通攻击时钟。技能状态分布在两者中。贯穿箭用 `skill_left`，冲锋用 `charge_run/left`，祝福次数和凤凰的一次性标记在单位上；状态持续时间、伤害吸收和多个独立技能冷却在效果对象中。初始时钟也各有区别。 | [每单位实例与出生](../scripts/combat/unit.gd#L22) · [状态推进](../scripts/combat/unit_effects.gd#L29) · [冲锋](../scripts/combat/unit.gd#L128) · [涅槃](../scripts/combat/unit.gd#L159) |
| `Simulation` 管理队列、命中及伤亡结算。普通攻击分为治疗、对城、单体、范围；再处理连锁和魔法附加。独立主动技能在普攻前判定。部分技能直接把魔法伤害加入当步命中表，逐次物防、临时庇护与护盾吸收分别属于不同环节。 | [独立技能及普攻入口](../scripts/combat/simulation.gd#L478) · [普通与附加伤害](../scripts/combat/simulation.gd#L770) · [单位净伤害](../scripts/combat/unit_effects.gd#L102) |
| `Kind` 的整数与名册下标在购买、计数、AI 和老测试中通用，显示顺序另按时代、价格和英雄排列。电脑会遍历当代名册补全轮换，开局顺序和特定反制仍列举具体 Kind。自动目标继承另按资源 ID 映射。 | [枚举](../scripts/combat/unit_stats.gd#L4) · [有序预加载](../scripts/combat/simulation.gd#L47) · [召唤牌位](../scripts/combat/summon_dock.gd#L218) · [电脑轮换](../scripts/combat/computer_opponent.gd#L42) · [反制](../scripts/combat/computer_opponent.gd#L120) · [继承表](../scripts/combat/battle_rules.gd#L60) |
| 模型已发出真实攻击、造成净治疗、发动技能、路径与范围事件。战场与 F6 预览共用动作采样器。仍有三处表现耦合：兵种矢量外形按 Kind 分派，普攻特效按单位字符串 ID 分派，预览的技能列表检测若干战斗字段。 | [矢量形象](../scripts/combat/unit_portrait.gd#L97) · [普通效果与半径](../scripts/combat/battle_figures.gd#L133) · [预览筛选](../scripts/dev/unit_animation_preview.gd#L77) · [技能到动作](../scripts/visuals/unit_animation.gd#L44) |

**今天新增一席。** 为 `resources/units/<id>.tres` 配静态战斗属性与 AttackTiming 子资源，给 `UnitStats.Kind` 和 `Simulation.unit_types` 在同一末尾追加一项，保留既有编号。再为 `resources/visuals/units/<id>.tres` 配动作；如需新矢量形象、兵牌静态形象或专属效果，分别检查 `unit_portrait.gd` 的检查器与绘制分派、`battle_figures.gd` 的映射。希望电脑专门以其反制或希望自动召唤按指定后继换代时，还要配置上述电脑策略或继承表。兵牌与预览名册都遍历资源；当前兵牌普通席从 0 排起、英雄从 8 排起，增加时代席位前须检查两排容量。新增覆盖和相应名册断言属独立工作；现行 27 席按原合同验收。[兵牌静态入口](../scripts/combat/unit_portrait.gd#L33) · [兵牌构建](../scripts/combat/summon_dock.gd#L317) · [预览名册](../scripts/dev/unit_animation_preview.gd#L24) · [全员时序断言](../tests/roster_timing_smoke.gd#L30)

**今天替换已有能力。** 已有触发路径能识别的配置通常只需改该单位资源和对应测试。例如给有普通敌对命中的兵种设置冰霜三参数，可走现行命中钩子。填入灼烧三参数却不总会到达该钩子，入口当前只检测 `secondary_limit` 或 `frost_duration`。普通治疗还依赖 `role == HEALER`、友疗锁定和出生时钟；只填治疗量不能得到祭司行为。新增一种独立能力往往要同时改静态字段、运行时、`_tick` 或命中点、表现与预览。迁移要消除这种隐含条件，同时对现有组合保留原顺序。[命中派发](../scripts/combat/simulation.gd#L792) · [受伤友军选择](../scripts/combat/simulation.gd#L640) · [治疗起手](../scripts/combat/unit.gd#L55)

## 推荐的最小设计

以下路径和接口为拟新增内容。

| 数据或接口 | 归属与调用约束 |
| --- | --- |
| `AbilityDefinition extends Resource` 和 `FrostOnHit extends AbilityDefinition` | 首批只引入稳定 `ability_id` 和一个冰霜子类，子类导出持续时间、移动倍率、普攻间隔倍率。Editor 中作为单位的内嵌子资源，也可显式引用同一份外部定义。模拟只读这些值，资源中不放单位引用、剩余时间、命中计数或随机数状态。 |
| `UnitStats.abilities: Array[AbilityDefinition]` | 空数组兼容旧资源。按能力类型解析一次有效定义，重复同一能力时报出具体单位和资源路径；制作期检查其触发阶段、字段范围和配套条件。过渡期该能力有新定义时只选新定义，否则读原字段。资源迁移提交同步清除该单位显式保存的同类旧字段，保留旧资源的加载分支。之后从新资源移除能力即可真正停用它。用 headless 校验拒绝冲突配置。 |
| 命中样板入口 | 在原 `Magic.on_attack` 的冰霜位置读取有效配置，调用原 `target.effects.chill(duration, speed_factor, interval_factor)`。模拟上游判断随之识别新定义，原计数门槛、空目标和目标层检查照旧。触发点由模型显式调用，资源不持有或反向预加载 Simulation、Unit，避免 GDScript 类型依赖环。 |
| 逐单位运行时 | 样板直接使用目标现有的 `UnitEffects.frost_*`。若后续主动技能确需新状态，在 `Unit` 构造时为每个实例建对应状态或槽，按技能保存剩余 CD、次数和弱来源。全局缓存最多保存不可变配置索引。重置或涅槃按下列生命周期契约处理。 |
| 后续钩子 | 只在被迁移的实际位置增设入口，如每单位普攻前主动技能、普通命中后附加、单次物防查询、受致命伤拦截。每阶段保留可读的固定调用顺序。模型维护当前步的 `hits/heals` 和稳定目标列表。伤害执行不交给信号连接顺序、SceneTree Timer 或资源数组的编辑器顺序。 |

基础攻防、角色、地空掩码、价格、人口、独立购买冷却和简单攻城倍率继续用现有数据表示。普通治疗仍通过已有普攻时钟支付一个治疗周期，攻城倍率仍进入城堡专用结算。保留城防羽箭、地图、经济、数学、教师预设、碰撞与年龄逻辑。现有模块的原算法适合作为迁移后的计算入口。首批无需建立插件系统、技能节点树或额外的战斗事件总线。

## 不能移动的结算位置

同一物理步中有些效果即时生效，有些只累计到稍后结算。验证时必须比较步号和顺序。

1. `step` 在暂停、终局或无有效时长时直接返回。长步分成约 60 Hz 的子步。备战可处理资源、召唤与集结，只有越过备战边界的剩余时长进入战斗。[入口](../scripts/combat/simulation.gd#L401) · [备战边界](../scripts/combat/simulation.gd#L433)
2. 按在场顺序推进每个单位的效果与技能计时，灼烧到期的脉冲先记入命中表。计算原目标和意图位置，在移动意图中推进冰霜修正的普攻时钟，再统一应用位移、同层碰撞分离和接战标记。本步命中新加的冰霜从后续移动步生效。[效果与移动](../scripts/combat/simulation.gd#L444) · [时钟](../scripts/combat/unit.gd#L101)
3. 按原单位顺序先更新冲锋，依次查询吐息、屏障与风暴、祝福与庇护、贯穿箭，再推进已锁定普攻或开始下一击。独立技能可与普攻同一步发生。普攻有效释放后执行基础效果，再链击、再魔法附加；基础普通范围会按层对每位命中者计算物防。成功时现有 `attacked` 事件在 `attack_impact` 之前发出，落空只发相应时序事件。城堡耐久在该次释放时立即扣除，保留逐击取整。[施放顺序](../scripts/combat/simulation.gd#L478) · [原目标有效性](../scripts/combat/simulation.gd#L730) · [命中与取整](../scripts/combat/simulation.gd#L770)
4. 守军有独立在途箭，使用实际命中步的防护条件，加入本步伤害表。移动单位的待结算伤害按受击者汇总后，先临时减伤，再扣护盾，再扣 HP。同一子步已有效交付的双方攻击可互击；光环在计算每次物理伤害时从仍存活的本方其他单位取最强值。保留原单位迭代、字典插入顺序及原浮点运算次序。[守军与集中结算](../scripts/combat/simulation.gd#L515) · [物防与穿透](../scripts/combat/combat_abilities.gd#L7) · [临时防护](../scripts/combat/unit_effects.gd#L102)
5. 致命受击先取消未完成攻击。凤凰首次涅槃保留原实体和人口，清除引用其前一条生命的攻击和本步待治疗。最终死亡才移除单位、处理英雄再召唤冷却与击败经验。所有伤害和涅槃处理完毕，再将本步治疗施加给存活者并按净恢复发事件。最后由两城耐久判胜负或平局，终局清羽箭与未完攻击；未终局才推进战场收益。[涅槃](../scripts/combat/unit.gd#L159) · [伤亡、治疗与终局](../scripts/combat/simulation.gd#L529) · [重开](../scripts/combat/simulation.gd#L127)

## 能力与动作的接口

阶段 1B 的 `AttackTiming` 继续提供命中与后摇比例、目标校验、追近与移动策略。`Unit` 拥有攻击序号、进度和原目标。动作采样用 `UnitVisualProfile`、`UnitVisualClip`、`SpriteFrames` 及程序姿态；无效片段逐动作回退。27 份外观配置和 F6 预览共享这条路径。[时序](../scripts/combat/attack_timing.gd#L3) · [只读采样](../scripts/visuals/unit_animation.gd#L48) · [帧与贴图校验](../scripts/visuals/unit_visual_clip.gd#L15) · [预览](../scripts/dev/unit_animation_preview.gd#L95)

保留 `attack_started/impact/finished`、`attacked`、`skill_performed`、`spell_path`、`magic_cast`、`piercing_fired`、`health_restored` 的现有签名、触发次数和相对时刻。首批冰霜没有独立施法事件；原状态覆盖绘制和普通命中特效已足够。未来有替换某种特效的需求时，给外观配置加可选的「能力 ID → 动作、特效、锚点」映射，默认沿用当前绘制。以技能事件中的施术者、既有路径／中心／半径及技能 ID 驱动播放；净治疗标记继续来自实际 HP 恢复。需要区分多个同时施术者的额外效果时，只增只读显示通知，携带本局标识、子步号、步内事件序号、能力 ID、施术者及实际受体序号、位置快照，原事件继续兼容。同一表现只消费一条来源。预览用本地时钟模拟显示事件，禁用战斗效果写入。验收时分别换素材、强制矢量、移除显示层，三次的模拟轨迹应相同。[现有信号](../scripts/combat/simulation.gd#L3) · [绘制订阅与重置](../scripts/combat/battle_figures.gd#L48) · [持续状态图形](../scripts/combat/battle_figures.gd#L257) · [素材契约](ANIMATION_SYSTEM.md)

## 分批迁移及验收

每批单独提交。先记录固定输入的旧实现轨迹，再导入迁移分支重放。只有该批通过且接受其差异报告后，才进入下一批。

| 批次 | 拟修改文件 | 保留的行为与该批验收 |
| --- | --- | --- |
| 0 · 基线样例 | 拟新增 `tests/ability_parity_smoke.gd` 和少量固定种子样例 | 在当前实现中记录每子步的确定性轨迹；双阵营、同种多实例、混合时代各有覆盖。先证明同一版本重复播放相同。 |
| 1 · 冰霜样板 | 拟新增 `scripts/combat/abilities/{ability_definition,frost_on_hit}.gd`；修改 `unit_stats.gd`、`simulation.gd` 的既有派发条件、`magic_abilities.gd` 的原命中分支及两份冰霜兵资源 | 先迁冰霜术士（3 秒、移速 ×0.75、间隔 ×1.2），保留旧路径的冰霜巨人（2 秒、×0.75、×1.1）作异强度参照；再单独迁冰霜巨人。输入量、比较方向和强弱刷新逻辑原样调用 `UnitEffects.chill`。两名同配置施术者、两名受术者、刷新/拒绝覆盖、到期那一步、落空、暂停、重开及无城堡迟缓逐项重放。首个提交可只停在冰霜术士。[术士](../resources/units/frost_mage.tres#L31) · [巨人](../resources/units/frost_giant.tres#L29) · [现有刷新规则](../scripts/combat/unit_effects.gd#L66) |
| 2 · 普通命中的范围与附加 | `unit_stats.gd`、`magic_abilities.gd`、`legendary_abilities.gd`、`simulation.gd` 及魔法师、魔剑士、火焰精灵、雷霆巨人等涉及的 `.tres` | 拆分普通全额范围、指定次级数和伤害、横扫计数、灼烧、链击。分小提交逐家族迁移。保留前三次有效普攻蓄积、第四次消耗、打城先经过计数分支、用地面掩码选次级目标、跳烧刷新不重置下一跳、来源死亡、链击按距离和序号选目标及无跳跃不启动冷却。 |
| 3 · 移动与受击被动 | `unit.gd`、`combat_abilities.gd`、`unit_effects.gd`、`computer_opponent.gd`、`unit_animation_preview.gd`、能力配置和对应兵种资源 | 冲锋按有效自主前进里程；防御光环取最强其他友方；逐击穿甲与简单标签倍率保留原公式。电脑和预览对 `charge_distance` 等旧字段的读取改查同一有效配置。普通祭司治疗保留原角色、选友、PATIENT 校验、开局时钟例外与净治疗事件。 |
| 4 · 自动发动技能 | `magic_abilities.gd`、`legendary_abilities.gd`、`combat_abilities.gd`、`simulation.gd`、`unit.gd`、`unit_effects.gd` 及关联英雄和星辉魔炮资源 | 依次迁贯穿、龙息、屏障/风暴、祝福/庇护、对城蓄能。各技能独立冷却、出生就绪状况、精灵女王与星辉女王的次数差异、同一步主动技能与普攻共存分别测试。保留受术者即时获得盾/庇护、治疗延后结算的差别。 |
| 5 · 致命伤与清理 | `unit.gd`、`simulation.gd`、`phoenix.tres` 及对应测试 | 凤凰最后迁。锁定同一对象的旧生命、禁止本步残留治疗、最终阵亡的经验/人口、重生后的完整普攻间隔均以原轨迹验收。旧字段在所有资源、电脑、预览、测试及加载旧资源路径核对完毕后再单独提清理变更。 |
| 可选 · 名册与特效映射 | 拟议有序 `UnitCatalog` 资源、`simulation.gd`、`unit_stats.gd`、`unit_portrait.gd`、`battle_figures.gd`、`unit_visual_profile.gd` 及电脑/预览消费者 | 独立审批。保留 0–26 的现有 Kind 为兼容别名，以稳定 `id` 关联资源、注册顺序只追加，加载时查重。复用既有矢量形象键和特效模板的未来兵种只增资源和名册项；真正新增画法或战术策略仍需实现。既有席位顺序、兵牌、AI 和旧测试使用的整数必须一致。 |

**行为等价的判据。** 用相同的 Godot 版本、种子、单位加入顺序、目标位置、购买与答题序列，分蓝红各重放一次。逐 1/60 秒记录 `serial`、目标序号、攻击序号/阶段/进度、技能事件序列、位置、HP、护盾、状态余时与下一次触发步；包括累计和实际伤害/治疗、两城、人口、经验、星晶与赛果。用模型序号对齐实例，排除帧率、系统时钟和内存地址。相同输入下事件顺序、释放/失效/死亡步、目标、奖励、胜方严格一致。浮点字段优先直接比较，日志输出保留足够精度定位首个偏差。每批另测有/无显示订阅、有/无正式贴图的同一局。

**边界样例。** 同一子步的互击、冰霜过期恰逢命中、弱冰刷新强冰、火源在灼烧结算当步或前一步阵亡、多来源同帧伤害碰到庇护与护盾、伤害致死同时有治疗待发、凤凰两次致命伤、守军箭击杀与攻城同时发生。备战内记零次有效技能释放，暂停时比对完整状态快照；重开时清除时钟、目标和旧事件，胜负后继续推进若干步应无新增结算。复跑全部现有脚本，包括 27 种单位的时序、动作预览、镜像胜方、80 人清场补兵，以及现有的 180 秒压力场景。[时序](../tests/roster_timing_smoke.gd#L108) · [状态时钟](../tests/magic_units_smoke.gd#L368) · [涅槃回归](../tests/legendary_units_smoke.gd#L96) · [已验收的对阵](reviews/phase-1b-matchups.md)

**回退与主要风险。** 新旧能力并存时最容易发生双重触发、同一 tick 先后顺序交换、共享 Resource 写入冷却、遗失出生冷却或把单位 ID 当枚举次序。每种能力只选一个执行来源，按原槽执行。新资源和原字段兼容读取覆盖整个过渡期，迁移前的 `.tres` 与对应脚本版一起留在 Git。发现首处不一致就停止该批合入，已合入的单批用独立反向提交恢复代码、资源及测试，保留已有严格期望和诊断轨迹。运行时实例仅活在本局，版本切换从新局验收。拆除旧字段、改变默认映射和迁移名册各自单独评审。

## 实施前的评审事项（历史记录）

1. 是否先授权批次 0 和批次 1 的冰霜术士样板，以逐物理步一致作为扩展到冰霜巨人的前提？
2. 是否接受老资源继续走原字段，所有正式兵种及直接读字段的消费者迁完后再审核字段清理？
3. 名册 ID 与外观特效映射是否安排为独立后续评审？建议先验证单种能力，在结果可回退后再决定这两项。

阶段三的兵种数值、局长及成长体验调整已延至正式美术、动画、音频完成后统一复核。上述等价性测试属于兼容验证；本方案中的所有阶段只以复现现行效果为目标。
