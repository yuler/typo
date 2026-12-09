import process from 'node:process'
import { fileURLToPath } from 'node:url'
import Tailwindcss from '@tailwindcss/vite'
import Vue from '@vitejs/plugin-vue'
import { defineConfig } from 'vite'
import packageJson from './package.json'

const host = process.env.TAURI_DEV_HOST

// https://vitejs.dev/config/
export default defineConfig(async () => ({
  plugins: [Vue(), Tailwindcss()],

  define: {
    __APP_VERSION__: JSON.stringify(process.env.TYPO_VERSION?.replace(/^v/, '') || packageJson.version),
  },

  // Vite options tailored for Tauri development and only applied in `tauri dev` or `tauri build`
  //
  // 1. prevent vite from obscuring rust errors
  clearScreen: false,
  // 2. tauri expects a fixed port, fail if that port is not available
  server: {
    port: 1420,
    strictPort: true,
    // `localhost` resolves to ::1 first here, so Vite would listen on IPv6 only.
    // WebKit connects to 127.0.0.1 and fails with "Error receiving data: Connection reset by peer"
    // / "Could not connect to localhost".
    host: host || '127.0.0.1',
    hmr: host
      ? {
          protocol: 'ws',
          host,
          port: 1421,
        }
      : undefined,
  },

  resolve: {
    alias: {
      '@': fileURLToPath(new URL('./src', import.meta.url)),
    },
  },
}))
