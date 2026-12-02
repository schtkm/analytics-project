from pathlib import Path
import sqlite3

db = sqlite3.connect(":memory:")
db.executescript("""
ATTACH ':memory:' AS mart;
CREATE TABLE mart.dim_date(date_sk INTEGER PRIMARY KEY, full_date TEXT);
CREATE TABLE mart.fct_reservations(arrival_date_sk INTEGER, hotel_sk INTEGER, channel_sk INTEGER,
 reservation_status TEXT, booking_date_sk INTEGER, cancellation_date_sk INTEGER);
INSERT INTO mart.dim_date VALUES (1,'2026-12-01'),(2,'2026-12-02'),(3,'2027-01-02');
""")
rows = [(1,1,1,'CANCELLED',20261101,20261115)] * 40
rows += [(2,1,1,'NO_SHOW',20261101,None)] * 10
rows += [(2,1,1,'COMPLETED',20261101,None)] * 150
rows += [(3,1,1,'ACTIVE',20261201,None),(1,2,1,'ACTIVE',20261101,None),(1,1,2,'ACTIVE',20261101,None)]
db.executemany("INSERT INTO mart.fct_reservations VALUES (?,?,?,?,?,?)", rows)
path = Path(__file__).resolve().parents[1] / 'database/schema/US-04-02_cancellation_rate.sql'
db.executescript(path.read_text(encoding="utf-8").replace("CREATE OR REPLACE VIEW","CREATE VIEW"))
for month, hotel, channel, expected in [
    ('2026-12',1,1,(200,40,10,20.0)), ('2027-01',1,1,(1,0,0,0.0)),
    ('2026-12',2,1,(1,0,0,0.0)), ('2026-12',1,2,(1,0,0,0.0)),
    ('2026-11',1,1,(None,None,None,None))]:
    actual = db.execute("""
        SELECT SUM(reservation_count), SUM(cancelled_count), SUM(no_show_count),
               100.0 * SUM(cancelled_count) / NULLIF(SUM(reservation_count),0)
        FROM mart.vw_reservation_cancellation
        WHERE substr(planned_arrival_date,1,7)=? AND hotel_sk=? AND channel_sk=?
    """,(month,hotel,channel)).fetchone()
    if actual != expected:
        raise AssertionError((expected, actual))
    print("PASS", month, hotel, channel, actual)
