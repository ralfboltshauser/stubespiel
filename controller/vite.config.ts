import react from '@vitejs/plugin-react'
import { defineConfig } from 'vite'

export default defineConfig({
  plugins: [react()],
  // Older family phones: iOS 15.4+ and Chrome 100+.
  build: {
    target: ['safari15.4', 'chrome100'],
  },
})
