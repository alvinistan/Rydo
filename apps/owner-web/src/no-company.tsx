import { Button, MessagePage } from "@marketplace/design-system";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";

/** Vehicles, drivers and the bank account belong to a company, so that comes first. */
export function NoCompany() {
  const { t } = useTranslation();
  return (
    <MessagePage title={t("ownTodoStart")}>
      <p className="text-muted">{t("ownOneAccountHelp")}</p>
      <Button asChild>
        <Link to="/registration">{t("ownRegisterTitle")}</Link>
      </Button>
    </MessagePage>
  );
}
