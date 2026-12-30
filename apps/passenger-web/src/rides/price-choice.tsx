import { Button } from "@marketplace/design-system";
import { amount } from "@marketplace/shared-types";
import { Field, useMoney } from "@marketplace/web-core";
import { useState } from "react";
import { useTranslation } from "react-i18next";

const STEP = 50;

export interface Range {
  low: number;
  high: number;
}

/** What somebody has typed or stepped to, and the price in it if it is allowed. */
export function usePriceChoice(start: number, { low, high }: Range) {
  const [text, setText] = useState(String(start));
  const typed = amount(text);
  return { text, setText, price: typed !== undefined && typed >= low && typed <= high ? typed : undefined, typed };
}

/** A price between two limits, with a button on each side for small steps. */
export function PriceChoice({ choice, range }: { choice: ReturnType<typeof usePriceChoice>; range: Range }) {
  const { t } = useTranslation();
  const money = useMoney();
  const { low, high } = range;
  const step = (by: number) => choice.setText(String(Math.min(high, Math.max(low, (choice.typed ?? high) + by))));
  const allowed = t("offerRange", { low: money(low), high: money(high) });
  return (
    <div className="flex flex-col gap-2">
      <div className="flex items-end gap-2">
        <Button variant="outline" aria-label={t("offerLess")} disabled={choice.typed !== undefined && choice.typed <= low} onClick={() => step(-STEP)}>
          −
        </Button>
        <div className="min-w-0 flex-1">
          <Field label={t("offerPrice")} inputMode="decimal" className="text-center text-xl font-bold" value={choice.text} onChange={(event) => choice.setText(event.target.value)} />
        </div>
        <Button variant="outline" aria-label={t("offerMore")} disabled={choice.typed !== undefined && choice.typed >= high} onClick={() => step(STEP)}>
          +
        </Button>
      </div>
      <p className={choice.price === undefined ? "text-sm font-medium text-danger" : "text-sm text-muted"}>{allowed}</p>
    </div>
  );
}

export function MessageField({ value, onChange }: { value: string; onChange: (text: string) => void }) {
  const { t } = useTranslation();
  return <Field label={t("offerMessage")} maxLength={300} value={value} onChange={(event) => onChange(event.target.value)} />;
}
