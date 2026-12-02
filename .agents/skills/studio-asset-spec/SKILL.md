---
name: studio-asset-spec
description: "制作或评审某一组游戏资源之前使用。把既定美术方向转换为明确的纹理、动作、锚点、导出及验收规格。"
---

# 资源制作规格

`art-director` 定义画面和辨识特征，`technical-artist` 核对 Godot 接入口。以[资源与场景约定](../../../docs/TECHNICAL_ARCHITECTURE.md)和 [studio-art-bible](../studio-art-bible/SKILL.md) 为输入。给定角色、系统或界面名称时，只列这个对象实际会用到的资源。

1. 从现有场景、Resource 和唯一 ID 追到当前素材。先区分“可直接复用”“需单独提供的新状态”“创作输入不全”；同一源图的两种用途保留各自显示配置。
2. 每项规格记录 ID、用途、原稿与运行路径、源/显示尺寸、色彩和透明度、朝向、锚点与导入选项。按类别补足关键信息：循环与命中帧或携货姿势、背景静区与流向、UI 九宫格边距与触控状态。
3. 指出可共用的纹理或组件、已批准的来源，以及需要补充的图层或参考。预估值注明参照画面与测量方法。白底原图缺少的真实 alpha 等信息列为限制。
4. 输出一行一项的资源表及相应实机验收动作。例如矿工的镐尖在接触帧落在可见矿面，矿车到城与实际入账同步。规格工作本身只交付说明；生产依本次授权，并遵循[项目素材处理约定](../../../AGENTS.md)。

[固定版本的上游工作流](https://github.com/WebWork-rrs/Codex-Game-Studios/blob/8d1a915d1d230bfb687f38cabfa48374e369a51b/.agents/skills/studio-asset-spec/SKILL.md)
