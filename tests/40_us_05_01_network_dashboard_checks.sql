-- US-05-01 / kontrola integracyjna (tylko SELECT). Wykonaj po utworzeniu widoku w ZASILONEJ hurtowni.
-- Testy można uruchamiać pojedynczo w pgAdmin, aby przejrzeć Data Output.

-- A. Czy istnieją źródła i widok dashboardu?
SELECT current_database() AS database_name,
       to_regclass('mart.vw_us_04_01_kpi_monthly') AS room_kpi,
       to_regclass('mart.vw_reservation_cancellation') AS cancellations,
       to_regclass('mart.vw_us_05_01_network_dashboard_monthly') AS dashboard;

-- B. Ziarno hotel x miesiąc musi być unikalne. Oczekiwane 0 wierszy.
SELECT hotel_sk, month_start, COUNT(*) AS duplicates
FROM mart.vw_us_05_01_network_dashboard_monthly
GROUP BY hotel_sk, month_start
HAVING COUNT(*) > 1;

-- C. Stan jakości danych. Oczekiwane 0 błędów w docelowym zakresie.
SELECT SUM(invalid_room_groups) AS invalid_room_groups,
       COUNT(*) FILTER (WHERE invalid_room_groups > 0) AS affected_months,
       COUNT(*) FILTER (WHERE reporting_currency <> 'PLN') AS non_pln_rows
FROM mart.vw_us_05_01_network_dashboard_monthly;

-- D. Wynik zbiorczy z sum, NIE średnia z KPI hoteli.
SELECT
    SUM(sold_room_nights) AS sold_room_nights,
    SUM(available_room_nights) AS available_room_nights,
    SUM(room_revenue_pln) AS room_revenue_pln,
    SUM(reservation_count) AS reservation_count,
    SUM(cancelled_count) AS cancelled_count,
    CASE WHEN SUM(invalid_room_groups) > 0 THEN NULL
         ELSE ROUND(100.0 * SUM(sold_room_nights) / NULLIF(SUM(available_room_nights),0),2)
    END AS occ_pct,
    CASE WHEN SUM(invalid_room_groups) > 0 THEN NULL
         ELSE ROUND(SUM(room_revenue_pln) / NULLIF(SUM(sold_room_nights),0),2)
    END AS adr_pln,
    CASE WHEN SUM(invalid_room_groups) > 0 THEN NULL
         ELSE ROUND(SUM(room_revenue_pln) / NULLIF(SUM(available_room_nights),0),2)
    END AS revpar_pln,
    ROUND(100.0 * SUM(cancelled_count) / NULLIF(SUM(reservation_count),0),2)
         AS cancellation_rate_pct
FROM mart.vw_us_05_01_network_dashboard_monthly;
