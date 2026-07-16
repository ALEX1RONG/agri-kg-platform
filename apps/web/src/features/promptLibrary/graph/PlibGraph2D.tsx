// Purpose: Prompt Library collection graph — starfield + focus fade like agri graph.
// Module: apps.web.features.promptLibrary
// Public: PlibGraph2D

import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import ForceGraph2D, { type ForceGraphMethods } from "react-force-graph-2d";
import { GRAPH_BG } from "../../agri/graph/constants";
import { makeStarfield, paintStarfield } from "../../agri/graph/starfield";
import type { PlibGraphData, PlibGraphLink, PlibGraphNode } from "./buildCollectionGraph";

type FgNode = PlibGraphNode & {
  color: string;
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
};

type Props = {
  data: PlibGraphData | null;
  selectedCategoryId: string | null;
  onSelectDevice: (promptId: string, categoryId: string) => void;
};

const ALPHA_LIT = 1;
const ALPHA_DIM = 0.14;
const FOCUS_MS = 150;
const HUB_COLOR = "#3dbea3";
const DEVICE_COLOR = "#5b9fd4";

function linkEnds(link: FgLink): { s: string; t: string } {
  const s = typeof link.source === "object" ? link.source.id : link.source;
  const t = typeof link.target === "object" ? link.target.id : link.target;
  return { s, t };
}

function nodeRadius(n: FgNode): number {
  return n.kind === "collection" ? 16 : 9;
}

function hitRadius(n: FgNode): number {
  return nodeRadius(n) + 10;
}

function lerp(a: number, b: number, t: number): number {
  return a + (b - a) * t;
}

function easeOutCubic(t: number): number {
  const u = 1 - t;
  return 1 - u * u * u;
}

function makeCollideForce(padding = 6) {
  let nodes: FgNode[] = [];
  const force = (alpha: number) => {
    const strength = 0.85 * alpha;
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

export function PlibGraph2D({
  data,
  selectedCategoryId,
  onSelectDevice,
}: Props) {
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  const fgRef = useRef<ForceGraphMethods<any, any> | undefined>(undefined);
  const wrapRef = useRef<HTMLDivElement>(null);
  const [dims, setDims] = useState({ w: 640, h: 280 });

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
    const n = data.nodes.length;
    const nodes: FgNode[] = data.nodes.map((node, i) => {
      const color = node.kind === "collection" ? HUB_COLOR : DEVICE_COLOR;
      if (node.kind === "collection") {
        return { ...node, color, x: 0, y: 0 };
      }
      const ang = ((i - 1) / Math.max(n - 1, 1)) * Math.PI * 2 - Math.PI / 2;
      return {
        ...node,
        color,
        x: Math.cos(ang) * 100,
        y: Math.sin(ang) * 78,
      };
    });
    const links: FgLink[] = data.links.map((l: PlibGraphLink) => ({
      id: l.id,
      source: l.source,
      target: l.target,
    }));
    return { nodes, links };
  }, [data]);

  const stars = useMemo(() => makeStarfield(160), []);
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
    focusRef.current = null;
  }, [graphData]);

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
        !focus || (neighbors.get(focus)?.has(n.id) ?? false)
          ? ALPHA_LIT
          : ALPHA_DIM;
      toLit.set(n.id, on);
      toGlow.set(n.id, n.id === focus || n.id === hoverRef.current ? 1 : 0);
    });
    const toLink = new Map<string, number>();
    linksRef.current.forEach((link) => {
      let want = 1;
      if (focus) {
        const { s, t } = linkEnds(link);
        const nb = neighbors.get(focus);
        want =
          nb?.has(s) && nb?.has(t) && (s === focus || t === focus) ? 1 : 0.12;
      }
      toLink.set(link.id, want);
    });

    cancelAnimationFrame(tweenRaf.current);
    const t0 = performance.now();
    const tick = (now: number) => {
      const p = Math.min(1, (now - t0) / FOCUS_MS);
      const e = easeOutCubic(p);
      fromLit.forEach((v, id) =>
        nodeLit.current.set(id, lerp(v, toLit.get(id) ?? v, e)),
      );
      fromGlow.forEach((v, id) =>
        nodeGlow.current.set(id, lerp(v, toGlow.get(id) ?? v, e)),
      );
      fromLink.forEach((v, id) =>
        linkLit.current.set(id, lerp(v, toLink.get(id) ?? v, e)),
      );
      if (p < 1) tweenRaf.current = requestAnimationFrame(tick);
      else tweenRaf.current = 0;
    };
    tweenRaf.current = requestAnimationFrame(tick);
  }, []);

  const applyFocus = useCallback(
    (id: string | null) => {
      if (id === focusRef.current) return;
      focusRef.current = id;
      runFocusTween();
    },
    [runFocusTween],
  );

  // Sync focus glow with detail selection (from nav or graph click)
  useEffect(() => {
    if (!selectedCategoryId) return;
    const match = nodesRef.current.find(
      (n) => n.categoryId === selectedCategoryId,
    );
    if (match) applyFocus(match.id);
  }, [selectedCategoryId, graphData, applyFocus]);

  useEffect(() => {
    const el = wrapRef.current;
    if (!el) return undefined;
    const apply = () => {
      const w = Math.max(1, Math.floor(el.clientWidth));
      const h = Math.max(1, Math.floor(el.clientHeight));
      setDims((p) => (p.w === w && p.h === h ? p : { w, h }));
    };
    apply();
    const ro = new ResizeObserver(apply);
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
    const charge = fg.d3Force("charge") as
      | { strength?: (n: number) => void }
      | undefined;
    charge?.strength?.(-90);
    const link = fg.d3Force("link") as
      | { distance?: (n: number) => void }
      | undefined;
    link?.distance?.(72);
    fg.d3Force("collide", makeCollideForce(5));
    fg.d3ReheatSimulation();
    const t = window.setTimeout(() => {
      fg.zoomToFit(420, 40);
    }, 700);
    return () => window.clearTimeout(t);
  }, [data]);

  const paintNode = useCallback(
    (node: FgNode, ctx: CanvasRenderingContext2D, globalScale: number) => {
      if (node.x == null || node.y == null) return;
      const r = nodeRadius(node);
      const lit = nodeLit.current.get(node.id) ?? ALPHA_LIT;
      const glow = nodeGlow.current.get(node.id) ?? 0;
      const selected =
        !!node.categoryId && node.categoryId === selectedCategoryId;
      const focus = focusRef.current;
      const hovered = hoverRef.current === node.id;

      ctx.save();
      ctx.globalAlpha = lit;

      if (glow > 0.02 || selected) {
        const g = Math.max(glow, selected ? 0.85 : 0);
        ctx.beginPath();
        ctx.arc(node.x, node.y, r + 5 + g * 3, 0, Math.PI * 2);
        ctx.fillStyle = `rgba(61, 190, 163,${0.06 + g * 0.14})`;
        ctx.fill();
      }

      ctx.beginPath();
      ctx.arc(node.x, node.y, r, 0, Math.PI * 2);
      ctx.fillStyle = node.color;
      ctx.fill();
      ctx.beginPath();
      ctx.arc(node.x, node.y, r * 0.35, 0, Math.PI * 2);
      ctx.fillStyle = "rgba(255,255,255,0.45)";
      ctx.fill();
      ctx.beginPath();
      ctx.arc(node.x, node.y, r, 0, Math.PI * 2);
      ctx.strokeStyle = "rgba(8, 14, 22, 0.45)";
      ctx.lineWidth = (node.kind === "collection" ? 2.1 : 1.2) / globalScale;
      ctx.stroke();

      if (glow > 0.02 || selected) {
        const g = Math.max(glow, selected ? 0.9 : 0);
        ctx.beginPath();
        ctx.arc(node.x, node.y, r + 1.5 + g * 1.6, 0, Math.PI * 2);
        ctx.strokeStyle = `rgba(126, 224, 200,${0.2 + g * 0.4})`;
        ctx.lineWidth = (1.1 + g * 0.5) / globalScale;
        ctx.stroke();
      }

      if (
        node.kind === "collection" ||
        hovered ||
        focus === node.id ||
        selected ||
        glow > 0.35 ||
        lit > 0.6
      ) {
        const basePx = node.kind === "collection" ? 13 : 11;
        const fontSize = Math.max(9 / globalScale, basePx / globalScale);
        ctx.font = `${node.kind === "collection" ? 650 : 500} ${fontSize}px "IBM Plex Sans", "PingFang SC", sans-serif`;
        ctx.textAlign = "center";
        ctx.textBaseline = "top";
        ctx.fillStyle = `rgba(232, 238, 244,${Math.min(0.92, 0.25 + lit * 0.68)})`;
        ctx.fillText(node.label, node.x, node.y + r + 3 / globalScale);

        if (node.sublabel && node.kind === "device" && (selected || focus === node.id || hovered)) {
          const sub = Math.max(8 / globalScale, 9 / globalScale);
          ctx.font = `400 ${sub}px "IBM Plex Mono", monospace`;
          ctx.fillStyle = `rgba(139, 154, 171,${0.55 + lit * 0.35})`;
          ctx.fillText(
            node.sublabel,
            node.x,
            node.y + r + 3 / globalScale + fontSize + 2 / globalScale,
          );
        }
      }

      ctx.restore();
    },
    [selectedCategoryId],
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
      ctx.strokeStyle = `rgba(160, 190, 220,${lerp(0.08, 0.42, lit)})`;
      ctx.lineWidth = lerp(0.55, 1.4, lit) / globalScale;
      ctx.stroke();
      ctx.restore();
    },
    [],
  );

  const paintHit = useCallback(
    (node: FgNode, color: string, ctx: CanvasRenderingContext2D) => {
      if (node.x == null || node.y == null) return;
      ctx.beginPath();
      ctx.arc(node.x, node.y, hitRadius(node), 0, Math.PI * 2);
      ctx.fillStyle = color;
      ctx.fill();
    },
    [],
  );

  return (
    <div
      className="plib-graph"
      ref={wrapRef}
      onPointerDownCapture={() => {
        dragStarted.current = false;
        didDrag.current = false;
      }}
    >
      {!data ? (
        <p className="plib-graph-hint">点左侧馆名打开该类图谱</p>
      ) : (
        <>
          <div className="plib-graph-caption">{data.title} · 设备图谱</div>
          <ForceGraph2D
            ref={fgRef}
            width={dims.w}
            height={dims.h}
            graphData={graphData as never}
            backgroundColor={GRAPH_BG}
            onRenderFramePre={paintSky}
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
            cooldownTicks={140}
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
              if (prev && prev !== focusRef.current) {
                nodeGlow.current.set(prev, 0);
              }
              if (id) nodeGlow.current.set(id, 1);
            }}
            onNodeClick={(node) => {
              if (!node || didDrag.current) return;
              const n = node as FgNode;
              applyFocus(n.id);
              if (n.kind === "device" && n.promptId && n.categoryId) {
                onSelectDevice(n.promptId, n.categoryId);
              }
            }}
            onBackgroundClick={() => applyFocus(null)}
          />
          <div className="plib-graph-foot">滚轮缩放 · 拖节点避让 · 拖空白平移 · 点击聚焦</div>
          <div className="plib-graph-tools">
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
        </>
      )}
    </div>
  );
}
