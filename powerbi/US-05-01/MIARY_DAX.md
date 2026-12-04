# US-05-01 – miary Power BI / DAX

W Power BI Desktop najpierw zaimportuj źródło z widoku `mart.vw_us_05_01_network_dashboard_monthly` **lub** demonstracyjny CSV z tego pakietu, a tabelę nazwij dokładnie **`KPI_Siec`**. W tworzeniu każdej miary wybierz Modelowanie → Nowa miara. Podane formuły zakładają nazwy kolumn w tej tabeli.

## Miary bazowe

```dax
Sprzedane pokojonoce = SUM('KPI_Siec'[sold_room_nights])
```

```dax
Dostępne pokojonoce = SUM('KPI_Siec'[available_room_nights])
```

```dax
Przychód pokoje PLN = SUM('KPI_Siec'[room_revenue_pln])
```

```dax
Błędne grupy KPI = COALESCE(SUM('KPI_Siec'[invalid_room_groups]), 0)
```

```dax
Wszystkie rezerwacje = SUM('KPI_Siec'[reservation_count])
```

```dax
Anulowane rezerwacje = SUM('KPI_Siec'[cancelled_count])
```

## Miary na dashboard (wartości liczbowe, NIE tekst)

```dax
OCC =
IF(
    [Błędne grupy KPI] > 0,
    BLANK(),
    DIVIDE([Sprzedane pokojonoce], [Dostępne pokojonoce])
)
```

```dax
ADR =
IF(
    [Błędne grupy KPI] > 0,
    BLANK(),
    DIVIDE([Przychód pokoje PLN], [Sprzedane pokojonoce])
)
```

```dax
RevPAR =
IF(
    [Błędne grupy KPI] > 0,
    BLANK(),
    DIVIDE([Przychód pokoje PLN], [Dostępne pokojonoce])
)
```

```dax
Cancellation Rate =
DIVIDE([Anulowane rezerwacje], [Wszystkie rezerwacje])
```

**Format miar w modelu (ustaw raz):** `OCC` i `Cancellation Rate` jako procent z 2 miejscami; `ADR` i `RevPAR` z 2 miejscami oraz jednostką `PLN`, np. format niestandardowy `#,##0.00" PLN"`. Na kartach ustaw jednostki wyświetlania na **Brak/None** (nie Auto), żeby nie dostawać skrótu `K PLN`. Nie używaj `FORMAT()` jako głównej miary – zamienia liczbę na tekst i utrudnia wykresy. `DIVIDE` zwraca pusty wynik, gdy mianownik jest zero.

**Rola filtra:** jeden wspólny zakres `month_start` i `hotel_name` dla czterech miar. W agregacji wielu hoteli lub miesięcy zawsze licz DAX z SUM, nie `AVERAGE([OCC])` ani średniej z ADR poszczególnych hoteli.

**Ważna reguła zakresów:** OCC/ADR/RevPAR opierają się na **miesiącu noclegu**, a Cancellation Rate na **miesiącu planowanego przyjazdu**. Filtr miesiąca działa wspólnie, ale metryki opisują różne zdarzenia. W dashboardzie dodaj krótką informację w stopce.

**Jakość danych:** jeżeli `Błędne grupy KPI > 0` dla wybranego zakresu, OCC, ADR i RevPAR zwracają pustą wartość. Nie wolno prezentować częściowej sumy z błędnego okresu jako wartości końcowej.
