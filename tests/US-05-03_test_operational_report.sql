-- Testy walidacyjne widoków dla US-05-03 (niezależne od widoków US-04-01)
SELECT 'T01_BRAK_TECHNICZNYCH_KODOW_POKOJU' AS test_id,
       CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END AS status,
       COUNT(*) AS wartosc
FROM mart.vw_us_05_03_dim_room_type
WHERE typ_pokoju IN ('STANDARD', 'PREMIUM', 'APARTMENT')

UNION ALL

SELECT 'T02_BRAK_TECHNICZNYCH_KODOW_SEGMENTU',
       CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
       COUNT(*)
FROM mart.vw_us_05_03_dim_segment
WHERE segment_gosci IN ('BUSINESS', 'LEISURE', 'FAMILY')

UNION ALL

SELECT 'T03_ZGODNOSC_PRZYCHODOW_Z_FAKTAMI',
       CASE WHEN (SELECT SUM(przychod_pokoi_pln) FROM mart.vw_us_05_03_fct_room_night)
               = (SELECT SUM(room_revenue) FROM mart.fct_room_night WHERE btrim(currency_code) = 'PLN')
            THEN 'PASS' ELSE 'FAIL' END,
       (SELECT SUM(przychod_pokoi_pln) FROM mart.vw_us_05_03_fct_room_night)::BIGINT

UNION ALL

SELECT 'T04_ZGODNOSC_DOSTEPNOSCI_Z_FAKTAMI',
       CASE WHEN (SELECT SUM(dostepne_pokojonoce) FROM mart.vw_us_05_03_fct_inventory)
               = (SELECT SUM(available_room_nights) FROM mart.fct_room_inventory)
            THEN 'PASS' ELSE 'FAIL' END,
       (SELECT SUM(dostepne_pokojonoce) FROM mart.vw_us_05_03_fct_inventory)::BIGINT

UNION ALL

SELECT 'T05_METADANE_OKRESU_NFR14',
       CASE WHEN COUNT(*) = 1
             AND MIN(min_data_w_modelu) IS NOT NULL
             AND MAX(max_data_w_modelu) IS NOT NULL
            THEN 'PASS' ELSE 'FAIL' END,
       COUNT(*)
FROM mart.vw_us_05_03_metadata

ORDER BY test_id;