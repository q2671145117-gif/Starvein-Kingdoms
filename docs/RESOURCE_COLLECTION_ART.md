# 采矿与城堡交货美术

每方一名矿工。矿点位于城门侧前方，城堡门口接收货物。矿工脚底、手上货物、到仓飞晶由同一条采集路线定位。

| 时代 | 角色与运行素材 | 矿点 |
| --- | --- | --- |
| 骑士 | [星晶矿工](../assets/art/collectors/knight/worker.png) | 采石场 |
| 魔法 | [魔力采集者](../assets/art/collectors/magic/worker.png) | 晶石矿 |
| 传奇 | [星辰采集者](../assets/art/collectors/legendary/worker.png) | 星辉矿 |

三张矿工图取自本候选独立生成的[透明原稿](../art_sources/collectors/three_eras_workers.png)。骑士、魔法、传奇的贴图分别为 250×438、265×438 和 250×438 像素。战场按脚底定位，等比绘制为 82 逻辑像素高。去程时空手持镐，采集时矿点迸出石屑，采完后手上出现矿石。返程时矿工转身，货物随手移动。城门收货时发出与实际入账数量对应的飞晶。

每个时代的 `resources/visuals/collection/<时代>.tres` 分别配置 `worker_still`、矿床 `stone`、货物 `raw_ore` 与入账纹理 `refined_crystal`。矿床及晶体复用工程中已有的绘制素材。蓝红双方镜像同一条路线，城门锚点来自城堡美术配置。

当前矿工使用单张立绘，去程和返程按模拟进度移动。后续若提供分帧，可在同一配置挂接 `worker_frames`，动作名为 `idle`、`walk`、`collect`、`carry`。各帧保持相同脚底锚点及右向原画朝向，手上矿物继续作为独立贴图。
