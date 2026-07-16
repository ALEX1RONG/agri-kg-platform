// Purpose: palette, hierarchy levels, and node sizes for agri 2D graph.
// Module: apps.web.features.agri
// Public: NODE_COLOR, LEVEL, NODE_RADIUS, MESH_SIZE, USE_LABELS, GRAPH_BG

/** Calm jewel-tone palette for dark canvas */
export const NODE_COLOR: Record<string, string> = {
  crop: "#3dbea3",
  use: "#2ec4c6",
  mgmt_stage: "#5b9fd4",
  moisture_stage: "#7b8fd4",
  task: "#8b9aab",
  NORM: "#8b9aab",
  ADVICE: "#e6b35a",
  ALERT: "#f07178",
};

export const LEVEL: Record<string, number> = {
  crop: 0,
  use: 1,
  mgmt_stage: 2,
  moisture_stage: 3,
  task: 3,
  NORM: 4,
  ADVICE: 4,
  ALERT: 4,
};

export const NODE_RADIUS: Record<string, number> = {
  crop: 18,
  use: 12,
  mgmt_stage: 8,
  moisture_stage: 5.2,
  task: 3.4,
  NORM: 3.2,
  ADVICE: 4,
  ALERT: 4.4,
};

export const MESH_SIZE: Record<string, number> = {
  crop: 18,
  use: 12,
  mgmt_stage: 8,
  moisture_stage: 5.2,
  task: 3.4,
  NORM: 3.2,
  ADVICE: 4,
  ALERT: 4.4,
};

export const USE_LABELS: Record<string, string> = {
  CORN_GRAIN: "籽粒",
  CORN_SILAGE: "青贮",
  CORN_FRESH: "鲜食",
  SUNFLOWER_FOOD: "食葵",
  SUNFLOWER_OIL: "油葵",
  RICE_MID: "南方中稻",
};

/** Force-graph canvas clear color */
export const GRAPH_BG = "#010207";
