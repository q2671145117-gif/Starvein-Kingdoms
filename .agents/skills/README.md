# 《双王国：星脉之战》项目技能

本项目使用 Godot 4.7、GDScript 与 2D 渲染。技能按模块安装在 `.agents/skills/<name>/SKILL.md`，供开发助手按需读取。项目原有开发约束与用户指定的任务范围继续适用。

## 已安装模块

| 用途 | 技能名称 |
| --- | --- |
| 识别引擎、选择本地技能 | `router` |
| Godot 脚本、场景、数据、信号 | `godot-gdscript`、`godot-nodes-scenes`、`godot-resources`、`godot-signals-groups` |
| Godot 动画、移动与物理 | `godot-animation`、`godot-2d-movement`、`godot-physics` |
| Godot 界面、着色器与音频 | `godot-ui-control`、`godot-shaders`、`godot-audio` |
| Godot 测试与导出 | `godot-gdscript-headless-testing`、`godot-export` |
| 通用美术、UI、输入与打击感 | `create-game-assets`、`game-ui-ux`、`input-systems`、`game-feel` |
| 通用 Shader、音效与性能分析 | `shader-programming`、`audio-design`、`performance-optimization` |

## 使用

从项目目录启动 Codex，输入 `/skills` 可查看可用技能。可直接指定技能，也可以交给路由器选择。例如：

- `$godot-animation 检查挥剑动画的命中帧与现有事件是否对齐。`
- `$game-ui-ux $godot-ui-control 审查双人触控菜单的按钮热区。`
- `$create-game-assets 用本地工具检查这张 PNG 的透明边缘。`
- `$router 为大量单位同屏时的掉帧问题选择已安装的分析技能。`

附带的图片检查与预览脚本使用 Python 3.10+ 和 Pillow 10 至 13，Godot 结构检查脚本使用 Python 标准库。预览脚本会写入并覆盖 `--out` 指定的文件，建议选用独立输出目录。Godot 场景检查、脚本编译和动画示例会运行所选项目的代码，应对可信工程或测试夹具使用。项目级安装本身无需启动游戏或调用生成服务。

## 来源及本地配置

采用官方手动复制方式，固定在上游提交 `93d39af1870675611f2542b4aa417cd42b2314a0`（2026-11-30）。附带上游 Apache-2.0 的 `LICENSE` 与 `NOTICE`。[上游快照](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/tree/93d39af1870675611f2542b4aa417cd42b2314a0) · [该版本的官方安装说明](https://github.com/gamedev-skills/awesome-gamedev-agent-skills/blob/93d39af1870675611f2542b4aa417cd42b2314a0/docs/INSTALLATION.md)

本地调整集中在两处。`router/SKILL.md` 第 5 节按项目的扁平目录解析已安装技能。`create-game-assets/SKILL.md` 的图像工具交接段明确执行本项目的免费、本地工具约束。更新版本时需重新核对这两处及附带脚本。
