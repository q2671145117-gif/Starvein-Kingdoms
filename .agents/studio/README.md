# 《双王国：星脉之战》轻量工作室

工作室为既有游戏增加跨岗位审查入口。保留项目根 AGENTS.md 和现有制作规范的约束。正式美术任务沿用同一份任务记录、游戏镜头和审查结论，按以下顺序交接。

## 正式美术的六个环节

| 顺序 | 谁负责 | 交接依据 |
| --- | --- | --- |
| 1. 美术方向确认 | Creative Director 与 Art Director | 指定要让孩子看懂的动作，选定既有风格基准、关键画面和须保留的角色轮廓。用 `$studio-art-bible` 确认方向，用 `$studio-asset-spec` 落实尺寸、锚点和采样场景。 |
| 2. 资源制作 | 当次获授权的制作者 | 按方向使用已有制作技能。记录素材来源与授权、原图与衍生资源的关系、半透明边缘、武器握持及关键帧。 |
| 3. 技术接入 | Technical Artist、Godot Specialist。界面任务加入 UI Programmer | 检查纹理导入、比例、锚点、运动、遮罩、图层与触控透传。用 `$studio-asset-audit` 对照规格。 |
| 4. 实际游戏运行 | QA Tester，QA Lead 选择样例 | 从实际游戏入口取得完整画面，运动另录原速短片。记录版本、模式、分辨率、输入设备和捕获条件。 |
| 5. 独立美术审查 | 未参与制作的 Art Director，技术美术提供动作和成本依据 | 在相同镜头复核，写明玩家可见的问题、优先级和复验动作。需返工时回到具体环节。缺少独立审查者时保留待审状态。 |
| 6. 人工验收 | 用户 | 通过实际游戏与目标设备判断风格、辨识度和手感。Producer 记录人工意见及通过或退回的具体项目。 |

美术总监检查日系幻想 RPG 风格、背景的西幻纵深、角色比例与武器共轴、UI 层级、拼贴痕迹、颗粒及过多装饰。技术美术检查脚滑、关节传递、装备刚性、Shader、特效叠层和帧时。QA 核实玩家能触到的区域与实际游戏事件。区分功能断言、实机画面、独立美术意见及最终人工验收。

## 从一个具体镜头开始

在项目中输入「`$studio-team-polish` 对比传奇采集者的采矿与载货返城，提供原速画面和独立美术意见」，或输入「`$studio-team-ui` 在双人模式对比 0、5、10 颗星晶」。审查委托止于建议。角色定义和工作流均在工程内。[角色目录](../../.codex/agents) · [技能目录](../skills)

| 工作流 | 适用任务 |
| --- | --- |
| `studio-adopt` | 核对项目基线、已有技能与冲突，选择本次需要的角色。 |
| `studio-art-bible` / `studio-asset-spec` / `studio-asset-audit` | 依据既有画风给出资源规格，并追踪到源文件、游戏导入和实机画面。 |
| `studio-ux-review` / `studio-team-ui` | UI 程序员、美术与 QA 检查双人触区、可理解性和状态反馈。 |
| `studio-team-polish` | 技术美术、独立美术总监及性能分析师一起检查一个动作。 |
| `studio-balance-check` | 经济设计师用固定输入复核现有数值和可见反馈。 |
| `studio-code-review` | Godot 专家等沿实际调用者核对实现和兼容性。 |
| `studio-team-qa` / `studio-perf-profile` | QA 与性能分析师区分功能回归、视觉证据与目标硬件帧时。 |

只启动本次需要的角色。支持项目角色的本地 Codex 客户端可按 TOML 的角色名分派。当前云端工具接受任务名和正文，分派时提供项目 TOML 并要求子代理阅读。单执行者客户端可按角色顺序审查，须写明兼任及尚待独立审查的项目。角色的只读职责写在 TOML 中，实际权限由宿主会话控制。角色与技能采用纯文本，原有 26 个制作技能继续从原入口使用。

客户端实测、首次角色审查和导出验证见[试用记录](../../docs/reviews/studio-workflow/README.md)。本目录随附[上游 MIT 原文](LICENSE)。
## 来源、依赖和安全审查

| 固定版本 | 从文件清点的内容 |
| --- | --- |
| [Codex 适配版](https://github.com/WebWork-rrs/Codex-Game-Studios/tree/8d1a915d1d230bfb687f38cabfa48374e369a51b) | `8d1a915d1d230bfb687f38cabfa48374e369a51b`，49 份 TOML 角色、75 个 `studio-*` 工作流及 6 个通用技能。WebWork-rrs 的适配基线是原版 1.1.3 的 `be8993bbc5a1f016bc770b2846ce06272d284526`。 |
| [Claude 原版](https://github.com/Donchitos/Claude-Code-Game-Studios/tree/abc0de79d6ceb0b5d7aa693945849b3937afbe6a) | `abc0de79d6ceb0b5d7aa693945849b3937afbe6a`，独立研究的 1.3.0 版本含 49 个 Markdown 角色和 78 个技能。 |

两方的根许可证逐字节相同（MIT，Copyright (c) 2026 Donchitos）。WebWork-rrs 的 Codex 适配也按 MIT 分发。上游另附的六项通用技能有独立 Apache-2.0 LICENSE/NOTICE，固定在 `0a70cfc64672d512c5b5b6006b5dcb5cf90dbdbd`。其中五项与本工程已有技能同名。第六项为 Godot TileMap，本轮没有地图瓦片工作。选取的 MIT 角色与工作流单独登记来源与本项目改编。原有 26 技能继续使用原许可证及配置。[适配版署名与来源](https://github.com/WebWork-rrs/Codex-Game-Studios/blob/8d1a915d1d230bfb687f38cabfa48374e369a51b/CREDITS.md)

| 静态审查对象 | 核实到的行为与本次处理 |
| --- | --- |
| Codex 安装与权限 | 官方 README 以 GitHub 模板复制开始，既有工程推荐先盘点再选择性迁移。49 份上游角色均仅含 `name/description/developer_instructions`。其项目 config 另外指定并发 3。客户端决定信任、工具和沙箱。本试验仅接入选中的角色卡和工作流，沿用本会话权限与模型。 |
| Codex 生命周期 | 客户端支持并信任项目 Hooks 后，`.codex/hooks.json` 的 SessionStart、PreToolUse、PostToolUse 运行本地 `studio.py`，将宿主环境传给 Bash 子进程。分别读取 Git/项目会话上下文、检查提交或推送命令、验证资源和 JSON。提交检查可拦截，推送提醒为建议。本工程排除 Hook 配置、该适配器与 Bash 助手。 |
| 同步、联网及发布 | `studio.py sync` 会先作本地改动冲突检查，再生成角色、技能、配置及清单，清理已过时的受管文件。适配版 CI 的上游同步任务可按条件拉取、合并、重生成并推送提案分支。开 PR 另受仓库开关控制。Claude 原版 1.3.0 的 SessionStart 在非 CI、未显式关闭更新且缓存缺失或过期时可启动后台 GitHub Releases 查询，写入用户缓存。部分 Claude 生命周期脚本另写会话日志，Web 模板工具可选下载引擎依赖。本试验只静态阅读这些文件，排除生成器、CI、Hook 与模板。 |
| 外部服务与依赖 | 上游完整适配工具使用 Python 3.11+ 标准库、Git 和 Bash。CLI 角色选择、Hook 支持随宿主而异。所选 11 个原始工作流仍引用 `.claude/docs`、`yaml-helper.sh`、`read-markdown.py`、`project.yaml` 或模板产出路径，直接拷贝会造成悬空依赖。轻量入口改用本工程文档、现有测试与当前宿主工具。可选外部美术服务、MCP 和付费 API 均不属于本轮所需依赖。 |

审查范围覆盖两个固定版本的 README、许可证与安全说明、适配版 CODEX/AGENTS、两方实际配置及上述脚本路径。结论适用于本次选择性接入，后续升级须重新核对上游差异。[Codex 执行说明](https://github.com/WebWork-rrs/Codex-Game-Studios/blob/8d1a915d1d230bfb687f38cabfa48374e369a51b/CODEX.md) · [Codex Hook 适配逻辑](https://github.com/WebWork-rrs/Codex-Game-Studios/blob/8d1a915d1d230bfb687f38cabfa48374e369a51b/tools/codex/studio.py) · [Claude 原版的更新检查](https://github.com/Donchitos/Claude-Code-Game-Studios/blob/abc0de79d6ceb0b5d7aa693945849b3937afbe6a/.claude/hooks/update-check.sh)
