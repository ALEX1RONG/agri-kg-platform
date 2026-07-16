// Purpose: HTTP client for agri-kg FastAPI (browser → host-published agri-api).
// Module: apps.web.features.agri
// Public: agriFetch, getOverview, getGraph, getMatchOptions, runScenarioMatch

import type {
  GraphPayload,
  MatchOptions,
  OverviewPayload,
  ScenarioMatchResult,
} from "./types";

function agriBaseUrl(): string {
  const base = import.meta.env.VITE_PUBLIC_AGRI_API_BASE_URL;
  if (!base || typeof base !== "string") {
    throw new Error("VITE_PUBLIC_AGRI_API_BASE_URL is required");
  }
  return base.replace(/\/$/, "");
}

export async function agriFetch<T>(path: string, init?: RequestInit): Promise<T> {
  const response = await fetch(`${agriBaseUrl()}${path}`, init);
  if (!response.ok) {
    throw new Error(await response.text());
  }
  return response.json() as Promise<T>;
}

export function getOverview(): Promise<OverviewPayload> {
  return agriFetch("/v1/overview");
}

export function getGraph(rootId: string): Promise<GraphPayload> {
  return agriFetch(`/v1/graph/${encodeURIComponent(rootId)}`);
}

export function getMatchOptions(): Promise<MatchOptions> {
  return agriFetch("/v1/advice/options");
}

export type ScenarioMatchInput = {
  crop_id: string;
  stage_code: string;
  soil_moisture?: number | null;
  soil_temp?: number | null;
  soil_ph?: number | null;
  rain_mm_24h?: number | null;
  irrigation_type?: number | null;
};

export function runScenarioMatch(body: ScenarioMatchInput): Promise<ScenarioMatchResult> {
  return agriFetch("/v1/advice/scenario", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(body),
  });
}
