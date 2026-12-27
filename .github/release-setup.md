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

完整 APK 需要 `APK` workflow 里的 **ios** 任务（guest / Metal bundle）。上游使用自托管标签 `xcode-27`。

Fork 可在 **Settings → Secrets and variables → Actions → Variables** 添加：

| Variable | 示例 | 说明 |
|----------|------|------|
| `APK_IOS_RUNNER` | `macos-15` | Mac runner 标签（fork 默认已是 `macos-15`） |
| `APK_XCODE_APP` | `Xcode_26.3` | 可选；不填时自动在 `Xcode_27.2` / `Xcode_26.3` 等之间选择 |
| `APK_IOS_BUILD` | `1` | **需要 Mac 编 guest 时设为 `1`**（`guest/`、相关 `scripts/build-*.sh` 或 gpu bundle 输入变更后）。默认 **不跑 Mac**（避免 `macos-*` 排队超时）；Linux 只使用与当前提交 **完全匹配** 的 `ios-xcode-*` Actions 缓存。 |

`guest/` 有更新、缓存未命中或校验提示 *stale* 时：在 Mac runner 不紧张时设 **`APK_IOS_BUILD=1`** 跑一次 **APK** workflow，写入新的 `build/ios` 缓存后再改回未设置（或 `0`）。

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

## 5. 与官方 APK 无关

你已卸载官方包；之后只安装**同一 `ANDROID_KEYSTORE`** 签名的构建即可互相覆盖。不要混用官方发行版与自建密钥。