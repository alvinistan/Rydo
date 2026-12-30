import type { ReactNode } from "react";
import { cn } from "./cn";

const tones = {
  good: "bg-green/10 text-green-text",
  wait: "bg-orange/10 text-orange-text",
  bad: "bg-danger/10 text-danger",
  plain: "bg-canvas text-muted",
};
export type PillTone = keyof typeof tones;

/** A short state next to a name. */
export function Pill({ tone, children }: { tone: PillTone; children: ReactNode }) {
  return <span className={cn("inline-flex min-h-7 items-center rounded-full px-3 py-0.5 text-sm font-semibold", tones[tone])}>{children}</span>;
}
