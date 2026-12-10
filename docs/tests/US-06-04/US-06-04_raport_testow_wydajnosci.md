# US-06-04 — Raport z testów wydajności dashboardów HotelGroup

**Projekt:** HotelGroup — hurtownia danych i dashboardy Power BI  
**Data testów:** 10.12.2026  
**Zakres:** US-05-01 (dashboard zarządczy), US-05-03 (dashboard operacyjny)  
**Powiązane wymaganie:** NFR-01 — *odświeżenie strony dashboardu < 5 s przy pełnym wolumenie danych* (Must).  
**Status dokumentu:** wyniki rzeczywiście wykonanych pomiarów; wnioski uwzględniają ograniczenia metody.

## 1. Streszczenie i decyzja testowa

**Wszystkie sześć zarejestrowanych operacji odświeżania wizualizacji i filtrowania zakończyło się poniżej 5 s.** Najdłuższy czas od akcji użytkownika do ostatniego ukończonego zdarzenia wizualizacji wyniósł **439 ms (US-05-03, filtr hotelu)**. To pozytywny rezultat dla testowanego zakresu NFR-01.

**Ponowne otwieranie plików raportów było wolniejsze:** średnio **11,88 s (US-05-01)** oraz **12,77 s (US-05-03)**. Jeśli limit 5 s obejmuje także uruchomienie pliku w Power BI Desktop, to ten aspekt ma status **FAIL**. Wymaganie NFR-01 z dokumentacji projektu odnosi się dosłownie do *odświeżenia strony*, a nie do uruchomienia pliku; dlatego obu metryk nie należy utożsamiać.

**Ocena końcowa:** **PASS dla zmierzonego odświeżania i interakcji; FAIL dla otwierania pliku w odniesieniu do porównawczego progu 5 s; status całej US-06-04 — warunkowy/do weryfikacji kryterium otwierania.** Wyników nie należy opisywać jako bezwarunkowego zaliczenia wszystkich aspektów wydajności.

## 2. Zbiór danych i przygotowanie środowiska

| Parametr | Wartość potwierdzona w testach |
|---|---|
| Rezerwacje w `mart.fct_reservations` | **140 847** |
| Minimalny próg rezerwacji | 50 000 — spełniony |
| Zakres dat przyjazdów | 01.01.2024–29.06.2026 |
| Liczba miesięcy przyjazdów | **30**; minimum 24 — spełnione |
| Liczba hoteli | 8 |
| Pokojonoce w `mart.fct_room_night` | 387 074 |
| Rekordy dostępności `mart.fct_room_inventory` | 1 242 480 |
| Warstwa `core` / `mart` | zasilona i zwalidowana |
| Kontrole jakości DQ-01–DQ-10 | **10/10 PASS**, bez naruszeń |
| Waluta sprawozdawcza | PLN |

**Środowisko:** Windows, Power BI Desktop, osobny PostgreSQL 17 w kontenerze Docker `hotelgroup-perf-postgres`, baza `hotelgroup_dw`, połączenie `127.0.0.1:55432`. Nie wykorzystywano portu 5432 lokalnego PostgreSQL ani bazy niezwiązanej z projektem. Dokładnej wersji Power BI Desktop, parametrów procesora i pamięci RAM oraz sposobu przechowywania modelu nie odnotowano — należy je uzupełnić, jeżeli prowadzący wymaga pełnej odtwarzalności testu.

**Źródła w raportach:** US-05-03 korzysta z raportowego modelu zawierającego wartości zgodne z 140 847 rezerwacjami. US-05-01 po zmianie źródła korzysta z widoku `mart.vw_us_05_01_kpi_siec`: **264 wiersze zagregowane według hotelu i miesiąca**, wyliczone z pełnych tabel hurtowni. Nie należy twierdzić, że US-05-01 renderuje bezpośrednio wszystkie 140 847 rekordów; model wykorzystuje agregację.

## 3. Metodyka pomiarów

### 3.1. Odświeżanie wizualizacji i interakcje

W Power BI Desktop włączono **Analizator wydajności**. Dla każdego dashboardu zarejestrowano po jednym wykonaniu trzech scenariuszy: (1) odświeżenie wizualizacji, (2) zmiana filtra hotelu, (3) zmiana filtra roku. Wyniki wyeksportowano do sześciu plików JSON.

Z eksportów wyliczono:

- **Najwolniejsza wizualizacja:** największa różnica `end − start` dla zdarzeń `Visual Container Lifecycle` następujących po akcji.
- **Czas od akcji do ostatniej wizualizacji:** `max(Visual Container Lifecycle.end) − User Action.start`, w milisekundach, dla danej zarejestrowanej akcji (`UserAction_Refresh` lub `UserAction_ChangeSlicer`).

Drugi wskaźnik jest **oszacowaniem widocznego czasu odświeżenia strony na podstawie zdarzeń analizatora**, a nie pomiarem zegarowym od kliknięcia do pełnego wyrenderowania ekranu. Nie obejmuje również uruchomienia aplikacji, wczytania pliku ani odświeżenia danych ze źródła PostgreSQL. Rejestrowano jeden przebieg dla każdej kombinacji; nie wyznaczono rozkładów i odchyleń dla interakcji.

### 3.2. Ponowne otwieranie plików raportów

Czas zmierzono ręcznie stoperem, od uruchomienia pliku raportu do pojawienia się wszystkich wskaźników i wykresów. Wykonano trzy próby dla każdego raportu. Pomiar obejmuje czynności otwarcia pliku i ewentualną inicjalizację środowiska Power BI Desktop, dlatego **nie jest równoważny odświeżeniu już wyświetlonej strony**. Nie rejestrowano tych prób w Analizatorze wydajności.

## 4. Wyniki — interakcje Power BI

| Dashboard | Scenariusz | Max wizualizacji | Akcja → ostatnia wizualizacja | Limit 5 s |
| --- | --- | --- | --- | --- |
| US-05-01 | Odświeżenie wizualizacji | 138 ms | 155 ms | PASS |
| US-05-01 | Filtr: HotelGroup Kraków | 119 ms | 148 ms | PASS |
| US-05-01 | Filtr: rok 2026 | 121 ms | 151 ms | PASS |
| US-05-03 | Odświeżenie wizualizacji | 267 ms | 318 ms | PASS |
| US-05-03 | Filtr: HotelGroup Kraków | 345 ms | 439 ms | PASS |
| US-05-03 | Filtr: rok 2025 | 174 ms | 225 ms | PASS |


**Interpretacja:** maksymalnie **439 ms = 0,439 s**, zatem sześć testowanych reakcji zmieściło się poniżej **5 000 ms**. Najwolniejsza pojedyncza wizualizacja miała **345 ms**. To wyniki dla raportów z już załadowanym modelem danych, w bieżącym środowisku testowym.

## 5. Wyniki — otwieranie plików Power BI Desktop

| Dashboard | Trzy próby [s] | Średnia [s] | Min–max [s] | Ocena wobec 5 s |
| --- | --- | --- | --- | --- |
| US-05-01 | 12,94 / 11,40 / 11,30 | 11,88 | 11,30–12,94 | Ponad 5 s |
| US-05-03 | 12,50 / 12,80 / 13,00 | 12,77 | 12,50–13,00 | Ponad 5 s |


**Mediany:** US-05-01: 11,40 s; US-05-03: 12,80 s. **Średnia:** US-05-01 = `(12,94 + 11,40 + 11,30)/3 = 11,88 s`; US-05-03 = `(12,50 + 12,80 + 13,00)/3 = 12,77 s` (po zaokrągleniu). Wszystkie sześć pomiarów uruchomienia **przekracza 5 s**.

## 6. Ocena kryteriów

| Kryterium | Wynik | Ocena |
|---|---|---|
| Dane: co najmniej 50 000 rezerwacji | 140 847 | **PASS** |
| Dane: co najmniej 24 miesiące | 30 miesięcy | **PASS** |
| Jakość i spójność hurtowni | DQ-01–DQ-10: PASS | **PASS** |
| Odświeżenie wizualizacji obu raportów < 5 s | 0,155 s / 0,318 s | **PASS w mierzonym zakresie** |
| Filtrowanie obu raportów < 5 s | 0,148–0,439 s | **PASS w mierzonym zakresie** |
| Pierwsze otwarcie plików < 5 s — jeśli objęte US-06-04 | średnio 11,88 s / 12,77 s | **FAIL** |
| Odtwarzalność pomiaru na innym sprzęcie | brak specyfikacji sprzętu i wersji PBI | **Do uzupełnienia** |

## 7. Ograniczenia i ryzyka interpretacyjne

1. **Różne definicje czasu.** Odświeżenie wizualizacji w już otwartym raporcie oraz pierwsze uruchomienie pliku to inne operacje. Zebranych liczb nie wolno bezpośrednio porównywać jako jednej metryki.
2. **Liczba powtórzeń.** Dla odświeżania i filtrowania wykonano tylko po jednym eksporcie; rekomenduje się co najmniej trzy próby na każdy scenariusz i raport.
3. **Agregacja US-05-01.** Raport zarządczy renderuje 264 miesięczne rekordy agregatów obliczonych z dużego wolumenu hurtowni. To optymalizacja, ale nie test bezpośredniego renderowania 140 847 wierszy w raporcie.
4. **Odświeżenie danych źródłowych.** Nie mierzono czasu przycisku głównego `Odśwież` powodującego ponowne pobranie danych z PostgreSQL, tylko odświeżenie widocznych elementów wizualnych.
5. **Status raportu US-05-01.** Projekt był pierwotnie połączony z demonstracyjnym CSV; do pomiarów ustawiono źródło PostgreSQL w widoku `mart.vw_us_05_01_kpi_siec`. Aby zapewnić odtwarzalność, trzeba zatwierdzić w repozytorium zarówno zmodyfikowany projekt PBIP/PBIX, jak i skrypt SQL widoku. Wartość `invalid_room_groups` w widoku jest stałą 0, nie osobnym obliczeniem jakości danych.
6. **Środowisko.** Testy wykonano na jednym komputerze. Nie udokumentowano wersji Power BI Desktop, procesora, RAM, obciążenia systemu ani stanu pamięci podręcznej.

## 8. Dalsze czynności przed bezwarunkową akceptacją

1. **Uzgodnić z Product Ownerem/prowadzącym**, czy limit NFR-01 odnosi się wyłącznie do odświeżenia strony (zgodnie z wymaganiem), czy też do pierwszego uruchomienia pliku z dysku.
2. Jeśli otwieranie plików musi trwać < 5 s: potraktować wynik **FAIL**, zbadać wczytywanie PBIP/PBIX, pamięć podręczną, konfigurację Power BI Desktop oraz powtórzyć test po optymalizacji.
3. Powtórzyć odświeżenie strony i oba filtry po minimum trzy razy, z zachowaniem plików JSON i opisem warunków testowych; opcjonalnie osobno zmierzyć zmianę strony w otwartym raporcie oraz odświeżenie danych PostgreSQL.
4. Dodać do repozytorium niniejszy raport, eksporty JSON, CSV ze statystykami i skrypt SQL widoku; zachować oryginalne wersje raportów zespołu. Zarejestrować wynik na tablicy Trello bez deklarowania pełnego PASS w zakresie pierwszego otwierania.

## 9. Dowody i załączniki

- `US-05-01_odswiezenie.json`
- `US-05-01_filtr_hotel_Krakow.json`
- `US-05-01_filtr_rok_2026.json`
- `US-05-03_odswiezenie.json`
- `US-05-03_filtr_hotel_Krakow.json`
- `US-05-03_filtr_rok_2025.json`
- `US-06-04_wyniki_interakcji.csv` — wynik przeliczenia zdarzeń JSON.
- `US-06-04_wyniki_otwierania.csv` — rzeczywiste czasy podane przez testującego.
- `US-06-04_widok_US-05-01.sql` — SQL do odtworzenia widoku agregatów.

**Podstawa kryterium NFR-01:** dokument projektu „Projekt zaliczeniowy — rozwiązanie analityczne dla branży hotelarskiej — lista wymagań”, sekcja „Wymagania niefunkcjonalne”.  
**Źródła pomiarów:** eksporty Analizatora wydajności Power BI Desktop i trzy ręczne próby otwarcia każdego raportu przekazane przez wykonującego test.

---

**Wniosek do Sprint Review:** Odświeżanie i filtrowanie obu dashboardów spełniło próg NFR-01 w przeprowadzonych pomiarach. Ponowne uruchamianie raportów trwa średnio 11,88–12,77 s i wymaga odrębnej kwalifikacji; w przypadku limitu 5 s dla tej operacji wynik jest negatywny. Wymagane jest doprecyzowanie kryterium akceptacji oraz zapisanie zmian i dowodów w repozytorium.
