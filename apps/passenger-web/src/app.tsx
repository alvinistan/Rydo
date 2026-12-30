import { Private, type WebApp } from "@marketplace/web-core";
import type { ReactElement } from "react";
import { BookingPage } from "./booking-page";
import { CheckoutPage } from "./checkout-page";
import { HomePage } from "./home-page";
import { MyTripsPage } from "./my-trips-page";
import { PayPage } from "./pay-page";
import { ResultsPage } from "./results-page";
import { TripPage } from "./trip-page";
import { AboutPage } from "./share/about-page";
import { CarPage } from "./share/car-page";
import { FeaturesPage } from "./share/features-page";
import { LicencePage } from "./share/licence-page";
import { NewCarPage } from "./share/new-car-page";
import { SharePage } from "./share/share-page";

const own = (page: ReactElement) => <Private>{page}</Private>;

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
    { path: "/trips/:id/book", element: own(<CheckoutPage />) },
    { path: "/bookings/:id/pay", element: own(<PayPage />) },
    { path: "/bookings/:id", element: own(<BookingPage />) },
    { path: "/my-trips", element: own(<MyTripsPage />) },
    { path: "/share-your-car", element: <SharePage /> },
    { path: "/share-your-car/about", element: own(<AboutPage />) },
    { path: "/share-your-car/licence", element: own(<LicencePage />) },
    { path: "/share-your-car/cars/new", element: own(<NewCarPage />) },
    { path: "/share-your-car/cars/:id", element: own(<CarPage />) },
    { path: "/share-your-car/cars/:id/features", element: own(<FeaturesPage />) },
  ],
};
