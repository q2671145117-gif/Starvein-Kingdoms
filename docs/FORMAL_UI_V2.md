# 正式 UI V2.0 美术与实机验收

本次候选从 `stage-sprite-gen` 的 `2da2d8cbd8b1599ab448ee32a8b52cc82f96aff8` 开发。验收入口是 Godot 4.7.2 的项目主场景。打开游戏后可依次看标题淡入、按住开始入口、切换两种模式、进入对局。教师设置可从主菜单和模式选择进入，保存后回到来时页面。

本页记录正式 UI V2.0 首次候选的画面。后续模式选择返工的运行图与资源见[星辉圣域验收页](reviews/mode-sanctum/README.md)。

## 主菜单与模式选择

暮色河谷以左上紫叶树与右侧山脊孤城形成不对称构图。目光沿河道折向远方，标题落在干净的天光里。LOGO 直接使用已定稿的双冠星纹原图。主入口的衬线文字与银叶饰条分别渲染，按住时只改变可见部分，660 × 148 的触控区保持固定。两侧次级入口使用独立文字按钮，键盘和触摸都有反馈。

模式卡使用相同的 440 × 640 触控区。单人卡画的是少年骑士与发条机关，双人卡画的是蓝红两方的骑士。插画之外的标题、实际班级和难度由运行时渲染。焦点用局部边缘提亮与位置变化呈现，按住时画面短促内收。两种模式沿用原先的人机、同屏入口。

| 接入资源 | 用途及实际处理 |
| --- | --- |
| `assets/ui/title_v2/landscape/river_at_dawn.webp` | 原创河谷底画。原稿 1672 × 941，等比适配为 1920 × 1080 运行纹理。画面中的远城与天空固定。 |
| `mist_high.png`、`mist_low.png`、`harebells.png`、`drifting_petal.png` | 两张独立透明雾层、风动花枝和复用的花瓣。绘制范围、位置和运动节奏各自配置。 |
| `landscape/dawn_light.gdshader`、`scenes/ui/vesper_landscape.tscn` | 暖色天空与水面随晨光缓慢变化。AnimationPlayer 的 120 秒循环驱动远近层，前景花瓣在画面边缘淡出。菜单和模式页复用同一场景，教师页使用底画静帧。 |
| `starvein-ui/stage1_menu/logo.png`、`menu/logo_finish_mask.png`、`menu/logo_finish.gdshader` | 原版 LOGO 加金属、宝石、星芒三个局部遮罩通道。金属扫光周期 6.4 秒，0.86 秒淡入；中英文标题区域保留原色。 |
| `menu/silver_willow.webp`、`menu/willow_light.gdshader`、`menu/frontispiece.otf` | 独立银叶饰条、缓慢呼吸光和中文衬线字体子集。按压 75 毫秒，释放回弹 140 毫秒。次级入口复用 `title_aux_action.tscn`。 |
| `modes/clockwork_trial.webp`、`modes/banner_duel.webp`、`modes/card_ink.gdshader` | 独立的 704 × 1024 透明卡面，原比例显示，动态文字与输入各自独立。 |

美术使用本次会话的内置图像工具生成原创插画。裁切、透明纹理处理、缩放、字体子集及导入由本地工具完成。标题用字来自 Noto Serif CJK，随工程提供 SIL Open Font License。运行资源位于 `assets/ui/title_v2/`，字体来源见 [OFL.txt](../assets/fonts/OFL.txt)。

## 教师设置与旧配置

| 页面 | 内容 |
| --- | --- |
| 教学设置 | 班级、幼儿预设、新手引导、教学统计、数字提示、答错锁定及答案展示时长 |
| 对局设置 | 电脑难度、人口、城堡防御、时代进化、备战时长、采集周期、飘字及奖励规则显示 |
| 题型选择 | 当前班级默认题型、可选拓展及恢复本班题型 |
| 独立音频设置 | 五路音量和静音，并支持预览、取消及保存 |

读题按钮、题目朗读请求和系统朗读调用已移除。旧设置里的 `voice_enabled` 和 `auto_summon_default` 在加载时被忽略，显式保存时清理。普通与幼儿预设的新局、重开均由人类玩家手动召唤。电脑的三档决策和底层自动召唤接口继续单独运行。语音反馈总线仍供其他已配置的提示音使用。

## 专业技能的实际使用

| 技能 | 在本轮的应用 |
| --- | --- |
| `router`、`create-game-assets` | 选择本次标题、触控与运行性能所需的工作流，按底画、透明前景、卡面和局部遮罩导出独立资源 |
| `game-ui-ux`、`godot-ui-control` | 保留一个标题页主入口，为次级项设置焦点与触区，教师页用标签切换和既有主题材质 |
| `godot-animation`、`game-feel` | 用场景时间轴控制可循环运动，按钮按压时只移动视觉子节点，同一属性由同一动画维护 |
| `godot-shaders`、`shader-programming` | 使用 Compatibility 可用的 CanvasItem 材质，将光泽限制在实际金属、宝石、暖色颜料及绘制边缘内 |
| `input-systems`、`performance-optimization` | 校验装饰层输入穿透、多点触控、键盘焦点和触区边界，用同机同尺寸对照帧时、绘制次数和纹理内存 |

## 真实画面与性能

[主菜单](reviews/formal-ui-v2/menu.webp) · [开始键按住](reviews/formal-ui-v2/start-pressed.webp) · [单人选中](reviews/formal-ui-v2/mode-solo.webp) · [双人选中](reviews/formal-ui-v2/mode-duel.webp) · [双人卡按住](reviews/formal-ui-v2/mode-duel-pressed.webp)

[教学设置](reviews/formal-ui-v2/teacher.webp) · [对局设置](reviews/formal-ui-v2/teacher-match.webp) · [题型选择](reviews/formal-ui-v2/teacher-forms.webp) · [音频设置](reviews/formal-ui-v2/teacher-audio.webp)

三段 14.8 秒视频由 Godot 实际场景以 30 FPS 输出，每段 444 帧。LOGO 视频裁自同一次标题界面录制。原始 PNG 随试玩验收包交付。[完整主界面](reviews/formal-ui-v2/menu-motion.mp4) · [独立背景](reviews/formal-ui-v2/landscape-motion.mp4) · [LOGO 局部](reviews/formal-ui-v2/logo-motion.mp4)

在 Godot 4.7.2、1920 × 1080、GL Compatibility、Mesa llvmpipe 四线程软件渲染环境测量。每个版本预热 50 帧，连续记录三轮各 180 帧。计时期间关闭垂直同步与帧率限制，未同时录屏。FPS 为帧时均值的倒数。

| 主菜单 | 平均帧时 | P95 | 平均 FPS | 绘制调用/帧 | 纹理内存 |
| --- | ---: | ---: | ---: | ---: | ---: |
| 基线 | 16.93 ms | 21.72 ms | 59.06 | 11 | 51.55 MiB |
| V2 动态菜单 | 20.20 ms | 28.32 ms | 49.51 | 16 | 47.41 MiB |

新版平均每帧多用 3.27 毫秒，P99 为 39.54 毫秒。背景循环首尾的 1920 × 1080 真实截帧逐像素一致。节点数在三个采样窗口均为 33。物理触控屏触感及目标 Windows 一体机的 GPU 帧时仍需现场试玩。[逐轮性能记录](reviews/formal-ui-v2/menu-performance.json)

## 专项回归

Godot 4.7.2 无窗口运行 24 个套件，6,105 项断言通过，0 项失败，0 条引擎错误。覆盖菜单导航、背景循环、旧档迁移、三档电脑、人类手动召唤、教学统计、音频设置与五首音乐、双人触控、题板和矿工回城入账。另在图形窗口执行 48 项操作检查（主菜单及模式 34 项、教师设置 14 项），包括按住和释放按钮、分别进入单人和双人实战。几何与点击都以真实控件为准。[分套件结果](reviews/formal-ui-v2/regressions.tsv)
