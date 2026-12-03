# 贯星神箭美术制作

以既有日系 Q 版战场画风为基准，单独制作蓝白风元素与金色饰脊的能量箭、螺旋风尾、风压命中和弓口涡流。已对照本次可读取的八个用户附件归档清单，未找到可确认的两套专属特效素材。这套 RGBA 四格稿由本会话 Codex 内置图像工具按上述美术规格生成。[透明源画](painted_sheet.png)

Sprite Forge 的 `sheet_qc.py spill` 对原稿检查得到 0 个跨格组件、0 个跨格可见边缘、0 个外框裁切。原稿 `faint_specks` 告警为 `floor_px=239928`、`detached_components=49`，阈值为 0。用 `native_alpha` 保留真实半透明，清理低于 24 的弱噪点，并按图案归属拆格；处理结束为 `qa_status=pass`。箭头按自身比例保存，三层绘画各有固定中心与透明边距。

Godot 4.7.2 Compatibility 将原画分别烘出收束、流动、扩散溶解共 24 个格。风尾的近、远气流分别推进，命中冲击的明亮核心先扩散，再保留透明的向前压力余波。弓口涡流在真实技能开始时短促集中。本地检查确认每一条动画的八个格均不同，并在原色及透明边缘上有可见变化。运行中共享一张 352×104 箭纹理及一张 1536×384 动画图集，不为每个目标创建材质实例。[Shader](wind_flow.gdshader) · [Godot 烘焙](bake.gd)

`create-game-assets` 的 `asset_report.py` 确认两张运行纹理尺寸符合规格，文件均为 RGBA，透明度实际覆盖 0–255。箭头与动画图集合计 556,200 字节，均使用线性采样并保留完整色彩。

专属射击使用原神射手的握手、弓臂及弓弦纹理，在接到实际释放时呈高位架弓并回弹收弓。真实伤害仍在同一模型步结算，多目标压力爆发分别取每位真实受击者的渲染中心。高速飞行前沿、风尾与余辉使用现有结算中最后一个受击者作为终点。密集单位仍会部分重叠。

## 重新导出

在仓库根目录使用现有 Python/Pillow 和活动的 Godot 4.7.2 图形会话，`output` 指向一个未创建的临时目录。

```sh
python3 -B .agents/skills/generate2dsprite/scripts/generate2dsprite.py process \
  --input art_sources/sharpshooter/piercing/painted_sheet.png --target asset --mode sheet \
  --rows 2 --cols 2 --background-mode native_alpha --resampler lanczos \
  --alpha-hygiene both --alpha-floor 24 --anchor-mode center --scale-strategy preserve \
  --cell-size 768 --output-dir "$output"
python3 art_sources/sharpshooter/piercing/pack_paintings.py "$output"
godot --path . --single-window --audio-driver Dummy \
  --script res://art_sources/sharpshooter/piercing/bake.gd
```
