import js from '@eslint/js'
import globals from 'globals'
import reactHooks from 'eslint-plugin-react-hooks'
import reactRefresh from 'eslint-plugin-react-refresh'
import tseslint from 'typescript-eslint'
import { defineConfig, globalIgnores } from 'eslint/config'

export default defineConfig([
  // Lint the canonical frontend (src/) + root config only. The parallel/non-canonical
  // app trees and generated output are excluded (see CONSOLIDATION_PLAN.md).
  globalIgnores([
    'dist',
    'coverage',
    'node_modules',
    'backend',
    'cybersoc-platform',
    'archive',
    'soc-platform',
    'soc-command-center',
  ]),
  {
    files: ['**/*.{ts,tsx}'],
    extends: [
      js.configs.recommended,
      tseslint.configs.recommended,
      reactHooks.configs['recommended-latest'],
      reactRefresh.configs.vite,
    ],
    languageOptions: {
      ecmaVersion: 2020,
      globals: globals.browser,
    },
  },
])
