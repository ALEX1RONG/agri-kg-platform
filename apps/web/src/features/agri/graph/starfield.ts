// Purpose: deep-space starfield under force-graph — async personal twinkles.
// Module: apps.web.features.agri.graph
// Public: makeStarfield, paintStarfield

export type Star = {
  x: number;
  y: number;
  size: number;
  base: number;
  peak: number;
  phase: number;
  period: number;
  flash: number;
};

/** Deterministic pseudo-random in [0,1) from integer seed. */
function hash01(n: number): number {
  const x = Math.sin(n * 127.1 + 311.7) * 43758.5453;
  return x - Math.floor(x);
}

/** Build a fixed star catalogue in normalized [0,1] space. */
export function makeStarfield(count = 220): Star[] {
  const stars: Star[] = [];
  for (let i = 0; i < count; i += 1) {
    const a = hash01(i * 3 + 1);
    const b = hash01(i * 5 + 2);
    const c = hash01(i * 7 + 3);
    const period = 1.8 + hash01(i * 13 + 5) * 11;
    const steady = hash01(i * 19 + 9) > 0.58;
    stars.push({
      x: a,
      y: b,
      size: c > 0.94 ? 1.8 : c > 0.75 ? 1.15 : 0.7,
      base: 0.12 + c * 0.28,
      peak: steady ? 0.1 + c * 0.15 : 0.28 + c * 0.45,
      phase: hash01(i * 11 + 4) * period,
      period,
      flash: steady ? 0.05 + hash01(i * 23 + 8) * 0.07 : 0.08 + hash01(i * 23 + 8) * 0.18,
    });
  }
  return stars;
}

function starAlpha(s: Star, t: number): number {
  const u = ((t + s.phase) % s.period) / s.period;
  if (u < s.flash) {
    const flare = Math.sin((u / s.flash) * Math.PI);
    return Math.min(1, s.base + s.peak * flare * flare);
  }
  return s.base * (0.85 + 0.15 * Math.sin(t * 0.09 + s.phase));
}

/**
 * Full-canvas deep void + nebula + independently twinkling stars.
 * Invoke from onRenderFramePre after force-graph clears.
 */
export function paintStarfield(
  ctx: CanvasRenderingContext2D,
  stars: Star[],
  timeSec = performance.now() / 1000,
): void {
  const width = ctx.canvas.width;
  const height = ctx.canvas.height;
  if (width <= 0 || height <= 0) return;

  const cssW = ctx.canvas.clientWidth || width;
  const dpr = width / Math.max(cssW, 1);

  ctx.save();
  ctx.setTransform(1, 0, 0, 1, 0, 0);

  const cx = width * 0.5;
  const cy = height * 0.42;
  const r = Math.hypot(width, height) * 0.72;
  const voidGrad = ctx.createRadialGradient(cx, cy, r * 0.05, cx, cy, r);
  voidGrad.addColorStop(0, "#101a2e");
  voidGrad.addColorStop(0.28, "#0a1222");
  voidGrad.addColorStop(0.55, "#050a14");
  voidGrad.addColorStop(0.82, "#02050c");
  voidGrad.addColorStop(1, "#010207");
  ctx.fillStyle = voidGrad;
  ctx.fillRect(0, 0, width, height);

  const mistA = ctx.createRadialGradient(
    width * 0.7, height * 0.25, 0,
    width * 0.7, height * 0.25, width * 0.55,
  );
  mistA.addColorStop(0, "rgba(55, 85, 140, 0.14)");
  mistA.addColorStop(0.55, "rgba(40, 70, 120, 0.05)");
  mistA.addColorStop(1, "rgba(40, 70, 120, 0)");
  ctx.fillStyle = mistA;
  ctx.fillRect(0, 0, width, height);

  const mistB = ctx.createRadialGradient(
    width * 0.2, height * 0.75, 0,
    width * 0.2, height * 0.75, width * 0.5,
  );
  mistB.addColorStop(0, "rgba(35, 100, 110, 0.1)");
  mistB.addColorStop(0.6, "rgba(30, 80, 95, 0.04)");
  mistB.addColorStop(1, "rgba(30, 90, 100, 0)");
  ctx.fillStyle = mistB;
  ctx.fillRect(0, 0, width, height);

  const mistC = ctx.createRadialGradient(
    width * 0.85, height * 0.8, 0,
    width * 0.85, height * 0.8, width * 0.35,
  );
  mistC.addColorStop(0, "rgba(60, 50, 100, 0.07)");
  mistC.addColorStop(1, "rgba(60, 50, 100, 0)");
  ctx.fillStyle = mistC;
  ctx.fillRect(0, 0, width, height);

  const reduced =
    typeof window !== "undefined" &&
    typeof window.matchMedia === "function" &&
    window.matchMedia("(prefers-reduced-motion: reduce)").matches;

  for (const s of stars) {
    const px = s.x * width;
    const py = s.y * height;
    const radius = s.size * dpr;
    const a = reduced ? s.base + s.peak * 0.2 : starAlpha(s, timeSec);
    ctx.fillStyle = `rgba(220, 230, 255, ${a})`;
    ctx.beginPath();
    ctx.arc(px, py, radius, 0, Math.PI * 2);
    ctx.fill();
  }

  // Occasional brighter cores — only when that star is flaring
  for (let i = 0; i < 18; i += 1) {
    const s = stars[(i * 13) % stars.length];
    if (!s) continue;
    const a = reduced ? s.base : starAlpha(s, timeSec);
    if (a < s.base + s.peak * 0.45) continue;
    ctx.fillStyle = `rgba(255, 255, 255, ${Math.min(0.95, a * 0.9)})`;
    ctx.beginPath();
    ctx.arc(s.x * width, s.y * height, (s.size + 0.35) * dpr, 0, Math.PI * 2);
    ctx.fill();
  }

  ctx.restore();
}
