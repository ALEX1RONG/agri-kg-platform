// Purpose: render Prompt Library prompt detail sections (system / parts / slots).
// Module: apps.web.features.promptLibrary
// Public: PromptDetailPane

import { useMemo } from "react";
import type { PromptDetail } from "./api/types";

function partEntries(parts: Record<string, unknown>): [string, string][] {
  const order = [
    "user_primary",
    "user_vl",
    "user_image",
    "user_text_fallback",
    "user_empty",
    "taxonomy_ref",
  ];
  const skip = new Set(["slot_map", "variables"]);
  const entries: [string, string][] = [];
  for (const key of order) {
    const val = parts[key];
    if (typeof val === "string" && val.trim()) {
      entries.push([key, val]);
    }
  }
  for (const [key, val] of Object.entries(parts)) {
    if (skip.has(key) || order.includes(key)) continue;
    if (typeof val === "string" && val.trim()) {
      entries.push([key, val]);
    }
  }
  return entries;
}

type Props = {
  prompt: PromptDetail | null;
  emptyHint?: string;
};

export function PromptDetailPane({ prompt, emptyHint }: Props) {
  const parts = useMemo(
    () => (prompt ? partEntries(prompt.parts) : []),
    [prompt],
  );
  const slotMap = Array.isArray(prompt?.parts?.slot_map)
    ? (prompt.parts.slot_map as { slot: string; source: string }[])
    : [];

  if (!prompt) {
    return (
      <p className="plib-empty">
        {emptyHint || "点击图谱节点查看填空框提示词。"}
      </p>
    );
  }

  return (
    <div className="plib-detail">
      <h2>{prompt.title}</h2>
      <div className="plib-meta">
        <span>
          device_type <code>{prompt.category.device_type}</code>
        </span>
        <span>{prompt.category.window_label}</span>
        <span>{prompt.category.batch_label}</span>
        <span>
          path <code>{prompt.source_path}</code>
        </span>
      </div>
      <div className="plib-tags">
        {prompt.tags.map((t) => (
          <span key={t}>{t}</span>
        ))}
      </div>
      <section className="plib-section">
        <h3>System</h3>
        <pre>{prompt.system_text || "（无）"}</pre>
      </section>
      {parts.map(([key, text]) => (
        <section className="plib-section" key={key}>
          <h3>{key}</h3>
          <pre>{text}</pre>
        </section>
      ))}
      {slotMap.length ? (
        <section className="plib-section">
          <h3>slot_map</h3>
          <pre>
            {slotMap.map((r) => `${r.slot} ← ${r.source}`).join("\n")}
          </pre>
        </section>
      ) : null}
    </div>
  );
}
