// Purpose: HTTP client for Task Center flow API.
// Module: apps.web.features.taskCenter
// Public: fetchProjects, fetchProject, fetchVillage, fetchTasks, fetchTask

import type {
  Project,
  ProjectDetail,
  TaskDetail,
  TaskSummary,
  VillageDetail,
} from "./types";

function baseUrl(): string {
  const base = import.meta.env.VITE_PUBLIC_FLOW_API_BASE_URL;
  if (!base) {
    throw new Error("VITE_PUBLIC_FLOW_API_BASE_URL is required");
  }
  return base.replace(/\/$/, "");
}

async function getJson<T>(path: string): Promise<T> {
  const res = await fetch(`${baseUrl()}${path}`);
  if (!res.ok) throw new Error(`${path} → ${res.status}`);
  return res.json() as Promise<T>;
}

export function fetchProjects(): Promise<{ projects: Project[] }> {
  return getJson("/v1/projects");
}

export function fetchProject(code: string): Promise<ProjectDetail> {
  return getJson(`/v1/projects/${encodeURIComponent(code)}`);
}

export function fetchVillage(
  projectCode: string,
  villageCode: string,
): Promise<VillageDetail> {
  return getJson(
    `/v1/projects/${encodeURIComponent(projectCode)}/villages/${encodeURIComponent(villageCode)}`,
  );
}

export function fetchTasks(params?: {
  project?: string;
  village?: string;
  category?: string;
  kind?: string;
  status?: string;
}): Promise<{ tasks: TaskSummary[] }> {
  const q = new URLSearchParams();
  if (params?.project) q.set("project", params.project);
  if (params?.village) q.set("village", params.village);
  if (params?.category) q.set("category", params.category);
  if (params?.kind) q.set("kind", params.kind);
  if (params?.status) q.set("status", params.status);
  const qs = q.toString();
  return getJson(`/v1/tasks${qs ? `?${qs}` : ""}`);
}

export function fetchTask(id: string): Promise<TaskDetail> {
  return getJson(`/v1/tasks/${encodeURIComponent(id)}`);
}
