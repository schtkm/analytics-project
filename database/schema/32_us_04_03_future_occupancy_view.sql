-- US-04-03 | Widok analityczny przyszłego obłożenia z posiadanych rezerwacji (On The Books)
-- Ziarno widoku: 1 rekord = 1 hotel × 1 przyszła data pobytu (hotel_sk, stay_date_sk) w horyzoncie 90 dni.
-- Definicja: Zarezerwowane pokojonoce / dostępne pokojonoce (z wyłączeniem Out of Order).
-- Uwaga biznesowa (NFR-14): Miara prezentuje posiadane rezerwacje (On The Books), nie prognozę sprzedaży ML.

BEGIN;

DO $preflight$
BEGIN
    IF current_database() <> 'hotelgroup_dw' THEN
        RAISE EXCEPTION 'Oczekiwano bazy hotelgroup_dw, otrzymano %.', current_database();
    END IF;

    IF to_regclass('mart.fct_room_inventory') IS NULL
       OR to_regclass('mart.fct_reservations') IS NULL
       OR to_regclass('mart.dim_hotel') IS NULL
       OR to_regclass('mart.dim_date') IS NULL THEN
        RAISE EXCEPTION 'Brak wymaganych tabel w schemacie mart (fct_room_inventory, fct_reservations, dim_hotel, dim_date).';
    END IF;
END
$preflight$;

CREATE OR REPLACE VIEW mart.vw_future_occupancy_on_books AS
WITH params AS (
    SELECT
        DATE '2026-01-01' AS as_of_date,
        COALESCE(
            (SELECT MAX(finished_at) FROM core.etl_runs WHERE status = 'SUCCESS'),
            (SELECT MAX(finished_at) FROM core.etl_runs)
        ) AS etl_loaded_at
),
inventory_daily AS (
    SELECT
        fi.hotel_sk,
        fi.inventory_date_sk AS stay_date_sk,
        dd.full_date         AS stay_date,
        SUM(fi.total_room_nights)::integer        AS total_room_nights,
        SUM(fi.out_of_order_room_nights)::integer AS out_of_order_room_nights,
        SUM(fi.available_room_nights)::integer    AS available_room_nights
    FROM mart.fct_room_inventory fi
    JOIN mart.dim_date dd ON dd.date_sk = fi.inventory_date_sk
    CROSS JOIN params p
    WHERE dd.full_date BETWEEN p.as_of_date AND (p.as_of_date + INTERVAL '89 days')::date
    GROUP BY fi.hotel_sk, fi.inventory_date_sk, dd.full_date
),
booked_daily AS (
    SELECT
        fr.hotel_sk,
        sd.date_sk AS stay_date_sk,
        SUM(fr.reservation_count)::integer AS booked_room_nights
    FROM mart.fct_reservations fr
    JOIN mart.dim_date arr ON arr.date_sk = fr.arrival_date_sk
    JOIN mart.dim_date dep ON dep.date_sk = fr.departure_date_sk
    CROSS JOIN params p
    CROSS JOIN LATERAL generate_series(
        GREATEST(arr.full_date, p.as_of_date),
        LEAST((dep.full_date - INTERVAL '1 day')::date, (p.as_of_date + INTERVAL '89 days')::date),
        INTERVAL '1 day'
    ) AS gs(stay_dt)
    JOIN mart.dim_date sd ON sd.full_date = gs.stay_dt::date
    WHERE fr.reservation_status IN ('ACTIVE', 'IN_PROGRESS')
      AND (fr.cancellation_date_sk IS NULL OR fr.cancellation_date_sk = -1)
      AND arr.full_date <= (p.as_of_date + INTERVAL '89 days')::date
      AND dep.full_date > p.as_of_date
    GROUP BY fr.hotel_sk, sd.date_sk
)
SELECT
    inv.stay_date_sk,
    inv.stay_date,
    dd.day_of_week_name,
    dd.is_weekend,
    (inv.stay_date - p.as_of_date)::integer AS days_ahead,
    (inv.stay_date <= (p.as_of_date + INTERVAL '6 days')::date)  AS is_within_7d,
    (inv.stay_date <= (p.as_of_date + INTERVAL '29 days')::date) AS is_within_30d,
    (inv.stay_date <= (p.as_of_date + INTERVAL '89 days')::date) AS is_within_90d,
    CASE
        WHEN inv.stay_date <= (p.as_of_date + INTERVAL '6 days')::date  THEN '1-7 dni'
        WHEN inv.stay_date <= (p.as_of_date + INTERVAL '29 days')::date THEN '8-30 dni'
        ELSE '31-90 dni'
    END AS horizon_bucket,
    inv.hotel_sk,
    dh.hotel_bk,
    dh.hotel_name,
    dh.city_name,
    dh.region_name,
    inv.total_room_nights,
    inv.out_of_order_room_nights,
    inv.available_room_nights,
    COALESCE(bk.booked_room_nights, 0)::integer AS booked_room_nights,
    GREATEST(inv.available_room_nights - COALESCE(bk.booked_room_nights, 0), 0)::integer AS remaining_available_room_nights,
    GREATEST(COALESCE(bk.booked_room_nights, 0) - inv.available_room_nights, 0)::integer AS overbooked_room_nights,
    (COALESCE(bk.booked_room_nights, 0) > inv.available_room_nights) AS is_overbooked,
    ROUND(
        COALESCE(bk.booked_room_nights, 0)::numeric / NULLIF(inv.available_room_nights, 0),
        4
    ) AS booked_occupancy_ratio,
    ROUND(
        (COALESCE(bk.booked_room_nights, 0)::numeric / NULLIF(inv.available_room_nights, 0)) * 100.0,
        2
    ) AS booked_occupancy_pct,
    p.as_of_date,
    p.etl_loaded_at,
    'Obłożenie z posiadanych rezerwacji (On The Books)'::text AS measure_name,
    'Posiadane rezerwacje (On The Books) na moment aktualności danych — nie stanowi prognozy przyszłej sprzedaży.'::text AS measure_disclaimer
FROM inventory_daily inv
JOIN mart.dim_hotel dh ON dh.hotel_sk = inv.hotel_sk
JOIN mart.dim_date dd  ON dd.date_sk = inv.stay_date_sk
CROSS JOIN params p
LEFT JOIN booked_daily bk
       ON bk.hotel_sk = inv.hotel_sk
      AND bk.stay_date_sk = inv.stay_date_sk;

COMMENT ON VIEW mart.vw_future_occupancy_on_books IS
    'US-04-03: Analiza przyszłego obłożenia z posiadanych rezerwacji (On The Books) na horyzonty 7, 30 i 90 dni od momentu aktualności 2026-01-01. Nie stanowi prognozy przyszłej sprzedaży.';

COMMIT;