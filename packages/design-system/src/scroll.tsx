import type { ReactNode } from "react";

/** Holds a table that can be wider than the screen. It takes the focus, so that the arrow keys can move it too. */
export function Scroll({ children }: { children: ReactNode }) {
  return (
    <div tabIndex={0} className="relative overflow-x-auto">
      {children}
    </div>
  );
}
