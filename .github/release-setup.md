# 自建仓库：签名 APK 与 Release

官方 `tiann/iDroid` 用私有密钥签名；本 fork 统一使用固定密钥库 **`wenix-android.jks`**，这样 CI、本机和家里电脑打出的 APK 都能互相 `adb install -r` 覆盖安装。

## 1. 固定签名密钥：`wenix-android.jks`

仓库只认这一个签名密钥，**不要重新生成密钥库**，也不要在不同机器上分别运行 `scripts/gen-release-keystore.sh`（它生成的是另一把随机密钥，签名会不一致）。

| 项目 | 值 |
|------|----|
| keystore 文件 | `wenix-android.jks`（私钥，保存在仓库外，妥善备份） |
| 证书 DN | `CN=wang linwei` |
| 证书 SHA-256 | `4b6dcfc3d51f20580b697ec49ee892a5ab536bef6107f045ab8259b50f384636` |
| alias / 口令 | 与 GitHub Secrets `ANDROID_KS_ALIAS` / `ANDROID_KS_STOREPASS` / `ANDROID_KS_KEYPASS` 保持一致 |

### 每台机器的本地配置

把**同一个** `wenix-android.jks` 复制到本机和家里电脑（例如 `~/.config/idroid/wenix-android.jks`，权限 `600`），不要提交到仓库或公开网盘。

创建权限为 `600` 的 `~/.config/idroid/signing.env`：

```sh
export ANDROID_KEYSTORE_PATH="$HOME/.config/idroid/wenix-android.jks"
export ANDROID_KS_ALIAS="<与 GitHub Secret 相同>"
export ANDROID_KS_STOREPASS="<与 GitHub Secret 相同>"
export ANDROID_KS_KEYPASS="<与 GitHub Secret 相同>"
```

```sh
chmod 600 ~/.config/idroid/signing.env ~/.config/idroid/wenix-android.jks
```

`scripts/build-apk.sh` 在环境没有设置 `ANDROID_KEYSTORE_PATH` 时会自动读取 `~/.config/idroid/signing.env`（也可用 `IDROID_SIGNING_ENV` 指定其他路径），并把 keystore 转换成 Gradle 使用的 `build/debug.keystore`：

```sh
scripts/build-apk.sh
```

如果暂时不想用配置文件，也可以手动导出同样的变量后再运行 `scripts/build-apk.sh`。

### 构建后校验

```sh
apksigner verify --print-certs build/apk/idroid.apk |
  grep -E 'certificate DN|certificate SHA-256'
```

应输出：

```text
CN=wang linwei
4b6dcfc3d51f20580b697ec49ee892a5ab536bef6107f045ab8259b50f384636
```

## 2. GitHub Secrets（仓库 → Settings → Secrets and variables → Actions）

仓库已配置以下 Secrets，值来自 `wenix-android.jks` 和上面的 `signing.env`：

| Secret | 必填 | 说明 |
|--------|------|------|
| `ANDROID_KEYSTORE` | 是 | `wenix-android.jks` 的 Base64（**单行**，无空格） |
| `ANDROID_KS_STOREPASS` | 是 | keystore 口令 |
| `ANDROID_KS_KEYPASS` | 是 | 私钥口令 |
| `ANDROID_KS_ALIAS` | 是 | 别名（当前为 `key0`） |

更新 `ANDROID_KEYSTORE` 时不要打印密钥内容，直接通过标准输入写入：

```sh
base64 < /path/to/wenix-android.jks | tr -d '\n' |
  gh secret set ANDROID_KEYSTORE -R wanix1988/iDroid
```

`.github/workflows/apk.yml` 会把 `ANDROID_KEYSTORE` 解码成 `build/debug.keystore` 后交给 `scripts/build-apk.sh`，因此 CI 与本地使用同一签名。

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

之后只安装**同一 `ANDROID_KEYSTORE`**（即 `wenix-android.jks`）签名的构建即可互相覆盖。不要混用官方发行版或旧 `CN=iDroid release` 密钥，旧密钥已不再使用。
