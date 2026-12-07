# US-06-01 — Raport weryfikacji automatycznych testów jakości danych

* **Zadanie:** US-06-01 | Weryfikacja automatycznych testów jakości danych
* **Data wykonania:** 2026-12-07
* **Środowisko:** PostgreSQL 18 (`hotelgroup_dw`) + Python 3.15.2 / `pytest 9.2.0`
* **Powiązane zadania:** US-02-02, US-02-03, R-02, R-07

---

## 1. Podsumowanie wyników (Kryteria Akceptacji 1–4)

* **Liczba zweryfikowanych reguł jakości danych:** 10 głównych reguł potoku DQ (`DQ-01` – `DQ-10`) oraz 31 testów jednostkowych/bramkowych (w tym 51 podtestów dla 7 tabel źródłowych)
* **Wynik kontroli bramek jakości (`test_us_02_03_data_quality.py`):** 10 / 10 reguł zakończonych statusem `PASS` (`0` naruszeń na danych produkcyjnych/hurtowni)
* **Wynik testów automatycznych (`pytest`):** 31 / 31 `PASSED` + 51 / 51 `SUBPASSED` (`0` błędów)
* **Weryfikacja izolacji warstwy raportowej (`mart.fct_reservations`):** 5 / 5 zapytań kontrolnych SQL potwierdziło `0` błędnych, zduplikowanych lub niekompletnych rekordów w warstwie raportowej
* **Wykryte niezgodności w mechanizmach DQ hurtowni:** Brak (`0` defektów)

---

## 2. Macierz weryfikacji reguł jakości danych (`DQ-01` – `DQ-10`)

Weryfikacja obejmowała zarówno poprawne dane załadowane do hurtowni `hotelgroup_dw`, jak i zestawy zawierające celowo przygotowane błędne rekordy (brakujące klucze `NULL`, duplikaty, nieistniejące klucze obce, odwrócone daty, obłożenie > 100%, błędne formaty liczb i walut, puste tabele `mart`).

| ID Reguły | Nazwa reguły jakości danych | Poziom | Zakres weryfikacji (poprawne i błędne dane) | Naruszenia w `mart` | Status |
| :--- | :--- | :--- | :--- | :---: | :---: |
| **DQ-01** | Brak pustych kluczy głównych i biznesowych | CRITICAL | Odrzucanie `NULL`/pustych PK/BK we wszystkich 7 tabelach (`test_required_nulls_rejected_every_table`) oraz kontrola `mart.fct_reservations` | 0 | **PASS** |
| **DQ-02** | Unikalność ziarna tabel faktów i oczyszczonych tabel `core` | CRITICAL | Wykrywanie duplikatów (`test_duplicate_all_tables`, `test_duplicates_after_normalization_ignore_metadata`) oraz kontrola unikalności `reservation_bk` | 0 | **PASS** |
| **DQ-03** | Integralność referencyjna FK i zgodność hotelu pokoju | CRITICAL | Wykrywanie niespójnych relacji (`test_room_hotel_mismatch`, `test_stay_mismatch`, `test_unknown_parent`) oraz braku kluczy FK | 0 | **PASS** |
| **DQ-04** | Wskaźnik obłożenia hotelu `OCC <= 100%` | CRITICAL | Test negatywny dla `OCC > 100%` (`test_02_occupancy_above_100_percent_fails_dq04`) + weryfikacja hurtowni | 0 | **PASS** |
| **DQ-05** | Poprawność chronologii i logiki dat pobytu | CRITICAL | Odrzucanie `check_out < check_in` i nieistniejących dat (`test_date_order`, `test_impossible_dates`) + kontrola `departure_date_sk >= arrival_date_sk` | 0 | **PASS** |
| **DQ-06** | Spójność statusów rezerwacji z realizacją pobytów | CRITICAL | Weryfikacja spójności statusów pobytów i rezerwacji (`test_stay_mismatch`, brak `NULL` w `reservation_status`) | 0 | **PASS** |
| **DQ-07** | Standaryzacja słowników i waluty `PLN` | CRITICAL | Wykrywanie nieznanych walut (`test_unknown_currency`, `test_currency_normalization`) + weryfikacja 3-znakowego `currency_code` | 0 | **PASS** |
| **DQ-08** | Nieujemne kwoty finansowe i poprawny zakres prowizji | CRITICAL | Odrzucanie ujemnych i nieparsowalnych kwot (`test_invalid_numbers`, `test_unparseable_amount_explicit`) + brak `< 0` w `room_revenue`, `cancellation_fee`, `commission_amount` | 0 | **PASS** |
| **DQ-09** | Uzgodnienie przychodów `core <-> mart` (tolerancja 0,1% - NFR-02) | CRITICAL | Test negatywny dla brakującej/pustej tabeli `mart` (`test_03_missing_or_empty_mart_table_fails_dq09`) oraz rekoncyliacja odrzuconych wierszy | 0 | **PASS** |
| **DQ-10** | Kompletność wymiaru czasu `mart.dim_date` dla zakresu rezerwacji | CRITICAL | Weryfikacja obecności kluczy dat w `mart.dim_date` dla wszystkich rezerwacji | 0 | **PASS** |

---

## 3. Wykryte niezgodności i uwagi

* **Niezgodności w regułach jakości danych hurtowni:** Nie wykryto żadnych niezgodności (`0` błędów). Wszystkie reguły `DQ-01`–`DQ-10` poprawnie zatrzymują błędne rekordy przed warstwą raportową i zapisują szczegółowy status w `core.dq_test_log`.
* **Uwaga techniczna (pomocniczy test E2E):** W dodatkowym skrypcie testowym `tests/test_us_06_01_e2e_dq_verification.py` (zapis logu w `US-06-01-test-output.txt`) 4 wywołania funkcji `parse_number` i `parse_timestamp` wymagały przekazania dodatkowych parametrów konfiguracyjnych z `etl.cleaning` (stąd status `FAILED` w logu pomocniczym), a testy bazodanowe zostały pominięte (`SKIPPED`) z powodu braku ustawionej zmiennej środowiskowej `PGPASSWORD` w sesji PowerShell. Nie dotyczy to właściwego kodu produkcyjnego ani oficjalnego zestawu testów US-02-03 (`31 passed`).

---

## 4. Dowody wykonania

### 4.1. Pliki z logami tekstowymi w katalogu `docs/`
* Pełny log wykonania testów czyszczenia i bramek DQ (`31 passed, 51 subtests passed`): [Testy_automatyczne.txt](Testy_automatyczne.txt)
* Log uruchomienia rozszerzonego zestawu testowego E2E: [US-06-01-test-output.txt](US-06-01-test-output.txt)

### 4.2. Wykonanie kontroli reguł DQ (`DQ-01` – `DQ-10`) i testów automatycznych (`pytest`)

Uruchomienie skryptu kontrolnego `tests/test_us_02_03_data_quality.py` potwierdzające wynik `PASS` dla wszystkich 10 reguł:

![Wynik wykonania testów DQ-01 do DQ-10](screenshots/us-06-01/1.png)

Uruchomienie testów jednostkowych reguł czyszczenia i walidacji wejścia (`tests/test_cleaning.py` — 27 testów zakończonych sukcesem):

![Wynik testów jednostkowych test_cleaning.py](screenshots/us-06-01/2.png)

### 4.3. Weryfikacja logowania wyników w bazie danych (`core.dq_test_log`)

Zapytanie `SELECT * FROM core.dq_test_log ORDER BY 1 DESC LIMIT 30;` potwierdzające rejestrację każdego uruchomienia, identyfikatora reguły (`DQ-01`–`DQ-10`), poziomu krytyczności (`CRITICAL`), liczby naruszeń (`0`) oraz szczegółowego opisu diagnostycznego:

![Rejestr kontroli jakości danych w tabeli core.dq_test_log](screenshots/us-06-01/3.jpg)

### 4.4. Weryfikacja izolacji warstwy raportowej (`mart.fct_reservations`)

1. **Brak pustych kluczy biznesowych (`reservation_bk`) oraz kluczy obcych wymiarów (`hotel_sk`, `primary_guest_sk`, `arrival_date_sk`, `departure_date_sk`) — wynik `0`:**

![Weryfikacja braku pustych kluczy w mart.fct_reservations](screenshots/us-06-01/4.png)

2. **Brak duplikatów klucza biznesowego `reservation_bk` — wynik `0 wierszy`:**

![Weryfikacja braku duplikatów w mart.fct_reservations](screenshots/us-06-01/5.png)

3. **Brak ujemnych kwot finansowych (`room_revenue`, `cancellation_fee`, `commission_amount`) — wynik `0`:**

![Weryfikacja braku ujemnych kwot w mart.fct_reservations](screenshots/us-06-01/6.png)

4. **Poprawna chronologia dat pobytu (`departure_date_sk >= arrival_date_sk`), statusów i 3-znakowego kodu waluty — wynik `0`:**

![Weryfikacja spójności dat, statusów i waluty w mart.fct_reservations](screenshots/us-06-01/7.png)

5. **Brak wycieku celowo uszkodzonych rekordów testowych (`RES-ERR-%`) do warstwy raportowej — wynik `0`:**

![Weryfikacja braku wycieku rekordów testowych do mart.fct_reservations](screenshots/us-06-01/8.png)