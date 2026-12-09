# US-06-05 | Testy ochrony danych i dostępu

Data analizy pliku: 9 grudnia 2026 r.  
Wymagania: NFR-03 oraz warunkowo R-11.  
Badany plik: [HotelGroup_US-05-03.pbix](../powerbi/US-05-03/HotelGroup_US-05-03.pbix), commit `0b461e1`, [PR #90](https://github.com/schtkm/analytics-project/pull/90).  
SHA-256: `a142c03b0e917d827999db740054ae53ac2f0eb91d0639f0fff77efa05982344`.

Dyrektor otrzymuje cały plik PBIX z danymi w trybie Import i otwiera go w Power BI Desktop. Analiza objęła definicje wizualizacji, zapytania źródłowe, kolumny modelu oraz wszystkie różne niepuste wartości tekstowe w zaimportowanych tabelach. Plik odczytano bez odświeżania, przy użyciu parsera JSON i PBIXRay 0.15.5.

## Wyniki

| Scenariusz | Oczekiwany wynik | Obserwacja | Ocena |
|---|---|---|---|
| T01. Dane źródłowe a raport | Raport nie ujawnia bezpośrednich danych identyfikujących gości. | Generator PMS tworzy first_name, last_name, email i phone. Osiem zapytań modelu importuje dane z widoków mart, które pomijają te pola. | PASS |
| T02. Widok raportu i szczegóły | Pola strony i tabeli operacyjnej nie identyfikują gościa. | Sprawdzono definicje wszystkich 16 elementów jednej strony, w tym pięciu filtrów oraz tabeli operacyjnej. Wykaz pól tabeli podano poniżej. | PASS dla definicji PBIX |
| T03. Dostęp do całego modelu | Dane widoczne poza stroną raportu również nie identyfikują gościa. | Odczytano 15 tabel, w tym tabele pomocnicze. Nie wykryto imion, nazwisk, adresów e-mail, telefonów gości ani źródłowych identyfikatorów gości. Segmenty mają wartości Biznes, Rodzinny i Turystyczny. | PASS dla danych zapisanych w PBIX |
| T04. Widoczność jednego hotelu | Po wdrożeniu RLS rola dyrektora widzi wyłącznie swój hotel. | W modelu brak reguł RLS. Plik obejmuje osiem hoteli, a wybór hotelu jest filtrem raportu. | N/D — RLS niewdrożone w badanej wersji |

W badanym zakresie nie stwierdzono niezgodności do zgłoszenia. Ochrona polega na pominięciu bezpośrednich identyfikatorów i prezentacji danych zagregowanych. Wynik dotyczy kopii PBIX o wskazanej sumie kontrolnej.

## Dowód odczytu danych

| Tabela (dla widoków mart pominięto wspólny prefiks vw_us_05_03_) | Wiersze | Zawartość |
|---|---:|---|
| dim_date | 1 002 | Data, klucz i atrybuty kalendarzowe |
| dim_hotel | 8 | Klucz, kod i nazwa hotelu, miasto, województwo |
| dim_room_type | 3 | Klucz, kod i typ pokoju |
| dim_segment | 3 | Klucz, kod i nazwa segmentu |
| fct_inventory | 24 048 | Hotel, data, typ pokoju i liczby pokojonocy |
| fct_reservations | 85 969 | Hotel, data, typ pokoju, segment, kanał sprzedaży, status, liczby i wartości rezerwacji i anulacji |
| fct_room_night | 106 717 | Hotel, data, typ pokoju, segment, kanał, status, sprzedane pokojonoce i przychód |
| metadata | 1 | Zakres dat, data odcięcia pobytów i ostatnie odświeżenie ETL |
| _Miary | 0 | Pusta kolumna pomocnicza |
| Szablon dat i pięć lokalnych tabel dat | odpowiednio 1, 365, 365, 366, 1 461 i 365 | Data oraz atrybuty roku, miesiąca, kwartału i dnia |

Tabela operacyjna udostępnia nazwę hotelu, typ pokoju, dostępne i sprzedane pokojonoce, OCC, ADR, RevPAR, przychód z pokoi, liczbę rezerwacji, liczbę anulacji i wskaźnik anulacji.

PASS. Dnia 09.12.2026 w Power BI Desktop zweryfikowano raport HotelGroup_US-05-03.pbix przed filtrowaniem oraz po wybraniu hotelu HotelGroup Warszawa i segmentu Biznes. Sprawdzono także tabele dim_segment i fct_reservations w widoku danych. W sprawdzonych widokach nie stwierdzono danych bezpośrednio identyfikujących gości. Dowód stanowią zrzuty widoku raportu i obu tabel.
