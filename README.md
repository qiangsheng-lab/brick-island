[English](README.en.md) · [玩法指南](docs/gameplay.md) · [亲子实验](docs/education.md) · [参与开发](CONTRIBUTING.md)

[![积木奇想岛，戴着发芽安全帽的积木机器人](docs/brand/banner-zh.jpg)](docs/brand/README.md)

# 积木奇想岛 · Brick Island

[![CI](https://github.com/qiangsheng-lab/brick-island/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/qiangsheng-lab/brick-island/actions/workflows/ci.yml)
[![Godot](https://img.shields.io/badge/Godot-4.7.2-478cbf)](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable)
[![代码许可](https://img.shields.io/badge/code-Apache--2.0-176c63)](LICENSE)
[![美术与文档](https://img.shields.io/badge/art%20%26%20docs-CC%20BY%204.0-7651ad)](LICENSE-ASSETS.md)

给履带车装上电机，在泥地里爬坡。用四次转弯画个正方形，再把程序改成六边形。河对岸还等着一辆卡车，你能用几块积木帮它过桥？

**积木奇想岛**是一款面向孩子和家庭的开源 3D 建造游戏。所有玩法都可以离线体验。适合横屏安卓平板，也可以在电脑上用鼠标玩。默认使用简体中文。首页顶栏可开启[英文菜单预览](docs/localization.md)，玩法内仍显示中文。

![首页的动手创造、工程实验和游戏乐园三个入口](docs/screenshots/studio.png)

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
| **积木躲猫猫**　共用一块平板轮流藏猫和找猫。脚印数变了，哪只猫搬家了？ | **钢铁洪流、经典战役与自定义推演**　选 [32×32 快速局、64×64 大地图或 128×128 远征](docs/gameplay.md#大地图怎么走)，用[指挥调度](docs/gameplay.md#指挥调度)分兵。三个入口还可切换到[即时战略](docs/gameplay.md#即时战略)，采集积木、建工厂、生产自己拼的车，再派小队护送。 |

### 和孩子上一堂战场课

在「游戏乐园 → 经典战役」点[回合布阵](docs/gameplay.md#回合布阵)，就能在「战术沙盘」上指挥五辆车。官渡下雨了，运粮车正要过桥。红车看得见它吗？先点「红队射程」，再决定让盾卫车继续赶路，还是转身护送。两队一起行动，没有倒计时。

![官渡雨天。蓝色运输车的预计停车点落在一辆已发现的红车射程内。](docs/screenshots/field-operations.png)

打完后在「上局回放 → 回合记录」选一轮，点「从这轮试排」。[只改一次护送指令](docs/education.md#回合布阵只改一个指令)，把两种方案一起推演到终局，看看比分从哪一轮开始不同。想先学阵法和计策，准备页还有[三路练习](docs/gameplay.md#三路练习)。

在「游戏乐园 → 经典战役 → 即时战略」选官渡，打开[战场课堂](docs/gameplay.md#战场课堂)。一起决定为什么要先把粮食送回营地，再试试让轻车护送。点地图看桥和浅滩，猜一猜接下来 30 秒能不能送到一批。回到战报看真实送达时间和护送秒数。下一局只改一件事，用[亲子实验手册](docs/education.md#先想目标再选做法)记下发现。

想试试古书里的办法？在六场经典战役的准备页点[兵法课](docs/education.md#六场战役六次选择)，读一句《孙子兵法》，从《三十六计》借一个思路。点地图找位置，再到场上做两步任务。开局鸣鼓和等粮队装好再鸣鼓，哪种办法先送到第一袋？整局也更快吗？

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

## 在安卓平板上玩

**[下载安卓版 APK](https://github.com/qiangsheng-lab/brick-island/releases/latest/download/BrickIsland.apk)**　适用于 Android 7.0 及以上的 ARM64 设备。[查看更新说明和文件校验值](https://github.com/qiangsheng-lab/brick-island/releases/latest)

《积木奇想岛》只发布一个 APK，沿用包名 `org.brickisland.commander`。主分支可能包含尚未发版的功能。

- **已安装《积木奇想岛》**　点「右上角头像 → 家长设置 → 检查更新」。原包可直接覆盖安装，请保留旧应用和存档。游戏仅在检查更新时联网，自动检查默认关闭。详见[隐私说明](PRIVACY.md)和[更新说明](tools/UPDATES.md)。
- **已安装旧社区版**　先在旧应用的「作品库 → 作品管理」导出备份，再到《积木奇想岛》导入。空白安装可[迁入四份家庭档案](docs/gameplay.md#从旧版迁移)。本机已有进度时可以单独复制作品。请保管好备份，确认迁移成功前不要卸载旧应用。
- **自行构建**　按[构建说明](tools/BUILD.md)准备工具并运行 `bash tools/build_android.sh ../BrickIsland.apk`。本地测试签名无法覆盖官方安装，请在单独的测试设备上使用。

## 开发和贡献

[玩法指南](docs/gameplay.md) · [积木编程](docs/programming.md) · [源码架构](docs/architecture.md) · [素材与重建](docs/assets.md) · [路线图](ROADMAP.md)

在 Linux 上完成首次导入后，可先跑导航和存档兼容测试，再跑完整套件。

```bash
python3 tools/check_project.py
bash tools/test.sh navigation installation family_import
bash tools/test.sh
```

欢迎分享新模型的拼法、关卡创意或亲子实验。请先读[贡献指南](CONTRIBUTING.md)，再[选择投稿或反馈类型](https://github.com/qiangsheng-lab/brick-island/issues/new/choose)。涉及安全的问题请按[安全说明](SECURITY.md)私下报告。

## 授权

代码、配置和生成工具采用 [Apache-2.0](LICENSE)。项目许可中列出的美术、截图和文档采用 [CC BY 4.0](LICENSE-ASSETS.md)，允许署名后修改和商用。字体子集遵循 [OFL-1.1](assets/NOTO-LICENSE.txt)。请保留适用的[项目署名](NOTICE)和[第三方声明](THIRD_PARTY_NOTICES.md)。海蓝色专用背景与发行标识的权利保留，详见[名称与标识说明](TRADEMARK.md)。
