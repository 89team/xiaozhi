#!/bin/bash
# =============================================================================
# 旗驭小智 — GitHub Actions 构建入口（在本仓库检出目录上就地打包）
#
# 由 .github/workflows/qiyu-package.yml 在 GitHub 托管 runner 上调用。
#
# 流程：在本仓库检出目录上（不改动已提交内容，所有改动只留在构建工作区）
#       → 套用 platform/qiyu/patches/*.patch（预装插件 / 钉钉登录 / 跳过动画组件 / 无更新源不报错）
#       → 改名「旗驭小智」并替换图标与欢迎页
#       → 把 assets/dsh-xiaozhi.tgz 放进安装包资源（应用首启时离线安装）
#       → 预下载 Python 运行时（按 lock.json 校验 SHA-256）
#       → 安装依赖 → 官方打包脚本（unsigned）→ 重命名产物并生成 SHA256
#
# 环境变量：
#   TARGET        必填：mac-arm64 | mac-x64 | win-x64 | linux-x64 | linux-arm64
#   VERSION       必填：安装包版本号（如 0.1.4）
#   ROOT_OVERRIDE 可选：源码根目录，默认为 platform/qiyu 的上两级
# =============================================================================
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
QIYU="$(cd "$HERE/.." && pwd)"
ROOT="${ROOT_OVERRIDE:-$(cd "$QIYU/../.." && pwd)}"
TARGET="${TARGET:?请设置 TARGET}"
VERSION="${VERSION:?请设置 VERSION}"
VERSION="${VERSION#v}"
OUT_DIR="$QIYU/output"

info() { printf '\033[36m[CI]\033[0m %s\n' "$*"; }
fail() { printf '\033[31m[错误]\033[0m %s\n' "$*" >&2; exit 1; }

case "$TARGET" in
  mac-arm64)   SUFFIX=macos-arm64; PATTERN='*.dmg' ;;
  mac-x64)     SUFFIX=macos-x64;   PATTERN='*.dmg' ;;
  win-x64)     SUFFIX=win-x64;     PATTERN='*.exe' ;;
  linux-x64)   SUFFIX=amd64;       PATTERN='*.deb' ;;
  linux-arm64) SUFFIX=arm64;       PATTERN='*.deb' ;;
  *) fail "未知 TARGET：$TARGET" ;;
esac

[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.-]+)?(\+[0-9A-Za-z.-]+)?$ ]] \
  || fail "版本号格式无效：$VERSION（请使用如 0.1.4 的 SemVer 版本）"

[ -f "$ROOT/apps/desktop/scripts/package-target.ts" ] || fail "未找到桌面端源码：$ROOT"
command -v node >/dev/null || fail "未找到 node"
command -v pnpm >/dev/null || npm install -g pnpm@11
info "Node $(node -v)，pnpm $(pnpm -v | tail -1)，源码 $(cd "$ROOT" && git log -1 --format='%h %ad' --date=short)"

# ---------------------------------------------------------------------------
# 1. 套用补丁：先整体检查，再逐个套用；任一失败即停止，避免半套用状态
# ---------------------------------------------------------------------------
cd "$ROOT"
for p in "$QIYU"/patches/*.patch; do
  [ -f "$p" ] || continue
  git apply --check --whitespace=nowarn "$p" 2>/dev/null \
    || fail "$(basename "$p") 无法套用：源码已改动相关代码，或工作区不是干净检出（git status）"
done
for p in "$QIYU"/patches/*.patch; do
  [ -f "$p" ] || continue
  git apply --whitespace=nowarn "$p"
  info "已套用：$(basename "$p")"
done

# ---------------------------------------------------------------------------
# 2. 改名「旗驭小智」并替换图标与欢迎页
# ---------------------------------------------------------------------------
bash "$HERE/apply-qiyu-branding.sh" "$ROOT"

# ---------------------------------------------------------------------------
# 3. 预装插件：以固定文件名放进安装包资源。
#    应用首次启动时通过官方离线安装命令装入用户配置档；配置档记录的是这个路径，所以文件名不能带版本号。
# ---------------------------------------------------------------------------
TGZ="$QIYU/assets/dsh-xiaozhi.tgz"
[ -f "$TGZ" ] || fail "缺少预装插件：assets/dsh-xiaozhi.tgz"
PLUGIN_VERSION="$(tar -xzOf "$TGZ" package/package.json | grep '"version"' | sed -E 's/.*"version": *"([^"]+)".*/\1/')"
[ -n "$PLUGIN_VERSION" ] || fail "无法读取 dsh-xiaozhi.tgz 的版本号"
PREINSTALLED="$ROOT/apps/desktop/resources/preinstalled"
mkdir -p "$PREINSTALLED"
cp "$TGZ" "$PREINSTALLED/dsh-xiaozhi.tgz"
printf '[\n  { "name": "dsh-xiaozhi", "version": "%s", "file": "dsh-xiaozhi.tgz" }\n]\n' "$PLUGIN_VERSION" > "$PREINSTALLED/preinstalled-plugins.json"
info "预装插件：dsh-xiaozhi@${PLUGIN_VERSION}（$(wc -c < "$TGZ" | tr -d ' ') 字节）"

# ---------------------------------------------------------------------------
# 4. 构建环境与运行时预下载
# ---------------------------------------------------------------------------
# 该 Windows 品牌包不构建 Swift 动画组件；页面标题使用品牌名。
export DSH_CUA_ANIMATOR_SKIP=1
export DSH_CLIENT_TITLE=旗驭小智
export DSH_QIYU_INTERNAL_UNSIGNED=1

info "预下载 Python 运行时（${TARGET}，SHA-256 校验）..."
node "$HERE/precache-primary-runtime.mjs" \
  "$ROOT/scripts/primary-runtime/lock.json" \
  "$ROOT/apps/desktop/.desktop-build/downloads" \
  "$TARGET" | tail -2

info "按 pnpm-lock.yaml 安装锁定依赖..."
pnpm install --frozen-lockfile 2>&1 | tail -3

if [[ "$TARGET" == linux-* ]]; then
  info "生成 Linux 开始菜单多尺寸图标..."
  pnpm --filter @deepseek-ai/dsh-desktop exec node "$HERE/make-linux-icons.mjs" "$TARGET"
fi

info "生成 Qiyu 安装器与卸载器品牌图..."
if [[ "$TARGET" == win-* ]]; then
  pnpm --filter @deepseek-ai/dsh-desktop exec node "$HERE/make-installer-assets.mjs" "$ROOT/apps/desktop/.desktop-build/targets/$TARGET"
fi

# ---------------------------------------------------------------------------
# 5. 官方打包脚本（unsigned：ad-hoc 签名 / 无更新源）
# ---------------------------------------------------------------------------
info "开始打包 ${TARGET}（含编译、运行时准备、冒烟自检）..."
pnpm --filter @deepseek-ai/dsh-desktop exec tsx scripts/package-target.ts "$TARGET" --unsigned

# ---------------------------------------------------------------------------
# 6. 收集产物：按统一命名重命名并生成 SHA256
# ---------------------------------------------------------------------------
ART_DIR="$ROOT/apps/desktop/.desktop-build/targets/$TARGET/unsigned-artifacts"
mkdir -p "$OUT_DIR"
count=0
for f in "$ART_DIR"/$PATTERN; do
  [ -f "$f" ] || continue
  ext="${f##*.}"
  out="$OUT_DIR/qiyu-xiaozhi-work_${VERSION}_${SUFFIX}.${ext}"
  cp "$f" "$out"
  count=$((count + 1))
  if command -v sha256sum >/dev/null 2>&1; then
    ( cd "$OUT_DIR" && sha256sum "$(basename "$out")" >> "SHA256-${SUFFIX}.txt" )
  else
    ( cd "$OUT_DIR" && shasum -a 256 "$(basename "$out")" >> "SHA256-${SUFFIX}.txt" )
  fi
done
[ "$count" -gt 0 ] || { ls "$ART_DIR" 2>/dev/null || true; fail "未找到构建产物（${ART_DIR}/${PATTERN}）"; }

info "完成：$count 个文件 → $OUT_DIR/"
ls -la "$OUT_DIR"
