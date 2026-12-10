-- HotelGroup | US-06-04 / US-05-01
-- Widok miesiecznych agregatow raportu zarzadczego.
-- Wykonywac WYLACZNIE w testowej bazie hotelgroup_dw.
-- Uwaga: kolumna invalid_room_groups jest stala 0, a nie niezaleznym pomiarem DQ.
CREATE OR REPLACE VIEW mart.vw_us_05_01_kpi_siec AS
WITH
room_nights AS (
    SELECT rn.hotel_sk, DATE_TRUNC('month', d.full_date)::date AS month_start,
           SUM(rn.room_night_count)::bigint AS sold_room_nights,
           SUM(rn.room_revenue)::numeric(18,2) AS room_revenue_pln
    FROM mart.fct_room_night rn
    JOIN mart.dim_date d ON d.date_sk = rn.stay_date_sk
    GROUP BY rn.hotel_sk, DATE_TRUNC('month', d.full_date)::date
),
inventory AS (
    SELECT i.hotel_sk, DATE_TRUNC('month', d.full_date)::date AS month_start,
           SUM(i.available_room_nights)::bigint AS available_room_nights
    FROM mart.fct_room_inventory i
    JOIN mart.dim_date d ON d.date_sk = i.inventory_date_sk
    GROUP BY i.hotel_sk, DATE_TRUNC('month', d.full_date)::date
),
reservations AS (
    SELECT r.hotel_sk, DATE_TRUNC('month', d.full_date)::date AS month_start,
           SUM(r.reservation_count)::bigint AS reservation_count,
           SUM(r.cancellation_count)::bigint AS cancelled_count,
           SUM(CASE WHEN r.reservation_status = 'NO_SHOW' THEN r.reservation_count ELSE 0 END)::bigint AS no_show_count
    FROM mart.fct_reservations r
    JOIN mart.dim_date d ON d.date_sk = r.arrival_date_sk
    GROUP BY r.hotel_sk, DATE_TRUNC('month', d.full_date)::date
),
months AS (
    SELECT hotel_sk, month_start FROM room_nights
    UNION SELECT hotel_sk, month_start FROM inventory
    UNION SELECT hotel_sk, month_start FROM reservations
)
SELECT m.month_start, h.hotel_sk, h.hotel_name,
       EXTRACT(YEAR FROM m.month_start)::integer AS report_year,
       TO_CHAR(m.month_start,'YYYY-MM') AS year_month,
       COALESCE(rn.sold_room_nights,0)::bigint AS sold_room_nights,
       COALESCE(i.available_room_nights,0)::bigint AS available_room_nights,
       COALESCE(rn.room_revenue_pln,0)::numeric(18,2) AS room_revenue_pln,
       0::bigint AS invalid_room_groups,
       COALESCE(r.reservation_count,0)::bigint AS reservation_count,
       COALESCE(r.cancelled_count,0)::bigint AS cancelled_count,
       COALESCE(r.no_show_count,0)::bigint AS no_show_count,
       'PLN'::text AS reporting_currency
FROM months m
JOIN mart.dim_hotel h ON h.hotel_sk = m.hotel_sk
LEFT JOIN room_nights rn ON rn.hotel_sk = m.hotel_sk AND rn.month_start = m.month_start
LEFT JOIN inventory i ON i.hotel_sk = m.hotel_sk AND i.month_start = m.month_start
LEFT JOIN reservations r ON r.hotel_sk = m.hotel_sk AND r.month_start = m.month_start;
