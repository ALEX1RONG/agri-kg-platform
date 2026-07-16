// Purpose: fallback labels when API dict fields are absent (offline/old payload).
// Module: apps.web.features.taskCenter
// Public: NODE_TYPE_META, STATUS_META, formatTs, resolveNodeType, resolveStatus

export const NODE_TYPE_META: Record<
  string,
  { title: string; blurb: string; short: string }
> = {
  trigger: {
    title: "触发",
    short: "TRIG",
    blurb: "计划、阈值或人工入口，启动本条流水线。",
  },
  sense: {
    title: "感知",
    short: "SENS",
    blurb: "拉取传感器 / 设备 / 航线等上下文数据。",
  },
  remark: {
    title: "解读",
    short: "RMK",
    blurb: "填空框或模型研判，产出可读结论。",
  },
  decide: {
    title: "决策",
    short: "DEC",
    blurb: "是否升级、开单或仅归档。",
  },
  task: {
    title: "开单",
    short: "TASK",
    blurb: "生成可执行工单并下发。",
  },
  do: {
    title: "执行",
    short: "DO",
    blurb: "田间 / 飞控 / 班组实际作业。",
  },
  verify: {
    title: "验收",
    short: "VFY",
    blurb: "回传凭证、完整性与合规校验。",
  },
  close: {
    title: "归档",
    short: "CLS",
    blurb: "关闭任务并写入结果库。",
  },
};

export const STATUS_META: Record<
  string,
  { title: string; color: string; glow: string; blurb: string }
> = {
  pending: {
    title: "待执行",
    color: "#5c6d7e",
    glow: "rgba(92,109,126,0.3)",
    blurb: "尚未进入该节点。",
  },
  running: {
    title: "进行中",
    color: "#5a8fc4",
    glow: "rgba(90,143,196,0.35)",
    blurb: "节点正在执行。",
  },
  ok: {
    title: "已完成",
    color: "#4a9a82",
    glow: "rgba(74,154,130,0.35)",
    blurb: "节点成功完成。",
  },
  fail: {
    title: "失败",
    color: "#b87078",
    glow: "rgba(184,112,120,0.35)",
    blurb: "节点执行失败。",
  },
  skip: {
    title: "已跳过",
    color: "#7a8898",
    glow: "rgba(122,136,152,0.3)",
    blurb: "因上游失败或分支未命中而跳过。",
  },
};

export function formatTs(value: string | null | undefined): string {
  if (!value) return "—";
  return value.slice(0, 19).replace("T", " ");
}

export function resolveNodeType(node: {
  node_type: string;
  node_type_title?: string;
  node_type_short?: string;
  node_type_blurb?: string;
}) {
  const fb = NODE_TYPE_META[node.node_type];
  return {
    title: node.node_type_title || fb?.title || node.node_type,
    short: node.node_type_short || fb?.short || node.node_type.toUpperCase(),
    blurb: node.node_type_blurb || fb?.blurb || `节点类型 ${node.node_type}`,
  };
}

export function resolveStatus(node: {
  status: string;
  status_title?: string;
  status_blurb?: string;
  status_color?: string;
}) {
  const fb = STATUS_META[node.status] || STATUS_META.pending;
  return {
    title: node.status_title || fb.title,
    blurb: node.status_blurb || fb.blurb,
    color: node.status_color || fb.color,
    glow: fb.glow,
  };
}
