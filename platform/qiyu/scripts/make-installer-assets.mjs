/** Generate the raster assets used by the Qiyu Windows installer and uninstaller. */
import { createRequire } from 'node:module'
import { readFileSync, mkdirSync } from 'node:fs'
import { resolve, join } from 'node:path'

if (process.argv[2] === undefined) throw new Error('installer branding: pass the disposable Desktop target directory')
const desktopTarget = resolve(process.argv[2])
const qiyuAssets = resolve(import.meta.dirname, '../assets')
const require = createRequire(new URL('../../../apps/desktop/package.json', import.meta.url))
const sharp = require('sharp')
const icon = readFileSync(join(qiyuAssets, 'icon-qiyu.png')).toString('base64')
const output = join(desktopTarget, 'qiyu-installer-assets')
mkdirSync(output, { recursive: true })

function banner(background, foreground, badgeBackground, badgeForeground) {
  return Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="600" height="196" viewBox="0 0 600 196">
<rect width="600" height="196" fill="${background}"/>
<image href="data:image/png;base64,${icon}" x="28" y="22" width="152" height="152" preserveAspectRatio="xMidYMid meet"/>
<text x="202" y="120" fill="${foreground}" font-family="Microsoft YaHei, Noto Sans CJK SC, Arial, sans-serif" font-size="46" font-weight="600" letter-spacing="1">旗驭小智</text>
<rect x="427" y="76" width="112" height="44" rx="7" fill="${badgeBackground}"/>
<text x="483" y="106" text-anchor="middle" fill="${badgeForeground}" font-family="Arial, sans-serif" font-size="19" font-weight="700" letter-spacing="1.4">WORK</text>
</svg>`)
}

async function writeBanner(name, background, foreground, badgeBackground, badgeForeground, scale) {
  await sharp(banner(background, foreground, badgeBackground, badgeForeground))
    .resize(600 * scale, 196 * scale)
    .png()
    .toFile(join(output, `${name}.png`))
}

await Promise.all([
  writeBanner('brand', '#ffffff', '#15171b', '#15171b', '#ffffff', 1),
  writeBanner('brand-2x', '#ffffff', '#15171b', '#15171b', '#ffffff', 2),
  writeBanner('brand-dark', '#151517', '#f9fafb', '#f9fafb', '#151517', 1),
  writeBanner('brand-dark-2x', '#151517', '#f9fafb', '#f9fafb', '#151517', 2),
  sharp(Buffer.from(`<svg xmlns="http://www.w3.org/2000/svg" width="164" height="314" viewBox="0 0 164 314">
<rect width="164" height="314" fill="#f1f2f6"/>
<image href="data:image/png;base64,${icon}" x="22" y="97" width="120" height="120" preserveAspectRatio="xMidYMid meet"/>
</svg>`)).png().toFile(join(output, 'uninstaller-sidebar.png')),
])

for (const [name, width, height] of [
  ['brand', 600, 196], ['brand-2x', 1200, 392], ['brand-dark', 600, 196],
  ['brand-dark-2x', 1200, 392], ['uninstaller-sidebar', 164, 314],
]) {
  const metadata = await sharp(join(output, `${name}.png`)).metadata()
  if (metadata.width !== width || metadata.height !== height) {
    throw new Error(`installer branding: ${name} is ${String(metadata.width)}x${String(metadata.height)}, expected ${String(width)}x${String(height)}`)
  }
}
console.log(`installer branding: generated five Qiyu assets in ${output}`)
