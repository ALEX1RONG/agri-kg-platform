// Purpose: root React router — cosmic stage + home / agri / Prompt Library / Task Center.
// Module: apps.web
// Public: App

import { Link, Navigate, Route, Routes, useLocation } from "react-router-dom";
import { useEffect, useState } from "react";
import { fetchHealth } from "./api/health";
import { CosmicBackdrop } from "./features/cosmic/CosmicBackdrop";
import { PageEnter } from "./features/motion/PageEnter";
import { AgriDashboardPage } from "./pages/AgriDashboardPage";
import { PromptLibraryPage } from "./pages/PromptLibraryPage";
import { TaskProjectsPage } from "./pages/TaskProjectsPage";
import { TaskVillagesPage } from "./pages/TaskVillagesPage";
import { TaskCategoriesPage } from "./pages/TaskCategoriesPage";
import { TaskCenterPage } from "./pages/TaskCenterPage";
import { TaskDetailPage } from "./pages/TaskDetailPage";

function HomePage() {
  const [status, setStatus] = useState("checking");
  const [error, setError] = useState<string | null>(null);
  const droneReportUrl =
    import.meta.env.VITE_PUBLIC_DRONE_REPORT_URL ||
    "https://test-picture.zfumf.com/";
  const dataMgrUrl =
    import.meta.env.VITE_PUBLIC_DATA_MGR_URL ||
    "https://test-datamgr.zfumf.com/login";
  const plantLabUrl =
    import.meta.env.VITE_PUBLIC_PLANT_LAB_URL ||
    "https://test-lab.zfumf.com/education/";

  useEffect(() => {
    let cancelled = false;
    fetchHealth()
      .then((data) => {
        if (!cancelled) setStatus(data.status);
      })
      .catch((err: unknown) => {
        if (!cancelled) {
          setError(err instanceof Error ? err.message : "request failed");
          setStatus("error");
        }
      });
    return () => {
      cancelled = true;
    };
  }, []);

  const ok = status === "ok" || status === "healthy" || status === "up";

  return (
    <main className="shell">
      <div className="shell-card">
        <p className="brand">n17</p>
        <p className="shell-lede">
          农业智能终端 · 图谱 · 提示词 · 任务 · 外链工作台
        </p>
        <div className="shell-meta">
          <span className="shell-pill" data-ok={ok && !error ? "true" : "false"}>
            <span className="shell-dot" aria-hidden />
            API {status}
          </span>
        </div>
        {error ? <p className="error">{error}</p> : null}
        <div className="app-links page-reveal">
          <Link className="app-link" to="/agri" viewTransition>
            <span className="app-link-kicker">Graph</span>
            <span className="app-link-title">农业知识图谱</span>
            <span className="app-link-desc">
              作物结构浏览，按土壤墒情校核当前生育期是否适配
            </span>
          </Link>
          <Link className="app-link" data-tone="blue" to="/prompt-library" viewTransition>
            <span className="app-link-kicker">Museum</span>
            <span className="app-link-title">提示词博物馆</span>
            <span className="app-link-desc">
              agri_AIot 五类设备填空框模版，按馆浏览图谱与正文
            </span>
          </Link>
          <Link className="app-link" data-tone="teal" to="/task-center" viewTransition>
            <span className="app-link-kicker">Flow</span>
            <span className="app-link-title">任务中心</span>
            <span className="app-link-desc">
              选项目 → 村 → 常规/预防/应急 → 流程图（演示）
            </span>
          </Link>
          <a
            className="app-link"
            data-tone="amber"
            href={droneReportUrl}
            target="_blank"
            rel="noreferrer"
          >
            <span className="app-link-kicker">Drone</span>
            <span className="app-link-title">无人机 AI 报告</span>
            <span className="app-link-desc">航拍影像解读工作台（外链）</span>
          </a>
          <a
            className="app-link"
            data-tone="slate"
            href={dataMgrUrl}
            target="_blank"
            rel="noreferrer"
          >
            <span className="app-link-kicker">Data</span>
            <span className="app-link-title">农业数据中台</span>
            <span className="app-link-desc">数据管理登录入口（外链）</span>
          </a>
          <a
            className="app-link"
            data-tone="lime"
            href={plantLabUrl}
            target="_blank"
            rel="noreferrer"
          >
            <span className="app-link-kicker">Lab</span>
            <span className="app-link-title">田间生长实验室</span>
            <span className="app-link-desc">Plant Lab 教育演示（外链）</span>
          </a>
        </div>
      </div>
    </main>
  );
}

function LegacyRedirect() {
  const agri = import.meta.env.VITE_PUBLIC_AGRI_API_BASE_URL || "";
  window.location.href = `${agri.replace(/\/$/, "")}/dashboard-2d`;
  return <p className="meta">跳转旧页…</p>;
}

export function App() {
  const location = useLocation();

  return (
    <>
      <CosmicBackdrop />
      <div className="app-stage">
        <PageEnter>
          <Routes location={location}>
            <Route path="/" element={<HomePage />} />
            <Route path="/agri" element={<AgriDashboardPage />} />
            <Route path="/prompt-library" element={<PromptLibraryPage />} />
            <Route path="/task-center" element={<TaskProjectsPage />} />
            <Route
              path="/task-center/:projectCode/:villageCode/:category/:taskId"
              element={<TaskDetailPage />}
            />
            <Route
              path="/task-center/:projectCode/:villageCode/:category"
              element={<TaskCenterPage />}
            />
            <Route
              path="/task-center/:projectCode/:villageCode"
              element={<TaskCategoriesPage />}
            />
            <Route
              path="/task-center/:projectCode"
              element={<TaskVillagesPage />}
            />
            <Route
              path="/aiot/prompts"
              element={<Navigate to="/prompt-library" replace />}
            />
            <Route path="/agri-legacy" element={<LegacyRedirect />} />
            <Route path="*" element={<Navigate to="/" replace />} />
          </Routes>
        </PageEnter>
      </div>
    </>
  );
}
