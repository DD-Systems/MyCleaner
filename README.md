# DDSystems // MATRIX SERVICE CONSOLE

Terminalno-serwisowa konsola do diagnostyki i naprawy Windows 10/11.

## Zakres

- `Czyszczenie`: pliki tymczasowe, cache Windows Update, Prefetch, Recent, WER, DirectX Shader Cache, cache Delivery Optimization, Kosz, opcjonalnie pliki z `Pobrane` starsze niz 30 dni przez przelacznik w UI, `winget`, reset Microsoft Store
- `Instalacja`: instalacja wybranych aplikacji przez `winget`
- `Siec`: reset stacku TCP/IP, DNS, proxy, zapory, restart uslug sieciowych, raport profilu sieci
- `Wi-Fi`: lista SSID, interfejs, szczegoly profilu bez hasel
- `System`: `SFC`, `DISM`, naprawa Windows Update, punkt przywracania, spooler, autostart
- `Windows Update`: otwarcie panelu, skanowanie, raport lokalnego stanu komponentow
- `Diagnostyka`: szybka diagnostyka, raport systemu, eksport logu
- `Szukaj`: wyszukiwanie plikow i folderow po nazwie lub wzorcu z raportem HTML

## Tryb Pracy

Program dziala w stylu `Tier 3 Support / Matrix`:

- minimum teorii, maksimum diagnostyki wykonawczej
- priorytet dla narzedzi natywnych Windows
- logi i raporty pokazuja tylko informacje istotne operacyjnie
- statusy i wpisy sa filtrowane pod katem: `SUCCESS`, `WARNING`, `ERROR`

## Uruchomienie

1. Uruchom `uruchom.cmd` lub `MyCleaner.vbs`
2. Potwierdz UAC
3. Pracuj na koncie z uprawnieniami administratora, jesli wykonujesz operacje naprawcze

## Raporty i Logi

- raporty sa zapisywane w `windows-cleaner\reports`
- raporty i eksport logu sa generowane jako `HTML`
- podglad logu w aplikacji jest kolorowany:
- zielony: sukces
- zolty: ostrzezenie
- czerwony: blad

## Zasoby Operacyjne

- `MATRIX-TIER3-PROCEDURY.md`: playbook diagnostyczno-naprawczy dla pracy `Tier 3`
- `OMNI-CORE-PROTOKOL.md`: protokol odpowiedzi i standard pracy `DDSystems Omni-Core`
- `scripts\wifi-self-heal.ps1`: autonomiczna procedura naprawy losowego rozlaczania Wi-Fi pod obciazeniem

## Standard Analizy Serwisowej

Kazdy problem systemowy powinien byc analizowany wedlug schematu:

1. `ANALIZA`: techniczna przyczyna problemu
2. `ANALIZA STATUSU`: co dzieje sie w tle systemu
3. `PROCEDURA`: konkretne kroki naprawcze
4. `KOD NAPRAWCZY`: gotowy blok `CMD` lub `PowerShell`
5. `WERYFIKACJA`: jak potwierdzic skutecznosc

Szczegolowy playbook znajduje sie w pliku `MATRIX-TIER3-PROCEDURY.md`.

## Zasady Operacyjne

- najpierw diagnostyka i naprawa, dopiero potem reset systemu
- brak zewnetrznych narzedzi, jesli problem da sie rozwiazac natywnie
- przy problemach BSOD wymagane sa kody `STOP`, nazwa bledu i najlepiej analiza `.dmp`
- przy zmianach w rejestrze zawsze wykonaj kopie zapasowa

## Wi-Fi

Reczne polecenie podgladu profilu Wi-Fi:

```cmd
netsh wlan show profile name="TUTAJ_WPISZ_NAZWE"
```

## Aktywacja Office

Legalne metody aktywacji i diagnostyki opisano w pliku `manualne-aktywacje-office.txt`.
Projekt nie zawiera instrukcji obchodzenia licencji ani nieautoryzowanych aktywatorow.
