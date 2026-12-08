-- ============================================================================
-- US-06-03 | Testowanie poprawności wskaźników KPI hotelarskich (OCC, ADR, RevPAR, GOP)
-- ============================================================================

-- 0. Lista wszystkich widoków analitycznych w schemacie mart
SELECT table_name AS widok_mart
FROM information_schema.views
WHERE table_schema = 'mart'
ORDER BY table_name;

-- 1. Niezależne przeliczenie OCC, ADR, RevPAR z tabel faktów vs widok dzienny
-- (weryfikacja wzorów oraz tożsamości RevPAR = ADR * OCC / 100)
WITH manual_daily AS (
    SELECT
        COALESCE(s.hotel_sk, i.hotel_sk) AS hotel_sk,
        COALESCE(s.date_sk, i.date_sk) AS date_sk,
        COALESCE(s.room_type_sk, i.room_type_sk) AS room_type_sk,
        COALESCE(s.sold, 0) AS sold,
        COALESCE(i.avail, 0) AS avail,
        COALESCE(s.rev, 0) AS rev
    FROM (
        SELECT hotel_sk, stay_date_sk AS date_sk, occupied_room_type_sk AS room_type_sk,
               SUM(room_night_count) AS sold, SUM(room_revenue) AS rev
        FROM mart.fct_room_night
        GROUP BY hotel_sk, stay_date_sk, occupied_room_type_sk
    ) s
    FULL OUTER JOIN (
        SELECT hotel_sk, inventory_date_sk AS date_sk, room_type_sk,
               SUM(available_room_nights) AS avail
        FROM mart.fct_room_inventory
        GROUP BY hotel_sk, inventory_date_sk, room_type_sk
    ) i
      ON s.hotel_sk = i.hotel_sk AND s.date_sk = i.date_sk AND s.room_type_sk = i.room_type_sk
)
SELECT
    COUNT(*) AS porownane_wiersze_ok,
    ROUND(MAX(ABS(v.occ_pct - (100.0 * m.sold / NULLIF(m.avail, 0)))), 6) AS max_roznica_occ,
    ROUND(MAX(ABS(v.adr_pln - (m.rev / NULLIF(m.sold, 0)))), 6) AS max_roznica_adr,
    ROUND(MAX(ABS(v.revpar_pln - (m.rev / NULLIF(m.avail, 0)))), 6) AS max_roznica_revpar,
    ROUND(MAX(ABS(v.revpar_pln - (v.adr_pln * v.occ_pct / 100.0))), 6) AS max_blad_tozsamosci_revpar
FROM mart.vw_us_04_01_kpi_daily v
JOIN manual_daily m
  ON v.hotel_sk = m.hotel_sk AND v.date_sk = m.date_sk AND v.room_type_sk = m.room_type_sk
WHERE v.kpi_quality_status = 'OK';
-- Oczekiwany wynik: wszystkie max_roznica_* = 0.000000

-- 2. Weryfikacja wartości brzegowych i zakresów logicznych KPI
SELECT
    kpi_quality_status,
    COUNT(*) AS liczba_wierszy,
    COUNT(*) FILTER (WHERE occ_pct < 0 OR occ_pct > 100) AS bledne_occ_poza_zakresem,
    COUNT(*) FILTER (WHERE adr_pln < 0 OR revpar_pln < 0) AS ujemne_adr_lub_revpar,
    COUNT(*) FILTER (WHERE kpi_quality_status <> 'OK' AND (occ_pct IS NOT NULL OR adr_pln IS NOT NULL OR revpar_pln IS NOT NULL)) AS wyciek_kpi_przy_bledzie
FROM mart.vw_us_04_01_kpi_daily
GROUP BY kpi_quality_status
ORDER BY kpi_quality_status;
-- Oczekiwany wynik: bledne_occ = 0, ujemne_adr_lub_revpar = 0, wyciek_kpi_przy_bledzie = 0

-- 3. Porównanie widoku miesięcznego (vw_us_04_01_kpi_monthly) z ręczną agregacją SUM
WITH manual_monthly AS (
    SELECT
        hotel_sk,
        DATE_TRUNC('month', full_date)::date AS month_start,
        room_type_sk,
        SUM(sold_room_nights) AS sold,
        SUM(available_room_nights) AS avail,
        SUM(room_revenue_pln) AS rev
    FROM mart.vw_us_04_01_kpi_daily
    WHERE kpi_quality_status = 'OK'
    GROUP BY hotel_sk, DATE_TRUNC('month', full_date)::date, room_type_sk
)
SELECT
    COUNT(*) AS porownane_miesiace,
    ROUND(MAX(ABS(vm.occ_pct - (100.0 * mm.sold / NULLIF(mm.avail, 0)))), 6) AS max_roznica_occ_mies,
    ROUND(MAX(ABS(vm.adr_pln - (mm.rev / NULLIF(mm.sold, 0)))), 6) AS max_roznica_adr_mies,
    ROUND(MAX(ABS(vm.revpar_pln - (mm.rev / NULLIF(mm.avail, 0)))), 6) AS max_roznica_revpar_mies
FROM mart.vw_us_04_01_kpi_monthly vm
JOIN manual_monthly mm
  ON vm.hotel_sk = mm.hotel_sk
 AND vm.month_start = mm.month_start
 AND vm.room_type_sk = mm.room_type_sk
WHERE vm.kpi_quality_status = 'OK';

-- 4. Zestawienie KPI na poziomie CAŁEJ SIECI i POSZCZEGÓLNYCH HOTELI (do porównania z Power BI!)
SELECT
    COALESCE(h.hotel_name, 'WSZYSTKIE HOTELE (RAZEM)') AS hotel,
    SUM(d.sold_room_nights) AS sprzedane_noclegi,
    SUM(d.available_room_nights) AS dostepne_noclegi,
    ROUND(SUM(d.room_revenue_pln), 2) AS przychod_pln,
    ROUND(100.0 * SUM(d.sold_room_nights) / NULLIF(SUM(d.available_room_nights), 0), 2) AS occ_pct,
    ROUND(SUM(d.room_revenue_pln) / NULLIF(SUM(d.sold_room_nights), 0), 2) AS adr_pln,
    ROUND(SUM(d.room_revenue_pln) / NULLIF(SUM(d.available_room_nights), 0), 2) AS revpar_pln
FROM mart.vw_us_04_01_kpi_daily d
JOIN mart.dim_hotel h ON d.hotel_sk = h.hotel_sk
WHERE d.kpi_quality_status = 'OK'
GROUP BY ROLLUP(h.hotel_name)
ORDER BY h.hotel_name NULLS FIRST;