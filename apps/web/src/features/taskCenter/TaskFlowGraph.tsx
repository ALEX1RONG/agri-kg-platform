// Purpose: DAG workflow topology — restrained ops styling, 是/否 forks.
// Module: apps.web.features.taskCenter
// Public: TaskFlowGraph

import { useId, useMemo, useState } from "react";
import type { FlowGraphEdge, FlowGraphNode } from "./api/types";
import { bezierEdge, layoutFlowDag } from "./layoutFlow";
import { resolveNodeType, resolveStatus } from "./nodeMeta";

type Props = {
  nodes: FlowGraphNode[];
  edges: FlowGraphEdge[];
  onSelect?: (node: FlowGraphNode) => void;
  selectedId?: string | null;
};

type EdgeTone = {
  stroke: string;
  width: number;
  dash?: string;
  pulse?: boolean;
};

function edgeTone(
  fromStatus: string | undefined,
  toStatus: string | undefined,
  label: string,
): EdgeTone {
  const no = label.trim() === "否";

  if (fromStatus === "ok" && toStatus === "skip") {
    return { stroke: "rgba(130, 148, 168, 0.38)", width: 1.35, dash: "3 6" };
  }
  if (fromStatus === "ok" && (toStatus === "ok" || toStatus === "running")) {
    return {
      stroke: no ? "rgba(190, 168, 110, 0.82)" : "rgba(100, 168, 142, 0.82)",
      width: 2,
    };
  }
  if (fromStatus === "ok" && toStatus === "fail") {
    return { stroke: "rgba(200, 120, 128, 0.82)", width: 1.9 };
  }
  if (fromStatus === "running" || toStatus === "running") {
    return {
      stroke: "rgba(106, 159, 212, 0.85)",
      width: 2,
      dash: "5 5",
      pulse: true,
    };
  }
  if (fromStatus === "fail" || toStatus === "skip") {
    return { stroke: "rgba(130, 148, 168, 0.42)", width: 1.4, dash: "3 6" };
  }
  return { stroke: "rgba(150, 170, 192, 0.58)", width: 1.75 };
}

function markerKey(stroke: string): string {
  return stroke.replace(/[^a-zA-Z0-9]/g, "").slice(0, 28);
}

export function TaskFlowGraph({
  nodes,
  edges,
  onSelect,
  selectedId,
}: Props) {
  const uid = useId().replace(/:/g, "");
  const [hover, setHover] = useState<string | null>(null);

  const layout = useMemo(
    () => layoutFlowDag(nodes, edges),
    [nodes, edges],
  );

  const edgePaths = useMemo(() => {
    return edges
      .map((e) => {
        const a = layout.pos.get(e.from);
        const b = layout.pos.get(e.to);
        if (!a || !b) return null;
        const fromN = layout.byId.get(e.from);
        const toN = layout.byId.get(e.to);
        const tone = edgeTone(fromN?.status, toN?.status, e.label || "");
        const curve = bezierEdge(a, b, { label: e.label || "" });
        return { ...e, tone, ...curve };
      })
      .filter(Boolean) as (FlowGraphEdge & {
      d: string;
      tone: EdgeTone;
      labelX: number;
      labelY: number;
    })[];
  }, [edges, layout]);

  const markerStrokes = useMemo(() => {
    const set = new Set(edgePaths.map((e) => e.tone.stroke));
    return [...set];
  }, [edgePaths]);

  return (
    <div className="tc-flow">
      <svg
        className="tc-flow-svg"
        viewBox={`0 0 ${layout.width} ${layout.height}`}
        width="100%"
        height={layout.height}
        role="img"
        aria-label="任务流程图（含分支）"
      >
        <defs>
          {markerStrokes.map((stroke) => {
            const key = markerKey(stroke);
            return (
              <marker
                key={key}
                id={`tc-arrow-${uid}-${key}`}
                viewBox="0 0 10 10"
                refX="8.5"
                refY="5"
                markerWidth="7"
                markerHeight="7"
                markerUnits="userSpaceOnUse"
                orient="auto-start-reverse"
              >
                <path d="M 1 1.5 L 8.5 5 L 1 8.5 z" fill={stroke} />
              </marker>
            );
          })}
        </defs>

        {edgePaths.map((e) => {
          const mKey = markerKey(e.tone.stroke);
          return (
            <g key={e.id} className="tc-flow-edge">
              <path
                d={e.d}
                fill="none"
                stroke="rgba(4, 8, 14, 0.45)"
                strokeWidth={e.tone.width + 1.4}
                strokeLinecap="round"
                strokeLinejoin="round"
              />
              <path
                d={e.d}
                fill="none"
                stroke={e.tone.stroke}
                strokeWidth={e.tone.width}
                strokeDasharray={e.tone.dash}
                strokeLinecap="round"
                strokeLinejoin="round"
                markerEnd={`url(#tc-arrow-${uid}-${mKey})`}
                className={e.tone.pulse ? "tc-flow-edge-pulse" : undefined}
              />
              {e.label ? (
                <g className="tc-flow-edge-label-g">
                  <rect
                    x={e.labelX - 14}
                    y={e.labelY - 9}
                    width={28}
                    height={16}
                    rx={3}
                    className="tc-flow-edge-chip"
                  />
                  <text
                    x={e.labelX}
                    y={e.labelY}
                    textAnchor="middle"
                    dominantBaseline="middle"
                    className="tc-flow-edge-label"
                  >
                    {e.label}
                  </text>
                </g>
              ) : null}
            </g>
          );
        })}

        {layout.ordered.map((n) => {
          const p = layout.pos.get(n.id)!;
          const selected = selectedId === n.id;
          const hovered = hover === n.id;
          const dimOthers = Boolean(selectedId) && !selected && !hovered;
          const scale = selected ? 1.08 : hovered ? 1.04 : dimOthers ? 0.92 : 1;
          const meta = resolveStatus(n);
          const typeMeta = resolveNodeType(n);
          const isRunning = n.status === "running";
          return (
            <g
              key={n.id}
              transform={`translate(${p.x}, ${p.y})`}
              className="tc-flow-node-anchor"
              onMouseEnter={() => setHover(n.id)}
              onMouseLeave={() => setHover(null)}
              onClick={() => onSelect?.(n)}
              role="button"
              tabIndex={0}
              aria-pressed={selected}
              aria-label={`${n.label} ${meta.title}`}
              onKeyDown={(ev) => {
                if (ev.key === "Enter" || ev.key === " ") {
                  ev.preventDefault();
                  onSelect?.(n);
                }
              }}
            >
              <g
                className={
                  selected
                    ? "tc-flow-node is-selected"
                    : hovered
                      ? "tc-flow-node is-hover"
                      : dimOthers
                        ? "tc-flow-node is-dim"
                        : "tc-flow-node"
                }
                style={{ transform: `scale(${scale})` }}
              >
                {selected ? (
                  <circle
                    r={34}
                    fill="none"
                    stroke="rgba(106, 159, 212, 0.55)"
                    strokeWidth={1.25}
                  />
                ) : null}
                {isRunning ? (
                  <circle
                    r={32}
                    fill="none"
                    stroke="rgba(106, 159, 212, 0.45)"
                    strokeWidth={1}
                    strokeDasharray="4 4"
                    className="tc-flow-ring-static"
                  />
                ) : null}
                <circle
                  r={28}
                  fill="rgba(10, 14, 20, 0.72)"
                  stroke="rgba(130, 150, 170, 0.35)"
                  strokeWidth={1}
                />
                <circle r={22} fill={meta.color} opacity={0.92} />
                <text y={46} textAnchor="middle" className="tc-flow-node-title">
                  {n.label}
                </text>
                <text y={60} textAnchor="middle" className="tc-flow-node-sub">
                  {typeMeta.title} · {meta.title}
                </text>
              </g>
            </g>
          );
        })}
      </svg>
    </div>
  );
}
