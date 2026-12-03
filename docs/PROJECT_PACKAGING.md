# 工程交付与体积核查

本轮以 `stage-knight-shield-hero-skill-pilot` 的 `50ff3aa64c44d6cfb6d0d5c27cf418b1c60eb60c` 为基线。完整开发仓库继续保存历史美术、验收记录以及安装的 Skills。试玩和常规更新使用独立的精简 Godot 工程与 Windows x86_64 ZIP。

## 从指定提交打包

在完整仓库根目录运行。`--ref` 接受候选分支、标签或完整 SHA，默认读取 `HEAD`。脚本使用提交里的内容，输出固定目录名的 ZIP 和 JSON 体积汇总。[打包脚本](../tools/package_slim_godot.py)

```sh
python3 tools/package_slim_godot.py --ref HEAD --output /path/to/Starvein-Godot-Slim.zip
python3 -m zipfile -e /path/to/Starvein-Godot-Slim.zip /path/to/isolated-check
godot --headless --path /path/to/isolated-check/Starvein-Kingdoms --import
```

启动 Godot 4.7.2，打开解压后的 `project.godot` 即可编辑或试玩。脚本保留正式运行目录及根配置、资源导入边车、UID、字体、音频授权和数据清单。原始 UI 库中由界面、主题和九宫格样式加载的资源按确切路径保留。打包过程追踪直接和间接引用，并检查兵种数据、对应外观档和头像清单的动态加载路径。整体排除历史验收资料、原始美术、技能、开发工具、测试及缓存。

## Windows 64 位导出

安装与编辑器一致的 Godot 4.7.2 Windows x86_64 导出模板。从刚解压并重新导入的精简工程运行以下命令。输出目录应已存在。EXE 和独立 PCK 由 Godot 生成，分发时置于同一目录。

基线的 Godot 二进制转换把模式选择背景的两个锚点从 `1,1` 读成 `0,0`，导出后背景尺寸为 `0×0`。项目关闭了这项导出转换。原场景在 PCK 中保留文本形式，背景实例恢复与工程一致的 `1920×1080` 尺寸。场景、UI 脚本及贴图使用基线内容。

```sh
godot --headless --path /path/to/isolated-check/Starvein-Kingdoms \
  --export-release "Windows Desktop" /path/to/output/Starvein-Kingdoms.exe
```

## 体积对比

按 Git 已跟踪文件统计。压缩大小使用同一基线提交执行 `git archive --format=zip -6` 测量。表中 MB 为十进制，文件数省略目录条目。

| 归档 | 文件数 | 未压缩 MB | ZIP MB |
| --- | ---: | ---: | ---: |
| 基线完整源码 | 3,426 | 578.52 | 554.13 |
| 候选精简 Godot 工程 | 1,369 | 110.87 | 109.40 |
| 基线 Windows ZIP，同模板重建 | 3 | 232.33 | 159.81 |
| 候选 Windows ZIP | 3 | 226.13 | 153.78 |

精简 ZIP 下载体积减少 **80.26%**。其 1,369 个文件均与候选 Git blob 一致。同一提交重复打包可得到逐字节相同的 ZIP。间接资源缺失时，脚本报错并保留已有的精简归档。`starvein-ui` 只随包提供运行需要的 158 项，合计 8,906,899 字节。菜单仍可进入 F3 战场诊断，独立动画开发预览从精简工程和试玩导出过滤。

| 基线目录 | 文件数 | 未压缩 MB |
| --- | ---: | ---: |
| `docs` | 621 | 266.11 |
| 其中 `docs/reviews` | 594 | 265.60 |
| `art_sources` | 119 | 110.39 |
| `assets` | 788 | 103.18 |
| `.agents` | 1,000 | 80.00 |
| `starvein-ui` | 241 | 16.59 |
| 完整源码 | 3,426 | 578.52 |

### 正式素材审计

- 对 `assets` 和 UI 原始库中的 431 张 PNG/WebP 按尺寸与解码后的 RGBA 查重，没有精确重复。大型透明边缘多用于图集固定单元、分件 UV 和武器或脚底配准，统一裁切会改变引用坐标。
- 审计定位了 13 张已被替代且当前无运行引用的旧图。位于原 `.gdignore` 目录中的旧模式素材随目录从精简包排除，其余运行资产目录按保守策略整体保留，避免为少量体积减少引入单图排除规则。完整仓库中原文件均保留。
- 对 321 张 PNG 只重新压缩 IDAT，保留原始扫描线和其他数据块。试验仅节省约 84,792 字节的下载体积。本次发布继续使用原图与原导入参数。

## 交付验证

- 将最终精简 ZIP 解压到独立空目录。Godot 4.7.2 重新导入和启动成功，资源检查覆盖 905 个文件，零错误与警告。实际 1920×1080 画面覆盖主菜单、模式选择和双人对战的三个时代。触控事件测试和画面检查共 56 项，全部通过。
- 另复制一份已导入的解压树，只在该测试副本叠加既有测试。19 套测试的 2,906 项断言全部通过，覆盖 28 种兵种、七位英雄技能、矿工采集、双人操作和音频。46,320 道生成题目无违规。音频路由测试使用 Godot Dummy 驱动。
- Windows x86_64 使用同版官方 Godot 模板。ZIP 包含 `Starvein-Kingdoms.exe`、`Starvein-Kingdoms.pck` 和 `Godot-LICENSES.txt`，CRC 与解压后文件哈希均通过。PCK 由 1,602 项、122,956,980 字节降至 1,360 项、116,764,160 字节。逐项解析并验证 PCK 内容与摘要，393 个两版共用的运行纹理逐字节一致。
- Linux 上的 Godot 从独立 PCK 启动，完成相同的 56 项图形与交互检查。Windows ZIP 解压后的 AMD64 EXE 在 Wine 10.0 中进入双人对战、返回主菜单并正常退出。该环境使用 Dummy 音频驱动。Windows 实机触控和扬声器仍待验证。

## Skills 与原画保留

`sprite-gen/docs/assets` 共 24 张展示 GIF 与图片，48,558,077 字节。游戏不读取此目录。上游说明、发行记录工具和文档测试仍引用它，因此已安装的技能目录继续原样保留。固定基线可按原路径恢复，备份实测逐文件核对了长度和 Git blob。`sprite-gen` 的安装仍对应原项目固定的上游提交。[安装及版本记录](../.agents/sprite-gen/README.md)

隔离的 `sprite-gen` 软件包在缺少展示媒体时成功拆解和检查盾骑士的八格图集。发布包排除整套 Skills，完整仓库及本地安装保留文档、演示、测试数据和许可证。

```sh
git archive --format=zip -9 --output=/path/to/sprite-gen-doc-media.zip \
  50ff3aa64c44d6cfb6d0d5c27cf418b1c60eb60c .agents/skills/sprite-gen/docs/assets
```

本次文件包放在项目共享下载区。完整开发源码继续从 GitHub 候选提交获取。未来验收的实录和中间成果放入独立资料包，以候选 SHA 标识，并在短报告记录下载位置。需要长久发布时，先确认资料的存储位置、访问权限、保留期和恢复办法。[项目交付约定](../AGENTS.md)
