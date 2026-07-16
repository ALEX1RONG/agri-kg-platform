// Purpose: cinematic 3D knowledge graph — volumetric meshes, lights, camera rigs.
// Module: apps.agri-kg.static
// Public: loaded by dashboard.html

const ADMINER_PORT = "18081";
const USE_LABELS = { CORN_GRAIN: "籽粒", CORN_SILAGE: "青贮", CORN_FRESH: "鲜食" };

const NODE_COLOR = {
  crop: "#22c55e",
  use: "#2dd4bf",
  mgmt_stage: "#60a5fa",
  moisture_stage: "#818cf8",
  task: "#94a3b8",
  NORM: "#64748b",
  ADVICE: "#fbbf24",
  ALERT: "#f87171",
};

/** Hierarchy depth bias for cinematic parallax (Z layers) */
const LEVEL = {
  crop: 0,
  use: 1,
  mgmt_stage: 2,
  moisture_stage: 3,
  task: 3,
  NORM: 4,
  ADVICE: 4,
  ALERT: 4,
};

const MESH_SIZE = {
  crop: 14,
  use: 9,
  mgmt_stage: 5.5,
  moisture_stage: 4.5,
  task: 2.4,
  NORM: 2.2,
  ADVICE: 2.6,
  ALERT: 3,
};

let graph = null;
let graphSnapshot = { nodes: [], links: [] };
let overview = { graph_views: [], plots: [] };
let focusId = null;
let cinemaTimer = null;
let userDriving = false;
let cinemaAngle = 0;

document.getElementById("adminer-link").href =
  `${location.protocol}//${location.hostname}:${ADMINER_PORT}`;

async function api(path) {
  const r = await fetch(path);
  if (!r.ok) throw new Error(await r.text());
  return r.json();
}

function shortLabel(raw, group) {
  const text = String(raw || "").replace(/\n/g, " ").trim();
  if (group === "task" && text.length > 8) return `${text.slice(0, 7)}…`;
  if (text.length > 16) return `${text.slice(0, 15)}…`;
  return text;
}

function hexColor(hex) {
  return new THREE.Color(hex);
}

function makeGeometry(group, size) {
  switch (group) {
    case "crop":
      return new THREE.BoxGeometry(size * 1.35, size * 0.85, size * 1.35);
    case "use":
      return new THREE.OctahedronGeometry(size * 0.85, 0);
    case "mgmt_stage":
    case "moisture_stage":
      return new THREE.IcosahedronGeometry(size * 0.72, 1);
    case "ALERT":
      return new THREE.TetrahedronGeometry(size * 0.9, 0);
    case "ADVICE":
      return new THREE.DodecahedronGeometry(size * 0.55, 0);
    default:
      return new THREE.SphereGeometry(size * 0.55, 24, 18);
  }
}

function makeNodeObject(node) {
  const size = MESH_SIZE[node.group] ?? 4;
  const color = hexColor(node.color);
  const geo = makeGeometry(node.group, size);
  const mat = new THREE.MeshPhysicalMaterial({
    color,
    metalness: 0.35,
    roughness: 0.28,
    clearcoat: 0.55,
    clearcoatRoughness: 0.25,
    emissive: color.clone().multiplyScalar(0.22),
    transparent: true,
    opacity: 0.96,
  });
  const mesh = new THREE.Mesh(geo, mat);
  mesh.castShadow = true;
  mesh.receiveShadow = true;

  // Soft halo for depth cue
  const halo = new THREE.Mesh(
    new THREE.SphereGeometry(size * 1.15, 16, 12),
    new THREE.MeshBasicMaterial({
      color,
      transparent: true,
      opacity: 0.1,
      depthWrite: false,
    }),
  );
  mesh.add(halo);

  // Billboard label
  const canvas = document.createElement("canvas");
  const ctx = canvas.getContext("2d");
  canvas.width = 256;
  canvas.height = 64;
  ctx.clearRect(0, 0, 256, 64);
  ctx.fillStyle = "rgba(8,12,20,0.72)";
  ctx.fillRect(8, 12, 240, 40);
  ctx.fillStyle = "#e8edf5";
  ctx.font = "600 22px PingFang SC, sans-serif";
  ctx.textAlign = "center";
  ctx.textBaseline = "middle";
  ctx.fillText(node.name, 128, 32);
  const tex = new THREE.CanvasTexture(canvas);
  tex.colorSpace = THREE.SRGBColorSpace;
  const sprite = new THREE.Sprite(
    new THREE.SpriteMaterial({ map: tex, transparent: true, depthTest: false }),
  );
  sprite.scale.set(size * 2.4, size * 0.6, 1);
  sprite.position.y = size * 1.2;
  mesh.add(sprite);

  return mesh;
}

function toGraphData(data) {
  const nodes = data.nodes.map((n, idx) => {
    const level = LEVEL[n.group] ?? 2;
    // Seed in depth layers so Z is readable like a film set
    const ring = level + 1;
    const ang = (idx / Math.max(data.nodes.length, 1)) * Math.PI * 2;
    return {
      id: n.id,
      name: shortLabel(n.label, n.group),
      fullLabel: n.label,
      title: n.title || n.label,
      group: n.group,
      level,
      color: NODE_COLOR[n.group] || "#64748b",
      fx: undefined,
      fy: undefined,
      fz: undefined,
      x: Math.cos(ang) * ring * 28,
      y: (2 - level) * 18 + (Math.random() - 0.5) * 8,
      z: Math.sin(ang) * ring * 28 + level * 22,
    };
  });

  const links = data.edges.map((e, i) => ({
    id: e.id || `e-${i}`,
    source: e.from,
    target: e.to,
    label: e.label || "",
  }));

  return { nodes, links };
}

function neighborIds(nodeId) {
  const active = new Set([nodeId]);
  graphSnapshot.links.forEach((l) => {
    const s = typeof l.source === "object" ? l.source.id : l.source;
    const t = typeof l.target === "object" ? l.target.id : l.target;
    if (s === nodeId || t === nodeId) {
      active.add(s);
      active.add(t);
    }
  });
  return active;
}

function setMeshDim(obj, dim) {
  if (!obj) return;
  obj.traverse((child) => {
    if (child.isMesh && child.material && child.material.opacity !== undefined) {
      child.material.opacity = dim ? 0.12 : 0.96;
      child.material.needsUpdate = true;
    }
    if (child.isSprite && child.material) {
      child.material.opacity = dim ? 0.08 : 1;
    }
  });
}

function applyFocus(nodeId) {
  focusId = nodeId;
  const active = neighborIds(nodeId);
  const { nodes, links } = graph.graphData();
  nodes.forEach((n) => setMeshDim(n.__threeObj, !active.has(n.id)));
  graph
    .linkColor((l) => {
      const s = typeof l.source === "object" ? l.source.id : l.source;
      const t = typeof l.target === "object" ? l.target.id : l.target;
      const lit = active.has(s) && active.has(t) && (s === nodeId || t === nodeId);
      return lit ? "rgba(186,230,253,0.9)" : "rgba(30,41,59,0.12)";
    })
    .linkWidth((l) => {
      const s = typeof l.source === "object" ? l.source.id : l.source;
      const t = typeof l.target === "object" ? l.target.id : l.target;
      return s === nodeId || t === nodeId ? 2.4 : 0.25;
    });
}

function resetFocus() {
  focusId = null;
  const { nodes } = graph?.graphData() || { nodes: [] };
  nodes.forEach((n) => setMeshDim(n.__threeObj, false));
  graph
    ?.linkColor(() => "rgba(125,145,170,0.45)")
    .linkWidth((l) => (l.label === "→" ? 0.45 : 1.1));
}

function stopCinema() {
  userDriving = true;
  if (cinemaTimer) {
    cancelAnimationFrame(cinemaTimer);
    cinemaTimer = null;
  }
}

function startCinema() {
  userDriving = false;
  const tick = () => {
    if (userDriving || !graph) return;
    cinemaAngle += 0.0032;
    const data = graph.graphData();
    const n = data.nodes.length || 1;
    const radius = 160 + Math.min(n, 80) * 1.2;
    const elev = 55 + Math.sin(cinemaAngle * 0.7) * 28;
    graph.cameraPosition(
      {
        x: Math.cos(cinemaAngle) * radius,
        y: elev,
        z: Math.sin(cinemaAngle) * radius,
      },
      { x: 0, y: 8, z: 0 },
      0,
    );
    cinemaTimer = requestAnimationFrame(tick);
  };
  cinemaTimer = requestAnimationFrame(tick);
}

function shot(kind) {
  stopCinema();
  if (!graph) return;
  const look = { x: 0, y: 10, z: 0 };
  const map = {
    orbit: () => {
      userDriving = false;
      startCinema();
    },
    crane: () => graph.cameraPosition({ x: 40, y: 210, z: 40 }, look, 1200),
    dutch: () => graph.cameraPosition({ x: 190, y: 35, z: 40 }, look, 1100),
    close: () => {
      const node = graph.graphData().nodes.find((n) => n.group === "crop")
        || graph.graphData().nodes[0];
      if (!node) return;
      graph.cameraPosition(
        { x: node.x + 36, y: node.y + 18, z: node.z + 42 },
        node,
        900,
      );
      applyFocus(node.id);
    },
  };
  map[kind]?.();
}

function wireSceneLighting(g) {
  const scene = g.scene();
  // Replace default light stack for sculpted volumes
  scene.fog = new THREE.FogExp2(0x070b12, 0.0045);

  const hemi = new THREE.HemisphereLight(0xb8d4ff, 0x1a2a20, 0.85);
  const key = new THREE.DirectionalLight(0xfff1d6, 1.35);
  key.position.set(80, 120, 60);
  key.castShadow = true;
  const rim = new THREE.DirectionalLight(0x6ee7b7, 0.55);
  rim.position.set(-90, 40, -70);
  const fill = new THREE.PointLight(0x60a5fa, 0.9, 420);
  fill.position.set(0, 40, 0);
  scene.add(hemi, key, rim, fill);

  const floor = new THREE.Mesh(
    new THREE.CircleGeometry(260, 64),
    new THREE.MeshStandardMaterial({
      color: 0x0c1420,
      metalness: 0.2,
      roughness: 0.9,
      transparent: true,
      opacity: 0.55,
    }),
  );
  floor.rotation.x = -Math.PI / 2;
  floor.position.y = -55;
  floor.receiveShadow = true;
  scene.add(floor);

  g.renderer().shadowMap.enabled = true;
}

function ensureGraph() {
  if (graph) return graph;
  const el = document.getElementById("graph");
  graph = ForceGraph3D()(el)
    .backgroundColor("#070b12")
    .showNavInfo(false)
    .nodeThreeObject((node) => makeNodeObject(node))
    .nodeThreeObjectExtend(false)
    .nodeLabel((n) => `${n.fullLabel || n.name}<br/><small>${n.group}</small>`)
    .linkColor(() => "rgba(125,145,170,0.45)")
    .linkWidth((l) => (l.label === "→" ? 0.45 : 1.1))
    .linkOpacity(0.7)
    .linkDirectionalArrowLength(3.5)
    .linkDirectionalArrowRelPos(1)
    .linkDirectionalParticles(2)
    .linkDirectionalParticleWidth(0.9)
    .linkDirectionalParticleSpeed(0.004)
    .onNodeClick((node) => {
      stopCinema();
      if (!node) return;
      if (focusId === node.id) {
        resetFocus();
        return;
      }
      applyFocus(node.id);
      graph.cameraPosition(
        {
          x: node.x + 45,
          y: node.y + 22,
          z: node.z + 55,
        },
        node,
        850,
      );
    })
    .onBackgroundClick(() => {
      resetFocus();
    })
    .onNodeDrag(() => stopCinema())
    .onEngineTick(() => {
      // Keep hierarchical Z preference soft-alive
      const { nodes } = graph.graphData();
      nodes.forEach((n) => {
        if (n.vz === undefined) return;
        n.vz += ((n.level || 0) * 18 - (n.z || 0)) * 0.01;
      });
    });

  graph.d3Force("charge")?.strength(-140);
  graph.d3Force("link")?.distance(52).strength(0.65);
  graph.d3Force("center")?.strength(0.35);

  wireSceneLighting(graph);

  // Pause cinematic orbit when user orbits/zooms via controls
  const controls = graph.controls();
  controls.addEventListener("start", stopCinema);

  return graph;
}

function renderGraph(data) {
  const g = ensureGraph();
  const packed = toGraphData(data);
  graphSnapshot = packed;
  resetFocus();
  g.graphData(packed);
  setTimeout(() => {
    g.zoomToFit(900, 70);
    startCinema();
  }, 1100);

  renderStats(data.stats);
  const tbody = document.querySelector("#rules-table tbody");
  tbody.innerHTML = "";
  data.nodes
    .filter((n) => ["NORM", "ADVICE", "ALERT"].includes(n.group))
    .forEach((n) => {
      const tr = document.createElement("tr");
      tr.innerHTML = `<td><span class="badge badge-${n.group}">${n.group}</span></td>
        <td>${(n.label || "").split("\n")[0]}</td>
        <td>${(n.title || n.label || "").split("\n")[0]}</td>`;
      tbody.appendChild(tr);
    });
}

function buildGraphSelect(views) {
  const sel = document.getElementById("graph-select");
  const crop = views.find((v) => v.node_id === "CORN");
  const uses = views.filter((v) => v.node_type === "use");
  let html = `<option value="CORN">${crop ? `${crop.node_name} · 全貌` : "玉米 · 全貌"}</option>`;
  if (uses.length) {
    html += `<optgroup label="玉米">`;
    uses.forEach((u) => {
      html += `<option value="${u.node_id}">${u.node_name}</option>`;
    });
    html += `</optgroup>`;
  }
  sel.innerHTML = html;
}

function renderStats(stats) {
  document.getElementById("stats").innerHTML = `
    <div class="stat"><b>${stats.uses ?? 0}</b><span>用途</span></div>
    <div class="stat"><b>${stats.mgmt_stages ?? 0}</b><span>S0-S5</span></div>
    <div class="stat"><b>${stats.moisture_stages ?? 0}</b><span>监测子阶段</span></div>
    <div class="stat"><b>${stats.tasks ?? 0}</b><span>农事任务</span></div>
    <div class="stat"><b>${stats.rules ?? 0}</b><span>匹配规则</span></div>
  `;
}

function showPlotMetrics(plot) {
  if (!plot) return;
  document.getElementById("metrics").innerHTML = `
    <div class="metric"><span>地块</span><strong>${plot.plot_name || plot.plot_id}</strong></div>
    <div class="metric"><span>用途</span><strong>${USE_LABELS[plot.crop_id] || plot.crop_id}</strong></div>
    <div class="metric"><span>阶段</span><strong>${plot.current_stage || "-"}</strong></div>
    <div class="metric"><span>土壤湿度</span><strong>${plot.soil_moisture ?? "-"} %</strong></div>
    <div class="metric"><span>土壤温度</span><strong>${plot.soil_temp ?? "-"} °C</strong></div>
    <div class="metric"><span>观测时间</span><strong>${plot.observed_at ? new Date(plot.observed_at).toLocaleString("zh-CN") : "-"}</strong></div>
  `;
}

function renderOverview(data) {
  overview = data;
  buildGraphSelect(data.graph_views || []);
  document.getElementById("plot-select").innerHTML = (data.plots || [])
    .map((p) => `<option value="${p.plot_id}">${p.plot_name || p.plot_id}</option>`)
    .join("");
  document.querySelector("#catalog-table tbody").innerHTML = (data.catalog || [])
    .map(
      (c) =>
        `<tr><td>${USE_LABELS[c.crop_id] || c.crop_id}</td><td>${c.table_name}</td><td>${c.status}</td></tr>`,
    )
    .join("");
  document.querySelector("#decisions-table tbody").innerHTML = (data.recent_decisions || [])
    .map((d) => {
      const t = d.event_ts ? new Date(d.event_ts).toLocaleString("zh-CN") : "-";
      return `<tr><td>${t}</td><td><span class="badge badge-${d.event_type}">${d.event_type}</span></td><td>${d.plot_id}</td></tr>`;
    })
    .join("");
  showPlotMetrics(data.plots?.[0]);
}

async function loadGraph(rootId) {
  stopCinema();
  const data = await api(`/v1/graph/${encodeURIComponent(rootId)}`);
  if (data.error) throw new Error(JSON.stringify(data.error));
  renderGraph(data);
}

async function runMatch() {
  const plotId = document.getElementById("plot-select").value;
  const box = document.getElementById("match-result");
  box.textContent = "匹配中…";
  try {
    const res = await api(`/v1/advice/match/${encodeURIComponent(plotId)}`);
    const action = res.primary_action || {};
    const isAlert = (res.matched?.ALERT || []).length > 0;
    box.className = "result-box" + (isAlert ? " alert" : "");
    box.textContent = [
      `事件: ${res.event_id || "无"}`,
      `阶段: ${res.stage_code}`,
      `类型: ${isAlert ? "ALERT" : res.matched?.ADVICE?.length ? "ADVICE" : "NORM"}`,
      "",
      action.human_hint || res.llm_hint,
      "",
      "命中规则:",
      JSON.stringify(res.matched, null, 2),
    ].join("\n");
    await refreshOverview();
  } catch (e) {
    box.textContent = "错误: " + e.message;
  }
}

async function refreshOverview() {
  renderOverview(await api("/v1/overview"));
}

document.getElementById("btn-fit").addEventListener("click", () => {
  stopCinema();
  graph?.zoomToFit(700, 64);
  resetFocus();
});
document.getElementById("btn-zoom-in").addEventListener("click", () => {
  stopCinema();
  if (!graph) return;
  const p = graph.camera().position;
  graph.cameraPosition({ x: p.x * 0.7, y: p.y * 0.7, z: p.z * 0.7 }, undefined, 280);
});
document.getElementById("btn-zoom-out").addEventListener("click", () => {
  stopCinema();
  if (!graph) return;
  const p = graph.camera().position;
  graph.cameraPosition({ x: p.x * 1.4, y: p.y * 1.4, z: p.z * 1.4 }, undefined, 280);
});

document.getElementById("btn-shot-orbit")?.addEventListener("click", () => shot("orbit"));
document.getElementById("btn-shot-crane")?.addEventListener("click", () => shot("crane"));
document.getElementById("btn-shot-dutch")?.addEventListener("click", () => shot("dutch"));
document.getElementById("btn-shot-close")?.addEventListener("click", () => shot("close"));

window.addEventListener("resize", () => {
  const el = document.getElementById("graph");
  if (graph && el) {
    graph.width(el.clientWidth);
    graph.height(el.clientHeight);
  }
});

async function init() {
  await refreshOverview();
  const sel = document.getElementById("graph-select");
  await loadGraph(sel.value || "CORN");
  sel.addEventListener("change", (e) => loadGraph(e.target.value));
  document.getElementById("plot-select").addEventListener("change", (e) => {
    showPlotMetrics(overview.plots.find((p) => p.plot_id === e.target.value));
  });
  document.getElementById("btn-match").addEventListener("click", runMatch);
  document.getElementById("btn-refresh").addEventListener("click", async () => {
    await refreshOverview();
    await loadGraph(document.getElementById("graph-select").value || "CORN");
  });
}

init().catch((err) => {
  document.getElementById("match-result").textContent = "加载失败: " + err.message;
});
