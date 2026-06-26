/// <reference types="vite/client" />

interface ImportMetaEnv {
  readonly VITE_WAZUH_API_URL: string
  readonly VITE_WAZUH_USER: string
  readonly VITE_WAZUH_PASSWORD: string
  readonly VITE_THEHIVE_API_URL: string
  readonly VITE_THEHIVE_API_KEY: string
  readonly VITE_SIEMSOAR_API_URL: string
  readonly VITE_WS_URL: string
}

interface ImportMeta {
  readonly env: ImportMetaEnv
}
