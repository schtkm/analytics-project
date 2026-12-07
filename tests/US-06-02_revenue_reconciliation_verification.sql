-- ============================================================================
-- US-06-02 | Weryfikacja zgodności przychodów hurtowni ze źródłami danych
-- Tolerancja NFR-02: <= 0,1% (0.001)
-- ============================================================================

-- 0. Podgląd tabel źródłowych w schemacie staging (upewnij się, jak nazywa się tabela rezerwacji)
SELECT table_schema, table_name
FROM information_schema.tables
WHERE table_schema IN ('staging', 'core', 'mart')
ORDER BY table_schema, table_name;

-- 1. Warstwa STAGING (surowe źródło PMS) vs CORE (oczyszczone rezerwacje PMS)
-- Uwaga: jeśli tabela w staging ma nazwę np. staging.pms_reservations, dopasuj nazwę w CTE src
WITH src AS (
    SELECT
        COUNT(*) AS liczba_wierszy_staging,
        ROUND(SUM(COALESCE(room_revenue::numeric, 0)), 2) AS przychod_staging
    FROM staging.pms_reservations
),
cln AS (
    SELECT
        COUNT(*) AS liczba_wierszy_core,
        ROUND(SUM(COALESCE(room_revenue, 0)), 2) AS przychod_core
    FROM core.clean_pms_reservations
)
SELECT
    s.liczba_wierszy_staging,
    c.liczba_wierszy_core,
    (s.liczba_wierszy_staging - c.liczba_wierszy_core) AS odrzucone_rekordy_dq,
    s.przychod_staging,
    c.przychod_core,
    ROUND(c.przychod_core - s.przychod_staging, 2) AS roznica_pln,
    ROUND(
        ABS(c.przychod_core - s.przychod_staging) / NULLIF(s.przychod_staging, 0) * 100,
        4
    ) AS roznica_procent
FROM src s
CROSS JOIN cln c;

-- 2. CORE (clean_pms_reservations) vs MART (fct_reservations i fct_room_night)
-- Sprawdzenie wszystkich składników finansowych oraz kryterium NFR-02 (<= 0,1%)
WITH core_pms AS (
    SELECT
        COUNT(*) AS cnt_core,
        ROUND(SUM(room_revenue), 2) AS rev_core,
        ROUND(SUM(COALESCE(cancellation_fee, 0)), 2) AS cancel_core
    FROM core.clean_pms_reservations
),
mart_res AS (
    SELECT
        COUNT(*) AS cnt_mart_res,
        ROUND(SUM(room_revenue), 2) AS rev_mart_res,
        ROUND(SUM(COALESCE(cancellation_fee, 0)), 2) AS cancel_mart_res,
        ROUND(SUM(COALESCE(commission_amount, 0)), 2) AS comm_mart_res
    FROM mart.fct_reservations
),
mart_nights AS (
    SELECT
        ROUND(SUM(room_revenue), 2) AS rev_mart_nights
    FROM mart.fct_room_night
)
SELECT
    c.cnt_core AS rekordy_core,
    r.cnt_mart_res AS rekordy_mart_reservations,
    c.rev_core AS przychod_core_pln,
    r.rev_mart_res AS przychod_mart_reservations_pln,
    n.rev_mart_nights AS przychod_mart_room_night_pln,
    c.cancel_core AS oplaty_anulacyjne_core_pln,
    r.cancel_mart_res AS oplaty_anulacyjne_mart_pln,
    r.comm_mart_res AS prowizje_mart_pln,
    ROUND(ABS(n.rev_mart_nights - c.rev_core), 2) AS roznica_bezwzgledna_pln,
    ROUND(
        ABS(n.rev_mart_nights - c.rev_core) / NULLIF(c.rev_core, 0) * 100,
        4
    ) AS roznica_procent,
    CASE
        WHEN ABS(n.rev_mart_nights - c.rev_core) / NULLIF(c.rev_core, 0) <= 0.001
        THEN 'PASS (<= 0.1% NFR-02)'
        ELSE 'FAIL (> 0.1% NFR-02)'
    END AS status_zgodnosci
FROM core_pms c
CROSS JOIN mart_res r
CROSS JOIN mart_nights n;

-- 3. Uzgodnienie w przekroju HOTEL x MIESIĄC (cały zakres dat, w tym 2026)
-- Porównanie mart.v_gop_monthly vs mart.fct_room_night
WITH revenue_source AS (
    SELECT
        h.hotel_bk AS hotel_id,
        DATE_TRUNC('month', d.full_date)::date AS month_id,
        ROUND(SUM(rn.room_revenue), 2) AS revenue_pln
    FROM mart.fct_room_night rn
    JOIN mart.dim_hotel h ON rn.hotel_sk = h.hotel_sk
    JOIN mart.dim_date d ON rn.stay_date_sk = d.date_sk
    GROUP BY h.hotel_bk, DATE_TRUNC('month', d.full_date)::date
)
SELECT
    COUNT(*) AS porownane_okresy_hotel_miesiac,
    COUNT(*) FILTER (WHERE g.hotel_id IS NULL OR s.hotel_id IS NULL) AS brakujace_okresy,
    COUNT(*) FILTER (
        WHERE ABS(COALESCE(g.revenue_pln, 0) - COALESCE(s.revenue_pln, 0)) > 0.01
    ) AS niezgodne_okresy,
    ROUND(SUM(COALESCE(g.revenue_pln, 0)), 2) AS przychod_gop_pln,
    ROUND(SUM(COALESCE(s.revenue_pln, 0)), 2) AS przychod_room_night_pln,
    ROUND(SUM(COALESCE(g.revenue_pln, 0)) - SUM(COALESCE(s.revenue_pln, 0)), 2) AS roznica_pln,
    CASE
        WHEN ABS(SUM(COALESCE(g.revenue_pln, 0)) - SUM(COALESCE(s.revenue_pln, 0)))
             / NULLIF(SUM(COALESCE(s.revenue_pln, 0)), 0) <= 0.001
        THEN 'PASS (<= 0.1% NFR-02)'
        ELSE 'FAIL (> 0.1% NFR-02)'
    END AS status_zgodnosci_gop
FROM mart.v_gop_monthly g
FULL OUTER JOIN revenue_source s
    ON g.hotel_id = s.hotel_id
   AND g.month_id = s.month_id;

-- 4. Uzgodnienie z widokiem raportowym KPI (mart.vw_us_04_01_kpi_daily)
-- Uwzględnia status jakości KPI (INVALID_CURRENCY / MISSING_INVENTORY itp.)
SELECT
    kpi_quality_status,
    COUNT(*) AS liczba_wierszy_widoku,
    SUM(sold_room_nights) AS sprzedane_noce,
    ROUND(SUM(room_revenue_pln), 2) AS przychod_kpi_pln
FROM mart.vw_us_04_01_kpi_daily
GROUP BY kpi_quality_status
ORDER BY kpi_quality_status;