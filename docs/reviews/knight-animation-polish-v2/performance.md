# 默认人口实战性能

Godot 4.7.2 的正式 1920×1080 双人场景运行于 Linux X11 Compatibility。软件渲染使用 Mesa llvmpipe 4 线程，主机为 Intel Xeon Platinum 8573C，容器 CPU 配额为 4 核。关闭主动帧限并请求关闭垂直同步，X11 后端记录无法更改同步设置。音频采用 Dummy 驱动，关闭测试编目里的解码源。录屏读回与编码均在采样前结束。

双方以现有每侧 30 人口规则布置同一组角色，各含八种骑士时代待测单位和四个剑士。起始共 24 个实体，模型存活数在 12–24 之间，峰值有 24 个单位移动。夹具触发 98 次攻击、2 次贯穿和 2 次王者裁决。四组的逐帧存活、移动数及离散事件数完全一致。

按基线、候选、候选、基线的顺序运行。每组预热 45 帧，随后测量 600 个完整绘制帧。表中模拟与提交 P95 只计每步战斗与 UI 状态推进函数耗时。全帧时间同时包含引擎绘制和软件光栅化。纹理和缓冲区是 Godot 在最后一帧报告的驻留数据。

| 版本 | 样本数 | 平均全帧 ms | 中位全帧 ms | P95 全帧 ms | 模拟与提交 P95 ms | 平均绘制调用 | 纹理 MiB | 缓冲区 MiB |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 64b3281 基线 | 1200 | 79.88 | 75.88 | 108.23 | 2.92 | 408.1 | 359.5 | 30.2 |
| 本轮候选 | 1200 | 80.63 | 76.67 | 107.42 | 2.93 | 414.6 | 365.1 | 31.5 |
| base-1 | 600 | 81.63 | 78.00 | 112.88 | 3.10 | 408.1 | 359.5 | 30.2 |
| candidate-1 | 600 | 81.80 | 77.68 | 113.57 | 2.83 | 414.6 | 365.1 | 31.5 |
| candidate-2 | 600 | 79.45 | 76.23 | 102.17 | 2.96 | 414.6 | 365.1 | 31.5 |
| base-2 | 600 | 78.13 | 73.75 | 105.51 | 2.75 | 408.1 | 359.5 | 30.2 |

候选平均全帧多 0.75 ms，P95 少 0.81 ms，两次候选和两次基线之间的自然波动大于这两个差值。候选引擎纹理驻留多约 5.6 MiB，平均每帧多约 6.5 次绘制调用。两版在该云端软件渲染环境均约为 12 FPS，低于 30 FPS。Windows 幼儿园触控一体机的帧率、显卡开销及物理触控同场并发尚待设备验收。

## 复跑

用已经导入的基线和候选工程，准备同一个独立 X11 显示环境。轮次输出目录名按表中后四行。每次测量独立启动 Godot，完整跑完四轮再汇总。

```sh
LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS=4 godot --path "$project" \
  --display-driver x11 --single-window --resolution 1920x1080 --audio-driver Dummy \
  --disable-vsync --max-fps 0 \
  --script "$candidate/docs/reviews/knight-animation-polish-v2/capture.gd" \
  -- "$profile_round_output" profile

python3 docs/reviews/knight-animation-polish-v2/package.py "$deliverables" \
  --profile "$profile_root"
```

[完整四组原始数据](performance-samples.json) · [Godot 夹具](capture.gd)
