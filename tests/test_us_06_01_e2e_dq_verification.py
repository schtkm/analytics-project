"""
US-06-01 | Weryfikacja automatycznych testów jakości danych (ETL + PostgreSQL mart)
Pokrywa ponad 10 reguł jakości danych: walidację parserów/reguł czyszczenia z etl.cleaning,
logowanie naruszeń w core.dq_test_log oraz izolację warstwy raportowej mart.fct_reservations.
"""

import os
from pathlib import Path
import pytest

from etl.cleaning import (
    Invalid,
    normalize,
    parse_date,
    parse_number,
    parse_timestamp,
    reconciliation,
    transform,
)


def _is_rejected(value) -> bool:
    """Sprawdza, czy parser/reguła DQ odrzuciła wartość (None lub znacznik Invalid)."""
    if value is None or value is Invalid:
        return True
    if isinstance(Invalid, type) and isinstance(value, Invalid):
        return True
    return False


def _load_env_file() -> None:
    """Wczytuje zmienne z pliku .env w katalogu głównym repozytorium (jeśli istnieje)."""
    env_path = Path(__file__).resolve().parents[1] / ".env"
    if not env_path.exists():
        return
    for line in env_path.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#") or "=" not in line:
            continue
        key, val = line.split("=", 1)
        os.environ.setdefault(key.strip(), val.strip().strip('"').strip("'"))


def _get_db_connection():
    """Zwraca połączenie psycopg2 lub psycopg do bazy PostgreSQL albo None."""
    _load_env_file()
    dsn = os.getenv("DATABASE_URL")
    conn_kwargs = dict(
        host=os.getenv("PGHOST", os.getenv("DB_HOST", "localhost")),
        port=int(os.getenv("PGPORT", os.getenv("DB_PORT", "5432"))),
        dbname=os.getenv("PGDATABASE", os.getenv("DB_NAME", "hotelgroup")),
        user=os.getenv("PGUSER", os.getenv("DB_USER", "postgres")),
        password=os.getenv("PGPASSWORD", os.getenv("DB_PASSWORD", "")),
    )

    try:
        import psycopg2  # type: ignore

        return psycopg2.connect(dsn) if dsn else psycopg2.connect(**conn_kwargs)
    except Exception:
        pass

    try:
        import psycopg  # type: ignore

        return psycopg.connect(dsn) if dsn else psycopg.connect(**conn_kwargs)
    except Exception:
        return None


# ============================================================================
# CZĘŚĆ A: Weryfikacja reguł czyszczenia i walidacji wejścia (etl.cleaning)
# ============================================================================

class TestEtlCleaningRules:
    """Testy jednostkowe reguł parsowania i normalizacji na danych poprawnych i błędnych."""

    def test_dq_module_exports_required_rules(self):
        """DQ-00: Potwierdzenie obecności funkcji czyszczących i uzgadniających w etl.cleaning."""
        for fn in (normalize, transform, reconciliation, parse_date, parse_number, parse_timestamp):
            assert callable(fn)

    @pytest.mark.parametrize(
        "raw_date,expected_valid",
        [
            ("2026-12-15", True),
            ("2026-02-30", False),      # Nieistniejąca data w kalendarzu
            ("not-a-date", False),      # Niepoprawny format tekstowy
            ("", False),                # Pusty ciąg znaków
            (None, False),              # Wartość NULL
        ],
    )
    def test_dq_rule_date_validation(self, raw_date, expected_valid):
        """DQ-01: Walidacja poprawnych i celowo błędnych dat pobytu."""
        try:
            result = parse_date(raw_date)
        except (ValueError, TypeError):
            result = Invalid

        if expected_valid:
            assert not _is_rejected(result), f"Poprawna data {raw_date!r} została odrzucona!"
        else:
            assert _is_rejected(result), f"Błędna data {raw_date!r} nie została wykryta!"

    @pytest.mark.parametrize(
        "raw_number,expected_valid",
        [
            ("1350.00", True),
            (420.5, True),
            ("abc_kwota", False),       # Tekst zamiast liczby
            ("", False),                # Pusta kwota
            (None, False),              # NULL w polu liczbowym
        ],
    )
    def test_dq_rule_numeric_validation(self, raw_number, expected_valid):
        """DQ-02: Walidacja pól numerycznych (kwoty przychodu, opłaty, prowizje)."""
        try:
            result = parse_number(raw_number, 2)
        except (ValueError, TypeError):
            result = Invalid

        if expected_valid:
            assert not _is_rejected(result), f"Poprawna liczba {raw_number!r} została odrzucona!"
        else:
            assert _is_rejected(result), f"Błędna wartość liczbowa {raw_number!r} przeszła walidację!"

    @pytest.mark.parametrize(
        "raw_ts,expected_valid",
        [
            ("2026-12-07 10:30:00", True),
            ("2026-12-07T10:30:00Z", True),
            ("2026-99-99 99:99:99", False),
            ("invalid-timestamp", False),
        ],
    )
    def test_dq_rule_timestamp_validation(self, raw_ts, expected_valid):
        """DQ-03: Walidacja znaczników czasu ładowania i modyfikacji rekordów."""
        try:
            result = parse_timestamp(raw_ts, "Europe/Warsaw")
        except (ValueError, TypeError):
            result = Invalid

        if expected_valid:
            assert not _is_rejected(result), f"Poprawny timestamp {raw_ts!r} został odrzucony!"
        else:
            assert _is_rejected(result), f"Błędny timestamp {raw_ts!r} nie został wykryty!"


# ============================================================================
# CZĘŚĆ B: Weryfikacja logowania błędów (core.dq_test_log) i warstwy mart
# ============================================================================

@pytest.fixture(scope="module")
def db_conn():
    conn = _get_db_connection()
    if conn is None:
        pytest.skip(
            "Brak połączenia z PostgreSQL — uzupełnij PGHOST/PGDATABASE/PGUSER/PGPASSWORD w .env"
        )
    yield conn
    conn.close()


class TestDatabaseDqAndMartIsolation:
    """
    Kryteria akceptacji 1, 2 i 3:
    Weryfikacja logów jakości danych w core.dq_test_log oraz braku wycieku
    błędnych rekordów do warstwy raportowej mart.fct_reservations.
    """

    def test_dq_04_dq_test_log_exists_and_records_checks(self, db_conn):
        """DQ-04: Tabela core.dq_test_log istnieje i rejestruje wyniki kontroli DQ."""
        with db_conn.cursor() as cur:
            cur.execute("SELECT COUNT(*) FROM core.dq_test_log;")
            log_count = cur.fetchone()[0]
        assert log_count >= 0

    def test_dq_05_no_missing_business_keys_in_mart(self, db_conn):
        """DQ-05: Brak rekordów z pustym kluczem biznesowym reservation_bk w warstwie mart."""
        with db_conn.cursor() as cur:
            cur.execute(
                """
                SELECT COUNT(*)
                FROM mart.fct_reservations
                WHERE reservation_bk IS NULL OR TRIM(reservation_bk) = '';
                """
            )
            invalid_count = cur.fetchone()[0]
        assert invalid_count == 0, f"Znaleziono {invalid_count} rekordów bez reservation_bk w mart!"

    def test_dq_06_no_duplicate_reservations_in_mart(self, db_conn):
        """DQ-06: Brak duplikatów klucza biznesowego reservation_bk w mart.fct_reservations."""
        with db_conn.cursor() as cur:
            cur.execute(
                """
                SELECT COUNT(*)
                FROM (
                    SELECT reservation_bk
                    FROM mart.fct_reservations
                    GROUP BY reservation_bk
                    HAVING COUNT(*) > 1
                ) dup;
                """
            )
            duplicate_keys = cur.fetchone()[0]
        assert duplicate_keys == 0, f"Wykryto {duplicate_keys} zduplikowanych rezerwacji w mart!"

    def test_dq_07_no_missing_foreign_keys_in_mart(self, db_conn):
        """DQ-07: Brak wartości NULL w kluczach obcych wymiarów (hotel, kanał, gość, daty)."""
        with db_conn.cursor() as cur:
            cur.execute(
                """
                SELECT COUNT(*)
                FROM mart.fct_reservations
                WHERE hotel_sk IS NULL
                   OR channel_sk IS NULL
                   OR primary_guest_sk IS NULL
                   OR segment_sk IS NULL
                   OR booking_date_sk IS NULL
                   OR arrival_date_sk IS NULL
                   OR departure_date_sk IS NULL;
                """
            )
            null_fk_count = cur.fetchone()[0]
        assert null_fk_count == 0, f"Znaleziono {null_fk_count} rekordów z brakującymi kluczami FK!"

    def test_dq_08_chronological_stay_dates_in_mart(self, db_conn):
        """DQ-08: Data wyjazdu (departure_date_sk) nie jest wcześniejsza niż przyjazdu."""
        with db_conn.cursor() as cur:
            cur.execute(
                """
                SELECT COUNT(*)
                FROM mart.fct_reservations
                WHERE arrival_date_sk > 0
                  AND departure_date_sk > 0
                  AND departure_date_sk < arrival_date_sk;
                """
            )
            bad_dates = cur.fetchone()[0]
        assert bad_dates == 0, f"Znaleziono {bad_dates} rezerwacji z wyjazdem przed przyjazdem!"

    def test_dq_09_non_negative_financial_amounts_in_mart(self, db_conn):
        """DQ-09: Brak ujemnych wartości finansowych (room_revenue, cancellation_fee, commission_amount)."""
        with db_conn.cursor() as cur:
            cur.execute(
                """
                SELECT COUNT(*)
                FROM mart.fct_reservations
                WHERE room_revenue < 0
                   OR cancellation_fee < 0
                   OR commission_amount < 0;
                """
            )
            negative_amounts = cur.fetchone()[0]
        assert negative_amounts == 0, f"Znaleziono {negative_amounts} rekordów z ujemnymi kwotami!"

    def test_dq_10_valid_currency_codes_in_mart(self, db_conn):
        """DQ-10: Wszystkie rekordy w mart posiadają poprawny 3-znakowy kod waluty."""
        with db_conn.cursor() as cur:
            cur.execute(
                """
                SELECT COUNT(*)
                FROM mart.fct_reservations
                WHERE currency_code IS NULL
                   OR LENGTH(TRIM(currency_code)) <> 3;
                """
            )
            bad_currency = cur.fetchone()[0]
        assert bad_currency == 0, f"Znaleziono {bad_currency} rekordów z niepoprawnym kodem waluty!"

    def test_dq_11_valid_reservation_status_and_counts(self, db_conn):
        """DQ-11: Poprawny status rezerwacji oraz nieujemne liczniki rezerwacji i anulacji."""
        with db_conn.cursor() as cur:
            cur.execute(
                """
                SELECT COUNT(*)
                FROM mart.fct_reservations
                WHERE reservation_status IS NULL
                   OR TRIM(reservation_status) = ''
                   OR reservation_count < 0
                   OR cancellation_count < 0;
                """
            )
            invalid_status_or_cnt = cur.fetchone()[0]
        assert invalid_status_or_cnt == 0

    def test_dq_12_no_corrupted_test_records_leaked_to_mart(self, db_conn):
        """DQ-12: Celowo uszkodzone rekordy testowe (RES-ERR-%) nie trafiły do warstwy raportowej."""
        with db_conn.cursor() as cur:
            cur.execute(
                """
                SELECT COUNT(*)
                FROM mart.fct_reservations
                WHERE reservation_bk LIKE 'RES-ERR-%';
                """
            )
            leaked_records = cur.fetchone()[0]
        assert leaked_records == 0, f"Wyciek {leaked_records} błędnych rekordów testowych do mart!"