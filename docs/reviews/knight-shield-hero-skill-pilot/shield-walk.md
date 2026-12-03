# 盾骑士与魔法师步行对照

Godot 4.7.2 在正式双人战斗场景以 1920×1080 真实绘制。两次运行各在相同起点与战场深度布置蓝红两个待测单位。正式战斗入口按 60 Hz 推进，角色之间始终处于攻击距离以外。取景随脚点水平移动，画面保留原始像素比例与垂直起伏。[对照视频](shield-walk-mage-comparison.mp4) · [第 72 步双阵营截图](shield-walk-compared-frame.webp)

前 4.03 秒为原速，每两个原始画格取一帧。后 8.07 秒为半速，每个原始画格都播放一帧。两个段落均按 30 FPS 编码。每个镜头采样 242 个连续模型步，左右角色按同一模型步并排。魔法师和盾骑士各按本身原有移动规则前进。

| 兵种 | 实测行进速度（游戏单位／秒） | 蓝方走完循环 | 红方走完循环 | 每侧出现的姿态数 |
| --- | ---: | ---: | ---: | ---: |
| 魔法师 | 82.40 | 4 | 4 | 8 |
| 盾骑士 | 73.60 | 3 | 3 | 8 |

速度包含既有正式对局的 `movement_scale = 0.8`，与角色配置一致。四个镜头均保持行走状态、阵营朝向与生命值，无攻击序列。逐模型步数值、脚点和图集帧索引可用于核验播放。行走观感、负重及装备细节等待人工验收。[实测轨迹](shield-walk-trace.json)

可在已有图形输出的 Godot 窗口复跑。输出目录需要可写。[录制脚本](shield-walk-capture.gd) · [打包脚本](shield-walk-package.py)

```sh
godot --path . --audio-driver Dummy --resolution 1920x1080 \
  --script docs/reviews/knight-shield-hero-skill-pilot/shield-walk-capture.gd \
  -- "$output"
python3 docs/reviews/knight-shield-hero-skill-pilot/shield-walk-package.py \
  "$output" docs/reviews/knight-shield-hero-skill-pilot
```
