#!/usr/bin/env node
// 预缓存 Desktop 主运行时（Python 及其依赖包），供 prepare:primary-runtime 直接复用。
// 官方下载地址在本机极慢，这里改走镜像；每个文件都按 lock.json 中锁定的 SHA-256 校验，不一致则不写入缓存。
//
// 用法：node precache-primary-runtime.mjs <lock.json 路径> <缓存目录> [目标，默认 mac-arm64]
import { createHash } from 'node:crypto'
import { spawnSync } from 'node:child_process'
import { existsSync, mkdirSync, readFileSync, renameSync, writeFileSync } from 'node:fs'
import { join } from 'node:path'

const [lockPath, cacheDir, targetName = 'mac-arm64'] = process.argv.slice(2)
if (!lockPath || !cacheDir) {
  console.error('用法：node precache-primary-runtime.mjs <lock.json> <缓存目录> [目标]')
  process.exit(2)
}
const lock = JSON.parse(readFileSync(lockPath, 'utf8'))
const target = lock.targets[targetName]
if (!target) throw new Error(`lock.json 中没有目标 ${targetName}`)

const GITHUB_MIRROR = process.env.DSH_GITHUB_MIRROR ?? 'https://gh-proxy.com/'
const PYPI_MIRROR = process.env.DSH_PYPI_MIRROR ?? 'https://pypi.tuna.tsinghua.edu.cn/'
const curlHelp = spawnSync('curl', ['--help', 'all'], { encoding: 'utf8' })
const retryAllErrors = `${curlHelp.stdout ?? ''}${curlHelp.stderr ?? ''}`.includes('--retry-all-errors')

function mirrorUrl(url) {
  if (url.startsWith('https://github.com/')) return GITHUB_MIRROR + url
  if (url.startsWith('https://files.pythonhosted.org/')) return url.replace('https://files.pythonhosted.org/', PYPI_MIRROR)
  return url
}

/** 下载到临时文件，校验通过后以 SHA-256 命名放入缓存；已存在且校验正确的缓存直接跳过。 */
function fetchAsset(url, sha256) {
  const destination = join(cacheDir, sha256)
  if (existsSync(destination)) {
    const digest = createHash('sha256').update(readFileSync(destination)).digest('hex')
    if (digest === sha256) return '已缓存'
  }
  const partial = join(cacheDir, `.precache-${sha256}.partial`)
  const result = spawnSync('curl', [
    '-L', '-s', '-S', '--retry', '5', ...(retryAllErrors ? ['--retry-all-errors'] : []),
    '--max-time', '600', '-o', partial, mirrorUrl(url),
  ], { encoding: 'utf8' })
  if (result.status !== 0) throw new Error(`下载失败：${url}\n${result.stderr}`)
  const digest = createHash('sha256').update(readFileSync(partial)).digest('hex')
  if (digest !== sha256) throw new Error(`校验不一致，不放入缓存：${url}（期望 ${sha256}，实际 ${digest}）`)
  renameSync(partial, destination)
  return '已下载'
}

mkdirSync(cacheDir, { recursive: true })
const pythonName = `cpython-${lock.pythonVersion}+${lock.pythonRelease}-${target.pythonTarget}-install_only_stripped.tar.gz`
const assets = [
  [`https://github.com/astral-sh/python-build-standalone/releases/download/${lock.pythonRelease}/${encodeURIComponent(pythonName)}`, target.pythonSha256],
  ...target.wheels.map(wheel => [wheel.url, wheel.sha256]),
  ...lock.wheels.map(wheel => [wheel.url, wheel.sha256]),
]
for (const [url, sha256] of assets) {
  const name = decodeURIComponent(url.slice(url.lastIndexOf('/') + 1))
  console.log(`${fetchAsset(url, sha256)}  ${name}`)
}
writeFileSync(join(cacheDir, '.precache-done'), new Date().toISOString())
console.log(`完成：${assets.length} 个文件，缓存目录 ${cacheDir}`)
