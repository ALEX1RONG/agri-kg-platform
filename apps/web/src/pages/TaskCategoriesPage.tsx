// Purpose: Within a village — choose routine / preventive / emergency.
// Module: apps.web.pages
// Public: TaskCategoriesPage

import { useEffect, useState } from "react";
import { Link, useParams } from "react-router-dom";
import { PageLoading, PageSkeleton } from "../features/motion/PageLoading";
import { PageReveal } from "../features/motion/PageReveal";
import { fetchVillage } from "../features/taskCenter/api/client";
import type { VillageDetail } from "../features/taskCenter/api/types";
import "../features/taskCenter/tc.css";

export function TaskCategoriesPage() {
  const { projectCode, villageCode } = useParams<{
    projectCode: string;
    villageCode: string;
  }>();
  const [village, setVillage] = useState<VillageDetail | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    if (!projectCode || !villageCode) return;
    let cancelled = false;
    setLoading(true);
    setError(null);
    fetchVillage(projectCode, villageCode)
      .then((data) => {
        if (!cancelled) setVillage(data);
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
  }, [projectCode, villageCode]);

  return (
    <div className="tc">
      <header className="tc-top">
        <Link to={`/task-center/${projectCode}`} viewTransition>
          ← 村组
        </Link>
        <h1>{village?.title || "任务分类"}</h1>
        <span className="tc-top-note">
          {village?.project_title || projectCode} · 再选任务性质
        </span>
      </header>
      <div className="tc-body tc-body-narrow">
        {loading && !error ? (
          <>
            <PageLoading label="载入任务分类" />
            <PageSkeleton rows={3} />
          </>
        ) : null}
        {error ? <p className="tc-error">{error}</p> : null}
        {village && !loading ? (
          <PageReveal revealKey={village.id}>
            <p className="tc-lead page-reveal-item">
              {village.project_title} / {village.title} — {village.summary}
            </p>
            {village.categories.map((c) => (
              <Link
                key={c.id}
                className="tc-pick page-reveal-item"
                data-cat={c.id}
                to={`/task-center/${projectCode}/${villageCode}/${c.id}`}
                viewTransition
              >
                <h2>{c.title}</h2>
                <p>{c.blurb}</p>
                <p className="tc-pick-meta">
                  {c.task_count} 条
                  {c.running_count > 0 ? ` · ${c.running_count} 进行中` : ""}
                </p>
              </Link>
            ))}
          </PageReveal>
        ) : null}
      </div>
    </div>
  );
}
