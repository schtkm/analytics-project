"""Generate deterministic loyalty events from synthetic PMS stays."""

import argparse
from contextlib import closing
import csv
from itertools import groupby
from pathlib import Path
import sqlite3

COLUMNS = ("guest_id", "effective_date", "loyalty_tier")
TIERS = ("BRONZE", "SILVER", "GOLD")
GENERATOR_DIR = Path(__file__).resolve().parent


def generate(pms_path, output_path, guest_count):
    uri = pms_path.resolve().as_uri() + "?mode=ro"
    with closing(sqlite3.connect(uri, uri=True)) as conn:
        stays = conn.execute("""
            WITH candidates AS (
                SELECT g.guest_id
                FROM pms_guests g
                JOIN pms_stays s ON s.guest_id = g.guest_id
                GROUP BY g.guest_id
                HAVING count(DISTINCT date(s.actual_check_in)) >= 3
                ORDER BY g.guest_id
                LIMIT ?
            )
            SELECT DISTINCT c.guest_id, date(s.actual_check_in) AS stay_date
            FROM candidates c
            JOIN pms_stays s ON s.guest_id = c.guest_id
            WHERE date(s.actual_check_in) IS NOT NULL
            ORDER BY c.guest_id, stay_date
        """, (guest_count,)).fetchall()

    if not stays:
        raise ValueError("PMS nie zawiera gościa z pobytami w co najmniej trzech różnych dniach.")

    with output_path.open("w", encoding="utf-8", newline="") as output:
        writer = csv.writer(output)
        writer.writerow(COLUMNS)
        for guest_id, guest_stays in groupby(stays, key=lambda row: row[0]):
            for tier, (_, stay_date) in zip(TIERS, guest_stays):
                writer.writerow((guest_id, stay_date, tier))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pms", type=Path, default=GENERATOR_DIR / "pms_source.db")
    parser.add_argument("--output", type=Path, default=GENERATOR_DIR / "crm_guest_loyalty.csv")
    parser.add_argument("--guests", type=int, default=10)
    args = parser.parse_args()
    if args.guests < 1:
        parser.error("--guests musi być dodatnie.")

    try:
        generate(args.pms, args.output, args.guests)
    except (OSError, sqlite3.Error, ValueError) as error:
        parser.error(str(error))
    print(f"Zapisano syntetyczne zdarzenia CRM: {args.output}")


if __name__ == "__main__":
    main()
