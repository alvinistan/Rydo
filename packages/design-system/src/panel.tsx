import { type ReactNode, useId } from "react";
import { Card } from "./card";
import { cn } from "./cn";

/** A card with a heading above its content. */
export function Panel({ title, action, className, children }: { title: string; action?: ReactNode; className?: string; children: ReactNode }) {
  const id = useId();
  return (
    <Card aria-labelledby={id} className="p-0">
      <div className="flex flex-wrap items-center justify-between gap-3 border-b border-line px-5 py-3.5">
        <h2 id={id} className="text-lg font-bold">
          {title}
        </h2>
        {action}
      </div>
      <div className={cn("flex flex-col gap-4 p-5", className)}>{children}</div>
    </Card>
  );
}
