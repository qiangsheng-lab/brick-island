# 本地数据与备份 · Privacy

《积木奇想岛》无需注册，所有玩法都可离线使用。游戏没有广告、行为分析、内购或云存档。旧社区版与原发行版已合并维护。

## 可选的更新检查

Android 应用只申请 `INTERNET` 权限。自动检查默认关闭。家长可在「右上角头像 → 家长设置」手动检查，也可以开启每天首次启动时的检查，随时可关闭。断网不影响游戏。

检查时，游戏通过 HTTPS 从 Cloudflare R2 请求同一个公开的版本清单。请求不包含家庭档案、昵称、作品或设备标识。网络服务商可能处理 IP 地址、请求时间和常规 HTTP 请求头。选择下载后，浏览器访问安装包地址，安装由家长和安卓系统确认。网页构建不发起应用更新检查。

**请把备份当作全家的私人文件保管。** 导出包含四份家庭档案，文件没有加密。即使只想展示一辆车，也不要把备份上传到 GitHub。

## 存在设备上的内容

| 类别 | 可能包含的内容 |
| --- | --- |
| 家庭档案与偏好 | 档案昵称、当前档案、最近活动、成长记录、音效和操作布局 |
| 作品 | 名称、积木、人物昵称与台词、程序、地图、队伍、保存时间、历史版本及回收站 |
| 游戏进度 | 试车成绩、造桥草稿与记录、战役星级、推演回放数据、躲猫猫地图及作品缩略图 |

四份档案方便家庭成员轮流玩。共用设备的人可以切换档案、查看内容和导出备份。建议使用虚构昵称，避免在作品名或人物台词中填写真实身份信息。

游戏自动写入 Godot 的 `user://atelier.json`，写入期间可能有 `.new` 临时文件，并保留上一份 `.backup` 用于损坏恢复。桌面版继续使用 `BrickCommander` 用户目录。安卓包名为 `org.brickisland.commander`。游戏不会上传本机资料。

## 迁移与删除

- 在「作品库 → 作品管理 → 导出备份」选择保存位置。导出的 `BrickCommander-1` 格式 JSON 带有校验摘要，能帮助发现文件损坏，内容仍可被读取和修改。系统备份或你选用的云盘也可能保存副本。
- 在支持导入的平台，选择「作品库 → 作品管理 → 导入作品」。只从可信的兼容备份选择一个当前作品或历史版本。游戏会先为本机当前作品留存版本，再把选中的作品复制到当前档案。其他家庭档案保持原样。
- 旧社区版（`org.brickisland.commander.community`，桌面目录 `BrickIslandCommunity`）的存档由原应用单独保存。仅当四份本机档案都处于初始状态时，可手动选择「迁入全部家庭档案」并确认。此操作只复制玩家档案和当前玩家序号，保留本机的操作、音效、语言和更新设置。详见[迁移说明](docs/gameplay.md#从旧版迁移)。
- 作品移入回收站后依然可恢复。要删除本机全部进度，请先确认家人是否需要保留作品，再关闭游戏，在 Android 的应用设置清除本应用存储，或在桌面系统删除对应的用户数据目录。此操作会影响所有四个档案。已另存的备份和系统同步的副本需分别处理。

## 在 GitHub 上交流

GitHub 上的提问与代码贡献由你主动发起，适用 [GitHub 隐私声明](https://docs.github.com/site-policy/privacy-policies/github-general-privacy-statement)。请使用虚构的测试档案，检查截图和日志，勿公开儿童照片、姓名、学校、联系方式或家庭备份。涉及数据泄露风险的技术问题请按[安全说明](SECURITY.md)私下报告。

**English summary.** All activities work offline. Android requests Internet permission for optional update checks. Automatic checks are off by default. An update check requests a public manifest from Cloudflare R2 over HTTPS. The service may see your IP address, request time and request headers. Game data stays on the device. A parent chooses whether to download the APK in a browser and install it. Anyone with access to the game can switch profiles and export all four profiles, history and trash in a readable backup. Keep copies private. Importing all profiles requires an unused destination and confirmation. It preserves local settings, including consent to check for updates. Clearing app data removes local progress for all four players.
