import type { ReactNode } from "react";
import { cn } from "./cn";

const tones = {
  success: { text: "text-green-text", dot: "bg-green" },
  pending: { text: "text-orange-text", dot: "bg-orange" },
  danger: { text: "text-danger", dot: "bg-danger" },
};

/** Says the state in words. The coloured dot only repeats it. */
export function Status({ tone, children }: { tone: keyof typeof tones; children: ReactNode }) {
  return (
    <p role="status" className={cn("flex items-baseline gap-2 font-medium", tones[tone].text)}>
      <span aria-hidden className={cn("size-2.5 shrink-0 rounded-full", tones[tone].dot)} />
      {children}
    </p>
  );
}
