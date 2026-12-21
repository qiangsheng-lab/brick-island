# 本地数据与备份 · Privacy

本说明适用于此仓库默认配置构建的《积木奇想岛·社区版》。游戏可离线使用，无需注册，不集成广告、行为分析或云存档。社区版 Android 包不申请联网权限，默认关闭在线更新。自行引入网络服务的衍生版应另行说明其数据处理方式。

**请把备份当作全家的私人文件保管。** 导出包含四份家庭档案，文件没有加密。即使只想展示一辆车，也不要把备份上传到 GitHub。

## 存在设备上的内容

| 类别 | 可能包含的内容 |
| --- | --- |
| 家庭档案与偏好 | 档案昵称、当前档案、最近活动、成长记录、音效和操作布局 |
| 作品 | 名称、积木、人物昵称与台词、程序、地图、队伍、保存时间、历史版本及回收站 |
| 游戏进度 | 试车成绩、造桥草稿与记录、战役星级、推演回放数据、躲猫猫地图及作品缩略图 |

四份档案方便家庭成员轮流玩。共用设备的人可以切换档案、查看内容和导出备份。建议使用虚构昵称，避免在作品名或人物台词中填写真实身份信息。

游戏自动写入 Godot 的 `user://atelier.json`，写入期间可能有 `.new` 临时文件，并保留上一份 `.backup` 用于损坏恢复。桌面版使用独立的 `BrickIslandCommunity` 用户目录。安卓社区版包名为 `org.brickisland.commander.community`，与正式版分开存储。游戏不会主动将这些资料上传到项目维护者的服务器。

## 迁移与删除

- 在「作品库 → 作品管理 → 导出备份」选择保存位置。导出的 `BrickCommander-1` 格式 JSON 带有校验摘要，能帮助发现文件损坏，内容仍可被读取和修改。系统备份或你选用的云盘也可能保存副本。
- 在支持导入的平台，选择「作品库 → 作品管理 → 导入作品」。只从可信的兼容备份选择一个当前作品或历史版本。游戏会先为本机当前作品留存版本，再把选中的作品复制到当前档案。其他家庭档案保持原样。
- 作品移入回收站后依然可恢复。要删除本机全部社区版进度，请先确认家人是否需要保留作品，再关闭游戏，在 Android 的应用设置清除社区版存储，或在桌面系统删除对应的社区版用户数据目录。此操作会影响所有四个档案。已另存的备份和系统同步的副本需分别处理。

## 在 GitHub 上交流

GitHub 上的提问与代码贡献由你主动发起，适用 [GitHub 隐私声明](https://docs.github.com/site-policy/privacy-policies/github-general-privacy-statement)。请使用虚构的测试档案，检查截图和日志，勿公开儿童照片、姓名、学校、联系方式或家庭备份。涉及数据泄露风险的技术问题请按[安全说明](SECURITY.md)私下报告。

**English summary.** The default community build works offline. Its Android package requests no Internet permission. Game data stays in the local user directory. Anyone with access to the game can switch profiles. An exported JSON backup contains all four profiles, including version history and trash, in readable form. Keep it private. Clearing community app data removes local progress for everyone. Delete exported or synced copies separately.
