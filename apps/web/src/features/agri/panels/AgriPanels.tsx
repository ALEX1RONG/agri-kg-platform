// Purpose: left/right side panels for agri dashboard (stats + scenario match result).
// Module: apps.web.features.agri
// Public: AgriLeftPanel, AgriRightPanel

import { USE_LABELS } from "../graph/constants";
import type {
  GraphPayload,
  OverviewPayload,
  ScenarioMatchResult,
} from "../api/types";

type LeftProps = {
  overview: OverviewPayload | null;
  graph: GraphPayload | null;
};

export function AgriLeftPanel({ overview, graph }: LeftProps) {
  const stats = graph?.stats ?? {};
  return (
    <aside className="agri-panel">
      <h2>概览</h2>
      <div className="agri-stat-grid">
        <div className="agri-stat"><b>{stats.uses ?? 0}</b><span>用途</span></div>
        <div className="agri-stat"><b>{stats.mgmt_stages ?? 0}</b><span>S0-S5</span></div>
        <div className="agri-stat"><b>{stats.moisture_stages ?? 0}</b><span>监测子阶段</span></div>
        <div className="agri-stat"><b>{stats.tasks ?? 0}</b><span>农事任务</span></div>
        <div className="agri-stat"><b>{stats.rules ?? 0}</b><span>匹配规则</span></div>
      </div>
      <h2>标准目录</h2>
      <table>
        <thead><tr><th>用途</th><th>表</th><th>状态</th></tr></thead>
        <tbody>
          {(overview?.catalog ?? []).map((c) => (
            <tr key={c.crop_id}>
              <td>{USE_LABELS[c.crop_id] || c.crop_id}</td>
              <td>{c.table_name}</td>
              <td>{c.status}</td>
            </tr>
          ))}
        </tbody>
      </table>
      <h2 style={{ marginTop: 16 }}>图例</h2>
      <div className="agri-legend">
        <span><i style={{ background: "#3dbea3" }} />作物</span>
        <span><i style={{ background: "#2ec4c6" }} />用途</span>
        <span><i style={{ background: "#5b9fd4" }} />S0-S5</span>
        <span><i style={{ background: "#7b8fd4" }} />监测</span>
        <span><i style={{ background: "#f07178" }} />ALERT</span>
      </div>
    </aside>
  );
}

type RightProps = {
  result: ScenarioMatchResult | null;
  pending?: boolean;
};

function formatCondition(cond: Record<string, unknown> | undefined): string {
  if (!cond || !Object.keys(cond).length) return "—";
  return Object.entries(cond)
    .map(([field, spec]) => {
      if (!spec || typeof spec !== "object") return `${field}`;
      const s = spec as Record<string, number>;
      const parts: string[] = [];
      if (s.min != null) parts.push(`≥${s.min}`);
      if (s.max != null) parts.push(`≤${s.max}`);
      if (s.lt != null) parts.push(`<${s.lt}`);
      if (s.gt != null) parts.push(`>${s.gt}`);
      return `${field} ${parts.join(" ")}`;
    })
    .join("；");
}

export function AgriRightPanel({ result, pending }: RightProps) {
  if (pending) {
    return (
      <aside className="agri-panel agri-panel-right">
        <h2>匹配结果</h2>
        <div className="agri-result">匹配中…</div>
      </aside>
    );
  }
  if (!result) {
    return (
      <aside className="agri-panel agri-panel-right">
        <h2>匹配结果</h2>
        <div className="agri-result">
          选择种子、生长阶段，填写温湿度后点击「运行匹配」
        </div>
      </aside>
    );
  }

  const alert = result.status === "ALERT" || result.fits === false;
  const hint =
    result.primary_action?.human_hint
    || result.advice_action?.human_hint
    || "";

  return (
    <aside className="agri-panel agri-panel-right">
      <h2>环境是否符合</h2>
      <div className={`agri-fitness${result.fits ? " ok" : " bad"}`}>
        <strong>{result.fits ? "符合" : "不符合"}</strong>
        <span className={`agri-badge agri-badge-${result.status || "NO_MATCH"}`}>
          {result.status}
        </span>
      </div>
      <p className="agri-summary">{result.summary}</p>
      {result.stage_norms?.length ? (
        <>
          <h2 style={{ marginTop: 14 }}>阶段标准</h2>
          <ul className="agri-norm-list">
            {result.stage_norms.map((n) => (
              <li key={n.rule_name}>
                <b>{n.rule_name}</b>
                <span>{formatCondition(n.condition)}</span>
              </li>
            ))}
          </ul>
        </>
      ) : null}
      {hint ? (
        <>
          <h2 style={{ marginTop: 14 }}>说明</h2>
          <div className={`agri-result${alert && !result.fits ? " alert" : ""}`}>{hint}</div>
        </>
      ) : null}
      <h2 style={{ marginTop: 16 }}>
        农事任务{result.mgmt_stage ? ` · ${result.mgmt_stage}` : ""}
      </h2>
      {(result.tasks ?? []).length === 0 ? (
        <p className="agri-muted">该监测阶段暂无关联农事任务</p>
      ) : (
        <ul className="agri-task-list">
          {(result.tasks ?? []).map((t) => (
            <li key={t.task_id}>
              <div className="agri-task-title">{t.task_name}</div>
              {t.time_window ? <div className="agri-task-meta">{t.time_window}</div> : null}
              {t.execution_std ? (
                <div className="agri-task-body">{t.execution_std}</div>
              ) : null}
            </li>
          ))}
        </ul>
      )}
    </aside>
  );
}
