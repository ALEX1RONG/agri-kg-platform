// Purpose: rich detail pane for the selected workflow step.
// Module: apps.web.features.taskCenter
// Public: NodeDetailPane

import type { FlowGraphNode } from "./api/types";
import { formatTs, resolveNodeType, resolveStatus } from "./nodeMeta";

type Props = {
  node: FlowGraphNode;
  index: number;
  total: number;
  prevLabel?: string;
  nextLabel?: string;
};

function jsonPreview(value: unknown): string | null {
  if (value == null) return null;
  if (typeof value === "object" && Object.keys(value as object).length === 0) {
    return null;
  }
  try {
    return JSON.stringify(value, null, 2);
  } catch {
    return String(value);
  }
}

export function NodeDetailPane({
  node,
  index,
  total,
  prevLabel,
  nextLabel,
}: Props) {
  const typeMeta = resolveNodeType(node);
  const statusMeta = resolveStatus(node);
  const out = jsonPreview(node.output);
  const cfg = jsonPreview(node.config);
  const duration =
    node.started_at && node.finished_at
      ? `${formatTs(node.started_at)} → ${formatTs(node.finished_at)}`
      : node.started_at
        ? `${formatTs(node.started_at)} → 进行中`
        : "尚未开始";

  return (
    <div className="tc-node-pane" key={node.id}>
      <div className="tc-node-pane-top">
        <div>
          <p className="tc-node-pane-step">
            第 {index + 1} 步，共 {total} 步 · {typeMeta.title}
          </p>
          <h3>
            {node.label}{" "}
            <span className="tc-badge" data-s={node.status}>
              {statusMeta.title}
            </span>
          </h3>
        </div>
      </div>

      <p className="tc-node-pane-blurb">{typeMeta.blurb}</p>
      {statusMeta.blurb ? (
        <p className="tc-node-pane-blurb" style={{ marginTop: "-0.35rem" }}>
          状态说明：{statusMeta.blurb}
        </p>
      ) : null}

      <dl className="tc-node-facts">
        <div>
          <dt>类型</dt>
          <dd>
            {typeMeta.title}
            <code>{node.node_type}</code>
          </dd>
        </div>
        <div>
          <dt>状态</dt>
          <dd>{statusMeta.title}</dd>
        </div>
        <div>
          <dt>时序</dt>
          <dd>{duration}</dd>
        </div>
        <div>
          <dt>上游</dt>
          <dd>{prevLabel || "（起点）"}</dd>
        </div>
        <div>
          <dt>下游</dt>
          <dd>{nextLabel || "（终点）"}</dd>
        </div>
        <div>
          <dt>开始</dt>
          <dd>{formatTs(node.started_at)}</dd>
        </div>
        <div>
          <dt>结束</dt>
          <dd>{formatTs(node.finished_at)}</dd>
        </div>
      </dl>

      <div className="tc-node-block">
        <h4>执行摘要</h4>
        <p>{node.summary?.trim() ? node.summary : "本节点暂无摘要（尚未产出或未写入）。"}</p>
      </div>

      <div className="tc-node-block">
        <h4>节点输出</h4>
        {out ? <pre className="tc-node-output">{out}</pre> : <p>无结构化输出（output 为空）。</p>}
      </div>

      <div className="tc-node-block">
        <h4>节点配置快照</h4>
        {cfg ? (
          <pre className="tc-node-output">{cfg}</pre>
        ) : (
          <p>无配置快照（config 为空）。</p>
        )}
      </div>
    </div>
  );
}
