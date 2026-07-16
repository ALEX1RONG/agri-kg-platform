// Purpose: HTTP client for Prompt Library catalog API.
// Module: apps.web.features.promptLibrary
// Public: fetchCatalog, fetchPrompt

import type { CatalogResponse, PromptDetail } from "./types";

function baseUrl(): string {
  const base = import.meta.env.VITE_PUBLIC_PLIB_API_BASE_URL;
  if (!base) {
    throw new Error("VITE_PUBLIC_PLIB_API_BASE_URL is required");
  }
  return base.replace(/\/$/, "");
}

async function getJson<T>(path: string): Promise<T> {
  const res = await fetch(`${baseUrl()}${path}`);
  if (!res.ok) {
    throw new Error(`${path} → ${res.status}`);
  }
  return res.json() as Promise<T>;
}

export function fetchCatalog(): Promise<CatalogResponse> {
  return getJson("/v1/catalog");
}

export function fetchPrompt(id: string): Promise<PromptDetail> {
  return getJson(`/v1/prompts/${encodeURIComponent(id)}`);
}
