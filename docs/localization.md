# 菜单语言

在首页顶栏或「家庭中心 → 家长设置」点 **English · Preview**，可预览英文菜单。在同一位置点 **简体中文** 切回。预览覆盖启动页、首页、二级菜单、自定义任务选择、最近活动、作品库和家庭设置。玩法内部、预设名称、历史记录和许可正文仍保留原文。

## 文案和数据

- `locales/menu_text.gd` 读取 [简体中文](../locales/zh_CN.gd) 和 [英文](../locales/en.gd) 两份词典。缺失英文条目时使用中文。两份资源随游戏打包，离线可用。
- `app/main.gd` 从存档顶层的可选字段 `menu_locale` 读取全家共用的菜单语言。只有 `en` 启用英文，旧档、无效值和 `zh_CN` 都显示中文。切换时刷新菜单和顶栏，保留正在操作的编辑器或游戏页面。
- 下次启动时，[过桥开场](../app/launch_screen.gd) 根据菜单语言选择 `wordmark-zh.svg` 或 `wordmark-en.svg`。修改 `docs/brand/` 下的字标后，运行 [图标生成命令](../tools/BUILD.md) 同步到游戏。
- `app/navigation/navigation.gd` 定义路由和任务顺序。用 `words.title("build")` 生成标题，用 `go("build")` 跳转。保持路线键、任务编号、徽章键和预设索引不变。档案名、作品名以及存档里的车辆名称原样显示。

## 增加文案

同步更新两份词典的 `TITLES`、`HINTS` 或 `MESSAGES`。含变量的句子使用完整模板，保留占位符的类型和顺序。检查标题、提示和无障碍说明所用的键。新增关卡时也要检查最近活动中的名称。

```sh
godot --headless --import
bash tools/test.sh launch_screen menu_locale navigation installation family_import update_ui
```

测试涵盖词典键和格式符、两种横屏比例的菜单尺寸、点按进入推演、重启后的语言和最近活动，以及切换时保留当前页面。
