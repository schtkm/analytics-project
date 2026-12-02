# US-04-02 – Wskaźnik anulacji
Okres wyznacza planowana data przyjazdu. Widok udostępnia liczniki według dnia, hotelu i kanału. NO_SHOW należy do mianownika i ma osobny licznik.
```sql
SELECT SUM(cancelled_count) AS anulowane, SUM(reservation_count) AS wszystkie,
       SUM(no_show_count) AS no_show,
       ROUND(100.0 * SUM(cancelled_count) / NULLIF(SUM(reservation_count),0),2) AS cancellation_rate_pct
FROM mart.vw_reservation_cancellation
WHERE planned_arrival_date >= DATE '2026-12-01' AND planned_arrival_date < DATE '2027-01-01';
```
W Power BI zaimportuj widok jako Cancellation. Filtruj po planned_arrival_date, hotel_sk i channel_sk. Miara liczbowa ma format procentowy.
```dax
Cancellation Rate = DIVIDE(SUM('Cancellation'[cancelled_count]), SUM('Cancellation'[reservation_count]))
```
Miara na kartę:
```dax
Cancellation Rate – karta = IF(ISBLANK([Cancellation Rate]), "Brak danych", FORMAT([Cancellation Rate], "0.00%"))
```
