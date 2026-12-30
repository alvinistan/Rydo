import { Private, type WebApp } from "@marketplace/web-core";
import { BankPage } from "./bank-page";
import { DashboardPage } from "./dashboard-page";
import { DriversPage } from "./drivers-page";
import { RegistrationPage } from "./registration-page";
import { VehiclePage } from "./vehicle-page";
import { VehiclesPage } from "./vehicles-page";

export const ownerApp: WebApp = {
  id: "OWNER_WEB",
  name: "appOwner",
  welcome: "ownerWelcome",
  layout: "side",
  home: <DashboardPage />,
  navigation: [
    { to: "/registration", label: "ownRegistration" },
    { to: "/bank-account", label: "ownBank" },
    { to: "/vehicles", label: "ownVehicles" },
    { to: "/drivers", label: "ownDrivers" },
  ],
  routes: [
    { path: "/registration", element: <Private><RegistrationPage /></Private> },
    { path: "/bank-account", element: <Private><BankPage /></Private> },
    { path: "/vehicles", element: <Private><VehiclesPage /></Private> },
    { path: "/vehicles/:id", element: <Private><VehiclePage /></Private> },
    { path: "/drivers", element: <Private><DriversPage /></Private> },
  ],
};
