import os
from pathlib import Path
import sqlite3
from uuid import UUID

import psycopg
import pytest

from database.generator.generate_crm_loyalty import generate
from etl.load_crm_loyalty import load

ROOT = Path(__file__).resolve().parents[1]


def test_crm_generator(tmp_path):
    pms = tmp_path / "pms.db"
    with sqlite3.connect(pms) as conn:
        conn.executescript("""
            CREATE TABLE pms_guests (guest_id TEXT PRIMARY KEY);
            CREATE TABLE pms_stays (guest_id TEXT, actual_check_in TEXT);
            INSERT INTO pms_guests VALUES ('G1'), ('G2');
            INSERT INTO pms_stays VALUES
                ('G1', '2025-01-03'), ('G1', '2025-01-01'), ('G1', '2025-01-02'),
                ('G1', '2025-01-02'), ('G2', '2025-01-01');
        """)

    output = tmp_path / "loyalty.csv"
    generate(pms, output, 10)
    assert output.read_text().splitlines() == [
        "guest_id,effective_date,loyalty_tier",
        "G1,2025-01-01,BRONZE",
        "G1,2025-01-02,SILVER",
        "G1,2025-01-03,GOLD",
    ]


def write_crm_csv(path, *rows):
    path.write_text("guest_id,effective_date,loyalty_tier\n" + "\n".join(rows) + "\n")
    return path


def test_scd2_migrates_existing_facts_and_handles_late_events(tmp_path):
    dsn = os.getenv("ETL_TEST_DATABASE_URL")
    if not dsn:
        pytest.skip("Set ETL_TEST_DATABASE_URL for live PostgreSQL tests")

    with psycopg.connect(dsn, autocommit=True) as conn, conn.transaction(force_rollback=True):
        conn.execute("DROP SCHEMA IF EXISTS staging, core, mart CASCADE")
        ddl = (ROOT / "database/Skrypty_do_odtworzenia_bazy.sql").read_text(encoding="utf-8-sig")
        conn.execute(ddl.split("CREATE DATABASE hotelgroup_dw;", 1)[1])
        conn.execute("""
            CREATE TABLE core.clean_pms_guests (guest_id VARCHAR(50) PRIMARY KEY);
            INSERT INTO core.clean_pms_guests VALUES ('G1'), ('G2');
            CREATE TABLE core.clean_pms_stays (
                stay_id TEXT PRIMARY KEY, guest_id TEXT, actual_check_in DATE
            );
            INSERT INTO core.clean_pms_stays VALUES
                ('DAY_USE', 'G1', '2025-01-02'), ('STAY', 'G1', '2025-01-05');
            INSERT INTO mart.dim_date (date_sk, full_date) VALUES
                (20250101, '2025-01-01'), (20250105, '2025-01-05'), (20250106, '2025-01-06');
            INSERT INTO mart.dim_guest (guest_bk, first_name, last_name)
                VALUES ('G1', 'Jan', 'Kowalski');
            INSERT INTO mart.fct_reservations
                (reservation_bk, primary_guest_sk, arrival_date_sk)
            VALUES ('R1', 1, 20250101), ('R2', 1, 20250105);
            INSERT INTO mart.fct_room_night (primary_guest_sk, stay_date_sk)
            VALUES (1, 20250101), (1, 20250105), (1, 20250106);
        """)

        migration = ROOT / "database/migrations/US-03-06_dim_guest_scd2.sql"
        body = migration.read_text(encoding="utf-8").split("BEGIN;", 1)[1].rsplit("COMMIT;", 1)[0]
        conn.execute(body)
        conn.execute(body)

        pseudonym, legacy_start = conn.execute(
            "SELECT guest_bk, valid_from::text FROM mart.dim_guest WHERE guest_sk = 1"
        ).fetchone()
        assert isinstance(pseudonym, UUID)
        assert legacy_start == "-infinity"
        assert conn.execute("SELECT primary_guest_sk FROM mart.fct_reservations").fetchall() == [(1,), (1,)]
        assert not {"guest_id", "first_name", "last_name", "email", "phone"} & {
            field.name for field in conn.execute("SELECT * FROM mart.dim_guest LIMIT 0").description
        }

        batch = tmp_path / "loyalty.csv"
        first = write_crm_csv(batch, "G1,2025-01-05,SILVER", "G1,2025-01-06,GOLD")
        assert load(conn, first) == 2
        assert load(conn, first) == 0
        night_versions = """
            SELECT n.primary_guest_sk, d.loyalty_tier
            FROM mart.fct_room_night n JOIN mart.dim_guest d ON d.guest_sk = n.primary_guest_sk
            ORDER BY n.stay_date_sk
        """
        initial_nights = conn.execute(night_versions).fetchall()
        assert [tier for _, tier in initial_nights] == [None, "SILVER", "GOLD"]

        late = write_crm_csv(batch, "G1,2025-01-02,BRONZE", "G1,2025-01-03,SILVER")
        assert load(conn, late) == 2
        history = conn.execute("""
            SELECT valid_from::text, valid_to::text, loyalty_tier, is_current, guest_sk
            FROM mart.dim_guest AS d WHERE d.guest_bk = %s ORDER BY d.valid_from
        """, (pseudonym,)).fetchall()
        assert [row[:-1] for row in history] == [
            ("-infinity", "2025-01-02", None, False),
            ("2025-01-02", "2025-01-03", "BRONZE", False),
            ("2025-01-03", "2025-01-06", "SILVER", False),
            ("2025-01-06", None, "GOLD", True),
        ]
        assert conn.execute(night_versions).fetchall() == [
            initial_nights[0], (history[2][-1], "SILVER"), initial_nights[2]
        ]
        assert conn.execute("""
            SELECT d.loyalty_tier FROM mart.fct_reservations f
            JOIN mart.dim_guest d ON d.guest_sk = f.primary_guest_sk ORDER BY f.reservation_bk
        """).fetchall() == [(None,), ("SILVER",)]
        assert conn.execute(
            "SELECT stay_bk, loyalty_tier FROM mart.v_stay_guest_loyalty ORDER BY stay_bk"
        ).fetchall() == [("DAY_USE", "BRONZE"), ("STAY", "SILVER")]

        same_tier = write_crm_csv(batch, "G1,2025-01-07,GOLD")
        assert load(conn, same_tier) == 1
        assert conn.execute("SELECT count(*) FROM mart.dim_guest WHERE guest_bk = %s",
                            (pseudonym,)).fetchone() == (4,)

        conflict = write_crm_csv(batch, "G1,2025-01-06,BRONZE", "G1,2025-01-08,GOLD")
        with pytest.raises(ValueError, match="sprzeczne"):
            load(conn, conflict)
        unknown = write_crm_csv(batch, "UNKNOWN,2025-01-08,GOLD")
        with pytest.raises(psycopg.errors.ForeignKeyViolation):
            load(conn, unknown)
        assert conn.execute("SELECT count(*) FROM staging.crm_guest_loyalty_events").fetchone() == (5,)
        assert conn.execute("SELECT count(*) FROM mart.dim_guest WHERE is_current").fetchone() == (2,)

        with pytest.raises(psycopg.errors.ExclusionViolation), conn.transaction():
            conn.execute("""
                INSERT INTO mart.dim_guest (guest_bk, valid_from, valid_to)
                VALUES (%s, '2025-01-04', '2025-01-05')
            """, (pseudonym,))
            conn.execute("SET CONSTRAINTS mart.ex_dim_guest_overlap IMMEDIATE")
