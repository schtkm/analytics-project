DO $test$
BEGIN
 IF EXISTS (SELECT reservation_bk FROM mart.fct_reservations GROUP BY reservation_bk HAVING COUNT(*) > 1 OR reservation_bk IS NULL) THEN
   RAISE EXCEPTION 'Nieunikalne lub puste reservation_bk';
 END IF;
 IF EXISTS (SELECT 1 FROM mart.fct_reservations r LEFT JOIN mart.dim_date d ON r.arrival_date_sk = d.date_sk WHERE d.full_date IS NULL OR r.arrival_date_sk <= 0) THEN
   RAISE EXCEPTION 'Brak planowanej daty przyjazdu';
 END IF;
 IF (SELECT COUNT(*) FROM mart.fct_reservations) <> (SELECT COALESCE(SUM(reservation_count),0) FROM mart.vw_reservation_cancellation) THEN
   RAISE EXCEPTION 'Niezgodna liczba rezerwacji';
 END IF;
END
$test$;
