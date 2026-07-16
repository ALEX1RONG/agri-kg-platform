// Purpose: layered DAG layout for workflow topology (supports forks/joins).
// Module: apps.web.features.taskCenter
// Public: layoutFlowDag, bezierEdge

import type { FlowGraphEdge, FlowGraphNode } from "./api/types";

export type NodePos = { x: number; y: number; depth: number; lane: number };

const GAP_X = 148;
const GAP_Y = 118;
const START_X = 78;
const BASE_Y = 150;

/** Longest-path depth + branch lanes so 是/否 forks leave the main rail. */
export function layoutFlowDag(
  nodes: FlowGraphNode[],
  edges: FlowGraphEdge[],
): {
  pos: Map<string, NodePos>;
  width: number;
  height: number;
  byId: Map<string, FlowGraphNode>;
  ordered: FlowGraphNode[];
} {
  const byId = new Map(nodes.map((n) => [n.id, n]));
  const ordered = [...nodes].sort((a, b) => a.sort_ord - b.sort_ord);
  const outs = new Map<string, FlowGraphEdge[]>();
  const ins = new Map<string, string[]>();

  for (const e of edges) {
    if (!byId.has(e.from) || !byId.has(e.to)) continue;
    outs.set(e.from, [...(outs.get(e.from) || []), e]);
    ins.set(e.to, [...(ins.get(e.to) || []), e.from]);
  }

  const depth = new Map<string, number>();
  for (const n of ordered) {
    const preds = ins.get(n.id) || [];
    depth.set(
      n.id,
      preds.length === 0
        ? 0
        : Math.max(...preds.map((p) => (depth.get(p) ?? 0) + 1)),
    );
  }
  // Stabilize longest-path depths (joins take the deeper parent)
  for (let pass = 0; pass < ordered.length; pass += 1) {
    for (const n of ordered) {
      const preds = ins.get(n.id) || [];
      if (!preds.length) continue;
      depth.set(
        n.id,
        Math.max(...preds.map((p) => (depth.get(p) ?? 0) + 1)),
      );
    }
  }

  const lane = new Map<string, number>();
  for (const n of ordered) lane.set(n.id, 0);

  // At branch points: 「是」/ empty → lane 0 (upper) · 「否」→ lane +1 (lower)
  for (const n of ordered) {
    const oe = outs.get(n.id) || [];
    if (oe.length < 2) continue;
    const ranked = [...oe].sort((a, b) => branchRank(a.label) - branchRank(b.label));
    ranked.forEach((e, i) => {
      const targetLane = i === 0 ? 0 : 1;
      paintLane(e.to, targetLane, outs, lane, new Set());
    });
  }

  // Join nodes (in-degree > 1) sit on the main rail
  for (const n of ordered) {
    if ((ins.get(n.id) || []).length > 1) lane.set(n.id, 0);
  }

  const pos = new Map<string, NodePos>();
  let maxDepth = 0;
  let maxLane = 0;
  for (const n of ordered) {
    const d = depth.get(n.id) ?? 0;
    const ln = lane.get(n.id) ?? 0;
    maxDepth = Math.max(maxDepth, d);
    maxLane = Math.max(maxLane, ln);
    pos.set(n.id, {
      x: START_X + d * GAP_X,
      y: BASE_Y + ln * GAP_Y,
      depth: d,
      lane: ln,
    });
  }

  const width = Math.max(680, START_X + maxDepth * GAP_X + 90);
  // Extra space under rail for 「否」shortcut bow + labels
  const height = Math.max(320, BASE_Y + Math.max(maxLane, 1) * GAP_Y + 100);
  return { pos, width, height, byId, ordered };
}

function branchRank(label: string): number {
  const t = (label || "").trim();
  if (!t || t === "是" || /^yes$/i.test(t)) return 0;
  if (t === "否" || /^no$/i.test(t)) return 2;
  return 1;
}

function paintLane(
  start: string,
  laneVal: number,
  outs: Map<string, FlowGraphEdge[]>,
  lane: Map<string, number>,
  seen: Set<string>,
) {
  if (seen.has(start)) return;
  seen.add(start);
  lane.set(start, laneVal);
  const next = outs.get(start) || [];
  // Stop painting when we hit another branch or a join is implied later
  if (next.length !== 1) return;
  paintLane(next[0].to, laneVal, outs, lane, seen);
}

/**
 * Smooth cubic with horizontal exit/entry tangents (flowchart-like).
 * 「否」跨层捷径下弯；「是」邻接轻上弯；换道保持水平 stub。
 */
export function bezierEdge(
  a: NodePos,
  b: NodePos,
  opts?: { label?: string; nodeR?: number },
): { d: string; labelX: number; labelY: number } {
  const nodeR = opts?.nodeR ?? 36;
  const label = (opts?.label || "").trim();
  const dy = b.y - a.y;
  const depthJump = b.depth - a.depth;
  const startX = a.x + nodeR;
  const endX = b.x - nodeR;
  const span = Math.max(28, endX - startX);
  // Tangent length: short hops stay tight; long spans don't balloon
  const t = Math.min(Math.max(span * 0.38, 28), 78);
  const midX = (startX + endX) / 2;

  // 「否」真正跨层捷径才下弯；相邻边保持水平，避免主链被拽走
  const bowBelow = label === "否" && depthJump > 1 && Math.abs(dy) < 12;
  const bowAbove = label === "是" && depthJump === 1 && Math.abs(dy) < 12;

  let c1x = startX + t;
  let c1y = a.y;
  let c2x = endX - t;
  let c2y = b.y;
  let labelX = midX;
  let labelY = a.y - 14;

  if (bowBelow) {
    const bow = a.y + 70;
    const stub = Math.min(span * 0.22, 44);
    c1x = startX + stub;
    c2x = endX - stub;
    c1y = bow;
    c2y = bow;
    labelY = bow + 1;
  } else if (bowAbove) {
    const bow = a.y - 32;
    const stub = Math.min(span * 0.22, 40);
    c1x = startX + stub;
    c2x = endX - stub;
    c1y = bow;
    c2y = bow;
    labelY = bow - 1;
  } else if (Math.abs(dy) > 10) {
    // Lane change: leave horizontally, arrive horizontally
    c1y = a.y;
    c2y = b.y;
    labelY = (a.y + b.y) / 2 + (dy > 0 ? -2 : 2);
  }

  const d = `M ${startX.toFixed(1)} ${a.y.toFixed(1)} C ${c1x.toFixed(1)} ${c1y.toFixed(1)}, ${c2x.toFixed(1)} ${c2y.toFixed(1)}, ${endX.toFixed(1)} ${b.y.toFixed(1)}`;
  return { d, labelX, labelY };
}
