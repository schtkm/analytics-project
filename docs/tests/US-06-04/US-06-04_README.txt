US-06-04 | HotelGroup | Dokumentacja testów wydajności
Data wykonania: 10.12.2026

**Cel:** Weryfikacja wydajności dashboardów US-05-01 i US-05-03 w Power BI Desktop.

**Środowisko testowe:**
- PostgreSQL 17, Docker, Power BI Desktop.
- 8 hoteli, 140 847 rezerwacji z 30 miesięcy.
- Testy jakości danych DQ-01–DQ-10 zakończone pozytywnie.

**Zawartość katalogu:**
- US-06-04_raport_testow_wydajnosci.md — raport główny.
- 6 plików JSON — pomiary z Analizatora wydajności Power BI.
- 2 pliki CSV — zestawienia wyników.
- US-06-04_widok_US-05-01.sql — definicja widoku raportowego.

**Wyniki:**
- US-05-01: reakcje wizualizacji na testowane operacje 148–155 ms.
- US-05-03: reakcje wizualizacji na testowane operacje 225–439 ms.
- Średni czas otwierania US-05-01: 11,88 s.
- Średni czas otwierania US-05-03: 12,77 s.

**Wniosek:** Wszystkie badane operacje filtrowania i odświeżania wizualizacji spełniły limit 5 sekund. Czas uruchamiania plików Power BI Desktop przekroczył 5 sekund i został udokumentowany oddzielnie.
