// Purpose: React agri knowledge-graph dashboard — browse graph + scenario match.
// Module: apps.web.pages
// Public: AgriDashboardPage

import { useCallback, useEffect, useState } from "react";
import { Link } from "react-router-dom";
import {
  getGraph,
  getMatchOptions,
  getOverview,
  runScenarioMatch,
} from "../features/agri/api/client";
import type {
  GraphPayload,
  MatchOptions,
  OverviewPayload,
  ScenarioMatchResult,
} from "../features/agri/api/types";
import { AgriGraph2D } from "../features/agri/graph/AgriGraph2D";
import { AgriMatchForm, type EnvMetrics } from "../features/agri/panels/AgriMatchForm";
import { AgriLeftPanel, AgriRightPanel } from "../features/agri/panels/AgriPanels";
import "../features/agri/agri.css";

const DEFAULT_ENV: EnvMetrics = {
  soil_moisture: "22.5",
  soil_temp: "26.8",
  soil_ph: "6.5",
};

function numOrNull(raw: string): number | null {
  if (raw.trim() === "") return null;
  const n = Number(raw);
  return Number.isNaN(n) ? null : n;
}

export function AgriDashboardPage() {
  const [overview, setOverview] = useState<OverviewPayload | null>(null);
  const [graph, setGraph] = useState<GraphPayload | null>(null);
  const [options, setOptions] = useState<MatchOptions | null>(null);
  const [rootId, setRootId] = useState("ALL");
  const [cropId, setCropId] = useState("CORN_GRAIN");
  const [stageCode, setStageCode] = useState("VT");
  const [env, setEnv] = useState<EnvMetrics>(DEFAULT_ENV);
  const [matchResult, setMatchResult] = useState<ScenarioMatchResult | null>(null);
  const [matching, setMatching] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);

  const refresh = useCallback(async (nextRoot = rootId) => {
    setLoading(true);
    setError(null);
    try {
      const [ov, opts, g] = await Promise.all([
        getOverview(),
        getMatchOptions(),
        getGraph(nextRoot),
      ]);
      setOverview(ov);
      setOptions(opts);
      const scoped =
        nextRoot === "ALL"
          ? opts.seeds
          : opts.seeds.filter(
              (s) => !s.parent_crop_id || s.parent_crop_id === nextRoot,
            );
      if (scoped.length) {
        const seed = scoped.find((s) => s.crop_id === cropId) ?? scoped[0];
        setCropId(seed.crop_id);
        const stageOk = seed.stages.some((s) => s.stage_code === stageCode);
        if (!stageOk && seed.stages[0]) setStageCode(seed.stages[0].stage_code);
      }
      if (g.error) throw new Error(String(g.error));
      setGraph(g);
    } catch (e) {
      setError(e instanceof Error ? e.message : "load failed");
    } finally {
      setLoading(false);
    }
  }, [cropId, rootId, stageCode]);

  useEffect(() => {
    void refresh("ALL");
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const onMatch = async () => {
    const seed = options?.seeds.find((s) => s.crop_id === cropId);
    const needsMoisture = seed?.has_standard === true;
    const moisture = numOrNull(env.soil_moisture);
    if (!cropId || !stageCode) {
      setMatchResult({
        fits: false,
        status: "NO_MATCH",
        summary: "请选择种子与阶段",
        tasks: [],
      });
      return;
    }
    if (needsMoisture && moisture == null) {
      setMatchResult({
        fits: false,
        status: "NO_MATCH",
        summary: "请填写有效的土壤湿度",
        tasks: [],
      });
      return;
    }
    setMatching(true);
    try {
      const res = await runScenarioMatch({
        crop_id: cropId,
        stage_code: stageCode,
        soil_moisture: moisture ?? undefined,
        soil_temp: numOrNull(env.soil_temp),
        soil_ph: numOrNull(env.soil_ph),
        irrigation_type: 1,
      });
      setMatchResult(res);
    } catch (e) {
      setMatchResult({
        fits: false,
        status: "NO_MATCH",
        summary: e instanceof Error ? e.message : "match failed",
        tasks: [],
      });
    } finally {
      setMatching(false);
    }
  };

  return (
    <div className="agri-page">
      <header className="n17-page-header agri-header">
        <div className="n17-page-brand agri-brand">
          <h1>农业知识图谱</h1>
          <p>查看作物知识结构，校核环境是否满足当前生长阶段</p>
        </div>
        <nav className="n17-page-nav agri-nav">
          <Link to="/" viewTransition>
            n17 首页
          </Link>
        </nav>
      </header>

      <AgriMatchForm
        options={options}
        rootId={rootId}
        cropId={cropId}
        stageCode={stageCode}
        env={env}
        matching={matching}
        onRootChange={(id) => {
          setRootId(id);
          void refresh(id);
        }}
        onCropChange={(id) => {
          setCropId(id);
          const seed = options?.seeds.find((s) => s.crop_id === id);
          if (seed?.stages[0]) setStageCode(seed.stages[0].stage_code);
          setMatchResult(null);
        }}
        onStageChange={(id) => {
          setStageCode(id);
          setMatchResult(null);
        }}
        onEnvChange={setEnv}
        onMatch={() => void onMatch()}
      />

      {error ? <p className="agri-error">{error}</p> : null}
      {loading && !graph ? <p className="agri-loading">加载图谱中…</p> : null}

      <main className="agri-main">
        <AgriLeftPanel overview={overview} graph={graph} />
        <AgriGraph2D data={graph} />
        <AgriRightPanel result={matchResult} pending={matching} />
      </main>
    </div>
  );
}
