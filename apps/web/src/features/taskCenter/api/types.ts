// Purpose: Task Center API types (project → village → category → run).
// Module: apps.web.features.taskCenter
// Public: Project, Village, TaskCategory, TaskSummary, TaskDetail

export type TaskKind = "agri_work" | "ai_remark" | "drone_patrol";
export type TaskStatus = "pending" | "running" | "done" | "failed" | "cancelled";
export type NodeStatus = "pending" | "running" | "ok" | "fail" | "skip";
export type TaskCategoryId = "routine" | "preventive" | "emergency";

export type Project = {
  id: string;
  code: string;
  title: string;
  summary: string;
  region: string;
  task_count: number;
  running_count: number;
};

export type Village = {
  id: string;
  code: string;
  title: string;
  summary: string;
  sort_ord: number;
  task_count: number;
  running_count: number;
  plot_count: number;
};

export type ProjectDetail = {
  id: string;
  code: string;
  title: string;
  summary: string;
  region: string;
  villages: Village[];
};

export type TaskCategory = {
  id: TaskCategoryId;
  title: string;
  blurb: string;
  sort_ord: number;
  task_count: number;
  running_count: number;
};

export type VillageDetail = {
  id: string;
  code: string;
  title: string;
  summary: string;
  project_id: string;
  project_code: string;
  project_title: string;
  categories: TaskCategory[];
};

export type TaskSummary = {
  id: string;
  title: string;
  kind: TaskKind;
  kind_label: string;
  task_category: TaskCategoryId;
  task_category_label: string;
  trigger_source?: string;
  trigger_source_label?: string;
  status: TaskStatus;
  area_name: string;
  plot_code?: string | null;
  plot_title?: string | null;
  village_id?: string | null;
  village_code?: string | null;
  village_title?: string | null;
  subject: string;
  priority: string;
  summary: string;
  assignee_label?: string;
  planned_at?: string | null;
  due_at?: string | null;
  project_id: string | null;
  project_code: string | null;
  project_title: string | null;
  template_title: string;
  template_code?: string;
  nodes_done: number;
  nodes_total: number;
  created_at: string | null;
  updated_at: string | null;
};

export type FlowGraphNode = {
  id: string;
  label: string;
  node_type: string;
  node_type_title?: string;
  node_type_short?: string;
  node_type_blurb?: string;
  sort_ord: number;
  status: NodeStatus;
  status_title?: string;
  status_blurb?: string;
  status_color?: string;
  summary: string;
  output?: unknown;
  config?: unknown;
  started_at?: string | null;
  finished_at?: string | null;
};

export type FlowGraphEdge = {
  id: string;
  from: string;
  to: string;
  label: string;
};

export type TaskDetail = TaskSummary & {
  template_code: string;
  template_summary: string;
  task_category_blurb?: string;
  graph: {
    nodes: FlowGraphNode[];
    edges: FlowGraphEdge[];
  };
};
