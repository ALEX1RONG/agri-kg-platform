// Purpose: Resolve legacy /task-center/:runId URLs to nested path.
// Module: apps.web.features.taskCenter
// Public: taskDetailPath, taskListPath, isLikelyRunId

import type { TaskDetail } from "./api/types";

/** Build canonical detail path from a task payload. */
export function taskDetailPath(task: {
  id: string;
  project_code: string | null;
  village_code?: string | null;
  task_category: string;
}): string | null {
  if (!task.project_code || !task.task_category) return null;
  if (task.village_code) {
    return `/task-center/${task.project_code}/${task.village_code}/${task.task_category}/${task.id}`;
  }
  return `/task-center/${task.project_code}/${task.task_category}/${task.id}`;
}

export function taskListPath(task: {
  project_code: string | null;
  village_code?: string | null;
  task_category: string;
}): string | null {
  if (!task.project_code || !task.task_category) return null;
  if (task.village_code) {
    return `/task-center/${task.project_code}/${task.village_code}/${task.task_category}`;
  }
  return `/task-center/${task.project_code}/${task.task_category}`;
}

export function isLikelyRunId(value: string): boolean {
  return value.startsWith("run_");
}

export function isTaskCategory(value: string): boolean {
  return value === "routine" || value === "preventive" || value === "emergency";
}

export type { TaskDetail };
