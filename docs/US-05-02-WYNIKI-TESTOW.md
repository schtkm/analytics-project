# US-05-02 — Wyniki testów raportu Power BI

**Data weryfikacji:** 2026-11-29  
**Środowisko:** Power BI Desktop (test manualny), niezależne przeliczenie w Pythonie na syntetycznym CSV.  
**Obiekt:** `HotelGroup_US-05-02.pbix`.

## 1. Struktura pliku `.pbix`

Archiwum PBIX zostało otwarte i sprawdzone pod kątem integralności struktury. Stwierdzono obecność `DataModel`, strony raportu i definicji wizualizacji:

- 1 fragmentator roku `Kalendarz[Rok]`;
- 2 wykresy kolumnowe (realizacja vs budżet i rok bieżący vs poprzedni);
- 2 karty KPI (realizacja budżetu i zmiana YoY);
- 2 pola tekstowe, z czego 1 jest puste.

Definicja wizualizacji wskazuje na miary `Finanse.Koszty rzeczywiste`, `Finanse.Koszty poprzedni rok`, `Finanse.Budzet kosztow`, `Finanse.Realizacja budzetu %`, `Finanse.Zmiana YoY %`.

**Ograniczenie:** samego silnika Power BI ani jego odświeżania danych nie uruchomiono automatycznie w ramach tej weryfikacji; wynik działania elementów jest udokumentowany na podstawie testów manualnych i przesłanych zrzutów ekranu.

## 2. Kontrola jakości danych wejściowych

| Kontrola | Wynik |
|---|---:|
| Rekordy w CSV | 960 |
| Unikalne hotele | 8 (`H001`–`H008`) |
| Kategorie kosztowe | 4 |
| Miesiące | 30 (2024-01–2026-06) |
| Puste pola | 0 rekordów |
| Duplikaty klucza `(hotel_id, month_id, cost_category)` | 0 |
| Kwoty ujemne | 0 |

## 3. Niezależne przeliczenie KPI

Kwoty zestawiono bezpośrednio z pliku CSV, z dokładnością dziesiętną (`Decimal`).

| Rok | Zakres | Wiersze | Budżet | Koszty rzeczywiste | Realizacja budżetu | Koszty poprzedniego analogicznego okresu | Zmiana YoY |
|---|---|---:|---:|---:|---:|---:|---:|
| 2024 | 01–12.2024 | 384 | 29 016 000,00 | 28 985 141,37 | 99,89% | — | — |
| 2025 | 01–12.2025 | 384 | 29 016 000,00 | 29 104 966,51 | 100,31% | 28 985 141,37 | +0,41% |
| 2026 | 01–06.2026 | 192 | 14 508 000,00 | 14 629 308,73 | 100,84% | 14 479 656,42 | +1,03% |

**Wniosek:** zaokrąglone wyniki dokładnie odpowiadają wartościom pokazanym na przesłanych screenach z Power BI (2024: 99,89% i pusty YoY; 2025: 100,31% i +0,41%; 2026: 100,84% i +1,03%).

Dla roku 2026 po stronie roku poprzedniego uwzględniono tylko **styczeń–czerwiec 2025**, zgodnie z dostępnymi miesiącami 2026.

## 4. Testy manualne — wyniki przekazane przez wykonawcę

| ID | Scenariusz | Oczekiwanie | Zaobserwowany wynik | Ocena |
|---|---|---|---|---|
| T-01 | Wybór 2024 | Wyświetlenie danych 2024 i poprawnych wartości finansowych | Budżet 99,89%; YoY pusty z powodu braku 2023; 12 miesięcy | PASS |
| T-02 | Wybór 2025 | Porównanie 2025/2024, aktualizacja KPI i wykresów | Budżet 100,31%; YoY +0,41%; 12 miesięcy | PASS |
| T-03 | Wybór 2026 | Porównanie 2026/2025 dla okresu I–VI | Budżet 100,84%; YoY +1,03%; 6 miesięcy | PASS |
| T-04 | Kolorowanie KPI budżetu | Zielony dla ≤100%; czerwony dla >100% | Zielony dla 2024; czerwony dla 2025 i 2026 | PASS |
| T-05 | Kolorowanie KPI YoY | Wzrost kosztów na czerwono | +0,41% i +1,03% pokazane na czerwono | PASS |
| T-06 | Rozróżnienie serii danych | Osobne kolory i podpisy | Granatowe słupki bieżących kosztów, szare słupki odniesienia | PASS |
| T-07 | Wybór tylko jednego roku | Jeden aktywny rok w fragmentatorze | Wykonawca przetestował 2024, 2025 i 2026 | PASS (manualny) |

**Nie wykonano:** automatycznych testów DAX w silniku Analysis Services, testów odświeżania danych na drugim komputerze ani testu integracji z docelowym PostgreSQL `mart`.

## 5. Zastrzeżenia i status

- Testy i kwoty dotyczą **syntetycznego zbioru danych**, a nie danych operacyjnych sieci hoteli.
- Format wyświetlania waluty ustawiono jako PLN, lecz CSV nie zawiera jawnego kodu waluty. Ta kwestia podlega uzgodnieniu ze słownikiem US-03-07.
- Model `.pbix` jest przechowywany w formacie binarnym/compressed; struktura stron i elementów została zweryfikowana, lecz odczyt każdego źródła M/miary DAX ze środka `DataModel` nie został niezależnie wykonany.
- Elementy kosmetyczne: jedno puste pole tekstowe i zbyt duża druga linia nagłówka; nie blokują działania analiz.

**Wynik końcowy:** pozytywna weryfikacja funkcjonalna na danych syntetycznych; raport gotowy do przeglądu w Pull Requeście, z opisanymi ograniczeniami integracyjnymi.
