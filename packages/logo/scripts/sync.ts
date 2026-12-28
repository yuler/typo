import { copyFile, mkdir } from 'node:fs/promises'
import { dirname, resolve } from 'node:path'

const root = resolve(import.meta.dirname, '..', '..', '..')
const logo = resolve(root, 'packages/logo/dist')

const copies = [
  ['www/favicon.png', 'website/public/favicon.png'],
  ['www/favicon-light.png', 'website/public/favicon-light.png'],
  ['www/favicon-dark.png', 'website/public/favicon-dark.png'],
  ['www/favicon.png', 'core/public/icon.png'],
  ['desktop/icon.png', 'desktop/tauri/resources/logo.png'],
  ['desktop/icon.png', 'desktop/tauri/src/assets/logo.png'],
  ['desktop/icon-dark.png', 'desktop/tauri/src/assets/logo-dark.png'],
  ['logo.svg', 'desktop/tauri/src/assets/logo.svg'],
  ['logo-dark.svg', 'desktop/tauri/src/assets/logo-dark.svg'],
  ['desktop/icon.png', 'core/app/assets/images/logo.png'],
  ['desktop/tray.png', 'desktop/tauri/src-tauri/icons/trayTemplate.png'],
] as const

await Promise.all(copies.map(async ([from, to]) => {
  const target = resolve(root, to)
  await mkdir(dirname(target), { recursive: true })
  await copyFile(resolve(logo, from), target)
}))
