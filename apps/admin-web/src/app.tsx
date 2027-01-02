import type { WebApp } from "@marketplace/web-core";
import { AuditPage } from "./audit/page";
import { BookingPage } from "./booking-desk/booking-page";
import { FindPage } from "./booking-desk/find-page";
import { HoldsPage } from "./booking-desk/holds-page";
import { ApprovalsPage } from "./car-sharing/approvals-page";
import { BookingsPage } from "./car-sharing/bookings-page";
import { RecordPage } from "./car-sharing/record-page";
import { ReviewsPage as CarReviewsPage } from "./car-sharing/reviews-page";
import { ReportedPage } from "./car-sharing/reported-page";
import { TodayPage } from "./car-sharing/today-page";
import { TripsPage } from "./car-sharing/trips-page";
import { CataloguePage } from "./catalogue/catalogue-page";
import { BankAccountPage } from "./checks/bank-account-page";
import { CarOwnerPage } from "./checks/car-owner-page";
import { CompanyPage } from "./checks/company-page";
import { DashboardPage } from "./checks/dashboard-page";
import { DriverPage } from "./checks/driver-page";
import { ListPage } from "./checks/list-page";
import { SharedCarPage } from "./checks/shared-car-page";
import { VehiclePage } from "./checks/vehicle-page";
import { Alarm } from "./help/alarm";
import { HelpCasePage, HelpCasesPage } from "./help/pages";
import { MovePage, MovesPage } from "./moves-page";
import { MoneyPage } from "./money-page";
import { TripSeatsPage } from "./trips/trip-seats-page";
import { VanTripsPage } from "./trips/trips-page";
import { TripMoneyPage } from "./trip-money-page";
import { DepositsPage } from "./deposits-page";
import { PassengerReleasesPage } from "./passenger-releases-page";
import { PayoutPage } from "./payout-page";
import { PayoutsPage } from "./payouts-page";
import { PlacesPage } from "./places/places-page";
import { DifferencesPage } from "./differences-page";
import { RefundsPage } from "./refunds-page";
import { ReviewsPage } from "./reviews-page";
import { ExtraChargesPage } from "./rules/extra-charges-page";
import { RulesHistoryPage } from "./rules/history-page";
import { RulesPage } from "./rules/rules-page";
import { Gate, INVITATION, InvitationPage } from "./staff/invitation-page";
import { StaffPage } from "./staff/staff-page";

export const adminApp: WebApp = {
  id: "ADMIN_WEB",
  name: "appAdmin",
  welcome: "adminWelcome",
  layout: "side",
  gate: <Gate />,
  above: <Alarm />,
  home: <DashboardPage />,
  navigation: [
    { to: "/help", label: "adminHelp" },
    { to: "/bookings", label: "manageTitle" },
    { to: "/ticket-holds", label: "manageHolds" },
    { to: "/companies", label: "adminCompanies" },
    { to: "/drivers", label: "adminDrivers" },
    { to: "/vehicles", label: "adminVehicles" },
    { to: "/bank-accounts", label: "adminBankAccounts" },
    { to: "/reviews", label: "adminReviews" },
    { to: "/trips", label: "adminTrips" },
    { to: "/passenger-information", label: "relTitle" },
    { to: "/transfers", label: "adminMoves" },
    { to: "/price-differences", label: "adminDifferences" },
    { to: "/refunds", label: "adminRefunds" },
    { to: "/deposits", label: "adminDeposits" },
    { to: "/payouts", label: "adminPayouts" },
    { to: "/vehicle-catalogue", label: "adminCatalogue" },
    { to: "/places", label: "adminPlaces" },
    { to: "/business-rules", label: "rules" },
    { to: "/extra-charges", label: "extraMany" },
    { to: "/car-sharing/today", label: "todayTitle" },
    { to: "/car-owners", label: "adminCarOwners" },
    { to: "/shared-cars", label: "adminSharedCars" },
    { to: "/car-sharing/trips", label: "deskTrips" },
    { to: "/car-sharing/bookings", label: "deskBookings" },
    { to: "/car-sharing/reviews", label: "adminCarReviews" },
    { to: "/car-sharing/reported-people", label: "reportedTitle" },
    { to: "/car-sharing/payouts", label: "ruleOwnerPayout" },
    { to: "/car-sharing/approvals", label: "adminCarSharingApprovals" },
    { to: "/staff", label: "teamTitle" },
    { to: "/audit-log", label: "adminAudit" },
  ],
  routes: [
    { path: "/help", element: <HelpCasesPage /> },
    { path: "/help/:id", element: <HelpCasePage /> },
    { path: "/companies", element: <ListPage kind="companies" /> },
    { path: "/companies/:id", element: <CompanyPage /> },
    { path: "/drivers", element: <ListPage kind="drivers" /> },
    { path: "/drivers/:id", element: <DriverPage /> },
    { path: "/vehicles", element: <ListPage kind="vehicles" /> },
    { path: "/vehicles/:id", element: <VehiclePage /> },
    { path: "/bank-accounts", element: <ListPage kind="bank-accounts" /> },
    { path: "/bank-accounts/:id", element: <BankAccountPage /> },
    { path: "/car-owners", element: <ListPage kind="car-owners" /> },
    { path: "/car-owners/:id", element: <CarOwnerPage /> },
    { path: "/shared-cars", element: <ListPage kind="shared-cars" /> },
    { path: "/shared-cars/:id", element: <SharedCarPage /> },
    { path: "/reviews", element: <ReviewsPage /> },
    { path: "/passenger-information", element: <PassengerReleasesPage /> },
    { path: "/transfers", element: <MovesPage /> },
    { path: "/transfers/:id", element: <MovePage /> },
    { path: "/price-differences", element: <DifferencesPage /> },
    { path: "/refunds", element: <RefundsPage /> },
    { path: "/deposits", element: <DepositsPage /> },
    { path: "/payouts", element: <PayoutsPage key="vans" service="VAN" /> },
    { path: "/car-sharing/payouts", element: <PayoutsPage key="cars" service="CAR_SHARING" /> },
    { path: "/payouts/:id", element: <PayoutPage /> },
    { path: "/trips", element: <VanTripsPage /> },
    { path: "/trips/:id/seats", element: <TripSeatsPage /> },
    { path: "/trips/:id/money", element: <TripMoneyPage /> },
    { path: "/bookings", element: <FindPage /> },
    { path: "/bookings/:reference", element: <BookingPage /> },
    { path: "/ticket-holds", element: <HoldsPage /> },
    { path: "/bookings/:reference/money", element: <MoneyPage /> },
    { path: "/vehicle-catalogue", element: <CataloguePage /> },
    { path: "/places", element: <PlacesPage /> },
    { path: "/business-rules", element: <RulesPage /> },
    { path: "/extra-charges", element: <ExtraChargesPage /> },
    { path: "/business-rules/history", element: <RulesHistoryPage /> },
    { path: "/staff", element: <StaffPage /> },
    { path: INVITATION, element: <InvitationPage /> },
    { path: "/audit-log", element: <AuditPage /> },
    { path: "/car-sharing/today", element: <TodayPage /> },
    { path: "/car-sharing/reported-people", element: <ReportedPage /> },
    { path: "/car-sharing/trips", element: <TripsPage /> },
    { path: "/car-sharing/bookings", element: <BookingsPage /> },
    { path: "/car-sharing/bookings/:reference", element: <RecordPage /> },
    { path: "/car-sharing/reviews", element: <CarReviewsPage /> },
    { path: "/car-sharing/approvals", element: <ApprovalsPage /> },
  ],
};
