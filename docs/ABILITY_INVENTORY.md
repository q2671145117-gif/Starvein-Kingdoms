# 27 个单位的能力清单（阶段四归档）

核查基线为 `main` 的 `eeb2f4cf9e445b63b3223cacf039be051bcf7e03`。V3 候选的现行数值与七位英雄技能见[全局平衡报告](BALANCE_V3.md)。本文描述该历史版本的实际行为，供阶段四拆分时逐项比对。各时代三表的现状标记均为**已实现并经过测试**，以已提交的分兵种回归与阶段 1B 验收为依据。表内的距离是逻辑像素，时间是正式战斗秒；“攻城”列为无冲锋、无蓄能时一次有效普攻对城堡的实际扣血。普通攻击力是表值，对士兵的最终伤害还经过克制、减伤、庇护和护盾。完整生命、表值与实际移速和行动间隔、价格与召唤冷却沿用正式设计的数值表。[单位名册](../scripts/combat/simulation.gd#L47) · [正式数值](GDD_V1.0.md#基础兵种) · [实际倍率](GDD_V1.0.md#单位表值与实际基础值)

阶段四实现后，表中的触发条件、数值、目标与结算时序继续有效。新的制作入口和挂载清单见[能力配置手册](ABILITY_AUTHORING.md)及[迁移验收记录](DEVELOPMENT_LOG.md)。下列源代码行号保留自迁移前审查。

## 共用属性及结算位置

| 核查对象 | 当前实现与行为边界 | 依据 |
| --- | --- | --- |
| 单位定义与购买 | `Kind` 的整数顺序与模型预加载名册对应。单位资源保存稳定 ID、所属时代、阵营共用的基础属性、标签、能力参数及 `AttackTiming`。地面层、地面目标、物理伤害与 1 人口为默认值。付费、人口、时代、同名英雄限制和召唤冷却有统一入口。 | [资源定义](../scripts/combat/unit_stats.gd#L4) · [解锁与人口](../scripts/combat/simulation.gd#L291) · [付费与创建](../scripts/combat/simulation.gd#L350) |
| 地空、站位与掩护 | `layer` 表示本体所在层，`target_mask` 决定可攻击或可治疗的目标层。默认选最近的合法敌兵，资源可以限定索敌距离、近城自卫范围、后排或对空优先。战斗距离按地面投影计算；飞行单位视觉上移 45，同层才分离碰撞。远程兵可依配置后撤、跟随护卫；两位女王另可跟随伤员或前排。 | [目标层](../scripts/combat/unit_stats.gd#L22) · [飞行显示](../scripts/combat/unit.gd#L63) · [索敌](../scripts/combat/simulation.gd#L613) · [护卫与跟随](../scripts/combat/simulation.gd#L676) · [碰撞](../scripts/combat/simulation.gd#L821) |
| 普通攻击与技能时钟 | 27 个席位都有前摇、释放点与收势。接触型持续验证原目标和距离，释放型在释放时验证射程，治疗型还要求原友军仍受伤。每个动作只在有效命中点结算一次。普通攻击周期为基础间隔 ×1.25，祭司治疗为 1.5 秒；冰霜影响普通动作进度。独立技能在普攻分支前检查，能在普攻动作中发生。召唤冷却、技能冷却与普攻周期分别计算。 | [执行顺序](../scripts/combat/simulation.gd#L478) · [有效释放](../scripts/combat/simulation.gd#L730) · [时序表](ANIMATION_SYSTEM.md#如何读取时序) · [阶段 1B 实际对阵](reviews/phase-1b-matchups.md) |
| 伤害与治疗顺序 | 普通命中按标签、空中倍率分别修正。物理伤害以基础减伤加最强友军光环（上限 65%）后计穿甲；魔法越过该层。独立风暴、龙息、跳电、次级魔法伤害直接进入同一步的命中表。汇总伤害再过庇护、剩余盾、生命。先处理致命伤或最终阵亡，再治疗存活者，治疗封顶最大生命。城堡走独立整数耐久结算，默认 300。 | [属性结算](../scripts/combat/simulation.gd#L801) · [护甲算法](../scripts/combat/combat_abilities.gd#L7) · [庇护和盾](../scripts/combat/unit_effects.gd#L102) · [伤亡与治疗](../scripts/combat/simulation.gd#L523) · [城堡命中](../scripts/combat/simulation.gd#L770) |
| 运行时归属 | 冲锋距离、贯穿冷却、当前挥击、凤凰的涅槃标记和祝福次数属于单个单位。冰霜、灼烧、盾值、庇护和技能时钟属于该单位的效果实例。备战允许付费召唤并走召唤冷却，正式开战才运行这些作战能力。暂停与结算停止推进，重新开始清除上一局单位。 | [单位实例](../scripts/combat/unit.gd#L17) · [效果实例](../scripts/combat/unit_effects.gd#L5) · [备战分界](../scripts/combat/simulation.gd#L401) · [重开](../scripts/combat/simulation.gd#L127) |
| 城堡守军 | 每堡两名固定弓手，0 人口，间隔 1.5 秒、错开 0.75 秒。250 内可射地空；射出时固定本箭所属时代与伤害 5／6／7，箭抵达时结算，途中目标死亡或离场即作废。守军独立于下列 27 张兵牌。 | [守军与飞行箭](../scripts/combat/castle_defense.gd#L29) · [命中入账](../scripts/combat/simulation.gd#L515) · [默认城防](../resources/combat/battle_rules.tres#L29) |

## 骑士时代

| 单位与配置 | 本体 → 普通目标，普通命中 | 攻城 | 能力、触发条件及实现 |
| --- | --- | ---: | --- |
| [剑士](../resources/units/swordsman.tres#L13) | 地 → 地，物理 8 | 8 | 基础近战。预测撤退仅用于决定是否起手，实际追击仍指向目标真实位置。接触中断会落空。无独立主动技能。[追近](../scripts/combat/simulation.gd#L686) · [起手预测](../scripts/combat/simulation.gd#L502) |
| [盾骑士](../resources/units/knight.tres#L12) | 地 → 地，物理 5 | 5 | 护卫角色供远程部队跟随。自身每次受物理伤害时获得 25% 基础减伤，魔法不经物理护甲。[编队](../scripts/combat/simulation.gd#L692) · [减伤](../scripts/combat/combat_abilities.gd#L7) |
| [弓箭手](../resources/units/archer.tres#L12) | 地 → 地空，物理 10 | 10 | 224 射程，可后撤并在护卫后方输出。防空来自目标层许可，无额外对空伤害或对空优先。士兵箭迹是有效释放后的演出。[索敌](../scripts/combat/simulation.gd#L613) · [命中](../scripts/combat/simulation.gd#L770) |
| [长枪兵](../resources/units/spearman.tres#L12) | 地 → 地，物理 9 | 9 | 命中带骑兵或大型标签的地面单位时 ×1.5；具有两标签也只乘一次。大型飞行敌人仍受地面目标掩码限制。[标签交集](../scripts/combat/unit_stats.gd#L134) · [伤害入口](../scripts/combat/simulation.gd#L801) |
| [轻骑兵](../resources/units/light_cavalry.tres#L12) | 地 → 地，物理 12 | 12 | 累计自身连续前进 140，下一次有效命中 ×1.5，充足冲锋攻城扣 18。使用后冷却 6 秒。碰撞推挤不贡献距离，未命中不会消费已就绪冲锋。[蓄力与消耗](../scripts/combat/unit.gd#L128) · [攻城](../scripts/combat/simulation.gd#L774) |
| [重弩手](../resources/units/crossbowman.tres#L12) | 地 → 地空，物理 18 | 18 | 50% 穿甲减半目标有效物理减伤。对基础减伤 25% 的单独盾骑士，一发实际为 15.75。独立贯穿箭属于神射手。[穿甲算法](../scripts/combat/combat_abilities.gd#L7) |
| [投石车](../resources/units/catapult.tres#L12) | 地 → 地，物理 20 | 30 | 射程 290，攻城 ×1.5。对士兵是单目标；石弹图形不附加溅射。角色配置为远程，具有跟随护卫的间距。[普通攻击分支](../scripts/combat/simulation.gd#L774) |
| [皇家骑士长（英雄）](../resources/units/captain.tres#L12) | 地 → 地，物理 16 | 16 | 自身物理减伤 20%。145 内其他友军获得额外 10 个百分点的物理减伤。每次受击重新查询活着的光环来源，多个来源取最强。对魔法和城堡无加成。[光环查询](../scripts/combat/combat_abilities.gd#L7) |
| [神射手（英雄）](../resources/units/sharpshooter.tres#L12) | 地 → 地空，物理 18 | 18 | 独立贯穿箭从部署时的 8 秒冷却开始；就绪且合法目标在 285 射程内才发。按几何相交顺序选择最多三个不同敌兵，各受 18 物理；线段止于射程或城门，不伤城堡。[技能时钟](../scripts/combat/unit.gd#L50) · [释放](../scripts/combat/simulation.gd#L808) · [贯穿几何](../scripts/combat/combat_abilities.gd#L23) |

## 魔法时代

| 单位与配置 | 本体 → 普通目标，普通命中 | 攻城 | 能力、触发条件及实现 |
| --- | --- | ---: | --- |
| [魔剑士](../resources/units/magic_swordsman.tres#L12) | 地 → 地，魔法 18 | 18 | 前三次有效普攻蓄积，第四次消耗计数。主目标周围 45 内最多三名其他地面敌兵各受额外 12 魔法。攻城也推进或消耗计数，但城堡不会触发次级伤害。落空不进命中回调。[计数和次级范围](../scripts/combat/magic_abilities.gd#L20) · [触发入口](../scripts/combat/simulation.gd#L794) |
| [岩石巨怪](../resources/units/golem.tres#L12) | 地 → 地，物理 18 | 27 | 大型、攻城标签，击败经验采用重型分类。普攻城堡 ×1.5；对士兵单目标，落地波纹仅演出，无范围震伤。[攻城分流](../scripts/combat/simulation.gd#L774) · [图形分派](../scripts/combat/battle_figures.gd#L150) |
| [魔法师](../resources/units/mage.tres#L12) | 地 → 地，魔法 14 | 14 | 普通命中以目标位置为圆心，对 94 内所有合法地面敌军各结算一次完整 14，包括主目标。无独立施法冷却；城堡单独受击。[溅射](../scripts/combat/simulation.gd#L785) |
| [冰霜术士](../resources/units/frost_mage.tres#L12) | 地 → 地空，魔法 12 | 12 | 命中敌兵使移速 ×0.75、普通行动间隔 ×1.20，持续 3 秒。同种刷新；现有更强迟缓不会被较弱迟缓覆盖。城堡免疫迟缓。[施加](../scripts/combat/magic_abilities.gd#L29) · [状态](../scripts/combat/unit_effects.gd#L66) |
| [狮鹫](../resources/units/griffin.tres#L12) | 空 → 地空，物理 18 | 18 | 250 索敌半径，接触型普通攻击可在挥击中移动。飞行层改变避让与受击资格。无额外冲锋倍率。[索敌](../scripts/combat/simulation.gd#L613) · [挥击与移动](../scripts/combat/unit.gd#L101) |
| [精灵祭司](../resources/units/priest.tres#L12) | 地 → 其他地面友军，治疗 8 | 0 | 射程 154，治疗周期 1.5 秒。优先射程内生命比例最低的伤员，其次赶往最近的远处伤员。释放时需仍在场、受伤且在射程内；无伤员则跟随部队。不能治疗自身、敌方、飞行单位、城堡或死者。[选人](../scripts/combat/simulation.gd#L640) · [释放复核](../scripts/combat/simulation.gd#L740) · [治疗上限](../scripts/combat/simulation.gd#L553) |
| [火焰精灵](../resources/units/fire_spirit.tres#L12) | 地 → 地，魔法 14 | 14 | 主命中及 45 内最多三名其他地面敌人附加灼烧，次级各受 7；灼烧每秒 3，持续 3 秒。再次命中刷新时长、保留下次跳伤时刻，共用单个来源和状态，来源阵亡即停止后续跳伤。城堡只受普攻。[命中应用](../scripts/combat/magic_abilities.gd#L29) · [跳伤与来源](../scripts/combat/unit_effects.gd#L49) |
| [大魔导师（英雄）](../resources/units/archmage.tres#L12) | 地 → 地空，魔法 25 | 25 | 奥术风暴要求普通射程内至少三名合法敌兵，选敌群中的敌兵作圆心，85 半径内最多六名各受 32，冷却 14 秒。自身生命低于 50% 且受威胁时得 60 点盾，最多 6 秒，冷却 20 秒。两技能各自判定，可与普攻同一步发生。[风暴和屏障](../scripts/combat/magic_abilities.gd#L46) |
| [精灵女王（英雄）](../resources/units/elf_queen.tres#L12) | 地 → 地空，魔法 15 | 15 | 120 内至少两名其他友军生命 ≤75%，为最低比例的最多六名伤员各回 30，冷却 12 秒。另须至少两名其他友军有交战或受威胁标记，给最多六名施加 20% 庇护，持续 5 秒，冷却 18 秒，优先交战者。可支援空地，均不能作用自身或城堡。治疗依冷却反复生效，未设一生次数上限。[祝福与庇护](../scripts/combat/magic_abilities.gd#L83) · [跟随目标](../scripts/combat/magic_abilities.gd#L132) |

## 传奇时代

| 单位与配置 | 本体 → 普通目标，普通命中 | 攻城 | 能力、触发条件及实现 |
| --- | --- | ---: | --- |
| [圣殿骑士](../resources/units/templar.tres#L12) | 地 → 地，物理 7 | 7 | 生命低于 50%，且满足两种威胁条件之一（最近受击，或可攻击本层的敌人进入双方射程中的较大者）时，为自己加 16 点盾，最多 3 秒，冷却 12 秒。与大魔导师共用屏障判定，无风暴配置。[屏障与威胁检测](../scripts/combat/magic_abilities.gd#L46) |
| [冰霜巨人](../resources/units/frost_giant.tres#L12) | 地 → 地，物理 10 | 10 | 自身 15% 物理减伤。地面普攻对敌兵施加 2 秒迟缓，移速 ×0.75、普通行动间隔 ×1.10。大型、重甲标签，重型击败经验。与冰霜术士共用迟缓覆盖规则。[受击](../scripts/combat/combat_abilities.gd#L7) · [迟缓](../scripts/combat/unit_effects.gd#L66) |
| [飞龙](../resources/units/wyvern.tres#L12) | 空 → 地，物理 12 | 12 | 240 内索敌；120 内优先合法远程或治疗者。自身连续前进 110 可使下一次有效攻击 ×1.5，冷却 6 秒，充足冲锋攻城扣 18。可以被防空命中，自己无法打空敌。[后排偏好](../scripts/combat/simulation.gd#L631) · [冲锋](../scripts/combat/unit.gd#L128) |
| [天翼战士](../resources/units/sky_warrior.tres#L12) | 地 → 地空，物理 10 | 10 | 自身在地面。普通射程 200 内优先空敌，命中空敌时 ×1.5，即基础 15；射程外的空敌不会压过更近的可攻击地面敌人。[优先级](../scripts/combat/simulation.gd#L631) · [对空倍率](../scripts/combat/simulation.gd#L801) |
| [雷霆巨人](../resources/units/thunder_giant.tres#L12) | 地 → 地空，魔法 13 | 13 | 有效普通命中敌兵后，可从上次命中点向 85 内最近的另一名合法敌人跳电。最多两跳，依次 9、6，已访问目标去重。至少发生一跳才开启 6 秒冷却。无首个敌兵或无跳转对象时保留技能。[触发入口](../scripts/combat/simulation.gd#L792) · [逐跳](../scripts/combat/legendary_abilities.gd#L7) |
| [凤凰](../resources/units/phoenix.tres#L13) | 空 → 地空，魔法 12 | 12 | 245 内索敌，每个体第一次致命伤时以原实例恢复 35% 最大生命，52 血取整为 18。中断自己的攻击，清空效果、针对旧生命的挥击锁定和本步治疗，重走普攻冷却。人口及序号保留，第二次致命伤才移除并结算击败经验。火球普攻无灼烧字段。[致命伤拦截](../scripts/combat/simulation.gd#L529) · [涅槃](../scripts/combat/unit.gd#L159) |
| [星辉魔炮](../resources/units/star_cannon.tres#L12) | 地 → 地，物理 16 | 28 | 城堡倍率 1.75。门进入 290 射程后只理会 100 内地面兵，否则优先攻城。部署时开始等 8 个正式战斗秒；准备好时下次有效攻城额外加 16，共 44。向士兵开火保留蓄能。[索敌](../scripts/combat/simulation.gd#L618) · [初始时钟](../scripts/combat/unit.gd#L52) · [消耗](../scripts/combat/simulation.gd#L774) |
| [远古龙王（英雄）](../resources/units/dragon_king.tres#L13) | 空 → 地空，魔法 21 | 28 | 280 内索敌。普通攻城 ×1.35 后取整。敌兵进入 140 时可朝其独立吐息，半角 35°，按距龙王由近到远取扇内最多四个合法敌兵，各受 26，冷却 10 秒。城堡不触发龙息。[独立判定](../scripts/combat/simulation.gd#L482) · [扇形筛选](../scripts/combat/legendary_abilities.gd#L34) |
| [星辉女王（英雄）](../resources/units/star_queen.tres#L12) | 地 → 地空，魔法 13 | 13 | 145 内至少一名其他友军生命 ≤80% 时，治疗最多三个最低生命比例的伤员，每人 26；最低者另得 20 点盾，持续 4 秒。施法当步消耗次数，即使被治疗者随后死于同一步。冷却 7.5 秒，每次部署最多六次祝福，耗尽后仍普攻。友疗涵盖地空兵与英雄；未设精灵女王的群体庇护。[施法与次数](../scripts/combat/magic_abilities.gd#L83) · [盾覆盖](../scripts/combat/unit_effects.gd#L90) |

## 容易误判的能力边界

- **已实现并经过测试**。攻击演出、技能演出和战斗结算是三个观察入口。普通射手、魔炮的飞行图形不延迟普攻命中，城防箭则有真正的飞行时间。投石车的石弹、岩石巨怪的震地、凤凰与龙王的火球均不能据画面推导出额外伤害。祭司实际增加生命后才画治疗标识。[表现订阅](../scripts/combat/battle_figures.gd#L60) · [命中特效分派](../scripts/combat/battle_figures.gd#L127) · [城防箭](../scripts/combat/castle_defense.gd#L40) · [全员实际时序回归](../tests/roster_timing_smoke.gd#L108)
- **已实现并经过测试**。凤凰是唯一有一次自身致命伤恢复的移动单位。**尚未实现**的机制包括让已离场的友军复活、以治疗恢复城堡耐久，以及通过兵种技能派生新单位。祭司与两位女王针对存活友军，自身涅槃也没有第二笔人口或召唤交易。[凤凰专项](../tests/legendary_units_smoke.gd#L96) · [购买入口](../scripts/combat/simulation.gd#L362) · [最终伤亡和治疗](../scripts/combat/simulation.gd#L529)
- **已实现并经过测试**。精灵女王的自然庇护属于临时减伤；圣殿骑士、大魔导师及星辉女王的盾共用单一吸收量。较小的盾不能替换仍然更强的剩余量，其他有效施盾写入新的量与时长，不叠加数值。物理光环在护甲查询时按位置计算，离开后即时失效。[光环回归](../tests/knight_units_smoke.gd#L168) · [祝福与庇护](../tests/magic_units_smoke.gd#L260) · [传奇护盾](../tests/legendary_units_smoke.gd#L158)
- **仅有设计规划**。把现有平铺的能力属性及触发逻辑迁成可挂载资源。本清单中的 `AttackTiming` 和外观配置已经独立，不能据此推断通用能力系统已经完成。战斗专项和阶段二全量结果提供历史验证依据；教室可读性与双人真机手感仍属**已实现但未充分测试**的设备体验。[数值和时序边界](TECHNICAL_ARCHITECTURE.md#移动单位攻击时钟与动画采样) · [阶段 1B 验收](reviews/phase-1b-matchups.md) · [阶段二验收](DEVELOPMENT_LOG.md#阶段二完整回归)
