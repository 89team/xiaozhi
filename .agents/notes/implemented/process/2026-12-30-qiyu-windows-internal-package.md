# Agent Note: Keep the Qiyu Windows package independent of DSH update policy

Status: implemented

English | [中文](2026-12-30-qiyu-windows-internal-package.zh.md)

## Problem

The Qiyu Windows package is an unsigned internal installer with no update feed. The standard DSH Windows packager nevertheless reads `apps/desktop/.env.windows` and requires mandatory-update policy origins. That file is ignored, and the internal service origins are not available to GitHub-hosted runners. Fake public origins would be embedded into the package without representing a reachable employee service.

## Decision

The Qiyu build exports `DSH_QIYU_INTERNAL_UNSIGNED=1`. For unsigned Windows packaging only, `package-target.ts` selects local unsigned defaults and sets app ID `cn.faw.qiyu.xiaozhi.work`; environment validation skips the mandatory-update policy; and `electron-builder-config.mjs` omits policy metadata. The marker is set by [`ci-build.sh`](../../../../platform/qiyu/scripts/ci-build.sh), and the implementation is carried in [`local-patches.patch`](../../../../platform/qiyu/patches/local-patches.patch). Standard DSH Windows packages continue to require their configured policy.

The package does not declare an update service. If Qiyu later gains an intranet update feed, that change must define its employee-device reachability and update policy before removing this exception. GitHub-hosted runners do not need to resolve or contact an employee-only origin to build a package.

Automatic DSH CI, release, and real-API E2E runs are disabled for push, pull-request, and scheduled events. The Qiyu Windows package remains the intended manual Actions run.

## Alternatives considered

**Generate `.env.windows` with placeholder public origins.** Rejected because those origins would become package policy values and do not identify an employee service.

**Require a real intranet origin during the GitHub build.** Rejected because Qiyu currently has no updater, and the runner cannot establish employee-network reachability. Syntactic HTTPS validation would not prove the service is reachable by employees.

**Change the default DSH Windows unsigned behavior.** Rejected because DSH packages retain their existing policy requirements; only the Qiyu build sets the opt-out marker.

## Consequences

- The Qiyu cloud build does not need `.env.windows`, update-policy secrets, or an intranet connection.
- The package has no mandatory-update policy metadata or automatic update feed.
- When syncing the Qiyu patch with newer DSH sources, review the hunks for `package-target.ts`, `desktop-package-environment.mjs`, and `electron-builder-config.mjs` together. Reapply the marker behavior to the new source, preserve the standard DSH path, and run the focused desktop packaging tests after applying the patch to a clean checkout.
- The patch also carries tests that check both Qiyu's policy-free package and the standard DSH policy requirement. Keep those assertions aligned with the package branding in the patch.

## Verification

The focused desktop package environment and installer tests pass on the patched source. `git apply --check --whitespace=nowarn platform/qiyu/patches/local-patches.patch` passes against the clean DSH source.
