import { Button, Card, Facts, MessagePage, Panel, Pill } from "@marketplace/design-system";
import { SeatPlan, useDates, useMoney, Waiting } from "@marketplace/web-core";
import { useState } from "react";
import { useTranslation } from "react-i18next";
import { Link, useNavigate, useParams, useSearchParams } from "react-router";
import { bookingErrors, chosenStops, type Detail, useOffer } from "./api";
import { RatedCompany } from "./ratings";
import { RouteLine } from "./route-line";
import { pick, readSearch, writeSearch } from "./search";

export function TripPage() {
  const { id = "" } = useParams();
  const { data, error, isFetching, refetch } = useOffer(id);
  const { t } = useTranslation();
  // Hired as a full van, or sold only that way.
  if (data && data.offer.seatPrice === undefined) {
    return (
      <MessagePage title={t("errorTripGone")}>
        <Button asChild>
          <Link to="/">{t("goHome")}</Link>
        </Button>
      </MessagePage>
    );
  }
  if (data) return <Trip detail={data} />;
  return <Waiting error={isFetching ? undefined : error} retry={refetch} own={bookingErrors} />;
}

function Trip({ detail }: { detail: Detail }) {
  const { offer, seats, description } = detail;
  const { t } = useTranslation();
  const { today, calendarDay, dayOfWeek } = useDates();
  const money = useMoney();
  const go = useNavigate();
  const [params] = useSearchParams();
  const search = readSearch(params, today);
  const { on, off } = chosenStops(detail, params);
  const [chosen, setChosen] = useState<number[]>([]);
  // Somebody else may have taken a chosen seat meanwhile.
  const kept = chosen.filter((seatNo) => seats.some((seat) => seat.seatNo === seatNo && seat.state === "AVAILABLE"));
  const mine = seats.filter((seat) => kept.includes(seat.seatNo));
  const untouched = seats.every((seat) => seat.state !== "BOOKED" && seat.state !== "HELD");
  const ready = mine.length === search.people;
  return (
    <div className="flex flex-col gap-5">
      {search.from && (
        <Link to={`/trips?${writeSearch(search)}`} className="flex min-h-11 items-center self-start font-semibold text-blue-dark underline">
          {t("findBack", { day: dayOfWeek(calendarDay(on.at)) })}
        </Link>
      )}
      <div className="flex flex-col gap-5 lg:flex-row lg:items-start">
        <Card className="flex flex-1 flex-col gap-4 px-3 sm:px-6">
          <h1 className="text-2xl font-bold">{t("seatChoose", { count: search.people })}</h1>
          <SeatPlan
            seats={seats}
            isChosen={(seat) => kept.includes(seat.seatNo)}
            canPick={(seat) => seat.state === "AVAILABLE" || kept.includes(seat.seatNo)}
            onPick={(seat) => setChosen(pick(kept, seat.seatNo, search.people))}
          />
          {seats.some((seat) => seat.state === "HELD") && <p className="text-sm text-muted">{t("seatHoldNote")}</p>}
          {seats.some((seat) => seat.ladies) && <p className="text-sm text-muted">{t("seatWomenNote")}</p>}
          {untouched && offer.wholeVehiclePrice !== undefined && <p className="text-sm text-muted">{t("seatFirstNote")}</p>}
        </Card>
        <div className="flex min-w-0 flex-1 flex-col gap-5">
          <Panel title={offer.vehicle} action={<Pill tone="good">{t("findVerified")}</Pill>}>
            <RatedCompany trip={offer.id} company={offer.company} rating={offer.rating} />
            <RouteLine on={on} off={off} />
            <p>
              {[
                t(offer.airConditioned ? "findAc" : "findNoAc"),
                t("tripSeatCount", { count: offer.seats }),
                ...(offer.luggagePieces === undefined ? [] : [t("findBags", { count: offer.luggagePieces })]),
              ].join(" · ")}
            </p>
            {description && <p className="wrap-anywhere">{description}</p>}
          </Panel>
          <Panel title={t("payYourSeats")}>
            <Facts
              rows={[
                [t("payYourSeats"), mine.length > 0 ? mine.map((seat) => seat.label).join(", ") : t("seatNoneChosen")],
                [t("payEachSeat"), money(offer.seatPrice ?? 0)],
                [t("payTotal"), money((offer.seatPrice ?? 0) * mine.length)],
              ]}
            />
            <Button disabled={!ready} onClick={() => void go(`/trips/${offer.id}/book?${writeSearch(search)}&on=${on.id}&off=${off.id}&seats=${mine.map((seat) => seat.seatNo).join(",")}`)}>
              {ready ? t("goOn") : t("seatChoose", { count: search.people })}
            </Button>
          </Panel>
          <Panel title={t("tripCancelling")}>
            <p className="text-muted">{t("tripCancelTerms", { hours: offer.freeCancellationHours, percent: offer.lateRefundPercent })}</p>
          </Panel>
          <Notice />
        </div>
      </div>
    </div>
  );
}

export function Notice() {
  const { t } = useTranslation();
  return (
    <section className="flex flex-col gap-1 rounded-2xl bg-blue/10 p-4">
      <h2 className="font-bold">{t("noticeTitle")}</h2>
      <p>{t("noticeText")}</p>
      <p className="font-semibold">{t("noticeRight")}</p>
    </section>
  );
}
