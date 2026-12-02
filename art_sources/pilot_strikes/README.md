# 三个样板的攻击原画

九幅透明原画由本项目本次使用的 Codex 内置图像工具生成。三行分别为银钢斩击、紫月奥术和苍穹翼流。只做抠边、等比缩放和排版。游戏使用同一张已烘焙的透明图集。

在有图形显示的开发机，从工程根目录运行以下命令可重新烘焙。Shader 对原画作局部卷曲、边缘退色与余辉显影，每幅输出八个阶段。

```sh
godot --path . --rendering-method gl_compatibility --script res://art_sources/pilot_strikes/bake.gd
```
