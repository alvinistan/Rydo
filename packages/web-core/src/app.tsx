import type { MessageKey } from "@marketplace/localization";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { StrictMode } from "react";
import { createRoot } from "react-dom/client";
import { I18nextProvider } from "react-i18next";
import { createBrowserRouter, type RouteObject } from "react-router";
import { RouterProvider } from "react-router/dom";
import { i18n, startI18n } from "./i18n";
import { ErrorPage, HomePage, NotFoundPage } from "./pages";
import { type NavigationItem, Shell } from "./shell";

export interface WebApp {
  name: MessageKey;
  welcome: MessageKey;
  navigation: NavigationItem[];
  /** The company and admin websites have their menu at the side. */
  layout?: "top" | "side";
  routes: RouteObject[];
}

export function appRoutes({ name, welcome, navigation, layout = "top", routes }: WebApp): RouteObject[] {
  return [
    {
      element: <Shell appName={name} layout={layout} navigation={[{ to: "/", label: "home" }, ...navigation]} />,
      errorElement: <ErrorPage />,
      children: [
        {
          errorElement: <ErrorPage />,
          children: [{ index: true, element: <HomePage welcome={welcome} /> }, ...routes, { path: "*", element: <NotFoundPage /> }],
        },
      ],
    },
  ];
}

export async function startWebApp(app: WebApp) {
  await startI18n();
  const root = document.getElementById("root");
  if (!root) throw new Error("index.html has no #root element");
  createRoot(root).render(
    <StrictMode>
      <I18nextProvider i18n={i18n}>
        <QueryClientProvider client={new QueryClient()}>
          <RouterProvider router={createBrowserRouter(appRoutes(app))} />
        </QueryClientProvider>
      </I18nextProvider>
    </StrictMode>,
  );
}
