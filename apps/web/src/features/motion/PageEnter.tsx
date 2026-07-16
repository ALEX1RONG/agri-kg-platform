// Purpose: route-level enter wrapper keyed by location.
// Module: apps.web.features.motion
// Public: PageEnter

import type { ReactNode } from "react";
import { useLocation } from "react-router-dom";
import "./pageMotion.css";

type Props = {
  children: ReactNode;
};

export function PageEnter({ children }: Props) {
  const location = useLocation();
  // pathname+search keeps list filters animated when query changes; key swaps on nav
  return (
    <div className="page-enter" key={location.pathname}>
      {children}
    </div>
  );
}
