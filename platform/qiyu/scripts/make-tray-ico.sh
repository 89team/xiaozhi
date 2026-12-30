#!/bin/bash
# =============================================================================
# 从 assets/icon-qiyu.png 生成 Windows 托盘图标 assets/tray-qiyu.ico。
# 尺寸与官方 resources/tray-windows.ico 一致（16/20/24/32/40/48/64，PNG 内嵌）。
# 仅在 macOS 本机运行（依赖 sips）；产物提交进仓库，CI 不执行本脚本。
#
# 用法：bash platform/qiyu/scripts/make-tray-ico.sh
# =============================================================================
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SRC="$HERE/../assets/icon-qiyu.png"
OUT="$HERE/../assets/tray-qiyu.ico"
SIZES=(16 20 24 32 40 48 64)

command -v sips >/dev/null || { echo "需要 macOS sips" >&2; exit 1; }
[ -f "$SRC" ] || { echo "缺少 $SRC" >&2; exit 1; }

STAGE="$(mktemp -d)"
for s in "${SIZES[@]}"; do
  sips -z "$s" "$s" "$SRC" --out "$STAGE/$s.png" >/dev/null
done

# ICO 容器：6 字节头 + 每项 16 字节目录 + PNG 数据
node - "$STAGE" "$OUT" "${SIZES[@]}" <<'EOF'
const { readFileSync, writeFileSync } = require('node:fs')
const [stage, out, ...sizes] = process.argv.slice(2)
const pngs = sizes.map((s) => readFileSync(`${stage}/${s}.png`))
const header = Buffer.alloc(6)
header.writeUInt16LE(1, 2)          // 类型：图标
header.writeUInt16LE(pngs.length, 4)
const dir = Buffer.alloc(16 * pngs.length)
let offset = 6 + dir.length
pngs.forEach((png, i) => {
  const o = i * 16
  dir[o] = Number(sizes[i]); dir[o + 1] = Number(sizes[i])
  dir.writeUInt16LE(1, o + 4); dir.writeUInt16LE(32, o + 6)
  dir.writeUInt32LE(png.length, o + 8); dir.writeUInt32LE(offset, o + 12)
  offset += png.length
})
writeFileSync(out, Buffer.concat([header, dir, ...pngs]))
EOF
echo "已生成 ${OUT}（$(stat -f%z "$OUT") 字节）"
