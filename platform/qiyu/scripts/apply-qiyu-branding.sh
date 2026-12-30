#!/bin/bash
# =============================================================================
# 旗驭小智 — 把 DeepSeek Harness 桌面端源码改名为「旗驭小智」并替换图标（CI 跨平台版）
#
# 由 ci-build.sh 在 GitHub Actions 上调用，支持 macOS / Linux / Windows(Git Bash)。
# 所有改动只落在构建时的工作区，不提交回仓库；可重复运行（幂等）。
#
# 用法：bash apply-qiyu-branding.sh <源码仓库根目录>
# =============================================================================
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="${1:?用法：apply-qiyu-branding.sh <仓库根目录>}"
DESKTOP="$ROOT/apps/desktop"
ASSETS="$HERE/../assets"
NAME="旗驭小智"
APP_ID="cn.faw.qiyu.xiaozhi.work"

IS_MACOS=false
[ "$(uname -s)" = "Darwin" ] && IS_MACOS=true

info() { printf '\033[36m[改名]\033[0m %s\n' "$*"; }
fail() { printf '\033[31m[错误]\033[0m %s\n' "$*" >&2; exit 1; }

# 跨平台原地替换：sed_edit <sed脚本> <文件>
sed_edit() {
  if $IS_MACOS; then sed -i '' "$1" "$2"; else sed -i "$1" "$2"; fi
}

[ -f "$DESKTOP/scripts/electron-builder-config.mjs" ] || fail "未找到桌面端目录：$DESKTOP"
for a in icon-qiyu.icns icon-qiyu.png tray-qiyu.ico welcome-brand.svg; do
  [ -f "$ASSETS/$a" ] || fail "缺少资源：assets/$a"
done

# 应用名称：打包配置、构建后自检用的应用路径、界面文案（菜单/欢迎窗/关于）
NAME_FILES=(
  scripts/electron-builder-config.mjs
  scripts/desktop-build-paths.mjs
  scripts/package-target.ts
  scripts/package-macos.ts
  scripts/verify-retained-desktop.ts
  src/locale.ts
  src/main.ts
  src/linux-command.ts
)
total=0
for rel in "${NAME_FILES[@]}"; do
  f="$DESKTOP/$rel"
  [ -f "$f" ] || fail "缺少文件：$f"
  # grep 在没有匹配时返回 1，属于正常情况，不能触发 set -e
  n=$( { grep -o 'DeepSeek Harness' "$f" || true; } | wc -l | tr -d ' ')
  if [ "$n" -gt 0 ]; then
    sed_edit "s/DeepSeek Harness/$NAME/g" "$f"
    info "${rel}：替换 ${n} 处"
    total=$((total + n))
  fi
done
[ "$total" -eq 0 ] && info "应用名称此前已全部替换"

# 应用标识：未签名本地构建使用的固定标识
ENV_FILE="$DESKTOP/scripts/desktop-package-environment.mjs"
if grep -q "DSH_DESKTOP_APP_ID: 'com.deepseek.harness'" "$ENV_FILE"; then
  sed_edit "s/DSH_DESKTOP_APP_ID: 'com.deepseek.harness'/DSH_DESKTOP_APP_ID: '$APP_ID'/" "$ENV_FILE"
  info "应用标识：$APP_ID"
fi

# 图标：macOS 使用 .icns（配置 mac.icon 引用 icon-qiyu.icns）；
# Windows 与 Linux 的安装包/窗口/关于面板图标源是 resources/icon-windows.png；
# Windows 托盘位图是 resources/tray-windows.ico。三者全部替换为品牌图。
cp "$ASSETS/icon-qiyu.icns" "$DESKTOP/resources/icon-qiyu.icns"
cp "$ASSETS/icon-qiyu.png" "$DESKTOP/resources/icon-windows.png"
cp "$ASSETS/tray-qiyu.ico" "$DESKTOP/resources/tray-windows.ico"
CFG="$DESKTOP/scripts/electron-builder-config.mjs"
sed_edit "s#resources/icon-macos\.png#resources/icon-qiyu.icns#" "$CFG"
grep -q 'resources/icon-qiyu.icns' "$CFG" || fail "图标引用未生效，请检查 electron-builder-config.mjs 的 mac.icon"
info "图标：icon-qiyu.icns（mac）+ icon-windows.png（win/linux）+ tray-windows.ico（win 托盘）"

# 欢迎页顶部品牌图：图标 + 旗驭小智 + WORK
cp "$ASSETS/welcome-brand.svg" "$DESKTOP/renderer/assets/welcome-brand.svg"
info "欢迎页品牌图：renderer/assets/welcome-brand.svg"

# 欢迎页登录按钮文案：明确是钉钉扫码
LOCALE_TS="$DESKTOP/src/locale.ts"
sed_edit "s/welcomeSignIn: '登录',/welcomeSignIn: '钉钉扫码登录',/; s/welcomeSignIn: 'Sign in',/welcomeSignIn: 'Sign in with DingTalk',/" "$LOCALE_TS"
grep -q "welcomeSignIn: '钉钉扫码登录'" "$LOCALE_TS" || fail "欢迎页登录按钮文案未生效，请检查 src/locale.ts 的 welcomeSignIn"
info "欢迎页登录按钮：钉钉扫码登录"

# 欢迎入口页隐藏「添加 API Key」：业务人员只需钉钉扫码；API Key 仍可在设置中配置
WELCOME_PAGE="$DESKTOP/src/client/WelcomePage.tsx"
if grep -q 'id="api-key" className="secondary" type="button" onClick' "$WELCOME_PAGE"; then
  sed_edit 's/<button ref={keyButton} id="api-key" className="secondary" type="button" onClick/<button ref={keyButton} id="api-key" className="secondary" type="button" hidden onClick/' "$WELCOME_PAGE"
  info "欢迎入口页：已隐藏「添加 API Key」按钮"
fi

# -----------------------------------------------------------------------------
# 应用内界面文案：引导页、账号、模型设置、插件、授权提示等多语言文案中的产品名
# 只处理界面文案文件（locales 类），不碰数据目录名、请求头、软件包描述等内部标识
# -----------------------------------------------------------------------------
ui_total=0
ui_count=0
while IFS= read -r f; do
  n=$( { grep -o 'DeepSeek Harness' "$f" || true; } | wc -l | tr -d ' ')
  [ "$n" -gt 0 ] || continue
  sed_edit "s/DeepSeek Harness/$NAME/g" "$f"
  ui_total=$((ui_total + n)); ui_count=$((ui_count + 1))
done < <(grep -rl 'DeepSeek Harness' "$ROOT/packages" "$ROOT/apps" --include='*.ts' --include='*.json' 2>/dev/null \
  | grep -v node_modules | grep -v -E '\.spec\.|/tests?/' \
  | grep -E '/locales/|/locales[a-zA-Z/-]*\.ts$|system-input-locales\.ts$')
info "界面文案：${ui_count} 个文件，替换 ${ui_total} 处"

# 不在 locales 文件里的零散用户可见文案：电脑操作首次使用提示、插件描述、智能体提示词
extra_count=0
while IFS= read -r f; do
  sed_edit "s/DeepSeek Harness/$NAME/g" "$f"
  extra_count=$((extra_count + 1))
done < <(grep -rl 'DeepSeek Harness' "$ROOT/packages" --include='first-use.ts' --include='*.json' --include='cordis.patch.yml' 2>/dev/null \
  | grep -v node_modules | grep -v -E '\.spec\.|/tests?/|package\.json$|tsconfig|/lib/|/dist/')
[ "$extra_count" -gt 0 ] && info "零散文案：替换 ${extra_count} 个文件"

# 侧边栏名称：未启用官方品牌组件时显示的「DSH 本地构建」
brand_total=0
for f in "$ROOT"/packages/client/locale/src/locales/*.ts; do
  [ -f "$f" ] || continue
  n=$( { grep -c "brand\.localBuild': 'DSH " "$f" || true; } | tr -d ' ')
  [ "$n" -gt 0 ] || continue
  sed_edit "s/\('brand\.localBuild': \)'DSH [^']*'/\1'$NAME'/" "$f"
  brand_total=$((brand_total + n))
done
info "侧边栏名称：替换 ${brand_total} 处"

# 网页外壳标题（浏览器标签 / 添加到主屏幕时的名称）
WEB_HTML="$ROOT/apps/web/index.html"
if [ -f "$WEB_HTML" ] && grep -q 'DSH' "$WEB_HTML"; then
  sed_edit "s/<title>DSH Local Build<\/title>/<title>$NAME<\/title>/" "$WEB_HTML"
  sed_edit "s/apple-mobile-web-app-title\" content=\"DSH\"/apple-mobile-web-app-title\" content=\"$NAME\"/" "$WEB_HTML"
fi
grep -q "<title>$NAME</title>" "$WEB_HTML" 2>/dev/null && info "网页标题：$NAME" || info "网页标题：未找到可替换的标题，请检查 apps/web/index.html"

# AI 自我介绍：系统提示词中的产品名
PROMPT="$ROOT/packages/core/system-prompt/src/index.ts"
if grep -q 'powered by DeepSeek Harness\.' "$PROMPT"; then
  sed_edit "s/powered by DeepSeek Harness\./powered by $NAME./" "$PROMPT"
  info "AI 自我介绍：已改为 $NAME"
fi

info "改名与图标替换完成"
