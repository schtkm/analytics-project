# US-06-02 — Raport weryfikacji zgodności przychodów hurtowni ze źródłami danych

* **Zadanie:** US-06-02 | Weryfikacja zgodności przychodów hurtowni ze źródłami danych
* **Data wykonania:** 2026-12-07
* **Środowisko:** PostgreSQL 18 (`hotelgroup_dw`) + warstwa raportowa `mart` / widoki KPI
* **Kryterium jakościowe:** NFR-02 — maksymalne dopuszczalne odchylenie przychodów ≤ **0,1%** (`0,001`)
* **Powiązane zadania:** US-03-04, US-03-05A, US-04-01, US-04-04, R-07

---

## 1. Podsumowanie wyników rekoncyliacji

* **Status weryfikacji zgodności przychodów:** **PASS** (wszystkie warstwy hurtowni mieszczą się w progu NFR-02 ≤ `0,1%`)
* **Zgodność `staging.pms_reservations` → `core.clean_pms_reservations`:** odchylenie **`0,0183%`** (`-54 101,00 PLN`), wynikające z odrzucenia `28` błędnych rekordów przez reguły DQ (US-02-03)
* **Zgodność `core.clean_pms_reservations` → `mart.fct_reservations`:** odchylenie **`0,0000%`** (`0,00 PLN` różnicy dla `140 847` rezerwacji, `295 230 273,00 PLN` przychodu oraz `17 133 616,30 PLN` opłat anulacyjnych)
* **Zgodność `mart.fct_room_night` → `mart.v_gop_monthly` (192 okresy Hotel × Miesiąc):** odchylenie **`0,0000%`** (`0,00 PLN` różnicy, `239 318 868,00 PLN`)
* **Zgodność `mart.fct_room_night` → widok KPI `mart.vw_us_04_01_kpi_daily`:** odchylenie **`0,0000%`** (`0,00 PLN` różnicy, `239 318 868,00 PLN` przy `387 074` sprzedanych noclegach)

---

## 2. Zestawienie liczbowe przepływu przychodów między warstwami

| Etap / Porównywane obiekty | Liczba rekordów / okresów | Przychód źródłowy [PLN] | Przychód docelowy [PLN] | Różnica [PLN] | Odchylenie [%] | Próg NFR-02 | Status |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **1. `staging.pms_reservations` → `core.clean_pms_reservations`** | 140 875 → 140 847 (-28 DQ) | 295 284 374,00 | 295 230 273,00 | -54 101,00 | 0,0183% | ≤ 0,1000% | **PASS** |
| **2a. `core.clean_pms_reservations` → `mart.fct_reservations` (`room_revenue`)** | 140 847 → 140 847 | 295 230 273,00 | 295 230 273,00 | 0,00 | 0,0000% | ≤ 0,1000% | **PASS** |
| **2b. `core.clean_pms_reservations` → `mart.fct_reservations` (`cancellation_fee`)** | 140 847 → 140 847 | 17 133 616,30 | 17 133 616,30 | 0,00 | 0,0000% | ≤ 0,1000% | **PASS** |
| **3. `mart.fct_room_night` → `mart.v_gop_monthly` (Hotel × Miesiąc)** | 192 okresy (0 braków) | 239 318 868,00 | 239 318 868,00 | 0,00 | 0,0000% | ≤ 0,1000% | **PASS** |
| **4. `mart.fct_room_night` → `mart.vw_us_04_01_kpi_daily` (widok KPI)** | 24 048 wierszy (`OK`) | 239 318 868,00 | 239 318 868,00 | 0,00 | 0,0000% | ≤ 0,1000% | **PASS** |

### Dodatkowe wskaźniki finansowe zweryfikowane w `mart.fct_reservations`
* **Łączna wartość prowizji kanałów sprzedaży (`commission_amount`):** `28 339 054,80 PLN`
* **Łączna wartość opłat anulacyjnych (`cancellation_fee`):** `17 133 616,30 PLN`

---

## 3. Wyjaśnienie zidentyfikowanych różnic biznesowych i technicznych

1. **Różnica `staging` → `core` (`-54 101,00 PLN` / `0,0183%`):**
   * W trakcie ładowania oczyszczonego modelu `core.clean_pms_reservations` reguły jakości danych (US-02-03) odfiltrowały `28` niepoprawnych rekordów z tabeli źródłowej `staging.pms_reservations` (`140 875` → `140 847` wierszy). Odchylenie mieści się w dopuszczalnym limicie NFR-02 (`0,0183% ≤ 0,1%`).
2. **Różnica ziarna między `mart.fct_reservations` (`295 230 273,00 PLN`) a `mart.fct_room_night` (`239 318 868,00 PLN`):**
   * Tabela `mart.fct_reservations` przechowuje pełną populację rezerwacji (w tym rezerwacje anulowane / `CANCELLED` oraz `NO_SHOW`, z którymi powiązane są opłaty anulacyjne w wysokości `17 133 616,30 PLN`).
   * Tabela `mart.fct_room_night` oraz oparte na niej widoki `mart.v_gop_monthly` i `mart.vw_us_04_01_kpi_daily` modelują **zrealizowane/aktywne noclegi** (wyłączając rezerwacje anulowane), dzięki czemu pomiędzy `fct_room_night`, `v_gop_monthly` i `vw_us_04_01_kpi_daily` występuje pełna zgodność **`0,00 PLN` różnicy**.

---

## 4. Wykryte niezgodności (defekty)

Nie wykryto żadnych błędów agregacji, duplikacji kwot ani utraty danych przychodowych pomiędzy warstwami hurtowni (`0` defektów).

---

## 5. Dowody wykonania

* Skrypt zapytań rekoncyliacji SQL: `tests/US-06-02_revenue_reconciliation_verification.sql`

### 5.1. Uzgodnienie `staging.pms_reservations` vs `core.clean_pms_reservations`
![Uzgodnienie staging vs core](screenshots/us-06-02/1.png)

### 5.2. Uzgodnienie `core.clean_pms_reservations` vs `mart.fct_reservations` i `mart.fct_room_night`
![Uzgodnienie core vs mart](screenshots/us-06-02/2.png)

### 5.3. Uzgodnienie w przekroju Hotel × Miesiąc (`mart.v_gop_monthly` vs `mart.fct_room_night`)
![Uzgodnienie GOP miesięczny vs fct_room_night](screenshots/us-06-02/3.png)

### 5.4. Uzgodnienie z widokiem raportowym KPI (`mart.vw_us_04_01_kpi_daily`)
![Uzgodnienie widoku KPI daily](screenshots/us-06-02/4.png)
