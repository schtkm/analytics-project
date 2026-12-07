-- US-05-03 | Warstwa prezentacji dla raportu operacyjnego dyrektora hotelu (R-06, NFR-10, NFR-14)
-- Zgodność z modelami US-03-04, US-03-05A, US-03-05B.

BEGIN;

DO $preflight$
DECLARE
    missing_objects TEXT;
BEGIN
    IF current_database() <> 'hotelgroup_dw' THEN
        RAISE EXCEPTION 'US-05-03: niepoprawna baza %. Oczekiwano hotelgroup_dw.', current_database();
    END IF;

    SELECT string_agg(x.obj, ', ' ORDER BY x.obj)
      INTO missing_objects
    FROM (VALUES
        ('mart.fct_room_night'),
        ('mart.fct_room_inventory'),
        ('mart.fct_reservations'),
        ('mart.dim_date'),
        ('mart.dim_hotel'),
        ('mart.dim_room_type'),
        ('mart.dim_segment'),
        ('mart.dim_channel')
    ) AS x(obj)
    WHERE to_regclass(x.obj) IS NULL;

    IF missing_objects IS NOT NULL THEN
        RAISE EXCEPTION 'US-05-03: brak wymaganych obiektow w schemacie mart: %', missing_objects;
    END IF;
END $preflight$;

-- 1. Wymiary z przyjaznymi etykietami biznesowymi (NFR-10)
CREATE OR REPLACE VIEW mart.vw_us_05_03_dim_hotel AS
SELECT
    hotel_sk,
    hotel_bk AS kod_hotelu,
    hotel_name AS nazwa_hotelu,
    city_name AS miasto,
    region_name AS wojewodztwo
FROM mart.dim_hotel
WHERE is_active = TRUE;

CREATE OR REPLACE VIEW mart.vw_us_05_03_dim_room_type AS
SELECT
    room_type_sk,
    room_type_bk AS kod_typu_pokoju,
    CASE room_type_bk
        WHEN 'STANDARD'  THEN 'Pokój Standard'
        WHEN 'PREMIUM'   THEN 'Pokój Premium'
        WHEN 'APARTMENT' THEN 'Apartament'
        ELSE COALESCE(room_type_name, room_type_bk)
    END AS typ_pokoju
FROM mart.dim_room_type
WHERE is_active = TRUE;

CREATE OR REPLACE VIEW mart.vw_us_05_03_dim_segment AS
SELECT
    segment_sk,
    segment_bk AS kod_segmentu,
    CASE segment_bk
        WHEN 'BUSINESS' THEN 'Biznesowy'
        WHEN 'LEISURE'  THEN 'Wypoczynkowy (Leisure)'
        WHEN 'FAMILY'   THEN 'Rodzinny'
        ELSE COALESCE(segment_name, segment_bk)
    END AS segment_gosci
FROM mart.dim_segment
WHERE is_active = TRUE;

CREATE OR REPLACE VIEW mart.vw_us_05_03_dim_date AS
SELECT
    date_sk,
    full_date AS data,
    calendar_year AS rok,
    quarter_number AS kwartal,
    month_number AS miesiac_nr,
    CASE month_number
        WHEN 1  THEN 'Styczeń'
        WHEN 2  THEN 'Luty'
        WHEN 3  THEN 'Marzec'
        WHEN 4  THEN 'Kwiecień'
        WHEN 5  THEN 'Maj'
        WHEN 6  THEN 'Czerwiec'
        WHEN 7  THEN 'Lipiec'
        WHEN 8  THEN 'Sierpień'
        WHEN 9  THEN 'Wrzesień'
        WHEN 10 THEN 'Październik'
        WHEN 11 THEN 'Listopad'
        WHEN 12 THEN 'Grudzień'
    END AS miesiac,
    TO_CHAR(full_date, 'YYYY-MM') AS rok_miesiac,
    day_of_month AS dzien_miesiaca,
    CASE day_of_week_number
        WHEN 1 THEN 'Poniedziałek'
        WHEN 2 THEN 'Wtorek'
        WHEN 3 THEN 'Środa'
        WHEN 4 THEN 'Czwartek'
        WHEN 5 THEN 'Piątek'
        WHEN 6 THEN 'Sobota'
        WHEN 7 THEN 'Niedziela'
        ELSE day_of_week_name
    END AS dzien_tygodnia,
    CASE WHEN is_weekend THEN 'Weekend' ELSE 'Dzień roboczy' END AS typ_dnia
FROM mart.dim_date
WHERE full_date IS NOT NULL;

-- 2. Fakt sprzedaży pokojonocy i przychodów (ziarno: hotel x data x typ pokoju x segment x status)
CREATE OR REPLACE VIEW mart.vw_us_05_03_fct_room_night AS
SELECT
    fn.hotel_sk,
    fn.stay_date_sk AS date_sk,
    fn.occupied_room_type_sk AS room_type_sk,
    fn.segment_sk,
    dc.channel_name AS kanal_sprzedazy,
    CASE fr.reservation_status
        WHEN 'COMPLETED'   THEN 'Zakończona'
        WHEN 'IN_PROGRESS' THEN 'W trakcie pobytu'
        WHEN 'ACTIVE'      THEN 'Potwierdzona (przyszła)'
        WHEN 'CANCELLED'   THEN 'Anulowana'
        WHEN 'NO_SHOW'     THEN 'Niepojawienie się (No-Show)'
        ELSE fr.reservation_status
    END AS status_rezerwacji,
    SUM(fn.room_night_count)::BIGINT AS sprzedane_pokojonoce,
    SUM(fn.room_revenue)::NUMERIC(18,2) AS przychod_pokoi_pln
FROM mart.fct_room_night fn
JOIN mart.fct_reservations fr ON fr.reservation_sk = fn.reservation_sk
JOIN mart.dim_channel dc ON dc.channel_sk = fn.channel_sk
WHERE btrim(fn.currency_code) = 'PLN'
GROUP BY
    fn.hotel_sk,
    fn.stay_date_sk,
    fn.occupied_room_type_sk,
    fn.segment_sk,
    dc.channel_name,
    fr.reservation_status;

-- 3. Fakt dostępności pokoi (ziarno: hotel x data x typ pokoju — bez segmentu!)
CREATE OR REPLACE VIEW mart.vw_us_05_03_fct_inventory AS
SELECT
    fi.hotel_sk,
    fi.inventory_date_sk AS date_sk,
    fi.room_type_sk,
    SUM(fi.total_room_nights)::BIGINT AS calkowite_pokojonoce,
    SUM(fi.out_of_order_room_nights)::BIGINT AS wylaczone_ooo_pokojonoce,
    SUM(fi.available_room_nights)::BIGINT AS dostepne_pokojonoce
FROM mart.fct_room_inventory fi
GROUP BY
    fi.hotel_sk,
    fi.inventory_date_sk,
    fi.room_type_sk;

-- 4. Fakt rezerwacji (do analizy wolumenu rezerwacji, statusów i anulacji w filtrach dyrektora)
CREATE OR REPLACE VIEW mart.vw_us_05_03_fct_reservations AS
SELECT
    fr.hotel_sk,
    fr.arrival_date_sk AS date_sk,
    dr.current_room_type_sk AS room_type_sk,
    fr.segment_sk,
    dc.channel_name AS kanal_sprzedazy,
    CASE fr.reservation_status
        WHEN 'COMPLETED'   THEN 'Zakończona'
        WHEN 'IN_PROGRESS' THEN 'W trakcie pobytu'
        WHEN 'ACTIVE'      THEN 'Potwierdzona (przyszła)'
        WHEN 'CANCELLED'   THEN 'Anulowana'
        WHEN 'NO_SHOW'     THEN 'Niepojawienie się (No-Show)'
        ELSE fr.reservation_status
    END AS status_rezerwacji,
    SUM(fr.reservation_count)::BIGINT AS liczba_rezerwacji,
    SUM(fr.cancellation_count)::BIGINT AS liczba_anulacji,
    SUM(COALESCE(fr.room_revenue, 0))::NUMERIC(18,2) AS wartosc_rezerwacji_pln,
    SUM(COALESCE(fr.cancellation_fee, 0))::NUMERIC(18,2) AS oplaty_anulacyjne_pln
FROM mart.fct_reservations fr
JOIN mart.dim_channel dc ON dc.channel_sk = fr.channel_sk
LEFT JOIN core.clean_pms_reservations cpr ON cpr.reservation_id = fr.reservation_bk
LEFT JOIN mart.dim_room dr ON dr.room_bk = cpr.room_id
GROUP BY
    fr.hotel_sk,
    fr.arrival_date_sk,
    dr.current_room_type_sk,
    fr.segment_sk,
    dc.channel_name,
    fr.reservation_status;

-- 5. Metadane okresu i świeżości danych (NFR-14)
CREATE OR REPLACE VIEW mart.vw_us_05_03_metadata AS
SELECT
    MIN(d.data) AS min_data_w_modelu,
    MAX(d.data) AS max_data_w_modelu,
    DATE '2026-01-01' AS data_odciecia_pobytow,
    COALESCE(
        (SELECT MAX(finished_at) FROM core.etl_runs WHERE status = 'SUCCESS'),
        CURRENT_TIMESTAMP
    ) AS ostatnie_odswiezenie_etl
FROM mart.vw_us_05_03_dim_date d
WHERE EXISTS (
    SELECT 1 FROM mart.vw_us_05_03_fct_room_night fn WHERE fn.date_sk = d.date_sk
);

COMMIT;