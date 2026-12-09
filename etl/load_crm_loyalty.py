"""Import a CRM loyalty CSV and update guest history in one transaction."""

import argparse
import csv
from datetime import date
from pathlib import Path

import psycopg

from .run_cleaning import connect

COLUMNS = ("guest_id", "effective_date", "loyalty_tier")


def load(conn, path):
    with path.open(encoding="utf-8-sig", newline="") as source, conn.transaction():
        rows = csv.reader(source, strict=True)
        if tuple(next(rows, [])) != COLUMNS:
            raise ValueError("Oczekiwany nagłówek CSV: guest_id,effective_date,loyalty_tier.")

        conn.execute("SET LOCAL lock_timeout = '30s'")
        conn.execute("SELECT core.seed_dim_guest()")
        conn.execute("""
            CREATE TEMP TABLE crm_guest_batch
            (LIKE staging.crm_guest_loyalty_events INCLUDING CONSTRAINTS)
            ON COMMIT DROP
        """)

        with conn.cursor().copy("COPY pg_temp.crm_guest_batch FROM STDIN") as copy:
            for line, row in enumerate(rows, start=2):
                try:
                    guest_id, effective_date, loyalty_tier = row
                    effective_day = date.fromisoformat(effective_date)
                    if effective_day.isoformat() != effective_date or not guest_id:
                        raise ValueError
                except ValueError:
                    raise ValueError(f"Wiersz {line} wymaga ID gościa, daty YYYY-MM-DD i poziomu.") from None
                copy.write_row((guest_id, effective_day, loyalty_tier))

        inserted = conn.execute("""
            INSERT INTO staging.crm_guest_loyalty_events (guest_id, effective_date, loyalty_tier)
            SELECT DISTINCT guest_id, effective_date, loyalty_tier
            FROM pg_temp.crm_guest_batch
            ON CONFLICT (guest_id, effective_date) DO NOTHING
            RETURNING guest_id
        """).fetchall()

        conflict = conn.execute("""
            SELECT 1
            FROM pg_temp.crm_guest_batch b
            JOIN staging.crm_guest_loyalty_events e USING (guest_id, effective_date)
            WHERE b.loyalty_tier <> e.loyalty_tier
            LIMIT 1
        """).fetchone()
        if conflict:
            raise ValueError("CRM zawiera sprzeczne poziomy dla tego samego gościa i daty.")

        if inserted:
            guest_ids = sorted({guest_id for (guest_id,) in inserted})
            conn.execute("SELECT core.apply_guest_loyalty(%s::varchar[])", (guest_ids,))

        conn.execute("DROP TABLE pg_temp.crm_guest_batch")

    return len(inserted)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("csv", type=Path)
    args = parser.parse_args()
    try:
        with connect() as conn:
            if conn.info.dbname != "hotelgroup_dw":
                raise ValueError("Oczekiwano bazy hotelgroup_dw.")
            inserted = load(conn, args.csv)
    except (OSError, ValueError, csv.Error, psycopg.Error) as error:
        parser.error(str(error))
    print(f"Zapisano {inserted} nowych zdarzeń CRM.")


if __name__ == "__main__":
    main()
