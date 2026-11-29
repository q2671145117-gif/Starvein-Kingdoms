# 阶段 6B · 全兵种正式静态立绘

本版采用项目方提供的《角色.7z》内的 28 张定稿。骑士 9、魔法 9、传奇 10，合计 21 个普通席位、7 名英雄。6B 交付时，无极剑仙以独立的传奇展示席位供 F6 查看。6C 已开放实战，沿用同一份原图和低空悬浮锚点，按六柄背剑的位置点亮剑意。[当前动作接入](ANIMATION_SYSTEM.md)

## 原件、主图和兵种 ID

原件逐字节归档在 `art_sources/<id>/phase6b_original.png`。运行图为同目录名下的 `assets/art/units/<id>/formal.png`。九个骑士时代单位及狮鹫的局部红方版本使用 `formal_red.png`，其余保留本体固有色，用镜像、阵营血条和地面标记识别双方。兵牌和英雄头像从相同正式人设取景。

| 时代 | 游戏名称 | 稳定 ID | 压缩包原名 | 工程资源 |
| --- | --- | --- | --- | --- |
| 骑士 | 剑士 | `swordsman` | 蓝围巾 chibi 骑士挥剑 pose.png | [原件](../art_sources/swordsman/phase6b_original.png) · [立绘](../assets/art/units/swordsman/formal.png) · [外观](../resources/visuals/units/swordsman.tres) |
| 骑士 | 盾骑士 | `knight` | 蓝金重甲骑士与巨剑盾牌.png | [原件](../art_sources/knight/phase6b_original.png) · [立绘](../assets/art/units/knight/formal.png) · [外观](../resources/visuals/units/knight.tres) |
| 骑士 | 弓箭手 | `archer` | 蓝披风金发精灵弓手.png | [原件](../art_sources/archer/phase6b_original.png) · [立绘](../assets/art/units/archer/formal.png) · [外观](../resources/visuals/units/archer.tres) |
| 骑士 | 长枪兵 | `spearman` | 蓝色羽饰长枪骑士.png | [原件](../art_sources/spearman/phase6b_original.png) · [立绘](../assets/art/units/spearman/formal.png) · [外观](../resources/visuals/units/spearman.tres) |
| 骑士 | 轻骑兵 | `light_cavalry` | 直线骑士与飞奔战马.png | [原件](../art_sources/light_cavalry/phase6b_original.png) · [立绘](../assets/art/units/light_cavalry/formal.png) · [外观](../resources/visuals/units/light_cavalry.tres) |
| 骑士 | 重弩手 | `crossbowman` | 卡通矮人重弩猎手.png | [原件](../art_sources/crossbowman/phase6b_original.png) · [立绘](../assets/art/units/crossbowman/formal.png) · [外观](../resources/visuals/units/crossbowman.tres) |
| 骑士 | 投石车 | `catapult` | 可爱中世纪投石机插画.png | [原件](../art_sources/catapult/phase6b_original.png) · [立绘](../assets/art/units/catapult/formal.png) · [外观](../resources/visuals/units/catapult.tres) |
| 骑士 | 皇家骑士长 | `captain` | 蓝金百合纹章骑士英雄单位.png | [原件](../art_sources/captain/phase6b_original.png) · [立绘](../assets/art/units/captain/formal.png) · [外观](../resources/visuals/units/captain.tres) |
| 骑士 | 神射手 | `sharpshooter` | 蓝色花饰银发弓手英雄单位.png | [原件](../art_sources/sharpshooter/phase6b_original.png) · [立绘](../assets/art/units/sharpshooter/formal.png) · [外观](../resources/visuals/units/sharpshooter.tres) |
| 魔法 | 魔剑士 | `magic_swordsman` | 直线魔剑士：蓝翼与紫晶之剑.png | [原件](../art_sources/magic_swordsman/phase6b_original.png) · [立绘](../assets/art/units/magic_swordsman/formal.png) · [外观](../resources/visuals/units/magic_swordsman.tres) |
| 魔法 | 岩石巨怪 | `golem` | 蓝晶苔岩巨人.png | [原件](../art_sources/golem/phase6b_original.png) · [立绘](../assets/art/units/golem/formal.png) · [外观](../resources/visuals/units/golem.tres) |
| 魔法 | 魔法师 | `mage` | 透明背景的紫晶月环精灵法师.png | [原件](../art_sources/mage/phase6b_original.png) · [立绘](../assets/art/units/mage/formal.png) · [外观](../resources/visuals/units/mage.tres) |
| 魔法 | 冰霜术士 | `frost_mage` | 冰晶雪花杖的霜语法师.png | [原件](../art_sources/frost_mage/phase6b_original.png) · [立绘](../assets/art/units/frost_mage/formal.png) · [外观](../resources/visuals/units/frost_mage.tres) |
| 魔法 | 狮鹫 | `griffin` | 蓝金纹章飞翔狮鹫.png | [原件](../art_sources/griffin/phase6b_original.png) · [立绘](../assets/art/units/griffin/formal.png) · [外观](../resources/visuals/units/griffin.tres) |
| 魔法 | 精灵祭司 | `priest` | 可爱精灵德鲁伊与翠晶法杖.png | [原件](../art_sources/priest/phase6b_original.png) · [立绘](../assets/art/units/priest/formal.png) · [外观](../resources/visuals/units/priest.tres) |
| 魔法 | 火焰精灵 | `fire_spirit` | 悬浮微笑的火焰幼龙.png | [原件](../art_sources/fire_spirit/phase6b_original.png) · [立绘](../assets/art/units/fire_spirit/formal.png) · [外观](../resources/visuals/units/fire_spirit.tres) |
| 魔法 | 大魔导师 | `archmage` | 星辉法师与垂直天穹法杖.png | [原件](../art_sources/archmage/phase6b_original.png) · [立绘](../assets/art/units/archmage/formal.png) · [外观](../resources/visuals/units/archmage.tres) |
| 魔法 | 精灵女王 | `elf_queen` | 森林精灵女王与生命魔法.png | [原件](../art_sources/elf_queen/phase6b_original.png) · [立绘](../assets/art/units/elf_queen/formal.png) · [外观](../resources/visuals/units/elf_queen.tres) |
| 传奇 | 圣谕骑士 | `templar` | 三视角红十字圣殿骑士披风剑士.png | [原件](../art_sources/templar/phase6b_original.png) · [立绘](../assets/art/units/templar/formal.png) · [外观](../resources/visuals/units/templar.tres) |
| 传奇 | 永冻泰坦 | `frost_giant` | 永冻泰坦：冰晶王者.png | [原件](../art_sources/frost_giant/phase6b_original.png) · [立绘](../assets/art/units/frost_giant/formal.png) · [外观](../resources/visuals/units/frost_giant.tres) |
| 传奇 | 苍穹翼龙 | `wyvern` | 冰蓝风翼飞龙凌空展翅.png | [原件](../art_sources/wyvern/phase6b_original.png) · [立绘](../assets/art/units/wyvern/formal.png) · [外观](../resources/visuals/units/wyvern.tres) |
| 传奇 | 神谕天卫 | `sky_warrior` | 神圣羽翼铠甲骑士.png | [原件](../art_sources/sky_warrior/phase6b_original.png) · [立绘](../assets/art/units/sky_warrior/formal.png) · [外观](../resources/visuals/units/sky_warrior.tres) |
| 传奇 | 雷霆泰坦 | `thunder_giant` | 雷霆泰坦：蓝焰裂晶战神.png | [原件](../art_sources/thunder_giant/phase6b_original.png) · [立绘](../assets/art/units/thunder_giant/formal.png) · [外观](../resources/visuals/units/thunder_giant.tres) |
| 传奇 | 曜日神凰 | `phoenix` | 曜日神凰：流光耀世展翅 马会_.png | [原件](../art_sources/phoenix/phase6b_original.png) · [立绘](../assets/art/units/phoenix/formal.png) · [外观](../resources/visuals/units/phoenix.tres) |
| 传奇 | 天穹裁决者 | `star_cannon` | 星环天穹魔导星舰.png | [原件](../art_sources/star_cannon/phase6b_original.png) · [立绘](../assets/art/units/star_cannon/formal.png) · [外观](../resources/visuals/units/star_cannon.tres) |
| 传奇 | 太古龙神 | `dragon_king` | 星辉神圣天龙展翼彩在线.png | [原件](../art_sources/dragon_king/phase6b_original.png) · [立绘](../assets/art/units/dragon_king/formal.png) · [外观](../resources/visuals/units/dragon_king.tres) |
| 传奇 | 永恒星神 | `star_queen` | 永恒星辰女神祭坛.png | [原件](../art_sources/star_queen/phase6b_original.png) · [立绘](../assets/art/units/star_queen/formal.png) · [外观](../resources/visuals/units/star_queen.tres) |
| 传奇 | 无极剑仙 | `wuji_sword_immortal` | 无极剑仙·七剑天阵.png | [原件](../art_sources/wuji_sword_immortal/phase6b_original.png) · [立绘](../assets/art/units/wuji_sword_immortal/formal.png) · [外观](../resources/visuals/units/wuji_sword_immortal.tres) |

## 接入与检查

- 使用透明 PNG 保留原始宽高比。大魔导师的白底运行副本去除了边缘连通背景并修整轮廓，原件保留。武器、尾巴、翅尖、光环和头饰随同立绘收入运行图。
- 在对应的外观资源分别配置 `standee_height`、`standee_foot_anchor` 和兵牌取景。地面单位对齐脚底，骑兵对齐马蹄，投石车对齐车轮。飞行单位使用各自的身体支点。巨怪、泰坦、幼龙、星舰与人形各自配置尺寸。
- 苍穹翼龙和曜日神凰使用飞行表现。太古龙神沿用空中层。天穹裁决者的无轮星舰与永恒星神使用低空视觉偏移，地面判定沿用原资源。无极剑仙使用同类视觉配置，保留主剑及七剑阵的完整轮廓。神谕天卫保有羽翼并站在地面。
- 当前对局中剑士也使用本阶段统一造型。旧 14 帧剪辑与骑士时代旧静态图保存在原位置。使用 F6 可切换旧素材核对攻击剪辑和命中标记。阶段 6B 接入静态美术，正式动作序列仍需逐兵种制作。
- 在 F5 的本地双人对局检查两个阵营与三时代兵牌。在 F6 的动画预览逐个检查完整轮廓、队色、武器和低空锚点。缩放与锚点记录在各单位外观资源中。[外观目录](../resources/visuals/units) · [动画接入](ANIMATION_SYSTEM.md)

[骑士时代实战](reviews/phase-6b/knight-battle-1920x1080.png) · [魔法时代实战](reviews/phase-6b/magic-battle-1920x1080.png) · [传奇时代实战](reviews/phase-6b/legendary-battle-1920x1080.png) · [无极剑仙 F6 预览](reviews/phase-6b/wuji-sword-immortal-f6-1920x1080.png)

## 6D-1 战场体型校准

下表按 1920×1080、蓝方待机、原图 Alpha 大于零的包围框计算，含武器、翅膀与画内辉光，不含血条、影子和实时技能。红方使用相同缩放，720p 显示宽高各乘 2/3。数值用于下批素材校对。

| 时代 | 角色 | 含装备宽×高（逻辑 px） | 地空与视觉定位 |
| --- | --- | ---: | --- |
| 骑士 | 剑士 | 112×107 | 地面 |
| 骑士 | 盾骑士 | 123×118 | 地面 |
| 骑士 | 弓箭手 | 113×105 | 地面 |
| 骑士 | 长枪兵 | 161×112 | 地面 |
| 骑士 | 轻骑兵 | 150×115 | 地面 |
| 骑士 | 重弩手 | 114×103 | 地面 |
| 骑士 | 投石车 | 130×104 | 地面 |
| 骑士 | 皇家骑士长 | 144×133 | 地面 |
| 骑士 | 神射手 | 140×124 | 地面 |
| 魔法 | 魔剑士 | 143×121 | 地面 |
| 魔法 | 岩石巨怪 | 187×151 | 地面 |
| 魔法 | 魔法师 | 97×118 | 地面 |
| 魔法 | 冰霜术士 | 101×127 | 地面 |
| 魔法 | 狮鹫 | 155×117 | 飞行 |
| 魔法 | 精灵祭司 | 97×109 | 地面 |
| 魔法 | 火焰精灵 | 113×110 | 地面 |
| 魔法 | 大魔导师 | 108×136 | 地面 |
| 魔法 | 精灵女王 | 145×146 | 地面 |
| 传奇 | 圣谕骑士 | 121×134 | 地面 |
| 传奇 | 永冻泰坦 | 168×158 | 地面 |
| 传奇 | 苍穹翼龙 | 221×124 | 飞行 |
| 传奇 | 神谕天卫 | 137×148 | 地面 |
| 传奇 | 雷霆泰坦 | 133×162 | 地面 |
| 传奇 | 曜日神凰 | 201×136 | 飞行 |
| 传奇 | 天穹裁决者 | 177×118 | 地面 · 悬浮表现 |
| 传奇 | 太古龙神 | 251×167 | 飞行 |
| 传奇 | 永恒星神 | 212×163 | 地面 · 悬浮表现 |
| 传奇 | 无极剑仙 | 123×154 | 地面 · 悬浮表现 |
