# 素材来源与重建

《积木奇想岛》已附带游戏运行需要的字体、图集和图标。只想运行游戏时，直接让 Godot 导入项目即可。修改素材时，在仓库根目录按需执行下列命令。生成脚本会覆盖对应输出，提交前请检查画面和文件差异。

## 从成品找到源文件

| 仓库素材 | 来源与生成方式 |
| --- | --- |
| `assets/mark.png`、`mark_adaptive.png`、`mark_background.svg`、`mark_mono.svg` | 沿用海蓝色渐变和白色星光。主图和自适应前景取自[透明机器人](brand/logo.png)，主题图标来自[单色矢量图](brand/mono.svg)。 |
| `assets/launch/` | 过桥插画 `crossing.png` 以仓库封面原画为基础，使用图像生成工具扩展天空和桥面，适配 4:3 平板。中英文 SVG 字标由图标工具从 `docs/brand/` 同步。 |
| [仓库标识与社交图](brand/README.md) | 带嫩芽的机器人、双语字标、仓库横幅和社交预览图。与启动页共用机器人和双语字标。 |
| `assets/bricks.png` | `core/building/part_catalog.gd` 定义零件，`shared/rendering/bricks.gd` 生成造型，`tools/thumbs.gd` 按零件目录渲染图集。 |
| `assets/models.png` | 模型来自 `core/building/model_presets.gd` 和 `core/building/model_kits.gd`，由 `shared/rendering/assembly.gd` 组装。图集由 `tools/model_thumbs.gd` 渲染。 |
| `assets/landscapes.png`、`assets/tracks.png` | `tools/scene_thumbs.gd` 分别渲染地图、自由试车路线和试车场场景。 |
| `assets/armor_menu.png` | 游戏内“钢铁洪流”战场的坦克特写。游戏乐园和最近活动使用同一张图片。 |
| `assets/seek/` 下的 7 张 PNG | `tools/seek_art/art.js` 内的 SVG 绘图。小屋、城堡、松树、履带车和三只小猫也用于菜单。 |
| `assets/sans.otf`、`assets/bold.otf` | Noto Sans CJK SC 2.004 常规体、粗体子集。随附完整字体许可。 |
| `docs/screenshots/` | 游戏运行时截取的示例界面。迁移示例使用虚构的家庭数据。 |

其余图形主要在运行时生成。菜单天空和图案见 `app/navigation/island_art.gd`，战役插画见 `shared/ui/campaign_art.gd`，人物见 `shared/rendering/people_model.gd`，坦克和场景细节见 `shared/rendering/armor_tank.gd` 与 `shared/rendering/armor_landmarks.gd`。车辆声、人物提示音和界面提示音由游戏代码合成。

## 重建图标和图集

使用 Godot 4.7.2。修改 `docs/brand/` 下的源图或 `assets/mark_background.svg` 后运行以下命令。启动图标和字标可无头生成，三维缩略图需要 OpenGL。Android 使用不带圆角的独立前景和全幅背景。主题图标只依赖透明度，眼睛、笑脸和叶脉需保留镂空。

```bash
godot --headless --import
godot --headless --script tools/launcher_icons.gd
godot --audio-driver Dummy --script tools/thumbs.gd
godot --audio-driver Dummy --script tools/model_thumbs.gd
godot --audio-driver Dummy --script tools/scene_thumbs.gd
godot --headless --import
bash tools/test.sh visual_identity launch_screen bricks models lab_track
```

**坦克封面**单独取景。参考 [坦克渲染测试](../tests/armor_tank_test.gd) 的场景初始化与布阵，使用 `core/simulation/armor_sim.gd` 的 `scenario(0, 1, 0)` 建立松涛浅滩的均衡编队。将地图交给 `stage.load_world`，再用 `stage.deploy` 放置车辆。用 1040 × 630 的视口拍摄蓝队第一辆车，关闭界面覆盖层。以下片段给出近景取景参考。

```gdscript
stage.focus = stage.pawns[0].root.position + Vector3.UP * 0.67
stage.yaw = 0.47
stage.pitch = 0.75
stage.update_camera()
stage.cam.size = 8.5
await RenderingServer.frame_post_draw
```

把视口画面保存为 PNG，在游戏乐园和首页最近活动中检查缩略图构图。不同渲染环境下的抗锯齿和阴影可能略有差异。

## 重建躲猫猫插画

使用 Python 3、Pillow、Playwright 和 Chromium。若 Chromium 不在系统命令路径中，可用环境变量 `CHROMIUM` 指定其可执行文件。脚本在离线页面中渲染本地 SVG，并检查透明通道与尺寸。场景贴图为 480 × 336，猫咪贴图为 300 × 300。

```bash
python3 tools/seek_art/export.py
godot --headless --import
bash tools/test.sh seek_map seek_ui
```

## 重建简体中文字体

本仓库的字体来自 Debian 包 `fonts-noto-cjk` 中的 `NotoSansCJK-Regular.ttc` 和 `NotoSansCJK-Bold.ttc`。两者使用第 3 个字体面，索引为 2。原字体版本为 2.004。生成器使用 fontTools 保留项目根目录 GDScript 中的字符、GB 2312 字符及部分标点和符号。

在 Debian 环境下安装 `fonts-noto-cjk` 和 Python 的 `fonttools`。源文件应位于 `/usr/share/fonts/opentype/noto/`。生成器会优先选择 `NotoSansCJK-Medium.ttc`，缺少该文件时使用 Regular。要匹配仓库的常规体，请使用只有 Regular 和 Bold 两种字重的环境。

```bash
python3 tools/font.py
godot --headless --import
```

修改字体来源后需核对字重、字形覆盖及版权，更新[字体版权与 OFL 1.1 全文](../assets/NOTO-LICENSE.txt)和[第三方声明](../THIRD_PARTY_NOTICES.md)。请在没有系统中文回退字体的设备上检查新增汉字，特别是游戏标题与按钮。

## 生成示例截图

以下 Linux 示例使用临时存档，从游戏内菜单进入各个页面。在具有图形显示的环境中运行，检查输出后选用所需 PNG。请勿把玩家的个人资料、家庭存档或自定义作品作为示例上传。

```bash
preview="$(mktemp -d)"
XDG_DATA_HOME="$preview/profile" CAPTURE_PATH="$preview" BRICK_TEST=1 \
  godot --resolution 1440x900 --audio-driver Dummy --script tests/screens.gd
printf '%s\n' "$preview"
```

要复现[战术沙盘](screenshots/field-operations.png)，用空白测试档案运行下面的命令。脚本会进入官渡大地图，沿用初始部署走两轮，雨天打开「红队射程」。

```bash
preview="$(mktemp -d)"
XDG_DATA_HOME="$preview/profile" CAPTURE_PATH="$preview" BRICK_TEST=1 \
  godot --resolution 1440x900 --audio-driver Dummy --script tests/screens.gd -- field-operations
```

要复现[赤壁远征](screenshots/expedition.png)，用空白测试档案把参数换为 `expedition`。脚本从游戏乐园进入战术沙盘，选择赤壁远征，第 3 回合点「全队路线」和「展开」。

要复现[同局两种结局](screenshots/field-outcome.png)，另取空白测试档案，把上面命令结尾的 `field-operations` 换为 `field-outcome`。脚本依次进行八轮指挥，回到第 5 回合改成休整，再按游戏规则推演两种安排。

要复现[淝水渡口预告](screenshots/feishui-forecast.png)，用空白测试档案把参数换为 `feishui-forecast`。脚本进入快速局挑战，在第 5 轮派修理车去北渡口。

要复现[极光冰港信标对照](screenshots/beacon-outcome.png)，用空白测试档案把参数换为 `beacon-outcome`。脚本沿用初始部署到第 10 回合，在回放中改派飞轮车，查看首次分差，再返回终局。

要复现[三路练习](screenshots/turns.png)的第一轮，用空白测试档案运行下面的命令。脚本会进入经典战役，切换到三路练习，选择双翼阵，再给中路安排「顺风出发」。

```bash
preview="$(mktemp -d)"
XDG_DATA_HOME="$preview/profile" CAPTURE_PATH="$preview" BRICK_TEST=1 \
  godot --resolution 1440x900 --audio-driver Dummy --script tests/screens.gd -- turns
```

## 复用与署名

自有美术、图集、截图及文档使用 [CC BY 4.0](../LICENSE-ASSETS.md)。程序及生成工具使用 [Apache-2.0](../LICENSE)。字体使用 [OFL-1.1](../assets/NOTO-LICENSE.txt)。机器人和字标可以按素材许可复用，海蓝色专用图标背景保留原有权利。分支的命名与来源说明请参阅[品牌说明](../TRADEMARK.md)。
