# Agent Note: Keep the Qiyu Windows package independent of DSH update policy

Status: implemented

[English](2026-12-30-qiyu-windows-internal-package.md) | 中文

## Problem

旗驭 Windows 安装包是供内部员工使用的未签名安装包，目前没有更新源。但 DSH 标准 Windows 打包仍会读取 `apps/desktop/.env.windows` 并要求强制更新策略域名。该文件被 Git 忽略，GitHub 托管 runner 也无法访问仅限内网的服务地址。使用虚构的公网域名会把无效策略写进安装包。

## Decision

Qiyu 构建会导出 `DSH_QIYU_INTERNAL_UNSIGNED=1`。仅在未签名 Windows 打包中，`package-target.ts` 使用本地 unsigned 默认配置并设置应用 ID `cn.faw.qiyu.xiaozhi.work`；环境校验跳过强制更新策略；`electron-builder-config.mjs` 不写入策略元数据。标记由 [`ci-build.sh`](../../../../platform/qiyu/scripts/ci-build.sh) 设置，相关实现保存在 [`local-patches.patch`](../../../../platform/qiyu/patches/local-patches.patch)。DSH 标准 Windows 安装包仍要求配置原有策略。

当前 Qiyu 安装包不声明更新服务。若以后接入内网更新源，应先明确员工设备的可达性和更新策略，再移除此例外。GitHub 托管 runner 无需为构建解析或连接仅员工内网可访问的域名。

已关闭 DSH CI、发布和真实 API E2E workflow 对 push、pull request 和定时事件的自动响应。Qiyu Windows 安装包仍通过 Actions 手动运行。

## Alternatives considered

**生成包含公网占位域名的 `.env.windows`。** 不采用，因为占位域名会成为安装包中的策略地址，且不代表员工可用的服务。

**要求 GitHub 构建提供真实内网域名。** 不采用，因为 Qiyu 当前没有更新器，而且 runner 无法确认员工网络是否能访问该服务。HTTPS 格式校验不能证明员工设备可以连接服务。

**修改 DSH 标准 Windows unsigned 行为。** 不采用，因为 DSH 安装包继续沿用现有策略要求；只有 Qiyu 构建设置跳过标记。

## Consequences

- Qiyu 云端构建不需要 `.env.windows`、更新策略密钥或内网连接。
- 安装包不包含强制更新策略元数据，也没有自动更新源。
- 同步到较新的 DSH 源码时，应一起检查 `package-target.ts`、`desktop-package-environment.mjs` 和 `electron-builder-config.mjs` 对应补丁。将标记行为重新应用到新源码，保留 DSH 标准路径，并在干净检出目录应用补丁后运行桌面打包相关测试。
- 补丁也包含 Qiyu 无策略包和 DSH 标准策略要求的测试断言。更新补丁时应让断言与补丁中的品牌名称保持一致。

## Verification

补丁态源码上的桌面打包环境和安装器针对性测试通过。对干净 DSH 源码运行 `git apply --check --whitespace=nowarn platform/qiyu/patches/local-patches.patch` 通过。
