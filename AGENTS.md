# 积木奇想岛 · 项目协作指南

For any game-development task, load the `router` skill first and follow the skill it points to.

## 技能与范围

- 在项目根目录读取 `.agents/skills/router/SKILL.md`，再按当前任务打开它选中的 `.agents/skills/<名称>/SKILL.md`。保留本项目的 Godot 4.7.2 标准版、GDScript 和横屏安卓平板交互。
- 技能来自 [Awesome GameDev Agent Skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills)。[锁文件](skills-lock.json) 记录来源、上游提交和内容散列。新工作区如需恢复技能，按上游说明使用 Node.js 22.20 或更高版本，在项目根目录执行 `npx -y skills@1.13.1 install -a codex --frozen-lockfile`。技能仅用于开发，游戏构建与测试不依赖 Node.js。
- 地图和关卡优先检查 `level-design`，镜头边界看 `camera-systems`，平板控件看 `godot-ui-control`，回归测试看 `godot-gdscript-headless-testing`。只读本次需要的技能和参考资料。部分技能示例使用 Godot 4.8，采用前用项目的 4.7.2 验证。若所需技能无法恢复，说明情况并沿用仓库已有的验证流程。

## 开发约定

- 先看 [源码导览](docs/architecture.md) 中对应模块和 [玩法说明](docs/gameplay.md)。从 `app/main.gd` 和 `app/navigation/navigation.gd` 追踪入口。界面用简短、孩子读得懂的中文，教学任务应能通过实际操作验证。
- 模拟、规则、地图数据和存档放在 `core/`，只引用核心层。通用渲染、控件和声音放在 `shared/`，可引用核心层。玩法交互放在 `features/`，由 `app/` 组装。移动脚本时保留配套的 `.gd.uid`。
- 保持旧作品、家庭档案和回放兼容。模拟结果由初始数据和指令复算，镜头与绘制不改变逻辑。对局使用独立地图副本，回放不写成绩。改变地图时用实际车辆检查出生区、桥宽、坡度、往返路线和胜负条件。
- 使用原创或已获授权的素材，记录来源和许可。测试只用虚构档案。按 [贡献说明](CONTRIBUTING.md) 和 [隐私说明](PRIVACY.md) 处理截图、家长设置与本地数据。

## 验证与交付

在仓库根目录执行。先用相关测试名替换示例中的 `navigation`，玩法或共享逻辑变更再跑完整回归。

```sh
godot --headless --import
bash tools/test.sh navigation
bash tools/test.sh
python3 tools/check_project.py
```

- 为新行为补充 `tests/*_test.gd`。涉及界面时，在宽屏和 4∶3 横屏检查点击、拖动、缩放、返回和重新进入，区分桌面模拟与安卓实机结果。
- 保持单一 Android 导出预设和包名 `org.brickisland.commander`。按 [构建说明](tools/BUILD.md) 将测试包放在源码目录外。不要提交个人存档、密钥、凭据、构建产物或本地技能副本。
- 默认只做本地开发和验证。只有用户明确要求发布时才升级版本、正式签名或按 [更新说明](tools/UPDATES.md) 上传 R2。
