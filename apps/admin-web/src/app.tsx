import type { WebApp } from "@marketplace/web-core";
import { ApprovalsPage } from "./car-sharing/approvals-page";
import { CataloguePage } from "./catalogue/catalogue-page";

export const adminApp: WebApp = {
  name: "appAdmin",
  welcome: "adminWelcome",
  layout: "side",
  navigation: [
    { to: "/vehicle-catalogue", label: "adminCatalogue" },
    { to: "/car-sharing/approvals", label: "adminCarSharingApprovals" },
  ],
  routes: [
    { path: "/vehicle-catalogue", element: <CataloguePage /> },
    { path: "/car-sharing/approvals", element: <ApprovalsPage /> },
  ],
};
