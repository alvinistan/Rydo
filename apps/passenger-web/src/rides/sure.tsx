import { Button } from "@marketplace/design-system";
import { useState } from "react";
import { useTranslation } from "react-i18next";

/** A step that cannot be taken back asks once more. */
export function Sure({ action, question, disabled, onSure }: { action: string; question: string; disabled: boolean; onSure: () => void }) {
  const { t } = useTranslation();
  const [asked, setAsked] = useState(false);
  if (!asked) {
    return (
      <Button variant="outline" disabled={disabled} onClick={() => setAsked(true)}>
        {action}
      </Button>
    );
  }
  return (
    <div role="group" aria-label={question} className="flex w-full flex-col gap-3 rounded-xl bg-canvas p-4">
      <p className="font-semibold">{question}</p>
      <div className="flex flex-wrap gap-3">
        <Button disabled={disabled} onClick={onSure}>
          {t("yes")}
        </Button>
        <Button variant="outline" disabled={disabled} onClick={() => setAsked(false)}>
          {t("no")}
        </Button>
      </div>
    </div>
  );
}
