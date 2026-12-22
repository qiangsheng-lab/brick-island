# 《积木奇想岛·社区版》构建说明

## 本地运行

安装 [Godot 4.7.2 标准版](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable)。在项目根目录运行以下命令，或在 Godot 编辑器中导入 `project.godot` 后按 F5。桌面游戏可离线运行，无需 Android SDK。

```bash
godot --headless --path . --import
godot --path .
```

桌面版的存档位于 Godot 用户数据目录下的 `BrickIslandCommunity` 文件夹。使用游戏内的「作品库 → 作品管理」导出家庭备份或手动导入作品。备份可能包含人名和作品内容，请保存在私人位置。

## Android 本地测试

以下步骤适用于 Linux，目标设备为 ARM64 安卓平板，最低 Android 7.0，建议 Android 10 或以上，支持 OpenGL ES 3。

1. 使用编辑器的导出模板管理器安装 [Godot 4.7.2 官方导出模板](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable)。
2. 准备 JDK 21、OpenSSL、Android SDK Platform-Tools 和 Build-Tools 36.0.0。默认 SDK 路径为 `$HOME/Android/Sdk`，其他路径可用 `ANDROID_HOME` 指定。确保 `godot` 和 `java` 在 PATH 中。
3. 在项目根目录构建离线测试包。

```bash
bash tools/build_android.sh ../BrickIslandCommunity.apk
```

脚本用标准模板导出、执行 16 KiB 对齐并签名，随后验证签名证书、包名、版本、架构和权限。通过检查后输出 APK 和 SHA-256 摘要。包名为 `org.brickisland.commander.community`，不申请联网权限。与其他渠道的应用可并存，存档彼此独立。

### 测试签名

首次构建会在 `${XDG_DATA_HOME:-$HOME/.local/share}/brick-island-community/debug` 新建专用测试密钥，后续构建复用同一对文件。也可设置 `BRICK_ISLAND_KEYS` 指向项目外尚未创建的目录，或自行准备以下文件。

| 文件 | 说明 |
| --- | --- |
| `community.p12` | PKCS#12 测试密钥库，别名 `community`，密钥与密钥库使用同一密码 |
| `community.pass` | 仅本机用户可读的单行密码文件 |

指定的目录如已存在但文件不全，脚本会停止。请妥善保管密钥，切勿提交至仓库或包含在分发包中。覆盖安装需要相同包名及相同签名。签名丢失后卸载重装会清除本机存档，请先导出备份。

## 测试与 CI

```bash
python3 tools/check_community.py
godot --headless --import
bash tools/test.sh
```

测试脚本在独立临时目录中创建档案。提交到 `main` 或发起拉取请求后，[Community checks](../.github/workflows/ci.yml) 会核对资源和离线配置，校验 Godot 和导出模板的 SHA-256，执行导入、全量测试与 Android 构建。测试密钥和 APK 仅存在于临时运行环境，不上传构建产物。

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
