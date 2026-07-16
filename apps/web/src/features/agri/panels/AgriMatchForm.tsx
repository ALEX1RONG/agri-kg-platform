// Purpose: compact match toolbar — graph root / seed / stage / env + run.
// Module: apps.web.features.agri
// Public: AgriMatchForm, EnvMetrics

import type { MatchOptions, SeedOption } from "../api/types";

export type EnvMetrics = {
  soil_moisture: string;
  soil_temp: string;
  soil_ph: string;
};

type Props = {
  options: MatchOptions | null;
  rootId: string;
  cropId: string;
  stageCode: string;
  env: EnvMetrics;
  matching?: boolean;
  onRootChange: (id: string) => void;
  onCropChange: (id: string) => void;
  onStageChange: (id: string) => void;
  onEnvChange: (next: EnvMetrics) => void;
  onMatch: () => void;
};

function seedLabel(seed: SeedOption, rootId: string): string {
  //「所有种子」时带作物前缀，单作物图谱里只显示用途名
  if (rootId === "ALL" && seed.crop_name) {
    return `${seed.crop_name} · ${seed.label}`;
  }
  return seed.label;
}

export function AgriMatchForm({
  options,
  rootId,
  cropId,
  stageCode,
  env,
  matching,
  onRootChange,
  onCropChange,
  onStageChange,
  onEnvChange,
  onMatch,
}: Props) {
  const roots = options?.roots?.length
    ? options.roots
    : [{ node_id: "ALL", node_name: "所有种子" }];
  const seeds: SeedOption[] =
    rootId === "ALL"
      ? (options?.seeds ?? [])
      : (options?.seeds ?? []).filter(
          (s) => !s.parent_crop_id || s.parent_crop_id === rootId,
        );
  const active = seeds.find((s) => s.crop_id === cropId) ?? seeds[0];
  const stages = active?.stages ?? [];
  const needsMoisture = active?.has_standard === true;

  const setEnv = (key: keyof EnvMetrics, raw: string) => {
    onEnvChange({ ...env, [key]: raw });
  };

  return (
    <section className="agri-match-form" aria-label="匹配条件">
      <div className="agri-toolbar-row">
        <label className="agri-ctrl">
          <span>图谱</span>
          <select value={rootId} onChange={(e) => onRootChange(e.target.value)}>
            {roots.map((r) => (
              <option key={r.node_id} value={r.node_id}>{r.node_name}</option>
            ))}
          </select>
        </label>

        <label className="agri-ctrl">
          <span>种子</span>
          <select value={cropId} onChange={(e) => onCropChange(e.target.value)}>
            {seeds.map((s) => (
              <option key={s.crop_id} value={s.crop_id}>
                {seedLabel(s, rootId)}
              </option>
            ))}
          </select>
        </label>

        <label className="agri-ctrl">
          <span>阶段</span>
          <select value={stageCode} onChange={(e) => onStageChange(e.target.value)}>
            {stages.map((s) => (
              <option key={s.stage_code} value={s.stage_code}>
                {s.ord ?? s.stage_code} · {s.stage_name}
              </option>
            ))}
          </select>
        </label>

        <div className="agri-ctrl-divider" aria-hidden />

        {needsMoisture ? (
          <label className="agri-ctrl agri-ctrl-num">
            <span>湿度%</span>
            <input
              type="number"
              step="0.1"
              value={env.soil_moisture}
              onChange={(e) => setEnv("soil_moisture", e.target.value)}
            />
          </label>
        ) : null}

        <label className="agri-ctrl agri-ctrl-num">
          <span>温度℃</span>
          <input
            type="number"
            step="0.1"
            value={env.soil_temp}
            onChange={(e) => setEnv("soil_temp", e.target.value)}
          />
        </label>

        <label className="agri-ctrl agri-ctrl-num">
          <span>pH</span>
          <input
            type="number"
            step="0.1"
            min="0"
            max="14"
            value={env.soil_ph}
            onChange={(e) => setEnv("soil_ph", e.target.value)}
          />
        </label>

        <button
          type="button"
          className="agri-run"
          disabled={matching}
          onClick={onMatch}
        >
          {matching ? "匹配中…" : "运行匹配"}
        </button>
      </div>
    </section>
  );
}
