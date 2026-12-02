# Sprint Planning – Sprint 3

**Projekt:** HotelGroup – System analityczny dla branży hotelarskiej  
**Sprint:** 3  
**Okres sprintu:** 21.11.2026–04.12.2026  
**Data sporządzenia notatki:** 30.11.2026 (na podstawie ustaleń zapisanych w Trello)  
**Zespół:** 5 osób

## 1. Cel sprintu (Sprint Goal)

Dostarczyć działający dashboard zarządczy i raport operacyjny Power BI, wykorzystujące rozbudowaną hurtownię danych HotelGroup do analizy obłożenia, przychodów, rentowności i anulacji rezerwacji, wraz z porównaniami rok do roku i do budżetu oraz potwierdzoną poprawnością, wydajnością i ochroną danych.

## 2. Zakres Sprint Backlogu

Do realizacji w Sprincie 3 przyjęto 13 historyjek użytkownika, obejmujących rozbudowę modelu danych, przygotowanie dodatkowych wskaźników hotelarskich, implementację raportów Power BI oraz weryfikację jakości, wydajności i bezpieczeństwa rozwiązania.

| Członek zespołu | Przydzielone User Stories | Story Points |
|---|---|---:|
| Kamil | US-03-08, US-04-04 | 16 |
| Gnarcotic | US-06-01, US-06-02, US-06-03 | 15 |
| Kacper | US-04-03, US-05-03 | 16 |
| Grzegorz | US-03-06, US-04-02, US-06-05 | 16 |
| Jakub | US-05-01, US-05-02, US-06-04 | 16 |
| **Łącznie** | **13 historyjek** | **79 SP** |

Zakres prac obejmuje również rozwój modelu kosztów i budżetów, wdrożenie historyzacji SCD typu 2, obliczanie Cancellation Rate, GOP i marży GOP oraz analizę przyszłego obłożenia.

## 3. Deklarowana prędkość (Velocity)

Zespół zadeklarował realizację **79 Story Points** w trakcie dwutygodniowego sprintu.

Wartość ta stanowi planowany zakres prac przyjęty na potrzeby Sprint Backlogu i wykresu Burndown. Faktycznie osiągnięta prędkość zostanie określona po zakończeniu sprintu.

## 4. Podział odpowiedzialności i zależności

Podczas planowania przydzielono zadania z uwzględnieniem równomiernego obciążenia członków zespołu oraz kontynuacji zasady rozwijania kompetencji w różnych obszarach projektu.

Zidentyfikowano następujące zależności techniczne:

- Rozbudowa modelu hurtowni o koszty, budżety i SCD typu 2 stanowi podstawę dla wybranych analiz finansowych oraz raportowania.
- Implementacja wskaźników anulacji, rentowności i przyszłego obłożenia wymaga spójnych danych oraz uzgodnionych definicji KPI.
- Dashboard zarządczy i raport operacyjny korzystają z modelu analitycznego oraz przygotowanych miar Power BI.
- Testy poprawności KPI, zgodności przychodów, wydajności i ochrony danych wymagają udostępnienia odpowiednich elementów rozwiązania do weryfikacji.

Realizacja prac zależnych wymaga bieżącej współpracy i przekazywania wyników pomiędzy członkami zespołu.

## 5. Zasady realizacji

Przyjęto kontynuację pracy zgodnie z Definition of Ready (DoR) i Definition of Done (DoD). Postęp realizacji będzie monitorowany w Trello, a wartości Story Points wykorzystywane do przygotowania metryk Burndown, Burnup i Velocity.

Szczególny nacisk położono na testowanie poprawności obliczeń KPI, uzgodnienie przychodów hurtowni ze źródłami, weryfikację czasu działania dashboardów oraz kontrolę ochrony danych osobowych i uprawnień dostępu.

Przyrost przeznaczony do demonstracji podczas Sprint Review 3 powinien obejmować działający dashboard zarządczy i raport operacyjny Power BI wraz z wynikami odpowiednich testów.

## 6. Podsumowanie planowania

Ustalono zakres Sprintu 3 na 13 historyjek o łącznej estymacji **79 SP**. Przydzielono odpowiedzialności pięciu członkom zespołu, uwzględniono zależności pomiędzy rozbudową hurtowni, implementacją KPI, raportowaniem i testowaniem.

Głównym rezultatem sprintu ma być funkcjonalny przyrost systemu analitycznego HotelGroup, umożliwiający analizę wyników zarządczych i operacyjnych na podstawie zintegrowanych danych hotelowych.

**Adnotacja:** Notatkę sporządzono na podstawie ustaleń Sprint Planning 3 zapisanych w Trello oraz aktualnego Sprint Backlogu. Stanowi dokumentację planu sprintu, a nie końcowe potwierdzenie realizacji wszystkich historyjek.
