# 旗驭小智——在 GitHub Actions 云端打包

[English](README.md) | 中文

旗驭小智的品牌、钉钉登录和预装的 `dsh-xiaozhi` 插件都放在本目录和 Qiyu workflows 中。Windows 使用 GitHub 托管的 Windows runner；Linux 在原生 GitHub 托管 runner 上同时构建 amd64 和 arm64 `.deb` 包。workflows 会在 runner 的检出目录中应用补丁和品牌脚本，不会修改已提交的源码文件。

| 文件 | 用途 |
| --- | --- |
| `../../.github/workflows/qiyu-package.yml` | Windows 云端打包入口：Actions → “旗驭小智 · Windows 云端打包” → Run workflow |
| `../../.github/workflows/qiyu-linux-package.yml` | Linux 云端打包入口：Actions → “旗驭小智 · Linux 云端打包” → Run workflow；并行构建 amd64 和 arm64 `.deb` 包 |
| `scripts/ci-build.sh` | 构建步骤：应用补丁、设置品牌、内置插件、预缓存运行时、运行桌面打包脚本、重命名安装包并生成 SHA256 文件 |
| `scripts/apply-qiyu-branding.sh` | 设置产品名和界面文案，替换 Windows/Linux 与 macOS 图标、Windows 托盘图标和欢迎页图片，并将欢迎页登录按钮改为钉钉登录 |
| `scripts/make-installer-assets.mjs` | 根据已提交的 Qiyu 应用图标，生成安装器横幅和卸载器侧栏图片 |
| `scripts/make-linux-icons.mjs` | 根据 `assets/icon-qiyu.png` 生成 Linux 开始菜单所需的标准尺寸图标 |
| `scripts/precache-primary-runtime.mjs` | 下载 Python 运行时并按 `lock.json` 校验 |
| `scripts/check-upstream-compatibility.sh` | 在临时副本中检查已提交的 DSH 源码能否应用所有 Qiyu 补丁和品牌改动 |
| `scripts/make-tray-ico.sh` | 在 macOS 上从 `assets/icon-qiyu.png` 重新生成 `assets/tray-qiyu.ico` |
| `patches/local-patches.patch` | 加入预装插件逻辑和钉钉欢迎页流程，跳过 Swift 动画组件，在无更新源时保持更新检查空闲，并在内部 Windows 安装包中省略 DSH 更新策略元数据 |
| `patches/z-linux-deb-metadata.patch` | 为 Qiyu Linux `.deb` 包指定 ASCII 包名、主页、维护者和生成的开始菜单图标集 |
| `patches/z-linux-arm64-unpacked-path.patch` | 在打包运行时冒烟检查中，定位 Linux ARM64 对应的解包应用目录 |
| `assets/` | 品牌图标（`icon-qiyu.icns`、`icon-qiyu.png`、`tray-qiyu.ico`）、欢迎页图片和 `dsh-xiaozhi.tgz` 插件包 |

## 在 GitHub 云端打包 Windows 版本

将 `.github/workflows/qiyu-package.yml` 和 `platform/qiyu/` 提交并推送到 GitHub。workflow 文件需要先进入仓库默认分支，之后才会显示在 Actions 页面。

在 GitHub 仓库中打开 **Actions**，选择 **旗驭小智 · Windows 云端打包**，然后点击 **Run workflow**。选择源码分支；`ref` 留空时使用该分支。填写 Qiyu 安装包版本号，例如 `0.1.4`，然后点击绿色的 **Run workflow** 按钮。

构建只在 GitHub 托管的 Windows runner 上运行。不要启动 **Package Desktop · Windows · x64**；这是 DSH 的打包 workflow，不会生成旗驭小智安装包。Qiyu workflow 不会调用它，也不会另行打包 DSH。

已关闭 DSH CI、发布和真实 API E2E workflow 对 push、pull request 和定时事件的自动响应。Windows 安装包请运行 Qiyu workflow。

运行结束后打开该次 run，从 **Artifacts** 下载 `qiyu-xiaozhi-work_windows-x64`。产物包含 `.exe` 安装包和 `SHA256-win-x64.txt`。由于安装包未签名，Windows 可能显示 SmartScreen 提示。

安装包文件名使用 Qiyu 版本号；应用“关于”面板显示源码版本。应用 ID 为 `cn.faw.qiyu.xiaozhi.work`。

这是供内部使用的未签名安装包，目前没有配置 Qiyu 更新源或强制更新策略。现有「检查更新」入口仍走 DSH 更新器，不能获取 Qiyu 新版本；接好内网 Qiyu 更新服务前，请通过 Qiyu 安装包分发新版本。构建会设置自己的应用 ID，并跳过 DSH Windows 策略文件，因此 GitHub 托管 runner 不需要被忽略的 `apps/desktop/.env.windows` 文件，也不需要内网服务地址。DSH 原版仍使用原有更新菜单和策略配置。

## 在 GitHub 云端打包 Linux 版本

将 `.github/workflows/qiyu-linux-package.yml` 和 `platform/qiyu/` 提交并推送到仓库默认分支。在 **Actions** 中选择 **旗驭小智 · Linux 云端打包**，点击 **Run workflow**，选择源码分支并填写 Qiyu 安装包版本号。一次运行会同时启动原生 amd64 和 arm64 两个任务，生成适用于麒麟桌面版的 `.deb` 安装包。分别下载 `qiyu-xiaozhi-work_linux-amd64` 和 `qiyu-xiaozhi-work_linux-arm64`；每个 artifact 都包含 `.deb` 安装包及 SHA256 文件。

Linux 任务使用对应架构的 Ubuntu 22.04 GitHub 托管 runner，并在 Ubuntu 20.04 容器中打包，将 glibc 构建基线保持在 2.31，与已反馈的麒麟 V10 SP1 设备一致。构建会根据 `assets/icon-qiyu.png` 生成 16–512 像素菜单图标，兼容较旧的麒麟图标主题。仍需在联想和华为设备上实际安装并启动，才能确认兼容。workflow 不会把安装包发布到 Nextcloud。

`update/latest.json` 记录 Qiyu 版本和各平台固定的安装包链接。Nextcloud 中的 `latest` 目录分享链接和安装包文件名保持固定，每次发布时覆盖这些安装包，并且只修改 JSON 里的 `version`。旧安装包归档到 `0.1.3` 这样的版本目录。`latest.json` 的确切公开地址尚未确认。当前客户端不会读取此清单；实现 Qiyu 更新检查前，需要确认 JSON 的直接分享链接并验证员工电脑能够访问。检查时要比较清单版本与构建时写入应用包的 Qiyu 版本，两者和 DSH 版本不同。

## 更换 logo

替换 `assets/icon-qiyu.png`（1024 × 1024，Windows 和 Linux 源图）和 `assets/icon-qiyu.icns`（macOS），然后重新生成 `assets/tray-qiyu.ico` 并提交三个图标文件。Linux 构建会把 PNG 缩放为 hicolor 菜单图标标准尺寸；Windows 安装器横幅和卸载器侧栏也使用同一套 Qiyu 标志和字标。workflow 会在 GitHub 上使用已提交的资源，不会在本机生成安装包。

## 更新预装的 dsh-xiaozhi 插件

每次准备打包 Qiyu 前，都要查询内网 registry 中最新的 `dsh-xiaozhi` 版本，并与仓库 tarball 比较。当前提交的 tarball 内含 `dsh-xiaozhi@0.3.0`。插件单独发布新版时不必立即重打 Qiyu 包；现有安装可以通过 DSH 在线更新插件。下一次计划中的 Qiyu 打包必须内置 registry 最新版本。应用启动时，较新的内置 tarball 会离线升级旧版插件；已安装版本相同或更新时会保留现状。替换 tarball 时，配置档记录的文件名必须保持不变：

```bash
npm pack dsh-xiaozhi@<version> --registry https://inside-verdaccio.yqcx.faw.cn
mv dsh-xiaozhi-<version>.tgz platform/qiyu/assets/dsh-xiaozhi.tgz
```

GitHub 托管 runner 无法访问内网 registry，因此要将插件 tarball 和 workflow 资源一起提交。构建脚本会读取 tarball 内的版本并生成 `preinstalled-plugins.json`。

## 更新 DeepSeek Harness 后重新打包

将导入的 DSH 源码更新合并并提交到本仓库后，运行 `bash platform/qiyu/scripts/check-upstream-compatibility.sh`。脚本会把已提交的 DSH 源码归档到临时目录，再覆盖当前 `platform/qiyu/` 文件，按文件名顺序应用所有 Qiyu 补丁、运行品牌脚本，并检查修改后的打包模块。脚本不会拉取或合并上游、修改当前工作区或生成安装包；`platform/qiyu/` 之外的 DSH 源码改动必须先提交，Qiyu overlay 改动可以暂不提交。

如果补丁不再适用，应先针对新版 DSH 源码更新 Qiyu overlay，再打包。`ci-build.sh` 也会在应用补丁前统一检查，因此补丁漂移会让云端构建立即停止。保留 DSH 标准策略校验；Qiyu 专用 Windows 例外及其原因记录在[内部 Windows 安装包说明](../../.agents/notes/implemented/process/2026-12-30-qiyu-windows-internal-package.zh.md)中。

每次准备分发 DSH 源码更新，都需要为每个已分发平台重新生成 Qiyu 安装包。运行现有 Windows 和 Linux workflows 以及现有 macOS 打包流程，上传产物后更新 `update/latest.json` 中的 Qiyu 版本。除非单独更新插件，否则 `dsh-xiaozhi.tgz` 可以继续使用当前版本。
