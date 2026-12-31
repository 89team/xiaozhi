# Qiyu Xiaozhi — build on GitHub Actions

English | [中文](README.zh.md)

All Qiyu Xiaozhi branding, DingTalk sign-in, and the preinstalled `dsh-xiaozhi` plugin are kept in this directory and the Qiyu workflows. Windows uses a GitHub-hosted Windows runner. Linux builds amd64 and arm64 `.deb` packages together on native GitHub-hosted runners. The workflows apply patches and branding scripts in the runner checkout, so builds do not modify committed source files.

| File | Purpose |
| --- | --- |
| `../../.github/workflows/qiyu-package.yml` | Windows cloud build entry point: Actions → “旗驭小智 · Windows 云端打包” → Run workflow |
| `../../.github/workflows/qiyu-linux-package.yml` | Linux cloud build entry point: Actions → “旗驭小智 · Linux 云端打包” → Run workflow; builds amd64 and arm64 `.deb` packages in parallel |
| `scripts/ci-build.sh` | Build steps: apply patches, brand the app, bundle the plugin, precache the runtime, run the Desktop packager, and rename the installer with a SHA256 file |
| `scripts/apply-qiyu-branding.sh` | Set the product name and UI copy, replace Windows/Linux and macOS icons, replace the Windows tray icon and welcome artwork, and change the welcome sign-in label to DingTalk |
| `scripts/make-installer-assets.mjs` | Generate the Qiyu installer banners and uninstaller sidebar from the committed Qiyu app icon |
| `scripts/make-linux-icons.mjs` | Generate standard-size Linux menu icons from `assets/icon-qiyu.png` |
| `scripts/precache-primary-runtime.mjs` | Download the Python runtime and verify it against `lock.json` |
| `scripts/check-upstream-compatibility.sh` | Check committed DSH source against every Qiyu patch and branding change in a temporary copy |
| `scripts/make-tray-ico.sh` | Regenerate `assets/tray-qiyu.ico` from `assets/icon-qiyu.png` on macOS |
| `patches/local-patches.patch` | Add the preinstalled-plugin logic and DingTalk welcome flow, skip the Swift animation component, keep update checks idle without an update source, and omit DSH update-policy metadata from the internal Windows package |
| `patches/z-linux-deb-metadata.patch` | Supply the Qiyu `.deb` package name, homepage, maintainer, and generated Linux menu icon set |
| `patches/z-linux-arm64-unpacked-path.patch` | Locate the architecture-specific Linux ARM64 unpacked app during the packaged runtime smoke check |
| `assets/` | Brand icons (`icon-qiyu.icns`, `icon-qiyu.png`, `tray-qiyu.ico`), welcome artwork, and the `dsh-xiaozhi.tgz` plugin package |

## Build the Windows package on GitHub

Commit and push `.github/workflows/qiyu-package.yml` and `platform/qiyu/` to GitHub. The workflow file must reach the repository's default branch before it appears in the Actions page.

In the GitHub repository, open **Actions**, select **旗驭小智 · Windows 云端打包**, then click **Run workflow**. Select the source branch; leave `ref` empty to use that branch. Enter a Qiyu installer version such as `0.1.4`, then click the green **Run workflow** button.

The build runs only on a GitHub-hosted Windows runner. Do not start **Package Desktop · Windows · x64**; that is the DSH packaging workflow and does not produce the Qiyu-branded installer. The Qiyu workflow does not call it and builds no separate DSH package.

Automatic DSH CI, release, and real-API E2E runs are disabled for push, pull-request, and scheduled events. Use the Qiyu workflow for the Windows package.

When the run finishes, open the run and download `qiyu-xiaozhi-work_windows-x64` from **Artifacts**. The artifact contains the `.exe` installer and `SHA256-win-x64.txt`. Windows may show a SmartScreen warning because the installer is unsigned.

The installer filename uses the Qiyu version. The app’s About panel shows the source version. Its app ID is `cn.faw.qiyu.xiaozhi.work`.

This internal unsigned package currently has no Qiyu update feed or mandatory-update policy. The existing **Check for Updates** entry still follows the DSH updater and does not deliver Qiyu releases; distribute new app versions through the Qiyu installer until an internal Qiyu update service is configured. The build sets its app ID and skips the DSH Windows policy file, so GitHub-hosted runners do not need the ignored `apps/desktop/.env.windows` file or intranet-only service URLs. Standard DSH packaging keeps its normal update menu and policy configuration.

## Build Linux packages on GitHub

Commit and push `.github/workflows/qiyu-linux-package.yml` and `platform/qiyu/` to the repository's default branch. In **Actions**, select **旗驭小智 · Linux 云端打包**, click **Run workflow**, choose the source branch, and enter the Qiyu package version. One run starts native amd64 and arm64 jobs together and produces `.deb` packages for Kylin Desktop. Download `qiyu-xiaozhi-work_linux-amd64` and `qiyu-xiaozhi-work_linux-arm64`; each artifact includes its `.deb` installer and SHA256 file.

The Linux jobs use native Ubuntu 22.04 GitHub-hosted runners and package inside Ubuntu 20.04 containers. This keeps the build glibc baseline at 2.31, matching the reported Kylin V10 SP1 devices. The build generates 16–512 pixel Linux menu icons from `assets/icon-qiyu.png` for older Kylin icon themes. Confirm installation and launch on both Lenovo and Huawei devices before treating the packages as validated for those machines. The workflow does not publish packages to Nextcloud.

`update/latest.json` stores the Qiyu version and fixed per-platform installer URLs. Keep the `latest` Nextcloud folder share and installer filenames fixed, overwrite those installer files for each release, and update only `version` in this JSON. Archive previous installers in version-named folders such as `0.1.3`. The exact public URL for `latest.json` has not been confirmed. The current app does not read this manifest; before implementing Qiyu update checks, confirm the direct share URL and verify employee access. Compare the manifest with the Qiyu version embedded by the build, which is separate from the DSH version.

## Replace the logo

Replace `assets/icon-qiyu.png` (1024 × 1024, Windows and Linux source) and `assets/icon-qiyu.icns` (macOS), then regenerate `assets/tray-qiyu.ico` and commit all three icon files. Linux builds resize the PNG into the standard hicolor menu sizes; Windows installer banners and the uninstaller sidebar use the same Qiyu mark and wordmark. The workflow uses committed assets on GitHub; it does not build installers locally.

## Update the preinstalled dsh-xiaozhi plugin

Before each planned Qiyu package build, check the internal registry for the latest `dsh-xiaozhi` version and compare it with the committed tarball. It currently contains `dsh-xiaozhi@0.3.0`. A plugin-only release does not require an immediate Qiyu rebuild; existing installations can update the plugin through DSH online updates. The next Qiyu build must bundle the registry's latest version. On app launch, a newer bundled tarball upgrades an older installed plugin offline, while an installed plugin at the same or a newer version is kept. The profile records the tarball path, so keep its filename unchanged when replacing it:

```bash
npm pack dsh-xiaozhi@<version> --registry https://inside-verdaccio.yqcx.faw.cn
mv dsh-xiaozhi-<version>.tgz platform/qiyu/assets/dsh-xiaozhi.tgz
```

GitHub-hosted runners cannot access the internal registry, so commit the plugin tarball with the workflow assets. The build script reads its version and generates `preinstalled-plugins.json`.

## Refresh after a DeepSeek Harness update

After the imported DSH source update is merged and committed in this repository, run `bash platform/qiyu/scripts/check-upstream-compatibility.sh`. It archives the committed DSH source into a temporary directory, overlays the current `platform/qiyu/` files, applies every Qiyu patch in filename order, runs the branding script, and checks the patched packaging modules. It does not fetch or merge upstream, modify the checkout, or create installers. DSH source changes outside `platform/qiyu/` must be committed first; Qiyu overlay changes can remain local during the check.

If a patch no longer applies, update the Qiyu overlay against the new DSH source before packaging. `ci-build.sh` also checks all patches before applying any of them, so a drifted patch stops the cloud build. Keep the standard DSH policy checks intact; the Qiyu-only Windows exception and its rationale are recorded in [the internal Windows package note](../../.agents/notes/implemented/process/2026-12-30-qiyu-windows-internal-package.md).

Every DSH source update that you intend to distribute requires fresh Qiyu packages for every distributed platform. Run the existing Windows and Linux workflows and the established macOS packaging flow, then upload the artifacts and update the Qiyu version in `update/latest.json`. The bundled `dsh-xiaozhi.tgz` can stay at its current version unless that plugin is updated separately.
