#!/usr/bin/env python3
"""Checks the critical rules of schema.sql on a real PostgreSQL server.

Usage: pip install 'psycopg[binary]'
       createdb rydo_design_check
       python3 verify_rules.py "dbname=rydo_design_check user=postgres"

The database must be empty; the script loads schema.sql into it. The hold and
confirm transactions below are the ones the bookings service will run.
"""
import itertools, pathlib, sys, threading, uuid
import psycopg
from psycopg import errors

DSN = sys.argv[1]
ids = itertools.count(1)
failures = 0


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
    b = one(c, """INSERT INTO bookings(reference,trip_id,passenger_id,booking_type,payment_method,fare_amount,fare_breakdown,status,confirmed_at)
                  VALUES (%s,%s,%s,%s,'ONLINE',4500,'{}','CONFIRMED',now()) RETURNING id""", f"B{next(ids)}", trip, user, row[0])
    c.execute("UPDATE trip_seats SET state='BOOKED', hold_id=NULL, booking_id=%s WHERE hold_id=%s", (b, h))
    c.execute("UPDATE seat_holds SET status='CONVERTED', booking_id=%s WHERE id=%s", (b, h))
    return b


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


TRIP = """INSERT INTO trips(reference,owner_id,vehicle_id,origin_id,destination_id,product_type,departs_at,arrives_at,occupied,
          declared_mode,passenger_seats,seat_price,whole_vehicle_price,created_by)
          SELECT %s,%s,%s,%s,%s,'RETURN_TRIP',d,d+interval '8 hours',tstzrange(d,d+interval '8 hours 30 minutes'),%s,%s,4500,65000,%s
          FROM (SELECT timestamptz '2027-03-01 00:00+05:30' + make_interval(hours=>%s) d) x RETURNING id"""
ASSIGN = "INSERT INTO trip_assignments(trip_id,owner_id,driver_id,occupied,assigned_by) SELECT id,owner_id,%s,occupied,%s FROM trips WHERE id=%s"


def draft(v, hour=0, mode="FLEXIBLE", seats=14):
    t = one(root, TRIP, f"T{next(ids)}", owner, v, colombo, jaffna, mode, seats, user, hour)
    root.execute("INSERT INTO trip_seats(trip_id,seat_no,passenger_seats,label) SELECT %s,n,%s,n::text FROM generate_series(1,%s) n", (t, seats, seats))
    root.commit()
    return t


def published(hour=0, mode="FLEXIBLE"):
    v, d = vehicle(), driver()
    t = draft(v, hour, mode)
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
refused("   a licence that expires before the trip is refused", errors.CheckViolation, (ASSIGN, driver(licence="2027-02-01"), user, free))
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

print("Money")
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
