# US-06-03 — Raport testowania poprawności wskaźników KPI hotelarskich

* **Zadanie:** US-06-03 | Testowanie poprawności wskaźników KPI hotelarskich
* **Data wykonania:** 2026-12-08
* **Środowisko:** PostgreSQL 18 (`hotelgroup_dw`) — widoki `mart.vw_us_04_01_kpi_daily`, `mart.vw_us_04_01_kpi_monthly`, `mart.v_gop_monthly`
* **Powiązane zadania:** US-04-01, US-04-04, US-05-02, US-06-02

---

## 1. Podsumowanie wyników weryfikacji

* **Status weryfikacji wskaźników KPI:** **PASS** (`0` wykrytych błędów obliczeniowych lub agregacyjnych)
* **Weryfikacja wzorów na poziomie dziennym (`mart.vw_us_04_01_kpi_daily`):** przetestowano `24 048` wierszy — maksymalne odchylenie względem ręcznych obliczeń z tabel faktów wyniosło **`0,000000`** dla OCC, ADR, RevPAR oraz tożsamości $\text{RevPAR} = \text{ADR} \times \frac{\text{OCC}}{100}$
* **Weryfikacja agregacji miesięcznej i multi-hotel (`mart.vw_us_04_01_kpi_monthly`):** przetestowano `792` agregaty (`Hotel × Miesiąc × Typ pokoju`) — maksymalne odchylenie wyniosło **`0,000000`**, potwierdzając liczenie KPI z ilorazu sum miar bazowych ($\frac{\sum \text{Licznik}}{\sum \text{Mianownik}}$), a nie ze średniej arytmetycznej (`AVG`)
* **Weryfikacja wartości brzegowych i zakresów:** `0` rekordów z OCC poza zakresem `0%–100%`, `0` rekordów z ujemnym ADR lub RevPAR, `100%` wierszy (`24 048`) ze statusem jakości `OK`
* **Wykryte niezgodności (defekty):** Brak (`0` defektów)

---

## 2. Macierz weryfikacji wzorów i reguł obliczeniowych KPI

| Wskaźnik / Reguła | Wzór weryfikacyjny | Liczba sprawdzonych rekordów | Maksymalne odchylenie | Status |
| :--- | :--- | :---: | :---: | :---: |
| **OCC (Occupancy)** — widok dzienny | $\frac{\text{sold\_room\_nights}}{\text{available\_room\_nights}} \times 100\%$ | 24 048 wierszy | `0,000000` | **PASS** |
| **ADR (Average Daily Rate)** — widok dzienny | $\frac{\text{room\_revenue\_pln}}{\text{sold\_room\_nights}}$ | 24 048 wierszy | `0,000000` | **PASS** |
| **RevPAR** — widok dzienny | $\frac{\text{room\_revenue\_pln}}{\text{available\_room\_nights}}$ | 24 048 wierszy | `0,000000` | **PASS** |
| **Tożsamość RevPAR** | $\text{RevPAR} = \text{ADR} \times \frac{\text{OCC}}{100}$ | 24 048 wierszy | `0,000000` | **PASS** |
| **OCC / ADR / RevPAR** — widok miesięczny | Agregacja $\frac{\sum \text{Licznik}}{\sum \text{Mianownik}}$ (`Hotel × Miesiąc × Typ pokoju`) | 792 agregaty | `0,000000` | **PASS** |
| **Kontrola zakresów logicznych i `NULL`** | $0 \le \text{OCC} \le 100$, $\text{ADR} \ge 0$, $\text{RevPAR} \ge 0$, brak wycieku dla statusu `<> OK` | 24 048 wierszy | `0` naruszeń | **PASS** |

---

## 3. Zestawienie wskaźników KPI dla sieci HotelGroup i poszczególnych hoteli

Poniższa tabela przedstawia zweryfikowane wartości miar bazowych oraz wskaźników KPI obliczone z ilorazu sum (`SUM`), stanowiące punkt odniesienia dla warstwy raportowej Power BI (`HotelGroup_US-05-02.pbix`):

| Hotel | Sprzedane noclegi | Dostępne noclegi | Przychód pokojowy [PLN] | OCC [%] | ADR [PLN] | RevPAR [PLN] |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **WSZYSTKIE HOTELE (RAZEM)** | **387 074** | **1 242 480** | **239 318 868,00** | **31,15%** | **618,28** | **192,61** |
| HotelGroup Gdańsk | 45 148 | 150 300 | 27 776 000,00 | 30,04% | 615,22 | 184,80 |
| HotelGroup Karpacz | 30 034 | 100 200 | 16 171 470,00 | 29,97% | 538,44 | 161,39 |
| HotelGroup Kraków | 57 781 | 180 360 | 26 394 825,00 | 32,04% | 456,81 | 146,35 |
| HotelGroup Poznań | 32 477 | 100 200 | 13 700 160,00 | 32,41% | 421,84 | 136,73 |
| HotelGroup Sopot | 60 074 | 200 400 | 57 092 640,00 | 29,98% | 950,37 | 284,89 |
| HotelGroup Warszawa | 80 739 | 250 500 | 50 203 800,00 | 32,23% | 621,80 | 200,41 |
| HotelGroup Wrocław | 38 693 | 120 240 | 16 078 848,00 | 32,18% | 415,55 | 133,72 |
| HotelGroup Zakopane | 42 128 | 140 280 | 31 901 125,00 | 30,03% | 757,24 | 227,41 |

*(Uwaga metodologiczna: średnia arytmetyczna `AVG` ze wskaźników 8 hoteli dałaby błędny wynik `OCC = 31,11%`, `ADR = 597,17 PLN` oraz `RevPAR = 184,52 PLN`. Poprawna agregacja sieciowa z ilorazu sum daje `OCC = 31,15%`, `ADR = 618,28 PLN` oraz `RevPAR = 192,61 PLN`.)*

---

## 4. Wykryte niezgodności (defekty)

Nie wykryto żadnych błędów obliczeniowych, błędów dzielenia przez zero ani nieprawidłowych agregacji w widokach KPI (`0` defektów).

---

## 5. Dowody wykonania

* Skrypt zapytań weryfikacyjnych SQL: `tests/US-06-03_kpi_verification.sql`

### 5.1. Identyfikacja widoków analitycznych w schemacie `mart`
![Lista widoków w schemacie mart](screenshots/us-06-03/1.png)

### 5.2. Niezależne przeliczenie OCC, ADR, RevPAR i tożsamości RevPAR na poziomie dziennym (`24 048` wierszy)
![Weryfikacja wzorów KPI na poziomie dziennym](screenshots/us-06-03/2.png)

### 5.3. Kontrola wartości brzegowych, zakresów logicznych i statusu jakości KPI
![Kontrola zakresów logicznych i wartości brzegowych KPI](screenshots/us-06-03/3.png)

### 5.4. Weryfikacja agregacji miesięcznej (`mart.vw_us_04_01_kpi_monthly` — `792` agregaty)
![Weryfikacja agregacji miesięcznej KPI](screenshots/us-06-03/4.png)

### 5.5. Zestawienie KPI dla całej sieci HotelGroup oraz 8 hoteli (`ROLLUP`)
![Zestawienie KPI dla całej sieci i hoteli](screenshots/us-06-03/5.png)