# US-03-06 – Historyzacja gościa SCD typu 2

`mart.dim_guest` zapisuje poziom lojalności obowiązujący w danym okresie. Ziarno wymiaru to gość i data rozpoczęcia okresu.

| Pole | Znaczenie |
|---|---|
| `guest_sk` | Klucz zastępczy wersji, używany przez fakty. |
| `guest_bk` | Losowy UUID wspólny dla wszystkich wersji gościa w tej hurtowni. |
| `loyalty_tier` | `BRONZE`, `SILVER`, `GOLD` lub `NULL` przed pierwszą znaną zmianą. |
| `valid_from`, `valid_to` | Przedział `[valid_from, valid_to)`. Nowy poziom obowiązuje już w dniu zmiany. Wersja bazowa zaczyna się od `-infinity`. |
| `is_current` | Najnowsza znana wersja, dla której `valid_to IS NULL`. |
| `valid_period` | Zakres używany do łączenia po dacie. Ograniczenie wykluczające blokuje nakładanie się okresów jednego gościa. |

`core.guest_identity` mapuje `pms_guests.guest_id` na UUID. Identyfikator PMS, dane profilowe PMS i zdarzenia CRM pozostają w schematach technicznych. Roli raportowej przydziela się dostęp do potrzebnych obiektów w `mart`, w tym `mart.dim_guest` lub `mart.v_stay_guest_loyalty`. Mapowanie i dane źródłowe są przeznaczone dla ETL.

| Obiekt | Data wyboru wersji |
|---|---|
| `mart.fct_reservations` | Planowany przyjazd `check_in_date`. |
| `mart.fct_room_night` | Rzeczywista data każdej pokojonocy. |
| `mart.v_stay_guest_loyalty` | Rzeczywisty przyjazd `actual_check_in`, również dla pobytów bez noclegu. |

Import zdarzeń i aktualizacja kluczy w już zapisanych faktach odbywają się w jednej transakcji. Powtórzenie importu jest bezpieczne. Kolejne zdarzenie z tym samym poziomem nie tworzy nowej wersji. Zdarzenie dostarczone z opóźnieniem ustala okres według daty z CRM. Dwa różne poziomy dla tego samego gościa i dnia zatrzymują import całego pliku.

## Uruchomienie

Użyj PostgreSQL z rozszerzeniem `btree_gist` i kontem z uprawnieniami do migracji oraz ładowania. Baza `hotelgroup_dw` powinna zawierać schemat z `database/Skrypty_do_odtworzenia_bazy.sql` oraz tabele `core.clean_*` po US-02-02. Migracja zachowuje dotychczasowe `guest_sk` i klucze obce faktów. Lokalny instalator stosuje ją przy tworzeniu warstwy `mart`.

W katalogu repozytorium wykonaj poniższe polecenia. W `psql` wskaż tę samą instancję PostgreSQL co w `.env`.

```sh
psql -X -v ON_ERROR_STOP=1 -d hotelgroup_dw -f database/migrations/US-03-06_dim_guest_scd2.sql
python database/generator/generate_crm_loyalty.py
python -m etl.load_crm_loyalty database/generator/crm_guest_loyalty.csv
```

Generator korzysta z `database/generator/pms_source.db` zasilającej tę samą hurtownię. Domyślnie wybiera do 10 gości z co najmniej trzema różnymi datami przyjazdu. CSV zawiera `guest_id,effective_date,loyalty_tier`. Daty mają format `YYYY-MM-DD`.

## Weryfikacja

Skonfiguruj `ETL_TEST_DATABASE_URL` z połączeniem do bazy testowej i uruchom testy.

```sh
python -m pytest tests/test_us_03_06_guest_scd2.py -v
```

```sql
SELECT guest_bk, guest_sk, loyalty_tier, valid_from, valid_to, is_current
FROM mart.dim_guest
WHERE guest_bk IN (
    SELECT guest_bk FROM mart.dim_guest WHERE loyalty_tier IS NOT NULL
)
ORDER BY guest_bk, valid_from;
```
