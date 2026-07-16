// Purpose: ambient Vite client types for import.meta.env.
// Module: apps.web
// Public: none

/// <reference types="vite/client" />

interface ImportMetaEnv {
  readonly VITE_PUBLIC_API_BASE_URL: string;
  readonly VITE_PUBLIC_AGRI_API_BASE_URL: string;
  readonly VITE_PUBLIC_PLIB_API_BASE_URL: string;
  readonly VITE_PUBLIC_FLOW_API_BASE_URL: string;
  readonly VITE_PUBLIC_DRONE_REPORT_URL?: string;
  readonly VITE_PUBLIC_DATA_MGR_URL?: string;
  readonly VITE_PUBLIC_PLANT_LAB_URL?: string;
}

interface ImportMeta {
  readonly env: ImportMetaEnv;
}
