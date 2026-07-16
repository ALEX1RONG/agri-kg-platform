// Purpose: refined 2D force-graph — drag+collide, true 60fps focus fade.
// Module: apps.web.features.agri
// Public: AgriGraph2D

import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import ForceGraph2D, { type ForceGraphMethods, type NodeObject } from "react-force-graph-2d";
import type { GraphPayload } from "../api/types";
import { GRAPH_BG, LEVEL, MESH_SIZE, NODE_COLOR, NODE_RADIUS } from "./constants";
import { shortLabel } from "./labels";
import { makeStarfield, paintStarfield } from "./starfield";

type FgNode = {
  id: string;
  name: string;
  fullLabel: string;
  group: string;
  level: number;
  color: string;
  val: number;
  x?: number;
  y?: number;
  vx?: number;
  vy?: number;
  fx?: number;
  fy?: number;
};

type FgLink = {
  id: string;
  source: string | FgNode;
  target: string | FgNode;
  label: string;
};

type Props = {
  data: GraphPayload | null;
};

const ALPHA_LIT = 1;
const ALPHA_DIM = 0.12;
/** Clock-driven focus fade (~9 frames @ 60fps) */
const FOCUS_MS = 150;

function linkEnds(link: FgLink): { s: string; t: string } {
  const s = typeof link.source === "object" ? link.source.id : link.source;
  const t = typeof link.target === "object" ? link.target.id : link.target;
  return { s, t };
}

function nodeRadius(node: FgNode): number {
  return NODE_RADIUS[node.group] ?? 5;
}

function hitRadius(node: FgNode): number {
  return Math.max(nodeRadius(node) + 8, 11);
}

function lerp(a: number, b: number, t: number): number {
  return a + (b - a) * t;
}

function easeOutCubic(t: number): number {
  const u = 1 - t;
  return 1 - u * u * u;
}

/** Soft collision — dragged pins push others away. */
function makeCollideForce(padding = 5) {
  let nodes: FgNode[] = [];
  const force = (alpha: number) => {
    const strength = 0.9 * alpha;
    for (let i = 0; i < nodes.length; i += 1) {
      const a = nodes[i];
      if (a.x == null || a.y == null) continue;
      for (let j = i + 1; j < nodes.length; j += 1) {
        const b = nodes[j];
        if (b.x == null || b.y == null) continue;
        let dx = b.x - a.x;
        let dy = b.y - a.y;
        let dist = Math.hypot(dx, dy);
        const minDist = nodeRadius(a) + nodeRadius(b) + padding;
        if (dist >= minDist) continue;
        if (dist < 0.01) {
          const ang = ((i * 17 + j * 31) % 360) * (Math.PI / 180);
          dx = Math.cos(ang);
          dy = Math.sin(ang);
          dist = 1;
        }
        const overlap = (minDist - dist) / dist;
        const fx = dx * overlap * strength * 0.5;
        const fy = dy * overlap * strength * 0.5;
        if (a.fx == null && a.fy == null) {
          a.vx = (a.vx ?? 0) - fx;
          a.vy = (a.vy ?? 0) - fy;
        }
        if (b.fx == null && b.fy == null) {
          b.vx = (b.vx ?? 0) + fx;
          b.vy = (b.vy ?? 0) + fy;
        }
      }
    }
  };
  force.initialize = (initNodes: FgNode[]) => {
    nodes = initNodes;
  };
  return force;
}

export function AgriGraph2D({ data }: Props) {
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  const fgRef = useRef<ForceGraphMethods<any, any> | undefined>(undefined);
  const wrapRef = useRef<HTMLDivElement>(null);
  const [dims, setDims] = useState({ w: 640, h: 480 });

  const focusRef = useRef<string | null>(null);
  const hoverRef = useRef<string | null>(null);
  const neighborRef = useRef(new Map<string, Set<string>>());
  const linksRef = useRef<FgLink[]>([]);
  const nodesRef = useRef<FgNode[]>([]);

  const nodeLit = useRef(new Map<string, number>());
  const nodeGlow = useRef(new Map<string, number>());
  const linkLit = useRef(new Map<string, number>());
  const tweenRaf = useRef(0);
  const dragStarted = useRef(false);
  const didDrag = useRef(false);

  const graphData = useMemo(() => {
    if (!data) return { nodes: [] as FgNode[], links: [] as FgLink[] };
    const nodes: FgNode[] = data.nodes.map((n, idx) => {
      const level = LEVEL[n.group] ?? 2;
      const ring = level + 1;
      const ang = (idx / Math.max(data.nodes.length, 1)) * Math.PI * 2;
      return {
        id: n.id,
        name: shortLabel(n.label, n.group),
        fullLabel: n.label,
        group: n.group,
        level,
        color: NODE_COLOR[n.group] || "#94a3b8",
        val: MESH_SIZE[n.group] ?? 6,
        x: Math.cos(ang) * ring * 22,
        y: Math.sin(ang) * ring * 22 + level * 8,
      };
    });
    const links: FgLink[] = data.edges.map((e, i) => ({
      id: e.id || `e-${i}`,
      source: e.from,
      target: e.to,
      label: e.label || "",
    }));
    return { nodes, links };
  }, [data]);

  const stars = useMemo(() => makeStarfield(180), []);

  const paintSky = useCallback(
    (ctx: CanvasRenderingContext2D) => {
      paintStarfield(ctx, stars, performance.now() / 1000);
    },
    [stars],
  );
  const neighborMap = useMemo(() => {
    const map = new Map<string, Set<string>>();
    graphData.nodes.forEach((n) => map.set(n.id, new Set([n.id])));
    graphData.links.forEach((l) => {
      const { s, t } = linkEnds(l);
      map.get(s)?.add(t);
      map.get(t)?.add(s);
    });
    return map;
  }, [graphData]);

  neighborRef.current = neighborMap;
  linksRef.current = graphData.links;
  nodesRef.current = graphData.nodes;

  useEffect(() => {
    const lit = new Map<string, number>();
    const glow = new Map<string, number>();
    graphData.nodes.forEach((n) => {
      lit.set(n.id, ALPHA_LIT);
      glow.set(n.id, 0);
    });
    const links = new Map<string, number>();
    graphData.links.forEach((l) => links.set(l.id, 1));
    nodeLit.current = lit;
    nodeGlow.current = glow;
    linkLit.current = links;
  }, [graphData]);

  /** Update lit/glow maps on a clock — canvas redraws via autoPauseRedraw={false}. */
  const runFocusTween = useCallback(() => {
    const focus = focusRef.current;
    const neighbors = neighborRef.current;
    const fromLit = new Map(nodeLit.current);
    const fromGlow = new Map(nodeGlow.current);
    const fromLink = new Map(linkLit.current);

    const toLit = new Map<string, number>();
    const toGlow = new Map<string, number>();
    nodesRef.current.forEach((n) => {
      const on =
        !focus || (neighbors.get(focus)?.has(n.id) ?? false) ? ALPHA_LIT : ALPHA_DIM;
      toLit.set(n.id, on);
      toGlow.set(n.id, n.id === focus || n.id === hoverRef.current ? 1 : 0);
    });
    const toLink = new Map<string, number>();
    linksRef.current.forEach((link) => {
      let want = 1;
      if (focus) {
        const { s, t } = linkEnds(link);
        const nb = neighbors.get(focus);
        want = nb?.has(s) && nb?.has(t) && (s === focus || t === focus) ? 1 : 0.12;
      }
      toLink.set(link.id, want);
    });

    cancelAnimationFrame(tweenRaf.current);
    const t0 = performance.now();

    const tick = (now: number) => {
      const p = Math.min(1, (now - t0) / FOCUS_MS);
      const e = easeOutCubic(p);
      fromLit.forEach((v, id) => nodeLit.current.set(id, lerp(v, toLit.get(id) ?? v, e)));
      fromGlow.forEach((v, id) => nodeGlow.current.set(id, lerp(v, toGlow.get(id) ?? v, e)));
      fromLink.forEach((v, id) => linkLit.current.set(id, lerp(v, toLink.get(id) ?? v, e)));
      if (p < 1) tweenRaf.current = requestAnimationFrame(tick);
      else tweenRaf.current = 0;
    };

    tweenRaf.current = requestAnimationFrame(tick);
  }, []);

  const applyFocus = useCallback(
    (id: string | null) => {
      const next = id == null ? null : focusRef.current === id ? null : id;
      if (next === focusRef.current) return;
      focusRef.current = next;
      runFocusTween();
    },
    [runFocusTween],
  );

  useEffect(() => {
    const el = wrapRef.current;
    if (!el) return undefined;
    const applySize = () => {
      const w = Math.max(1, Math.floor(el.clientWidth));
      const h = Math.max(1, Math.floor(el.clientHeight));
      setDims((prev) => (prev.w === w && prev.h === h ? prev : { w, h }));
    };
    applySize();
    const ro = new ResizeObserver(applySize);
    ro.observe(el);
    return () => {
      ro.disconnect();
      cancelAnimationFrame(tweenRaf.current);
    };
  }, []);

  useEffect(() => {
    if (!data || !fgRef.current) return undefined;
    const fg = fgRef.current;
    fg.resumeAnimation?.();
    const charge = fg.d3Force("charge") as unknown as { strength?: (n: number) => void } | undefined;
    if (charge?.strength) {
      charge.strength(-48);
    }
    const link = fg.d3Force("link") as unknown as {
      distance?: (fn: (l: FgLink) => number) => void;
    } | undefined;
    if (link?.distance) {
      link.distance(() => 26);
    }
    fg.d3Force("collide", makeCollideForce(4));
    fg.d3ReheatSimulation();
    const t = window.setTimeout(() => {
      fg.zoomToFit(420, 36);
    }, 900);
    return () => window.clearTimeout(t);
  }, [data]);

  const paintNode = useCallback(
    (node: NodeObject<FgNode>, ctx: CanvasRenderingContext2D, globalScale: number) => {
      const n = node as FgNode;
      if (n.x == null || n.y == null) return;
      const r = nodeRadius(n);
      const lit = nodeLit.current.get(n.id) ?? ALPHA_LIT;
      const glow = nodeGlow.current.get(n.id) ?? 0;
      const focus = focusRef.current;
      const hovered = hoverRef.current === n.id;

      ctx.save();
      ctx.globalAlpha = lit;

      if (glow > 0.02) {
        ctx.beginPath();
        ctx.arc(n.x, n.y, r + 5 + glow * 3, 0, Math.PI * 2);
        ctx.fillStyle = `rgba(61, 190, 163,${0.06 + glow * 0.12})`;
        ctx.fill();
      }

      ctx.beginPath();
      ctx.arc(n.x, n.y, r, 0, Math.PI * 2);
      ctx.fillStyle = n.color;
      ctx.fill();
      ctx.beginPath();
      ctx.arc(n.x, n.y, r * 0.35, 0, Math.PI * 2);
      ctx.fillStyle = "rgba(255,255,255,0.45)";
      ctx.fill();
      ctx.beginPath();
      ctx.arc(n.x, n.y, r, 0, Math.PI * 2);
      ctx.strokeStyle = "rgba(8, 14, 22, 0.45)";
      ctx.lineWidth = (n.level <= 1 ? 2.2 : n.level === 2 ? 1.4 : 0.9) / globalScale;
      ctx.stroke();

      if (glow > 0.02) {
        ctx.beginPath();
        ctx.arc(n.x, n.y, r + 1.5 + glow * 1.6, 0, Math.PI * 2);
        ctx.strokeStyle = `rgba(126, 224, 200,${0.2 + glow * 0.4})`;
        ctx.lineWidth = (1.1 + glow * 0.5) / globalScale;
        ctx.stroke();
      }

      if (n.level <= 2 || hovered || focus === n.id || glow > 0.35) {
        const basePx = n.level === 0 ? 14 : n.level === 1 ? 12 : n.level === 2 ? 11 : 10;
        const fontSize = Math.max(9 / globalScale, basePx / globalScale);
        ctx.font = `${n.level <= 1 ? 650 : 500} ${fontSize}px Manrope, PingFang SC, sans-serif`;
        ctx.textAlign = "center";
        ctx.textBaseline = "top";
        ctx.fillStyle = `rgba(232, 238, 244,${Math.min(0.92, 0.25 + lit * 0.68)})`;
        ctx.fillText(n.name, n.x, n.y + r + 3 / globalScale);
      }

      ctx.restore();
    },
    [],
  );

  const paintLink = useCallback(
    (link: FgLink, ctx: CanvasRenderingContext2D, globalScale: number) => {
      const src = link.source as FgNode;
      const tgt = link.target as FgNode;
      if (src.x == null || tgt.x == null) return;
      const lit = linkLit.current.get(link.id) ?? 1;
      ctx.save();
      ctx.beginPath();
      ctx.moveTo(src.x, src.y!);
      ctx.lineTo(tgt.x, tgt.y!);
      ctx.strokeStyle = `rgba(160, 190, 220,${lerp(0.08, 0.4, lit)})`;
      ctx.lineWidth = lerp(0.55, 1.35, lit) / globalScale;
      ctx.stroke();
      ctx.restore();
    },
    [],
  );

  const paintHit = useCallback(
    (node: NodeObject<FgNode>, color: string, ctx: CanvasRenderingContext2D) => {
      const n = node as FgNode;
      if (n.x == null || n.y == null) return;
      ctx.beginPath();
      ctx.arc(n.x, n.y, hitRadius(n), 0, Math.PI * 2);
      ctx.fillStyle = color;
      ctx.fill();
    },
    [],
  );

  return (
    <div
      className="agri-graph-wrap"
      ref={wrapRef}
      onPointerDownCapture={() => {
        dragStarted.current = false;
        didDrag.current = false;
      }}
    >
      <div className="agri-graph-canvas">
        <ForceGraph2D
          ref={fgRef}
          width={dims.w}
          height={dims.h}
          graphData={graphData as never}
          backgroundColor={GRAPH_BG}
          onRenderFramePre={paintSky}
          // Keep redrawing so focus tween paints at 60fps (2D has no refresh())
          autoPauseRedraw={false}
          enablePointerInteraction
          enableZoomInteraction
          enablePanInteraction
          enableNodeDrag
          nodeCanvasObject={paintNode}
          nodePointerAreaPaint={paintHit}
          linkWidth={0}
          linkCanvasObject={paintLink}
          linkDirectionalArrowLength={0}
          linkDirectionalParticles={0}
          cooldownTicks={160}
          onNodeDrag={() => {
            didDrag.current = true;
            if (!dragStarted.current) {
              dragStarted.current = true;
              fgRef.current?.d3ReheatSimulation();
            }
          }}
          onNodeDragEnd={(node) => {
            dragStarted.current = false;
            if (node) {
              const n = node as FgNode;
              n.fx = undefined;
              n.fy = undefined;
            }
            fgRef.current?.d3ReheatSimulation();
          }}
          onNodeHover={(node) => {
            const id = node ? (node as FgNode).id : null;
            if (hoverRef.current === id) return;
            const prev = hoverRef.current;
            hoverRef.current = id;
            if (prev && prev !== focusRef.current) nodeGlow.current.set(prev, 0);
            if (id) nodeGlow.current.set(id, 1);
          }}
          onNodeClick={(node) => {
            if (!node || didDrag.current) return;
            applyFocus((node as FgNode).id);
          }}
          onBackgroundClick={() => applyFocus(null)}
        />
      </div>
      <div className="agri-graph-hint">滚轮缩放 · 拖节点避让 · 拖空白平移 · 点击聚焦</div>
      <div className="agri-graph-tools">
        <button
          type="button"
          title="适应画布"
          onClick={() => {
            fgRef.current?.zoomToFit(400, 48);
            applyFocus(null);
          }}
        >
          ⊡
        </button>
      </div>
    </div>
  );
}
