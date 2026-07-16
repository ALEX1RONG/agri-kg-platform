// Purpose: Task Center — choose a project (currently 德龄山 only).
// Module: apps.web.pages
// Public: TaskProjectsPage

import { useEffect, useState } from "react";
import { Link } from "react-router-dom";
import { PageLoading, PageSkeleton } from "../features/motion/PageLoading";
import { PageReveal } from "../features/motion/PageReveal";
import { fetchProjects } from "../features/taskCenter/api/client";
import type { Project } from "../features/taskCenter/api/types";
import "../features/taskCenter/tc.css";

export function TaskProjectsPage() {
  const [projects, setProjects] = useState<Project[]>([]);
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    let cancelled = false;
    fetchProjects()
      .then((data) => {
        if (!cancelled) setProjects(data.projects);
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
  }, []);

  return (
    <div className="tc">
      <header className="tc-top">
        <Link to="/" viewTransition>
          ← n17
        </Link>
        <h1>任务中心</h1>
        <span className="tc-top-note">先选项目</span>
      </header>
      <div className="tc-body tc-body-narrow">
        {loading && !error ? (
          <>
            <PageLoading label="载入项目" />
            <PageSkeleton rows={1} tall />
          </>
        ) : null}
        {error ? <p className="tc-error">{error}</p> : null}
        {!loading && !error ? (
          <PageReveal revealKey={projects.map((p) => p.id).join(",") || "empty"}>
            <p className="tc-lead page-reveal-item">
              选择要进入的农业项目。演示阶段仅开放德龄山。
            </p>
            {projects.map((p) => (
              <Link
                key={p.id}
                className="tc-pick page-reveal-item"
                to={`/task-center/${p.code}`}
                viewTransition
              >
                <h2>{p.title}</h2>
                <p>{p.summary}</p>
                <p className="tc-pick-meta">
                  {p.region || "—"} · {p.task_count} 条任务
                  {p.running_count > 0 ? ` · ${p.running_count} 进行中` : ""}
                </p>
              </Link>
            ))}
            {projects.length === 0 ? (
              <p className="tc-empty page-reveal-item">暂无项目</p>
            ) : null}
          </PageReveal>
        ) : null}
      </div>
    </div>
  );
}
