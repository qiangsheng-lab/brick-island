[English](README.en.md) · [玩法指南](docs/gameplay.md) · [亲子实验](docs/education.md) · [参与开发](CONTRIBUTING.md)

<p align="center"><img src="assets/mark.svg" width="104" alt="戴安全帽的积木机器人"></p>

# 积木奇想岛 · Brick Island

[![CI](https://github.com/qiangsheng-lab/brick-island/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/qiangsheng-lab/brick-island/actions/workflows/ci.yml)
[![Godot](https://img.shields.io/badge/Godot-4.7.2-478cbf)](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable)
[![代码许可](https://img.shields.io/badge/code-Apache--2.0-176c63)](LICENSE)
[![美术与文档](https://img.shields.io/badge/art%20%26%20docs-CC%20BY%204.0-7651ad)](LICENSE-ASSETS.md)

给履带车装上电机，在泥地里爬坡。用四次转弯画个正方形，再把程序改成六边形。河对岸还等着一辆卡车，你能用几块积木帮它过桥？

**积木奇想岛·社区版**是一款面向孩子和家庭的离线 3D 建造游戏。适合横屏安卓平板，也可以在电脑上用鼠标玩。默认使用简体中文。首页顶栏可开启[英文菜单预览](docs/localization.md)，玩法内仍显示中文。

![社区版首页的动手创造、工程实验和游戏乐园三个入口](docs/screenshots/studio.png)

## 从一辆车开始

| 动手创造 | 工程实验 |
| --- | --- |
| ![拼装工坊](docs/screenshots/build.png) | ![极光号履带车爬坡](docs/screenshots/drive.png) |
| **拼一辆车**　换轮履、接电机，或自己画地图、给队员编动作。 | **试车**　保持坡度不变，只把铺装路换成泥地。观察履带和车身的速度。 |
| ![可视化编程](docs/screenshots/code.png) | ![卡车过桥测试](docs/screenshots/load.png) |
| **写一段程序**　在「积木编程」打开「履带巡游」，单步跟着变量 A 数转弯次数。 | **造桥**　在四关材料限制下安排桥面、桥墩和斜撑，拖动卡车查看受力变化。 |

| 游戏乐园 · 一起推理 | 游戏乐园 · 指挥队伍 |
| --- | --- |
| ![轮流找小猫](docs/screenshots/seek.png) | ![钢铁洪流战场](docs/screenshots/tanks.png) |
| **积木躲猫猫**　共用一块平板轮流藏猫和找猫。脚印数变了，哪只猫搬家了？ | **钢铁洪流、经典战役与自定义推演**　布阵、观察部件损伤和维修。想玩塔防，进入「自定义推演 → 泡泡塔防」。 |

## 亲子实验 · 一根桥墩能改变多少？

1. 打开「工程实验 → 造桥挑战 → 溪谷第一桥」。补齐四段桥面，先不放桥墩。选择载重 5，猜猜卡车能不能过去。
2. 试车后打开「受力分析 → 定位全程峰值」。桥面只弯了一点，为什么强度用量已经超过 100%？
3. 保持载重不变，在正中间加一根桥墩。再跑一遍，比较[峰值读数](docs/screenshots/analysis.png)和最吃力的位置。

[亲子实验手册](docs/education.md)里有对照读数、原理和记录表。游戏使用简化物理模型，仅供学习，不能作为实际工程的安全依据。

## 在电脑上运行

安装 [Godot 4.7.2 标准版](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable)。下载源码后，用编辑器导入 `project.godot` 并按 F5，或在终端运行以下命令。

```bash
git clone https://github.com/qiangsheng-lab/brick-island.git
cd brick-island
godot --headless --import
godot --path .
```

**安卓平板**　按[构建说明](tools/BUILD.md)安装导出模板、JDK 和 Android SDK，再在 Linux 上运行 `bash tools/build_android.sh ../BrickIslandCommunity.apk`。仓库提供开发版源码，版本字段沿用原工程。CI 仅验证临时构建，不分发 APK。

**本机存档**　社区版的包名为 `org.brickisland.commander.community`，桌面存档目录为 `BrickIslandCommunity`。可与正式版共存。旧作品可从「作品库 → 作品管理」手动导入。备份包含家庭档案，请勿上传。安卓社区版不申请联网权限，也不连接正式版更新服务。详见[隐私说明](PRIVACY.md)和[更新说明](tools/UPDATES.md)。

## 开发和贡献

[玩法指南](docs/gameplay.md) · [积木编程](docs/programming.md) · [源码架构](docs/architecture.md) · [素材与重建](docs/assets.md) · [路线图](ROADMAP.md)

在 Linux 上完成首次导入后，可先跑导航和存档兼容测试，再跑完整套件。

```bash
python3 tools/check_community.py
bash tools/test.sh navigation community
bash tools/test.sh
```

欢迎分享新模型的拼法、关卡创意或亲子实验。请先读[贡献指南](CONTRIBUTING.md)，再[选择投稿或反馈类型](https://github.com/qiangsheng-lab/brick-island/issues/new/choose)。涉及安全的问题请按[安全说明](SECURITY.md)私下报告。

## 授权

代码、配置和生成工具采用 [Apache-2.0](LICENSE)。项目自有美术、截图和文档采用 [CC BY 4.0](LICENSE-ASSETS.md)，允许署名后修改和商用。字体子集遵循 [OFL-1.1](assets/NOTO-LICENSE.txt)。请保留适用的[项目署名](NOTICE)和[第三方声明](THIRD_PARTY_NOTICES.md)。正式版品牌权利保留，详见[名称与标识说明](TRADEMARK.md)。
