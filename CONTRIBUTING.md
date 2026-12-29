# 参与积木奇想岛 · Contributing

欢迎用中文或英文交流。第一次参与可以从复现一个操作问题、补充一张地图的玩法说明，或设计一次亲子实验开始。

Issues and pull requests in English are welcome. Use a fresh test profile and fictional names. Never attach family backups or identifying information about children. Report vulnerabilities privately through [SECURITY.md](SECURITY.md).

## 提出想法

先搜索[现有讨论](https://github.com/qiangsheng-lab/brick-island/issues)。发现新问题或有新想法时，选择[问题报告、功能建议、教育实验或模型投稿](https://github.com/qiangsheng-lab/brick-island/issues/new/choose)。玩法、存档格式或依赖有较大变动时，建议先用简短示例讨论目标。

- 问题报告请写清入口、操作步骤、预期和实际结果。用默认作品或自己制作的最小示例复现。
- 实验建议请说明只改变哪个条件、保持哪些条件不变、如何观察结果。注明游戏模拟的局限。
- 模型投稿请提供简短的拼法、零件清单或生成步骤。请勿上传存档、导出的家庭备份、第三方品牌说明书或未获授权的模型。

GitHub 的讨论和提交记录是公开的。请由成年人检查截图、录像、日志、文件名与 Git 作者信息，去掉儿童姓名、面孔、声音、学校、住址、账号及设备标识。详见[本地数据与备份](PRIVACY.md)。

## 修改与测试

如果用 Codex 辅助游戏开发，先读项目的 [AGENTS.md](AGENTS.md)。其中有按锁文件还原游戏开发技能的命令。常规构建和测试可以直接使用下列流程。

1. Fork 仓库，从最新的 `main` 创建 `feature/<主题>` 或 `fix/<主题>` 分支。每个 PR 聚焦一项可独立验证的改动。
2. 使用 Godot 4.7.2 标准版。先读[架构说明](docs/architecture.md)，涉及图形编程或素材时可参考[编程指南](docs/programming.md)和[素材清单](docs/assets.md)。
3. 在 Linux 项目根目录运行下面的命令。测试脚本为每个用例创建独立的临时存档。修改玩法时补充对应的回归用例。

```sh
godot --headless --import
bash tools/test.sh navigation
bash tools/test.sh
python3 tools/check_project.py
```

4. 涉及界面时在横屏下走一遍进入、操作、返回和再次打开的流程。涉及存档时用虚构档案检查新建、旧数据读入与手动导入。请注明未验证的平台。安卓构建流程见[构建说明](tools/BUILD.md)。
5. 向 `main` 发起 PR，说明改动原因、复现或验证步骤及测试结果。不提交编辑器缓存、签名材料、访问凭据、安装包或个人数据。

## 贡献授权

提交前请确认你有权按项目相应许可公开改动。代码及生成脚本采用 [Apache-2.0](LICENSE)，自有美术与文档采用 [CC BY 4.0](LICENSE-ASSETS.md)。新增素材请一并提供作者或署名、来源、许可、改动说明和可复现的生成步骤。第三方内容遵循其原许可，名称与标识使用见[品牌说明](TRADEMARK.md)。

By submitting a contribution, you agree to license it under the applicable project license above. Document the provenance and license of any third-party material.
