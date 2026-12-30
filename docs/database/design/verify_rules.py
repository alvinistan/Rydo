#!/usr/bin/env python3
"""Checks the critical rules of schema.sql on a real PostgreSQL server.

Usage: pip install 'psycopg[binary]'
       createdb rydo_design_check
       python3 verify_rules.py "dbname=rydo_design_check user=postgres"

The database must be empty; the script loads schema.sql into it. The hold and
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


def confirm(c, trip, user, h):
    """Turns a live hold into a confirmed booking."""
    c.execute("SELECT 1 FROM trips WHERE id=%s FOR UPDATE", (trip,))
    row = c.execute("SELECT hold_type FROM seat_holds WHERE id=%s AND status='ACTIVE' AND expires_at > now()", (h,)).fetchone()
    if not row:
        return "HOLD_EXPIRED"
    b = one(c, """INSERT INTO bookings(reference,trip_id,original_trip_id,passenger_id,booking_type,payment_method,fare_amount,fare_breakdown,
                    commission_rule_id,cancellation_rule_id,status,confirmed_at)
                  SELECT %s,t.id,t.id,%s,h.hold_type,'ONLINE',
                    CASE h.hold_type WHEN 'SEAT' THEN t.seat_price * (SELECT count(*) FROM trip_seats WHERE hold_id=h.id) ELSE t.whole_vehicle_price END,
                    '{}', (business_rule('COMMISSION',t.owner_id,t.product_type,now())).id,
                    (business_rule('CANCELLATION',t.owner_id,t.product_type,now())).id, 'CONFIRMED', now()
                  FROM trips t JOIN seat_holds h ON h.trip_id=t.id WHERE h.id=%s RETURNING id""", f"B{next(ids)}", user, h)
    c.execute("""INSERT INTO booking_seats(booking_id,trip_id,seat_no,seat_fare)
                 SELECT %s,s.trip_id,s.seat_no,t.seat_price FROM trip_seats s JOIN trips t ON t.id=s.trip_id WHERE s.hold_id=%s""", (b, h))
    c.execute("UPDATE trip_seats SET state='BOOKED', hold_id=NULL, booking_id=%s WHERE hold_id=%s", (b, h))
    c.execute("UPDATE seat_holds SET status='CONVERTED', booking_id=%s WHERE id=%s", (b, h))
    return b


def transfer(c, bookings, source, target, requested_as="ADMIN"):
    """Moves seat bookings to another trip. The price, payment and reference of each booking stay the same."""
    c.execute("SELECT 1 FROM trips WHERE id IN (%s,%s) ORDER BY id FOR UPDATE", (source, target))
    declared, locked = c.execute("SELECT declared_mode, locked_mode FROM trips WHERE id=%s", (target,)).fetchone()
    if "PRIVATE_ONLY" in (declared, locked):
        return "MODE_CLOSED"
    t = one(c, """INSERT INTO trip_transfers(from_trip_id,to_trip_id,requested_by,requested_as,reason,deadline_rule_id,split_rule_id)
                  SELECT a.id,%s,%s,%s,'Few bookings',(business_rule('TRANSFER_DEADLINE',a.owner_id,a.product_type,now())).id,
                    (business_rule('TRANSFER_SPLIT',a.owner_id,a.product_type,now())).id FROM trips a WHERE a.id=%s RETURNING id""",
            target, user, requested_as, source)
    for b in bookings:
        seats = one(c, "SELECT count(*) FROM booking_seats WHERE booking_id=%s AND trip_id=%s AND released_at IS NULL", b, source)
        c.execute("""INSERT INTO booking_transfers(transfer_id,booking_id,from_trip_id,to_trip_id,seat_count,customer_amount,receiver_list_amount,
                       provider_amount,platform_difference)
                     SELECT %(t)s,k.id,%(a)s,%(b)s,%(n)s,k.fare_amount,o.seat_price*%(n)s,k.fare_amount-x.diff,x.diff
                     FROM bookings k, trips o, trip_transfers tt JOIN business_rules r ON r.id=tt.split_rule_id,
                       LATERAL (SELECT round(GREATEST(k.fare_amount-o.seat_price*%(n)s,0)*(r.value->>'differenceToPlatformPercent')::numeric/100,2) diff) x
                     WHERE k.id=%(k)s AND o.id=%(b)s AND tt.id=%(t)s""", {"t": t, "a": source, "b": target, "n": seats, "k": b})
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


def split(c, b):
    """Writes who earns what: the first time for a new booking, and again after a transfer."""
    old = c.execute("""SELECT id FROM commissions k WHERE booking_id=%s AND reverses_id IS NULL
                       AND NOT EXISTS (SELECT 1 FROM commissions r WHERE r.reverses_id=k.id)""", (b,)).fetchone()
    if old:
        c.execute("""INSERT INTO commissions(booking_id,owner_id,booking_transfer_id,reverses_id,rule_id,customer_amount,platform_difference,
                       rate_percent,commission_amount,provider_net)
                     SELECT booking_id,owner_id,booking_transfer_id,id,rule_id,-customer_amount,-platform_difference,rate_percent,
                       -commission_amount,-provider_net FROM commissions WHERE id=%s""", old)
    c.execute("""INSERT INTO commissions(booking_id,owner_id,booking_transfer_id,rule_id,customer_amount,platform_difference,rate_percent,commission_amount,provider_net)
                 SELECT k.id,t.owner_id,m.id,k.commission_rule_id,k.fare_amount,x.diff,x.rate,round((k.fare_amount-x.diff)*x.rate/100,2),
                   k.fare_amount-x.diff-round((k.fare_amount-x.diff)*x.rate/100,2)
                 FROM bookings k JOIN trips t ON t.id=k.trip_id JOIN business_rules r ON r.id=k.commission_rule_id
                 LEFT JOIN LATERAL (SELECT * FROM booking_transfers WHERE booking_id=k.id ORDER BY created_at DESC LIMIT 1) m ON true
                 LEFT JOIN trip_transfers tt ON tt.id=m.transfer_id LEFT JOIN business_rules s ON s.id=tt.split_rule_id,
                 LATERAL (SELECT COALESCE(m.platform_difference,0) diff,
                   CASE WHEN m.id IS NULL OR (s.value->>'commissionApplies')::boolean THEN (r.value->>'percent')::numeric ELSE 0 END rate) x
                 WHERE k.id=%s""", (b,))
    return c.execute("SELECT owner_id,customer_amount,provider_net,commission_amount,platform_difference FROM commissions WHERE booking_id=%s AND reverses_id IS NULL ORDER BY created_at DESC, id LIMIT 1", (b,)).fetchone()


def hire_van(c, hire):
    """Puts a hire trip in place while the customer pays, moving unsold seat trips of the same van and driver aside."""
    clash = c.execute("""SELECT t.id FROM trips t, trips h WHERE h.id=%s AND t.id<>h.id AND t.vehicle_id=h.vehicle_id
                         AND t.occupied && h.occupied AND t.status='PUBLISHED' ORDER BY t.id FOR UPDATE OF t""", (hire,)).fetchall()
    for (t,) in clash:
        c.execute("UPDATE trips SET status='PAUSED', paused_for_trip_id=%s WHERE id=%s", (hire, t))
        c.execute("UPDATE trip_assignments SET status='PAUSED' WHERE trip_id=%s AND status IN ('ASSIGNED','ACKNOWLEDGED')", (t,))
    c.execute("INSERT INTO trip_assignments(trip_id,owner_id,driver_id,occupied,assigned_by) SELECT h.id,h.owner_id,%s,h.occupied,%s FROM trips h WHERE h.id=%s",
              (hire_driver[hire], user, hire))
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


# --- fixtures -----------------------------------------------------------------
root = connect()
root.execute(pathlib.Path(__file__).with_name("schema.sql").read_text())
user = one(root, "INSERT INTO users(phone) VALUES ('+94770000000') RETURNING id")
owner, owner2 = [one(root, "INSERT INTO owners(owner_type,display_name,legal_name,contact_phone) VALUES ('INDIVIDUAL',%s,%s,'x') RETURNING id", n, n) for n in ("A", "B")]
brand = one(root, "INSERT INTO vehicle_brands(name) VALUES ('Toyota') RETURNING id")
model = one(root, "INSERT INTO vehicle_models(brand_id,name) VALUES (%s,'Hiace') RETURNING id", brand)
variant = one(root, "INSERT INTO vehicle_variants(model_id,model_code,name) VALUES (%s,'KDH201','KDH201') RETURNING id", model)
category = one(root, "INSERT INTO vehicle_categories(code,name,min_passenger_seats,max_passenger_seats) VALUES ('LARGE_VAN','Large Van',11,14) RETURNING id")
jaffna, colombo = [one(root, "INSERT INTO locations(location_type,name_en,geo) VALUES ('TOWN',%s,ST_MakePoint(%s,%s)::geography) RETURNING id", *p)
                   for p in (("Jaffna", 80.0255, 9.6615), ("Colombo", 79.8612, 6.9271))]
root.commit()


def vehicle(o=owner, verified=True):
    v = one(root, """INSERT INTO vehicles(owner_id,variant_id,category_id,registration_number,air_conditioned,declared_passenger_seats,
                     document_passenger_seats,verified_passenger_seats,verification_status) VALUES (%s,%s,%s,%s,true,14,14,%s,%s) RETURNING id""",
            o, variant, category, f"V{next(ids)}", 14 if verified else None, "VERIFIED" if verified else "PENDING")
    root.commit()
    return v


def driver(o=owner, status="VERIFIED", account="ACTIVE", licence="2035-01-01"):
    d = one(root, """INSERT INTO drivers(owner_id,full_name,phone,licence_number,licence_class,licence_expires_on,verification_status,account_status)
                     VALUES (%s,'D','x',%s,'B',%s,%s,%s) RETURNING id""", o, f"L{next(ids)}", licence, status, account)
    root.commit()
    return d


TRIP = f"""INSERT INTO trips(reference,owner_id,vehicle_id,origin_id,destination_id,product_type,departs_at,arrives_at,occupied,
          declared_mode,passenger_seats,seat_price,whole_vehicle_price,created_by)
          SELECT %s,%s,%s,%s,%s,'RETURN_TRIP',d,d+interval '8 hours',tstzrange(d,d+interval '8 hours 30 minutes'),%s,%s,4500,65000,%s
          FROM (SELECT (timestamp '{BASE}' AT TIME ZONE 'Asia/Colombo') + make_interval(hours=>%s) d) x RETURNING id"""
ASSIGN = "INSERT INTO trip_assignments(trip_id,owner_id,driver_id,occupied,assigned_by) SELECT id,owner_id,%s,occupied,%s FROM trips WHERE id=%s"


def draft(v, hour=0, mode="FLEXIBLE", seats=14, o=owner):
    t = one(root, TRIP, f"T{next(ids)}", o, v, colombo, jaffna, mode, seats, user, hour)
    root.execute("INSERT INTO trip_seats(trip_id,seat_no,passenger_seats,label) SELECT %s,n,%s,n::text FROM generate_series(1,%s) n", (t, seats, seats))
    root.commit()
    return t


def published(hour=0, mode="FLEXIBLE", o=owner, seats=14, price=4500):
    v, d = vehicle(o), driver(o)
    t = draft(v, hour, mode, seats, o)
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
v15 = vehicle(); t15 = draft(v15, seats=15); root.execute(ASSIGN, (driver(), user, t15)); root.commit()
refused("1  a trip above verified capacity cannot be published", errors.CheckViolation, ("UPDATE trips SET status='PUBLISHED' WHERE id=%s", t15))
vu = vehicle(verified=False); tu = draft(vu); root.execute(ASSIGN, (driver(), user, tu)); root.commit()
refused("16 an unverified vehicle cannot be published", errors.CheckViolation, ("UPDATE trips SET status='PUBLISHED' WHERE id=%s", tu))
refused("16 VERIFIED needs a verified capacity", errors.CheckViolation, ("UPDATE vehicles SET verification_status='VERIFIED' WHERE id=%s", vu))
refused("   a trip without a driver cannot be published", errors.CheckViolation, ("UPDATE trips SET status='PUBLISHED' WHERE id=%s", draft(vehicle())))

print("Assignments")
free = draft(vehicle(), 2)
refused("2  a driver cannot take an overlapping trip", errors.ExclusionViolation, (ASSIGN, d, user, free))
refused("4  an unverified driver is refused", errors.CheckViolation, (ASSIGN, driver(status="PENDING"), user, free))
refused("5  a suspended driver is refused", errors.CheckViolation, (ASSIGN, driver(account="SUSPENDED"), user, free))
refused("   a licence that expires before the trip is refused", errors.CheckViolation, (ASSIGN, driver(licence=BASE - datetime.timedelta(days=20)), user, free))
refused("11 another owner's driver is refused", errors.ForeignKeyViolation, (ASSIGN, driver(o=owner2), user, free))
same = draft(v, 4); root.execute(ASSIGN, (driver(), user, same)); root.commit()
refused("3  a vehicle cannot be on overlapping trips", errors.ExclusionViolation, ("UPDATE trips SET status='PUBLISHED' WHERE id=%s", same))
later, _, _ = published(48); ld = one(root, "SELECT driver_id FROM trip_assignments WHERE trip_id=%s", later)
early = draft(vehicle(), 0); root.execute(ASSIGN, (ld, user, early)); root.commit()
refused("2  rescheduling into the driver's other trip is refused", errors.ExclusionViolation,
        ("""UPDATE trips SET departs_at=departs_at+interval '44 hours', arrives_at=arrives_at+interval '44 hours',
            occupied=tstzrange(lower(occupied)+interval '44 hours', upper(occupied)+interval '44 hours') WHERE id=%s""", early))
shared, drafts = driver(), [draft(vehicle(), 1) for _ in range(20)]
r = race(20, lambda c, i: c.execute(ASSIGN, (shared, user, drafts[i])).rowcount)
check("2  20 simultaneous assignments of one driver: one wins", r.count(1) == 1, f"{r.count(1)} won")
sv, vt = vehicle(), []
for i in range(20):
    x = draft(sv, 1); root.execute(ASSIGN, (driver(), user, x)); vt.append(x)
root.commit()
r = race(20, lambda c, i: c.execute("UPDATE trips SET status='PUBLISHED' WHERE id=%s", (vt[i],)).rowcount)
check("3  20 simultaneous publishes of one vehicle: one wins", r.count(1) == 1, f"{r.count(1)} won")
both = 0
for _ in range(10):
    ad, at = driver(), draft(vehicle(), 1)
    leave = "INSERT INTO driver_unavailability(driver_id,period,created_by) SELECT %s,occupied,%s FROM trips WHERE id=%s"
    r = race(2, lambda c, i: c.execute(ASSIGN if i else leave, (ad, user, at)).rowcount)
    both += r.count(1) != 1
check("   assignment against leave request, 10 races: never both", both == 0)
refused("12 assignment history cannot be edited", errors.RestrictViolation,
        ("INSERT INTO driver_assignment_history(trip_id,action,new_driver_id,performed_by) VALUES (%s,'ASSIGN',%s,%s)", t, d, user),
        ("DELETE FROM driver_assignment_history",))

print("Booking engine")
t, _, _ = published(100)
r = race(50, lambda c, i: hold(c, t, user, [5]))
check("6  50 simultaneous holds of one seat: one wins", sum(isinstance(x, uuid.UUID) for x in r) == 1, f"{r.count('TAKEN')} refused")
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
nila, _, _ = published(100, "SEAT_ONLY", owner, 11, 4800)
jana, _, _ = published(101, "SEAT_ONLY", owner2, 11, 4400)
with connect() as c: k = confirm(c, nila, user, hold(c, nila, user, [1, 2]))
root.execute("INSERT INTO payments(booking_id,provider,provider_reference,amount,status) VALUES (%s,'sandbox','p2',9600,'SUCCESS')", (k,)); root.commit()
KEEP = "SELECT reference, fare_amount, original_trip_id, passenger_id, (SELECT array_agg((id,amount,status)::text) FROM payments WHERE booking_id=k.id) FROM bookings k WHERE id=%s"
before = root.execute(KEEP, (k,)).fetchone(); root.commit()
with connect() as c: check("   commission is 10% by default", split(c, k) == (owner, 9600, 8640, 960, 0))
with connect() as c: transfer(c, [k], nila, jana)
with connect() as c: got = split(c, k)
check("T1 two seats at 4,800 moved to a 4,400 trip: customer 9,600, Jana 8,800, platform 800", got == (owner2, 9600, 8800, 0, 800))
check("T2 reference, price, payment and original trip are unchanged", root.execute(KEEP, (k,)).fetchone() == before)
taken = dict(root.execute("SELECT trip_id, count(*) FROM trip_seats WHERE state='BOOKED' AND trip_id IN (%s,%s) GROUP BY 1", (nila, jana)).fetchall()); root.commit()
check("T3 the old seats are free and the new ones taken", taken == {jana: 2})
total = root.execute("SELECT owner_id, sum(provider_net) FROM commissions WHERE booking_id=%s GROUP BY 1", (k,)).fetchall(); root.commit()
check("   the first company ends with nothing, the second with 8,800", dict(total) == {owner: 0, owner2: 8800})
dear, _, _ = published(102, "SEAT_ONLY", owner2, 11, 5000)
nila2, _, _ = published(100, "SEAT_ONLY", owner, 11, 4800)
with connect() as c: k2 = confirm(c, nila2, user, hold(c, nila2, user, [1]))
with connect() as c: transfer(c, [k2], nila2, dear, "OWNER"); got = split(c, k2)
check("T4 moved to a 5,000 trip: customer 4,800, Jana 4,800, platform 0", got == (owner2, 4800, 4800, 0, 0))
refused("T5 the price of a booking cannot change", errors.RestrictViolation, ("UPDATE bookings SET fare_amount=5000 WHERE id=%s", k2))
refused("T5 a booking cannot move without a recorded transfer", errors.RestrictViolation, ("UPDATE bookings SET trip_id=%s WHERE id=%s", nila2, k2))


def refused_transfer(name, bookings, source, target):
    try:
        with connect() as c: transfer(c, bookings, source, target)
    except errors.CheckViolation as e: check(name, True, str(e).splitlines()[0])
    else: check(name, False, "was accepted")


other_day, _, _ = published(130, "SEAT_ONLY", owner2, 11)
nila3, _, _ = published(100, "SEAT_ONLY", owner, 11, 4800)
with connect() as c: k3 = confirm(c, nila3, user, hold(c, nila3, user, [1]))
refused_transfer("T6 a trip on another day is refused", [k3], nila3, other_day)
root.execute("UPDATE trips SET accepts_transfers=false WHERE id=%s", (dear,)); root.commit()
refused_transfer("   a company can close a trip to transfers", [k3], nila3, dear)
hired, _, _ = published(103, "FLEXIBLE", owner2, 11)
with connect() as c: confirm(c, hired, user, hold(c, hired, user, None))
with connect() as c: check("   nobody is moved into a fully hired van", transfer(c, [k3], nila3, hired) == "MODE_CLOSED")


def depart_in(minutes, *trips):
    for x in trips:
        root.execute("""UPDATE trips SET departs_at=d, arrives_at=d+interval '8 hours', occupied=tstzrange(d, d+interval '8 hours 30 minutes')
                        FROM (SELECT now()+make_interval(mins=>%s) d) y WHERE id=%s""", (minutes, x))
    root.commit()


near, _, _ = published(100, "SEAT_ONLY", owner2, 11)
depart_in(181, nila3, near)
with connect() as c: check("T7 a transfer 3 hours and 1 minute before departure works", isinstance(transfer(c, [k3], nila3, near), uuid.UUID))
nila4, _, _ = published(100, "SEAT_ONLY", owner, 11); near2, _, _ = published(100, "SEAT_ONLY", owner2, 11)
with connect() as c: k4 = confirm(c, nila4, user, hold(c, nila4, user, [1]))
depart_in(179, nila4, near2)
refused_transfer("T7 a transfer 2 hours and 59 minutes before departure is refused", [k4], nila4, near2)

bad = 0
for _ in range(10):
    target, _, _ = published(101, "SEAT_ONLY", owner2, 11)
    with connect() as c: confirm(c, target, user, hold(c, target, user, list(range(3, 12))))
    sources = []
    for _ in range(4):
        x, _, _ = published(100, "SEAT_ONLY", owner, 11)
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
hire_driver = {}


def hire_trip(v, hour):
    t = draft(v, hour, "PRIVATE_ONLY"); hire_driver[t] = driver()
    return t


t, v, d = published(200, "SEAT_ONLY"); h = hire_trip(v, 203); hire_driver[h] = d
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
refused("   a refusal needs a rule that says what is refunded", errors.CheckViolation,
        ("INSERT INTO transfer_responses(booking_transfer_id,response) SELECT id,'REFUSED' FROM booking_transfers LIMIT 1",))

print("Money")
t = engine_trip
with connect() as c: b = confirm(c, t, user, hold(c, t, user, [4]))
pay = one(root, "INSERT INTO payments(booking_id,provider,provider_reference,amount,status) VALUES (%s,'sandbox','p1',4500,'SUCCESS') RETURNING id", b); root.commit()
r = race(20, lambda c, i: c.execute("""INSERT INTO payment_events(payment_id,provider,provider_event_id,event_type,payload)
                                      VALUES (%s,'sandbox','evt-1','success','{}') ON CONFLICT DO NOTHING""", (pay,)).rowcount)
check("8  20 copies of one webhook: one is processed", r.count(1) == 1)
r = race(10, lambda c, i: c.execute("INSERT INTO refunds(payment_id,amount,reason) VALUES (%s,1000,'test')", (pay,)).rowcount)
check("   10 simultaneous refunds of 1000 on 4500: four fit", r.count(1) == 4, f"{r.count(1)} accepted")
root.execute("INSERT INTO cash_dues VALUES (%s,4500)", (b,)); root.commit()
check("10 cash due is not collected", root.execute("SELECT amount_collected, outstanding FROM cash_balances WHERE booking_id=%s", (b,)).fetchone() == (0, 4500)); root.commit()
driver_user = one(root, "INSERT INTO users(phone) VALUES ('+94770000001') RETURNING id"); root.commit()
CHARGE = "INSERT INTO additional_charges(booking_id,charge_type,description,amount,requested_by,status,decided_by,decided_at) VALUES (%s,'WAITING','x',500,%s,'APPROVED',%s,now())"
refused("13 the driver cannot approve an extra charge", errors.CheckViolation, (CHARGE, b, driver_user, driver_user))
with connect() as c: check("13 the passenger can approve it", c.execute(CHARGE, (b, driver_user, user)).rowcount == 1)
LEDGER = "INSERT INTO ledger_entries(transaction_id,account,amount,description) VALUES (%s,%s,%s,'x')"
x = uuid.uuid4()
refused("   an unbalanced ledger transaction is refused", errors.CheckViolation, (LEDGER, x, "BANK", 100), (LEDGER, x, "OWNER_PAYABLE", -90))

print("Tickets and tracking")
ticket = one(root, "INSERT INTO tickets(reference,booking_id,token_hash) VALUES ('K1',%s,'h') RETURNING id", b); root.commit()
r = race(20, lambda c, i: c.execute("UPDATE tickets SET status='BOARDED',boarded_at=now() WHERE id=%s AND status='ISSUED'", (ticket,)).rowcount)
check("14 20 simultaneous scans of one ticket: one boards", r.count(1) == 1)
a = one(root, "SELECT id FROM trip_assignments WHERE trip_id=%s", t); root.commit()
POINT = ("INSERT INTO driver_locations(assignment_id,recorded_at,geo) VALUES (%s,clock_timestamp(),ST_MakePoint(80,9)::geography)", a)
refused("15 no tracking before the trip starts", errors.CheckViolation, POINT)
root.execute("UPDATE trip_assignments SET status='ON_TRIP' WHERE id=%s", (a,)); root.execute("UPDATE trips SET status='IN_PROGRESS' WHERE id=%s", (t,))
check("   tracking works during the trip", root.execute(POINT[0], POINT[1:]).rowcount == 1)
root.execute("UPDATE trip_assignments SET status='COMPLETED' WHERE id=%s", (a,)); root.commit()
refused("15 no tracking after completion", errors.CheckViolation, POINT)

print(f"\n{failures} failed")
sys.exit(bool(failures))
