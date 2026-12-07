-- ============================================================================
-- US-06-01 | Weryfikacja logowania błędów DQ i izolacji warstwy raportowej (mart)
-- ============================================================================

-- 1. Sprawdzenie zarejestrowanych testów i naruszeń jakości danych (schemat core)
SELECT *
FROM core.dq_test_log
ORDER BY 1 DESC
LIMIT 30;

-- 2. Weryfikacja braku pustych kluczy biznesowych i obcych w warstwie raportowej
SELECT
    COUNT(*) AS rekordy_z_brakujacymi_kluczami
FROM mart.fct_reservations
WHERE reservation_bk IS NULL
   OR TRIM(reservation_bk) = ''
   OR hotel_sk IS NULL
   OR primary_guest_sk IS NULL
   OR arrival_date_sk IS NULL
   OR departure_date_sk IS NULL;
-- Oczekiwany wynik: rekordy_z_brakujacymi_kluczami = 0

-- 3. Weryfikacja braku duplikatów klucza biznesowego w warstwie raportowej
SELECT
    reservation_bk,
    COUNT(*) AS liczba_wystapien
FROM mart.fct_reservations
GROUP BY reservation_bk
HAVING COUNT(*) > 1;
-- Oczekiwany wynik: 0 wierszy

-- 4. Weryfikacja braku ujemnych kwot (przychód, opłata anulacyjna, prowizja)
SELECT
    COUNT(*) AS rekordy_z_ujemnymi_kwotami
FROM mart.fct_reservations
WHERE room_revenue < 0
   OR cancellation_fee < 0
   OR commission_amount < 0;
-- Oczekiwany wynik: rekordy_z_ujemnymi_kwotami = 0

-- 5. Weryfikacja spójności chronologicznej dat (wyjazd przed przyjazdem)
-- oraz poprawności kodu waluty i statusu rezerwacji
SELECT
    COUNT(*) AS rekordy_niespojne_logicznie
FROM mart.fct_reservations
WHERE (arrival_date_sk > 0 AND departure_date_sk > 0 AND departure_date_sk < arrival_date_sk)
   OR reservation_status IS NULL
   OR currency_code IS NULL
   OR LENGTH(TRIM(currency_code)) <> 3;
-- Oczekiwany wynik: rekordy_niespojne_logicznie = 0

-- 6. Weryfikacja, że celowo uszkodzone rekordy testowe (prefiks RES-ERR-%)
-- nie trafiły bez kontroli do warstwy raportowej
SELECT
    COUNT(*) AS wyciek_rekordow_testowych_do_mart
FROM mart.fct_reservations
WHERE reservation_bk LIKE 'RES-ERR-%';
-- Oczekiwany wynik: wyciek_rekordow_testowych_do_mart = 0