// Purpose: Within a project — choose a village (1–4 村演示).
// Module: apps.web.pages
// Public: TaskVillagesPage

import { useEffect, useState } from "react";
import { Link, useNavigate, useParams } from "react-router-dom";
import { PageLoading, PageSkeleton } from "../features/motion/PageLoading";
import { PageReveal } from "../features/motion/PageReveal";
import { fetchProject, fetchTask } from "../features/taskCenter/api/client";
import type { ProjectDetail } from "../features/taskCenter/api/types";
import {
  isLikelyRunId,
  taskDetailPath,
} from "../features/taskCenter/resolvePath";
import "../features/taskCenter/tc.css";

export function TaskVillagesPage() {
  const { projectCode } = useParams<{ projectCode: string }>();
  const navigate = useNavigate();
  const [project, setProject] = useState<ProjectDetail | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    if (!projectCode) return;
    let cancelled = false;
    setLoading(true);
    setError(null);

    async function load() {
      if (isLikelyRunId(projectCode!)) {
        try {
          const task = await fetchTask(projectCode!);
          const href = taskDetailPath(task);
          if (href) {
            navigate(href, { replace: true, viewTransition: true });
            return;
          }
        } catch {
          /* try as project */
        }
      }

      try {
        const data = await fetchProject(projectCode!);
        if (!cancelled) setProject(data);
      } catch {
        try {
          const task = await fetchTask(projectCode!);
          const href = taskDetailPath(task);
          if (href) {
            navigate(href, { replace: true, viewTransition: true });
            return;
          }
        } catch {
          /* fall through */
        }
        if (!cancelled) setError(`项目不存在: ${projectCode}`);
      } finally {
        if (!cancelled) setLoading(false);
      }
    }

    void load();
    return () => {
      cancelled = true;
    };
  }, [projectCode, navigate]);

  return (
    <div className="tc">
      <header className="tc-top">
        <Link to="/task-center" viewTransition>
          ← 项目
        </Link>
        <h1>{project?.title || "选择村组"}</h1>
        <span className="tc-top-note">再选村</span>
      </header>
      <div className="tc-body tc-body-narrow">
        {loading && !error ? (
          <>
            <PageLoading label="载入村组" />
            <PageSkeleton rows={4} />
          </>
        ) : null}
        {error ? <p className="tc-error">{error}</p> : null}
        {project && !loading ? (
          <PageReveal revealKey={project.id}>
            <p className="tc-lead page-reveal-item">
              {project.region} — 请选择村组进入任务。演示村名为占位（1–4 村）。
            </p>
            {project.villages.map((v) => (
              <Link
                key={v.id}
                className="tc-pick page-reveal-item"
                to={`/task-center/${projectCode}/${v.code}`}
                viewTransition
              >
                <h2>{v.title}</h2>
                <p>{v.summary || "村级任务分组"}</p>
                <p className="tc-pick-meta">
                  {v.plot_count} 个地块 · {v.task_count} 条任务
                  {v.running_count > 0 ? ` · ${v.running_count} 进行中` : ""}
                </p>
              </Link>
            ))}
            {project.villages.length === 0 ? (
              <p className="tc-empty page-reveal-item">该项目下暂无村组</p>
            ) : null}
          </PageReveal>
        ) : null}
      </div>
    </div>
  );
}
