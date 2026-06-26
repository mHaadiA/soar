import { defineConfig } from 'vitest/config'
import react from '@vitejs/plugin-react'

// Frontend unit/component tests (Vitest + React Testing Library + jsdom).
export default defineConfig({
  plugins: [react()],
  test: {
    environment: 'jsdom',
    globals: true,
    setupFiles: ['./src/test/setup.ts'],
    include: ['src/**/*.{test,spec}.{ts,tsx}'],
    css: false,
    coverage: {
      provider: 'v8',
      reporter: ['text', 'text-summary', 'html'],
      reportsDirectory: './coverage',
      // Scope coverage to the modules under test (services, observability,
      // ErrorBoundary, and the tested feature modules). Expand this list as the
      // suite grows; thresholds gate CI.
      include: [
        'src/services/**/*.ts',
        'src/observability/**/*.ts',
        'src/components/ErrorBoundary.tsx',
        'src/components/Modules/Incidents.tsx',
        'src/components/Modules/Integrations.tsx',
        'src/components/Modules/ZeroTrust.tsx',
      ],
      // Initial floors set just below current coverage (lines ~48%). Ratchet these
      // up as the suite grows — CI fails if coverage drops below them.
      thresholds: {
        lines: 45,
        statements: 40,
        functions: 33,
        branches: 25,
      },
    },
  },
})
