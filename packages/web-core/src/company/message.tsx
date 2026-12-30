import { useTranslation } from "react-i18next";

/** What an admin wrote after a check. */
export function Message({ text }: { text: string }) {
  const { t } = useTranslation();
  return (
    <div className="flex flex-col gap-0.5 rounded-xl bg-orange/10 p-4 text-orange-text">
      <span className="font-bold">{t("ownFromUs")}</span>
      <p className="break-words">{text}</p>
    </div>
  );
}
