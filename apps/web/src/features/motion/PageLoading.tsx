// Purpose: soft cosmic loading + skeleton placeholders for page bodies.
// Module: apps.web.features.motion
// Public: PageLoading, PageSkeleton

import "./pageMotion.css";

type LoadingProps = {
  label?: string;
};

export function PageLoading({ label = "正在载入" }: LoadingProps) {
  return (
    <div className="page-loading" role="status" aria-live="polite">
      <div className="page-loading-orb" aria-hidden />
      <div className="page-loading-bar" aria-hidden>
        <span />
      </div>
      <p>{label}</p>
    </div>
  );
}

type SkelProps = {
  rows?: number;
  tall?: boolean;
};

export function PageSkeleton({ rows = 3, tall = false }: SkelProps) {
  return (
    <div className="page-skel" aria-hidden>
      {Array.from({ length: rows }, (_, i) => (
        <div key={i} className="page-skel-row" data-tall={tall ? "true" : undefined} />
      ))}
    </div>
  );
}
