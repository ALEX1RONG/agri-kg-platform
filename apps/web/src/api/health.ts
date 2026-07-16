// Purpose: typed health check against the API base URL from env.
// Module: apps.web.api
// Public: fetchHealth()

export type HealthResponse = {
  status: string;
};

function apiBaseUrl(): string {
  const base = import.meta.env.VITE_PUBLIC_API_BASE_URL;
  if (!base || typeof base !== "string") {
    throw new Error("VITE_PUBLIC_API_BASE_URL is required");
  }
  return base.replace(/\/$/, "");
}

export async function fetchHealth(): Promise<HealthResponse> {
  const response = await fetch(`${apiBaseUrl()}/healthz`);
  if (!response.ok) {
    throw new Error(`healthz HTTP ${response.status}`);
  }
  return response.json() as Promise<HealthResponse>;
}
