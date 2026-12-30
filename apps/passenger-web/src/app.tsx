import { Private, type WebApp } from "@marketplace/web-core";
import type { ReactElement } from "react";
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
  navigation: [{ to: "/share-your-car", label: "shareCar" }],
  routes: [
    { path: "/share-your-car", element: <SharePage /> },
    { path: "/share-your-car/about", element: own(<AboutPage />) },
    { path: "/share-your-car/licence", element: own(<LicencePage />) },
    { path: "/share-your-car/cars/new", element: own(<NewCarPage />) },
    { path: "/share-your-car/cars/:id", element: own(<CarPage />) },
    { path: "/share-your-car/cars/:id/features", element: own(<FeaturesPage />) },
  ],
};
