// Purpose: build a simple hub→device graph for one Prompt Library collection.
// Module: apps.web.features.promptLibrary
// Public: buildCollectionGraph, PlibGraphData

import type { CatalogCollection } from "../api/types";

export type PlibGraphNode = {
  id: string;
  kind: "collection" | "device";
  label: string;
  sublabel: string;
  promptId: string | null;
  categoryId: string | null;
};

export type PlibGraphLink = {
  id: string;
  source: string;
  target: string;
};

export type PlibGraphData = {
  collectionId: string;
  title: string;
  nodes: PlibGraphNode[];
  links: PlibGraphLink[];
};

/** One collection only — never merge museums into a mega-graph. */
export function buildCollectionGraph(
  col: CatalogCollection,
): PlibGraphData {
  const hubId = `col:${col.id}`;
  const nodes: PlibGraphNode[] = [
    {
      id: hubId,
      kind: "collection",
      label: col.title,
      sublabel: `${col.categories.length} 类设备`,
      promptId: null,
      categoryId: null,
    },
  ];
  const links: PlibGraphLink[] = [];

  for (const cat of col.categories) {
    const nodeId = `cat:${cat.id}`;
    nodes.push({
      id: nodeId,
      kind: "device",
      label: cat.title,
      sublabel: cat.device_type || cat.window_label || "",
      promptId: cat.prompt?.id ?? null,
      categoryId: cat.id,
    });
    links.push({
      id: `e-${col.id}-${cat.code}`,
      source: hubId,
      target: nodeId,
    });
  }

  return {
    collectionId: col.id,
    title: col.title,
    nodes,
    links,
  };
}
