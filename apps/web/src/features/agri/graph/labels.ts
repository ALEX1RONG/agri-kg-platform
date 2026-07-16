// Purpose: short display labels for agri graph nodes.
// Module: apps.web.features.agri
// Public: shortLabel

export function shortLabel(raw: string, group: string): string {
  const text = String(raw || "").replace(/\n/g, " ").trim();
  if (group === "task" && text.length > 8) return `${text.slice(0, 7)}…`;
  if (text.length > 16) return `${text.slice(0, 15)}…`;
  return text;
}
