# 三个动画样板 · 试玩反馈整改

基线为 `stage-animation-collection-polish-v1` 的 `868a1e52ad4c3b61b9bf4cf4936493b0acbf2e75`。本候选供人工评价运动连贯性、风压可读性和题板布局。下列战斗演示均取自 Godot 游戏视口，交战双方和伤害结算都在运行。左右并排的细节录像标出了版本或阵营。慢放重复显示同一批原始画格。

| 验收项 | 观察时刻 | 实录 |
| --- | --- | --- |
| 主菜单 | 前 1.2 秒看动态背景，1.2–2.4 秒看双王冠、标题、藤蔓和顶部星辰同时淡入，之后观察局部金属光泽。开始按钮从入场即可操作。 | [1920×1080 菜单](menu-logo.mp4) |
| 剑士 | 旧版与候选走同一路线，依次播放六个连续步态循环的原速和半速。第二段录像包含最后一步停稳、起手、命中与收势。 | [步态对照](swordsman-gait.mp4) · [衔接对照](swordsman-fight.mp4) · [全场原速](swordsman-field.mp4) |
| 魔法师 | 杖顶聚能沿施法方向前引，在真实命中帧绽开。实战相距较近，请着重看红蓝两个镜头中杖头与受击处的区别。 | [红蓝施法](mage-attack.mp4) · [全场原速](mage-field.mp4) · [命中前后九帧](mage-contact.webp) |
| 苍穹翼龙 | 同一次对局先满足冲锋条件，再进行普通攻击。观察张嘴、喉部到唇尖的方向、贴近目标时的短程风压以及随后的散流。 | [红蓝两种吐息](wyvern-attack.mp4) · [全场原速](wyvern-field.mp4) · [冲锋接触帧](wyvern-contact.webp) · [普通接触帧](wyvern-ordinary-contact.webp) |
| 采集提示 | 单人有效轨道由 170 增至 322 像素，轨道中心与题区中线同为 Y=796。双人双方保持 170 像素轨道。对照图依次显示前往矿山、采矿、运回城堡。 | [单人全屏](collection-solo-full.webp) · [双人全屏](collection-duo-full.webp) · [三种状态对照](collection-layout-comparison.webp) |

## 验证与制作记录

- [剑士抽搐根因及处理](swordsman.md) · [头部质心逐帧读数](gait-measurements.json)
- [特效实现与素材记录](effects.md) · [魔法师获验收资源的 20 项 SHA-256](mage-approved.sha256)
- [采集提示实际位置、尺寸及触控检查](collection-layout.md)
- [独立美术复审](art-review.md) · [渲染性能及测试环境](performance.md) · [运行专项测试](regression.md)
- 红蓝两方的攻击、命中、生命和移动记录分别见[剑士](swordsman-events.json)、[魔法师](mage-events.json)和[翼龙](wyvern-events.json)。录像固定模拟步长为 1/60 秒；文件播放帧率与实测渲染性能分别记录。

## 实际采用的项目技能

| 职责 | 技能及其对应工作 |
| --- | --- |
| 动作与资源处理 | `sprite-gen` 做透明画格、接缝与近重复检查；`generate2dsprite` 的本地质检流程复查帧序与软边；`create-game-assets` 检查图集规格及 Alpha。剑士以既有两方十个步态姿态为源做局部套准。 |
| Godot 与技术美术 | `godot-animation` 用于 LOGO 时间轴和动作阶段衔接；`godot-shaders`、`shader-programming` 用于局部材质遮罩、奥术和风效的流动纹理烘焙；`game-feel` 用于以实际攻击事件组织蓄力、接触和余波。 |
| 题板与触控 | `game-ui-ux`、`godot-ui-control` 用于按可用区域分别排版、测量按钮净空、固定九宫格端帽并保持图标等比。 |
| 独立审查 | `studio-team-polish`、`studio-asset-audit` 用于对原速影片和前后帧进行美术复核；`studio-team-qa`、`studio-perf-profile` 用于真实战斗事件差分、双侧录像和同环境性能对照。 |

实际分工使用项目的 art-director、technical-artist、godot-specialist、ui-programmer 和 qa-lead 职责。战斗素材处理、截图编码及校验使用本地 Godot、FFmpeg、Pillow、NumPy 和 SciPy。

## 复现战斗录像

在已导入的工程中，使用有图形输出的 Godot 4.7.2 和 1920×1080 窗口。例如下列命令记录蓝方剑士，每一帧来自正式战场场景。

```sh
godot --path . --resolution 1920x1080 --audio-driver Dummy \
  -s res://docs/reviews/animation-pilot-review-v2/battle_capture.gd \
  -- /tmp/starvein-review/after film swordsman
```

将 `film` 改为 `opposite` 可录红方，最后一个参数也接受 `mage` 和 `wyvern`。基线用同一夹具运行。整理到 `before`、`before-red`、`after`、`red` 四个目录后，[编码脚本](battle_evidence.py)会先对比逐帧模型状态与事件，再导出对照影片。
