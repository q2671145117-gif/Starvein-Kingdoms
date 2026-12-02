# Agent Sprite Forge 项目安装与验收

本项目使用 Agent Sprite Forge 0.6.0，固定上游提交 `539cdd6646ffd77355a2a2c9ce2fe78326561489`。官方安装器使用项目的绝对路径作为 `--dest`。安装清单记录了每个文件的 SHA-256、字节数及上游来源。[上游 README](https://github.com/0x0funky/agent-sprite-forge/blob/539cdd6646ffd77355a2a2c9ce2fe78326561489/README.md) · [安装器源码](https://github.com/0x0funky/agent-sprite-forge/blob/539cdd6646ffd77355a2a2c9ce2fe78326561489/tools/install_skills.py) · [本地清单](../skills/.agent-sprite-forge.install.json)

| 项目技能 | 文件数 | 本项目使用入口 |
|---|---:|---|
| [generate2dsprite](../skills/generate2dsprite/SKILL.md) | 40 | 收集已批准的 RGBA 帧，按时长和事件生成图集与 Godot 资源。 |
| [video2dsprite](../skills/video2dsprite/SKILL.md) | 35 | 对已有视频抽帧、软抠图、定位脚底、检查循环、对齐命中帧，使用 HD 整理帧。 |
| [generate2dmap](../skills/generate2dmap/SKILL.md) | 45 | 后续处理授权地图素材，提供分层、校验和 Godot 导出。 |
| [generate2dmedia](../skills/generate2dmedia/SKILL.md) | 22 | 显式调用。用于诊断及了解素材输入；生图和编辑直接使用当前宿主提供的 Codex 工具。 |
| [codeart2d](../skills/codeart2d/SKILL.md) | 42 | 显式调用。保留依赖和参考资料；本项目正式人物及逐帧动作按定稿美术制作。 |

上游共享代码和数据契约由官方随各技能分发。16 个共用文件的 41 份副本已逐字节比对。MIT 授权与第三方说明保存在本目录；可选 pixelfx 和其提及的字体未随项目安装。[LICENSE](LICENSE) · [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)

## 使用与安全边界

从项目目录开启 Codex 会话，以 `$video2dsprite` 等名称选择技能。后续动作以现有 28 种定稿和项目根目录的美术约定为准。[项目约定](../../AGENTS.md)

执行本项目的安装检查可使用以下命令。只有当前会话实际提供图像生成及编辑工具时才加 `--codex-images`。此参数告诉诊断器宿主暴露了什么能力，不会发起生成请求。

```sh
python -I -B .agents/sprite-forge/doctor.py --codex-images
```

启动器使用空的临时账户与项目目录，以白名单构造子进程环境，然后运行上游 `forge_doctor.py --no-exec`。上游原始诊断器即使只报告凭据是否存在也会尝试读取用户配置；自动媒体路由优先使用已配置服务，并可能产生费用。项目仅使用宿主内置图像生成/编辑及免费本地处理。本次没有调用任何生成服务，也没有确认可用的免费图生视频后端。已有视频和 PNG 序列均可直接加工。

如需复核上游一致性，在该固定提交的干净上游检出目录中运行官方工具（将最后一个路径替换为本项目的绝对路径）：

```sh
python -B tools/install_skills.py --check --skills generate2dsprite,video2dsprite,generate2dmap,generate2dmedia,codeart2d --dest /path/to/Starvein-Kingdoms/.agents/skills
```

## 已验证的环境与输出

| 项目 | 本次结果 |
|---|---|
| 本地运行环境 | Python 3.12.14、NumPy 2.3.5、Pillow 13.0.0、SciPy 1.17.0、FFmpeg 7.1.5、Godot 4.7.2 stable。可选的 SVG 栅格化依赖 resvg-py 未安装，HD PNG 与视频处理不依赖它。 |
| 技能发现 | Codex CLI 0.172.0-alpha.2 在断网、空账户目录中通过 `skills/list` 强制重载，25/25 项均为 repo 作用域且启用，加载错误 0。此前 20 项技能的 56 个文件与基线逐字节一致。 |
| 安装器与 doctor | 官方 `--check` 判定 184 个文件一致。隔离 doctor 退出码 0，核心依赖及共享文件通过；因关闭子进程，FFmpeg 版本由独立本地命令及真实视频解码核实。 |
| 无损抽帧 | 将蓝、红剑士已有 RGBA 素材临时制作成 4 帧、8 fps 的 FFV1 测试片。逐帧解码的 RGBA 与输入完全一致。 |
| 已知背景的软抠图 | 在临时合成的纯洋红背景上，处理后四角透明。以原图 Alpha≥128 的轮廓为基准，交并比为 99.57%。接近键色的软边仍需人工看图。 |
| HD 与锚点 | 登记工具消除了测试引入的 (+2,+3) 和 (−2,−1) 像素偏移。统一帧画布 448×416，锚点 (200,401)，保留 252 级 Alpha 和每个阵营超过 17,000 种可见 RGB。 |
| 图集及 Godot | 单页图集 906×422，2 个独立纹理区域供 4 个播放项复用。Godot 4.7.2 在临时工程中导入并实例化 AnimatedSprite2D 和 SpriteFrames，线性采样、8 fps、第 3 帧的 hit 事件为 250 ms。 |

测试片重复使用两张已有定稿，仅检验工具链。上游对重复姿势及 125 ms 帧时长在 60 Hz 下交替占 7/8 tick 给出提示。正式动作仍需分别审核身份、武器、轮廓、命中姿势及循环接缝。

后续处理可从 `video2dsprite.py extract`、`register_clip.py apply`、`finish_frames.py hd` 开始。已有序列帧可直接交给 `generate2dsprite/scripts/build_animation_clips.py` 与 `export_engine.py`，导出时显式指定 `--sampling linear`；保留独立事件数据与既有游戏命中时序。
