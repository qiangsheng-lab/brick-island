# 安卓版本与 Cloudflare R2 更新

## 家长如何更新

点右上角头像，进入「家长设置 → 检查更新」。自动检查默认关闭，可选择每天首次启动时检查。游戏从 [内置地址](../app/updates.gd) 读取稳定版清单，验证来源与签名后，只对更大的 Android 版本号提供下载。家长确认后由浏览器下载 APK，打开文件后再由安卓校验签名并确认安装。游戏不会上传家庭档案。

1.0.0 没有联网权限，需要先手动覆盖安装一次。旧社区版使用不同包名，按[存档迁移说明](../docs/gameplay.md#从旧版迁移)导出再导入。请保留原应用和备份。

## 本地测试

运行 `bash tools/test.sh updates update_ui installation family_import`。测试使用历史公开清单、独立的测试公钥、保留的 `.invalid` 域名和模拟网络响应。它们不访问 R2。网页构建不检查安卓更新。测试签名的 APK 无法用于正式发布。

## 生成更新清单

仅在准备发行时，在项目根目录完成以下操作。

1. 同步修改 `project.godot` 和 `export_presets.cfg` 中的三段式版本名和递增的 Android 整数版本号，运行[完整测试与正式签名构建](BUILD.md)。
2. 使用 Python 3.10 以上和 `cryptography>=42`。在受信环境中保管项目外的正式密钥。仓库仅包含公开更新地址、验签公钥和安卓证书指纹。
3. 设置 `notes` 为本次真实更新说明，最多 180 个字符、三行。下面的命令只在本地输出，保留 APK 原件以便中断后重试。

```bash
apk=../BrickIsland.apk
manifest=../stable.json
python3 tools/release.py "$apk" --notes "$notes" --out "$manifest"
```

发布工具校验 APK 的签名证书、包名、版本、架构、权限和大小，生成 SHA-256 摘要并签名。清单内沿用 `BrickCommander.apk` 这一历史下载文件名，确保原有安装可以识别。它指向本次构建的同一份 APK。

## 发布并验证

仅在明确发布时安装 `boto3>=1.40,<2`，通过安全的发布环境提供 `CLOUDFLARE_ACCOUNT_ID`、`R2_BUCKET`、`R2_ACCESS_KEY_ID`、`R2_SECRET_ACCESS_KEY`。临时凭据还需 `R2_SESSION_TOKEN`。使用已有公开更新域名对应的桶，将[访问权限](https://developers.cloudflare.com/r2/api/tokens/)限制在目标桶。不要在仓库、APK 或 CI 日志中保存凭据。

确认本地检查通过，继续使用同一份安装包和更新说明。只有加入 `--publish` 才写入 R2。

```bash
python3 tools/release.py "$apk" --notes "$notes" --out "$manifest" --publish
```

工具先验证已有清单，拒绝降级和同版本号的不同内容，随后依次执行以下步骤。

1. 通过 [R2 条件写入](https://developers.cloudflare.com/r2/api/s3/conditional-operations/) 创建 `brick-commander/<版本名>/<SHA-256>/BrickCommander.apk`。已存在的对象不会被覆盖。通过公开 HTTPS 地址下载并逐字节核对安装包。
2. 使用读取到的 ETag 更新 `brick-commander/updates/stable.json`，首次发布只在清单不存在时创建。清单设置 `no-store`，写入后再次从公开地址读取并核对所有字节。
3. 如遇并发写入冲突，请核对线上清单后再决定是否递增版本号。网络异常时，使用同一个 APK 与相同说明重试即可。若线上已发布问题版本，请用更大的整数版本号发布修复。已有客户端会忽略较低版本号。

## 清单协议

清单为 UTF-8 JSON，最大 16 KiB。签名输入依次为 `schema`（1）、`packageName`（`org.brickisland.commander`）、`channel`（`stable`）、`versionCode`、`versionName`、`size`（字节数）、`sha256`（小写十六进制）、`url`、`notes`。用一个 LF 连接各字段的字符串值，末尾不追加换行。使用 RSA-2048、PKCS#1 v1.5 和 SHA-256 签名这些 UTF-8 字节，将标准 Base64 编码的签名写入 `signature`。字段定义与 `app/updates.gd` 保持一致。当前公开端点为 Cloudflare 的 `r2.dev` 开发域名，适合家庭小范围下载，受平台限流约束。
