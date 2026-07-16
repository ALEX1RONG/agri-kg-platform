// Purpose: Task list for project × village × task_category (地块粒度).
// Module: apps.web.pages
// Public: TaskCenterPage

import { useEffect, useState } from "react";
import { Link, useNavigate, useParams } from "react-router-dom";
import { PageLoading, PageSkeleton } from "../features/motion/PageLoading";
import { PageReveal } from "../features/motion/PageReveal";
import { fetchTask, fetchTasks, fetchVillage } from "../features/taskCenter/api/client";
import type { TaskCategoryId, TaskSummary } from "../features/taskCenter/api/types";
import {
  isLikelyRunId,
  taskDetailPath,
} from "../features/taskCenter/resolvePath";
import "../features/taskCenter/tc.css";

const CAT_TITLE: Record<TaskCategoryId, string> = {
  routine: "常规性任务",
  preventive: "预防性任务",
  emergency: "应急性任务",
};

const CAT_BLURB: Record<TaskCategoryId, string> = {
  routine: "到时间必须做 — 本页列出该村该性质下的全部任务。",
  preventive: "有苗头就生成 — 本页列出该村该性质下的全部任务。",
  emergency: "灾后补救 — 本页列出该村该性质下的全部任务。",
};

const VALID_CAT = new Set(["routine", "preventive", "emergency"]);

export function TaskCenterPage() {
  const { projectCode, villageCode, category } = useParams<{
    projectCode: string;
    villageCode: string;
    category: string;
  }>();
  const navigate = useNavigate();
  const cat = (category || "routine") as TaskCategoryId;
  const [scopeTitle, setScopeTitle] = useState("");
  const [tasks, setTasks] = useState<TaskSummary[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    if (!projectCode || !category) return;
    if (VALID_CAT.has(category)) return;
    let cancelled = false;
    if (isLikelyRunId(category)) {
      fetchTask(category)
        .then((task) => {
          const href = taskDetailPath(task);
          if (!cancelled && href) {
            navigate(href, { replace: true, viewTransition: true });
          }
        })
        .catch(() => {
          if (!cancelled) setError(`无效的任务分类: ${category}`);
        });
    } else {
      setError(`无效的任务分类: ${category}`);
    }
    return () => {
      cancelled = true;
    };
  }, [projectCode, category, navigate]);

  useEffect(() => {
    if (!projectCode || !villageCode) return;
    let cancelled = false;
    fetchVillage(projectCode, villageCode)
      .then((v) => {
        if (!cancelled) setScopeTitle(`${v.project_title} / ${v.title}`);
      })
      .catch(() => {
        /* list query will surface errors */
      });
    return () => {
      cancelled = true;
    };
  }, [projectCode, villageCode]);

  useEffect(() => {
    if (
      !projectCode ||
      !villageCode ||
      !category ||
      !VALID_CAT.has(category)
    ) {
      return;
    }
    let cancelled = false;
    setLoading(true);
    setError(null);
    fetchTasks({
      project: projectCode,
      village: villageCode,
      category,
    })
      .then((data) => {
        if (!cancelled) setTasks(data.tasks);
      })
      .catch((err: unknown) => {
        if (!cancelled) {
          setError(err instanceof Error ? err.message : "load failed");
        }
      })
      .finally(() => {
        if (!cancelled) setLoading(false);
      });
    return () => {
      cancelled = true;
    };
  }, [projectCode, villageCode, category]);

  return (
    <div className="tc">
      <header className="tc-top">
        <Link to={`/task-center/${projectCode}/${villageCode}`} viewTransition>
          ← 分类
        </Link>
        <h1>{CAT_TITLE[cat] || "任务列表"}</h1>
        <span className="tc-top-note">{scopeTitle || `${projectCode}/${villageCode}`}</span>
      </header>
      <div className="tc-body">
        {error ? <p className="tc-error">{error}</p> : null}
        {loading && !error ? (
          <>
            <PageLoading label="载入任务列表" />
            <PageSkeleton rows={3} />
          </>
        ) : null}
        {!loading && !error ? (
          <PageReveal
            className="tc-list"
            revealKey={`${villageCode}-${category}-${tasks.map((t) => t.id).join(",")}`}
          >
            <p className="tc-lead page-reveal-item">
              {CAT_BLURB[cat] || "本页为当前分类下的全部任务。"}
              {` 共 ${tasks.length} 条 · 已细分至地块。`}
            </p>
            {tasks.length === 0 ? (
              <p className="tc-empty page-reveal-item">该分类下暂无任务</p>
            ) : null}
            {tasks.map((t) => (
              <Link
                key={t.id}
                className="tc-card page-reveal-item"
                to={`/task-center/${projectCode}/${villageCode}/${category}/${t.id}`}
                viewTransition
              >
                <div>
                  <h2>{t.title}</h2>
                  <p className="meta">
                    <span className="tc-kind">
                      {t.village_title || "—"} · {t.plot_title || t.area_name || "—"}
                    </span>
                    {t.trigger_source_label ? ` · ${t.trigger_source_label}` : ""}
                    {" · "}
                    {t.kind_label}
                    <br />
                    {t.summary}
                    <br />
                    进度 {t.nodes_done}/{t.nodes_total}
                    {t.assignee_label ? ` · ${t.assignee_label}` : ""}
                    {" · "}
                    {t.template_title}
                  </p>
                </div>
                <span className="tc-badge" data-s={t.status}>
                  {t.status}
                </span>
              </Link>
            ))}
          </PageReveal>
        ) : null}
      </div>
    </div>
  );
}
