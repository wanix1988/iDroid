# 自建仓库：签名 APK 与 Release

官方 `tiann/iDroid` 用私有密钥签名；自建 fork 应使用**你自己的固定密钥**，这样每次 CI / 本地打包都能 `adb install -r` 覆盖安装。

## 1. 生成密钥库（只需一次）

Git Bash 或 Linux/macOS：

```sh
scripts/gen-release-keystore.sh
```

会生成 `build/release.keystore`（默认别名 `debug`，口令 `android`）。脚本末尾会输出 **Base64**，用于 GitHub Secret。

本地编译使用同一密钥：

```sh
export ANDROID_KEYSTORE_PATH=build/release.keystore
# 若改过口令：
# export ANDROID_KS_STOREPASS=... ANDROID_KS_KEYPASS=... ANDROID_KS_ALIAS=...
scripts/build-apk.sh
```

Windows PowerShell（无 `base64 -w 0` 时）：

```powershell
scripts\gen-release-keystore.sh   # 在 Git Bash 中运行
[Convert]::ToBase64String([IO.File]::ReadAllBytes("build\release.keystore")) | Set-Clipboard
```

## 2. GitHub Secrets（仓库 → Settings → Secrets and variables → Actions）

| Secret | 必填 | 说明 |
|--------|------|------|
| `ANDROID_KEYSTORE` | 是 | `release.keystore` 的 Base64（**单行**，无空格） |
| `ANDROID_KS_STOREPASS` | 否 | 密钥库口令（默认 `android` 可不设） |
| `ANDROID_KS_KEYPASS` | 否 | 密钥口令（默认同 storepass） |
| `ANDROID_KS_ALIAS` | 否 | 别名（默认 `debug`） |

## 3. Fork 的 Mac 构建 runner（可选）

完整 APK 需要 `APK` workflow 里的 **ios** 任务（guest / Metal bundle），使用 GitHub 托管镜像标签 **`xcode-27`**（自带 Xcode 27.2 / iOS 27.2 SDK，upstream 和 fork 相同）。旧的 `macos-14` 已下线，不要再设成它。

Fork 可在 **Settings → Secrets and variables → Actions → Variables** 添加：

| Variable | 示例 | 说明 |
|----------|------|------|
| `APK_IOS_RUNNER` | `xcode-27-xlarge` | 可选；覆盖默认的 Mac runner 标签 `xcode-27` |
| `APK_XCODE_APP` | `Xcode_27.2` | 可选；不填时按 `Xcode_27.2` / 默认 Xcode 顺序选择 |
| `APK_IOS_BUILD` | `1` | **强制**重新跑 Mac 的 `ios` 任务（即使 Actions 缓存仍命中）。平常不用设：缓存**未命中**时会自动在 Mac 上编 guest。 |

合并上游后若 guest 改为 **guest-daemon / guest-hooks** 等，旧的 `ios-xcode-*` Actions 缓存**不能**再打 APK，必须让 **`ios`（Mac）成功一次**。`guest/` 变更后缓存未命中时会自动跑 Mac；*not acquired by Runner* 时请隔几小时 **Re-run workflow** 或等 **Mac retry**（最多 12 次）。Mac 一直失败时 Linux `build` 会卡在缓存校验或 APK，属正常现象。

需要无视旧缓存、完全重编 guest 时设 **`APK_IOS_BUILD=1`**。

## 4. 发布 Release

推送 **annotated tag** `v*`（与 `git describe` 一致，例如 `v0.12.1`）：

```sh
git tag -a v0.12.1 -m "My build 0.12.1"
git push origin v0.12.1
```

`.github/workflows/apk.yml` 会：

1. 构建完整 APK（需 `ANDROID_KEYSTORE`）
2. **`release` job** 把 `out/iDroid-v0.12.1.apk` 上传到 GitHub Release（`latest`）

在 **main** 上每次 push（且已配置 `ANDROID_KEYSTORE`）还会更新预发布 **`beta`**（`iDroid-beta.apk`），可在应用设置里开启测试版通道安装。

也可在 Actions 页手动 **Run workflow → APK**（`workflow_dispatch`）。

`.github/workflows/sync-upstream-tag.yml` 每小时检查一次 `tiann/iDroid` 的 `main` 上最新且已合入的 `v*` tag。该 tag 尚无 Release 时，它会先把 upstream `main` 合入本 fork 的 `main`、把 tag 指向合并后的 `main` 提交，再显式触发 `apk.yml` 在该 tag 上构建并用 `ANDROID_KEYSTORE` 发布正式版。也可以在 Actions 页手动运行 **Sync upstream tag**。

定时同步用 `SYNC_TOKEN` secret 推送 `main`：需要 `repo` 和 `workflow` scope（或带对应权限的 fine-grained PAT），因为 upstream 的合并通常也会改动 `.github/workflows/`，而 `GITHUB_TOKEN` 不能推送 workflow 文件改动。

## 5. 与官方 APK 无关

你已卸载官方包；之后只安装**同一 `ANDROID_KEYSTORE`** 签名的构建即可互相覆盖。不要混用官方发行版与自建密钥。