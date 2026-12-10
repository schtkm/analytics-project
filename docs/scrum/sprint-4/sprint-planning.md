# Sprint Planning – Sprint 4

**Data spotkania:** 10.12.2026
**Rozpoczęcie sprintu:** 07.01.2027
**Zakończenie sprintu:** 21.01.2027

Pomiędzy Sprintem 3 a Sprintem 4 przewidziano przerwę świąteczną.

## Sprint Goal

Rozszerzyć rozwiązanie analityczne HotelGroup o analizę przychodów pozapokojowych, kanałów sprzedaży, rentowności, dynamiki rezerwacji i zachowań gości, wdrożyć prognozowanie obłożenia oraz zabezpieczenia RLS, a także zapewnić skalowalność modelu danych i odtwarzalność środowiska.

## Zakres sprintu

- Liczba User Stories: 15.
- Planowane Story Points: 89.
- Velocity poprzedniego sprintu według podsumowania zespołu: 79 SP.

| Priorytet | Story Points |
|---|---:|
| Must | 5 |
| Should | 50 |
| Could | 34 |
| **Łącznie** | **89** |

Historyjki Could stanowią zakres dodatkowy, realizowany w zależności od postępu prac i dostępności zespołu.

## Proponowany przydział zadań

| Osoba | User Stories | SP |
|---|---|---:|
| Kamil Suchta | US-03-10, US-03-11, US-04-09, US-07-04 | 18 |
| Sebastian Góral | US-04-07, US-04-12 | 18 |
| Grzegorz Zając | US-03-12, US-04-06 | 16 |
| Jakub Małkowski | US-04-05, US-04-08, US-04-10, US-05-05, US-05-06 | 19 |
| Kacper Kapłon | US-04-11, US-05-04 | 18 |
| **Łącznie** | **15 User Stories** | **89** |

## Zależności techniczne

- Kamil → Jakub: przygotowanie modelu POS na potrzeby TRevPAR i raportowania przychodów pozapokojowych.
- Kamil ↔ Jakub: uzgodnienie definicji i agregacji wskaźników GOP.
- Grzegorz ↔ Sebastian: wspólny mechanizm historii rezerwacji dla Pickup i Booking Pace.
- Jakub ↔ Kacper: uzgodnienie modelu semantycznego Power BI i zabezpieczeń RLS.
- Cały zespół → Kamil: przekazanie instrukcji uruchamiania nowych komponentów.
- Kamil → Sebastian: niezależna weryfikacja odtworzenia środowiska.

## Ryzyka i potencjalne blokery

- Większa liczba Story Points względem poprzedniego sprintu.
- Dostępność danych POS, historii zmian rezerwacji oraz opinii gości.
- Zależności techniczne pomiędzy historyjkami.
- Konieczność zachowania spójności raportów Power BI.

## Organizacja sprintu

- Asynchroniczne Daily Scrum w poniedziałki i środy.
- Minimum jeden Backlog Refinement.
- Bieżące aktualizowanie statusów zadań w Trello.
- Realizacja akcji doskonalącej dotyczącej odtwarzalności środowiska.
- Monitorowanie postępu z wykorzystaniem metryk Scrum.