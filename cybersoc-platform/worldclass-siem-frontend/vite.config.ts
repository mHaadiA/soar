import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'
import path from 'path'

export default defineConfig({
  plugins: [react()],
  resolve: {
    alias: {
      '@': path.resolve(__dirname, './src'),
    },
  },
  server: {
    host: '0.0.0.0',  // Bind to all network interfaces
    port: 3002,
    strictPort: false,  // Allow fallback if port is in use
    proxy: {
      '/api': {
        target: 'http://10.50.35.186:3101',
        changeOrigin: true,
      },
      '/wazuh-api': {
        target: 'http://10.50.35.186:55000',
        changeOrigin: true,
        rewrite: (path) => path.replace(/^\/wazuh-api/, ''),
      },
      '/thehive-api': {
        target: 'http://10.50.35.186:9000',
        changeOrigin: true,
      },
      '/ws': {
        target: 'ws://10.50.35.186:3101',
        ws: true,
      },
    },
  },
})
