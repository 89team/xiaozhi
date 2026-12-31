# Qiyu Xiaozhi — build on GitHub Actions

English | [中文](README.zh.md)

All Qiyu Xiaozhi branding, DingTalk sign-in, and the preinstalled `dsh-xiaozhi` plugin are kept in this directory and one workflow. The workflow builds on a GitHub-hosted Windows runner. It applies the patches and branding scripts in the runner checkout, so the build does not modify committed source files.

| File | Purpose |
| --- | --- |
| `../../.github/workflows/qiyu-package.yml` | Windows cloud build entry point: Actions → “旗驭小智 · Windows 云端打包” → Run workflow |
| `scripts/ci-build.sh` | Build steps: apply patches, brand the app, bundle the plugin, precache the runtime, run the Desktop packager, and rename the installer with a SHA256 file |
| `scripts/apply-qiyu-branding.sh` | Set the product name and UI copy, replace Windows/Linux and macOS icons, replace the Windows tray icon and welcome artwork, and change the welcome sign-in label to DingTalk |
| `scripts/make-installer-assets.mjs` | Generate the Qiyu installer banners and uninstaller sidebar from the committed Qiyu app icon |
| `scripts/precache-primary-runtime.mjs` | Download the Python runtime and verify it against `lock.json` |
| `scripts/make-tray-ico.sh` | Regenerate `assets/tray-qiyu.ico` from `assets/icon-qiyu.png` on macOS |
| `patches/local-patches.patch` | Add the preinstalled-plugin logic and DingTalk welcome flow, skip the Swift animation component, keep update checks idle without an update source, and omit DSH update-policy metadata from the internal Windows package |
| `assets/` | Brand icons (`icon-qiyu.icns`, `icon-qiyu.png`, `tray-qiyu.ico`), welcome artwork, and the `dsh-xiaozhi.tgz` plugin package |

## Build the Windows package on GitHub

Commit and push `.github/workflows/qiyu-package.yml` and `platform/qiyu/` to GitHub. The workflow file must reach the repository's default branch before it appears in the Actions page.

In the GitHub repository, open **Actions**, select **旗驭小智 · Windows 云端打包**, then click **Run workflow**. Select the source branch; leave `ref` empty to use that branch. Enter a Qiyu installer version such as `0.1.4`, then click the green **Run workflow** button.

The build runs only on a GitHub-hosted Windows runner. Do not start **Package Desktop · Windows · x64**; that is the DSH packaging workflow and does not produce the Qiyu-branded installer. The Qiyu workflow does not call it and builds no separate DSH package.

Automatic DSH CI, release, and real-API E2E runs are disabled for push, pull-request, and scheduled events. Use the Qiyu workflow for the Windows package.

When the run finishes, open the run and download `qiyu-xiaozhi-work_windows-x64` from **Artifacts**. The artifact contains the `.exe` installer and `SHA256-win-x64.txt`. Windows may show a SmartScreen warning because the installer is unsigned.

The installer filename uses the Qiyu version. The app’s About panel shows the source version. Its app ID is `cn.faw.qiyu.xiaozhi.work`.

This internal unsigned package has no update feed or mandatory-update policy. The Qiyu build sets its app ID and skips the DSH Windows policy file, so GitHub-hosted runners do not need the ignored `apps/desktop/.env.windows` file or intranet-only service URLs. Standard DSH Windows packaging still uses its normal policy configuration.

## Replace the logo

Replace `assets/icon-qiyu.png` (1024 × 1024, Windows/Linux source) and `assets/icon-qiyu.icns` (macOS), then regenerate `assets/tray-qiyu.ico` and commit all three icon files. The workflow also builds the Windows installer banners and uninstaller sidebar from `icon-qiyu.png`, so those pages use the same Qiyu mark and wordmark. The workflow uses the committed assets on GitHub; it does not build the installer locally.

## Update the preinstalled dsh-xiaozhi plugin

Replace `assets/dsh-xiaozhi.tgz` with the desired package. On first app launch, the plugin is installed offline into the user profile. The profile records this file path, so keep the tarball filename unchanged:

```bash
npm pack dsh-xiaozhi@<version> --registry https://inside-verdaccio.yqcx.faw.cn
mv dsh-xiaozhi-<version>.tgz platform/qiyu/assets/dsh-xiaozhi.tgz
```

GitHub-hosted runners cannot access the internal registry, so commit the plugin tarball with the workflow assets. The build script reads its version and generates `preinstalled-plugins.json`.

## Update the source patch

Before building, `ci-build.sh` checks that each patch applies to the selected source. If a patch no longer applies, update its corresponding change against that source and regenerate the patch:

```bash
git diff -- <changed-files> > platform/qiyu/patches/local-patches.patch
git apply --check platform/qiyu/patches/*.patch
```

When syncing DSH source, review the Qiyu unsigned Windows handling in `package-target.ts`, `desktop-package-environment.mjs`, and `electron-builder-config.mjs` together. Keep the standard DSH policy checks intact; the Qiyu-only exception and its rationale are recorded in [the internal Windows package note](../../.agents/notes/implemented/process/2026-12-30-qiyu-windows-internal-package.md).

The current patch was prepared against the `master` source on 2026-12-29.
