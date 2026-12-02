CREATE OR REPLACE VIEW mart.vw_reservation_cancellation AS
SELECT d.full_date AS planned_arrival_date, r.hotel_sk, r.channel_sk,
       COUNT(*) AS reservation_count,
       COUNT(*) FILTER (WHERE reservation_status = 'CANCELLED') AS cancelled_count,
       COUNT(*) FILTER (WHERE reservation_status = 'NO_SHOW') AS no_show_count
FROM mart.fct_reservations r
JOIN mart.dim_date d ON d.date_sk = r.arrival_date_sk
WHERE r.arrival_date_sk > 0
GROUP BY d.full_date, r.hotel_sk, r.channel_sk;
