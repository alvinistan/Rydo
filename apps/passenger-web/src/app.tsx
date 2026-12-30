import { Private, type WebApp } from "@marketplace/web-core";
import { BookingPage } from "./booking-page";
import { CheckoutPage } from "./checkout-page";
import { HomePage } from "./home-page";
import { MyTripsPage } from "./my-trips-page";
import { PayPage } from "./pay-page";
import { ResultsPage } from "./results-page";
import { TripPage } from "./trip-page";

export const passengerApp: WebApp = {
  id: "PASSENGER_WEB",
  name: "appPassenger",
  welcome: "passengerWelcome",
  home: <HomePage />,
  navigation: [
    { to: "/trips", label: "goSeats" },
    { to: "/my-trips", label: "mineTitle" },
  ],
  routes: [
    { path: "/trips", element: <ResultsPage /> },
    { path: "/trips/:id", element: <TripPage /> },
    { path: "/trips/:id/book", element: <Private><CheckoutPage /></Private> },
    { path: "/bookings/:id/pay", element: <Private><PayPage /></Private> },
    { path: "/bookings/:id", element: <Private><BookingPage /></Private> },
    { path: "/my-trips", element: <Private><MyTripsPage /></Private> },
  ],
};
