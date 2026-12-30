import type { WebApp } from "@marketplace/web-core";
import { ApprovalsPage } from "./car-sharing/approvals-page";
import { CataloguePage } from "./catalogue/catalogue-page";
import { RulesHistoryPage } from "./rules/history-page";
import { RulesPage } from "./rules/rules-page";
import { StaffLogin } from "./staff-login";

export const adminApp: WebApp = {
  id: "ADMIN_WEB",
  name: "appAdmin",
  welcome: "adminWelcome",
  layout: "side",
  gate: <StaffLogin />,
  navigation: [
    { to: "/vehicle-catalogue", label: "adminCatalogue" },
    { to: "/business-rules", label: "rules" },
    { to: "/car-sharing/approvals", label: "adminCarSharingApprovals" },
  ],
  routes: [
    { path: "/vehicle-catalogue", element: <CataloguePage /> },
    { path: "/business-rules", element: <RulesPage /> },
    { path: "/business-rules/history", element: <RulesHistoryPage /> },
    { path: "/car-sharing/approvals", element: <ApprovalsPage /> },
  ],
};
