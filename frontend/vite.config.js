import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'

export default defineConfig({
  plugins: [react()],
  server: {
    port: 5170,
    proxy: {
      // Data Extraction backend (port 8123)
      '/api/extraction': {
        target: 'http://localhost:8123',
        changeOrigin: true,
        rewrite: (path) => path.replace(/^\/api\/extraction/, '/api'),
        configure: (proxy) => {
          proxy.on('proxyReq', (proxyReq) => {
            proxyReq.setHeader('Accept', 'text/event-stream');
          });
        },
      },
      // Toxicity Prediction backend (port 8125)
      '/api/tox': {
        target: 'http://localhost:8125',
        changeOrigin: true,
        rewrite: (path) => path.replace(/^\/api\/tox/, '/api'),
      },
      // Knowledge Graph backend (port 4001)
      '/api/kg': {
        target: 'http://localhost:4001',
        changeOrigin: true,
        rewrite: (path) => path.replace(/^\/api\/kg/, '/api'),
      },
    },
  },
})
