#!/usr/bin/env python3
"""Checks the critical rules of schema.sql on a real PostgreSQL server.

Usage: pip install 'psycopg[binary]'
       createdb rydo_design_check
       python3 verify_rules.py "dbname=rydo_design_check user=postgres"

The database must be empty; the script loads schema.sql into it, then any files
named after it, for example car-sharing.sql. The van rules must hold with and
without Car Sharing. The hold and
confirm transactions below are the ones the bookings service will run.
"""
import datetime, itertools, pathlib, sys, threading, uuid
import psycopg
from psycopg import errors
from psycopg.types.json import Json

DSN = sys.argv[1]
ids = itertools.count(1)
failures = 0
# Trips in these tests start 60 days from now, at midnight in Sri Lanka.
BASE = datetime.date.today() + datetime.timedelta(days=60)


def connect():
    return psycopg.connect(DSN)


def one(c, sql, *args):
    return c.execute(sql, args).fetchone()[0]


def check(name, ok, detail=""):
    global failures
    failures += not ok
    print(f"{'PASS' if ok else 'FAIL'}  {name}{'  (' + str(detail) + ')' if detail else ''}")


def refused(name, exc, *statements):
    """Runs statements in one transaction and expects the database to refuse."""
    try:
        with connect() as c:
            for sql, *args in statements:
                c.execute(sql, args)
    except exc as e:
        check(name, True, str(e).splitlines()[0])
    except psycopg.Error as e:
        check(name, False, f"wrong error: {e}")
    else:
        check(name, False, "was accepted")


def race(n, work):
    """Runs work(connection, i) in n simultaneous transactions; returns the results."""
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


# --- the booking transactions -------------------------------------------------
def hold(c, trip, user, seats=None, minutes=8):
    """Holds the given seats, or the whole vehicle when seats is None."""
    declared, locked = c.execute(
        "SELECT declared_mode, locked_mode FROM trips WHERE id=%s AND status='PUBLISHED' FOR UPDATE", (trip,)).fetchone()
    wanted = "SEAT_ONLY" if seats else "PRIVATE_ONLY"
    if declared not in ("FLEXIBLE", wanted) or (locked or wanted) != wanted:
        return "MODE_CLOSED"
    c.execute("""UPDATE trip_seats s SET state='AVAILABLE', hold_id=NULL FROM seat_holds h
                 WHERE s.trip_id=%s AND h.id=s.hold_id AND h.expires_at <= now()""", (trip,))
    c.execute("UPDATE seat_holds SET status='EXPIRED' WHERE trip_id=%s AND status='ACTIVE' AND expires_at <= now()", (trip,))
    h = one(c, """INSERT INTO seat_holds(trip_id,user_id,hold_type,expires_at)
                  VALUES (%s,%s,%s,now()+make_interval(secs=>%s)) RETURNING id""",
            trip, user, "SEAT" if seats else "WHOLE_VEHICLE", minutes * 60)
    total = one(c, "SELECT count(*) FROM trip_seats WHERE trip_id=%s", trip)
    got = c.execute("""UPDATE trip_seats SET state='HELD', hold_id=%s WHERE trip_id=%s AND state='AVAILABLE'
                       AND (%s::int[] IS NULL OR seat_no = ANY(%s::int[]))""", (h, trip, seats, seats)).rowcount
    if got != (len(seats) if seats else total):
        c.rollback()
        return "TAKEN"
    return h


def confirm(c, trip, user, h, method='ONLINE'):
    """Turns a live hold into a confirmed booking."""
    c.execute("SELECT 1 FROM trips WHERE id=%s FOR UPDATE", (trip,))
    row = c.execute("SELECT hold_type FROM seat_holds WHERE id=%s AND status='ACTIVE' AND expires_at > now()", (h,)).fetchone()
    if not row:
        return "HOLD_EXPIRED"
    b = one(c, """INSERT INTO bookings(reference,trip_id,original_trip_id,passenger_id,booking_type,payment_method,fare_amount,fare_breakdown,
                    commission_rule_id,cancellation_rule_id,transfer_notice_version,passenger_count,status,confirmed_at)
                  SELECT %s,t.id,t.id,%s,h.hold_type,%s,
                    CASE h.hold_type WHEN 'SEAT' THEN t.seat_price * (SELECT count(*) FROM trip_seats WHERE hold_id=h.id) ELSE t.whole_vehicle_price END,
                    '{}', (business_rule('COMMISSION',t.owner_id,t.product_type,now())).id,
                    (business_rule('CANCELLATION',t.owner_id,t.product_type,now())).id, 'v1',
                    CASE h.hold_type WHEN 'WHOLE_VEHICLE' THEN 4 END, 'CONFIRMED', now()
                  FROM trips t JOIN seat_holds h ON h.trip_id=t.id WHERE h.id=%s RETURNING id""", f"B{next(ids)}", user, method, h)
    c.execute("""INSERT INTO booking_seats(booking_id,trip_id,seat_no,seat_fare)
                 SELECT %s,s.trip_id,s.seat_no,t.seat_price FROM trip_seats s JOIN trips t ON t.id=s.trip_id WHERE s.hold_id=%s""", (b, h))
    c.execute("UPDATE trip_seats SET state='BOOKED', hold_id=NULL, booking_id=%s WHERE hold_id=%s", (b, h))
    c.execute("UPDATE seat_holds SET status='CONVERTED', booking_id=%s WHERE id=%s", (b, h))
    split(c, b)
    return b


def transfer(c, bookings, source, target, requested_as="ADMIN", by=None):
    """Moves seat bookings to another trip. The price, payment and reference of each booking stay the same."""
    c.execute("SELECT 1 FROM trips WHERE id IN (%s,%s) ORDER BY id FOR UPDATE", (source, target))
    declared, locked = c.execute("SELECT declared_mode, locked_mode FROM trips WHERE id=%s", (target,)).fetchone()
    if "PRIVATE_ONLY" in (declared, locked):
        return "MODE_CLOSED"
    t = one(c, """INSERT INTO trip_transfers(from_trip_id,to_trip_id,requested_by,requested_as,reason,deadline_rule_id,refusal_rule_id,difference_rule_id)
                  SELECT a.id,%s,%s,%s,'Few bookings',(business_rule('TRANSFER_DEADLINE',a.owner_id,a.product_type,now())).id,
                    (business_rule('TRANSFER_REFUSAL',a.owner_id,a.product_type,now())).id,
                    (business_rule('TRANSFER_DIFFERENCE',a.owner_id,a.product_type,now())).id FROM trips a WHERE a.id=%s RETURNING id""",
            target, by or user, requested_as, source)
    for b in bookings:
        seats = one(c, "SELECT count(*) FROM booking_seats WHERE booking_id=%s AND trip_id=%s AND released_at IS NULL", b, source)
        m = one(c, """INSERT INTO booking_transfers(transfer_id,booking_id,from_trip_id,to_trip_id,seat_count,customer_amount,receiver_list_amount,provider_amount,difference_amount)
                      SELECT %s,k.id,f.id,o.id,x.n,k.fare_amount,o.seat_price*x.n,y.earns,x.rest-y.earns
                      FROM bookings k JOIN trips g ON g.id=k.original_trip_id, trips f, trips o,
                        LATERAL (SELECT %s::int n, sum(customer_amount-commission_amount) rest FROM commissions WHERE booking_id=k.id) x,
                        LATERAL (SELECT CASE WHEN o.owner_id=g.owner_id THEN x.rest ELSE LEAST(o.seat_price*x.n,x.rest) END earns) y
                      WHERE k.id=%s AND f.id=%s AND o.id=%s RETURNING id""", t, seats, b, source, target)
        LINE = "INSERT INTO commissions(booking_id,owner_id,entry,booking_transfer_id,rule_id,transferred_amount,cash_amount,provider_net,held_amount) "
        c.execute(LINE + """SELECT k.id,f.owner_id,'TRANSFER_OUT',%s,k.commission_rule_id,-x.net,-x.cash,-x.net,0 FROM bookings k, trips f,
                              LATERAL (SELECT sum(provider_net) net, sum(cash_amount) cash FROM commissions WHERE booking_id=k.id AND owner_id=f.owner_id) x
                            WHERE k.id=%s AND f.id=%s""", (m, b, source))
        c.execute(LINE + """SELECT k.id,o.owner_id,'TRANSFER_IN',m.id,k.commission_rule_id,m.provider_amount,CASE k.payment_method WHEN 'CASH' THEN k.fare_amount ELSE 0 END,m.provider_amount,0
                            FROM booking_transfers m JOIN bookings k ON k.id=m.booking_id JOIN trips o ON o.id=m.to_trip_id WHERE m.id=%s""", (m,))
        c.execute(LINE + """SELECT k.id,NULL,'DIFFERENCE',m.id,k.commission_rule_id,0,0,0,m.difference_amount-x.held FROM booking_transfers m JOIN bookings k ON k.id=m.booking_id,
                              LATERAL (SELECT sum(held_amount) held FROM commissions WHERE booking_id=k.id) x WHERE m.id=%s AND m.difference_amount<>x.held""", (m,))
        c.execute("UPDATE trip_seats SET state='AVAILABLE', booking_id=NULL WHERE trip_id=%s AND booking_id=%s", (source, b))
        c.execute("UPDATE booking_seats SET released_at=now() WHERE booking_id=%s AND trip_id=%s AND released_at IS NULL", (b, source))
        c.execute("UPDATE bookings SET trip_id=%s, pickup_stop_id=NULL, dropoff_stop_id=NULL WHERE id=%s", (target, b))
        got = c.execute("""UPDATE trip_seats SET state='BOOKED', booking_id=%s WHERE trip_id=%s AND state='AVAILABLE' AND seat_no IN
                             (SELECT seat_no FROM trip_seats WHERE trip_id=%s AND state='AVAILABLE' ORDER BY seat_no LIMIT %s)""",
                        (b, target, target, seats)).rowcount
        if got != seats:
            c.rollback()
            return "FULL"
        c.execute("""INSERT INTO booking_seats(booking_id,trip_id,seat_no,seat_fare)
                     SELECT %s,trip_id,seat_no,(SELECT fare_amount/%s FROM bookings WHERE id=%s) FROM trip_seats WHERE trip_id=%s AND booking_id=%s""",
                  (b, seats, b, target, b))
    return t


def split(c, b, kept=None):
    """Writes the first line of the money trail once, and a refund line when the customer keeps paying only kept.
    Returns the company that earns now, what the customer pays, what that company earns and the commission."""
    c.execute("""INSERT INTO commissions(booking_id,owner_id,entry,rule_id,customer_amount,commission_amount,cash_amount,provider_net)
                 SELECT k.id,t.owner_id,'BOOKING',k.commission_rule_id,k.fare_amount,x.fee,CASE k.payment_method WHEN 'CASH' THEN k.fare_amount ELSE 0 END,k.fare_amount-x.fee
                 FROM bookings k JOIN trips t ON t.id=k.original_trip_id JOIN business_rules r ON r.id=k.commission_rule_id,
                   LATERAL (SELECT round(k.fare_amount*(r.value->>'percent')::numeric/100,2) fee) x WHERE k.id=%s ON CONFLICT DO NOTHING""", (b,))
    earner = one(c, "SELECT owner_id FROM commissions WHERE booking_id=%s AND entry IN ('BOOKING','TRANSFER_IN') ORDER BY line_no DESC LIMIT 1", b)
    if kept is not None:
        moved = c.execute("SELECT provider_amount/(provider_amount+difference_amount), id FROM booking_transfers WHERE booking_id=%s ORDER BY created_at DESC LIMIT 1", (b,)).fetchone()
        share_back(c, b)
        c.execute("""INSERT INTO commissions(booking_id,owner_id,entry,rule_id,customer_amount,commission_amount,cash_amount,transferred_amount,held_amount,provider_net)
                     SELECT k.id,%(o)s,'REFUND',k.commission_rule_id,%(k)s-s.paid,x.fee-s.fee,CASE k.payment_method WHEN 'CASH' THEN %(k)s-s.paid ELSE 0 END,
                       s.held-y.held,y.held-s.held,%(k)s-s.paid-x.fee+s.fee+s.held-y.held
                     FROM bookings k JOIN business_rules r ON r.id=k.commission_rule_id,
                       LATERAL (SELECT sum(customer_amount) paid, sum(commission_amount) fee, sum(held_amount) held FROM commissions WHERE booking_id=k.id) s,
                       LATERAL (SELECT round(%(k)s*(r.value->>'percent')::numeric/100,2) fee) x,
                       LATERAL (SELECT %(k)s-x.fee-round((%(k)s-x.fee)*%(p)s,2) held) y WHERE k.id=%(b)s""", {"o": earner, "k": kept, "p": moved[0] if moved else 1, "b": b})
    return (earner, *c.execute("""SELECT sum(customer_amount), sum(provider_net) FILTER (WHERE owner_id=%s), sum(commission_amount)
                                  FROM commissions WHERE booking_id=%s""", (earner, b)).fetchone())


SHARE = """INSERT INTO commissions(booking_id,owner_id,entry,booking_transfer_id,rule_id,held_amount,platform_amount,transferred_amount,provider_net)
           VALUES (%s,%s,%s,%s,%s,%s,%s,%s,%s)"""


def allocate(c, b):
    """After the trip: gives out the held difference under the policy, or leaves it held when nobody has decided."""
    m, policy, terms, first, held = c.execute("""
        SELECT m.id, r.id, r.value, g.owner_id, (SELECT sum(held_amount) FROM commissions WHERE booking_id=k.id)
        FROM bookings k JOIN trips g ON g.id=k.original_trip_id JOIN booking_transfers m ON m.booking_id=k.id JOIN trip_transfers t ON t.id=m.transfer_id
        JOIN trips a ON a.id=t.from_trip_id
        LEFT JOIN business_rules r ON r.id=COALESCE(t.difference_rule_id,(business_rule('TRANSFER_DIFFERENCE',a.owner_id,a.product_type,now())).id)
        WHERE k.id=%s ORDER BY m.created_at DESC LIMIT 1""", (b,)).fetchone()
    if not held:
        return "NOTHING_HELD"
    if not policy:
        return "NO_POLICY"
    percent = terms.get("firstCompanyPercent")
    if terms["method"] == "EACH_TIME":
        d = c.execute("SELECT 100-platform_percent FROM difference_decisions WHERE booking_transfer_id=%s", (m,)).fetchone()
        if not d:
            return "WAITS_FOR_ADMIN"
        percent = d[0]
    to_first = one(c, "SELECT round(%s*%s/100,2)", held, percent)
    c.execute(SHARE, (b, None, "DIFFERENCE", m, policy_of(c, b), -held, 0, 0, 0))
    if held - to_first:
        c.execute(SHARE, (b, None, "DIFFERENCE_SHARE", m, policy, 0, held - to_first, 0, 0))
    if to_first:
        c.execute(SHARE, (b, first, "DIFFERENCE_SHARE", m, policy, 0, 0, to_first, to_first))
    return held - to_first, to_first


def policy_of(c, b):
    return one(c, "SELECT commission_rule_id FROM bookings WHERE id=%s", b)


def share_back(c, b):
    """Before a refund after the trip: takes back what was given out of the difference, so that it is held again."""
    given = c.execute("""SELECT owner_id,booking_transfer_id,rule_id,sum(platform_amount),sum(transferred_amount) FROM commissions
                         WHERE booking_id=%s AND entry='DIFFERENCE_SHARE' GROUP BY 1,2,3 HAVING sum(platform_amount)+sum(transferred_amount)<>0""", (b,)).fetchall()
    for o, m, rule, platform, company in given:
        c.execute(SHARE, (b, o, "DIFFERENCE_SHARE", m, rule, 0, -platform, -company, -company))
        c.execute(SHARE, (b, None, "DIFFERENCE", m, policy_of(c, b), platform + company, 0, 0, 0))


def hire_van(c, hire):
    """Puts a hire trip in place while the customer pays, moving unsold seat trips of the same van and driver aside."""
    clash = c.execute("""SELECT t.id FROM trips t, trips h WHERE h.id=%s AND t.id<>h.id AND t.vehicle_id=h.vehicle_id
                         AND t.occupied && h.occupied AND t.status='PUBLISHED' ORDER BY t.id FOR UPDATE OF t""", (hire,)).fetchall()
    for (t,) in clash:
        c.execute("UPDATE trips SET status='PAUSED', paused_for_trip_id=%s WHERE id=%s", (hire, t))
        c.execute("UPDATE trip_assignments SET status='PAUSED' WHERE trip_id=%s AND status IN ('ASSIGNED','ACKNOWLEDGED')", (t,))
    c.execute("INSERT INTO trip_assignments(trip_id,owner_id,driver_id,occupied,assigned_by) SELECT h.id,h.owner_id,%s,h.occupied,%s FROM trips h WHERE h.id=%s",
              (one(c, "SELECT driver_id FROM trips h JOIN (SELECT id AS driver_id, owner_id AS o FROM drivers) d ON d.o=h.owner_id WHERE h.id=%s", hire), user, hire))
    c.execute("UPDATE trips SET status='PUBLISHED' WHERE id=%s", (hire,))
    return "HELD"


def end_hire(c, hire, paid):
    """After payment the seat trips are withdrawn. Without it they go back on sale."""
    if not paid:
        c.execute("UPDATE trips SET status='CANCELLED' WHERE id=%s", (hire,))
        c.execute("UPDATE trip_assignments SET status='RELEASED' WHERE trip_id=%s", (hire,))
        c.execute("UPDATE trip_assignments SET status='ASSIGNED' WHERE status='PAUSED' AND trip_id IN (SELECT id FROM trips WHERE paused_for_trip_id=%s)", (hire,))
        c.execute("UPDATE trips SET status='PUBLISHED' WHERE status='PAUSED' AND paused_for_trip_id=%s", (hire,))
    else:
        c.execute("UPDATE trips SET status='WITHDRAWN' WHERE status='PAUSED' AND paused_for_trip_id=%s", (hire,))


def settle(c, owner, first, last):
    """One payout run for one owner: collects what is ready, then approves it or carries it to the next statement."""
    c.execute("SELECT 1 FROM owners WHERE id=%s FOR UPDATE", (owner,))
    rule, value = c.execute("SELECT (r).id, (r).value FROM (SELECT business_rule('PAYOUT',%s,NULL,now()) r) x", (owner,)).fetchone()
    before = c.execute("""SELECT id, net_amount FROM settlements o WHERE owner_id=%s AND status='CARRIED' AND net_amount<>0
                          AND NOT EXISTS (SELECT 1 FROM settlements n WHERE n.carried_from_id=o.id)""", (owner,)).fetchone() or (None, 0)
    s = one(c, """INSERT INTO settlements(owner_id,period,payout_rule_id,payout_on,carried_from_id,carried_amount)
                  VALUES (%s,daterange(%s,%s),%s,%s,%s,%s) RETURNING id""", owner, first, last, rule, last, *before)
    c.execute("""UPDATE commissions c SET settlement_id=%s FROM bookings b JOIN trips t ON t.id=b.trip_id
                 WHERE b.id=c.booking_id AND c.owner_id=%s AND c.settlement_id IS NULL
                 AND (b.status='CANCELLED' OR (b.status IN ('COMPLETED','NO_SHOW') AND t.actual_completed_at <= now()))
                 AND NOT EXISTS (SELECT 1 FROM payments p WHERE p.booking_id=b.id AND p.gateway_deposit_id IS NULL
                                 AND p.status IN ('SUCCESS','REFUND_PENDING','PARTIALLY_REFUNDED'))""", (s, owner))
    c.execute("""UPDATE settlements s SET (customer_amount,transferred_amount,commission_amount,cash_amount) =
                   (SELECT COALESCE(sum(c.customer_amount),0), COALESCE(sum(c.transferred_amount),0), COALESCE(sum(c.commission_amount),0),
                      COALESCE(sum(c.cash_amount),0)
                    FROM commissions c WHERE c.settlement_id=s.id) WHERE id=%s""", (s,))
    net = one(c, "SELECT net_amount FROM settlements WHERE id=%s", s)
    c.execute("UPDATE settlements SET status=%s WHERE id=%s", ("APPROVED" if net > value["minimumAmount"] else "CARRIED", s))
    return s


def pay_out(c, s):
    """Creates the bank transfer for an approved statement, or says why it has to wait."""
    owner, amount = c.execute("SELECT owner_id, net_amount FROM settlements WHERE id=%s", (s,)).fetchone()
    account = c.execute("SELECT id FROM owner_bank_accounts WHERE owner_id=%s AND status='VERIFIED'", (owner,)).fetchone()
    if not account:
        return "NO_VERIFIED_BANK"
    return one(c, "INSERT INTO payouts(settlement_id,owner_id,bank_account_id,amount,channel,reference) VALUES (%s,%s,%s,%s,'BANK_FILE',%s) RETURNING id",
               s, owner, account[0], amount, f"PO{next(ids)}")


# --- fixtures -----------------------------------------------------------------
root = connect()
for file in ["schema.sql", *sys.argv[2:]]:
    root.execute(pathlib.Path(__file__).with_name(file).read_text())
user = one(root, "INSERT INTO users(phone) VALUES ('+94770000000') RETURNING id")
admin = one(root, "INSERT INTO users(phone) VALUES ('+94770000099') RETURNING id")
own, driver_of = {}, {}  # vehicle or trip -> owner, owner -> driver


def driver(o, u=None, status="VERIFIED", state="ACTIVE", licence="2035-01-01", login=True):
    """A driver of a company, with an own login unless u is the login of the owner."""
    n = next(ids)
    status = status if login else "DRAFT"  # a driver who never signed in cannot be checked
    if login and not u:
        u = one(root, "INSERT INTO users(phone) VALUES (%s) RETURNING id", f"+9477{n:07}")
    d = one(root, """INSERT INTO drivers(owner_id,user_id,full_name,phone,licence_number,licence_class,licence_expires_on,verification_status,account_status)
                     VALUES (%s,%s,'D',%s,%s,'B',%s,%s,%s) RETURNING id""", o, u, f"+9478{n:07}", f"L{n}", licence, status, state)
    root.commit()
    return d


def account(**kw):
    """A company account whose owner is also its first driver."""
    n = next(ids)
    u = one(root, "INSERT INTO users(phone) VALUES (%s) RETURNING id", f"+9476{n:07}")
    o = one(root, "INSERT INTO owners(user_id,owner_type,display_name,legal_name,contact_phone) VALUES (%s,'INDIVIDUAL','A','A','x') RETURNING id", u)
    driver_of[o] = driver(o, u, **kw)
    return o


owner, owner2 = account(), account()
brand = one(root, "INSERT INTO vehicle_brands(name) VALUES ('Toyota') RETURNING id")
model = one(root, "INSERT INTO vehicle_models(brand_id,name) VALUES (%s,'Hiace') RETURNING id", brand)
variant = one(root, "INSERT INTO vehicle_variants(model_id,model_code,name) VALUES (%s,'KDH201','KDH201') RETURNING id", model)
category = one(root, "INSERT INTO vehicle_categories(code,name,min_passenger_seats,max_passenger_seats) VALUES ('LARGE_VAN','Large Van',11,14) RETURNING id")
jaffna, colombo = [one(root, "WITH d AS (INSERT INTO locations(location_type,name_en) VALUES ('DISTRICT',%s) RETURNING id) INSERT INTO locations(parent_id,location_type,name_en,geo,geo_source) SELECT id,'TOWN','Town',ST_MakePoint(%s,%s)::geography,'ADMIN' FROM d RETURNING id", *p)
                   for p in (("Jaffna", 80.0255, 9.6615), ("Colombo", 79.8612, 6.9271))]
root.commit()


def vehicle(o=None, verified=True):
    o = o or account()
    v = one(root, """INSERT INTO vehicles(owner_id,variant_id,category_id,registration_number,air_conditioned,declared_passenger_seats,
                     document_passenger_seats,verified_passenger_seats,verification_status) VALUES (%s,%s,%s,%s,true,14,14,%s,%s) RETURNING id""",
            o, variant, category, f"V{next(ids)}", 14 if verified else None, "VERIFIED" if verified else "PENDING")
    root.commit()
    own[v] = o
    return v


TRIP = f"""INSERT INTO trips(reference,owner_id,vehicle_id,origin_id,destination_id,product_type,departs_at,arrives_at,occupied,
          declared_mode,passenger_seats,seat_price,whole_vehicle_price,created_by)
          SELECT %s,%s,%s,%s,%s,'RETURN_TRIP',d,d+interval '8 hours',tstzrange(d,d+interval '8 hours 30 minutes'),%s,%s,4500,65000,%s
          FROM (SELECT (timestamp '{BASE}' AT TIME ZONE 'Asia/Colombo') + make_interval(hours=>%s) d) x RETURNING id"""
ASSIGN = "INSERT INTO trip_assignments(trip_id,owner_id,driver_id,occupied,assigned_by) SELECT id,owner_id,%s,occupied,%s FROM trips WHERE id=%s"


def draft(v, hour=0, mode="FLEXIBLE", seats=14):
    t = one(root, TRIP, f"T{next(ids)}", own[v], v, colombo, jaffna, mode, seats, user, hour)
    root.execute("INSERT INTO trip_seats(trip_id,seat_no,passenger_seats,label) SELECT %s,n,%s,n::text FROM generate_series(1,%s) n", (t, seats, seats))
    root.commit()
    own[t] = own[v]
    return t


def published(hour=0, mode="FLEXIBLE", seats=14, price=4500):
    v = vehicle()
    d = driver_of[own[v]]
    t = draft(v, hour, mode, seats)
    root.execute("UPDATE trips SET seat_price=%s WHERE id=%s", (price, t))
    root.execute(ASSIGN, (d, user, t))
    root.execute("UPDATE trips SET status='PUBLISHED' WHERE id=%s", (t,))
    root.commit()
    return t, v, d


# --- capacity and verification --------------------------------------------------
print("Capacity and verification")
t, v, d = published()
refused("1  a seat beyond capacity is refused", errors.CheckViolation,
        ("INSERT INTO trip_seats(trip_id,seat_no,passenger_seats,label) VALUES (%s,15,14,'15')", t))
v15 = vehicle(); t15 = draft(v15, seats=15); root.execute(ASSIGN, (driver_of[own[v15]], user, t15)); root.commit()
refused("1  a trip above verified capacity cannot be published", errors.CheckViolation, ("UPDATE trips SET status='PUBLISHED' WHERE id=%s", t15))
vu = vehicle(verified=False); tu = draft(vu); root.execute(ASSIGN, (driver_of[own[vu]], user, tu)); root.commit()
refused("16 an unverified vehicle cannot be published", errors.CheckViolation, ("UPDATE trips SET status='PUBLISHED' WHERE id=%s", tu))
refused("16 VERIFIED needs a verified capacity", errors.CheckViolation, ("UPDATE vehicles SET verification_status='VERIFIED' WHERE id=%s", vu))
vc = vehicle(); tc = draft(vc); root.execute(ASSIGN, (driver_of[own[vc]], user, tc))
root.execute("UPDATE owners SET car_sharing_only=true WHERE id=%s", (own[vc],)); root.commit()
refused("   an owner registered only for car sharing cannot offer van trips", errors.CheckViolation, ("UPDATE trips SET status='PUBLISHED' WHERE id=%s", tc))
refused("   a trip without a driver cannot be published", errors.CheckViolation, ("UPDATE trips SET status='PUBLISHED' WHERE id=%s", draft(vehicle())))

print("Vans, drivers and trips")


def second_trip(hour=2, **kw):
    o = account(**kw)
    return (ASSIGN, driver_of[o], user, draft(vehicle(o), hour))


company = own[v]; v2, d2 = vehicle(company), driver(company)
refused("2  one driver cannot drive two vans at once", errors.ExclusionViolation, (ASSIGN, d, user, draft(v2, 2)))
t2 = draft(v2, 2); root.execute(ASSIGN, (d2, user, t2))
check("V1 a second van with its own driver runs at the same time", root.execute("UPDATE trips SET status='PUBLISHED' WHERE id=%s", (t2,)).rowcount == 1); root.commit()
same = draft(v, 4); root.execute(ASSIGN, (driver(company), user, same)); root.commit()
refused("3  one van cannot be on overlapping trips", errors.ExclusionViolation, ("UPDATE trips SET status='PUBLISHED' WHERE id=%s", same))
refused("4  an unverified driver is refused", errors.CheckViolation, second_trip(status="PENDING"))
refused("5  a suspended driver is refused", errors.CheckViolation, second_trip(state="SUSPENDED"))
refused("   a licence that expires before the trip is refused", errors.CheckViolation, second_trip(licence=BASE - datetime.timedelta(days=20)))
refused("V2 a driver without a login is refused", errors.CheckViolation, (ASSIGN, driver(company, login=False), user, draft(vehicle(company), 60)))
refused("11 a driver of another company is refused", errors.ForeignKeyViolation, (ASSIGN, d, user, draft(vehicle(), 60)))
refused("   a person has one company account only", errors.UniqueViolation,
        ("INSERT INTO owners(user_id,owner_type,display_name,legal_name,contact_phone) SELECT user_id,'INDIVIDUAL','E','E','x' FROM owners WHERE id=%s", company))
MAIN = "INSERT INTO vehicle_driver_assignments(owner_id,vehicle_id,driver_id,assignment_role,effective,assigned_by) VALUES (%s,%s,%s,%s,tstzrange(now(),NULL),%s)"
root.execute(MAIN, (company, v, d, "PRIMARY", user)); root.commit()
refused("V3 a van has one main driver", errors.ExclusionViolation, (MAIN, company, v, d2, "PRIMARY", user))
refused("V3 a driver is the main driver of one van", errors.ExclusionViolation, (MAIN, company, v2, d, "PRIMARY", user))
with connect() as c: check("V3 the same driver can be the backup of another van", c.execute(MAIN, (company, v2, d, "BACKUP", user)).rowcount == 1)
refused("12 assignment history cannot be edited", errors.RestrictViolation,
        ("INSERT INTO driver_assignment_history(trip_id,action,new_driver_id,performed_by) VALUES (%s,'ASSIGN',%s,%s)", t, d, user),
        ("DELETE FROM driver_assignment_history",))
later, lv, ld = published(48)
early = draft(vehicle(own[lv]), 0); root.execute(ASSIGN, (ld, user, early)); root.commit()
refused("2  rescheduling into the driver's other trip is refused", errors.ExclusionViolation,
        ("""UPDATE trips SET departs_at=departs_at+interval '44 hours', arrives_at=arrives_at+interval '44 hours',
            occupied=tstzrange(lower(occupied)+interval '44 hours', upper(occupied)+interval '44 hours') WHERE id=%s""", early))
o = account(); vans = [vehicle(o), vehicle(o)]; drafts = [draft(vans[i % 2], 1) for i in range(20)]
def offer(c, i):
    c.execute(ASSIGN, (driver_of[o], user, drafts[i]))
    return c.execute("UPDATE trips SET status='PUBLISHED' WHERE id=%s", (drafts[i],)).rowcount
r = race(20, offer)
check("3  20 simultaneous overlapping trips of one driver on two vans: one wins", r.count(1) == 1, f"{r.count(1)} won")
both = 0
for _ in range(10):
    o = account(); at = draft(vehicle(o), 1)
    leave = "INSERT INTO driver_unavailability(driver_id,period,created_by) SELECT %s,occupied,%s FROM trips WHERE id=%s"
    r = race(2, lambda c, i: c.execute(ASSIGN if i else leave, (driver_of[o], user, at)).rowcount)
    both += r.count(1) != 1
check("   a trip against a leave request, 10 races: never both", both == 0)

print("Booking engine")
t, _, _ = published(100)
r = race(50, lambda c, i: hold(c, t, user, [5]))
check("6  50 simultaneous holds of one seat: one wins", sum(isinstance(x, uuid.UUID) for x in r) == 1, f"{r.count('TAKEN')} refused")

# Seats that a company does not sell on one trip
shut, _, _ = published(3000)
with connect() as c:
    c.execute("UPDATE trip_seats SET state='BLOCKED' WHERE trip_id=%s AND seat_no IN (12,13,14)", (shut,))
    hold(c, shut, user, [1])
refused("   a seat that is not for sale cannot be held", errors.CheckViolation,
        ("INSERT INTO seat_holds(trip_id,user_id,hold_type,expires_at) VALUES (%s,%s,'SEAT',now()+interval '8 minutes')", shut, user),
        ("UPDATE trip_seats SET state='HELD', hold_id=(SELECT id FROM seat_holds WHERE trip_id=%s LIMIT 1) WHERE trip_id=%s AND seat_no=12", shut, shut))
refused("   a seat that somebody is paying for cannot be closed", errors.CheckViolation,
        ("UPDATE trip_seats SET state='BLOCKED', hold_id=NULL WHERE trip_id=%s AND seat_no=1", shut))
with connect() as c:
    c.execute("UPDATE trip_seats SET state='AVAILABLE' WHERE trip_id=%s AND seat_no=12", (shut,))
    c.execute("INSERT INTO trip_seat_changes(trip_id,closed_before,closed_after,on_sale,changed_by) VALUES (%s,'{12,13,14}','{13,14}',true,%s)", (shut, user))
    check("   a closed seat can be opened again", one(c, "SELECT count(*) FROM trip_seats WHERE trip_id=%s AND state='BLOCKED'", shut) == 2)
refused("   the history of seat changes cannot be rewritten", errors.RestrictViolation, ("DELETE FROM trip_seat_changes WHERE trip_id=%s", shut))

bad = 0
for k in range(10):
    t, _, _ = published(100)
    def book(c, i):
        h = hold(c, t, user, [i] if i else None)
        return confirm(c, t, user, h) if isinstance(h, uuid.UUID) else h
    r = race(15, book)
    kinds = dict(root.execute("SELECT booking_type, count(*) FROM bookings WHERE trip_id=%s AND status='CONFIRMED' GROUP BY 1", (t,)).fetchall())
    booked, locked = root.execute("SELECT (SELECT count(*) FROM trip_seats WHERE trip_id=%s AND state='BOOKED'), (SELECT locked_mode FROM trips WHERE id=%s)", (t, t)).fetchone()
    root.commit()
    good = (kinds == {"WHOLE_VEHICLE": 1} and booked == 14 and locked == "PRIVATE_ONLY") or \
           (set(kinds) == {"SEAT"} and booked == kinds["SEAT"] and locked == "SEAT_ONLY")
    bad += not good
check("7  whole van against 14 seat buyers, 10 races: never both", bad == 0)

t, _, _ = published(100)
with connect() as c: h = hold(c, t, user, [3], minutes=0)
with connect() as c: check("9  an expired hold cannot be confirmed", confirm(c, t, user, h) == "HOLD_EXPIRED")
with connect() as c: h2 = hold(c, t, user, None); check("   an expired hold frees the seat for a whole-van request", isinstance(h2, uuid.UUID))
with connect() as c: c.execute("UPDATE trip_seats SET state='AVAILABLE',hold_id=NULL WHERE hold_id=%s", (h2,)); c.execute("UPDATE seat_holds SET status='RELEASED' WHERE id=%s", (h2,))
check("   releasing the only hold leaves the mode open", one(root, "SELECT locked_mode IS NULL FROM trips WHERE id=%s", t)); root.commit()
with connect() as c: b = confirm(c, t, user, hold(c, t, user, [3]))
with connect() as c:
    c.execute("UPDATE trip_seats SET state='AVAILABLE',booking_id=NULL WHERE booking_id=%s", (b,)); c.execute("UPDATE bookings SET status='CANCELLED' WHERE id=%s", (b,))
with connect() as c: check("7  cancelling does not reopen whole-van booking", hold(c, t, user, None) == "MODE_CLOSED")
refused("7  the locked mode cannot be cleared without authorization", errors.CheckViolation, ("UPDATE trips SET locked_mode=NULL WHERE id=%s", t))
with connect() as c:
    c.execute("INSERT INTO trip_mode_overrides(trip_id,previous_mode,reason,authorized_by) VALUES (%s,'SEAT_ONLY','Owner request, no bookings left',%s)", (t, user))
    check("   an authorized, recorded override can clear it", c.execute("UPDATE trips SET locked_mode=NULL WHERE id=%s", (t,)).rowcount == 1)

engine_trip = t
print("Transfers between companies")
nila, _, _ = published(100, "SEAT_ONLY", 11, 4800)
jana, _, _ = published(101, "SEAT_ONLY", 11, 4400)
with connect() as c: k = confirm(c, nila, user, hold(c, nila, user, [1, 2]))
root.execute("INSERT INTO payments(booking_id,provider,provider_reference,amount,status) VALUES (%s,'sandbox','p2',9600,'SUCCESS')", (k,)); root.commit()
KEEP = "SELECT reference, fare_amount, original_trip_id, passenger_id, (SELECT array_agg((id,amount,status)::text) FROM payments WHERE booking_id=k.id) FROM bookings k WHERE id=%s"
before = root.execute(KEEP, (k,)).fetchone(); root.commit()
with connect() as c: check("   commission is 10% by default", split(c, k) == (own[nila], 9600, 8640, 960))
with connect() as c: transfer(c, [k], nila, jana)
with connect() as c: got = split(c, k)
check("T1 two seats at 4,800 moved to a 4,400 trip: customer 9,600, commission 960 once, Jana 8,640", got == (own[jana], 9600, 8640, 960))
TRAIL = "SELECT entry,owner_id,customer_amount,commission_amount,provider_net FROM commissions WHERE booking_id=%s ORDER BY line_no"
check("M1 the trail shows booking, commission, move, adjustment and final company", root.execute(TRAIL, (k,)).fetchall() ==
      [("BOOKING", own[nila], 9600, 960, 8640), ("TRANSFER_OUT", own[nila], 0, 0, -8640), ("TRANSFER_IN", own[jana], 0, 0, 8640)]); root.commit()
check("T2 reference, price, payment and original trip are unchanged", root.execute(KEEP, (k,)).fetchone() == before)
taken = dict(root.execute("SELECT trip_id, count(*) FROM trip_seats WHERE state='BOOKED' AND trip_id IN (%s,%s) GROUP BY 1", (nila, jana)).fetchall()); root.commit()
check("T3 the old seats are free and the new ones taken", taken == {jana: 2})
total = root.execute("SELECT owner_id, sum(provider_net) FROM commissions WHERE booking_id=%s GROUP BY 1", (k,)).fetchall(); root.commit()
check("   the first company ends with nothing, the second with 8,640", dict(total) == {own[nila]: 0, own[jana]: 8640})
dear, _, _ = published(102, "SEAT_ONLY", 11, 5000)
nila2, _, _ = published(100, "SEAT_ONLY", 11, 4800)
with connect() as c: k2 = confirm(c, nila2, user, hold(c, nila2, user, [1]))
with connect() as c: transfer(c, [k2], nila2, dear, "OWNER"); got = split(c, k2)
check("T4 moved to a 5,000 trip: customer 4,800, commission 480 once, Jana 4,320", got == (own[dear], 4800, 4320, 480))
refused("M2 a second commission for a booking is refused", errors.UniqueViolation,
        ("INSERT INTO commissions(booking_id,owner_id,entry,rule_id,customer_amount,commission_amount,provider_net) SELECT booking_id,owner_id,entry,rule_id,customer_amount,commission_amount,provider_net FROM commissions WHERE booking_id=%s AND entry='BOOKING'", k2))
back, _, _ = published(103, "SEAT_ONLY", 11, 4000)
with connect() as c: transfer(c, [k2], dear, back); got = split(c, k2)
check("M3 moved a second time: still one commission of 480, the last company gets its price of 4,000", got == (own[back], 4800, 4000, 480))
total = dict(root.execute("SELECT owner_id, sum(provider_net) FROM commissions WHERE booking_id=%s AND owner_id IS NOT NULL GROUP BY 1", (k2,)).fetchall()); root.commit()
check("M3 the two earlier companies get nothing", total == {own[nila2]: 0, own[dear]: 0, own[back]: 4000})
refused("T5 the price of a booking cannot change", errors.RestrictViolation, ("UPDATE bookings SET fare_amount=5000 WHERE id=%s", k2))
refused("T5 a booking cannot move without a recorded transfer", errors.RestrictViolation, ("UPDATE bookings SET trip_id=%s WHERE id=%s", nila2, k2))


def refused_transfer(name, bookings, source, target):
    try:
        with connect() as c: transfer(c, bookings, source, target)
    except errors.CheckViolation as e: check(name, True, str(e).splitlines()[0])
    else: check(name, False, "was accepted")


other_day, _, _ = published(130, "SEAT_ONLY", 11)
nila3, _, _ = published(100, "SEAT_ONLY", 11, 4800)
with connect() as c: k3 = confirm(c, nila3, user, hold(c, nila3, user, [1]))
refused_transfer("T6 a trip on another day is refused", [k3], nila3, other_day)
root.execute("UPDATE trips SET accepts_transfers=false WHERE id=%s", (dear,)); root.commit()
refused_transfer("   a company can close a trip to transfers", [k3], nila3, dear)
hired, _, _ = published(103, "FLEXIBLE", 11)
with connect() as c: confirm(c, hired, user, hold(c, hired, user, None))
with connect() as c: check("   nobody is moved into a fully hired van", transfer(c, [k3], nila3, hired) == "MODE_CLOSED")


def depart_in(minutes, *trips):
    for x in trips:
        root.execute("""UPDATE trips SET departs_at=d, arrives_at=d+interval '8 hours', occupied=tstzrange(d, d+interval '8 hours 30 minutes')
                        FROM (SELECT now()+make_interval(mins=>%s) d) y WHERE id=%s""", (minutes, x))
    root.commit()


near, _, _ = published(100, "SEAT_ONLY", 11)
depart_in(361, nila3, near)
with connect() as c: check("T7 a transfer 6 hours and 1 minute before departure works", isinstance(transfer(c, [k3], nila3, near), uuid.UUID))
nila4, _, _ = published(100, "SEAT_ONLY", 11); near2, _, _ = published(100, "SEAT_ONLY", 11)
with connect() as c: k4 = confirm(c, nila4, user, hold(c, nila4, user, [1]))
depart_in(359, nila4, near2)
refused_transfer("T7 a transfer 5 hours and 59 minutes before departure is refused", [k4], nila4, near2)

bad = 0
for _ in range(10):
    target, _, _ = published(101, "SEAT_ONLY", 11)
    with connect() as c: confirm(c, target, user, hold(c, target, user, list(range(3, 12))))
    sources = []
    for _ in range(4):
        x, _, _ = published(100, "SEAT_ONLY", 11)
        with connect() as c: sources.append((x, confirm(c, x, user, hold(c, x, user, [1, 2]))))
    def fill(c, i):
        if i < 4:
            return transfer(c, [sources[i][1]], sources[i][0], target)
        h = hold(c, target, user, [i % 2 + 1])
        return confirm(c, target, user, h) if isinstance(h, uuid.UUID) else h
    r = race(10, fill)
    lost = one(root, """SELECT count(*) FROM bookings b WHERE status='CONFIRMED' AND (SELECT count(*) FROM trip_seats s WHERE s.booking_id=b.id AND s.trip_id=b.trip_id)
                        <> (SELECT count(*) FROM booking_seats k WHERE k.booking_id=b.id AND k.released_at IS NULL)"""); root.commit()
    full = one(root, "SELECT count(*) FROM trip_seats WHERE trip_id=%s AND state='BOOKED'", target); root.commit()
    bad += lost != 0 or full != 11 or any(x not in ("FULL", "TAKEN") for x in r if not isinstance(x, uuid.UUID))
check("T8 4 transfers and 6 buyers for the last 2 seats, 10 races: never overbooked, nobody loses a seat", bad == 0)

print("Seat trips and full van hire of the same van")


def hire_trip(v, hour):
    return draft(v, hour, "PRIVATE_ONLY")


t, v, d = published(200, "SEAT_ONLY"); h = hire_trip(v, 203)
with connect() as c: hire_van(c, h)
STATUS = "SELECT status FROM trips WHERE id=%s"
with connect() as c: check("H1 an unsold seat trip pauses while a hire of the van is paid, with the same driver", one(c, STATUS, t) == "PAUSED")
with connect() as c: end_hire(c, h, paid=False)
with connect() as c: check("H2 it returns to sale when the payment fails", one(c, STATUS, t) == "PUBLISHED" and one(c, STATUS, h) == "CANCELLED")
h = hire_trip(v, 203)
with connect() as c: hire_van(c, h); end_hire(c, h, paid=True)
with connect() as c: check("H3 it is withdrawn when the hire is confirmed", one(c, STATUS, t) == "WITHDRAWN")
bad, wins = 0, []
for _ in range(20):
    t, v, _ = published(200, "SEAT_ONLY"); h = hire_trip(v, 203)
    def compete(c, i):
        if i == 0:
            return hire_van(c, h)
        x = c.execute(STATUS + " FOR UPDATE", (t,)).fetchone()[0]
        return hold(c, t, user, [i]) if x == "PUBLISHED" else "CLOSED"
    r = race(4, compete)
    seat = any(isinstance(x, uuid.UUID) for x in r[1:]); wins.append("seat" if seat else "hire")
    bad += seat == (r[0] == "HELD")
check("H4 a hire against 3 seat buyers of the same van, 20 races: exactly one side wins", bad == 0, f"hire {wins.count('hire')}, seats {wins.count('seat')}")

print("Business rules")
refused("B1 a rule cannot start in the past", errors.CheckViolation,
        ("INSERT INTO business_rules(rule_key,owner_id,value,effective) VALUES ('COMMISSION',%s,'{\"percent\":5}',tstzrange(now()-interval '1 day',NULL))", owner))
refused("B1 a rule in use cannot be edited", errors.RestrictViolation, ("UPDATE business_rules SET value='{\"percent\":5}' WHERE rule_key='COMMISSION'",))
refused("B1 a rule in use cannot be removed", errors.RestrictViolation, ("DELETE FROM business_rules WHERE rule_key='CANCELLATION'",))
refused("   impossible values are refused", errors.CheckViolation,
        ("INSERT INTO business_rules(rule_key,owner_id,value,effective) VALUES ('COMMISSION',%s,'{\"percent\":120}',tstzrange(now(),NULL))", owner))
refused("   unknown rules are refused", errors.CheckViolation, ("INSERT INTO business_rules(rule_key,value,effective) VALUES ('OTHER','{}',tstzrange(now(),NULL))",))
refused("   two rules cannot apply at once", errors.ExclusionViolation,
        ("INSERT INTO business_rules(rule_key,value,effective) VALUES ('COMMISSION','{\"percent\":12}',tstzrange(now(),NULL))",))
t, _, _ = published(100, "SEAT_ONLY")
with connect() as c: old = confirm(c, t, user, hold(c, t, user, [1]))
with connect() as c:
    c.execute("UPDATE business_rules SET effective=tstzrange(lower(effective),now()) WHERE rule_key='COMMISSION' AND owner_id IS NULL")
    c.execute("INSERT INTO business_rules(rule_key,value,effective) VALUES ('COMMISSION',%s,tstzrange(now(),NULL))", (Json({"percent": 12}),))
with connect() as c: new = confirm(c, t, user, hold(c, t, user, [2]))
with connect() as c: check("B2 after a change to 12%, the older booking keeps 10% and a new one gets 12%", (split(c, old)[3], split(c, new)[3]) == (450, 540))
with connect() as c: c.execute("INSERT INTO business_rules(rule_key,owner_id,value,effective) VALUES ('COMMISSION',%s,%s,tstzrange(now()+interval '7 days',NULL))", (owner, Json({"percent": 8})))
RATE = "SELECT ((business_rule('COMMISSION',%s,'SCHEDULED',now()+make_interval(days=>%s))).value->>'percent')::numeric"
with connect() as c: check("B3 a planned rule for one company starts on its date and for that company only",
                           [one(c, RATE, *x) for x in ((owner, 0), (owner, 8), (owner2, 8))] == [12, 8, 12])

print("Refusing a transfer")
with connect() as c:  # back to 10% after the change to 12% above
    c.execute("UPDATE business_rules SET effective=tstzrange(lower(effective),now()) WHERE rule_key='COMMISSION' AND owner_id IS NULL AND upper_inf(effective)")
    c.execute("INSERT INTO business_rules(rule_key,value,effective) VALUES ('COMMISSION',%s,tstzrange(now(),NULL))", (Json({"percent": 10}),))
ANSWER = "INSERT INTO transfer_responses(booking_transfer_id,response,refund_amount,replacement_id,responded_by) VALUES (%s,%s,%s,%s,%s)"
LAST = "SELECT id FROM booking_transfers WHERE booking_id=%s ORDER BY created_at DESC LIMIT 1"


def moved(hour=100):
    """A customer who paid 4,800 and was moved to a 4,400 trip."""
    a, _, _ = published(hour, "SEAT_ONLY", 11, 4800); z, _, _ = published(hour + 1, "SEAT_ONLY", 11, 4400)
    with connect() as c: k = confirm(c, a, user, hold(c, a, user, [1])); split(c, k)
    with connect() as c: transfer(c, [k], a, z); split(c, k); return k, z, one(c, LAST, k)


k, z, m = moved()
refused("F1 only the customer can answer", errors.CheckViolation, (ANSWER, m, "REFUSED", 4800, None, admin))
refused("F2 a wrong refund is refused", errors.CheckViolation, (ANSWER, m, "REFUSED", 2400, None, user))
def refuse(c, i):
    c.execute(ANSWER, (m, "REFUSED", 4800, None, user))
    c.execute("UPDATE trip_seats SET state='AVAILABLE',booking_id=NULL WHERE booking_id=%s", (k,))
    c.execute("UPDATE booking_seats SET released_at=now() WHERE booking_id=%s AND released_at IS NULL", (k,))
    c.execute("UPDATE bookings SET status='CANCELLED' WHERE id=%s", (k,)); split(c, k, 0)
    return "REFUNDED"
r = race(10, refuse)
check("F2 a refusal pays back the full 4,800 once, also when sent 10 times", r.count("REFUNDED") == 1)
with connect() as c: check("F2 then no company and no commission keeps any of it",
                           c.execute("SELECT sum(customer_amount),sum(provider_net),sum(commission_amount) FROM commissions WHERE booking_id=%s", (k,)).fetchone() == (0, 0, 0))
k, z, m = moved(); other, _, _ = published(102, "SEAT_ONLY", 11, 5200)
stranger_id = one(root, "SELECT user_id FROM owners WHERE id=%s", owner); root.commit()
try:
    with connect() as c: transfer(c, [k], z, other, "CUSTOMER", stranger_id)
except errors.CheckViolation: check("F3 nobody else can choose another trip for the customer", True)
else: check("F3 nobody else can choose another trip for the customer", False)
with connect() as c:
    transfer(c, [k], z, other, "CUSTOMER"); got = split(c, k)
    c.execute(ANSWER, (m, "OTHER_TRIP", None, one(c, LAST, k), user))
check("F3 the customer picks another trip at 5,200 and still pays 4,800", got == (own[other], 4800, 4320, 480))
try:
    with connect() as c: transfer(c, [k], other, z, "CUSTOMER")
except errors.CheckViolation: check("F3 the choice is offered once per move", True)
else: check("F3 the choice is offered once per move", False)
k, z, m = moved(); depart_in(181, z)
with connect() as c: check("F4 a refusal 3 hours and 1 minute before departure works", c.execute(ANSWER, (m, "REFUSED", 4800, None, user)).rowcount == 1)
k, z, m = moved(); depart_in(179, z)
refused("F4 a refusal 2 hours and 59 minutes before departure is too late", errors.CheckViolation, (ANSWER, m, "REFUSED", 4800, None, user))
refused("F6 silence means travelling on the new trip", errors.CheckViolation, (ANSWER, m, "REFUSED", 4800, None, None))
k, z, m = moved()
with connect() as c:
    c.execute("UPDATE business_rules SET effective=tstzrange(lower(effective),now()) WHERE rule_key='TRANSFER_REFUSAL'")
    c.execute("INSERT INTO business_rules(rule_key,value,effective) VALUES ('TRANSFER_REFUSAL',%s,tstzrange(now(),NULL))", (Json({"allowed": True, "refundPercent": 80, "offerOtherTrip": False, "answerUntilHours": 1, "withoutAnswer": "REFUND"}),))
with connect() as c: check("F5 after the admin changes the policy, customers moved earlier keep their 100%", c.execute(ANSWER, (m, "REFUSED", 4800, None, user)).rowcount == 1)
k, z, m = moved()
with connect() as c: check("F5 customers moved later get the new 80%", c.execute(ANSWER, (m, "REFUSED", 3840, None, user)).rowcount == 1)
k, z, m = moved()
refused("F6 no automatic refund while the customer can still answer", errors.CheckViolation, (ANSWER, m, "REFUSED", 3840, None, None))
depart_in(59, z)
with connect() as c: check("F6 an admin can make silence mean a refund", c.execute(ANSWER, (m, "REFUSED", 3840, None, None)).rowcount == 1)
k, z, m = moved(); other, _, _ = published(102, "SEAT_ONLY", 11, 4400)
try:
    with connect() as c: transfer(c, [k], z, other, "CUSTOMER")
except errors.CheckViolation: check("F5 the admin can switch off the choice of another trip", True)
else: check("F5 the admin can switch off the choice of another trip", False)

print("Money")
t = engine_trip
with connect() as c: b = engine_booking = confirm(c, t, user, hold(c, t, user, [4]))
pay = one(root, "INSERT INTO payments(booking_id,provider,provider_reference,amount,status) VALUES (%s,'sandbox','p1',4500,'SUCCESS') RETURNING id", b); root.commit()
r = race(20, lambda c, i: c.execute("""INSERT INTO payment_events(payment_id,provider,provider_event_id,event_type,payload)
                                      VALUES (%s,'sandbox','evt-1','success','{}') ON CONFLICT DO NOTHING""", (pay,)).rowcount)
check("8  20 copies of one webhook: one is processed", r.count(1) == 1)
r = race(10, lambda c, i: c.execute("INSERT INTO refunds(payment_id,amount,reason) VALUES (%s,1000,'PAID_TWICE')", (pay,)).rowcount)
check("   10 simultaneous refunds of 1000 on 4500: four fit", r.count(1) == 4, f"{r.count(1)} accepted")
refused("   the amount of a refund never changes", errors.RestrictViolation, ("UPDATE refunds SET amount=1 WHERE payment_id=%s", pay))
refused("   a refund is not back before it was sent", errors.RestrictViolation, ("UPDATE refunds SET status='SUCCEEDED', finished_at=now() WHERE payment_id=%s", pay))
driver_user = one(root, "INSERT INTO users(phone) VALUES ('+94770000001') RETURNING id"); root.commit()
CHARGE = "INSERT INTO additional_charges(booking_id,charge_type,description,amount,requested_by,status,decided_by,decided_at) VALUES (%s,'WAITING','x',500,%s,'APPROVED',%s,now())"
refused("13 the driver cannot approve an extra charge", errors.CheckViolation, (CHARGE, b, driver_user, driver_user))
with connect() as c: check("13 the passenger can approve it", c.execute(CHARGE, (b, driver_user, user)).rowcount == 1)
charge = one(root, "INSERT INTO additional_charges(booking_id,charge_type,description,amount,requested_by) VALUES (%s,'TOLL','x',300,%s) RETURNING id", b, driver_user); root.commit()
refused("13 a charge cannot be paid before the approval", errors.CheckViolation, ("UPDATE additional_charges SET status='PAID',decided_by=%s,decided_at=now() WHERE id=%s", user, charge))
refused("13 the amount of a charge cannot change", errors.CheckViolation, ("UPDATE additional_charges SET amount=400 WHERE id=%s", charge))
LEDGER = "INSERT INTO ledger_entries(transaction_id,account,amount,description) VALUES (%s,%s,%s,'x')"
x = uuid.uuid4()
refused("   an unbalanced ledger transaction is refused", errors.CheckViolation, (LEDGER, x, "BANK", 100), (LEDGER, x, "OWNER_PAYABLE", -90))

print("Payouts")



def bank(o, verify=True):
    a = one(root, """INSERT INTO owner_bank_accounts(owner_id,bank_code,branch_code,holder_name,account_number_encrypted,account_last4,branch_name,account_fingerprint,proof_storage_key)
                     VALUES (%s,'7010','001','A','secret','1234','Jaffna','f','k') RETURNING id""", o)
    if verify:
        root.execute("UPDATE owner_bank_accounts SET status='REPLACED' WHERE owner_id=%s AND status='VERIFIED'", (o,))
        root.execute("UPDATE owner_bank_accounts SET status='VERIFIED',verification_method='DOCUMENT',verified_by=%s,decided_at=now() WHERE id=%s", (admin, a))
    root.commit()
    return a


def paid_booking(t, seats, arrived=True):
    with connect() as c:
        b = confirm(c, t, user, hold(c, t, user, seats)); split(c, b)
        amount = one(c, "SELECT fare_amount FROM bookings WHERE id=%s", b)
        p = one(c, "INSERT INTO payments(booking_id,provider,provider_reference,amount,status) VALUES (%s,'sandbox',%s,%s,'SUCCESS') RETURNING id", b, f"P{next(ids)}", amount)
        if arrived: deposit(c, p)
    return b, p


def deposit(c, p):
    """The gateway sends the money to the bank account of the platform and keeps its fee."""
    fee = "round(amount*0.03,2)"
    g = one(c, f"""INSERT INTO gateway_deposits(provider,provider_reference,gross_amount,fee_amount,net_amount,received_on)
                   SELECT 'sandbox',%s,amount,{fee},amount-{fee},current_date FROM payments WHERE id=%s RETURNING id""", f"G{next(ids)}", p)
    c.execute(f"UPDATE payments SET gateway_deposit_id=%s, gateway_fee={fee} WHERE id=%s", (g, p))


def finish(t):
    root.execute("UPDATE trips SET status='IN_PROGRESS',actual_started_at=now() WHERE id=%s", (t,))
    root.execute("UPDATE trips SET status='COMPLETED',actual_completed_at=now() WHERE id=%s", (t,))
    root.execute("UPDATE bookings SET status='COMPLETED' WHERE trip_id=%s AND status='CONFIRMED'", (t,)); root.commit()


TODAY = datetime.date.today()
week = lambda n: (TODAY + datetime.timedelta(days=7 * n), TODAY + datetime.timedelta(days=7 * n + 7))
LINES = "SELECT customer_amount,commission_amount,transferred_amount,cash_amount,carried_amount,net_amount,status FROM settlements WHERE id=%s"
t, _, _ = published(300, "SEAT_ONLY", 11, 4800); o = own[t]
b, p = paid_booking(t, [1])
refused("P1 nothing is paid out before the trip is finished", errors.CheckViolation,
        ("INSERT INTO settlements(owner_id,period,payout_rule_id,payout_on) SELECT %s,daterange(%s,%s),(business_rule('PAYOUT',%s,NULL,now())).id,%s", o, *week(9), o, TODAY),
        ("UPDATE commissions SET settlement_id=(SELECT id FROM settlements WHERE owner_id=%s) WHERE booking_id=%s", o, b))
late, lp = paid_booking(t, [2], arrived=False)
finish(t)
with connect() as c: s1 = settle(c, o, *week(0))
with connect() as c: check("P2 the example: customer 4,800, commission 480, owner 4,320", c.execute(LINES, (s1,)).fetchone() == (4800, 480, 0, 0, 0, 4320, "APPROVED"))
with connect() as c: check("P3 a payment that has not reached the platform waits", one(c, "SELECT settlement_id IS NULL FROM commissions WHERE booking_id=%s", late))
with connect() as c: check("P4 without a verified bank account the payout waits", pay_out(c, s1) == "NO_VERIFIED_BANK")
pending = bank(o, verify=False)
PAYOUT = "INSERT INTO payouts(settlement_id,owner_id,bank_account_id,amount,channel,reference) VALUES (%s,%s,%s,%s,'BANK_FILE',%s)"
refused("P4 an unchecked account is refused", errors.CheckViolation, (PAYOUT, s1, o, pending, 4320, "X1"))
VERIFY = "UPDATE owner_bank_accounts SET status='VERIFIED',verification_method='DOCUMENT',verified_by=%s,decided_at=now() WHERE id=%s"
o_user = one(root, "SELECT user_id FROM owners WHERE id=%s", o); root.commit()
refused("P4 owners cannot approve their own account", errors.CheckViolation, (VERIFY, o_user, pending))
root.execute(VERIFY, (admin, pending)); root.commit()
refused("P5 bank details cannot be changed in place", errors.RestrictViolation, ("UPDATE owner_bank_accounts SET account_number_encrypted='other' WHERE id=%s", pending))
stranger = account(); foreign = bank(stranger)
refused("P5 money cannot go to the account of someone else", errors.ForeignKeyViolation, (PAYOUT, s1, o, foreign, 4320, "X2"))
refused("P5 a payout must match its statement", errors.CheckViolation, (PAYOUT, s1, o, pending, 5000, "X3"))
r = race(10, lambda c, i: pay_out(c, s1))
check("P6 10 simultaneous payout runs send the money once", sum(isinstance(x, uuid.UUID) for x in r) == 1)
po = next(x for x in r if isinstance(x, uuid.UUID))
refused("P7 a statement is paid only after the bank confirms", errors.CheckViolation, ("UPDATE settlements SET status='PAID',paid_at=now() WHERE id=%s", s1))
root.execute("UPDATE payouts SET status='SENT' WHERE id=%s", (po,))
root.execute("UPDATE payouts SET status='RETURNED',failure_reason='Account closed' WHERE id=%s", (po,)); root.commit()
new_account = bank(o)
with connect() as c: again = pay_out(c, s1)
check("P7 a returned transfer is sent again to the new checked account", one(root, "SELECT bank_account_id FROM payouts WHERE id=%s", again) == new_account)
root.execute("UPDATE payouts SET status='SENT' WHERE id=%s", (again,)); root.execute("UPDATE payouts SET status='PAID' WHERE id=%s", (again,))
root.execute("UPDATE settlements SET status='PAID',paid_at=now() WHERE id=%s", (s1,)); root.commit()
refused("P8 a closed statement cannot change", errors.RestrictViolation, ("UPDATE settlements SET commission_amount=0 WHERE id=%s", s1))
refused("P8 an amount cannot be paid out twice", errors.RestrictViolation, ("UPDATE commissions SET settlement_id=NULL WHERE settlement_id=%s", s1))
refused("P8 a line cannot be edited", errors.RestrictViolation, ("UPDATE commissions SET commission_amount=5 WHERE booking_id=%s", b))
with connect() as c: split(c, b, 0); c.execute("UPDATE bookings SET status='CANCELLED' WHERE id=%s", (b,))
with connect() as c: s2 = settle(c, o, *week(1))
with connect() as c: check("P9 a full refund after the payout becomes a debt of 4,320 on the next statement",
                           c.execute(LINES, (s2,)).fetchone() == (-4800, -480, 0, 0, 0, -4320, "CARRIED"))
with connect() as c: deposit(c, lp)
with connect() as c: s3 = settle(c, o, *week(2))
with connect() as c: check("P9 the next earnings pay the debt first", c.execute(LINES, (s3,)).fetchone() == (4800, 480, 0, 0, -4320, 0, "CARRIED"))
t, _, _ = published(300, "SEAT_ONLY", 11, 4800); o = own[t]; b, p = paid_booking(t, [1])
with connect() as c: got = split(c, b, 2400); c.execute("UPDATE bookings SET status='CANCELLED' WHERE id=%s", (b,))
check("P10 late cancellation with 50% back: platform 240, owner 2,160", got == (o, 2400, 2160, 240))
with connect() as c: s = settle(c, o, *week(0))
with connect() as c: check("P10 the statement shows the same", c.execute(LINES, (s,)).fetchone() == (2400, 240, 0, 0, 0, 2160, "APPROVED"))
src, _, _ = published(300, "SEAT_ONLY", 11, 4800); dst, _, _ = published(301, "SEAT_ONLY", 11, 4400)
b, p = paid_booking(src, [1])
with connect() as c: transfer(c, [b], src, dst); split(c, b)
finish(dst)
with connect() as c: s, z = settle(c, own[dst], *week(0)), settle(c, own[src], *week(0))
with connect() as c: check("P11 a moved customer: the receiving company is paid 4,320, the first company nothing",
                           (c.execute(LINES, (s,)).fetchone(), c.execute(LINES, (z,)).fetchone()) == ((0, 0, 4320, 0, 0, 4320, "APPROVED"), (4800, 480, -4320, 0, 0, 0, "CARRIED")))
t, _, _ = published(300, "SEAT_ONLY", 11, 4800)
CASH = """INSERT INTO bookings(reference,trip_id,original_trip_id,passenger_id,booking_type,payment_method,fare_amount,fare_breakdown,commission_rule_id,cancellation_rule_id,transfer_notice_version,status)
          SELECT %s,id,id,%s,'SEAT','CASH',4800,'{}',(business_rule('COMMISSION',owner_id,product_type,now())).id,(business_rule('CANCELLATION',owner_id,product_type,now())).id,%s,'CONFIRMED' FROM trips WHERE id=%s"""
refused("P12 cash is refused while the rule is off", errors.CheckViolation, (CASH, "C1", user, "v1", t))
root.execute("INSERT INTO business_rules(rule_key,owner_id,value,effective) VALUES ('CASH_PAYMENT',%s,'{\"enabled\":true}',tstzrange(now(),NULL))", (own[t],)); root.commit()
refused("P13 a seat needs the accepted transfer notice", errors.CheckViolation, (CASH, "C2", user, None, t))
b = one(root, CASH + " RETURNING id", "C3", user, "v1", t); split(root, b)
TAKE = "INSERT INTO cash_collections(booking_id,amount_collected,collected_by,collected_at,receipt_reference) VALUES (%s,%s,%s,now(),%s)"
refused("P12 the cash due is the fare", errors.CheckViolation, ("INSERT INTO cash_dues VALUES (%s,4000)", b))
root.execute("INSERT INTO cash_dues VALUES (%s,4800)", (b,)); root.commit()
check("10 cash due is not collected", root.execute("SELECT amount_collected, outstanding FROM cash_balances WHERE booking_id=%s", (b,)).fetchone() == (0, 4800)); root.commit()
refused("P12 no cash is recorded before the trip starts", errors.CheckViolation, (TAKE, b, 4800, user, "R0"))
finish(t)
check("P12 the commission waits until the cash is collected", one(root, "SELECT earning_state(%s,0,now())", b) == "CASH_OPEN"); root.commit()
root.execute(TAKE, (b, 4000, user, "R1a")); root.commit()
refused("P12 nobody can record more than is due", errors.CheckViolation, (TAKE, b, 801, user, "R1b"))
wrong = one(root, TAKE + " RETURNING id", b, 700, user, "R1c"); root.commit()
UNDO = "INSERT INTO cash_corrections(collection_id,reason,corrected_by) VALUES (%s,%s,%s)"
refused("P22 a correction needs a reason", errors.CheckViolation, (UNDO, wrong, " ", user))
root.execute(UNDO, (wrong, "Typed 700", user)); root.commit()
check("P22 a corrected record no longer counts", root.execute("SELECT amount_collected, outstanding FROM cash_balances WHERE booking_id=%s", (b,)).fetchone() == (4000, 800)); root.commit()
refused("P22 a record is corrected once", errors.UniqueViolation, (UNDO, wrong, "Again", user))
right = one(root, TAKE + " RETURNING id", b, 800, user, "R1"); root.commit()
with connect() as c: s = settle(c, own[t], *week(0))
with connect() as c: check("P12 cash in the owner's hand: the owner owes the commission of 480", c.execute(LINES, (s,)).fetchone() == (4800, 480, 0, 4800, 0, -480, "CARRIED"))
refused("P22 cash in a statement cannot be corrected", errors.CheckViolation, (UNDO, right, "Too late", user))
src, _, _ = published(300, "SEAT_ONLY", 11, 4800); dst, _, _ = published(301, "SEAT_ONLY", 11, 4000)
root.execute("INSERT INTO business_rules(rule_key,owner_id,value,effective) VALUES ('CASH_PAYMENT',%s,'{\"enabled\":true}',tstzrange(now(),NULL))", (own[src],)); root.commit()
with connect() as c:
    b = confirm(c, src, user, hold(c, src, user, [1]), "CASH")
    c.execute("INSERT INTO cash_dues VALUES (%s,4800)", (b,)); transfer(c, [b], src, dst)
finish(dst)
root.execute(TAKE, (b, 4800, user, "R2")); root.commit()
with connect() as c: s, z = settle(c, own[dst], *week(0)), settle(c, own[src], *week(0))
with connect() as c: check("M4 a moved cash customer: Jana collects 4,800, earns 4,000 and owes 800",
                           (c.execute(LINES, (s,)).fetchone(), c.execute(LINES, (z,)).fetchone()) == ((0, 0, 4000, 4800, 0, -800, "CARRIED"), (4800, 480, -4320, 0, 0, 0, "CARRIED")))
refused("P14 a payout rule needs every setting", errors.CheckViolation,
        ("INSERT INTO business_rules(rule_key,owner_id,value,effective) VALUES ('PAYOUT',%s,'{\"frequency\":\"DAILY\"}',tstzrange(now(),NULL))", own[t]))
with connect() as c:
    x, y, z = uuid.uuid4(), uuid.uuid4(), uuid.uuid4()
    for tx, account_name, amount in ((x, "PROVIDER_CLEARING", 4800), (x, "CUSTOMER_PREPAYMENT", -4800),
                                     (y, "BANK", 4656), (y, "GATEWAY_FEES", 144), (y, "PROVIDER_CLEARING", -4800),
                                     (z, "CUSTOMER_PREPAYMENT", 4800), (z, "OWNER_PAYABLE", -4320), (z, "PLATFORM_COMMISSION", -480)):
        c.execute(LEDGER, (tx, account_name, amount))
check("P15 the bookkeeping of the example balances", True)

print("The difference after a move")
def policy(value):
    with connect() as c:
        c.execute("UPDATE business_rules SET effective=tstzrange(lower(effective),now()) WHERE rule_key='TRANSFER_DIFFERENCE' AND upper_inf(effective)")
        c.execute("INSERT INTO business_rules(rule_key,value,effective) VALUES ('TRANSFER_DIFFERENCE',%s,tstzrange(now(),NULL))", (Json(value),))


def moved_trip(price=4000, done=True):
    a, _, _ = published(300, "SEAT_ONLY", 11, 4800); z, _, _ = published(301, "SEAT_ONLY", 11, price)
    b, _ = paid_booking(a, [1])
    with connect() as c: transfer(c, [b], a, z)
    if done: finish(z)
    return b, a, z


HELD = "SELECT sum(customer_amount),sum(commission_amount),sum(provider_net),sum(held_amount),sum(platform_amount) FROM commissions WHERE booking_id=%s"
b, a, z = moved_trip()
with connect() as c: check("D1 the example: customer 4,800, commission 480, Jana 4,000, difference 320", c.execute(HELD, (b,)).fetchone() == (4800, 480, 4000, 320, 0))
with connect() as c: check("D1 by default the platform receives the 320", allocate(c, b) == (320, 0))
with connect() as c: check("D1 the platform has 800 in total", one(c, "SELECT sum(commission_amount)+sum(platform_amount) FROM commissions WHERE booking_id=%s", b) == 800)
b, a, z = moved_trip(5000)
with connect() as c: check("D8 Jana's price is 5,000: Jana 4,320, platform 480, customer still 4,800", c.execute(HELD, (b,)).fetchone() == (4800, 480, 4320, 0, 0))
n4, _, _ = published(300, "SEAT_ONLY", 11, 4800); j4, _, _ = published(301, "SEAT_ONLY", 11, 4000)
b, _ = paid_booking(n4, [1, 2]); paid_booking(j4, list(range(1, 10)))
with connect() as c: transfer(c, [b], n4, j4)
finish(j4)
with connect() as c: gave = allocate(c, b); s, z = settle(c, own[j4], *week(0)), settle(c, own[n4], *week(0))
with connect() as c: check("D1 whole trip, 9 own and 2 moved customers: Jana is paid 40,400, Nila 0, platform 4,560 and 640",
                           (c.execute(LINES, (s,)).fetchone(), c.execute(LINES, (z,)).fetchone(), gave) ==
                           ((36000, 3600, 8000, 0, 0, 40400, "APPROVED"), (9600, 960, -8640, 0, 0, 0, "CARRIED"), (640, 0)))
with connect() as c: c.execute("UPDATE business_rules SET effective=tstzrange(lower(effective),now()) WHERE rule_key='TRANSFER_DIFFERENCE'")
b, a, z = moved_trip()
with connect() as c: check("D2 without a policy the difference stays held", allocate(c, b) == "NO_POLICY")
with connect() as c: s = settle(c, own[z], *week(0))
with connect() as c: check("D2 Jana's 4,000 is paid out all the same", c.execute(LINES, (s,)).fetchone() == (0, 0, 4000, 0, 0, 4000, "APPROVED"))
policy({"method": "SHARE", "platformPercent": 100, "firstCompanyPercent": 0})
with connect() as c: check("D3 platform keeps it: the first policy set afterwards gives 320 to the platform", allocate(c, b) == (320, 0))
check("D3 the trail shows every step", root.execute("SELECT entry,owner_id,commission_amount,provider_net,held_amount,platform_amount FROM commissions WHERE booking_id=%s ORDER BY line_no", (b,)).fetchall() ==
      [("BOOKING", own[a], 480, 4320, 0, 0), ("TRANSFER_OUT", own[a], 0, -4320, 0, 0), ("TRANSFER_IN", own[z], 0, 4000, 0, 0),
       ("DIFFERENCE", None, 0, 0, 320, 0), ("DIFFERENCE", None, 0, 0, -320, 0), ("DIFFERENCE_SHARE", None, 0, 0, 0, 320)]); root.commit()
with connect() as c: check("D3 it is given out only once", allocate(c, b) == "NOTHING_HELD")
early, a, z = moved_trip(done=False)
policy({"method": "SHARE", "platformPercent": 50, "firstCompanyPercent": 50})
finish(z)
with connect() as c: check("D4 a customer moved under the old policy keeps it", allocate(c, early) == (320, 0))
b, a, z = moved_trip(done=False)
try:
    with connect() as c: allocate(c, b)
except errors.CheckViolation as e: check("D5 nothing is given out before the trip is finished", True, str(e).splitlines()[0])
else: check("D5 nothing is given out before the trip is finished", False)
finish(z)
with connect() as c: check("D4 shared equally: 160 each", allocate(c, b) == (160, 160))
with connect() as c: s = settle(c, own[a], *week(0))
with connect() as c: check("D4 the first company sees 160 on its statement", c.execute(LINES, (s,)).fetchone() == (4800, 480, -4160, 0, 0, 160, "APPROVED"))
with connect() as c: split(c, b, 0)
with connect() as c: check("D6 a full refund after that takes everything back", c.execute(HELD, (b,)).fetchone() == (0, 0, 0, 0, 0))
b, a, z = moved_trip(done=False)
with connect() as c: split(c, b, 2400); c.execute("UPDATE bookings SET status='CANCELLED' WHERE id=%s", (b,))
with connect() as c: check("D6 half refunded: commission 240, Jana 2,000, held 160", c.execute(HELD, (b,)).fetchone() == (2400, 240, 2000, 160, 0))
policy({"method": "EACH_TIME"})
b, a, z = moved_trip()
with connect() as c: check("D7 'admin decides each time' waits for the decision", allocate(c, b) == "WAITS_FOR_ADMIN")
with connect() as c: c.execute("INSERT INTO difference_decisions(booking_transfer_id,platform_percent,decided_by,reason) SELECT id,25,%s,'Agreed by phone' FROM booking_transfers WHERE booking_id=%s", (admin, b))
with connect() as c: check("D7 and then follows it", allocate(c, b) == (80, 240))
b, a, z = moved_trip(4400)
with connect() as c: check("D8 a price of 4,400 is above what is left: Jana 4,320, no difference", c.execute(HELD, (b,)).fetchone() == (4800, 480, 4320, 0, 0))
own_a, _, _ = published(300, "SEAT_ONLY", 11, 4800); sister = draft(vehicle(own[own_a]), 301, "SEAT_ONLY", 11)
root.execute("UPDATE trips SET seat_price=4000 WHERE id=%s", (sister,)); root.execute(ASSIGN, (driver(own[own_a]), user, sister))
root.execute("UPDATE trips SET status='PUBLISHED' WHERE id=%s", (sister,)); root.commit()
b, _ = paid_booking(own_a, [1])
with connect() as c: transfer(c, [b], own_a, sister)
with connect() as c: check("D8 a move between two vans of one company leaves no difference", c.execute(HELD, (b,)).fetchone() == (4800, 480, 4320, 0, 0))
refused("D9 an extra line that does not match the booking is refused", errors.CheckViolation,
        ("INSERT INTO commissions(booking_id,entry,rule_id,booking_transfer_id,held_amount) SELECT booking_id,'DIFFERENCE',rule_id,booking_transfer_id,100 FROM commissions WHERE booking_id=%s AND entry='TRANSFER_IN'", b))
refused("D9 percentages must add up to 100", errors.CheckViolation,
        ("INSERT INTO business_rules(rule_key,owner_id,value,effective) VALUES ('TRANSFER_DIFFERENCE',%s,'{\"method\":\"SHARE\",\"platformPercent\":60,\"firstCompanyPercent\":60}',tstzrange(now(),NULL))", own[z]))

print("Complaints")
COMPLAINT = """INSERT INTO commissions(booking_id,owner_id,entry,rule_id,customer_amount,provider_net,platform_amount)
               SELECT id,%s,'COMPLAINT',commission_rule_id,%s,%s,%s FROM bookings WHERE id=%s"""
BACK = "INSERT INTO refunds(payment_id,amount,reason) SELECT id,%s,'COMPLAINT' FROM payments WHERE booking_id=%s"
policy({"method": "SHARE", "platformPercent": 100, "firstCompanyPercent": 0})
b, a, z = moved_trip()
with connect() as c: allocate(c, b)
refused("P16 a complaint without its refund is refused", errors.CheckViolation, (COMPLAINT, own[z], -1000, -1000, 0, b))
refused("P16 the first company does not pay for a trip that it did not make", errors.CheckViolation, (BACK, 1000, b), (COMPLAINT, own[a], -1000, -1000, 0, b))
with connect() as c: c.execute(BACK, (1000, b)); c.execute(COMPLAINT, (own[z], -1000, -1000, 0, b))
with connect() as c: check("P16 the company pays: Jana 3,000, commission 480 and difference 320 stay", c.execute(HELD, (b,)).fetchone() == (3800, 480, 3000, 0, 320))
with connect() as c: c.execute(BACK, (3800, b)); c.execute(COMPLAINT, (None, -3800, 0, -3800, b))
with connect() as c: check("P17 the platform pays: Jana keeps 3,000", c.execute(HELD, (b,)).fetchone() == (0, 480, 3000, 0, -3480))
refused("P18 not more goes back than was paid", errors.CheckViolation, (BACK, 1, b), (COMPLAINT, None, -1, 0, -1, b))

print("Tickets and tracking")
door, _, _ = published(300, "SEAT_ONLY", 11, 4800); b, _ = paid_booking(door, [1]); away, _ = paid_booking(door, [2])
ticket = one(root, "INSERT INTO tickets(reference,booking_id,token_hash) VALUES ('K1',%s,'h') RETURNING id", b); root.commit()
BOARD = "UPDATE tickets SET status='BOARDED',boarded_at=now() WHERE id=%s"
MISSED = "UPDATE bookings SET status='NO_SHOW' WHERE id=%s"
refused("K1 nobody boards before the trip starts", errors.CheckViolation, (BOARD, ticket))
refused("K4 nobody is missing before the trip starts", errors.CheckViolation, (MISSED, away))
root.execute("UPDATE trips SET status='IN_PROGRESS',actual_started_at=now() WHERE id=%s", (door,)); root.commit()
r = race(20, lambda c, i: c.execute("UPDATE tickets SET status='BOARDED',boarded_at=now() WHERE id=%s AND status='ISSUED'", (ticket,)).rowcount)
check("14 20 simultaneous scans of one ticket: one boards", r.count(1) == 1)
refused("K4 who is on board did come", errors.CheckViolation, (MISSED, b))
root.execute(MISSED, (away,)); root.execute("UPDATE bookings SET status='CONFIRMED' WHERE id=%s", (away,)); root.execute(MISSED, (away,)); root.commit()
root.execute("UPDATE bookings SET status='COMPLETED' WHERE id=%s", (b,))
root.execute("UPDATE trips SET status='COMPLETED',actual_completed_at=now() WHERE id=%s", (door,)); root.commit()
refused("K4 after the trip this stays as it is", errors.CheckViolation, ("UPDATE bookings SET status='CONFIRMED' WHERE id=%s", away))
refused("K4 after the trip a paid seat cannot become missing", errors.CheckViolation, (MISSED, b))
refused("K3 a boarding cannot be taken back after the trip", errors.CheckViolation, ("UPDATE tickets SET status='ISSUED',boarded_at=NULL WHERE id=%s", ticket))
t = engine_trip; b = engine_booking
a = one(root, "SELECT id FROM trip_assignments WHERE trip_id=%s", t); root.commit()
POINT = ("INSERT INTO driver_locations(trip_id,assignment_id,recorded_at,geo) VALUES (%s,%s,clock_timestamp(),ST_MakePoint(80,9)::geography)", t, a)
refused("15 no tracking before the trip starts", errors.CheckViolation, POINT)
root.execute("UPDATE trip_assignments SET status='ON_TRIP' WHERE id=%s", (a,)); root.execute("UPDATE trips SET status='IN_PROGRESS',actual_started_at=now() WHERE id=%s", (t,))
check("   tracking works during the trip", root.execute(POINT[0], POINT[1:]).rowcount == 1)
root.commit()
refused("15 no point from before the start", errors.CheckViolation, (POINT[0].replace("clock_timestamp()", "now() - interval '1 day'"), t, a))
SHARE = ("INSERT INTO trip_shares(booking_id,token_hash) VALUES (%s,gen_random_uuid()::text)", b)
root.execute(SHARE[0], SHARE[1:]); root.commit()
refused("   one open link for each booking", errors.UniqueViolation, SHARE)
root.execute("UPDATE trip_assignments SET status='COMPLETED' WHERE id=%s", (a,)); root.commit()
refused("15 no tracking after completion", errors.CheckViolation, POINT)

# --- own changes of passengers ----------------------------------------------------
print("Moving own seats and holding a ticket")
HOLD = ("INSERT INTO ticket_holds(booking_id,passenger_id,token,value,refund_percent,rule_id,valid_until,created_by) "
        "SELECT b.id,b.passenger_id,%s,b.fare_amount,100,(SELECT id FROM business_rules WHERE rule_key='PASSENGER_CHANGES'),now()+interval '6 months',b.passenger_id FROM bookings b WHERE b.id=%s")
CHANGE = ("INSERT INTO booking_changes(kind,from_booking_id,hold_id,to_booking_id,credit,price,requested_by,requested_as) "
          "SELECT %s,b.id,%s,n.id,b.fare_amount,n.fare_amount,b.passenger_id,'CUSTOMER' FROM bookings b, bookings n WHERE b.id=%s AND n.id=%s")
check("G3 both end 3 hours before, a token lasts 6 months", one(root, "SELECT value FROM business_rules WHERE rule_key='PASSENGER_CHANGES'")
      == {"moveAllowed": True, "moveUntilHours": 3, "holdAllowed": True, "holdUntilHours": 3, "tokenMonths": 6}); root.commit()
here, _, _ = published(400, "SEAT_ONLY", 11, 4800); there, _, _ = published(450, "SEAT_ONLY", 11, 4800)
old, _ = paid_booking(here, [1]); new, _ = paid_booking(there, [1])
refused("G4 a booking that is paid already takes no other place", errors.CheckViolation, (CHANGE, "MOVE", None, old, new))
root.execute(HOLD, ("RH-TEST-2345", old)); root.commit()
refused("G2 a ticket is held once", errors.UniqueViolation, (HOLD, "RH-TEST-2346", old))
refused("G2 a token does not change", errors.RestrictViolation, ("UPDATE ticket_holds SET value=1 WHERE booking_id=%s", old))
refused("G2 a held ticket stays on record", errors.RestrictViolation, ("DELETE FROM ticket_holds WHERE booking_id=%s", old))
check("P24 nobody earns from a held ticket", one(root, "SELECT earning_state(%s,0,now()+interval '9 years')", old) == "TRIP_NOT_FINISHED"); root.commit()
refused("G6 the highest refund of a booking is fixed", errors.RestrictViolation, ("UPDATE bookings SET refund_cap=100 WHERE id=%s", new))

# --- passenger details -----------------------------------------------------------
print("Passenger details")
RELEASED = "INSERT INTO passenger_releases(trip_id,method,released_by,scheduled_for) VALUES (%s,%s,%s,now() + %s * interval '1 hour')"
t, v, d = published()
refused("Q1 a release by hand names the admin", errors.CheckViolation, (RELEASED, t, "MANUAL", None, 1))
refused("Q1 an automatic release names nobody", errors.CheckViolation, (RELEASED, t, "AUTOMATIC", user, 0))
refused("Q2 no automatic release before its time", errors.CheckViolation, (RELEASED, t, "AUTOMATIC", None, 1))
refused("Q3 a trip that is not on sale is not released", errors.CheckViolation, (RELEASED, draft(vehicle()), "MANUAL", user, 1))


def release(c, i):
    try:
        return c.execute(RELEASED, (t, "MANUAL", user, 1)).rowcount
    except errors.UniqueViolation:
        c.rollback()
        return 0


check("Q4 20 simultaneous releases of one trip: one counts", sum(race(20, release)) == 1)
refused("Q5 a release stays on record", errors.RestrictViolation, ("DELETE FROM passenger_releases WHERE trip_id=%s", t))
refused("Q5 a setting stays on record", errors.RestrictViolation, ("UPDATE passenger_release_settings SET hours_before=2",))
check("Q6 it starts at 4 hours before the departure", root.execute("SELECT automatic,hours_before FROM passenger_release_settings").fetchall() == [(True, 4)]); root.commit()

print(f"\n{failures} failed")
sys.exit(bool(failures))
