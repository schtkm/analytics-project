# US-04-03 – Analiza przyszłego obłożenia z aktualnych rezerwacji (`mart.vw_future_occupancy_on_books`)

## 1. Definicja biznesowa i cel miary
Widok `mart.vw_future_occupancy_on_books` udostępnia wskaźnik **obłożenia z posiadanych rezerwacji (*On The Books Occupancy*)** dla każdego hotelu i przyszłej daty pobytu w horyzontach **7, 30 i 90 dni**.

$$\text{Booked Occupancy (\%)} = \frac{\text{Zarezerwowane pokojonoce}}{\text{Dostępne pokojonoce}} \times 100\%$$

> **Zastrzeżenie merytoryczne (`NFR-14`):** Miara odzwierciedla wyłącznie **posiadane rezerwacje (*On The Books*)** zarejestrowane w systemie na moment aktualności danych (`as_of_date = 2026-01-01`). Nie stanowi prognozy przyszłej sprzedaży ani modelu predykcyjnego ML (`R-14`).

## 2. Uzgodnione reguły biznesowe
1. **Moment aktualności danych (`as_of_date`):**
   * Operacyjna data odcięcia ekstrakcji PMS: **`2026-01-01`** (dzień zakończenia pobytów historycznych `Zakończona` / `No-Show` oraz otwarcia księgi przyszłych pobytów `W trakcie` i `Oczekująca`).
   * Znacznik techniczny ładowania hurtowni: `etl_loaded_at` pobierany z `core.etl_runs`.
2. **Granice horyzontów analizy (od `2026-01-01` włącznie):**
   * **7 dni (`is_within_7d = TRUE`):** `2026-01-01` – `2026-01-07` (`days_ahead` `0..6`).
   * **30 dni (`is_within_30d = TRUE`):** `2026-01-01` – `2026-01-30` (`days_ahead` `0..29`).
   * **90 dni (`is_within_90d = TRUE`):** `2026-01-01` – `2026-03-31` (`days_ahead` `0..89`).
3. **Kwalifikowane statusy rezerwacji (`mart.fct_reservations`):**
   * **Uwzględniane:** `ACTIVE` (odpowiednik `Oczekująca` w `core` — potwierdzone rezerwacje przyszłe) oraz `IN_PROGRESS` (odpowiednik `W trakcie` w `core` — goście zameldowani w trakcie pobytu; liczone są wyłącznie noce od `as_of_date` do `departure_date - 1 day`).
   * **Wykluczane:** `CANCELLED` (`Anulowana`) oraz `NO_SHOW` (`No-Show`) — nie podnoszą obłożenia.
4. **Mianownik i obsługa zerowej dostępności (`NFR-08`):**
   * Mianownik `available_room_nights` pochodzi z `mart.fct_room_inventory` (`US-03-05B`) i wyłącza pokoje *Out of Order*.
   * W przypadku gdy dla danego hotelu i daty `available_room_nights = 0`, dzielenie jest zabezpieczone funkcją `NULLIF(available_room_nights, 0)` (wynik `NULL` bez błędu dzielenia przez zero).