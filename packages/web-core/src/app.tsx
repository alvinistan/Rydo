import type { MessageKey } from "@marketplace/localization";
import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { type ReactElement, StrictMode } from "react";
import { createRoot } from "react-dom/client";
import { I18nextProvider } from "react-i18next";
import { createBrowserRouter, type RouteObject } from "react-router";
import { RouterProvider } from "react-router/dom";
import { AccountPage } from "./account-page";
import { i18n, startI18n } from "./i18n";
import { LoginPage } from "./login-page";
import { ErrorPage, HomePage, NotFoundPage } from "./pages";
import { type AppId, startSession } from "./session";
import { type NavigationItem, Shell } from "./shell";

export interface WebApp {
  id: AppId;
  name: MessageKey;
  welcome: MessageKey;
  navigation: NavigationItem[];
  /** The company and admin websites have their menu at the side. */
  layout?: "top" | "side";
  routes: RouteObject[];
  /** In place of the welcome page. */
  home?: ReactElement;
  /** Shown in place of every page until someone logs in. Without it the website is open and has a login page. */
  gate?: ReactElement;
}

export function appRoutes({ name, welcome, navigation, layout = "top", routes, gate, home }: WebApp): RouteObject[] {
  return [
    {
      element: <Shell appName={name} layout={layout} gate={gate} navigation={[{ to: "/", label: "home" }, ...navigation]} />,
      errorElement: <ErrorPage />,
      children: [
        {
          errorElement: <ErrorPage />,
          children: [
            { index: true, element: home ?? <HomePage welcome={welcome} /> },
            { path: "/account", element: <AccountPage /> },
            ...(gate ? [] : [{ path: "/login", element: <LoginPage /> }]),
            ...routes,
            { path: "*", element: <NotFoundPage /> },
          ],
        },
      ],
    },
  ];
}

export async function startWebApp(app: WebApp) {
  await startI18n();
  void startSession(app.id);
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
