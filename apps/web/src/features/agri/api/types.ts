// Purpose: agri-kg API TypeScript types shared by React dashboard.
// Module: apps.web.features.agri
// Public: GraphPayload, OverviewPayload, ScenarioMatchResult, MatchOptions

export type GraphNode = {
  id: string;
  label: string;
  group: string;
  title?: string;
  color?: { background?: string; border?: string };
};

export type GraphEdge = {
  id?: string;
  from: string;
  to: string;
  label?: string;
};

export type GraphPayload = {
  nodes: GraphNode[];
  edges: GraphEdge[];
  stats: Record<string, number>;
  error?: string;
};

export type GraphView = {
  node_id: string;
  node_name: string;
  node_type: string;
};

export type CatalogRow = {
  crop_id: string;
  table_name: string;
  status: string;
};

export type OverviewPayload = {
  graph_views: GraphView[];
  catalog: CatalogRow[];
};

export type StageOption = {
  ord?: number;
  stage_code: string;
  stage_name: string;
  day_window_start?: number;
  day_window_end?: number;
  temp_min?: number | null;
  temp_max?: number | null;
};

export type SeedOption = {
  crop_id: string;
  label: string;
  crop_name?: string;
  use_code?: string;
  parent_crop_id?: string;
  stages: StageOption[];
  has_standard?: boolean;
};

export type MatchRoot = {
  node_id: string;
  node_name: string;
};

export type MatchOptions = {
  roots?: MatchRoot[];
  seeds: SeedOption[];
};

export type MatchAction = {
  human_hint?: string;
  action_code?: string;
  status?: string;
  severity?: string;
};

export type MgmtTask = {
  task_id: string;
  task_name: string;
  mgmt_stage?: string;
  time_window?: string | null;
  execution_std?: string | null;
  defense_purpose?: string | null;
  link_note?: string | null;
};

export type ScenarioMatchResult = {
  crop_id?: string;
  stage_code?: string;
  fits?: boolean;
  status?: string;
  summary?: string;
  primary_action?: MatchAction | null;
  advice_action?: MatchAction | null;
  stage_norms?: Array<{ rule_name: string; condition: Record<string, unknown> }>;
  matched?: Record<string, unknown[]>;
  tasks?: MgmtTask[];
  mgmt_stage?: string | null;
  metrics?: Record<string, number | null>;
  error?: string;
};

/** @deprecated plot-based match retained for legacy API */
export type MatchResult = ScenarioMatchResult & {
  event_id?: string;
  llm_hint?: string;
};
