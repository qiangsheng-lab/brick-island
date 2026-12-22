# 《积木奇想岛》构建说明

## 本地运行

安装 [Godot 4.7.2 标准版](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable)。在项目根目录运行以下命令，或在 Godot 编辑器中导入 `project.godot` 后按 F5。桌面游戏可离线运行，无需 Android SDK。

```bash
godot --headless --path . --import
godot --path .
```

桌面版的存档位于 Godot 用户数据目录下的 `BrickCommander` 文件夹。使用游戏内的「作品库 → 作品管理」导出家庭备份或[迁移旧作品](../docs/gameplay.md#从旧版迁移)。备份可能包含人名和作品内容，请保存在私人位置。

## Android 本地测试

以下步骤适用于 Linux，目标设备为 ARM64 安卓平板，最低 Android 7.0，建议 Android 10 或以上，支持 OpenGL ES 3。

1. 使用编辑器的导出模板管理器安装 [Godot 4.7.2 官方导出模板](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable)。
2. 准备 JDK 21、OpenSSL、Android SDK Platform-Tools 和 Build-Tools 36.0.0。默认 SDK 路径为 `$HOME/Android/Sdk`，其他路径可用 `ANDROID_HOME` 指定。确保 `godot` 和 `java` 在 PATH 中。
3. 在项目根目录构建。输出位置和密钥目录均在源码目录外。

```bash
bash tools/build_android.sh ../BrickIsland.apk
python3 tools/check_project.py ../BrickIsland.apk
```

项目只有一个 Android 导出预设，包名为 `org.brickisland.commander`。所有玩法都能离线运行。唯一的联网权限供家长检查更新使用，详见[隐私说明](../PRIVACY.md)。脚本执行 16 KiB 对齐、签名和验证，并核对包名、版本、架构及权限。

### 签名与安装

**本地测试**　上面的命令首次运行时，在 `${XDG_DATA_HOME:-$HOME/.local/share}/brick-island/test-signing` 创建 `test.p12` 和 `test.pass`。也可用 `BRICK_ISLAND_KEYS` 指向项目外尚未创建的目录。后续运行复用同一密钥。若目录存在但文件不全，构建会停止。

测试签名无法覆盖用户安装的发行包，也无法安装应用内提示的官方更新。请使用独立的测试设备。为更换签名卸载应用会清除存档。如自行分发修改版，请使用自己的包名、更新配置和标识，参见[品牌说明](../TRADEMARK.md)。

**维护者构建**　使用同一份源码、同一预设和包名。在有正式密钥的受信环境执行以下命令。

```bash
bash tools/build_android.sh --release ../BrickIsland.apk
```

`BRICK_SIGNING_DIR` 默认指向项目外的 `${XDG_DATA_HOME:-$HOME/.local/share}/brick-commander/signing`。正式签名依赖已有的 `release.p12` 与 `password`，生成更新清单还需要 `updates.pem`。脚本用[证书指纹](android_cert.sha256)核对正式签名，缺少密钥或签名不匹配都会停止。构建本身不会上传文件。参考 [R2 发布说明](UPDATES.md)。

## 测试与 CI

```bash
python3 tools/check_project.py
godot --headless --import
bash tools/test.sh
```

每组测试使用单独的临时存档。受保护的主分支要求名为 [Community checks](../.github/workflows/ci.yml) 的检查通过。该名称沿用原分支保护设置。CI 验证资源、更新配置和 Godot 工具的 SHA-256，运行全量测试，再用临时测试证书构建并检查同一个应用。CI 不接触正式签名，不上传 APK。

## 可选的本机浏览器预览

安装 Web 导出模板后，执行以下命令。

```bash
mkdir -p ../brick-island-web
godot --headless --path . --export-release Web ../brick-island-web/index.html
python3 -m http.server --bind 127.0.0.1 --directory ../brick-island-web 3000
```

在支持 WebGL 2 的浏览器打开 [本机页面](http://127.0.0.1:3000/)。浏览器清理站点数据会删除网页存档。

## 图标与积木预览

启动图标、首页和检查更新窗口共用 `assets/mark.png`。Android 系统启动图和自适应图标共用透明前景 `assets/mark_adaptive.png`。更换形象时更新 `docs/brand/logo.png`、`docs/brand/mono.svg` 和 `assets/mark_background.svg`，再运行下方的生成和导入命令。Android 彩色前景和单色图标须位于 432 像素画布中心、半径 132 像素的安全圆内。

Godot 启动图和过桥开场共用 `assets/launch/crossing.png`。引擎按屏幕等比铺满画面，游戏读取菜单语言后叠加中英文字标。这样从系统进入游戏时只显示一次机器人头像。画面左侧要给标题留出天空。检查 4:3 和 16:9 横屏下的叶尖、履带、文字和光点。开场会自动结束，触摸、鼠标、按键或 Android 返回键均可跳过。

更改积木外形或模型时可重新渲染预览，三个缩略图脚本需 OpenGL 显示环境。其他资源的生成说明见[素材清单](../docs/assets.md)。

```bash
godot --headless --script tools/launcher_icons.gd
godot --headless --import
godot --audio-driver Dummy --script tools/thumbs.gd
godot --audio-driver Dummy --script tools/model_thumbs.gd
godot --audio-driver Dummy --script tools/scene_thumbs.gd
godot --headless --import
bash tools/test.sh visual_identity launch_screen bricks models lab_track weapon_mount
```
