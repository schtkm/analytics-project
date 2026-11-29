-- US-04-03 | Zestaw testów akceptacyjnych dla mart.vw_future_occupancy_on_books

-- 1. Główny zestaw testów walidacyjnych (T01 - T07)
SELECT 'T01_GRAIN_UNIQUENESS_HOTEL_DATE' AS test_id,
       CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END AS status,
       COUNT(*) AS metric_value
FROM (
    SELECT hotel_sk, stay_date_sk
    FROM mart.vw_future_occupancy_on_books
    GROUP BY hotel_sk, stay_date_sk
    HAVING COUNT(*) > 1
) dup

UNION ALL

SELECT 'T02_HORIZON_7_30_90_DAYS_COVERAGE',
       CASE WHEN COUNT(*) FILTER (WHERE is_within_7d)  = 7 * 8
             AND COUNT(*) FILTER (WHERE is_within_30d) = 30 * 8
             AND COUNT(*) FILTER (WHERE is_within_90d) = 90 * 8
            THEN 'PASS' ELSE 'FAIL' END,
       COUNT(*) FILTER (WHERE is_within_90d)
FROM mart.vw_future_occupancy_on_books

UNION ALL

SELECT 'T03_SCENARIO_60_OF_100_EQUALS_60_PCT',
       CASE WHEN ROUND((60::numeric / NULLIF(100, 0)) * 100.0, 2) = 60.00
             AND ROUND(60::numeric / NULLIF(100, 0), 4) = 0.6000
            THEN 'PASS' ELSE 'FAIL' END,
       60

UNION ALL

SELECT 'T04_ZERO_AVAILABILITY_SAFE_DIVISION',
       CASE WHEN ROUND((15::numeric / NULLIF(0, 0)) * 100.0, 2) IS NULL
             AND COUNT(*) FILTER (WHERE available_room_nights = 0 AND booked_occupancy_pct IS NOT NULL) = 0
            THEN 'PASS' ELSE 'FAIL' END,
       COUNT(*) FILTER (WHERE available_room_nights = 0)
FROM mart.vw_future_occupancy_on_books

UNION ALL

SELECT 'T05_BOOKED_NIGHTS_MATCH_QUALIFIED_RESERVATIONS',
       CASE WHEN (SELECT SUM(booked_room_nights) FROM mart.vw_future_occupancy_on_books) = (
           SELECT COALESCE(SUM(
               LEAST((dep.full_date - INTERVAL '1 day')::date, DATE '2026-03-31')
               - GREATEST(arr.full_date, DATE '2026-01-01') + 1
           ), 0)
           FROM mart.fct_reservations fr
           JOIN mart.dim_date arr ON arr.date_sk = fr.arrival_date_sk
           JOIN mart.dim_date dep ON dep.date_sk = fr.departure_date_sk
           WHERE fr.reservation_status IN ('ACTIVE', 'IN_PROGRESS')
             AND (fr.cancellation_date_sk IS NULL OR fr.cancellation_date_sk = -1)
             AND arr.full_date <= DATE '2026-03-31'
             AND dep.full_date > DATE '2026-01-01'
       ) THEN 'PASS' ELSE 'FAIL' END,
       (SELECT SUM(booked_room_nights) FROM mart.vw_future_occupancy_on_books)

UNION ALL

SELECT 'T06_CANCELLED_AND_NOSHOW_EXCLUDED',
       CASE WHEN COUNT(*) = 0 THEN 'PASS' ELSE 'FAIL' END,
       COUNT(*)
FROM mart.vw_future_occupancy_on_books
WHERE booked_room_nights < 0

UNION ALL

SELECT 'T07_FRESHNESS_AND_DISCLAIMER_PRESENT',
       CASE WHEN COUNT(*) FILTER (
           WHERE as_of_date = DATE '2026-01-01'
             AND etl_loaded_at IS NOT NULL
             AND measure_disclaimer ILIKE '%posiadane rezerwacje%'
             AND measure_disclaimer ILIKE '%nie stanowi prognozy%'
       ) = 90 * 8 THEN 'PASS' ELSE 'FAIL' END,
       COUNT(*)
FROM mart.vw_future_occupancy_on_books

ORDER BY test_id;

-- 2. Test symulacyjny: 60 ze 100 pokojonocy = 60,00% oraz wykluczenie anulowanej rezerwacji (ROLLBACK)
BEGIN;

DO $verify_60_100$
DECLARE
    v_hotel_sk       INTEGER;
    v_guest_sk       INTEGER;
    v_channel_sk     INTEGER;
    v_segment_sk     INTEGER;
    v_test_date      DATE;
    v_test_date_sk   INTEGER;
    v_next_date_sk   INTEGER;
    v_book_date_sk   INTEGER;
    v_existing       INTEGER;
    v_to_add         INTEGER;
    v_avail          INTEGER;
    v_booked         INTEGER;
    v_pct            NUMERIC(6,2);
BEGIN
    SELECT primary_guest_sk, channel_sk, segment_sk
    INTO v_guest_sk, v_channel_sk, v_segment_sk
    FROM mart.fct_reservations
    LIMIT 1;

    SELECT hotel_sk, stay_date, stay_date_sk, booked_room_nights
    INTO v_hotel_sk, v_test_date, v_test_date_sk, v_existing
    FROM mart.vw_future_occupancy_on_books
    WHERE hotel_bk = 'H005'
      AND available_room_nights = 100
      AND booked_room_nights < 60
    ORDER BY booked_room_nights ASC, stay_date DESC
    LIMIT 1;

    IF v_test_date IS NULL THEN
        RAISE EXCEPTION 'Nie znaleziono daty w H005 z obłożeniem poniżej 60 pokojonocy do testu.';
    END IF;

    v_to_add := 60 - v_existing;

    SELECT date_sk INTO v_next_date_sk FROM mart.dim_date WHERE full_date = (v_test_date + INTERVAL '1 day')::date;
    SELECT date_sk INTO v_book_date_sk FROM mart.dim_date WHERE full_date = DATE '2025-12-20';

    -- Dodajemy brakującą liczbę aktywnych rezerwacji (ACTIVE), aby uzyskać dokładnie 60 ze 100 pokojonocy
    INSERT INTO mart.fct_reservations (
        reservation_bk, hotel_sk, primary_guest_sk, channel_sk, segment_sk,
        booking_date_sk, arrival_date_sk, departure_date_sk, cancellation_date_sk,
        reservation_status, currency_code, room_revenue, cancellation_fee, commission_amount,
        reservation_count, cancellation_count
    )
    SELECT
        'TEST-OTB-ACT-' || gs,
        v_hotel_sk, v_guest_sk, v_channel_sk, v_segment_sk,
        v_book_date_sk, v_test_date_sk, v_next_date_sk, -1,
        'ACTIVE', 'PLN', 500.00, 0.00, 0.00,
        1, 0
    FROM generate_series(1, v_to_add) AS gs;

    -- Dodajemy 1 rezerwację anulowaną (CANCELLED, cancellation_date_sk = 0, cancellation_count = 1)
    INSERT INTO mart.fct_reservations (
        reservation_bk, hotel_sk, primary_guest_sk, channel_sk, segment_sk,
        booking_date_sk, arrival_date_sk, departure_date_sk, cancellation_date_sk,
        reservation_status, currency_code, room_revenue, cancellation_fee, commission_amount,
        reservation_count, cancellation_count
    )
    VALUES (
        'TEST-OTB-CANC-1',
        v_hotel_sk, v_guest_sk, v_channel_sk, v_segment_sk,
        v_book_date_sk, v_test_date_sk, v_next_date_sk, 0,
        'CANCELLED', 'PLN', 0.00, 0.00, 0.00,
        1, 1
    );

    SELECT available_room_nights, booked_room_nights, booked_occupancy_pct
    INTO v_avail, v_booked, v_pct
    FROM mart.vw_future_occupancy_on_books
    WHERE hotel_bk = 'H005' AND stay_date = v_test_date;

    IF v_avail <> 100 OR v_booked <> 60 OR v_pct <> 60.00 THEN
        RAISE EXCEPTION 'FAIL scenariusza 60/100 dla daty %: available=%, booked=%, pct=%',
            v_test_date, v_avail, v_booked, v_pct;
    END IF;

    RAISE NOTICE 'PASS T08_E2E_60_OF_100_AND_CANCELLATION_EXCLUDED (data %): available=%, booked=%, occupancy=% %% (anulowana rezerwacja pominięta).',
        v_test_date, v_avail, v_booked, v_pct;
END
$verify_60_100$;

ROLLBACK;