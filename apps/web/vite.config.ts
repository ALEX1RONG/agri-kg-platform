// Purpose: Vite bundler config for the n17 web app.
// Module: apps.web
// Public: default Vite UserConfig

import { defineConfig, loadEnv } from "vite";
import react from "@vitejs/plugin-react";

export default defineConfig(({ mode }) => {
  const env = loadEnv(mode, process.cwd(), "");
  const port = Number(env.WEB_PORT || process.env.WEB_PORT || "5173");
  // In Compose, proxy to agri-api service DNS; browser stays same-origin
  const agriProxyTarget =
    env.VITE_AGRI_PROXY_TARGET ||
    process.env.VITE_AGRI_PROXY_TARGET ||
    "http://agri-api:8080";
  const plibProxyTarget =
    env.VITE_PLIB_PROXY_TARGET ||
    process.env.VITE_PLIB_PROXY_TARGET ||
    "http://plib-api:8090";
  const flowProxyTarget =
    env.VITE_FLOW_PROXY_TARGET ||
    process.env.VITE_FLOW_PROXY_TARGET ||
    "http://flow-api:8091";

  return {
    plugins: [react()],
    server: {
      host: true,
      port,
      watch: {
        usePolling: true,
      },
      proxy: {
        "/agri-api": {
          target: agriProxyTarget,
          changeOrigin: true,
          rewrite: (path) => path.replace(/^\/agri-api/, ""),
        },
        "/plib-api": {
          target: plibProxyTarget,
          changeOrigin: true,
          rewrite: (path) => path.replace(/^\/plib-api/, ""),
        },
        "/flow-api": {
          target: flowProxyTarget,
          changeOrigin: true,
          rewrite: (path) => path.replace(/^\/flow-api/, ""),
        },
      },
    },
  };
});
