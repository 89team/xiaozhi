#!/usr/bin/env bash
# Check the committed DSH source against the Qiyu packaging overlay without changing it.
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
QIYU="$(cd "$HERE/.." && pwd)"
ROOT="$(cd "$QIYU/../.." && pwd)"

info() { printf '[Qiyu upstream check] %s\n' "$*"; }
fail() { printf '[Qiyu upstream check] ERROR: %s\n' "$*" >&2; exit 1; }

command -v git >/dev/null 2>&1 || fail 'git is required'
command -v tar >/dev/null 2>&1 || fail 'tar is required'
command -v node >/dev/null 2>&1 || fail 'node is required'

if ! git -C "$ROOT" diff --quiet HEAD -- . ':!platform/qiyu'; then
  fail 'commit the imported DSH source update before checking the Qiyu overlay'
fi
if [[ -n "$(git -C "$ROOT" ls-files --others --exclude-standard -- . ':!platform/qiyu')" ]]; then
  fail 'commit new imported DSH source files before checking the Qiyu overlay'
fi

SOURCE_COMMIT="$(git -C "$ROOT" rev-parse --verify 'HEAD^{commit}')"
TEMP_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/qiyu-upstream-check.XXXXXX")"
trap 'rm -rf "$TEMP_ROOT"' EXIT
TEMP_SOURCE="$TEMP_ROOT/source"
mkdir -p "$TEMP_SOURCE"

git -C "$ROOT" archive --format=tar "$SOURCE_COMMIT" | tar -xf - -C "$TEMP_SOURCE"
rm -rf "$TEMP_SOURCE/platform/qiyu"
mkdir -p "$TEMP_SOURCE/platform/qiyu"
while IFS= read -r -d '' path; do
  source_path="$ROOT/$path"
  [[ -f "$source_path" ]] || continue
  destination="$TEMP_SOURCE/$path"
  mkdir -p "$(dirname "$destination")"
  cp -p "$source_path" "$destination"
done < <(git -C "$ROOT" ls-files -z --cached --others --exclude-standard -- platform/qiyu)
PATCH_DIR="$TEMP_SOURCE/platform/qiyu/patches"
[[ -d "$PATCH_DIR" ]] || fail 'platform/qiyu/patches is missing from the committed source'

patch_count=0
for patch in "$PATCH_DIR"/*.patch; do
  [[ -f "$patch" ]] || continue
  git -C "$TEMP_SOURCE" apply --check --whitespace=nowarn "$patch" \
    || fail "$(basename "$patch") no longer applies to DSH source $SOURCE_COMMIT"
  git -C "$TEMP_SOURCE" apply --whitespace=nowarn "$patch"
  info "applied $(basename "$patch")"
  patch_count=$((patch_count + 1))
done
[[ "$patch_count" -gt 0 ]] || fail 'no Qiyu source patches were found'

bash "$TEMP_SOURCE/platform/qiyu/scripts/apply-qiyu-branding.sh" "$TEMP_SOURCE"
node --check "$TEMP_SOURCE/apps/desktop/scripts/electron-builder-config.mjs"
node --check "$TEMP_SOURCE/apps/desktop/scripts/desktop-build-paths.mjs"
node --check "$TEMP_SOURCE/platform/qiyu/scripts/make-linux-icons.mjs"
bash -n "$TEMP_SOURCE/platform/qiyu/scripts/ci-build.sh"

info "compatible with DSH source $SOURCE_COMMIT"
info 'no source files were changed; rebuild every distributed Qiyu target before publishing this DSH update'
