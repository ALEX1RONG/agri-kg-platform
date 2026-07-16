// Purpose: Prompt Library page — collection fold nav + per-museum graph + detail.
// Module: apps.web.pages
// Public: PromptLibraryPage

import { useEffect, useMemo, useState } from "react";
import { Link } from "react-router-dom";
import { fetchCatalog, fetchPrompt } from "../features/promptLibrary/api/client";
import type {
  CatalogCollection,
  PromptDetail,
} from "../features/promptLibrary/api/types";
import { buildCollectionGraph } from "../features/promptLibrary/graph/buildCollectionGraph";
import { PlibGraph2D } from "../features/promptLibrary/graph/PlibGraph2D";
import { PromptDetailPane } from "../features/promptLibrary/PromptDetailPane";
import "../features/promptLibrary/plib.css";

export function PromptLibraryPage() {
  const [collections, setCollections] = useState<CatalogCollection[]>([]);
  const [activeCollectionId, setActiveCollectionId] = useState<string | null>(
    null,
  );
  const [selectedId, setSelectedId] = useState<string | null>(null);
  const [prompt, setPrompt] = useState<PromptDetail | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [loading, setLoading] = useState(true);
  const [openIds, setOpenIds] = useState<Set<string>>(() => new Set());

  useEffect(() => {
    let cancelled = false;
    setLoading(true);
    fetchCatalog()
      .then((data) => {
        if (cancelled) return;
        setCollections(data.collections);
        const firstCol = data.collections.find((c) =>
          c.categories.some((cat) => cat.prompt),
        );
        if (firstCol) {
          setOpenIds(new Set([firstCol.id]));
          setActiveCollectionId(firstCol.id);
          const first = firstCol.categories.find((c) => c.prompt)?.prompt?.id;
          if (first) setSelectedId(first);
        }
      })
      .catch((err: unknown) => {
        if (!cancelled) {
          setError(err instanceof Error ? err.message : "catalog failed");
        }
      })
      .finally(() => {
        if (!cancelled) setLoading(false);
      });
    return () => {
      cancelled = true;
    };
  }, []);

  /** Fold head: switch to this museum's graph and expand (or collapse if already active+open). */
  function onFoldHead(colId: string) {
    setActiveCollectionId(colId);
    setOpenIds((prev) => {
      const next = new Set(prev);
      if (next.has(colId) && activeCollectionId === colId) {
        next.delete(colId);
      } else {
        next.add(colId);
      }
      return next;
    });
  }

  function selectDevice(promptId: string, _categoryId: string) {
    setSelectedId(promptId);
  }

  useEffect(() => {
    if (!selectedId) return;
    let cancelled = false;
    fetchPrompt(selectedId)
      .then((data) => {
        if (!cancelled) {
          setPrompt(data);
          setError(null);
          setActiveCollectionId(data.collection.id);
          setOpenIds((prev) => new Set(prev).add(data.collection.id));
        }
      })
      .catch((err: unknown) => {
        if (!cancelled) {
          setError(err instanceof Error ? err.message : "prompt failed");
        }
      });
    return () => {
      cancelled = true;
    };
  }, [selectedId]);

  const activeCollection = useMemo(
    () => collections.find((c) => c.id === activeCollectionId) ?? null,
    [collections, activeCollectionId],
  );

  const graphData = useMemo(
    () => (activeCollection ? buildCollectionGraph(activeCollection) : null),
    [activeCollection],
  );

  const selectedCategoryId = prompt?.category.id ?? null;

  return (
    <div className="plib">
      <header className="plib-top">
        <h1>Prompt Library</h1>
        <Link to="/" viewTransition>
          ← n17
        </Link>
      </header>
      <div className="plib-body">
        <nav className="plib-nav">
          {loading ? <p>加载目录…</p> : null}
          {collections.map((col) => {
            const open = openIds.has(col.id);
            const graphActive = activeCollectionId === col.id;
            return (
              <div
                key={col.id}
                className={`plib-fold${open ? " is-open" : ""}${graphActive ? " is-graph" : ""}`}
              >
                <button
                  type="button"
                  className="plib-fold-head"
                  aria-expanded={open}
                  onClick={() => onFoldHead(col.id)}
                >
                  <span className="plib-fold-chevron" aria-hidden>
                    ▸
                  </span>
                  <span className="plib-fold-title">{col.title}</span>
                  <span className="plib-fold-count">{col.categories.length}</span>
                </button>
                <div className="plib-fold-panel" aria-hidden={!open}>
                  <div className="plib-fold-body">
                    {col.summary ? (
                      <p className="plib-fold-summary">{col.summary}</p>
                    ) : null}
                    {col.categories.map((cat) => (
                      <button
                        key={cat.id}
                        type="button"
                        tabIndex={open ? 0 : -1}
                        className={
                          cat.prompt && cat.prompt.id === selectedId
                            ? "active"
                            : ""
                        }
                        disabled={!cat.prompt}
                        onClick={() =>
                          cat.prompt && setSelectedId(cat.prompt.id)
                        }
                      >
                        {cat.title_full || cat.title}
                        <span className="code">
                          {cat.device_type} · {cat.window_label}
                        </span>
                      </button>
                    ))}
                  </div>
                </div>
              </div>
            );
          })}
        </nav>
        <main className="plib-main">
          {error ? <p className="plib-error">{error}</p> : null}
          <PlibGraph2D
            data={graphData}
            selectedCategoryId={selectedCategoryId}
            onSelectDevice={selectDevice}
          />
          <PromptDetailPane
            prompt={prompt}
            emptyHint="点击上方图谱中的设备节点，查看填空框提示词。"
          />
        </main>
      </div>
    </div>
  );
}
