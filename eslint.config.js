import antfu from '@antfu/eslint-config'

export default antfu({
  vue: {
    files: ['desktop/tauri/**/*.vue', 'packages/ui/**/*.vue'],
  },
  react: {
    files: ['web/**/*.{tsx,jsx}', 'tools/intro-video/**/*.tsx'],
  },
  formatters: {
    markdown: 'dprint',
  },
  ignores: [
    'docs/superpowers/**',
    '**/src-tauri/**',
    'cli/**',
    'core/**',
    'plugins/**',
    'prototypes/**',
    'web/dist/**',
    'packages/languages/src/generated/**',
    'packages/releases/data/**',
  ],
},
// Remotion co-locates frame constants with components (e.g. `export const X_FRAMES`
// alongside `export function X()`), which trips react-refresh/only-export-components.
// Disable it for the intro video; index keys are also fine for animated tokens.
{
  files: ['tools/intro-video/**/*.tsx'],
  rules: {
    'react-refresh/only-export-components': 'off',
    'react/no-array-index-key': 'off',
  },
})
