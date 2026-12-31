import { mkdir, rm } from 'node:fs/promises'
import { createRequire } from 'node:module'
import { join, resolve } from 'node:path'

const root = resolve(import.meta.dirname, '../../..')
const target = process.argv[2]
if (target !== 'linux-x64' && target !== 'linux-arm64') {
  throw new Error('Qiyu Linux icons: target must be linux-x64 or linux-arm64')
}

const requireDesktop = createRequire(join(root, 'apps/desktop/package.json'))
const sharp = requireDesktop('sharp')
const source = join(root, 'platform/qiyu/assets/icon-qiyu.png')
const output = join(root, 'apps/desktop/.desktop-build/targets', target, 'qiyu-linux-icons')
const sizes = [16, 24, 32, 48, 64, 96, 128, 256, 512]

await rm(output, { recursive: true, force: true })
await mkdir(output, { recursive: true })
for (const size of sizes) {
  await sharp(source)
    .resize(size, size, { fit: 'contain', background: { r: 0, g: 0, b: 0, alpha: 0 } })
    .png()
    .toFile(join(output, `${size}x${size}.png`))
}
process.stdout.write(`Qiyu Linux icons: generated ${sizes.length} sizes in ${output}\n`)
