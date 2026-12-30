import { Button } from "@marketplace/design-system";
import { HomePage, Private, type WebApp } from "@marketplace/web-core";
import type { ReactElement } from "react";
import { useTranslation } from "react-i18next";
import { Link } from "react-router";
import { AboutPage } from "./share/about-page";
import { CarPage } from "./share/car-page";
import { FeaturesPage } from "./share/features-page";
import { LicencePage } from "./share/licence-page";
import { NewCarPage } from "./share/new-car-page";
import { SharePage } from "./share/share-page";

const own = (page: ReactElement) => <Private>{page}</Private>;

/** Until the approved home page is built, this is the way to the registration. The approved menu has no entry for it. */
function Home() {
  const { t } = useTranslation();
  return (
    <div className="flex flex-col items-start gap-8">
      <HomePage welcome="passengerWelcome" />
      <Button asChild variant="outline">
        <Link to="/share-your-car">{t("shareCar")}</Link>
      </Button>
    </div>
  );
}

export const passengerApp: WebApp = {
  id: "PASSENGER_WEB",
  name: "appPassenger",
  welcome: "passengerWelcome",
  navigation: [],
  home: <Home />,
  routes: [
    { path: "/share-your-car", element: <SharePage /> },
    { path: "/share-your-car/about", element: own(<AboutPage />) },
    { path: "/share-your-car/licence", element: own(<LicencePage />) },
    { path: "/share-your-car/cars/new", element: own(<NewCarPage />) },
    { path: "/share-your-car/cars/:id", element: own(<CarPage />) },
    { path: "/share-your-car/cars/:id/features", element: own(<FeaturesPage />) },
  ],
};
