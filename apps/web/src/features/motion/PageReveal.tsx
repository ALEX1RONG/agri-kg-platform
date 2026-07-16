// Purpose: mark children for staggered reveal after data settles.
// Module: apps.web.features.motion
// Public: PageReveal

import type { ReactNode } from "react";
import "./pageMotion.css";

type Props = {
  children: ReactNode;
  className?: string;
  /** Remount key when content identity changes (e.g. loaded dataset). */
  revealKey?: string | number;
};

export function PageReveal({ children, className = "", revealKey }: Props) {
  return (
    <div className={`page-reveal ${className}`.trim()} key={revealKey}>
      {children}
    </div>
  );
}
