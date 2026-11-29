# US-05-02 — Wizualizacja porównań YoY i realizacji budżetu

**Projekt:** HotelGroup  
**Epika:** EPIC-05 — Raportowanie i dashboardy  
**Priorytet:** Must  
**Sugerowany sprint:** 3  
**Powiązania:** R-05, NFR-02, NFR-12  
**Stan dokumentacji:** implementacja i testy manualne na danych syntetycznych; integracja z docelową hurtownią pozostaje osobnym zagadnieniem.

## User Story

Jako członek zarządu chcę, aby dashboard zarządczy prezentował odniesienie bieżących wyników do roku poprzedniego (YoY) oraz do planu budżetowego, aby łatwo identyfikować trendy i odchylenia od celów.

## Dostarczony zakres

- Raport Power BI Desktop: `powerbi/US-05-02/HotelGroup_US-05-02.pbix`.
- Dwa wykresy kolumnowe: **Koszty miesięczne — rok bieżący vs poprzedni (YoY)** oraz **Realizacja budżetu — koszty rzeczywiste vs plan**.
- Dwie karty KPI: **Realizacja budżetu %** oraz **Zmiana YoY %**.
- Fragmentator `Kalendarz[Rok]` z wyborem pojedynczego roku: 2024, 2025 lub 2026.
- Spójna wizualna identyfikacja serii danych na wykresach (bieżący okres / wartości rzeczywiste — granat; okres porównawczy / budżet — szarość) oraz automatyczne kolorowanie wartości KPI dla kosztów.
- Przyjęta interpretacja KPI dla kosztów: **wartość > 100% budżetu** oznacza przekroczenie planowanych wydatków; **dodatnia zmiana YoY** oznacza wzrost kosztów. W tym raporcie obie sytuacje oznaczane są kolorem czerwonym, a przeciwne — zielonym.

## Zakres danych i model

Źródłem użytym do zbudowania raportu był syntetyczny plik CSV `HotelGroup_US_05_02_financial_data.csv` z kolumnami:

| Kolumna | Znaczenie |
|---|---|
| `hotel_id` | Identyfikator hotelu |
| `month_id` | Miesiąc rozliczeniowy |
| `cost_category` | Kategoria kosztu |
| `budget_amount` | Koszt budżetowany |
| `actual_cost` | Koszt rzeczywisty |

Zbiór testowy zawiera **960 wierszy**, **8 hoteli**, **4 kategorie kosztowe** i **30 miesięcy**: pełne lata 2024–2025 oraz styczeń–czerwiec 2026. Każda kombinacja hotel–miesiąc–kategoria występuje jeden raz.

W raporcie użyto tabel `Finanse` i `Kalendarz`, połączonych po dacie miesiąca (`Kalendarz[Date]` → `Finanse[month_id]`, relacja 1:*). Tabela `Kalendarz` służy do analiz okresowych i sortowania nazw miesięcy według numeru miesiąca. Przetwarzanie dat i typów kwot wykonano w Power Query przed załadowaniem danych.

**Waluta:** wizualizacje przedstawiają kwoty w złotych; źródłowy plik CSV nie zawiera osobnej kolumny waluty. Przed wykorzystaniem z innymi danymi finansowymi trzeba potwierdzić przyjęcie PLN i zgodność z polityką finansową US-03-07.

## Logika wskaźników

| Miara | Znaczenie |
|---|---|
| `Koszty rzeczywiste` | Suma `Finanse[actual_cost]` w kontekście filtrów |
| `Budzet kosztow` | Suma `Finanse[budget_amount]` w kontekście filtrów |
| `Realizacja budzetu %` | Koszty rzeczywiste / budżet, z bezpiecznym dzieleniem przez zero |
| `Koszty poprzedni rok` | Koszty analogicznego okresu poprzedniego roku |
| `Zmiana YoY %` | (Koszty bieżącego porównywalnego okresu − koszty analogicznego okresu sprzed roku) / koszty okresu sprzed roku |

**Porównywalność okresów:** dla 2026 roku porównanie YoY obejmuje styczeń–czerwiec 2026 przeciwko styczniowi–czerwcowi 2025; dla 2025 roku obejmuje pełny rok 2025 przeciwko 2024. Bez wyboru dokładnie jednego roku miara YoY może zwracać pustą wartość — jest to oczekiwana cecha obecnej implementacji.

**Uwagi metodyczne:** powyższy opis logiki pochodzi z kroków implementacji i testów użytkownika. Samodzielna rekonstrukcja wewnętrznych definicji wszystkich miar DAX z binarnego modelu `.pbix` nie została wykonana; zweryfikowano natomiast odwołania wizualizacji do miar w definicji raportu oraz niezależnie przeliczono wartości na źródłowym CSV.

## Kryteria akceptacji

1. **Rozróżnienie bieżącego i historycznego okresu w wizualizacjach YoY** — zrealizowano: osobne serie oraz podpisy legendy; w bieżącym raporcie stosowany jest granat i szarość.
2. **Wizualizacja stopnia realizacji budżetu po załadowaniu planu** — zrealizowano: wykres actual vs budget i karta `Realizacja budzetu %`.
3. **Dynamiczna reakcja na wybór roku** — test manualny przeprowadzono dla lat 2024, 2025 i 2026.
4. **Formatowanie warunkowe** — test manualny potwierdza przejście KPI realizacji budżetu z zielonego przy 99,89% (2024) na czerwony przy 100,31% (2025) i 100,84% (2026).

Szczegóły: [US-05-02-WYNIKI-TESTOW.md](US-05-02-WYNIKI-TESTOW.md).

## Jak otworzyć raport

1. Otwórz `powerbi/US-05-02/HotelGroup_US-05-02.pbix` w Microsoft Power BI Desktop.
2. W górnym prawym rogu wybierz **2026** we fragmentatorze `Rok`.
3. Sprawdź wartości 100,84% i 1,03%, a następnie zmień rok na 2025 i 2024, aby przejrzeć porównania.
4. Dane były importowane z lokalnego pliku CSV. **Wyświetlenie zapisanej wersji raportu** nie powinno wymagać dostępu do pliku źródłowego, ale **odświeżenie** może wymagać zmiany ścieżki źródła w ustawieniach Power Query.

## Ograniczenia i następne kroki

- Raport zasilono bezpośrednio syntetycznym CSV, **a nie docelowymi tabelami `mart` w PostgreSQL**; docelowa integracja powinna korzystać z uzgodnionego modelu finansowego hurtowni.
- Waluta źródła powinna zostać zatwierdzona przed połączeniem z pozostałymi źródłami.
- W zapisanym raporcie pozostało jedno **puste pole tekstowe**, bez wpływu na obliczenia. Można je usunąć przed kolejną wersją.
- Druga linia nagłówka w pliku ma nadal **24 pkt**, a słowo „budżetu” ma podkreślenie. To wyłącznie kosmetyka.
- Nie należy dodawać lokalnych haseł, tokenów ani pliku `.env` do repozytorium. Przed publikacją repozytorium sprawdź ustawienia źródła w Power Query i ścieżki lokalne.
- Nie modyfikowano bazy `auth_system_db`; model raportu działa na osobnym pliku danych syntetycznych.
