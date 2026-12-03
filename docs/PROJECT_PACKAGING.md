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

```sh
godot --headless --path /path/to/isolated-check/Starvein-Kingdoms \
  --export-release "Windows Desktop" /path/to/output/Starvein-Kingdoms.exe
```

## 基线体积

按 Git 已跟踪文件统计。压缩大小使用同一基线提交执行 `git archive --format=zip -6` 测量。表中 MB 为十进制，文件数省略目录条目。

| 基线目录 | 文件数 | 未压缩 MB |
| --- | ---: | ---: |
| `docs` | 621 | 266.11 |
| 其中 `docs/reviews` | 594 | 265.60 |
| `art_sources` | 119 | 110.39 |
| `assets` | 788 | 103.18 |
| `.agents` | 1,000 | 80.00 |
| `starvein-ui` | 241 | 16.59 |
| 完整源码 | 3,426 | 578.52 |

## Skills 与原画保留

`sprite-gen/docs/assets` 共 24 张展示 GIF 与图片，48,558,077 字节。游戏不读取此目录。上游说明、发行记录工具和文档测试仍引用它，因此已安装的技能目录继续原样保留。固定基线可按原路径恢复，备份实测逐文件核对了长度和 Git blob。`sprite-gen` 的安装仍对应原项目固定的上游提交。[安装及版本记录](../.agents/sprite-gen/README.md)

```sh
git archive --format=zip -9 --output=/path/to/sprite-gen-doc-media.zip \
  50ff3aa64c44d6cfb6d0d5c27cf418b1c60eb60c .agents/skills/sprite-gen/docs/assets
```

本次文件包放在项目共享下载区。完整开发源码继续从 GitHub 候选提交获取。未来验收的实录和中间成果放入独立资料包，以候选 SHA 标识，并在短报告记录下载位置。需要长久发布时，先确认资料的存储位置、访问权限、保留期和恢复办法。[项目交付约定](../AGENTS.md)
