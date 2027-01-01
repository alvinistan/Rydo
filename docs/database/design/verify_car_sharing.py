#!/usr/bin/env python3
"""Checks the rules of car-sharing.sql on a real PostgreSQL server.

Usage: createdb car_sharing_check
       python3 verify_car_sharing.py "dbname=car_sharing_check user=postgres"

The database must be empty; the script loads schema.sql and car-sharing.sql.
book() and pay() are the transactions that the Car Sharing service will run.
"""
import datetime, itertools, pathlib, sys, threading
import psycopg
from psycopg import errors
from psycopg.types.json import Json

DSN = sys.argv[1]
ids = itertools.count(1)
failures = total = 0
BASE = datetime.date.today() + datetime.timedelta(days=60)


def connect():
    return psycopg.connect(DSN)


def one(c, sql, *args):
    return c.execute(sql, args).fetchone()[0]


def check(name, ok, detail=""):
    global failures, total
    total += 1
    failures += not ok
    print(f"{'PASS' if ok else 'FAIL'}  {name}{'  (' + str(detail) + ')' if detail else ''}")


def refused(name, reason, work):
    """Runs work(connection) and expects the database to refuse it for this reason."""
    try:
        with connect() as c:
            work(c)
    except psycopg.Error as e:
        check(name, reason in str(e), str(e).splitlines()[0])
    else:
        check(name, False, "was accepted")


def race(n, work):
    barrier, results = threading.Barrier(n), [None] * n

    def run(i):
        with connect() as c:
            c.execute("SELECT 1")
            c.rollback()
            barrier.wait()
            try:
                results[i] = work(c, i)
                c.commit()
            except psycopg.Error as e:
                c.rollback()
                results[i] = type(e).__name__
    threads = [threading.Thread(target=run, args=(i,)) for i in range(n)]
    [t.start() for t in threads]
    [t.join() for t in threads]
    return results


# --- the transactions of the service --------------------------------------------
def book(c, trip, passenger, seats, offer=None, minutes=8, price=None):
    """Holds seats for a passenger. Seats whose time has run out are free again."""
    c.execute("SELECT 1 FROM cs_trips WHERE id=%s FOR UPDATE", (trip,))
    b = one(c, """INSERT INTO cs_bookings(reference,trip_id,passenger_id,offer_id,seat_count,seat_price,fare_amount,passenger_fee,commission_rule_id,cancellation_rule_id,hold_expires_at)
                  SELECT %s,t.id,%s,%s,%s,p,p*%s,(cs_rule('CS_PASSENGER_FEE',t.owner_id)->>'amount')::numeric,(business_rule('COMMISSION',t.owner_id,'CAR_SHARING',now())).id,
                    (business_rule('CANCELLATION',t.owner_id,'CAR_SHARING',now())).id,now()+make_interval(secs=>%s)
                  FROM cs_trips t, LATERAL (SELECT COALESCE(%s,(SELECT seat_price FROM cs_offers WHERE id=%s),t.seat_price)::numeric p) x WHERE t.id=%s RETURNING id""",
            f"C{next(ids)}", passenger, offer, len(seats), len(seats), minutes * 60, price, offer, trip)
    got = c.execute("""UPDATE cs_trip_seats s SET booking_id=%s WHERE trip_id=%s AND seat_no=ANY(%s) AND NOT blocked AND (booking_id IS NULL OR EXISTS (
                         SELECT 1 FROM cs_bookings k WHERE k.id=s.booking_id AND (k.status IN ('EXPIRED','CANCELLED') OR (k.status='PENDING_PAYMENT' AND k.hold_expires_at<=now()))))""",
                    (b, trip, seats)).rowcount
    if got != len(seats):
        c.rollback()
        return "TAKEN"
    return b


def pay(c, b, amount=None):
    """A verified payment message confirms the booking and writes its money line."""
    c.execute("""INSERT INTO payments(cs_booking_id,provider,provider_reference,amount,status)
                 SELECT id,'SANDBOX',%s,COALESCE(%s,fare_amount+passenger_fee),'SUCCESS' FROM cs_bookings WHERE id=%s""", (f"P{next(ids)}", amount, b))
    c.execute("UPDATE cs_bookings SET status='CONFIRMED', confirmed_at=now() WHERE id=%s", (b,))
    c.execute("""INSERT INTO cs_money_lines(booking_id,owner_id,entry,customer_amount,fee_amount,commission_amount)
                 SELECT b.id,t.owner_id,'BOOKING',b.fare_amount+b.passenger_fee,b.passenger_fee,round(b.fare_amount*(r.value->>'percent')::numeric/100,2)
                 FROM cs_bookings b JOIN cs_trips t ON t.id=b.trip_id JOIN business_rules r ON r.id=b.commission_rule_id WHERE b.id=%s""", (b,))
    return b


def step(c, offer, action, actor, price=None):
    c.execute("INSERT INTO cs_offer_steps(offer_id,step_no,action,actor_id,seat_price) SELECT %s,count(*)+1,%s,%s,%s FROM cs_offer_steps WHERE offer_id=%s",
              (offer, action, actor, price, offer))
    return c.execute("SELECT status, seat_price FROM cs_offers WHERE id=%s", (offer,)).fetchone()


def offer(c, trip, passenger, price, seats=1):
    f = one(c, "INSERT INTO cs_offers(trip_id,passenger_id,seat_count) VALUES (%s,%s,%s) RETURNING id", trip, passenger, seats)
    step(c, f, "OFFER", passenger, price)
    return f


# --- fixtures --------------------------------------------------------------------
root = connect()
for name in ("schema.sql", "car-sharing.sql"):
    root.execute(pathlib.Path(__file__).with_name(name).read_text())
root.commit()


def person():
    u = one(root, "INSERT INTO users(phone) VALUES (%s) RETURNING id", f"+9477{next(ids):07}")
    root.commit()
    return u


admin = person()
brand = one(root, "INSERT INTO vehicle_brands(name) VALUES ('Toyota') RETURNING id")
model = one(root, "INSERT INTO vehicle_models(brand_id,name) VALUES (%s,'Prius') RETURNING id", brand)
variant = one(root, "INSERT INTO vehicle_variants(model_id,name) VALUES (%s,'Prius') RETURNING id", model)
category = one(root, "INSERT INTO vehicle_categories(code,name,min_passenger_seats,max_passenger_seats) VALUES ('CAR','Car',1,4) RETURNING id")
jaffna, colombo = [one(root, "WITH d AS (INSERT INTO locations(location_type,name_en) VALUES ('DISTRICT',%s) RETURNING id) INSERT INTO locations(parent_id,location_type,name_en,geo,geo_source) SELECT id,'TOWN','Town',ST_MakePoint(%s,%s)::geography,'ADMIN' FROM d RETURNING id", *p)
                   for p in (("Jaffna", 80.0255, 9.6615), ("Colombo", 79.8612, 6.9271))]
root.commit()


class Owner:
    """A car owner who drives, with one approved car, unless told otherwise."""

    def __init__(self, bank=True, approve=True, car=True):
        n = next(ids)
        self.user = person()
        self.id = one(root, """INSERT INTO owners(user_id,owner_type,display_name,legal_name,contact_phone,verification_status)
                               VALUES (%s,'INDIVIDUAL','Car owner','Car owner','x','VERIFIED') RETURNING id""", self.user)
        self.driver = one(root, """INSERT INTO drivers(owner_id,user_id,full_name,phone,licence_number,licence_class,licence_expires_on,verification_status)
                                   VALUES (%s,%s,'D',%s,%s,'B','2035-01-01','VERIFIED') RETURNING id""", self.id, self.user, f"P{n}", f"L{n}")
        if bank:
            b = one(root, """INSERT INTO owner_bank_accounts(owner_id,bank_code,branch_code,holder_name,account_number_encrypted,account_last4,branch_name,account_fingerprint,proof_storage_key)
                             VALUES (%s,'7010','001','X','enc','1234','Jaffna','f','k') RETURNING id""", self.id)
            root.execute("UPDATE owner_bank_accounts SET status='VERIFIED',verification_method='DOCUMENT',verified_by=%s,decided_at=now() WHERE id=%s", (admin, b))
        root.execute("INSERT INTO cs_owner_profiles(owner_id) VALUES (%s)", (self.id,))
        root.commit()
        if approve:
            root.execute("UPDATE cs_owner_profiles SET status='VERIFIED',decided_by=%s,decided_at=now() WHERE owner_id=%s", (admin, self.id))
        self.car = self.add_car() if car else None
        root.commit()

    def add_car(self, insurance="2035-01-01", approve=True, seats=4):
        v = one(root, """INSERT INTO vehicles(owner_id,variant_id,category_id,registration_number,air_conditioned,declared_passenger_seats,
                         document_passenger_seats,verified_passenger_seats,verification_status) VALUES (%s,%s,%s,%s,true,%s,%s,%s,'VERIFIED') RETURNING id""",
                self.id, variant, category, f"V{next(ids)}", seats, seats, seats)
        for kind, until in (("REGISTRATION", None), ("INSURANCE", insurance), ("REVENUE_LICENCE", "2035-01-01")):
            root.execute("""INSERT INTO vehicle_documents(vehicle_id,document_type,storage_key,content_type,expires_on,status,uploaded_by)
                            VALUES (%s,%s,%s,'image/jpeg',%s,'ACCEPTED',%s)""", (v, kind, f"doc{next(ids)}", until, self.user))
        root.execute("INSERT INTO cs_vehicle_approvals(vehicle_id,owner_id) VALUES (%s,%s)", (v, self.id))
        if approve:
            root.execute("""UPDATE cs_vehicle_approvals SET status='VERIFIED',max_shared_seats=3,decided_by=%s,decided_at=now()
                            WHERE vehicle_id=%s""", (admin, v))
        root.commit()
        return v


def draft(o, day, hour=7, car=None, seats=3, price=4500, detour=0, driver=None):
    t = one(root, """INSERT INTO cs_trips(reference,owner_id,vehicle_id,driver_id,origin_id,destination_id,departs_at,arrives_at,distance_m,
                       shared_seats,seat_price,max_detour_km)
                     SELECT %s,%s,%s,%s,%s,%s,d,d+interval '8 hours',400000,%s,%s,%s
                     FROM (SELECT (%s::date + %s * interval '1 hour') AT TIME ZONE 'Asia/Colombo' d) x RETURNING id""",
            f"T{next(ids)}", o.id, car or o.car, driver or o.driver, colombo, jaffna, seats, price, detour,
            BASE + datetime.timedelta(days=day), hour)
    root.execute("INSERT INTO cs_trip_seats(trip_id,seat_no,shared_seats,label) SELECT %s,n,%s,'S'||n FROM generate_series(1,%s) n", (t, seats, seats))
    root.commit()
    return t


PUBLISH = "UPDATE cs_trips SET status='PUBLISHED' WHERE id=%s"


def publish(t):
    root.execute(PUBLISH, (t,))
    root.commit()
    return t


def rule(key, value, product="CAR_SHARING"):
    """Replaces a running rule from now on, as the admin service will do."""
    with connect() as c:
        c.execute("UPDATE business_rules SET effective=tstzrange(lower(effective),now()) WHERE rule_key=%s AND product_type IS NOT DISTINCT FROM %s AND upper_inf(effective)", (key, product))
        c.execute("INSERT INTO business_rules(rule_key,product_type,value,effective) VALUES (%s,%s,%s,tstzrange(now(),NULL))", (key, product, Json(value)))


def approve(kind, days=90):
    root.execute("""INSERT INTO cs_approvals(kind,approved_by,document,valid_from,valid_until,recorded_by)
        SELECT %s,'Test only','Not a real document',d,d+%s,%s FROM (SELECT (now() AT TIME ZONE 'Asia/Colombo')::date) AS today(d)""",
                 (kind, days, admin))
    root.commit()


def switch(c, on):
    c.execute("INSERT INTO cs_openings(open,changed_by) VALUES (%s,%s)", (on, admin))


print("Approval and opening")
o = Owner()
t = draft(o, 0)
refused("L1 nothing can be published while Car Sharing is closed", "not open for this day", lambda c: c.execute(PUBLISH, (t,)))
refused("L2 it cannot open without approvals", "both approvals are needed", lambda c: switch(c, True))
approve("LEGAL")
refused("L3 the legal approval alone is not enough", "both approvals are needed", lambda c: switch(c, True))
approve("INSURANCE")
refused("L4 two approvals do not open it, an admin does", "not open for this day", lambda c: c.execute(PUBLISH, (t,)))
switch(root, True); root.commit()
far = draft(o, 60)
refused("L5 both approvals must still be valid on the day of travel", "not open for this day", lambda c: c.execute(PUBLISH, (far,)))
publish(t)
check("L6 once open, the trip goes on sale", one(root, "SELECT status FROM cs_trips WHERE id=%s", t) == "PUBLISHED")
for kind in ("LEGAL", "INSURANCE"):
    with connect() as c:
        c.execute("UPDATE cs_approvals SET ended_at=now(),ended_by=%s,end_reason='Test' WHERE kind=%s", (admin, kind))
        check(f"L7 it closes at once when the approval ends: {kind}", not one(c, "SELECT cs_open(now())"))
        c.rollback()
buyer = person()
with connect() as c:
    switch(c, False)
    try:
        book(c, t, buyer, [1]); check("L8 no booking while it is closed", False, "was accepted")
    except psycopg.Error as e:
        check("L8 no booking while it is closed", "not on sale" in str(e), str(e).splitlines()[0])
    c.rollback()
refused("L9 an approval cannot be extended or rewritten", "only be ended", lambda c: c.execute("UPDATE cs_approvals SET valid_until=valid_until+1"))
refused("L10 an approval cannot be deleted", "only be ended", lambda c: c.execute("DELETE FROM cs_approvals"))
refused("L11 no two running approvals of one kind", "one_approval_at_a_time", lambda c: c.execute("""INSERT INTO cs_approvals(kind,approved_by,document,valid_from,valid_until,recorded_by)
    SELECT kind,approved_by,document,valid_until,valid_until+9,recorded_by FROM cs_approvals"""))
refused("L12 the record of openings cannot be edited", "append-only", lambda c: c.execute("DELETE FROM cs_openings"))

print("Owners and cars")
new = Owner(bank=False, approve=False, car=False)
refused("O1 no approval without a verified bank account", "must be verified first",
        lambda c: c.execute("UPDATE cs_owner_profiles SET status='VERIFIED',decided_by=%s,decided_at=now() WHERE owner_id=%s", (admin, new.id)))
own_approval = Owner(approve=False)
refused("O2 owners cannot approve themselves", "cannot approve themselves",
        lambda c: c.execute("UPDATE cs_owner_profiles SET status='VERIFIED',decided_by=%s,decided_at=now() WHERE owner_id=%s", (own_approval.user, own_approval.id)))
refused("O3 an owner without approval cannot publish", "owner is not approved", lambda c: c.execute(PUBLISH, (draft(own_approval, 1),)))
unchecked = o.add_car(approve=False)
refused("O4 a car without approval cannot be used", "car is not approved", lambda c: c.execute(PUBLISH, (draft(o, 1, car=unchecked),)))
refused("O5 no approval without the number of seats to share", "shared_seats_decided",
        lambda c: c.execute("UPDATE cs_vehicle_approvals SET status='VERIFIED',decided_by=%s,decided_at=now() WHERE vehicle_id=%s", (admin, unchecked)))
old = o.add_car(insurance=str(BASE + datetime.timedelta(days=1)))
refused("O6 the insurance must be valid on the day of travel", "must be valid until the trip ends", lambda c: c.execute(PUBLISH, (draft(o, 2, car=old),)))
refused("O7 never more seats than approved", "more seats than", lambda c: c.execute(PUBLISH, (draft(o, 1, seats=4),)))
second = o.add_car()
publish(draft(o, 3, car=second))
check("O8 one owner can use several cars", one(root, "SELECT count(DISTINCT vehicle_id) FROM cs_trips WHERE owner_id=%s AND status='PUBLISHED'", o.id) == 2)
root.execute("UPDATE owners SET verification_status='SUSPENDED' WHERE id=%s", (o.id,)); root.commit()
refused("O9 an owner whose identity is no longer verified cannot publish", "identity of the owner", lambda c: c.execute(PUBLISH, (draft(o, 4),)))
root.execute("UPDATE owners SET verification_status='VERIFIED' WHERE id=%s", (o.id,)); root.commit()
refused("O10 the history of the checks cannot be edited", "append-only",
        lambda c: (c.execute("INSERT INTO cs_check_history(owner_id,to_status) VALUES (%s,'PENDING')", (o.id,)), c.execute("DELETE FROM cs_check_history")))

print("One calendar across all services")
refused("C1 one car or driver is never on two shared trips at once", "busy_in_one_service_at_a_time", lambda c: c.execute(PUBLISH, (draft(o, 0, 9, car=second),)))
VAN = """INSERT INTO trips(reference,owner_id,vehicle_id,origin_id,destination_id,product_type,departs_at,arrives_at,occupied,declared_mode,passenger_seats,seat_price,created_by)
         SELECT %s,owner_id,vehicle_id,origin_id,destination_id,'RETURN_TRIP',departs_at,arrives_at,tstzrange(departs_at,arrives_at),'SEAT_ONLY',3,4500,%s FROM cs_trips WHERE id=%s RETURNING id"""
ASSIGN = "INSERT INTO trip_assignments(trip_id,owner_id,driver_id,occupied,assigned_by) SELECT id,owner_id,%s,occupied,%s FROM trips WHERE id=%s"


def van_trip(c, like, driver):
    v = one(c, VAN, f"VAN{next(ids)}", admin, like)
    c.execute(ASSIGN, (driver, admin, v))
    c.execute("UPDATE trips SET status='PUBLISHED' WHERE id=%s", (v,))
    return v


refused("C2 a driver on a shared trip cannot take a van trip", "busy_in_one_service_at_a_time", lambda c: van_trip(c, t, o.driver))
other = one(root, """INSERT INTO drivers(owner_id,user_id,full_name,phone,licence_number,licence_class,licence_expires_on,verification_status)
                     VALUES (%s,%s,'E','x',%s,'B','2035-01-01','VERIFIED') RETURNING id""", o.id, person(), f"L{next(ids)}")
root.commit()
refused("C3 a car on a shared trip cannot be on a van trip, also with another driver", "busy_in_one_service_at_a_time", lambda c: van_trip(c, t, other))
p = Owner()
like = draft(p, 0)
with connect() as c: v = van_trip(c, like, p.driver)
refused("C4 and the other way round", "busy_in_one_service_at_a_time", lambda c: c.execute(PUBLISH, (like,)))
with connect() as c:
    c.execute("UPDATE trips SET status='CANCELLED' WHERE id=%s", (v,)); c.execute("UPDATE trip_assignments SET status='RELEASED' WHERE trip_id=%s", (v,))
publish(like)
check("C5 a cancelled van trip frees car and driver", True)
LEAVE = "INSERT INTO driver_unavailability(driver_id,period,created_by) SELECT driver_id,tstzrange(departs_at,arrives_at),%s FROM cs_trips WHERE id=%s"
refused("C6 no leave over a shared trip", "already has a shared trip", lambda c: c.execute(LEAVE, (admin, like)))
q = Owner(); on_leave = draft(q, 0)
with connect() as c: c.execute(LEAVE, (admin, on_leave))
refused("C7 no shared trip during leave", "driver is unavailable", lambda c: c.execute(PUBLISH, (on_leave,)))
q = Owner()


def either(c, i):
    d = pair[i % 2]
    return "CAR" if i % 2 == 0 and c.execute(PUBLISH, (d,)).rowcount else van_trip(c, d, q.driver) and "VAN"


pair = [draft(q, 0), draft(q, 0)]
r = race(8, either)
check("C8 of simultaneous van and car trips for one car exactly one wins", one(root, "SELECT count(*) FROM occupancies WHERE resource_type='VEHICLE' AND resource_id=%s", q.car) == 1, sorted(set(r)))
root.commit()

print("Prices")
q = Owner()
for n, price in enumerate((1, 4500, 250000)):
    publish(draft(q, n, price=price))
check("P1 owners set any seat price while there are no limits", True)
rule("CS_SEAT_PRICE", {"minimum": 500})
refused("P2 an admin can set only a lowest price", "outside the allowed range", lambda c: c.execute(PUBLISH, (draft(q, 3, price=499),)))
publish(draft(q, 3, price=250000))
rule("CS_SEAT_PRICE", {"maximum": 5000})
refused("P3 or only a highest price", "outside the allowed range", lambda c: c.execute(PUBLISH, (draft(q, 4, price=5001),)))
publish(draft(q, 4, price=1))
refused("P4 the highest price is not below the lowest", "rule_value_valid", lambda c: c.execute(
    "INSERT INTO business_rules(rule_key,product_type,value,effective) VALUES ('CS_SEAT_PRICE','CAR_SHARING','{\"minimum\": 9, \"maximum\": 8}',tstzrange(now()+interval '1 day',NULL))"))
rule("CS_SEAT_PRICE", {})
q = Owner()
refused("P7 a longer detour than allowed is refused", "detour", lambda c: c.execute(PUBLISH, (draft(q, 1, detour=21),)))
s = publish(draft(q, 2))
with connect() as c: held = book(c, s, person(), [1])
for price in (4400, 4900):
    with connect() as c: c.execute("UPDATE cs_trips SET seat_price=%s WHERE id=%s", (price, s))
check("P8 the owner can lower and raise the price, and a booked seat keeps its own",
      root.execute("SELECT t.seat_price,b.seat_price FROM cs_trips t JOIN cs_bookings b ON b.trip_id=t.id WHERE b.id=%s", (held,)).fetchone() == (4900, 4500))
refused("P9 seats, car and route cannot change after publishing", "only the price can change", lambda c: c.execute("UPDATE cs_trips SET distance_m=1 WHERE id=%s", (s,)))
refused("P10 a trip that somebody booked cannot become a draft again", "already asked for this trip", lambda c: c.execute("UPDATE cs_trips SET status='DRAFT' WHERE id=%s", (s,)))

print("Negotiation")
q = Owner(); t = publish(draft(q, 0)); a = person()
with connect() as c:
    f = offer(c, t, a, 3500)
    check("N1 the offer goes to the owner", one(c, "SELECT status FROM cs_offers WHERE id=%s", f) == "SENT")
refused("N2 a passenger cannot accept the own offer", "not your turn", lambda c: step(c, f, "ACCEPT", a))
refused("N3 a stranger cannot answer", "only the passenger and the owner", lambda c: step(c, f, "ACCEPT", person()))
refused("N4 not above the asked price", "outside the allowed range", lambda c: step(c, f, "COUNTER", q.user, 4501))
refused("N5 not below 70% of the asked price", "outside the allowed range", lambda c: offer(c, t, person(), 3149))
refused("N6 an open offer cannot be booked", "not agreed", lambda c: book(c, t, a, [1], f))
with connect() as c:
    check("N7 the owner answers with 4,000 and the passenger accepts",
          step(c, f, "COUNTER", q.user, 4000)[0] == "COUNTERED" and step(c, f, "ACCEPT", a) == ("ACCEPTED", 4000))
refused("N8 nobody else can use the agreed price", "violates foreign key", lambda c: book(c, t, person(), [1], f))
refused("N9 a made-up price is refused", "neither the asked nor the agreed", lambda c: book(c, t, a, [1], f, price=3500))
with connect() as c: b = book(c, t, a, [1], f)
with connect() as c: pay(c, b)
check("N10 the agreed price is booked", one(root, "SELECT fare_amount FROM cs_bookings WHERE id=%s", b) == 4000)
refused("N11 an agreed price is used once", "one_booking_per_offer", lambda c: book(c, t, a, [2], f))
refused("N12 the price cannot change after confirmation", "cannot change", lambda c: c.execute("UPDATE cs_bookings SET seat_price=3000,fare_amount=3000 WHERE id=%s", (b,)))
refused("N13 nobody can change an offer directly", "only through its steps", lambda c: c.execute("UPDATE cs_offers SET seat_price=1000 WHERE id=%s", (f,)))
refused("N14 the history cannot be edited", "append-only", lambda c: c.execute("DELETE FROM cs_offer_steps WHERE offer_id=%s", (f,)))
a = person()
with connect() as c:
    f = offer(c, t, a, 3200)
    for who, price in ((q.user, 4400), (a, 3400), (q.user, 4200)):
        step(c, f, "COUNTER", who, price)
refused("N15 after 3 counter-offers only yes or no", "no more counter-offers", lambda c: step(c, f, "COUNTER", a, 3600))
r = race(6, lambda c, i: step(c, f, "ACCEPT" if i % 2 else "REFUSE", a)[0])
check("N16 of simultaneous answers one counts", sum(x in ("ACCEPTED", "REFUSED") for x in r) == 1, r)
rule("CS_NEGOTIATION", {"enabled": True, "lowestOfferPercent": 70, "maxCounterOffers": 3, "answerHours": 0.0002})
a = person()
with connect() as c: f = offer(c, t, a, 4000)
root.execute("SELECT pg_sleep(1)"); root.commit()
refused("N17 a late answer is refused", "time to answer has passed", lambda c: step(c, f, "ACCEPT", q.user))
with connect() as c:
    c.execute("INSERT INTO cs_offer_steps(offer_id,step_no,action) VALUES (%s,2,'EXPIRE')", (f,))
    check("N18 it is recorded as expired", one(c, "SELECT status FROM cs_offers WHERE id=%s", f) == "EXPIRED")
rule("CS_NEGOTIATION", {"enabled": False, "lowestOfferPercent": 70, "maxCounterOffers": 3, "answerHours": 12})
refused("N19 the admin can switch negotiation off", "takes no offer", lambda c: offer(c, t, person(), 4000))
rule("CS_NEGOTIATION", {"enabled": True, "lowestOfferPercent": 70, "maxCounterOffers": 3, "answerHours": 12})
a = person()
with connect() as c: f = offer(c, t, a, 4000)
with connect() as c: check("N20 a passenger can withdraw a waiting offer", step(c, f, "WITHDRAW", a)[0] == "WITHDRAWN")

print("Seats")
q = Owner(); t = publish(draft(q, 0)); people = [person() for _ in range(50)]
r = race(50, lambda c, i: book(c, t, people[i], [1]))
check("S1 50 simultaneous attempts on one seat: one gets it", sum(x not in ("TAKEN",) for x in r) == 1, {str(x) for x in r if x != "TAKEN"} and "")
won = next(x for x in r if x != "TAKEN")
r = race(20, lambda c, i: book(c, t, people[i], [2, 3]))
check("S2 a group gets all its seats or none", sum(x != "TAKEN" for x in r) == 1)
check("S3 never more seats than the car offers", one(root, "SELECT count(*) FROM cs_trip_seats WHERE trip_id=%s AND booking_id IS NOT NULL", t) == 3)
root.commit()
refused("S4 a held seat cannot be taken away", "seat is taken", lambda c: c.execute("UPDATE cs_trip_seats SET booking_id=NULL WHERE trip_id=%s AND seat_no=1", (t,)))
refused("S5 no confirmation without a payment", "needs its payment", lambda c: c.execute("UPDATE cs_bookings SET status='CONFIRMED' WHERE id=%s", (won,)))
refused("S6 no confirmation with a wrong amount", "needs its payment", lambda c: pay(c, won, 100))
refused("S7 the hold cannot be longer than the rule", "held for too long", lambda c: book(c, t, people[1], [1], minutes=9))
refused("S8 owners cannot book their own trip", "cannot book this trip", lambda c: book(c, t, q.user, [1]))
u = publish(draft(q, 1))
with connect() as c: slow = book(c, u, people[0], [1], minutes=0.01)
root.execute("SELECT pg_sleep(1)"); root.commit()
with connect() as c: fast = book(c, u, people[1], [1])
check("S9 a seat is free again as soon as the payment time is over", fast != "TAKEN")
refused("S10 a late payment does not take the seat back", "needs its payment and all its seats", lambda c: pay(c, slow))
with connect() as c: pay(c, fast)
with connect() as c: c.execute("UPDATE cs_trip_seats SET blocked=true WHERE trip_id=%s AND seat_no=3", (u,))
with connect() as c: check("S11 a seat that the owner took back cannot be booked", book(c, u, people[2], [3]) == "TAKEN")
refused("S12 the owner cannot take back a sold seat", "check constraint", lambda c: c.execute("UPDATE cs_trip_seats SET blocked=true WHERE trip_id=%s AND seat_no=1", (u,)))
refused("S13 the time cannot change after a booking", "time cannot change", lambda c: c.execute("UPDATE cs_trips SET departs_at=departs_at+interval '1 hour' WHERE id=%s", (u,)))
refused("S14 a trip with passengers cannot just be cancelled", "still have a booking", lambda c: c.execute("UPDATE cs_trips SET status='CANCELLED' WHERE id=%s", (u,)))
with connect() as c:
    c.execute("UPDATE cs_bookings SET status='EXPIRED' WHERE trip_id=%s AND status='PENDING_PAYMENT'", (u,))
    c.execute("UPDATE cs_trips SET status='CANCELLED' WHERE id=%s", (u,)); c.execute("UPDATE cs_bookings SET status='CANCELLED',cancelled_at=now() WHERE trip_id=%s AND status='CONFIRMED'", (u,))
check("S15 it can when all bookings are cancelled with it", one(root, "SELECT status FROM cs_trips WHERE id=%s", u) == "CANCELLED")
root.commit()
w = publish(draft(q, 2)); blocked = person()
with connect() as c: c.execute("INSERT INTO cs_blocks VALUES (%s,%s)", (q.user, blocked))
refused("S16 a blocked person cannot book", "cannot book this trip", lambda c: book(c, w, blocked, [1]))
refused("S17 nor send an offer", "takes no offer", lambda c: offer(c, w, blocked, 4000))

with connect() as c:
    barred = person()
    c.execute("INSERT INTO cs_barred_passengers(user_id,reason,barred_by) VALUES (%s,'Test',%s)", (barred, q.user))
refused("S20 a passenger whom the team stopped cannot book", "cannot book this trip", lambda c: book(c, w, barred, [1]))
refused("S21 a warning stays as it was sent", "append-only", lambda c: (c.execute(
    "INSERT INTO cs_warnings(user_id,as_owner,body,warned_by) VALUES (%s,false,'Test',%s)", (barred, q.user)), c.execute("DELETE FROM cs_warnings")))
refused("S18 a report about a person names the person", "support_tickets_report_check", lambda c: c.execute(
    "INSERT INTO support_tickets(reference,opened_by,side,topic) VALUES ('HP-1',%s,'PASSENGER','RUDE')", (blocked,)))
refused("S19 a request is about a van or a shared car, not both", "support_tickets_one_service", lambda c: c.execute(
    "INSERT INTO support_tickets(reference,opened_by,side,topic,cs_trip_id,trip_id) VALUES ('HP-2',%s,'CAR_OWNER','EMERGENCY',%s,gen_random_uuid())", (q.user, w)))

print("Money")
with connect() as c: b = pay(c, book(c, w, people[3], [1]))
LINE = "SELECT sum(customer_amount),sum(commission_amount),sum(owner_amount) FROM cs_money_lines WHERE booking_id=%s"
check("M1 LKR 4,500: commission 450, owner 4,050", root.execute(LINE, (b,)).fetchone() == (4500, 450, 4050))
MORE = "INSERT INTO cs_money_lines(booking_id,owner_id,entry,customer_amount,commission_amount) VALUES (%s,%s,'BOOKING',4500,450)"
refused("M2 commission is taken once", "cs_one_commission_per_booking", lambda c: c.execute(MORE, (b, q.id)))
rule("COMMISSION", {"percent": 15})
with connect() as c: late = pay(c, book(c, w, people[4], [2]))
check("M3 a special commission for Car Sharing applies to new bookings only",
      (root.execute(LINE, (b,)).fetchone()[1], root.execute(LINE, (late,)).fetchone()[1]) == (450, 675))
check("M4 the commission of the van services is untouched", one(root, "SELECT (business_rule('COMMISSION',NULL,'RETURN_TRIP',now())).value->>'percent'") == "10")
root.commit()


def refund(c, booking, amount, commission):
    r = one(c, "INSERT INTO refunds(payment_id,amount,reason) SELECT id,%s,'PASSENGER_CANCELLED' FROM payments WHERE cs_booking_id=%s RETURNING id", amount, booking)
    c.execute("INSERT INTO cs_money_lines(booking_id,owner_id,entry,refund_id,customer_amount,commission_amount) VALUES (%s,%s,'REFUND',%s,%s,%s)",
              (booking, q.id, r, -amount, -commission))


refused("M5 a refund gives back its part of the commission", "do not match the booking", lambda c: refund(c, b, 2250, 0))
with connect() as c: refund(c, b, 2250, 225)
check("M6 half refunded: customer 2,250, commission 225, owner 2,025", root.execute(LINE, (b,)).fetchone() == (2250, 225, 2025))
root.commit()
refused("M7 refunds never exceed the payment", "refunds exceed", lambda c: refund(c, b, 2251, 225.1))
rule("CS_PASSENGER_FEE", {"amount": 100}); rule("COMMISSION", {"percent": 10})
refused("M9 the service fee is part of the payment", "needs its payment", lambda c: pay(c, book(c, w, person(), [3]), 4500))
with connect() as c: k = pay(c, book(c, w, person(), [3]))
check("M10 a service fee of LKR 100 goes to the platform, not to the owner", root.execute(LINE, (k,)).fetchone() == (4600, 450, 4050))
def refund_all(c, fee):
    r = one(c, "INSERT INTO refunds(payment_id,amount,reason) SELECT id,amount,'PASSENGER_CANCELLED' FROM payments WHERE cs_booking_id=%s RETURNING id", k)
    c.execute("INSERT INTO cs_money_lines(booking_id,owner_id,entry,refund_id,customer_amount,fee_amount,commission_amount) VALUES (%s,%s,'REFUND',%s,-4600,%s,-450)", (k, q.id, r, -fee))
refused("M11 a full refund gives back the fee too", "do not match the booking", lambda c: refund_all(c, 0))
with connect() as c:
    refund_all(c, 100); c.execute("SET CONSTRAINTS ALL IMMEDIATE")
    check("M12 and then nobody keeps anything", c.execute(LINE, (k,)).fetchone() == (0, 0, 0))
    c.rollback()
rule("CS_PASSENGER_FEE", {"amount": 0})
def complaint(c, amount, line, fee=0, reason="COMPLAINT"):
    r = one(c, "INSERT INTO refunds(payment_id,amount,reason) SELECT id,%s,%s FROM payments WHERE cs_booking_id=%s RETURNING id", amount, reason, k)
    c.execute("INSERT INTO cs_money_lines(booking_id,owner_id,entry,refund_id,customer_amount,fee_amount,commission_amount) VALUES (%s,%s,'COMPLAINT',%s,%s,%s,0)", (k, q.id, r, -line, -fee))
refused("M13 a complaint matches its refund", "do not match the booking", lambda c: complaint(c, 1000, 900))
refused("M14 and only a refund after a complaint", "do not match the booking", lambda c: complaint(c, 1000, 1000, reason="TRIP_CANCELLED"))
refused("M15 one side pays all of it", "cs_money_lines_check", lambda c: complaint(c, 1000, 1000, 500))
with connect() as c:
    complaint(c, 1000, 1000); c.execute("SET CONSTRAINTS ALL IMMEDIATE")
    check("M16 the owner pays and the commission stays", c.execute(LINE, (k,)).fetchone() == (3600, 450, 3050))
    c.rollback()
with connect() as c:
    complaint(c, 1000, 1000, 1000); c.execute("SET CONSTRAINTS ALL IMMEDIATE")
    check("M17 the platform pays and the owner keeps the earning", c.execute(LINE, (k,)).fetchone() == (3600, 450, 4050))
    c.rollback()
refused("M8 a payment belongs to one service", "payment_of_one_service", lambda c: c.execute("INSERT INTO payments(provider,amount) VALUES ('X',1)"))

print("On the road")
POINT = "INSERT INTO cs_locations(trip_id,recorded_at,geo) VALUES (%s,clock_timestamp(),ST_MakePoint(80,9)::geography)"
LINK = "INSERT INTO cs_share_links(booking_id,token_hash) VALUES (%s,%s)"
with connect() as c: c.execute(LINK, (b, "link"))
refused("R1 no tracking before the start", "only during an active trip", lambda c: c.execute(POINT, (w,)))
refused("R2 one open link for a booking", "cs_share_links_one_open", lambda c: c.execute(LINK, (b, "second")))
root.execute("UPDATE cs_trips SET status='IN_PROGRESS',started_at=now() WHERE id=%s", (w,)); root.commit()
with connect() as c: check("R3 tracking works during the trip", c.execute(POINT, (w,)).rowcount == 1)
refused("R15 no point from before the start", "only during an active trip", lambda c: c.execute(POINT.replace("clock_timestamp()", "now() - interval '1 day'"), (w,)))
REVIEW = "INSERT INTO cs_reviews(booking_id,about,author_id,rating) VALUES (%s,%s,%s,5)"
refused("R4 no review before the trip is finished", "travelled together", lambda c: c.execute(REVIEW, (b, "OWNER", people[3])))
refused("R5 a booking is not completed before the trip", "trip is not finished", lambda c: c.execute("UPDATE cs_bookings SET status='COMPLETED' WHERE id=%s", (b,)))
BOARD = "UPDATE cs_tickets SET status='BOARDED',boarded_at=now() WHERE booking_id=%s"
FINISH = "UPDATE cs_trips SET status='COMPLETED',completed_at=now() WHERE id=%s"
with connect() as c: c.execute("INSERT INTO cs_tickets(booking_id,token_hash) VALUES (%s,'ticket') ON CONFLICT (booking_id) DO NOTHING", (b,)); check("R11 a ticket is checked during the trip", c.execute(BOARD, (b,)).rowcount == 1)
refused("R12 a finished trip has its times", "cs_trip_times_follow_status", lambda c: c.execute("UPDATE cs_trips SET status='COMPLETED' WHERE id=%s", (w,)))
refused("R13 a finished trip leaves no booking open", "still open", lambda c: (c.execute(FINISH, (w,)), c.execute("SET CONSTRAINTS ALL IMMEDIATE")))
refused("R14 whoever got on did come", "has got on", lambda c: (c.execute(FINISH, (w,)), c.execute("UPDATE cs_bookings SET status='NO_SHOW' WHERE id=%s", (b,))))
root.execute("UPDATE cs_bookings SET status='CANCELLED' WHERE trip_id=%s AND status='PENDING_PAYMENT'", (w,))
root.execute(FINISH, (w,)); root.execute("UPDATE cs_bookings SET status='COMPLETED' WHERE trip_id=%s AND status='CONFIRMED'", (w,)); root.commit()
refused("R6 no tracking after the end", "only during an active trip", lambda c: c.execute(POINT, (w,)))
with connect() as c: check("R7 a stopped link can be followed by a new one", c.execute("UPDATE cs_share_links SET revoked_at=now() WHERE token_hash='link'").rowcount + c.execute(LINK, (b, "second")).rowcount == 2)
with connect() as c: check("R8 both sides can rate each other", c.execute(REVIEW, (b, "OWNER", people[3])).rowcount + c.execute(REVIEW, (b, "PASSENGER", q.user)).rowcount == 2)
refused("R9 a stranger cannot rate", "travelled together", lambda c: c.execute(REVIEW, (late, "OWNER", people[9])))
refused("R16 a review never changes", "never changes", lambda c: c.execute("UPDATE cs_reviews SET rating=1 WHERE booking_id=%s", (b,)))
KNOWN = "SELECT count(*) FROM cs_known_reviews WHERE booking_id=%s"
def ended(c, days):
    c.execute("ALTER TABLE cs_trips DISABLE TRIGGER USER")
    c.execute("UPDATE cs_trips SET started_at=now()-interval '9 days',completed_at=now()-make_interval(days => %s) WHERE id=%s", (days, w))
    c.execute("ALTER TABLE cs_trips ENABLE TRIGGER USER")
with connect() as c:
    check("R17 both reviews are open when both have written", one(c, KNOWN, b) == 2)
    c.execute("UPDATE cs_reviews SET hidden_reason='Insults' WHERE booking_id=%s AND about='OWNER'", (b,))
    check("R18 a hidden one is not, and the other stays", one(c, KNOWN, b) == 1)
    c.execute("DELETE FROM cs_reviews WHERE booking_id=%s AND about='PASSENGER'", (b,)); c.execute("UPDATE cs_reviews SET hidden_reason=NULL WHERE booking_id=%s", (b,))
    check("R19 a single one waits", one(c, KNOWN, b) == 0)
    ended(c, 7)
    check("R20 and opens after 7 days", one(c, KNOWN, b) == 1)
    c.rollback()
refused("R21 nobody writes after 7 days", "limited time", lambda c: (c.execute("DELETE FROM cs_reviews WHERE booking_id=%s AND about='PASSENGER'", (b,)), ended(c, 7), c.execute(REVIEW, (b, "PASSENGER", q.user))))
check("R10 a finished trip frees car and driver", one(root, "SELECT count(*) FROM occupancies WHERE trip_id=%s", w) == 0)

print("Trips that the team stops")
with connect() as c: far = one(c, "SELECT id FROM cs_trips WHERE status='PUBLISHED' AND departs_at > now() ORDER BY departs_at DESC LIMIT 1")
STOP = "INSERT INTO cs_withdrawn_trips(trip_id,reason) VALUES (%s,'Wrong price')"
MAY = "SELECT cs_may_travel(t,%s) FROM cs_trips t WHERE id=%s"
with connect() as c:
    check("W1 before that a passenger can ask for seats", one(c, MAY, person(), far))
    c.execute(STOP, (far,))
    check("W2 nobody can ask for seats of a stopped trip", not one(c, MAY, person(), far))
    c.execute("DELETE FROM cs_withdrawn_trips WHERE trip_id=%s", (far,))
    check("W3 and everybody can again when it is back", one(c, MAY, person(), far))
    c.rollback()
refused("W4 the owner is told a reason", "violates check", lambda c: c.execute("INSERT INTO cs_withdrawn_trips(trip_id,reason) VALUES (%s,'')", (far,)))

print("Other places to get on and off")
ASK = """INSERT INTO cs_place_requests(trip_id,passenger_id,location_id,pickup,extra_m,extra_minutes)
         VALUES (%s,%s,(SELECT id FROM locations ORDER BY id OFFSET %s LIMIT 1),true,%s,5) RETURNING id"""
YES = "UPDATE cs_place_requests SET status='ACCEPTED',answered_at=now() WHERE id=%s"
with connect() as c: c.execute("UPDATE cs_trips SET max_detour_km=5 WHERE id=%s", (far,))
refused("P1 not further than the owner allows", "longer than the owner allows", lambda c: c.execute(ASK, (far, person(), 0, 5001)))
refused("P2 all detours together count", "longer than the owner allows", lambda c: [c.execute(YES, (i,)) for i in [one(c, ASK, far, person(), n, 3000) for n in (0, 1)]])
refused("P3 an answer stays", "answered once", lambda c: (c.execute(YES, (i := one(c, ASK, far, person(), 0, 3000),)), c.execute("UPDATE cs_place_requests SET status='REFUSED' WHERE id=%s", (i,))))
refused("P4 not for a trip that is over", "while the trip is on sale", lambda c: c.execute(ASK, (one(c, "SELECT id FROM cs_trips WHERE status='COMPLETED' LIMIT 1"), person(), 0, 0)))

print("Payouts to car owners")
def statement(c, service="CAR_SHARING", owner=None):
    return one(c, """INSERT INTO settlements(owner_id,service,period,payout_rule_id,payout_on)
                     SELECT %s,%s,daterange(current_date,current_date+1),(business_rule('PAYOUT',%s,'CAR_SHARING',now())).id,current_date RETURNING id""", owner or q.id, service, owner or q.id)
JOIN = "UPDATE cs_money_lines SET settlement_id=%s WHERE booking_id=%s"
STATE = "SELECT cs_earning_state(%s,0,now())"
TOTAL = """UPDATE settlements s SET (customer_amount,commission_amount) = (SELECT sum(customer_amount-fee_amount),sum(commission_amount) FROM cs_money_lines WHERE settlement_id=s.id) WHERE id=%s"""
refused("Y1 the money must have arrived first", "has not arrived", lambda c: c.execute(JOIN, (statement(c), b)))
with connect() as c:
    d = one(c, "INSERT INTO gateway_deposits(provider,provider_reference,gross_amount,fee_amount,net_amount,received_on) SELECT 'SANDBOX','DEP-CS',sum(amount),0,sum(amount),current_date FROM payments WHERE cs_booking_id=ANY(%s) RETURNING id", [b, late])
    c.execute("UPDATE payments SET gateway_deposit_id=%s,gateway_fee=0 WHERE cs_booking_id=ANY(%s)", (d, [b, late]))
check("Y2 a finished trip with its money can be paid out", one(root, STATE, b) == "READY")
root.commit()
refused("Y3 not in a statement of the vans", "same owner", lambda c: c.execute(JOIN, (statement(c, "VAN"), b)))
refused("Y4 the totals must equal the lines", "totals differ", lambda c: (c.execute(JOIN, (s := statement(c), b)), c.execute("UPDATE settlements SET customer_amount=1,status='APPROVED' WHERE id=%s", (s,))))
with connect() as c:
    s = statement(c); c.execute(JOIN, (s, b)); c.execute(JOIN, (s, late)); c.execute(TOTAL, (s,))
    c.execute("UPDATE settlements SET status='APPROVED' WHERE id=%s", (s,))
check("Y5 half a seat at 10% and one at 15%: 2,025 + 3,825 = 5,850", one(root, "SELECT net_amount FROM settlements WHERE id=%s", s) == 5850)
root.commit()
refused("Y6 a line is paid out once", "already in a statement", lambda c: c.execute("UPDATE cs_money_lines SET settlement_id=NULL WHERE settlement_id=%s", (s,)))
refused("Y7 a line never changes", "append-only", lambda c: c.execute("UPDATE cs_money_lines SET commission_amount=0 WHERE booking_id=%s", (b,)))
with connect() as c:
    po = one(c, """INSERT INTO payouts(settlement_id,owner_id,bank_account_id,amount,channel,reference)
                   SELECT %s,owner_id,id,5850,'BANK_FILE','PO-CS' FROM owner_bank_accounts WHERE owner_id=%s AND status='VERIFIED' RETURNING id""", s, q.id)
FILE = "INSERT INTO payout_files(service,transfer_count,total_amount,created_by) VALUES (%s,1,5850,%s) RETURNING id"
SEND = "UPDATE payouts SET status='SENT',file_id=%s WHERE id=%s"
refused("Y8 not in a list of the vans", "holds one service", lambda c: c.execute(SEND, (one(c, FILE, "VAN", admin), po)))
HOLD = "INSERT INTO payout_holds(owner_id,service,reason,placed_by) VALUES (%s,%s,'Safety report',%s) RETURNING id"
RELEASE = "UPDATE payout_holds SET released_by=%s,released_at=now() WHERE id=%s"
refused("Z1 nothing leaves while the owner is on hold", "on hold", lambda c: (c.execute(HOLD, (q.id, "CAR_SHARING", admin)), c.execute(SEND, (one(c, FILE, "CAR_SHARING", admin), po))))
refused("Z2 one hold at a time", "one_open_payout_hold", lambda c: [c.execute(HOLD, (q.id, "CAR_SHARING", admin)) for _ in range(2)])
refused("Z3 a hold stays on record", "kept on record", lambda c: c.execute("DELETE FROM payout_holds WHERE id=%s", (one(c, HOLD, q.id, "CAR_SHARING", admin),)))
with connect() as c:
    c.execute(HOLD, (q.id, "VAN", admin))
    check("Z4 a hold of the vans does not stop the cars", c.execute(SEND, (one(c, FILE, "CAR_SHARING", admin), po)).rowcount == 1)
    c.rollback()
with connect() as c:
    c.execute(RELEASE, (admin, one(c, HOLD, q.id, "CAR_SHARING", admin)))
    check("Z5 it goes on after the release", c.execute(SEND, (one(c, FILE, "CAR_SHARING", admin), po)).rowcount == 1)
    c.rollback()
with connect() as c: check("Y9 in the list of the car owners", c.execute(SEND, (one(c, FILE, "CAR_SHARING", admin), po)).rowcount == 1)

print(f"\n{total - failures} passed, {failures} failed")
sys.exit(bool(failures))
