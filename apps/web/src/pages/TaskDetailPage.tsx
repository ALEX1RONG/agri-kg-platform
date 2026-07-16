// Purpose: Task run detail — LR flow graph + node summary pane.
// Module: apps.web.pages
// Public: TaskDetailPage

import { useEffect, useState } from "react";
import { Link, useParams } from "react-router-dom";
import { PageLoading, PageSkeleton } from "../features/motion/PageLoading";
import { PageReveal } from "../features/motion/PageReveal";
import { fetchTask } from "../features/taskCenter/api/client";
import type { FlowGraphNode, TaskDetail } from "../features/taskCenter/api/types";
import { NodeDetailPane } from "../features/taskCenter/NodeDetailPane";
import { TaskFlowGraph } from "../features/taskCenter/TaskFlowGraph";
import "../features/taskCenter/tc.css";

export function TaskDetailPage() {
  const { projectCode, villageCode, category, taskId } = useParams<{
    projectCode: string;
    villageCode: string;
    category: string;
    taskId: string;
  }>();
  const id = taskId;
  const [task, setTask] = useState<TaskDetail | null>(null);
  const [selected, setSelected] = useState<FlowGraphNode | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    if (!id) return;
    let cancelled = false;
    setLoading(true);
    setError(null);
    fetchTask(id)
      .then((data) => {
        if (cancelled) return;
        setTask(data);
        const running = data.graph.nodes.find((n) => n.status === "running");
        const fail = data.graph.nodes.find((n) => n.status === "fail");
        setSelected(fail || running || data.graph.nodes[0] || null);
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
  }, [id]);

  const listHref =
    projectCode && villageCode && category
      ? `/task-center/${projectCode}/${villageCode}/${category}`
      : projectCode
        ? `/task-center/${projectCode}`
        : "/task-center";

  const sortedNodes = task
    ? [...task.graph.nodes].sort((a, b) => a.sort_ord - b.sort_ord)
    : [];
  const selectedIndex = selected
    ? sortedNodes.findIndex((n) => n.id === selected.id)
    : -1;

  return (
    <div className="tc">
      <header className="tc-top">
        <Link to={listHref} viewTransition>
          ← 任务列表
        </Link>
        <h1>流程详情</h1>
        {task?.project_title ? (
          <span className="tc-top-note">{task.project_title}</span>
        ) : null}
      </header>
      <div className="tc-body">
        {error ? <p className="tc-error">{error}</p> : null}
        {loading && !error ? (
          <>
            <PageLoading label="载入流程" />
            <PageSkeleton rows={2} tall />
          </>
        ) : null}
        {task && !loading ? (
          <PageReveal revealKey={task.id}>
            <div className="tc-detail-head page-reveal-item">
              <h2>{task.title}</h2>
              <p className="tc-detail-meta">
                {task.task_category_label} · {task.kind_label} ·{" "}
                <span className="tc-badge" data-s={task.status}>
                  {task.status}
                </span>{" "}
                · {task.village_title || "—"} · {task.plot_title || task.area_name} ·{" "}
                {task.subject}
              </p>
              <p className="tc-detail-meta">{task.summary}</p>
              <p className="tc-detail-meta is-faint">
                来源 {task.trigger_source_label || "—"}
                {task.assignee_label ? ` · 责任 ${task.assignee_label}` : ""}
                {task.due_at ? ` · 截止 ${task.due_at.slice(0, 16).replace("T", " ")}` : ""}
              </p>
              {task.task_category_blurb ? (
                <p className="tc-detail-meta is-faint">{task.task_category_blurb}</p>
              ) : null}
              <p className="tc-detail-meta is-faint">
                模板 {task.template_title}（{task.template_code}）
                {task.template_summary ? ` — ${task.template_summary}` : ""}
              </p>
            </div>
            <div className="tc-flow-wrap page-reveal-item">
              <TaskFlowGraph
                nodes={task.graph.nodes}
                edges={task.graph.edges}
                selectedId={selected?.id}
                onSelect={setSelected}
              />
            </div>
            {selected && selectedIndex >= 0 ? (
              <div className="page-reveal-item">
                <NodeDetailPane
                  node={selected}
                  index={selectedIndex}
                  total={sortedNodes.length}
                  prevLabel={sortedNodes[selectedIndex - 1]?.label}
                  nextLabel={sortedNodes[selectedIndex + 1]?.label}
                />
              </div>
            ) : null}
          </PageReveal>
        ) : null}
      </div>
    </div>
  );
}
