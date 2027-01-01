import { type Alert, Private, type WebApp } from "@marketplace/web-core";
import type { ReactElement } from "react";
import { BookingPage } from "./booking-page";
import { CheckoutPage } from "./checkout-page";
import { AskHelpPage, HelpPage, HelpTicketPage } from "./help/pages";
import { AskPage } from "./hire/ask-page";
import { AcceptPage, VanCheckoutPage } from "./hire/contact-page";
import { ExtraPage } from "./hire/extras";
import { QuotesPage } from "./hire/quotes-page";
import { VanListPage } from "./hire/van-list-page";
import { VanPage } from "./hire/van-page";
import { HomePage } from "./home-page";
import { MovedPage, OtherTripPage, RefusePage } from "./move-pages";
import { MyTripsPage } from "./my-trips-page";
import { PayPage } from "./pay-page";
import { CancelPage } from "./refunds";
import { ContactPage } from "./rides/contact-page";
import { CarCancelPage } from "./rides/car-cancel-page";
import { EarningsPage } from "./rides/earnings-page";
import { RatePage as RateVanPage, ReviewsPage } from "./ratings";
import { ResultsPage } from "./results-page";
import { TripPage } from "./trip-page";
import { CarBookingPage } from "./rides/car-booking-page";
import { CarCheckoutPage } from "./rides/car-checkout-page";
import { CarPayPage } from "./rides/car-pay-page";
import { CarRidesPage } from "./rides/car-rides-page";
import { CarOfferPage } from "./rides/car-offer-page";
import { MakeOfferPage } from "./rides/make-offer-page";
import { PayoutPage, PayoutsPage } from "./rides/payout-pages";
import { AskPlacePage } from "./rides/places";
import { PriceOfferPage } from "./rides/price-offer-page";
import { PriceOffersPage } from "./rides/price-offers-page";
import { FollowCarPage, TrackCarPage } from "./rides/car-track-pages";
import { CarsPage } from "./rides/cars-page";
import { ReportPage, SafetyPage } from "./rides/safety-pages";
import { MyReviewsPage, OwnerProfilePage, RatePage } from "./rides/reviews";
import { MyRidesPage } from "./rides/my-rides-page";
import { NewRidePage } from "./rides/ride-form";
import { RidePage } from "./rides/ride-page";
import { WeeklyPage } from "./rides/weekly-page";
import { AboutPage } from "./share/about-page";
import { CarPage } from "./share/car-page";
import { FeaturesPage } from "./share/features-page";
import { LicencePage } from "./share/licence-page";
import { NewCarPage } from "./share/new-car-page";
import { SharePage } from "./share/share-page";
import { FollowPage, TrackPage } from "./tracking/pages";

const own = (page: ReactElement) => <Private>{page}</Private>;

/** What a notification opens. */
export function opens({ link, linkId, audience }: Alert): string | undefined {
  switch (link) {
    case "BOOKING":
      return `/bookings/${linkId}`;
    case "HIRE_REQUEST":
      return `/hire/${linkId}`;
    case "CAR_BOOKINGS":
      return "/my-car-rides";
    case "CAR_OFFERS":
      return audience === "CAR_OWNER" ? "/share-your-car/offers" : "/car-offers";
    case "CAR_TRIPS":
      return "/share-your-car/trips";
    case "CAR_TRIP":
      return audience === "CAR_OWNER" ? `/share-your-car/trips/${linkId}` : `/cars/${linkId}`;
    case "CAR_REVIEWS":
      return "/share-your-car/reviews";
    case "CAR_MESSAGES":
      return audience === "CAR_OWNER" ? `/share-your-car/messages/${linkId}` : `/car-bookings/${linkId}/messages`;
    case "EARNINGS":
      return "/share-your-car/payouts";
    case "CAR_REGISTRATION":
      return "/share-your-car";
    case "HELP":
      return `/help/${linkId}`;
    default:
      return undefined;
  }
}

export const passengerApp: WebApp = {
  id: "PASSENGER_WEB",
  name: "appPassenger",
  welcome: "passengerWelcome",
  home: <HomePage />,
  alerts: { audience: ["PASSENGER", "CAR_OWNER"], open: opens },
  navigation: [
    { to: "/trips", label: "goSeats" },
    { to: "/full-van", label: "goVan" },
    { to: "/my-trips", label: "mineTitle" },
    { to: "/help", label: "helpTitle" },
  ],
  routes: [
    { path: "/trips", element: <ResultsPage /> },
    { path: "/trips/:id", element: <TripPage /> },
    { path: "/trips/:id/reviews", element: <ReviewsPage /> },
    { path: "/trips/:id/book", element: own(<CheckoutPage />) },
    { path: "/full-van", element: <VanListPage /> },
    { path: "/full-van/:id", element: <VanPage /> },
    { path: "/full-van/:id/book", element: own(<VanCheckoutPage />) },
    { path: "/hire", element: own(<AskPage />) },
    { path: "/hire/:id", element: own(<QuotesPage />) },
    { path: "/hire/:id/accept/:quoteId", element: own(<AcceptPage />) },
    { path: "/bookings/:id/pay", element: own(<PayPage />) },
    { path: "/bookings/:id/extras/:chargeId", element: own(<ExtraPage />) },
    { path: "/bookings/:id/move", element: own(<MovedPage />) },
    { path: "/bookings/:id/move/other", element: own(<OtherTripPage />) },
    { path: "/bookings/:id/move/refuse", element: own(<RefusePage />) },
    { path: "/bookings/:id/cancel", element: own(<CancelPage />) },
    { path: "/bookings/:id/rate", element: own(<RateVanPage />) },
    { path: "/bookings/:id/track", element: own(<TrackPage />) },
    { path: "/help", element: <HelpPage /> },
    { path: "/help/new", element: own(<AskHelpPage />) },
    { path: "/help/:id", element: own(<HelpTicketPage />) },
    { path: "/follow", element: <FollowPage /> },
    { path: "/follow-car", element: <FollowCarPage /> },
    { path: "/bookings/:id", element: own(<BookingPage />) },
    { path: "/my-trips", element: own(<MyTripsPage />) },
    { path: "/cars", element: <CarsPage /> },
    { path: "/cars/:id", element: <CarOfferPage /> },
    { path: "/cars/:id/owner", element: <OwnerProfilePage /> },
    { path: "/cars/:id/book", element: own(<CarCheckoutPage />) },
    { path: "/cars/:id/offer", element: own(<MakeOfferPage />) },
    { path: "/cars/:id/place", element: own(<AskPlacePage />) },
    { path: "/car-offers", element: own(<PriceOffersPage side="passenger" />) },
    { path: "/car-offers/:id", element: own(<PriceOfferPage key="passenger" side="passenger" />) },
    { path: "/share-your-car/offers", element: own(<PriceOffersPage side="owner" />) },
    { path: "/share-your-car/offers/:id", element: own(<PriceOfferPage key="owner" side="owner" />) },
    { path: "/car-bookings/:id/pay", element: own(<CarPayPage />) },
    { path: "/car-bookings/:id", element: own(<CarBookingPage />) },
    { path: "/car-bookings/:id/track", element: own(<TrackCarPage />) },
    { path: "/car-bookings/:id/safety", element: own(<SafetyPage key="passenger" side="passenger" />) },
    { path: "/car-bookings/:id/report", element: own(<ReportPage key="passenger" side="passenger" />) },
    { path: "/car-bookings/:id/messages", element: own(<ContactPage key="passenger" side="passenger" />) },
    { path: "/car-bookings/:id/rate", element: own(<RatePage key="passenger" side="passenger" />) },
    { path: "/car-bookings/:id/cancel", element: own(<CarCancelPage />) },
    { path: "/share-your-car/earnings", element: own(<EarningsPage />) },
    { path: "/share-your-car/payouts", element: own(<PayoutsPage />) },
    { path: "/share-your-car/payouts/:id", element: own(<PayoutPage />) },
    { path: "/my-car-rides", element: own(<CarRidesPage />) },
    { path: "/share-your-car/trips", element: own(<MyRidesPage />) },
    { path: "/share-your-car/trips/new", element: own(<NewRidePage />) },
    { path: "/share-your-car/trips/:id", element: own(<RidePage />) },
    { path: "/share-your-car/trips/:id/safety", element: own(<SafetyPage key="owner" side="owner" />) },
    { path: "/share-your-car/trips/:trip/report/:id", element: own(<ReportPage key="owner" side="owner" />) },
    { path: "/share-your-car/messages/:id", element: own(<ContactPage key="owner" side="owner" />) },
    { path: "/share-your-car/reviews", element: own(<MyReviewsPage />) },
    { path: "/share-your-car/reviews/:id", element: own(<RatePage key="owner" side="owner" />) },
    { path: "/share-your-car/weekly/:id", element: own(<WeeklyPage />) },
    { path: "/share-your-car", element: <SharePage /> },
    { path: "/share-your-car/about", element: own(<AboutPage />) },
    { path: "/share-your-car/licence", element: own(<LicencePage />) },
    { path: "/share-your-car/cars/new", element: own(<NewCarPage />) },
    { path: "/share-your-car/cars/:id", element: own(<CarPage />) },
    { path: "/share-your-car/cars/:id/features", element: own(<FeaturesPage />) },
  ],
};
