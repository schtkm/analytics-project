# US-05-03 — Raport operacyjny dla dyrektora obiektu z dynamicznymi filtrami

**Projekt:** HotelGroup  
**Epika:** EPIC-05 — Raportowanie i dashboardy  
**Priorytet:** Must  
**Powiązania:** R-06, NFR-01, NFR-10, NFR-14  

## Dostarczony zakres

- Widoki analityczne warstwy raportowej (`database/schema/33_us_05_03_operational_report_view.sql`) w schemacie `mart` (`vw_us_05_03_*`), odseparowane od danych osobowych gości (zgodność z RODO).
- Skrypt testów walidacyjnych SQL (`tests/US-05-03_test_operational_report.sql`) weryfikujący brak kodów technicznych w wymiarach (`T01`, `T02`), spójność sumy przychodów (`T03`: `239 318 768,00 PLN`) i dostępności (`T04`: `1 242 480` pokojonocy) oraz kompletność metadanych okresu (`T05`).
- Raport Power BI Desktop (`powerbi/US-05-03/HotelGroup_US-05-03.pbix`) pracujący w trybie **Import** z zakładką **Raport operacyjny**.

## Elementy raportu i wskaźniki KPI

- **Widoczność zakresu danych (NFR-14):** dynamiczna karta prezentująca aktywny zakres filtrów, zakres zrealizowanych pobytów (`01.01.2024 – 31.12.2025`) oraz datę ostatniego odświeżenia hurtowni.
- **Dynamiczne filtry (fragmentatory):** Hotel, Rok, Miesiąc, Typ pokoju, Segment gości.
- **Karty KPI:** Obłożenie OCC % (`31,15%`), ADR (`618,28 PLN`), RevPAR (`192,61 PLN`), Przychód z pokoi (`239,32 mln PLN`), Wskaźnik anulacji % (`9,87%`).
- **Wizualizacje analityczne:** struktura przychodu wg typu pokoju, struktura przychodu wg segmentu gości, trend miesięczny przychodu i obłożenia OCC % oraz tabela operacyjna wg hotelu i typu pokoju.

## Weryfikacja

- Wszystkie 5 testów walidacyjnych SQL (`T01`–`T05`) zakończyły się statusem `PASS`.
- Sumy kontrolne i przekroje w Power BI Desktop zostały uzgodnione z wynikami zapytań SQL na bazie `hotelgroup_dw` z dokładnością do 0,01 PLN.