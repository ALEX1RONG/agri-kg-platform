// Purpose: Prompt Library API types (catalog + prompt detail).
// Module: apps.web.features.promptLibrary
// Public: CatalogResponse, PromptDetail

export type PromptSummary = {
  id: string;
  slug: string;
  title: string;
  tags: string[];
  version: number;
  content_sha256: string;
};

export type CatalogCategory = {
  id: string;
  code: string;
  title: string;
  title_full: string;
  device_type: string | null;
  window_label: string;
  batch_label: string;
  sort_ord: number;
  source_path: string;
  prompt: PromptSummary | null;
};

export type CatalogCollection = {
  id: string;
  title: string;
  summary: string;
  sort_ord: number;
  categories: CatalogCategory[];
};

export type CatalogResponse = {
  collections: CatalogCollection[];
};

export type PromptDetail = {
  id: string;
  slug: string;
  title: string;
  status: string;
  version: number;
  principle: string;
  system_text: string;
  body_md: string;
  parts: Record<string, unknown>;
  tags: string[];
  source_path: string;
  content_sha256: string;
  updated_at: string | null;
  category: {
    id: string;
    code: string;
    title: string;
    device_type: string | null;
    window_label: string;
    batch_label: string;
  };
  collection: {
    id: string;
    title: string;
  };
};
