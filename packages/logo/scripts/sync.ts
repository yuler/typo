import { copyFile, mkdir } from 'node:fs/promises'
import { dirname, resolve } from 'node:path'

const root = resolve(import.meta.dirname, '..', '..', '..')
const logo = resolve(root, 'packages/logo/dist')

const copies = [
  ['www/favicon.png', 'web/public/favicon.png'],
  ['www/favicon-light.png', 'web/public/favicon-light.png'],
  ['www/favicon-dark.png', 'web/public/favicon-dark.png'],
  ['www/favicon.png', 'core/public/icon.png'],
  ['desktop/icon.png', 'desktop/resources/logo.png'],
  ['desktop/icon.png', 'desktop/src/assets/logo.png'],
  ['desktop/icon-dark.png', 'desktop/src/assets/logo-dark.png'],
  ['logo.svg', 'desktop/src/assets/logo.svg'],
  ['logo-dark.svg', 'desktop/src/assets/logo-dark.svg'],
  ['desktop/icon.png', 'core/app/assets/images/logo.png'],
  ['desktop/tray.png', 'desktop/src-tauri/icons/trayTemplate.png'],
] as const

await Promise.all(copies.map(async ([from, to]) => {
  const target = resolve(root, to)
  await mkdir(dirname(target), { recursive: true })
  await copyFile(resolve(logo, from), target)
}))
