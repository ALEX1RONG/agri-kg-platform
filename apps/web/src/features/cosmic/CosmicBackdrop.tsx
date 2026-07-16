// Purpose: shared sparse cosmic backdrop — independent twinkles + rare meteors.
// Module: apps.web.features.cosmic
// Public: CosmicBackdrop

import { useEffect, useRef } from "react";
import "./cosmic.css";

type Star = {
  x: number;
  y: number;
  size: number;
  /** Seconds offset into personal cycle */
  phase: number;
  /** Full cycle length (s) — wide spread so flashes never sync */
  period: number;
  /** Fraction of cycle spent in a bright flare */
  flash: number;
  /** Dim resting alpha */
  base: number;
  /** Extra alpha at flare peak */
  peak: number;
  /** Steady stars barely flash */
  steady: boolean;
};

type Meteor = {
  x: number;
  y: number;
  vx: number;
  vy: number;
  life: number;
  maxLife: number;
  len: number;
};

function hash01(n: number): number {
  const x = Math.sin(n * 127.1 + 311.7) * 43758.5453;
  return x - Math.floor(x);
}

function makeStars(count: number, w: number, h: number): Star[] {
  const stars: Star[] = [];
  for (let i = 0; i < count; i += 1) {
    const steady = hash01(i * 19 + 9) > 0.62;
    // Periods 1.6s … 12s — sparse & non-commensurate
    const period = 1.6 + hash01(i * 13 + 5) * 10.4;
    stars.push({
      x: hash01(i * 3 + 1) * w,
      y: hash01(i * 5 + 2) * h,
      size: hash01(i * 7 + 3) > 0.82 ? 1.4 : 0.7,
      phase: hash01(i * 11 + 4) * period,
      period,
      flash: steady ? 0.04 + hash01(i * 23 + 8) * 0.06 : 0.09 + hash01(i * 23 + 8) * 0.16,
      base: 0.1 + hash01(i * 17 + 6) * 0.22,
      peak: steady ? 0.12 + hash01(i * 29 + 10) * 0.18 : 0.35 + hash01(i * 29 + 10) * 0.5,
      steady,
    });
  }
  return stars;
}

/** Asymmetric twinkle: mostly dim, brief personal flare — not global sine chorus. */
function starAlpha(s: Star, t: number): number {
  const u = ((t + s.phase) % s.period) / s.period;
  if (u < s.flash) {
    const flare = Math.sin((u / s.flash) * Math.PI);
    return Math.min(1, s.base + s.peak * flare * flare);
  }
  // Tiny unrelated drift so dead stars aren't frozen flat
  const drift = 0.88 + 0.12 * Math.sin(t * (0.07 + s.period * 0.01) + s.phase);
  return s.base * drift;
}

function spawnMeteor(w: number, h: number): Meteor {
  const fromTop = Math.random() > 0.45;
  const x = fromTop ? w * (0.15 + Math.random() * 0.7) : -20;
  const y = fromTop ? -20 : h * (0.05 + Math.random() * 0.45);
  const speed = 220 + Math.random() * 180;
  const ang = Math.PI * 0.18 + Math.random() * 0.22;
  return {
    x,
    y,
    vx: Math.cos(ang) * speed,
    vy: Math.sin(ang) * speed,
    life: 0,
    maxLife: 0.75 + Math.random() * 0.55,
    len: 55 + Math.random() * 70,
  };
}

export function CosmicBackdrop() {
  const canvasRef = useRef<HTMLCanvasElement>(null);

  useEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas) return undefined;
    const ctx = canvas.getContext("2d");
    if (!ctx) return undefined;

    const reduced =
      typeof window.matchMedia === "function" &&
      window.matchMedia("(prefers-reduced-motion: reduce)").matches;

    let w = 0;
    let h = 0;
    let dpr = 1;
    let stars: Star[] = [];
    let meteor: Meteor | null = null;
    let nextMeteorAt = performance.now() + 3500 + Math.random() * 5000;
    let raf = 0;
    let last = performance.now();

    const resize = () => {
      dpr = Math.min(window.devicePixelRatio || 1, 2);
      w = window.innerWidth;
      h = window.innerHeight;
      canvas.width = Math.floor(w * dpr);
      canvas.height = Math.floor(h * dpr);
      canvas.style.width = `${w}px`;
      canvas.style.height = `${h}px`;
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      const count = Math.max(28, Math.min(48, Math.round((w * h) / 42000)));
      stars = makeStars(count, w, h);
    };

    const paintDepth = () => {
      const g = ctx.createRadialGradient(
        w * 0.5,
        h * 0.38,
        0,
        w * 0.5,
        h * 0.38,
        Math.hypot(w, h) * 0.68,
      );
      g.addColorStop(0, "#101a2c");
      g.addColorStop(0.35, "#090f1a");
      g.addColorStop(0.7, "#05080f");
      g.addColorStop(1, "#02040a");
      ctx.fillStyle = g;
      ctx.fillRect(0, 0, w, h);

      const mist = ctx.createRadialGradient(
        w * 0.78,
        h * 0.18,
        0,
        w * 0.78,
        h * 0.18,
        w * 0.55,
      );
      mist.addColorStop(0, "rgba(50, 85, 130, 0.1)");
      mist.addColorStop(1, "rgba(50, 85, 130, 0)");
      ctx.fillStyle = mist;
      ctx.fillRect(0, 0, w, h);

      const mistB = ctx.createRadialGradient(
        w * 0.12,
        h * 0.82,
        0,
        w * 0.12,
        h * 0.82,
        w * 0.45,
      );
      mistB.addColorStop(0, "rgba(30, 95, 100, 0.07)");
      mistB.addColorStop(1, "rgba(30, 95, 100, 0)");
      ctx.fillStyle = mistB;
      ctx.fillRect(0, 0, w, h);
    };

    const frame = (now: number) => {
      const dt = Math.min(0.05, (now - last) / 1000);
      last = now;
      paintDepth();

      const t = now / 1000;
      for (const s of stars) {
        const a = reduced ? s.base + s.peak * 0.25 : starAlpha(s, t);
        ctx.beginPath();
        ctx.fillStyle = `rgba(220, 230, 255, ${a})`;
        ctx.arc(s.x, s.y, s.size, 0, Math.PI * 2);
        ctx.fill();
      }

      if (!reduced) {
        if (!meteor && now >= nextMeteorAt) {
          meteor = spawnMeteor(w, h);
        }
        if (meteor) {
          meteor.life += dt;
          meteor.x += meteor.vx * dt;
          meteor.y += meteor.vy * dt;
          const fade = Math.max(0, 1 - meteor.life / meteor.maxLife);
          const nx = meteor.vx / Math.hypot(meteor.vx, meteor.vy);
          const ny = meteor.vy / Math.hypot(meteor.vx, meteor.vy);
          const ex = meteor.x - nx * meteor.len;
          const ey = meteor.y - ny * meteor.len;
          const trail = ctx.createLinearGradient(ex, ey, meteor.x, meteor.y);
          trail.addColorStop(0, "rgba(200, 220, 255, 0)");
          trail.addColorStop(0.65, `rgba(200, 220, 255, ${0.18 * fade})`);
          trail.addColorStop(1, `rgba(255, 255, 255, ${0.55 * fade})`);
          ctx.strokeStyle = trail;
          ctx.lineWidth = 1.35;
          ctx.beginPath();
          ctx.moveTo(ex, ey);
          ctx.lineTo(meteor.x, meteor.y);
          ctx.stroke();
          ctx.beginPath();
          ctx.fillStyle = `rgba(255, 255, 255, ${0.7 * fade})`;
          ctx.arc(meteor.x, meteor.y, 1.4, 0, Math.PI * 2);
          ctx.fill();

          if (
            meteor.life >= meteor.maxLife ||
            meteor.x > w + 40 ||
            meteor.y > h + 40
          ) {
            meteor = null;
            nextMeteorAt = now + 6000 + Math.random() * 10000;
          }
        }
      }

      raf = requestAnimationFrame(frame);
    };

    resize();
    window.addEventListener("resize", resize);
    raf = requestAnimationFrame(frame);
    return () => {
      cancelAnimationFrame(raf);
      window.removeEventListener("resize", resize);
    };
  }, []);

  return (
    <canvas
      ref={canvasRef}
      className="cosmic-backdrop"
      aria-hidden
    />
  );
}
