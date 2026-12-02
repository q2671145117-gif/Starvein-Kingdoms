# sprite-gen 项目安装与离线验收

安装目录是 `.agents/skills/sprite-gen/`。软件版本为 **4.4.0**，固定上游提交为 `18e8d74fb9635bfa928109838d539728e4325929`。完整保留官方安装单元的 737 个跟踪文件。项目内该子目录与上游 Git 树对象相同，均为 `ac1f88940001d5535b8ab36707c90bf8654952e8`，包括文件内容、路径及执行位。[上游 README](../skills/sprite-gen/README.zh-Hans.md) · [技能说明](../skills/sprite-gen/SKILL.md) · [安装与解释器](../skills/sprite-gen/docs/interpreter.md) · [Apache-2.0](../skills/sprite-gen/LICENSE) · [NOTICE](../skills/sprite-gen/NOTICE)

## 运行方式

从项目目录开启 Codex，在任务中指定 `$sprite-gen`。使用已有素材时，通过项目的本地入口运行拆帧、图集、动作检查和 Aseprite 清单导出。它仅接受六个已审核的本地子命令，使用技能自己的虚拟环境和空的临时账户目录。宿主生图与离线工具独立，生图额度耗尽时结束生成。

```sh
python -I .agents/sprite-gen/offline.py --help
python -I .agents/sprite-gen/offline.py unpack-atlas --help
python -I .agents/sprite-gen/offline.py compose-atlas --run-dir /path/to/prepared-hd-run
python -I .agents/sprite-gen/offline.py inspect-motion --help
```

开发机已在技能目录内配置隔离的 `.venv`。其他机器可在该目录使用 Python 3.11+ 创建虚拟环境，再用其 Python 执行 `-m pip install -e .`。本次实际使用已部署的依赖在本地重建环境，使用 `--no-index --no-deps --no-build-isolation` 安装技能本体。`.venv`、模型、缓存与试验图集不随提交分发。FFmpeg 与 Godot 由本机提供。

上游生成器可以读取账户配置，已有偏好可能在额度耗尽时改用其他服务。不要运行生成、账户探测、远程 RIFE 或设置付费回退的命令。第三方代码审查覆盖依赖声明、生成路由、安装和 RIFE 下载行为；保留上游许可证、NOTICE 与安全文档。PyPI 的本次精确版本记录均未列出针对 Pillow 13.0.0 和 NumPy 2.3.5 的已知版本公告。[项目约定](../../AGENTS.md) · [上游安全说明](../skills/sprite-gen/SECURITY.md)

## 高清素材与 Godot

- 对已有软透明 RGBA 素材，按原单元矩形调用 `unpack-atlas`；透明视频可用本地 FFmpeg 无损解码为 RGBA。避免对已有 Alpha 再做色键去底或输出调色板 GIF 作为正式帧。
- 上游解包后的标准文件为 `frame-N.png`，默认的图集元数据会标为 `pixel`。在**临时工作副本**中把每个无损原帧复制为同目录的 `frame-N.plain.png`。新工作目录使用下列 `curation.json`。已有整理记录时只更新相关字段，保留原记录，并检查各动作的同名开关。导出后确认顶层和各动作均显示 `frame_variant: plain`。不要应用减色、镜像或轮廓处理。
- 上游导出 PNG、manifest 及 Aseprite JSON。与 Godot 对接时读取 `frame_layout.rows` 中的裁切矩形、`animation.rows` 中的帧时长、帧率与循环标记；脚底锚点显式取自角色。已验证使用项目 Sprite Forge 的 `spriteframes_text` 与 `scene_text` 序列化，保持同一张图集，并将 `AnimatedSprite2D` 设为线性采样。对要求逐像素保真的图集，使用无损导入并对**该图**关闭 `process/fix_alpha_border`。本次仅在临时 Godot 工程中设置。

```json
{"kind":"sprite-gen-curation","version":1,"states":{},"pixel_unfake":false}
```

## 验收结果

| 项目 | 实测结果 |
|---|---|
| 环境 | Python 3.12.14，Pillow 13.0.0，NumPy 2.3.5，FFmpeg 7.1.5，Godot 4.7.2。独立 venv 的 `include-system-site-packages=false`，`pip check` 通过。 |
| 加载与共存 | Codex CLI 0.172.0-alpha.2 在断网、空账户目录执行 `skills/list` 强制加载，26/26 项为 repo 作用域、全部启用，0 个加载错误。此前 25 项的 244 个跟踪文件与基线逐字节一致。 |
| 拆帧及透明度 | 采样已有高清剑士的 8 个行走姿势。FFV1 解码、上游拆帧和最终 PNG 的每一帧与源 RGBA 逐字节相同。每帧 608×560，保留 256 级 Alpha 及 23,258–23,864 种可见 RGB。 |
| 图集及循环 | 最终 `plain` 图集 4864×560，8 个不同姿势，8 fps，共 1 秒。下一周期首帧与本周期首帧相同。PNG SHA-256 为 `646f017aea4d0e17f2125d2997a206b8619951dc3b0a17a8e5e37b537f22f57e`。 |
| 脚底与武器 | 脚底锚点 (304,516)，支撑相位的原关节纵坐标为 516。按 Alpha≥128 测量的轮廓底线为 517。原图的极淡边缘使上游两项足部接触检查均返回 `needs-review`，提示接触范围和可能贴边；没有据此认定步幅通过。以原绑定的握点及剑尖逐帧对照，剑尖始终指向右上，距离约 255.86 px。 |
| Godot 读回 | 默认边缘修整保留 Alpha，但改变部分 RGB。为临时图集关闭该项、使用线性采样后，Godot 回读的整图 RGBA 完全一致。最终 `plain` 清单的实际装载、区域、锚点、时长及播放等检查 **33/33**。 |
| 本地 RIFE | NCNN 程序、v4.25 权重及 PyTorch 后端均缺失；Vulkan 实例创建返回 `VK_ERROR_INCOMPATIBLE_DRIVER`。本机无法验证真实补帧。未下载 830 MB 可选发行包，也未启用远程执行。以上 8 帧来自游戏已有动作。 |

此次测试只用了现有项目美术、免费本地处理工具与临时工程，没有调用模型或外部生成服务。
