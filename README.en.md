[简体中文](README.md) · [Play guide](docs/gameplay.md) · [Family experiments](docs/education.md) · [Contributing](CONTRIBUTING.md)

[![Brick Island and its little builder robot with a sprouting hard hat](docs/brand/banner-en.jpg)](docs/brand/README.md)

# Brick Island

[![CI](https://github.com/qiangsheng-lab/brick-island/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/qiangsheng-lab/brick-island/actions/workflows/ci.yml)
[![Godot](https://img.shields.io/badge/Godot-4.7.2-478cbf)](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable)
[![Code license](https://img.shields.io/badge/code-Apache--2.0-176c63)](LICENSE)
[![Art and documentation](https://img.shields.io/badge/art%20%26%20docs-CC%20BY%204.0-7651ad)](LICENSE-ASSETS.md)

Build a tracked rover and drive it up a muddy hill. Program it to trace a square, then turn that square into a hexagon. Across the river a truck is waiting. How few pieces can you use to build a bridge that holds it?

**Brick Island** is an open-source 3D building game for kids and families. All activities work offline. Play in landscape on an Android tablet or use a mouse on a desktop. Tap **English · Preview** on the home screen to try the [English menus](docs/localization.md). Gameplay and detailed guides are in Simplified Chinese.

![The three hubs on the home screen](docs/screenshots/studio.png)

## Explore the island

| Create · 动手创造 | Experiment · 工程实验 |
| --- | --- |
| ![Construction workshop](docs/screenshots/build.png) | ![Tracked rover on a hill](docs/screenshots/drive.png) |
| **Build** a drivetrain, design a character, animate a gesture or paint a map. | **Test drive** the same hill on pavement and mud. Watch the tracks as well as the body. |
| ![Visual programming](docs/screenshots/code.png) | ![Bridge load test](docs/screenshots/load.png) |
| **Program** a rover in 积木编程. Step through the 履带巡游 example and watch variable A count the turns. | **Build bridges** with limited parts in four challenges. Move the truck to see how the forces change. |

| Play · 游戏乐园 | Play · 游戏乐园 |
| --- | --- |
| ![Hide and seek with cats](docs/screenshots/seek.png) | ![Armored formation](docs/screenshots/tanks.png) |
| **Hide and seek** · 积木躲猫猫. Pass the tablet between players. Can you tell which cat moved by counting footprints? | **Strategy** · Play six campaigns and three tank battles on [32×32, 64×64 or 128×128 maps](docs/gameplay.md#大地图怎么走). Campaigns, armored battles and custom matches also offer [即时战略](docs/gameplay.md#即时战略). Gather bricks, set up a factory and send a squad to escort a vehicle you built. |

### Learn from a match

Select [**Turns** (回合布阵)](docs/gameplay.md#回合布阵) in Campaigns, Tank clash or Custom games. On the tactical map (战术沙盘), plot routes for five vehicles and watch both teams move together. At Guandu, rain slows the convoy. Check the range of the red vehicles you can see. Should the shield vehicle go back to escort the grain truck?

![A rainy turn at Guandu. The blue truck's predicted stop is within range of a visible red vehicle.](docs/screenshots/field-operations.png)

After a match, open 上局回放 → 回合记录, choose a turn and tap 从这轮试排. [Change one escort order](docs/education.md#回合布阵只改一个指令) and run both plans to the finish. Find the first turn where the scores diverge. The [three-route exercise](docs/gameplay.md#三路练习) is still available on the setup screen. The in-game instructions are in Chinese.

In 游戏乐园 → 经典战役 → 即时战略, choose 官渡之战 and open [战场课堂](docs/gameplay.md#战场课堂). Pick a goal, inspect the bridges and shallows, and predict whether the team will deliver a load within 30 seconds. In the debrief, compare delivery counts and escort times. Try changing just one decision on the next run. The classroom is optional and works offline in both Classic and Strategy play. Its lessons are in Chinese.

Each campaign has a [兵法课](docs/education.md#六场战役六次选择) that pairs a line from *The Art of War* with an idea from *The Thirty-Six Stratagems*. Point out a landmark, try a two-step mission and compare two attempts. The pairings are teaching analogies. Each player can earn six seals in Classic and six in Strategy.

## A family experiment

1. Open 工程实验 → 造桥挑战 → 溪谷第一桥. Complete all four deck sections without a pier. Set the load to 5 and predict whether the truck will cross.
2. Run the test and select 受力分析 → 定位全程峰值. Why can the bridge exceed its strength limit even when it barely bends?
3. Add one pier at the midpoint. Keep the same load. Test again and compare the [peak readings](docs/screenshots/analysis.png) and their positions.

The [experiment guide](docs/education.md) includes worked examples and a recording sheet. The simulation uses simplified models for learning. Never use it to assess the safety of real structures.

## Run on desktop

Install the [standard edition of Godot 4.7.2](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable). Import `project.godot` in the editor and press F5, or use the command line.

```bash
git clone https://github.com/qiangsheng-lab/brick-island.git
cd brick-island
godot --headless --import
godot --path .
```

## On an Android tablet

**[Download the Android APK](https://github.com/qiangsheng-lab/brick-island/releases/latest/download/BrickIsland.apk)** for ARM64 devices running Android 7.0 or later. [Release notes and checksum](https://github.com/qiangsheng-lab/brick-island/releases/latest)

Brick Island (积木奇想岛) ships one APK under the original package name `org.brickisland.commander`. The main branch can include features awaiting release.

- **Already using Brick Island?** Choose the profile icon → Parent settings → Check updates. Install over the existing app to keep your work. The game only uses the network for update checks. Automatic checks are off by default. See [privacy](PRIVACY.md) and [updates](tools/UPDATES.md).
- **Moving from the former Community Edition?** Export a backup from Library → Manage in the old app, then import it into Brick Island. A fresh installation can [import all four profiles](docs/gameplay.md#从旧版迁移). On an installation with existing progress, copy individual projects instead. Keep backups private and verify the transfer before removing the old app.
- **Building locally?** Follow the [build guide](tools/BUILD.md) and run `bash tools/build_android.sh ../BrickIsland.apk`. Use a separate test device. An APK signed with your own key cannot update the official installation.

## Development

[Gameplay](docs/gameplay.md) · [Visual programming](docs/programming.md) · [Architecture](docs/architecture.md) · [Rebuilding assets](docs/assets.md) · [Roadmap](ROADMAP.md)

After the first import on Linux, check the source, run focused suites and then run all tests.

```bash
python3 tools/check_project.py
bash tools/test.sh navigation installation family_import
bash tools/test.sh
```

Ideas for models, levels and experiments are welcome. Read the [contribution guide](CONTRIBUTING.md), then [choose an issue form](https://github.com/qiangsheng-lab/brick-island/issues/new/choose). Please report security issues [privately](SECURITY.md).

## Licenses

Code, configuration and generators use [Apache-2.0](LICENSE). The listed artwork, screenshots and documentation use [CC BY 4.0](LICENSE-ASSETS.md), including commercial reuse with attribution. Font subsets retain [OFL-1.1](assets/NOTO-LICENSE.txt). Preserve applicable [credits](NOTICE) and [third-party notices](THIRD_PARTY_NOTICES.md). Rights to the sea-blue launcher background and distribution identity remain reserved. See [names and marks](TRADEMARK.md).
