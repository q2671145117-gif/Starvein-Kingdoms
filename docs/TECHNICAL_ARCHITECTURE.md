# 《双王国：星脉之战》技术架构

## 运行环境

工程使用 Godot 4.7.2 标准版、GDScript 和 GL Compatibility 渲染器。根目录的 `project.godot` 定义主场景、输入动作和自动加载节点。逻辑画布是 1920×1080，桌面默认窗口为 1280×720。采用 `canvas_items` 等比缩放，宽高比不同时留边。

## 场景与资源

| 入口或组件 | 职责 |
| --- | --- |
| `scenes/ui/main_menu.tscn` | 默认启动场景，支持进入模式选择和退出程序。 |
| `scenes/ui/mode_select.tscn` | 提供测试战场入口和返回主菜单按钮。 |
| `scenes/battlefield/test_battlefield.tscn` | 显示测试地图、指针坐标和返回按钮。 |
| `scripts/ui/` | 两个菜单控制器处理按钮与焦点。星图脚本通过 Godot 2D 绘图生成菜单背景。 |
| `scripts/battlefield/` | 场景控制器接收输入。地形控件绘制等高线和标记。 |
| `scripts/input/input_router.gd` | 常驻节点 `InputRouter` 归一化指针事件，并分发表意为“返回”的输入动作。 |
| `resources/ui/interface.tres` | 三个场景共享的原生 Theme，包括标题、按钮状态和键盘焦点样式。 |
| `assets/fonts/` | 随工程分发的简体中文字体子集、导入设置和 OFL 许可。新增界面文字时检查字形覆盖。 |
| `tests/smoke.gd` | 通过原生视口输入驱动场景切换和战场交互。 |

场景视图使用 Control 节点。主菜单 → 模式选择 → 测试战场逐级进入，战场和模式页均能逐级返回。每次切换由 SceneTree 加载目标场景，当前界面的信号连接随实例释放。战场标记属于单次场景实例。

## 输入接口

菜单使用 Godot Button 的焦点与内置 UI 动作，支持鼠标、Tab、方向键和 Enter。模式页与战场通过 Input Map 中的 `game_back` 处理 Esc。输入路由器在 GUI 处理之后接受指针按下，只跟踪从可交互背景开始的手势。已开始的手势即使移到按钮上也能结束。程序失焦、切换场景或系统取消时清理相关指针。

| 信号 | 参数与约定 |
| --- | --- |
| `pointer_pressed(id, position)` | 鼠标左键编号为 -1，触点沿用 Godot 的独立 index。 |
| `pointer_moved(id, position)` | 活跃指针移动，position 是视口坐标。 |
| `pointer_released(id, position)` | 单个指针正常释放。 |
| `pointer_canceled(id)` | 单个指针取消；接收者可清理该手势。 |
| `back_requested()` | 请求当前界面退回上一级。 |

为兼容原生按钮，开启触屏模拟鼠标。路由器过滤引擎生成的模拟设备事件，避免战场重复响应。战场将视口坐标转换为地形控件的局部坐标，更新一个标记与 X/Y 读数。多个触点均可发出事件，标记显示最近一次按下或拖动的位置。

## Windows 本地运行

1. 安装 Windows 版 Godot 4.7.2 标准版，取得完整工程并解压到可写目录。
2. 在项目管理器中选择“导入”，打开工程根目录的 `project.godot`，等待首次资源导入完成。
3. 在编辑器按 F6 可运行当前场景。验收整个流程时按 **F5** 从主菜单启动。
4. 选择“进入模式选择”再选“进入测试战场”。点击并拖动地图，观察标记和坐标。按两次 Esc 返回主菜单。

如需在 PowerShell 重跑命令行验收，从工程根目录执行，将下方程序路径指向本机 Godot 4.7.2 的控制台可执行文件。

```powershell
$godot = 'C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe'
& $godot --headless --editor --path . --import
& $godot --headless --path . --quit-after 60
& $godot --headless --path . --script res://tests/smoke.gd
```

集成测试会输出通过数、失败数和退出码。排查失败时同时检查引擎日志中的脚本解析或资源加载错误。
