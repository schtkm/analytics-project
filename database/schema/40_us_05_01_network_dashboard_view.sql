-- HotelGroup / US-05-01 | Źródło dashboardu KPI sieci.
-- WYKONAJ TYLKO W ZASILONEJ hotelgroup_dw, gdy gotowe są widoki US-04-01 i US-04-02.
-- Brak obliczania KPI przez AVG. Agregacja licznika i mianownika odbywa się w DAX.
-- Źródło nie wykonuje przeliczania walut obcych: US-04-01 waliduje PLN.
-- Struktury innych zadań pozostają bez zmian.

BEGIN;

DO $guard$
BEGIN
    IF current_database() <> 'hotelgroup_dw' THEN
        RAISE EXCEPTION 'US-05-01: nieprawidlowa baza (%); oczekiwana hotelgroup_dw', current_database();
    END IF;
    IF to_regclass('mart.vw_us_04_01_kpi_monthly') IS NULL OR
       to_regclass('mart.vw_reservation_cancellation') IS NULL OR
       to_regclass('mart.dim_hotel') IS NULL THEN
        RAISE EXCEPTION 'US-05-01: wymagane widoki US-04-01, US-04-02 i wymiar mart.dim_hotel nie istnieja. Nie uruchamiaj na nieuzupelnionej lokalnej bazie.';
    END IF;
END $guard$;

CREATE OR REPLACE VIEW mart.vw_us_05_01_network_dashboard_monthly AS
WITH room_month AS (
    SELECT
        hotel_sk,
        month_start,
        SUM(sold_room_nights)::BIGINT AS sold_room_nights,
        SUM(available_room_nights)::BIGINT AS available_room_nights,
        -- Miesiąc z błędem nie może udawać poprawnego przychodu.
        CASE WHEN COUNT(*) FILTER (WHERE kpi_quality_status <> 'OK') = 0
             THEN SUM(room_revenue_pln)::NUMERIC(20,2)
             ELSE NULL::NUMERIC(20,2)
        END AS room_revenue_pln,
        COUNT(*) FILTER (WHERE kpi_quality_status <> 'OK')::BIGINT AS invalid_room_groups
    FROM mart.vw_us_04_01_kpi_monthly
    GROUP BY hotel_sk, month_start
),
cancel_month AS (
    SELECT
        hotel_sk,
        DATE_TRUNC('month', planned_arrival_date)::DATE AS month_start,
        SUM(reservation_count)::BIGINT AS reservation_count,
        SUM(cancelled_count)::BIGINT AS cancelled_count,
        SUM(no_show_count)::BIGINT AS no_show_count
    FROM mart.vw_reservation_cancellation
    GROUP BY hotel_sk, DATE_TRUNC('month', planned_arrival_date)::DATE
)
SELECT
    COALESCE(r.hotel_sk, c.hotel_sk) AS hotel_sk,
    COALESCE(h.hotel_name, 'Hotel ' || COALESCE(r.hotel_sk, c.hotel_sk)::TEXT) AS hotel_name,
    COALESCE(r.month_start, c.month_start) AS month_start,
    EXTRACT(YEAR FROM COALESCE(r.month_start, c.month_start))::INTEGER AS report_year,
    TO_CHAR(COALESCE(r.month_start, c.month_start), 'YYYY-MM') AS year_month,
    r.sold_room_nights,
    r.available_room_nights,
    r.room_revenue_pln,
    COALESCE(r.invalid_room_groups, 0)::BIGINT AS invalid_room_groups,
    c.reservation_count,
    c.cancelled_count,
    c.no_show_count,
    'PLN'::VARCHAR(3) AS reporting_currency
FROM room_month r
FULL OUTER JOIN cancel_month c
    ON r.hotel_sk = c.hotel_sk AND r.month_start = c.month_start
LEFT JOIN mart.dim_hotel h
    ON h.hotel_sk = COALESCE(r.hotel_sk, c.hotel_sk);

COMMENT ON VIEW mart.vw_us_05_01_network_dashboard_monthly IS
'US-05-01: jedno ziarno hotel x miesiac. Przychody i pokojonoce oraz anulacje agregowane osobno przed FULL JOIN. KPI nalezy liczyc w BI z sum. Waluta raportowa PLN. Dane DQ oznaczone.';

COMMIT;
