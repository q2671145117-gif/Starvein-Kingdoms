# 28 种正式动作覆盖

使用实际对战名册读取三时代全部可召唤单位，逐一验证蓝红原图、攻防数据引用、生产绘制入口及独立画师。各行链接到同一单位的实际运行影片与绘制脚本。步数按 60 Hz、从合法起手开始计算。“连续”表示旧样板在内部采样连续进度，F6 没有单独上报该动作的姿态编号。[运行登记](roster_audit.gd)

## 骑士时代

| 单位 | 实战动作与能力 | 释放步 / 画师姿态索引（从 0 计） | 角色绘制器 |
| --- | --- | ---: | --- |
| [剑士](../phase-6e-0/swordsman.mp4) | 步伐、抬剑、挥砍 · [动作帧](../phase-6e-0/swordsman-frames.webp) | 18 / 4 | [swordsman_motion.gd](../../../scripts/visuals/pilots/swordsman_motion.gd) |
| [盾骑士](../phase-6e-1/knight.mp4) | 盾架、单手斩击 · [动作帧](../phase-6e-1/knight-frames.webp) | 18 / 4 | [guard_knight.gd](../../../scripts/visuals/knight_age/guard_knight.gd) |
| [弓箭手](../phase-6e-1/archer.mp4) | 搭箭、拉弓、松弦 · [动作帧](../phase-6e-1/archer-frames.webp) | 26 / 16 | [bows_archer.gd](../../../scripts/visuals/knight_age/bows_archer.gd) |
| [长枪兵](../phase-6e-1/spearman.mp4) | 双手刺枪与收枪 · [动作帧](../phase-6e-1/spearman-frames.webp) | 19 / 12 | [pole_spearman.gd](../../../scripts/visuals/knight_age/pole_spearman.gd) |
| [轻骑兵](../phase-6e-1/light_cavalry.mp4) | 战马跑步、骑枪冲锋 · [动作帧](../phase-6e-1/light_cavalry-frames.webp) | 17 / 12 | [pole_light_cavalry.gd](../../../scripts/visuals/knight_age/pole_light_cavalry.gd) |
| [重弩手](../phase-6e-1/crossbowman.mp4) | 弩机释放与装填 · [动作帧](../phase-6e-1/crossbowman-frames.webp) | 36 / 18 | [machine_crossbowman.gd](../../../scripts/visuals/knight_age/machine_crossbowman.gd) |
| [投石车](../phase-6e-1/catapult.mp4) | 轮轴、投臂与抛石 · [动作帧](../phase-6e-1/catapult-frames.webp) | 77 / 24 | [machine_catapult.gd](../../../scripts/visuals/knight_age/machine_catapult.gd) |
| [皇家骑士长](../phase-6e-1/captain.mp4) · 英雄 | 长剑与盾牌、前排保护光环 · [动作帧](../phase-6e-1/captain-frames.webp) | 22 / 4 | [guard_captain.gd](../../../scripts/visuals/knight_age/guard_captain.gd) |
| [神射手](../phase-6e-1/sharpshooter.mp4) · 英雄 | 长弓释放、穿透多个已选目标 · [动作帧](../phase-6e-1/sharpshooter-frames.webp) | 22 / 16 | [bows_sharpshooter.gd](../../../scripts/visuals/knight_age/bows_sharpshooter.gd) |

## 魔法时代

| 单位 | 实战动作与能力 | 释放步 / 画师姿态索引（从 0 计） | 角色绘制器 |
| --- | --- | ---: | --- |
| [魔剑士](../phase-6e-2/magic_swordsman.mp4) | 魔刃斩击与相邻目标横扫 · [动作帧](../phase-6e-2/magic_swordsman-frames.webp) | 22 / 4 | [terra_magic_swordsman.gd](../../../scripts/visuals/magic_age/terra_magic_swordsman.gd) |
| [魔法师](../phase-6e-0/mage.mp4) | 杖端蓄能、法弹与范围命中 · [动作帧](../phase-6e-0/mage-frames.webp) | 42 / 连续 | [mage_motion.gd](../../../scripts/visuals/pilots/mage_motion.gd) |
| [岩石巨怪](../phase-6e-2/golem.mp4) | 重步、重拳、石片退场 · [动作帧](../phase-6e-2/golem-frames.webp) | 51 / 4 | [terra_golem.gd](../../../scripts/visuals/magic_age/terra_golem.gd) |
| [冰霜术士](../phase-6e-2/frost_mage.mp4) | 结晶施法、命中迟缓 · [动作帧](../phase-6e-2/frost_mage-frames.webp) | 36 / 16 | [arcane_frost_mage.gd](../../../scripts/visuals/magic_age/arcane_frost_mage.gd) |
| [狮鹫](../phase-6e-2/griffin.mp4) | 双翼与尾部飞行、扑击 · [动作帧](../phase-6e-2/griffin-frames.webp) | 25 / 12 | [wing_griffin.gd](../../../scripts/visuals/magic_age/wing_griffin.gd) |
| [精灵祭司](../phase-6e-2/priest.mp4) | 双手花杖、实际恢复后显色 · [动作帧](../phase-6e-2/priest-frames.webp) | 27 / 16 | [grove_priest.gd](../../../scripts/visuals/magic_age/grove_priest.gd) |
| [火焰精灵](../phase-6e-2/fire_spirit.mp4) | 翼拍、口部喷焰与真实灼烧 · [动作帧](../phase-6e-2/fire_spirit-frames.webp) | 30 / 12 | [wing_fire_spirit.gd](../../../scripts/visuals/magic_age/wing_fire_spirit.gd) |
| [大魔导师](../phase-6e-2/archmage.mp4) · 英雄 | 普通奥术、屏障与风暴 · [动作帧](../phase-6e-2/archmage-frames.webp) | 41 / 16 | [arcane_archmage.gd](../../../scripts/visuals/magic_age/arcane_archmage.gd) |
| [精灵女王](../phase-6e-2/elf_queen.mp4) · 英雄 | 自然施法、祝福与结界 · [动作帧](../phase-6e-2/elf_queen-frames.webp) | 34 / 19 | [grove_queen.gd](../../../scripts/visuals/magic_age/grove_queen.gd) |

## 传奇时代

| 单位 | 实战动作与能力 | 释放步 / 画师姿态索引（从 0 计） | 角色绘制器 |
| --- | --- | ---: | --- |
| [圣谕骑士](templar.mp4) | 剑与盾、受威胁时的护盾 · [动作帧](templar-frames.webp) | 17 / 4 | [titan_templar.gd](../../../scripts/visuals/legendary_age/titan_templar.gd) |
| [永冻泰坦](frost_giant.mp4) | 霜拳与命中迟缓 · [动作帧](frost_giant-frames.webp) | 44 / 4 | [titan_frost_giant.gd](../../../scripts/visuals/legendary_age/titan_frost_giant.gd) |
| [苍穹翼龙](wyvern.mp4) | 飞行与蓄力俯冲 · [动作帧](wyvern-frames.webp) | 21 / 12 | [sky_wyvern.gd](../../../scripts/visuals/legendary_age/sky_wyvern.gd) |
| [神谕天卫](sky_warrior.mp4) | 羽翼地面战士、对空枪击 · [动作帧](sky_warrior-frames.webp) | 23 / 18 | [sentinel_motion.gd](../../../scripts/visuals/legendary_age/sentinel_motion.gd) |
| [雷霆泰坦](thunder_giant.mp4) | 主击与最多两段链闪 · [动作帧](thunder_giant-frames.webp) | 40 / 4 | [titan_thunder_giant.gd](../../../scripts/visuals/legendary_age/titan_thunder_giant.gd) |
| [曜日神凰](phoenix.mp4) | 展翼、太阳之火、一次涅槃 · [动作帧](phoenix-frames.webp) | 32 / 12 | [sky_phoenix.gd](../../../scripts/visuals/legendary_age/sky_phoenix.gd) |
| [天穹裁决者](star_cannon.mp4) | 悬浮蓄能、城门追加裁决 · [动作帧](star_cannon-frames.webp) | 72 / 23 | [astral_cannon.gd](../../../scripts/visuals/legendary_age/astral_cannon.gd) |
| [太古龙神](dragon_king.mp4) · 英雄 | 飞行、普攻与独立锥形龙息 · [动作帧](dragon_king-frames.webp) | 42 / 12 | [sky_dragon_king.gd](../../../scripts/visuals/legendary_age/sky_dragon_king.gd) |
| [永恒星神](star_queen.mp4) · 英雄 | 星辰施法、受限祝福与护盾 · [动作帧](star_queen-frames.webp) | 32 / 18 | [astral_queen.gd](../../../scripts/visuals/legendary_age/astral_queen.gd) |
| [无极剑仙](../phase-6e-0/wuji_sword_immortal.mp4) · 英雄 | 低空御剑、剑意、万剑归宗及剑气护体 · [动作帧](../phase-6e-0/wuji_sword_immortal-frames.webp) | 23 / 连续 | [wuji_motion.gd](../../../scripts/visuals/pilots/wuji_motion.gd) |

无极剑仙的“释放步”是飞剑离手时刻，目标实际扣血及剑意累计由随后飞剑到达决定。祭司从召唤到首次治疗还要满足原有的治疗等待周期。所有单位均保留原图。角色动作、技能纹理及退场效果只读取战斗事件。[逐步时序](verification.md)
