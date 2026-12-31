# 旗驭小智——在 GitHub Actions 云端打包

[English](README.md) | 中文

旗驭小智的品牌、钉钉登录和预装的 `dsh-xiaozhi` 插件都放在本目录和一个 workflow 中。workflow 在 GitHub 托管的 Windows runner 上构建，并在 runner 的检出目录中应用补丁和品牌脚本，不会修改已提交的源码文件。

| 文件 | 用途 |
| --- | --- |
| `../../.github/workflows/qiyu-package.yml` | Windows 云端打包入口：Actions → “旗驭小智 · Windows 云端打包” → Run workflow |
| `scripts/ci-build.sh` | 构建步骤：应用补丁、设置品牌、内置插件、预缓存运行时、运行桌面打包脚本、重命名安装包并生成 SHA256 文件 |
| `scripts/apply-qiyu-branding.sh` | 设置产品名和界面文案，替换 Windows/Linux 与 macOS 图标、Windows 托盘图标和欢迎页图片，并将欢迎页登录按钮改为钉钉登录 |
| `scripts/make-installer-assets.mjs` | 根据已提交的 Qiyu 应用图标，生成安装器横幅和卸载器侧栏图片 |
| `scripts/precache-primary-runtime.mjs` | 下载 Python 运行时并按 `lock.json` 校验 |
| `scripts/make-tray-ico.sh` | 在 macOS 上从 `assets/icon-qiyu.png` 重新生成 `assets/tray-qiyu.ico` |
| `patches/local-patches.patch` | 加入预装插件逻辑和钉钉欢迎页流程，跳过 Swift 动画组件，在无更新源时保持更新检查空闲，并在内部 Windows 安装包中省略 DSH 更新策略元数据 |
| `assets/` | 品牌图标（`icon-qiyu.icns`、`icon-qiyu.png`、`tray-qiyu.ico`）、欢迎页图片和 `dsh-xiaozhi.tgz` 插件包 |

## 在 GitHub 云端打包 Windows 版本

将 `.github/workflows/qiyu-package.yml` 和 `platform/qiyu/` 提交并推送到 GitHub。workflow 文件需要先进入仓库默认分支，之后才会显示在 Actions 页面。

在 GitHub 仓库中打开 **Actions**，选择 **旗驭小智 · Windows 云端打包**，然后点击 **Run workflow**。选择源码分支；`ref` 留空时使用该分支。填写 Qiyu 安装包版本号，例如 `0.1.4`，然后点击绿色的 **Run workflow** 按钮。

构建只在 GitHub 托管的 Windows runner 上运行。不要启动 **Package Desktop · Windows · x64**；这是 DSH 的打包 workflow，不会生成旗驭小智安装包。Qiyu workflow 不会调用它，也不会另行打包 DSH。

已关闭 DSH CI、发布和真实 API E2E workflow 对 push、pull request 和定时事件的自动响应。Windows 安装包请运行 Qiyu workflow。

运行结束后打开该次 run，从 **Artifacts** 下载 `qiyu-xiaozhi-work_windows-x64`。产物包含 `.exe` 安装包和 `SHA256-win-x64.txt`。由于安装包未签名，Windows 可能显示 SmartScreen 提示。

安装包文件名使用 Qiyu 版本号；应用“关于”面板显示源码版本。应用 ID 为 `cn.faw.qiyu.xiaozhi.work`。

这是供内部使用的未签名安装包，不配置更新源或强制更新策略。Qiyu 构建会设置自己的应用 ID，并跳过 DSH Windows 策略文件，因此 GitHub 托管 runner 不需要被忽略的 `apps/desktop/.env.windows` 文件，也不需要内网服务地址。DSH 自身的 Windows 打包仍使用原有策略配置。

## 更换 logo

替换 `assets/icon-qiyu.png`（1024 × 1024，Windows/Linux 源图）和 `assets/icon-qiyu.icns`（macOS），然后重新生成 `assets/tray-qiyu.ico` 并提交三个图标文件。workflow 还会根据 `icon-qiyu.png` 生成 Windows 安装器横幅和卸载器侧栏图片，因此这两个页面也会使用同一套 Qiyu 标志和字标。workflow 会在 GitHub 上使用已提交的资源，不会在本机打包。

## 更新预装的 dsh-xiaozhi 插件

用所需版本的插件包替换 `assets/dsh-xiaozhi.tgz`。应用首次启动时会离线安装插件到用户配置档。配置档记录此文件路径，因此 tarball 文件名必须保持不变：

```bash
npm pack dsh-xiaozhi@<version> --registry https://inside-verdaccio.yqcx.faw.cn
mv dsh-xiaozhi-<version>.tgz platform/qiyu/assets/dsh-xiaozhi.tgz
```

GitHub 托管 runner 无法访问内网 registry，因此要将插件 tarball 和 workflow 资源一起提交。构建脚本会读取 tarball 内的版本并生成 `preinstalled-plugins.json`。

## 更新源码补丁

构建前，`ci-build.sh` 会检查每个补丁能否应用到所选源码。如果补丁不再适用，请针对该源码更新对应改动并重新生成补丁：

```bash
git diff -- <changed-files> > platform/qiyu/patches/local-patches.patch
git apply --check platform/qiyu/patches/*.patch
```

同步 DSH 源码时，应一起检查 `package-target.ts`、`desktop-package-environment.mjs` 和 `electron-builder-config.mjs` 中 Qiyu unsigned Windows 打包相关改动。保留 DSH 标准策略校验；Qiyu 专用例外及其原因记录在[内部 Windows 安装包说明](../../.agents/notes/implemented/process/2026-12-30-qiyu-windows-internal-package.zh.md)中。

当前补丁基于 2026-12-29 的 `master` 源码生成。
