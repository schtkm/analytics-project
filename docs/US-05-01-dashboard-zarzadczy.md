# US-05-01 – główny dashboard zarządczy HotelGroup

**Status:** projekt realizacyjny / makieta i instrukcja, nie jest to dowód wdrożenia w Power BI.  
**Narzędzie:** Microsoft Power BI Desktop, format repozytorium `.pbip`.  
**Zakres KPI:** OCC, ADR, RevPAR, Cancellation Rate.  
**Waluta:** PLN.  
**Źródło główne:** `mart.vw_us_05_01_network_dashboard_monthly` po wdrożeniu US-04-01/04-02; alternatywnie osobny CSV demonstracyjny, wyraźnie oznaczony jako **DANE SYNTETYCZNE**.

## Dlaczego nie wystarczy obecny PBIP

W przeanalizowanym archiwum `analytics-project-main(3).zip` projekt `powerbi/HotelGroup.pbip` istnieje, ale `HotelGroup.SemanticModel/definition/model.tmdl` nie ma tabel/miar, a strona `Strona 1` nie ma wizualizacji. Odrębny `.pbix` w `powerbi/US-05-02` dotyczy analizy finansowej i nie należy go nadpisywać.

## Projekt układu strony, 16:9

```
┌─────────────────────────────────────────────────────────────────────────────────────┐
│ HOTELGROUP  |  Panel zarządczy sieci                        Okres [  ] Hotel [  ] │
├──────────────────────┬───────────────────┬───────────────────┬─────────────────────┤
│ OCC                  │ ADR               │ RevPAR            │ Cancellation Rate   │
│  xx,xx %             │ x xxx,xx PLN      │ x xxx,xx PLN      │ xx,xx %             │
├──────────────────────┴───────────────────┼───────────────────┴─────────────────────┤
│ Trend OCC i anulacji (%)                 │ Trend ADR i RevPAR (PLN)                │
│ wykres liniowy po miesiącu               │ wykres liniowy po miesiącu               │
├──────────────────────────────────────────┴─────────────────────────────────────────┤
│ Dane testowe? [jawny komunikat] • OCC wg nocy • anulacje wg daty przyjazdu • PLN   │
└─────────────────────────────────────────────────────────────────────────────────────┘
```

Kolory: neutralne tło, granatowy nagłówek, akcent turkusowy. Formaty wartości spójne na kartach i wykresach. Ustaw małą, widoczną stopkę z definicją okresu.

## Warstwa danych

Przygotowany skrypt `database/schema/40_us_05_01_network_dashboard_view.sql` agreguje osobno:

- US-04-01: `mart.vw_us_04_01_kpi_monthly` (hotel, miesiąc, sumy sprzedanych/dostępnych pokojonocy i PLN z pokoi, flagi DQ);
- US-04-02: `mart.vw_reservation_cancellation` (planowana data przyjazdu, hotel, kanał; sumy rezerwacji i anulacji).

Dopiero po agregacji łączy źródła po hotelu i miesiącu, aby nie mnożyć rekordów. `Cancellation Rate` liczy anulacje / wszystkie rezerwacje tej kohorty przyjazdu, a `NO_SHOW` nie jest liczone jako anulacja.

Nie wolno uruchamiać tego skryptu w lokalnej `hotelgroup_dw`, jeżeli brakuje widoków/faktów US-03-05 i US-04-02. Skrypt ma zabezpieczenie i wówczas zgłosi błąd bez utworzenia widoku. W tej sytuacji do przygotowania strony użyj **CSV demonstracyjnego**.

## Kryteria akceptacji: dowody potrzebne przed Done

| Kryterium | Jak je potwierdzić | Status bez faktycznego Power BI |
|---|---|---|
| Cztery wskaźniki na stronie głównej i poprawne wartości | Screen kart + porównanie liczb z SQL lub z CSV demo | Niezweryfikowane |
| ADR i RevPAR oznaczone w PLN w całym raporcie | Screen kart i wykresów po ustawieniu formatów w modelu | Niezweryfikowane |
| Zmiana podstawowego filtra / załadowanie strony poniżej 5 s | Power BI Desktop → Optymalizacja → Analizator wydajności → Rozpocznij nagrywanie; odśwież wizualizacje i zmień filtr; zapisz wyniki | Niezweryfikowane |

**Test wydajności:** analizator mierzy poszczególne wizualizacje. Dla całej strony warto też zmierzyć czas od wykonania zmiany filtra do zaktualizowania wszystkich elementów. Nie wpisuj „PASS < 5 s” bez pomiaru na pełnym zbiorze.

## Kolejność praktyczna

1. Rozpakuj aktualne repozytorium do lokalnego folderu roboczego i zachowaj kopię oryginału.
2. W Power BI Desktop otwórz `powerbi/HotelGroup.pbip`. Jeśli PBIP nie otwiera się, sprawdź wersję Desktop i opcję **Power BI Project** w funkcjach podglądowych.
3. Przy braku lokalnych faktów w PostgreSQL użyj `powerbi/US-05-01/HotelGroup_US_05_01_DEMO.csv` → **Pobierz dane → Tekst/CSV** → Załaduj. Tabelę nazwij `KPI_Siec`.
4. Zadbaj o typy: `month_start` = data, liczniki = liczba całkowita, `room_revenue_pln` = liczba dziesiętna, nazwa hotelu = tekst.
5. Dodaj miary opisane w `powerbi/US-05-01/MIARY_DAX.md`.
6. Na stronie ustaw dwie segmentacje danych (filtry) według `month_start` i `hotel_name`.
7. Umieść 4 karty: OCC, ADR, RevPAR, Cancellation Rate. Dodaj dwa wykresy trendów z osią czasu `month_start` i miarami jak na makiecie.
8. Ustaw formaty: procenty 2 miejsca, PLN 2 miejsca, `Display units = None`; dodaj tytuł i podpis o danych demonstracyjnych.
9. Sprawdź wartości względem widoku / CSV oraz zmiany filtrów. Uruchom Analizator wydajności, zanotuj czasy i zrób screen.
10. Zapisz projekt jako PBIP i przejrzyj wygenerowane zmiany w katalogach `.Report` i `.SemanticModel`; przed PR usuń cache, lokalne ścieżki/hasła/sekrety. Nie nadpisuj raportu US-05-02.
11. Utwórz osobną gałąź `feature/us-05-01-network-dashboard` i PR do `main`; w Trello dodaj screen oraz czasy z testów.

## Ograniczenia

- Dołączony plik CSV jest w całości syntetyczny, nie jest faktycznym wynikiem zasilonej hurtowni. Taki dashboard można pokazać jako działające demo, ale **nie jest to test integracji z produkcyjnym mart**.
- Zależności US-04-01 i US-04-02 istnieją w repozytorium jako SQL, ale stopień ich uruchomienia w docelowym Power BI trzeba sprawdzić w środowisku użytkownika.
- OOO w źródłowym PMS nie jest kompletne; US-04-01 opisuje domyślne `OOO = 0` do czasu dostarczenia historii wyłączeń.
- Zasady przychodów pokoi i anulacji odziedziczono z dokumentów US-04-01/US-04-02 (odpowiednio miesiąc noclegu i planowany miesiąc przyjazdu).
