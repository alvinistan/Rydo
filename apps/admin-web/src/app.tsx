import type { WebApp } from "@marketplace/web-core";
import { CataloguePage } from "./catalogue/catalogue-page";

export const adminApp: WebApp = {
  name: "appAdmin",
  welcome: "adminWelcome",
  layout: "side",
  navigation: [{ to: "/vehicle-catalogue", label: "adminCatalogue" }],
  routes: [{ path: "/vehicle-catalogue", element: <CataloguePage /> }],
};
