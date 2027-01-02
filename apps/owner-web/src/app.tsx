import { type Alert, Private, type WebApp } from "@marketplace/web-core";
import { AskedPage } from "./asked-page";
import { BankPage } from "./bank-page";
import { BookingsPage } from "./bookings-page";
import { DashboardPage } from "./dashboard-page";
import { DriversPage } from "./drivers-page";
import { EarningsPage, StatementPage } from "./earnings-page";
import { RegistrationPage } from "./registration-page";
import { ReviewsPage } from "./reviews-page";
import { SettingsPage } from "./settings-page";
import { HirePage } from "./trips/hire-page";
import { MovePage } from "./trips/move-page";
import { SchedulePage } from "./trips/schedule-page";
import { ServicesPage } from "./trips/services-page";
import { NewTripPage } from "./trips/trip-form";
import { TripPage } from "./trips/trip-page";
import { TripsPage } from "./trips/trips-page";
import { VehiclePage } from "./vehicle-page";
import { VehiclesPage } from "./vehicles-page";

/** What a notification opens. */
export function opens({ link, linkId }: Alert): string | undefined {
  switch (link) {
    case "TRIP":
      return `/trips/${linkId}`;
    case "HIRE_LEADS":
      return "/full-van-hire";
    case "HELP":
      return `/complaints/${linkId}`;
    case "REVIEWS":
      return "/reviews";
    case "EARNINGS":
      return "/earnings";
    case "COMPANY":
      return "/registration";
    case "BANK_ACCOUNT":
      return "/bank-account";
    case "DRIVER":
      return "/drivers";
    case "VEHICLE":
      return `/vehicles/${linkId}`;
    default:
      return undefined;
  }
}

export const ownerApp: WebApp = {
  id: "OWNER_WEB",
  name: "appOwner",
  welcome: "ownerWelcome",
  layout: "side",
  home: <DashboardPage />,
  alerts: { audience: ["COMPANY"], open: opens },
  navigation: [
    { to: "/registration", label: "ownRegistration" },
    { to: "/bank-account", label: "ownBank" },
    { to: "/vehicles", label: "ownVehicles" },
    { to: "/drivers", label: "ownDrivers" },
    { to: "/schedules", label: "tripSchedules" },
    { to: "/trips", label: "tripTrips" },
    { to: "/new-return-trip", label: "tripReturnTrips" },
    { to: "/daily-services", label: "serviceTitle" },
    { to: "/full-van-hire", label: "leadTitle" },
    { to: "/bookings", label: "bookingsTitle" },
    { to: "/earnings", label: "earnTitle" },
    { to: "/reviews", label: "ownReviews" },
    { to: "/alerts", label: "alertsTitle" },
    { to: "/settings", label: "ownSettings" },
  ],
  routes: [
    { path: "/registration", element: <Private><RegistrationPage /></Private> },
    { path: "/bank-account", element: <Private><BankPage /></Private> },
    { path: "/vehicles", element: <Private><VehiclesPage /></Private> },
    { path: "/vehicles/:id", element: <Private><VehiclePage /></Private> },
    { path: "/drivers", element: <Private><DriversPage /></Private> },
    { path: "/schedules", element: <Private><SchedulePage /></Private> },
    { path: "/trips", element: <Private><TripsPage /></Private> },
    { path: "/trips/:id", element: <Private><TripPage /></Private> },
    { path: "/trips/:id/move", element: <Private><MovePage /></Private> },
    { path: "/new-return-trip", element: <Private><NewTripPage /></Private> },
    { path: "/full-van-hire", element: <Private><HirePage /></Private> },
    { path: "/bookings", element: <Private><BookingsPage /></Private> },
    { path: "/earnings", element: <Private><EarningsPage /></Private> },
    { path: "/earnings/:id", element: <Private><StatementPage /></Private> },
    { path: "/complaints/:id", element: <Private><AskedPage /></Private> },
    { path: "/reviews", element: <Private><ReviewsPage /></Private> },
    { path: "/settings", element: <Private><SettingsPage /></Private> },
    { path: "/daily-services", element: <Private><ServicesPage /></Private> },
  ],
};
