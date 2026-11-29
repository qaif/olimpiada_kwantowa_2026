# Operacje: kopie zapasowe, monitoring, alarmy, CI/CD, 2FA, drugi konkurs

Dokument dla osoby, która utrzymuje działający serwis – nie dla programisty i nie dla
koordynatora. Odpowiada na pięć pytań, które padają w tej kolejności:

1. **czy przeżyjemy utratę serwera** (kopie zapasowe i odtwarzanie),
2. **skąd się dowiemy, że coś nie działa** (monitoring i alarmy),
3. **jak wjeżdża nowa wersja** (CI/CD),
4. **jak chronione są konta z dostępem do cudzych danych** (2FA),
5. **jak dołożyć drugi konkurs, nie ruszając pierwszego** (§ 6).

Dalej są dwie listy kontrolne: **incydentu** (§ 7) – do otwarcia wtedy, gdy nie ma czasu czytać
reszty – oraz **wdrożenia etapu 2** (§ 8), do przejścia po każdym wydaniu z serii E–K.

Adres produkcyjny: `olimpiadakwantowa.pl` (169.58.242.197), katalog `/opt/olimpiada`,
wdrożenie `scripts/deploy.sh` z kluczem `~/.ssh/olimpiada_deploy`.

Od § 9 sekcje opisują kolejne wydania i funkcje. **Numerów się nie przenumerowuje** – kod i inne
dokumenty odsyłają do „OPERACJE § N” – więc nowa sekcja dostaje następny wolny numer i staje na swoim
miejscu w kolejności. Luka w numeracji (jeśli się pojawi) to numer zajęty przez pracę w toku na innej
gałęzi.
Kolejność i odwołania pilnuje test `apps/core/tests/test_docs_section_refs.py`.

## Funkcje i flagi

Spis przełączników: co włącza daną funkcję, jaka jest wartość domyślna i gdzie jest opis operatora.
**Flaga konkursu** siedzi w `feature_flags` wiersza konkursu (`/admin/ → Konkursy`, § 6.4) i ma
wartość domyślną w `FEATURE_DEFAULTS` (`backend/apps/tenancy/models.py`); **`.env`** to przełącznik
instalacji w `/opt/olimpiada/.env` albo zmienna skryptu wdrożenia (zmiana = wdrożenie). Kolumna
„Produkcja” to stan znany na 5.10.2026 (wydanie v0.47.2) albo zapisany w dokumentacji – „—” znaczy
„nie opisano”, a nie „wyłączone”. Bieżący stan flag:

```sh
docker compose exec -T web python manage.py shell -c "from apps.tenancy.models import Competition as C; [print(c.slug, c.feature_flags) for c in C.objects.order_by('pk')]"
```

Tabelę pilnuje test `apps/core/tests/test_docs_features_table.py`: każda flaga z `FEATURE_DEFAULTS`
musi mieć wiersz z poprawną wartością domyślną, a każda flaga z tabeli – istnieć w kodzie.

<!-- funkcje-i-flagi: początek (wiersz na przełącznik; test porównuje z FEATURE_DEFAULTS) -->
| Funkcja | Przełącznik | Rodzaj | Domyślnie | OPERACJE | Produkcja (5.10.2026, v0.47.2) |
|---|---|---|---|---|---|
| Logowanie dwuskładnikowe (2FA) | `TWO_FACTOR_ENABLED` | `.env` | wył. | § 5.1a, § 41 | wył. |
| 2FA: role z wymogiem, okres przejściowy, zapamiętanie urządzenia | `TWO_FACTOR_REQUIRED_ROLES`, `TWO_FACTOR_GRACE_DAYS`, `TWO_FACTOR_REMEMBER_DAYS` | `.env` | superkoordynator, admin / 14 dni / 7 dni | § 41.1 | bez znaczenia (2FA wył.) |
| Autoryzacja po członkostwach w konkursie | `memberships_enforced` | flaga konkursu | wył. | § 6.1, § 6.4 | nowy konkurs dostaje ją włączoną (§ 6) |
| Ekran „Ustawienia konkursu” | `competition_settings_page` | flaga konkursu | wył. | § 6.4 | — |
| Konkursy pod prefiksem ścieżki (gospodarz) | `path_prefix_routing` | flaga konkursu | wył. | § 6.4, § 6.6 | — |
| Zakładanie konkursów z panelu | `competition_creation` | flaga konkursu | wył. | § 6.5 | — |
| Konkursy w subdomenach platformy | `PLATFORM_SUBDOMAINS` | `.env` | wył. | § 6.5 | — |
| Opiekun szkolny | `supervisor_role` | flaga konkursu | wł. | — | — |
| Reklamacje | `appeals` | flaga konkursu | wł. | — | — |
| Dyplomy i zaświadczenia | `certificates` | flaga konkursu | wł. | — | — |
| Zgody z bazy (per konkurs) | `per_competition_consents` | flaga konkursu | wył. | § 8.5 | kwantowa: wył. (§ 8.5, D8) |
| Teksty dyplomów z szablonów | `document_templates` | flaga konkursu | wył. | § 8.5 | kwantowa: wył. (§ 8.5) |
| Marka konkursu w listach | `competition_branding_in_mail` | flaga konkursu | wył. | § 8.5 | kwantowa: wył. (§ 8.5) |
| Uprawnienia `/cms/` per konkurs (stara droga) | `scoped_cms_permissions` | flaga konkursu | wył. | § 6.7, § 8.5 | kwantowa: wył. (§ 8.5) |
| Własne regiony / kraje | `custom_regions` | flaga konkursu | wył. | § 8.5, § 27 | kwantowa: wył. (§ 8.5) |
| Typy placówek | `institution_types` | flaga konkursu | wył. | § 8.5 | kwantowa: wył. (§ 8.5) |
| Własny wykaz placówek | `custom_school_directory` | flaga konkursu | wył. | § 8.5 | kwantowa: wył. (§ 8.5) |
| Edytor przebiegu zawodów | `process_editor` | flaga konkursu | wył. | § 8.5 | kwantowa: wył. (§ 8.5) |
| Kategorie uczestników | `categories` | flaga konkursu | wył. | § 8.5 | kwantowa: wył. (§ 8.5) |
| Wagi zadań i remisy | `weighted_scoring` | flaga konkursu | wył. | § 8.5 | kwantowa: wył. (§ 8.5) |
| Role recenzenckie | `reviewer_roles` | flaga konkursu | wył. | § 8.5 | kwantowa: wył. (§ 8.5) |
| Zgłoszenia drużynowe | `team_entries` | flaga konkursu | wył. | § 8.5 | kwantowa: wył. (§ 8.5) |
| Wielojęzyczność treści CMS | `content_translations` | flaga konkursu | wył. | § 8.5, § 26.4 | kwantowa: wył. (§ 8.5) |
| Wielojęzyczność drzewa stron Wagtaila | `WAGTAIL_I18N_ENABLED` | `.env` | wył. | § 8.5, § 26.4 | wył. (`docs/tasks/DJ-02.md`) |
| Pula połączeń z Postgresem | `DB_POOL` | `.env` | wł. (poza Celery) | § 11.2 | — |
| Cache całych stron publicznych | `PAGE_CACHE_ENABLED` | `.env` | wł. (poza `DEBUG`) | § 13 | — |
| Forum uczestników | `participant_forum` | flaga konkursu | wył. | § 6.4 | — |
| Zaświadczenia o statusie ucznia | `student_status_certificate` | flaga konkursu | wył. | § 6.4, § 15 | — |
| Materiały z warsztatów | `workshop_materials` | flaga konkursu | wył. | § 6.4, § 16 | — |
| Ocena AI | `ai_grading` | flaga konkursu | wył. | § 6.4, § 17 | — |
| Wersja porównawcza `dj.` (django CMS) | `DJCMS_ENABLED` | `.env` | wył. | § 22.1 | — |
| Serwis publiczny na django CMS | `DJCMS_PRIMARY` | `.env` | wył. | § 22.8, § 22.9 | — |
| Rozmowy wideo Jitsi z przepustką JWT | `JITSI_JWT_APP_SECRET` | `.env` | puste | § 25.2 | — |
| Delegacje krajowe | `Competition.registration_mode` = `DELEGATIONS` | pole konkursu | `OPEN` | § 28 | — |
| Statystyki szkół | `school_statistics` | flaga konkursu | wył. | § 29 | — |
| Formalności uczniów w panelu nauczyciela | `supervisor_class_details` | flaga konkursu | wył. | § 29 | — |
| Motyw serwisu z panelu | `themes` | flaga konkursu | wył. | § 30 | iqo: aktywny motyw IQO Quantum 1.1.2 (motyw działa też bez flagi, § 30) |
| Logistyka finału / etapu stacjonarnego | `onsite_logistics` | flaga konkursu | wył. | § 8.5, § 31 | kwantowa: wył. (§ 8.5) |
| Okna czasowe etapu według stref | `stage_time_windows` | flaga konkursu | wył. | § 32 | — |
| Nakładki tłumaczeń z przeglądu | `TRANSLATION_OVERRIDES_ENABLED` | `.env` | wł. | § 33.4 | — |
| Płatności i wpisowe | `fees` | flaga konkursu | wył. | § 8.5, § 35 | kwantowa: wył. (§ 8.5) |
| Operatorzy płatności (Stripe, Przelewy24) | `STRIPE_SECRET_KEY`, `P24_SANDBOX` | `.env` | puste / wył. | § 35.1 | — |
| Webinary w LiveKit | `webinars` | flaga konkursu | wył. | § 6.4, § 36 | wył. |
| Serwer LiveKit (webinary, rozmowy, nadzór) | `LIVEKIT_URL` | `.env` | puste | § 36.2 | skonfigurowany, na tym samym hoście |
| Sygnalizacja LiveKit przez Caddy (wariant „ten sam host”) | `LIVEKIT_PROXY` | `.env` | wył. | § 36.2 | wariant „ten sam host” (§ 36.2) |
| Medale i ranking krajów | `medals` | flaga konkursu | wył. | § 37 | — |
| Sieć absolwentów i mentoring | `alumni` | flaga konkursu | wył. | § 38 | — |
| Nadzór zdalny etapów online | `proctoring` | flaga konkursu | wył. | § 39 | — |
| Notatniki kwantowe (JupyterLite, piaskownica) | `quantum_notebooks` | flaga konkursu | wył. | § 40 | — |
| Laboratorium notatników na osobnym hoście | `NOTEBOOK_LAB_HOST` | `.env` | puste (ta sama domena) | § 40.7 | — |
| Rotacja i limit pamięci workerów `web` | `WEB_MAX_REQUESTS`, `WEB_MEM_LIMIT` | `.env` | 2000 / 2g | § 42.5 | — |
| Odświeżanie wątku wiadomości | `CHAT_POLL_SECONDS` | `.env` | 15 s | § 42.5 | — |
| Śledzenie błędów (GlitchTip) | `SENTRY_DSN` | `.env` | puste (wył.) | § 44.2 | nie uruchomione |
| Blok proxy `errors.<domena>` dla GlitchTipa | `ERRORS_PROXY` | `.env` | wył. | § 44.2 | wył. (GlitchTip nie uruchomiony) |
| Błędy JavaScriptu do GlitchTipa | `SENTRY_BROWSER` | `.env` | wył. | § 44.6 | wył. |
| Kontrola dymna po wdrożeniu | `DEPLOY_SMOKE` | zmienna `scripts/deploy.sh` | `1` (kontrola + wycofanie) | § 48.1 | — |
| Wdrożenie przez konto z sudo (bez logowania roota) | `DEPLOY_SUDO` | zmienna `scripts/deploy.sh` | `auto` (sudo, gdy cel to nie `root@`) | § 4.4 | — (produkcja: `root@`) |
| Domeny nadawcy przekaźnika poczty | `ALLOWED_SENDER_DOMAINS` | `.env` | `SITE_DOMAIN` | § 9.7, § 49 | — |
| Podsieć sieci `mail` (klienci przekaźnika poczty) | `MAIL_SUBNET` | `.env` | 172.30.10.0/24 | § 54.2 | — (dawne `MAIL_CLIENT_NETWORKS` nie jest czytane) |
| Poczta zwrotna (bounce) | `MAIL_BOUNCE_TARGET` | `.env` | `capture` (compose; skrypt bez zmiennej – `discard`) | § 49.7, § 52 | `discard` do wdrożenia MAIL-02 |
| Odbicia w aplikacji: baner, lista koordynatora, wstrzymanie | `EMAIL_BOUNCE_TRACKING` | `.env` | wł. (compose), wył. (bez compose) | § 52 | — |
| Blokada domen bez MX/A w formularzach adresu | `EMAIL_DOMAIN_DNS_CHECK` | `.env` | wł. | § 52.1 | — |
| Bramka „Uzupełnij zgody” dla uczestników | `CONSENT_GATE_ENABLED` | `.env` | wł. | § 51 | — (nowe w CONS-01) |
| Edytor LaTeX webTEX (pisanie i składanie rozwiązań) | `latex_editor` | flaga konkursu | wył. | § 55 | — |
| Mapa uczestników w sekcji „Dokumenty” | `participant_map` | flaga konkursu | wył. | § 58 | kwantowa: włącza koordynator albo `participant_map kwantowa --enable` (§ 58) |
| Host i klucz edytora LaTeX | `WEBTEX_HOST`, `WEBTEX_SHARED_KEY` | `.env` | puste (wył.) | § 55.1 | — |
| Udostępnianie linków / asystent AI w edytorze LaTeX | ustawienia etapu (`/coordinator/stages/<id>/latex/`) | pole etapu | wył. / wył. | § 55.3 | — |
| Historia wersji w edytorze LaTeX: przechowywanie, limit na projekt | `WEBTEX_HISTORY_KEEP_DAYS`, `WEBTEX_HISTORY_MAX_MB` | `.env` | 365 dni, 100 MB | § 55.5 | — |
<!-- funkcje-i-flagi: koniec -->

---

## 1. Kopie zapasowe

### 1.1. Co jest kopiowane i dlaczego akurat to

| Co | Skąd | Do czego bez tego nie wrócimy |
|----|------|-------------------------------|
| Baza (`pg_dump -Fc`) | usługa `db` | konta, zgłoszenia, oceny, decyzje komisji, audyt |
| Kubełek `submissions` | MinIO | **prace uczestników** – w bazie są tylko ich metryki |
| Kubełek `public-media` | MinIO | obrazy i dokumenty z CMS-u |
| Baza `olimpiada_djcms` (`pg_dump -Fc`) – **tylko przy `DJCMS_ENABLED=1`** | usługa `db` | strony, wtyczki i wersje redakcji wersji porównawczej `dj.` (§ 22) |
| Wolumen `djcms_media` (`tar` z kontenera `djcms`) – **tylko przy `DJCMS_ENABLED=1`** | usługa `djcms` | obrazy wgrane przez redaktorów `dj.` (filer) |
| Wolumen `webtex_data`: migawka `webtex.db` (`VACUUM INTO`) + `projects/` – **tylko przy profilu `latex`** | usługa `webtex` | **niezłożone szkice** uczestników w edytorze LaTeX, konta i powiązania edytora z platformą (§ 55) |

Czego **nie** kopiujemy i dlaczego: obrazu aplikacji (odtwarza go `git` + `docker build`),
certyfikatów TLS (Caddy wystawia je na nowo w kilka sekund), kluczy DKIM (odtworzenie znaczy
wpis w DNS-ie, opisany w `mail-dns.txt` na serwerze) i wolumenu Redisa (to cache i broker –
po odtworzeniu odbudowuje się sam, a zadania w kolejce w scenariuszu awaryjnym i tak są
nieaktualne).

### 1.2. Jak to działa

`scripts/backup.sh`, uruchamiany przez crona hosta o **3:15** (wpis `/etc/cron.d/olimpiada-backup`
zakłada `scripts/deploy.sh` w kroku 8/8; przebieg loguje się do `/var/log/olimpiada-backup.log`):

1. `pg_dump -Fc` z kontenera `db` → plik lokalny,
2. `mc mirror` obu kubełków MinIO → katalog lokalny → `tar`,
3. **szyfrowanie** obu paczek: `gpg --symmetric --cipher-algo AES256` hasłem `BACKUP_PASSPHRASE`
   z `.env`,
4. wysyłka `rclone` **poza serwer** – do kubełka S3-kompatybilnego u innego dostawcy (§ 1.3) albo na
   **Dysk Google** konta Fundacji (§ 1.6) – do `daily/`, pierwszego dnia miesiąca także do
   `monthly/`; po wysyłce `rclone check` porównuje rozmiar i sumę kontrolną każdej paczki po tamtej
   stronie,
5. retencja: zdalnie 30 dni w `daily/` i 365 dni w `monthly/` (`REMOTE_DAILY_KEEP_DAYS`,
   `REMOTE_MONTHLY_KEEP_DAYS`), lokalnie 7 dni (`LOCAL_KEEP_DAYS`); zdalna rusza **wyłącznie** po
   udanej i sprawdzonej wysyłce,
6. meldunek do aplikacji: `manage.py record_backup_status --ok --offsite` (kopia jest też poza
   serwerem) albo `--ok` (kopia wyłącznie lokalna).

**Wersja porównawcza `dj.` (§ 22).** Przy `DJCMS_ENABLED=1` w `.env` i istniejącej bazie
`olimpiada_djcms` dochodzą podkroki: **1b** – `pg_dump -Fc` tej bazy (kontem aplikacji) →
`djcms-db-<stamp>.dump.gpg`, **2b** – `tar` wolumenu `djcms_media` z działającego kontenera `djcms`
→ `djcms-files-<stamp>.tar.gpg`. Obie paczki mają ten sam znacznik co kopia główna, to samo
szyfrowanie, tę samą wysyłkę (`daily/`, `monthly/`, `rclone check`) i retencję. Bez przełącznika
skrypt nie wykonuje **żadnego** polecenia djcms (także zapytania o bazę) – po wyłączeniu `dj.`
(§ 22.6) ostatnią kopią jego danych jest kopia z ostatniej nocy przed wyłączeniem. Awaria po
stronie `dj.` (djcms nie działa, zrzut albo `tar` nieudany) **nie zatrzymuje** kopii głównej –
ta powstaje i wyjeżdża – ale przebieg kończy się kodem 1 i meldunkiem `--failed` z notatką „kopia
główna … jest, kopia dj. NIE: …”, czyli po 36 h alarmem watchdoga. `DJCMS_ENABLED=1`, a bazy
jeszcze nie ma (przed pierwszym wdrożeniem z `dj.`) – tylko wpis w logu, bez błędu.

**Edytor LaTeX webTEX (§ 55).** Przy profilu `latex` w `COMPOSE_PROFILES` (z `.env` albo ze
środowiska – ta sama wartość, której używa compose; także `*`) dochodzi podkrok **2c**: w działającym
kontenerze `webtex` spójna migawka bazy SQLite (`node:sqlite`, `VACUUM INTO` – odpowiednik
`sqlite3 .backup`: jedna transakcja odczytu, z zawartością pliku `-wal`, bez zatrzymywania edytora)
i `tar` z `/data` (migawka jako `webtex.db` + `projects/`) → `webtex-<stamp>.tar.gpg`. Katalogów
`compiles/` i `outputs/` nie kopiujemy – edytor odtwarza je przy następnej kompilacji. Ten sam
znacznik, szyfrowanie, wysyłka, `rclone check` i retencja co pozostałe paczki. Bez profilu skrypt nie
wykonuje **żadnego** polecenia webtex. Kontener `webtex` nie działa, a wolumen `webtex_data` istnieje,
albo migawka / `tar` się nie udały – kopia główna powstaje i wyjeżdża, ale przebieg kończy się kodem 1
i `--failed` z notatką „kopia główna … jest, kopia webTEX NIE: …”. Profil jest, a wolumenu jeszcze
nie ma (przed pierwszym `up` edytora) – wpis w logu, bez błędu. Odtwarzanie: § 55.4.

Miejsce wybiera `BACKUP_REMOTE_TYPE=s3|drive|none`; bez tej zmiennej: `s3`, gdy jest
`BACKUP_REMOTE_URL`, `drive`, gdy jest token Dysku (`secrets/rclone/rclone.conf` albo
`BACKUP_DRIVE_TOKEN`), w pozostałych przypadkach `none`. Kod: `scripts/lib/backup_offsite.sh`
(wspólny dla `backup.sh` i `restore.sh`).

**Bez kopii zdalnej skrypt robi wyłącznie kopię lokalną** i mówi o tym na stdout. Taka kopia
chroni przed „skasowałem nie tę edycję”, ale ginie razem z serwerem – czyli nie chroni przed tym,
przed czym kopie zapasowe mają chronić.

**Skonfigurowana, a nieudana wysyłka to nieudana kopia.** Skrypt kończy się kodem 1 i melduje
`--failed` z notatką („kopia lokalna … jest, poza serwer NIE dotarła: …”), więc znacznik ostatniej
kopii się nie przesuwa i po 36 h watchdog wysyła „brak świeżej kopii zapasowej” razem z tą
notatką. Kopia lokalna z tej nocy zostaje na dysku, a stare kopie zdalne nie są kasowane.

### 1.3. Konfiguracja (co wpisać w `.env` na serwerze)

`BACKUP_PASSPHRASE` generuje `scripts/deploy.sh` przy pierwszym przebiegu i **nie wypisuje go
w logu** (ten log bywa logiem GitHub Actions). Odczytaj je raz i zapisz w menedżerze haseł:

```bash
ssh -i ~/.ssh/olimpiada_deploy root@olimpiadakwantowa.pl 'grep BACKUP_PASSPHRASE /opt/olimpiada/.env'
```

> **Utrata tego hasła = utrata wszystkich kopii.** Nikt go nie odzyska: paczki są zaszyfrowane
> symetrycznie, a hasła nie ma nigdzie poza `.env` na serwerze i Twoim menedżerem haseł.
> Odwrotna strona tej samej monety: hasło leży na tym samym serwerze, co dane, więc chroni kopię
> **u dostawcy zewnętrznego**, a nie przed kimś, kto przejął serwer. To jest zamierzony zakres.

Kopia poza serwerem – **wariant S3** poniżej; **wariant Dysk Google** (konto Fundacji, bez
płatnego kubełka) opisuje § 1.6. Dla S3 cztery wartości wpisuje się ręcznie (deploy zostawia je
w `.env` zakomentowane):

```ini
BACKUP_REMOTE_URL=https://s3.eu-central-003.backblazeb2.com
BACKUP_ACCESS_KEY=...
BACKUP_SECRET_KEY=...
BACKUP_BUCKET=olimpiada-backup
# opcjonalne, część dostawców wymaga:
BACKUP_REMOTE_REGION=eu-central-003
BACKUP_REMOTE_PROVIDER=Other
```

Sprawdzeni dostawcy (wymagany wyłącznie interfejs zgodny z S3):

| Dostawca | Endpoint | Uwagi |
|----------|----------|-------|
| **Backblaze B2** | `https://s3.<region>.backblazeb2.com` | najtańszy w tej klasie; `BACKUP_REMOTE_PROVIDER=B2` |
| **Hetzner Object Storage** | `https://<region>.your-objectstorage.com` | serwerownia w UE (Falkenstein/Helsinki) |
| **Contabo Object Storage** | `https://<region>.contabostorage.com` | ten sam dostawca, co serwer – **wybierz inny region** niż ten, w którym stoi maszyna |

Klucz dostępowy załóż **tylko do zapisu i odczytu tego jednego kubełka**. Klucz z uprawnieniami do
kasowania po stronie dostawcy nie jest potrzebny do niczego poza retencją – a retencję można
zostawić regułom lifecycle dostawcy i odebrać kluczowi prawo `DeleteObject`. Wtedy ktoś, kto
przejmie serwer, nie skasuje kopii tym samym kluczem, którym je wysyłał.

### 1.4. Conocny test odtwarzania

`scripts/backup_verify.sh`, **codziennie o 4:40** (do 4.10.2026 – w niedzielę): rozszyfrowuje
najnowszą kopię strumieniem prosto do **tymczasowego** kontenera Postgresa (dane na `tmpfs`, sieć
bez wyjścia, kontener kasowany bezwarunkowo), czyta w całości paczkę plików i uruchamia na
odtworzonej bazie **wdrożoną wersję aplikacji**: migracje, liczności tabel kluczowych względem bazy
żywej, czytelność każdego modelu, sekwencje, odszyfrowanie pól Fernet, próbka plików prac w paczce.
Wynik: `/healthz/` i `/status.json` (`backup_restore_check`), list alarmowy przy porażce,
`manage.py restore_check show`. Pełny opis, odczyt wyniku i postępowanie przy porażce: **§ 43**.

Gdy obok sprawdzanej paczki leży `djcms-db-<ten sam stamp>.dump.gpg` (kopia z `dj.`), ten sam
tymczasowy Postgres dostaje drugą bazę: `pg_restore` i wymóg co najmniej jednej strony
w `cms_page`; paczka `djcms-files-<stamp>.tar.gpg` musi się rozszyfrować i dać przeczytać
w całości (`tar -tf`). Brak paczki plików przy obecnej bazie, zero stron albo nieudany
`pg_restore` = test nieudany (sprawdzenia `djcms_db` / `djcms_files`, § 43.3). Kopie przedwdrożeniowe
`djcms-db-pre-*.dump` nie biorą w tym udziału.

Paczki `webtex-<stamp>.tar.gpg` (szkice edytora LaTeX) conocny test **nie sprawdza** – ich
czytelność sprawdza się ręcznie (§ 55.4, krok 2: rozszyfrowanie i `tar -tvf`).

Po co, skoro `backup.sh` kończy się bez błędu: „`pg_dump` zwrócił 0” nie znaczy „z tej paczki da
się odtworzyć olimpiadę”. Kopia potrafi być pusta, obcięta albo zaszyfrowana hasłem, którego nikt
już nie zna – i każdy z tych przypadków wychodzi dopiero przy odtwarzaniu.

### 1.5. Podgląd stanu

```bash
# na serwerze
docker compose exec web python manage.py record_backup_status --show
ls -lh /opt/olimpiada-backups/
tail -50 /var/log/olimpiada-backup.log
```

`/status.json` (publiczny) niesie `backup_last_ok`, `backup_last_verified` i `backup_offsite`
(ostatnia kopia wyjechała poza serwer i zgadza się tam suma kontrolna, nie starsza niż 36 h) jako
**wartości logiczne**, a `backup_restore_check` (także w `/healthz/`) – poziom ostatniego testu
odtwarzania: `ok|failed|stale|unknown` (§ 43.3). Dat tam nie ma świadomie: strona jest publiczna, a data ostatniej kopii mówi obcemu,
kiedy uderzenie zaboli najbardziej.


### 1.6. Kopia poza serwerem na Dysku Google (prośba organizatora z 25.09.2026)

Drugie – obok kubełka S3 z § 1.3 – miejsce na kopię poza serwerem: **Dysk Google konta Fundacji**
(Workspace `qaif.org`). Kopie są małe (ok. 50 MB na noc), więc płatny kubełek nie jest potrzebny.
Instrukcja krok po kroku dla organizatora (bez tła technicznego) jest też w
`PODRECZNIK-ADMINISTRATORA.md` § 6.4 – te same polecenia.

#### 1.6.1. Co leży na Dysku i kto może to przeczytać

| Folder na Dysku | Co | Jak długo |
|---|---|---|
| `Olimpiada-kopie-zapasowe/daily/` | co noc dwie paczki: `db-<data>.dump.gpg` (baza – konta, zgłoszenia, oceny, decyzje komisji, audyt) i `files-<data>.tar.gpg` (prace uczestników i pliki CMS-u) | 30 dni |
| `Olimpiada-kopie-zapasowe/monthly/` | te same paczki z pierwszego dnia każdego miesiąca | 365 dni |

Obie paczki są **zaszyfrowane na serwerze, przed wysyłką** (`gpg`, AES-256) hasłem
`BACKUP_PASSPHRASE`. Google przechowuje wyłącznie szyfrogram – nie przeczyta z niego ani jednego
nazwiska. Odwrotna strona: **bez tego hasła kopie są bezużyteczne** także dla nas. Hasło musi
leżeć w menedżerze haseł Fundacji (§ 1.3), osobno od konta Google – ktoś, kto ma dostęp do
Dysku, nie powinien mieć przy okazji hasła.

Miejsce na Dysku: ok. **50 MB × (30 kopii dziennych + 12 miesięcznych) ≈ 2 GB**. Paczka plików
rośnie razem z liczbą oddanych prac (jest co noc pełna) – w sezonie zawodów policz raczej
100–200 MB na noc, czyli 4–8 GB. Kosz nie jest używany (§ 1.6.5), więc to jest cała zajętość.

#### 1.6.2. Założenia (dlaczego tak, a nie inaczej)

- **Zakres `drive.file`** (najmniejszy możliwy): rclone widzi i może zmieniać **wyłącznie pliki
  i foldery, które sam założył**. Token, który wycieknie z serwera, nie otwiera reszty Dysku
  Fundacji – ani dokumentów, ani cudzych folderów. Konsekwencja: folderu **nie zakłada się ręcznie**
  w przeglądarce. Zakłada go rclone przy pierwszej wysyłce (`Olimpiada-kopie-zapasowe` w „Mój
  dysk”; inna nazwa: `BACKUP_DRIVE_FOLDER`). Folder założony ręcznie byłby dla rclone niewidoczny,
  więc `root_folder_id` przy tym zakresie nie ma zastosowania i skrypt go nie używa.
- **Token w pliku, nie w `.env`** – świadomy wyjątek od zasady „sekrety wyłącznie w `.env`”.
  Token OAuth to para: `access_token` (ważny godzinę) i `refresh_token` (długi). rclone przy
  każdym przebiegu wymienia go na świeży i **zapisuje wynik do swojego pliku konfiguracji**.
  Do zmiennej środowiskowej zapisać nie umie, a zmienna ma w rclone pierwszeństwo przed plikiem,
  więc token trzymany tylko w `.env` przykrywałby odświeżony. Poza tym `.env` trafia do
  kontenerów `web`/`worker`/`beat` (`env_file`) – token w pliku nie trafia nigdzie poza rclone.
  - plik: **`/opt/olimpiada/secrets/rclone/rclone.conf`**, właściciel `root`, katalogi `secrets/`
    i `secrets/rclone/` – `700`, plik – `600` (skrypt pilnuje tego przy każdym przebiegu);
  - do kontenera rclone montowany jest **katalog** `secrets/rclone` (rclone zapisuje przez plik
    tymczasowy i `rename`, co na pojedynczym zamontowanym pliku się nie udaje);
  - krok 2/8 wdrożenia omija `secrets/` tak samo jak `.env`; w repozytorium jest w `.gitignore`.
  - Alternatywa dla administratora: `BACKUP_DRIVE_TOKEN='{"access_token":…}'` w `.env` (koniecznie
    w apostrofach). Skrypt przepisuje go do pliku przy pierwszym przebiegu i ponownie **tylko**
    wtedy, gdy w `.env` pojawi się token z innym `refresh_token` (nowa autoryzacja).
- **Klient OAuth**: domyślnie wbudowany klient rclone (wspólny limit zapytań wszystkich
  użytkowników rclone – przy dwóch paczkach na noc bez znaczenia). Własny klient (§ 1.6.7) jest
  opcjonalny.

#### 1.6.3. Uruchomienie – zalecane: autoryzacja na serwerze, token nigdy niewyświetlany

Token powstaje na serwerze i trafia **potokiem prosto do pliku** – nie pojawia się na ekranie,
w schowku, w historii ani w żadnej wiadomości. Przeglądarka organizatora dociera do rclone na
serwerze tunelem SSH (rclone po zalogowaniu przekierowuje Google na `http://127.0.0.1:53682/`).

1. **Tunel** – na własnym komputerze (Windows: PowerShell; Mac/Linux: terminal), sesja zostaje
   otwarta do końca:

   ```bash
   ssh -L 53682:127.0.0.1:53682 root@olimpiadakwantowa.pl
   ```

2. **Autoryzacja** – w tej samej sesji, już na serwerze:

   ```bash
   cd /opt/olimpiada
   docker run --rm --network host rclone/rclone:1.69 authorize drive --drive-scope drive.file --auth-no-open-browser \
     | grep -o '{.*}' | scripts/backup.sh --drive-token
   ```

   Na ekranie pojawi się link `http://127.0.0.1:53682/auth?state=…` – otwórz go w przeglądarce
   **na swoim komputerze** (tunel zaprowadzi go na serwer). Dalej:
   - wybierz konto **Fundacji w domenie `qaif.org`** (to samo, na które ma trafiać kopia – nie
     prywatne konto Gmail),
   - ekran zgody Google: aplikacja „rclone” prosi o dostęp typu *„Wyświetlanie, edytowanie,
     tworzenie i usuwanie tylko tych plików z Dysku Google, których używasz w tej aplikacji”* –
     to jest właśnie zakres `drive.file`. Jeśli ekran prosi o dostęp do **wszystkich** plików,
     przerwij: w poleceniu zabrakło `--drive-scope drive.file`,
   - „Zezwól”. Przeglądarka pokaże „Success”, a terminal: `Zapisano token Dysku Google:
     /opt/olimpiada/secrets/rclone/rclone.conf`.

   `--network host` jest potrzebne, bo rclone nasłuchuje na `127.0.0.1` i opublikowany port
   kontenera by do niego nie doszedł. Port 53682 musi być na serwerze wolny (nic go nie używa).
   Jeśli Workspace ma zablokowane aplikacje zewnętrzne, Google pokaże „Dostęp zablokowany” –
   administrator Workspace zezwala na rclone w *Konsola administracyjna → Bezpieczeństwo → Dostęp
   do danych i kontrola → Ustawienia API → Zarządzaj dostępem aplikacji innych firm* (albo
   korzystamy z własnego klienta, § 1.6.7).

3. **Test** (bez czekania na noc) – plik próbny zapisany, wylistowany, odczytany i skasowany:

   ```bash
   scripts/backup.sh --offsite-test
   ```

   Oczekiwane zakończenie: `Test udany: zapis, lista, odczyt i kasowanie działają.`

4. **Pierwsza prawdziwa kopia i test odtwarzania** (kilka minut; kolejne robi cron o 3:15):

   ```bash
   scripts/backup.sh
   scripts/backup_verify.sh
   docker compose exec web python manage.py record_backup_status --show
   ```

   `backup.sh` kończy się `Gotowe: kopia lokalna + poza serwerem, zweryfikowana sumą kontrolną`,
   a `--show` pokazuje wiersz „ostatnia kopia poza serw.” z dzisiejszą datą. Zamknij sesję SSH
   (tunel jest potrzebny tylko w kroku 2).

5. **Podgląd na Dysku**: <https://drive.google.com> (konto Fundacji) → „Mój dysk” → folder
   `Olimpiada-kopie-zapasowe` → `daily/`. Pliki `.gpg` nie mają podglądu – to szyfrogram.
   Nie przenoś ani nie zmieniaj nazw tych plików: retencja szuka ich w tych miejscach.

#### 1.6.4. Wariant: autoryzacja na własnym komputerze

Gdy tunel SSH nie wchodzi w grę. Token przechodzi wtedy przez ekran i schowek organizatora –
wklej go wyłącznie w terminal serwera, nigdzie indziej (ani w maila, ani w czat, ani do asystenta).

1. Pobierz rclone dla Windows: <https://rclone.org/downloads/> → „Windows – Intel/AMD 64 bit”,
   rozpakuj ZIP (np. do `C:\rclone`).
2. W PowerShellu, w tym katalogu:

   ```powershell
   .\rclone.exe authorize "drive" --drive-scope drive.file
   ```

   Otworzy się przeglądarka – konto Fundacji i ekran zgody jak w § 1.6.3 krok 2.
3. W terminalu pojawi się `Paste the following into your remote machine --->`, pod spodem jedna
   linia `{"access_token":…}`, potem `<---End paste`. Skopiuj **tylko tę linię** (od `{` do `}`).
4. Na serwerze: `cd /opt/olimpiada && scripts/backup.sh --drive-token`, wklej linię, Enter.
5. Dalej jak w § 1.6.3, kroki 3–5. Zamknij okno PowerShella (token jest w jego historii
   przewijania) i skasuj katalog `C:\rclone`, jeśli nie będzie więcej potrzebny.

#### 1.6.5. Retencja i kosz

Retencja kasuje paczki starsze niż 30 dni (`daily/`) i 365 dni (`monthly/`) **na stałe, z pominięciem
kosza** (`use_trash=false`, zmienna `BACKUP_DRIVE_USE_TRASH`, domyślnie `false`). Powody:

- plik w koszu Dysku nadal zajmuje miejsce przez 30 dni – z koszem zajętość kopii dziennych się
  podwaja, a kosz konta Fundacji zapełnia się co miesiąc ~60 plikami `.gpg`, wśród których giną
  pliki skasowane przez ludzi,
- ochrona, którą dałby kosz, jest pozorna: przy zakresie `drive.file` ten sam token może skasować
  swoje pliki na stałe z pominięciem kosza, więc kosz nie chroni przed kimś, kto przejął serwer,
- przed błędem samej retencji chronią dwa bezpieczniki: retencja rusza **tylko po udanej
  i sprawdzonej sumą wysyłce** (dzisiejsza kopia na pewno jest po tamtej stronie), a wartości
  `REMOTE_*_KEEP_DAYS` muszą być liczbą ≥ 1 (`0` albo pusta wartość = odmowa, nic nie jest kasowane).

Ochrona przed przejęciem serwera, jeśli jest potrzebna: raz na kwartał skopiuj w przeglądarce jedną
paczkę z `monthly/` („Utwórz kopię”) do **innego** folderu. Kopia zrobiona ręcznie nie jest plikiem
rclone, więc token z serwera jej nie widzi i nie skasuje.

#### 1.6.6. Odtworzenie z Dysku

Z serwera (działającego albo nowego): `scripts/restore.sh --list`, potem
`scripts/restore.sh --fetch <plik>` (§ 2.2) – ściąga do `/opt/olimpiada-backups/` i sprawdza sumą.

Ręcznie, bez serwera: w przeglądarce pobierz parę `db-<data>.dump.gpg` i `files-<data>.tar.gpg`
z tej samej nocy, wgraj je na serwer do `/opt/olimpiada-backups/` (np. `scp`) i dalej jak w § 2.2
(`restore.sh --dry-run`, potem właściwe odtworzenie). Rozszyfrowanie wymaga `BACKUP_PASSPHRASE`.

#### 1.6.7. Opcjonalnie: własny klient OAuth w Google Cloud (Workspace `qaif.org`)

Po co: własny limit zapytań zamiast wspólnego limitu rclone, na ekranie zgody nazwa Fundacji
zamiast „rclone”, a administrator Workspace może dopuścić dokładnie tego klienta.

1. <https://console.cloud.google.com/> na koncie Fundacji → nowy projekt (np. `olimpiada-kopie`).
2. *Interfejsy API i usługi → Biblioteka* → „Google Drive API” → Włącz.
3. *Ekran zgody OAuth* (Google Auth Platform): typ użytkownika **Wewnętrzny** (*Internal*) – tylko
   konta `qaif.org`, bez weryfikacji przez Google i **bez 7-dniowego wygasania tokenów**, które
   dotyczy aplikacji zewnętrznych w stanie „Testowanie”. Zakres: `.../auth/drive.file`.
4. *Dane logowania → Utwórz dane logowania → Identyfikator klienta OAuth* → typ **Aplikacja
   komputerowa** → zapisz identyfikator klienta i tajny klucz klienta.
5. Do `/opt/olimpiada/.env`:

   ```ini
   BACKUP_DRIVE_CLIENT_ID=123456789-abc.apps.googleusercontent.com
   BACKUP_DRIVE_CLIENT_SECRET=GOCSPX-...
   ```

6. Autoryzacja jak w § 1.6.3, z identyfikatorem i kluczem w poleceniu (po `drive`):

   ```bash
   docker run --rm --network host rclone/rclone:1.69 authorize drive "$ID" "$SECRET" --drive-scope drive.file --auth-no-open-browser \
     | grep -o '{.*}' | scripts/backup.sh --drive-token
   ```

   (`ID`/`SECRET` ustaw wcześniej w tej sesji, np. `set -a; . ./.env; set +a;
   ID=$BACKUP_DRIVE_CLIENT_ID SECRET=$BACKUP_DRIVE_CLIENT_SECRET`).

**Uwaga przy zmianie klienta:** zakres `drive.file` jest przypisany do klienta OAuth. Pliki wysłane
wcześniej klientem rclone są dla nowego klienta **niewidoczne** – retencja ich nie skasuje,
a `restore.sh --list` ich nie pokaże. Po zmianie ustaw nowy folder (`BACKUP_DRIVE_FOLDER=…`),
a stary skasuj ręcznie w przeglądarce po 30 dniach (albo po roku, jeśli chcesz zachować `monthly/`).

#### 1.6.8. Zmienne

| Zmienna | Domyślnie | Znaczenie |
|---|---|---|
| `BACKUP_REMOTE_TYPE` | automatycznie | `s3`, `drive` albo `none`; potrzebna, gdy skonfigurowane są oba warianty |
| `BACKUP_DRIVE_FOLDER` | `Olimpiada-kopie-zapasowe` | folder w „Mój dysk” (albo na dysku współdzielonym); zakłada go rclone |
| `BACKUP_DRIVE_TEAM_DRIVE` | – | identyfikator dysku współdzielonego (końcówka adresu `drive.google.com/drive/folders/<ID>` dysku współdzielonego) zamiast „Mój dysk” |
| `BACKUP_DRIVE_CLIENT_ID` / `_CLIENT_SECRET` | klient rclone | własny klient OAuth (§ 1.6.7) |
| `BACKUP_DRIVE_USE_TRASH` | `false` | `true` = retencja przenosi do kosza (§ 1.6.5) |
| `BACKUP_DRIVE_TOKEN` | – | token w `.env` zamiast `--drive-token` (w apostrofach) |
| `BACKUP_DRIVE_SCOPE` | `drive.file` | nie zmieniać bez powodu |
| `REMOTE_DAILY_KEEP_DAYS` / `REMOTE_MONTHLY_KEEP_DAYS` | `30` / `365` | retencja zdalna (także S3) |

Dysk współdzielony (*shared drive*) ma tę zaletę, że kopie nie są własnością jednej osoby – przy
odejściu właściciela konta pliki zostają w organizacji. Wymaga uprawnienia „Menedżer treści” dla
konta, którym robiono autoryzację.

#### 1.6.9. Utrzymanie i awarie

- **Wygaśnięcie / cofnięcie dostępu.** Token przestaje działać, gdy ktoś usunie dostęp rclone
  na <https://myaccount.google.com/permissions>, konto Fundacji zostanie zawieszone, administrator
  Workspace zablokuje aplikację albo token nie będzie używany przez 6 miesięcy (cron używa go co
  noc). Objaw: `backup.sh` kończy się kodem 1 z `invalid_grant` w logu, po 36 h przychodzi alarm
  „brak świeżej kopii zapasowej” z notatką „poza serwer NIE dotarła”. Naprawa: § 1.6.3 kroki 1–3
  jeszcze raz (nowy token zastępuje stary; pliki na Dysku zostają widoczne, bo klient ten sam).
- **Zmiana hasła konta Google** nie unieważnia tokenu z zakresem Dysku.
- **Wyłączenie kopii na Dysk**: usuń `/opt/olimpiada/secrets/rclone/rclone.conf` (i ewentualne
  `BACKUP_DRIVE_TOKEN` z `.env`) albo ustaw `BACKUP_REMOTE_TYPE=none`, potem cofnij dostęp na
  stronie uprawnień konta Google.
- **Alarm „kopia zapasowa przestała wyjeżdżać poza serwer”**: nocna kopia lokalna się udaje, ale
  od ponad 36 h nic nie dotarło na Dysk – zwykle ktoś usunął plik tokenu albo zmienił
  `BACKUP_REMOTE_TYPE`. `/status.json` pokazuje wtedy `backup_offsite: false`.

#### 1.6.10. RODO

- **Google jest podmiotem przetwarzającym** Fundacji na podstawie umowy powierzenia Workspace
  (*Cloud Data Processing Addendum*). Sprawdź w *Konsola administracyjna → Konto → Ustawienia
  konta → Informacje prawne i zgodność*, że jest zaakceptowana, i dopisz „kopie zapasowe platformy
  (zaszyfrowane) – Google Workspace” do rejestru czynności przetwarzania (odbiorcy / miejsca
  przechowywania).
- Dane są **zaszyfrowane przed wysyłką** kluczem, którego Google nie ma (art. 32 ust. 1 lit. a
  RODO). Dla Google to nieczytelny szyfrogram; wyciek z Dysku nie jest wyciekiem danych osobowych
  w rozumieniu praktycznym, dopóki `BACKUP_PASSPHRASE` jest bezpieczne.
- **Region danych**: jeśli edycja Workspace Fundacji oferuje regiony danych (*Konsola
  administracyjna → Dane → Zgodność → Regiony danych*), ustaw „Europa” dla jednostki, w której
  jest konto robiące kopie. Jeśli edycja tego nie oferuje, dane mogą leżeć poza EOG – przekazanie
  obejmuje umowa powierzenia Google (standardowe klauzule umowne / EU-US Data Privacy Framework),
  a szyfrowanie po naszej stronie ogranicza ryzyko do minimum.
- **Retencja** kopii (30 dni / 12 miesięcy) jest ograniczona w czasie; dane usunięte z bazy
  (anonimizacja, żądanie usunięcia) znikają z kopii najpóźniej po roku – ten termin powinien być
  wpisany w politykę prywatności / rejestr.

---

## 2. Odtwarzanie

### 2.1. Zasada

`scripts/restore.sh` odtwarza **do nowej bazy i nowego kubełka**, nigdy „na miejsce”. Odtwarza się
w sytuacji, w której nikt do końca nie wie, co się stało; nadpisanie działającej bazy zrzutem
sprzed doby zamienia wtedy jeden problem w drugi, nieodwracalny.

### 2.2. Przebieg

```bash
cd /opt/olimpiada
./scripts/restore.sh --list                 # co jest, lokalnie i u dostawcy
./scripts/restore.sh --dry-run              # czy hasło pasuje i czy paczki się otwierają
./scripts/restore.sh --dump db-20260117T031500Z.dump.gpg \
                     --files files-20260117T031500Z.tar.gpg
```

Po przebiegu istnieje baza `restore_20260117_031500` i kubełek
`submissions-restore-20260117-031500`. Serwis **nadal działa na danych bieżących**.

Kopię zdalną (S3 albo Dysk Google – ta sama konfiguracja, którą wysyła `backup.sh`) trzeba
najpierw ściągnąć, bo skrypt czyta katalog lokalny. `--fetch` szuka pliku w `daily/`, potem
w `monthly/`, ściąga go do `/opt/olimpiada-backups/` i sprawdza sumą kontrolną:

```bash
./scripts/restore.sh --list
./scripts/restore.sh --fetch db-20260117T031500Z.dump.gpg --fetch files-20260117T031500Z.tar.gpg
```

Odtwarzanie na **nowym** serwerze (starego już nie ma): wdrożenie (`scripts/deploy.sh`), w
`/opt/olimpiada/.env` to samo `BACKUP_PASSPHRASE` z menedżera haseł, token Dysku jak w § 1.6
krok 2 (autoryzacja od nowa), potem powyższe `--list` / `--fetch`. Bez żadnego serwera paczki da
się też pobrać ręcznie z Dysku (§ 1.6.6).

### 2.3. Przełączenie serwisu na odtworzone dane (krok ręczny, z przerwą w działaniu)

Dopiero po sprawdzeniu, że w odtworzonej bazie jest to, czego szukamy:

```bash
cd /opt/olimpiada
docker compose stop web worker beat                      # nikt nic nie zapisuje
docker compose exec -T db psql -U olimpiada -d postgres -c \
  'ALTER DATABASE olimpiada RENAME TO olimpiada_przed_awaria'
docker compose exec -T db psql -U olimpiada -d postgres -c \
  'ALTER DATABASE restore_20260117_031500 RENAME TO olimpiada'
# kubełek: przepnij pliki na nazwę produkcyjną albo zmień S3_SUBMISSIONS_BUCKET w .env
docker compose up -d web worker beat
curl -s https://olimpiadakwantowa.pl/status.json
```

Starej bazy **nie kasuj** przez co najmniej tydzień. To jedyny ślad tego, co było przed awarią,
a pytanie „czy na pewno nic nie zginęło” pada zawsze po kilku dniach, nigdy od razu.

### 2.4. Wersja porównawcza `dj.` (baza `olimpiada_djcms` i wolumen `djcms_media`)

Osobny przebieg `restore.sh` (nie łączy się z `--dump`/`--files`), ta sama zasada: nowa baza
i nowy katalog, nic „na miejsce”. Wymaga roli `olimpiada_djcms` w klastrze – na nowym serwerze
najpierw wdrożenie z `DJCMS_ENABLE=1` (§ 22.2), potem odtwarzanie.

```bash
cd /opt/olimpiada
./scripts/restore.sh --fetch djcms-db-20260117T031500Z.dump.gpg --fetch djcms-files-20260117T031500Z.tar.gpg   # gdy tylko poza serwerem
./scripts/restore.sh --dry-run --djcms-dump djcms-db-20260117T031500Z.dump.gpg --djcms-files djcms-files-20260117T031500Z.tar.gpg
./scripts/restore.sh --djcms-dump djcms-db-20260117T031500Z.dump.gpg --djcms-files djcms-files-20260117T031500Z.tar.gpg
```

Po przebiegu istnieje baza `olimpiada_djcms_restore_20260117_031500` (właścicielem jej i każdego
obiektu jest rola `olimpiada_djcms` – `createdb -O` i `pg_restore --role`; `CONNECT` dla PUBLIC
odebrany zaraz po `createdb`) i katalog `/opt/olimpiada-backups/djcms-media-restore-20260117_031500/`
(tylko root) z plikami redaktorów. `dj.` działa dalej na danych bieżących. Skrypt kończy się
wypisaniem poleceń podmiany z nazwami z tego serwera; ich postać:

```bash
docker compose stop djcms
docker compose exec -T db psql -U olimpiada -d postgres \
  -c 'ALTER DATABASE olimpiada_djcms RENAME TO olimpiada_djcms_przed_awaria' \
  -c 'ALTER DATABASE "olimpiada_djcms_restore_20260117_031500" RENAME TO olimpiada_djcms'
# wolumen: bieżąca zawartość do katalogu „…-przed”, potem pliki z kopii (właściciel uid 1000 = app)
docker run --rm -v olimpiada_djcms_media:/m \
  -v /opt/olimpiada-backups/djcms-media-restore-20260117_031500:/src:ro \
  -v /opt/olimpiada-backups/djcms-media-restore-20260117_031500-przed:/old postgres:18-alpine \
  sh -c 'cp -a /m/. /old/ && find /m -mindepth 1 -delete && cp -a /src/. /m/ && chown -R 1000:1000 /m'
docker compose up -d djcms
```

Bazę `olimpiada_djcms_przed_awaria` i katalog `…-przed` trzymaj tydzień, jak przy bazie głównej.
Sama baza bez plików jest dopuszczalna (`--djcms-dump` bez `--djcms-files`) – strony wrócą,
obrazy wgrane po ostatniej kopii plików nie.

---

## 3. Monitoring

Dwie warstwy, bo widzą co innego. Trzecia – śledzenie błędów (GlitchTip) i monitor dostępności
z listami o certyfikatach – jest w **§ 44** (OPS-02, wyłączona domyślnie).

### 3.1. Z zewnątrz: Uptime Kuma

Pełna instrukcja (uruchomienie, sześć monitorów, kanały powiadomień): **`deploy/monitoring/README.md`**.

```bash
docker compose --profile monitoring up -d monitor
docker compose restart proxy     # certyfikat dla monitor.<domena>
```

Wymaga rekordu DNS `monitor.<domena>` → adres serwera. Pierwsze wejście zakłada konto
administratora – zrób to od razu, bo do tego czasu pulpit jest otwarty.

**Ograniczenie, które trzeba znać:** ten monitor stoi na tej samej maszynie, co serwis. Awaria
hosta, sieci u dostawcy albo zasilania zabiera go razem z serwisem. Dlatego **co najmniej jeden**
monitor musi stać gdzie indziej – od OPS-03 jest nim workflow GitHub Actions `uptime.yml` (§ 46),
a drugą opinią może być darmowy pinger (§ 46.4).

### 3.2. Od środka: watchdog aplikacyjny

`apps/core/alerts.py`, zadanie `apps.core.tasks.alerts_check` co **5 minut** (`CELERY_BEAT_SCHEDULE`).
Widzi to, czego nie widać z zewnątrz:

| Sprawdzenie | Próg | Co znaczy |
|-------------|------|-----------|
| podsystemy (baza, cache, magazyn, kolejka) | te same, co `/status/` | patrz niżej |
| wolne miejsce na dysku | < 10 % | za kilkanaście godzin stanie wszystko naraz |
| nieudane zadania Celery | ≥ 5 w 15 min | kolejka przyjmuje i gubi |
| odpowiedzi 5xx | ≥ 10 w 15 min | ktoś właśnie nie może oddać pracy |
| brak kopii zapasowej | > 36 h | patrz § 1 |
| brak udanego testu odtwarzania | > 36 h (do 4.10.2026: 10 dni) | patrz § 43.5 |
| test odtwarzania nieudany | ostatni wynik `failed` (list od razu z testu, potem co godzinę) | patrz § 43.5 |
| kopia przestała wyjeżdżać poza serwer | > 36 h od ostatniej kopii zdalnej, przy świeżej lokalnej | patrz § 1.6 (tylko gdy kopia zdalna kiedyś działała) |
| połączenia z Postgresem | ≥ 80 % / ≥ 95 % `max_connections` | patrz § 11.2 – „Alarm zajętości połączeń” |

Włączenie: w `.env` na serwerze

```ini
ALERT_EMAILS=dyzurny@qaif.org,koordynator@qaif.org
```

Pusta wartość (domyślna) **wyłącza wysyłkę** – instalacja deweloperska nikogo nie budzi.
Po zmianie: `docker compose up -d web worker beat`.

Każdy rodzaj alarmu ma **godzinne wyciszenie**: trwająca awaria daje jeden list na godzinę, a nie
dwieście osiem dziennie. Wyciszenie jest per rodzaj, więc awaria magazynu plików nie zagłusza
informacji o kończącym się dysku. Każdy wysłany alarm zostaje w audycie jako `alert.sent`.

### 3.3. Ręczne sprawdzenie stanu

```bash
curl -s https://olimpiadakwantowa.pl/status.json | python3 -m json.tool
docker compose ps --format 'table {{.Service}}\t{{.State}}\t{{.Health}}'
docker compose exec web python manage.py record_backup_status --show
docker compose exec web python manage.py db_connections     # połączenia z bazą: ile z ilu, kto trzyma
docker compose exec -T web python -c \
  "from apps.core.alerts import evaluate; print([a.title for a in evaluate()] or 'brak alarmów')"
```

---

## 4. CI/CD

### 4.1. `.github/workflows/ci.yml` – przy każdym push i pull requeście

Pięć zadań równolegle, żadne nie wymaga sekretów (dzięki temu działa też dla zgłoszeń z forka):

| Zadanie | Co robi | Czemu zapobiega |
|---------|---------|-----------------|
| `lint` | `ruff check` + `ruff format --check` | rozjazdom stylu i typowym pomyłkom |
| `migrations` | `makemigrations --check --dry-run` | wdrożeniu, po którym baza nie zgadza się z kodem |
| `translations` | `msgfmt --check` na każdym `.po` | nieudanemu **budowaniu obrazu** (Dockerfile woła `msgfmt`) |
| `tests` | pełny `pytest` z usługą Postgresa | regresjom |
| `image` | `docker build --target runtime` | nieudanemu budowaniu na produkcji w środku wdrożenia |
| `uptime-script` | `unittest` skryptu monitoringu z zewnątrz (bez sieci) | zepsutemu alarmowi, który wychodzi dopiero w dniu awarii (§ 46) |

Redisa i MinIO w usługach CI nie ma świadomie: `config/settings/test.py` podmienia cache na
lokalny, magazyn plików na dyskowy, a Celery na tryb `eager`, więc byłyby usługami, które nic nie
sprawdzają i dokładają własne tryby awarii.

### 4.2. `.github/workflows/deploy.yml` – wyłącznie ręcznie

Uruchamiane z zakładki *Actions → Deploy → Run workflow*. Automatycznego wdrożenia po scaleniu
do `main` **nie ma i nie będzie**: etap trwa tygodniami i kończy się terminem, którego nie da się
przesunąć, więc nikt nie może zmienić serwisu przypadkiem.

Workflow woła ten sam `scripts/deploy.sh`, co wdrożenie z laptopa, a na końcu sprawdza
`/status.json` – wdrożenie, które zostawiło serwis w stanie `degraded`, kończy się czerwonym
krzyżykiem.

Od OPS-04 sam `scripts/deploy.sh` (z laptopa i z workflow) robi przed budowaniem migawkę obrazów
działających kontenerów i migracji (krok 2a/8), a po starcie usług kontrolę dymną każdego hosta
konkursu (krok 5b/8, `scripts/smoke.sh`). Nieudana kontrola = automatyczny powrót `web`/`worker`/
`beat`/`djcms` do poprzednich obrazów, jeśli wdrożenie nie zastosowało nowych migracji; w przeciwnym
razie bez wycofania, z listem do `ALERT_EMAILS` i procedurą ręczną – w obu przypadkach kod 1
(czerwony krzyżyk). Szczegóły i polecenia ręczne (`scripts/rollback.sh`): § 48.

**Sekrety do ustawienia** (*Settings → Secrets and variables → Actions*):

| Nazwa | Rodzaj | Zawartość |
|-------|--------|-----------|
| `DEPLOY_SSH_KEY` | secret | **prywatny** klucz `~/.ssh/olimpiada_deploy` w całości, razem z liniami `-----BEGIN/END-----` |
| `COORDINATOR_EMAIL` | secret | adres pierwszego koordynatora (używany tylko przy pierwszym wdrożeniu) |
| `COORDINATOR_PASSWORD` | secret | jego hasło (jw.) |
| `SITE_DOMAIN` | variable | `olimpiadakwantowa.pl` |
| `ACME_EMAIL` | variable | adres do Let's Encrypt |
| `DEPLOY_SSH_KNOWN_HOSTS` | variable | linijki `known_hosts` serwera dla każdej nazwy wpisywanej w `target` (domena i/lub IP) – od v0.38.3 **wymagane** (§ 24.6) |

Dodatkowo załóż środowisko **`production`** (*Settings → Environments*) i włącz w nim
*Required reviewers*. Bez tego każdy z prawem zapisu w repozytorium wdraża produkcję jednym
kliknięciem. Środowisko musi istnieć z tą regułą **przed** pierwszym uruchomieniem: GitHub zakłada
nieistniejące środowisko sam, ale bez żadnej reguły.

Od v0.38.3 workflow ma `permissions: contents: read`, cel SSH (`target`) przechodzi przez zmienną
środowiskową i musi mieć postać `użytkownik@host` (inaczej workflow kończy się przed wdrożeniem),
a klucz hosta nie jest przyjmowany „przy pierwszym kontakcie”: krok „Klucz hosta” zapisuje
`DEPLOY_SSH_KNOWN_HOSTS` do `~/.ssh/known_hosts`, a `scripts/deploy.sh` dostaje
`SSH_STRICT_HOST_KEY_CHECKING=yes`. Na laptopie operatora domyślne zostaje `accept-new`.

Klucz wdrożeniowy ma na serwerze pełne uprawnienia roota (także jako klucz konta z sudo bez hasła,
§ 4.4). Jeśli kiedykolwiek wyciekł – wymień go:
`ssh-keygen -t ed25519 -f ~/.ssh/olimpiada_deploy`, wpisz nowy klucz publiczny do
`/root/.ssh/authorized_keys`, usuń stary, podmień sekret w GitHubie.

### 4.3. Obraz z GHCR / świeża instalacja

Dwie rzeczy, które dokłada etap 2 do tego, co wyżej: obraz aplikacji **publikowany** przez CI
i zestaw usług na pierwsze uruchomienie u kogoś, kto instaluje platformę u siebie. Dla produkcji
Olimpiady Kwantowej obie są **opcjonalne i domyślnie wyłączone** — wdrożenie bez zmiennej
`WEB_IMAGE` wykonuje te same polecenia, co przed etapem 2.

#### Co publikuje CI

Zadanie `image` w `.github/workflows/ci.yml` buduje obraz przy **każdym** zgłoszeniu (także z forka)
i **wypycha** go do GHCR wyłącznie z gałęzi `main` i ze znaczników `v*`:

| Zdarzenie | Tagi w `ghcr.io/qaif/olimpiada-web` | Publikacja |
|---|---|---|
| znacznik `v0.24.0` | `v0.24.0`, `sha-<7 znaków>` | tak |
| push do `main` | `main`, `sha-<7 znaków>` | tak |
| pull request | — | nie (sam build) |

Logowanie idzie wbudowanym `GITHUB_TOKEN`-em (uprawnienie `packages: write` nadane **tylko** temu
zadaniu) — w repozytorium nie ma i nie powstaje żaden sekret do rejestru. Obrazów nie podpisujemy.
Nie ma osobnych obrazów `worker` i `beat`: to ten sam obraz z innym poleceniem, więc trzy tagi
znaczyłyby trzy różne wersje kodu w jednym wdrożeniu.

Pakiet jest domyślnie **prywatny**. Żeby ktokolwiek spoza organizacji mógł go pobrać, trzeba raz
przestawić go na publiczny: *Packages → olimpiada-web → Package settings → Change visibility*.
Dopóki jest prywatny, `docker pull` wymaga zalogowania (`docker login ghcr.io` tokenem z zakresem
`read:packages`) — i to jest sensowny stan do czasu, aż licencja i skład obrazu zostaną przejrzane.

#### Wdrożenie produkcyjne z gotowego obrazu

```bash
WEB_IMAGE=ghcr.io/qaif/olimpiada-web:v0.24.0 scripts/deploy.sh root@olimpiadakwantowa.pl
```

Krok 4/8 pobiera wtedy obraz (`docker compose pull web`) zamiast go budować i zapisuje wartość do
`/opt/olimpiada/.env`, bo każde późniejsze `docker compose` na serwerze musi widzieć ten sam obraz.
Pozostałe kroki — kopia bazy (4a), start usług (4b), seedy (6), konkurs (6a), DNS poczty (7), cron
kopii (8) — są **bez zmian**.

Powrót do budowania na serwerze: kolejne wdrożenie **bez** `WEB_IMAGE`; skrypt sam kasuje wpis
z `.env`. Sprawdzenie, co jest teraz źródłem obrazu:

```bash
ssh root@<host> "grep -E '^WEB_IMAGE=' /opt/olimpiada/.env || echo 'obraz budowany na serwerze'"
```

Kiedy to ma sens: gdy serwer nie ma pamięci albo czasu na budowanie (build ciągnie zależności
i kompiluje), gdy chcemy wdrożyć **dokładnie ten** obraz, który przeszedł CI, i gdy wdrożenie ma
być odtwarzalne co do bajtu. Pułapka jest jedna i trzeba ją znać: obraz z rejestru odpowiada
**znacznikowi**, a kod na serwerze — temu, co jest w `HEAD` (krok 2/8 wysyła `git archive HEAD`).
Wdrażaj z rejestru z **odpowiadającego** znacznika, inaczej migracje w obrazie mogą się rozjechać
z plikami w `/opt/olimpiada`.

#### Świeża instalacja u nowego operatora

Nakładka `docker-compose.operator.yml` daje minimalny zestaw ośmiu usług (`proxy`, `web`, `worker`,
`beat`, `db`, `redis`, `minio`, `minio-init`) — bez `clamav` i bez `mail`:

```bash
cp .env.example .env                                                     # uzupełnić
echo 'WEB_IMAGE=ghcr.io/qaif/olimpiada-web:v0.24.0' >> .env
DC="docker compose -f docker-compose.yml -f docker-compose.operator.yml"
$DC pull && $DC up -d
$DC ps                                   # czekamy na web = healthy
```

Następny krok po `up` to **kreator `/setup/`**: zakłada konto operatora i pierwszy konkurs. Kreator
działa wyłącznie na instalacji bez konkursu i bez superużytkownika — na działającym serwisie ten
adres odpowiada 404 (punkt 22 listy kontrolnej produkcji). Token wejściowy bierze się z `SETUP_TOKEN`
w `.env`, a gdy zmiennej nie ma, kreator wypisuje go **raz** do logu kontenera `web` (`$DC logs web`)
— log wdrożenia bywa publiczny, więc token nie jest nigdzie wypisywany drugi raz.

Treść CMS-a (regulamin, dokumenty, harmonogram…) wgrywają komendy `manage.py seed_regulamin`
i `manage.py seed_legacy_content` — pełny przebieg tej drugiej nie chodzi po każdym wdrożeniu, bo
nadpisałby poprawki redakcji wprowadzone w `/cms/` (patrz jej docstring). Gdy trzeba tylko zdjąć
plik wycofany przez organizatora z instalacji, która go jeszcze ma (dziś: PDF ze składem
komitetów), bez dotykania treści i rewizji strony, służy do tego wąska komenda
`manage.py retire_legacy_files` (`--dry-run` tylko liczy, ile plików by usunęła).

Komplet usług (skaner i własny MTA) wraca profilem, bez zmiany plików:

```bash
$DC --profile full up -d
```

Zrób to **przed** otwarciem rejestracji: bez `clamav` nadesłane pliki zostają w stanie „oczekuje na
skan”, a bez `mail` (albo bez `EMAIL_URL` zewnętrznego dostawcy) nie działa aktywacja konta ani
reset hasła. Zestaw usług z profilem `full` jest **równy** temu, co startuje z samego
`docker-compose.yml` — pilnuje tego `scripts/tests/compose_profiles_test.sh`, a rozgałęzienia
w kroku 4/8 `scripts/tests/deploy_image_source_test.sh`. Produkcja Olimpiady Kwantowej **nie
używa** tej nakładki: `scripts/deploy.sh` startuje komplet usług, tak jak dotąd.

### 4.4. Wdrożenie przez konto z `sudo` (bez logowania roota, OPS-SUDO)

Gdy dostawca albo organizator nie zgadza się na logowanie roota przez SSH (nowy serwer CloudFerro:
konto `eouser`), `scripts/deploy.sh` działa z **dowolnym kontem z `sudo` bez hasła**:

```bash
scripts/deploy.sh eouser@124.197.41.207            # z laptopa
# workflow GitHuba: target = eouser@<host> (DEPLOY_SSH_KNOWN_HOSTS z kluczem tego hosta)
```

Zasada (`scripts/lib/remote.sh`): jeśli część celu przed `@` **nie jest** `root`, każde z poleceń
zdalnych wdrożenia (ok. 30 wywołań ssh: kroki z heredokiem, potoki `git archive | tar`, odczyty
z `.env`, blokada proxy w tle) idzie jako `sudo -n -H -- bash -c '<to samo polecenie>'`. Polecenie
jest tym samym napisem, który przy `root@` dostawała powłoka roota – zmienne kroków stoją w nim
(`env A=… bash -s`), więc nie gubi ich czyszczenie środowiska przez sudo, a wejście (skrypt kroku,
paczka kodu, hasło koordynatora w pierwszych linijkach) sudo przekazuje bez zmian. `-H` daje
`HOME=/root`, jak przy logowaniu roota. Skrypty uruchamiane na serwerze (`rollback.sh`, `smoke.sh`,
`proxy_config.sh`, `maintenance.sh`, `djcms_db.sh`, `upgrade_postgres18.sh`) i cron kopii
(`/etc/cron.d/olimpiada-backup`, nie crontab konta – § 1.2) działają więc jako root, jak dotąd.
Pliki zostają tam, gdzie były: `/opt/olimpiada`, `/opt/olimpiada-backups`, `/etc/…`.

Przełącznik `DEPLOY_SUDO` (zmienna `scripts/deploy.sh`): `auto` (domyślnie, jak wyżej), `1` – sudo
zawsze (np. cel jako alias z `~/.ssh/config`, bez `użytkownik@`), `0` – nigdy. Dla `root@…` (obecna
produkcja, workflow) polecenia ssh są **bajt w bajt** te same, co przed tą zmianą, a krok 0 nic nie
robi – pilnuje tego `scripts/tests/deploy_sudo_test.sh`.

**Wymaganie na serwerze: sudo BEZ hasła dla wszystkich poleceń** (sesja wdrożenia nie ma terminala,
więc pytanie o hasło nie ma gdzie się pojawić – `sudo -n` kończy się wtedy błędem):

```bash
# na serwerze, jako to konto (raz):
echo 'eouser ALL=(ALL) NOPASSWD:ALL' | sudo tee /etc/sudoers.d/90-olimpiada-deploy
sudo chmod 440 /etc/sudoers.d/90-olimpiada-deploy && sudo visudo -c
```

Obrazy chmurowe (CloudFerro, Ubuntu cloud-init) zwykle już tak mają konto domyślne. Ograniczenie
sudo do listy poleceń nie zadziała: wdrożenie uruchamia `bash` z dowolnym skryptem, więc praktycznie
i tak jest rootem – klucz `~/.ssh/olimpiada_deploy` chroni się tak samo jak klucz roota (§ 4.2).
Krok 0 wdrożenia sprawdza `sudo -n true` i bez uprawnień kończy pracę **zanim cokolwiek zmieni**,
z komunikatem o NOPASSWD. `requiretty` w sudoers (stare dystrybucje) też to zatrzyma – usuń tę opcję.

Ręczne polecenia na takim serwerze – z `sudo` (podpowiedzi wdrożenia po błędzie już je zawierają):

```bash
ssh eouser@<host> "cd /opt/olimpiada && sudo bash scripts/rollback.sh run"
ssh eouser@<host> "cd /opt/olimpiada && sudo scripts/maintenance.sh status"
ssh eouser@<host> "cd /opt/olimpiada && sudo docker compose ps"
```

Tak samo działają `scripts/deploy_jitsi.sh eouser@<host>` i `scripts/pull_prod_data.sh eouser@<host>`.
Konto nie musi być w grupie `docker` (wszystko idzie przez sudo); nie dodawaj go tam – to drugi,
niezależny od sudo dostęp na prawach roota.

---

## 5. Logowanie dwuskładnikowe (2FA)

> **SEC-01 (04.10.2026):** wymóg 2FA dla personelu (polityka platformy i konkursu, okres przejściowy,
> blokada konta, „zapamiętaj to urządzenie”, reset konta personelu wyłącznie przez superkoordynatora)
> opisuje **§ 41**. Ta sekcja zostaje opisem samego protokołu i wyłącznika.

> ### Stan na tej instalacji: **WYŁĄCZONE**
>
> Decyzja organizatora („autoryzacja 2-etapowa wyłączona”). `TWO_FACTOR_ENABLED` jest domyślnie
> `0` i cała sekcja poniżej opisuje **funkcję uśpioną** – to, co się stanie, jeśli organizator
> kiedyś zdecyduje inaczej. Dopóki wyłącznik jest wyłączony:
>
> - `/account/2fa/`, `/account/2fa/codes/`, `/account/2fa/disable/`, `/login/2fa/` oraz reset
>   z panelu koordynatora odpowiadają **404**,
> - w interfejsie nie ma ani jednego odnośnika do drugiego składnika (profil konta, ekran konta
>   w panelu koordynatora),
> - warstwa wymuszająca przepuszcza **każde** żądanie bez jednego zapytania do bazy,
> - `TWO_FACTOR_REQUIRED_ROLES` nie znaczy nic.
>
> **Konta, które zdążyły włączyć 2FA wcześniej, logują się samym hasłem.** Ich urządzenia
> (`TwoFactorDevice`) zostają w bazie nietknięte – wyłącznik ich nie kasuje, więc ponowne
> włączenie przywraca stan sprzed wyłączenia zamiast zmuszać komitet do konfiguracji od nowa.
> Jeśli urządzenia mają zniknąć naprawdę, jest to osobna, świadoma czynność (§ 5.6).

### 5.1. Polityka (gdy funkcja jest włączona)

- **wymagane od kont, które widzą cudze dane**: koordynator, członek komitetu, komisja odwoławcza.
  Przejęcie takiego konta kosztuje wszystkie prace, wszystkie dane osobowe małoletnich i możliwość
  zmiany wyników,
- **zalecane opiekunom szkolnym**,
- **nieobowiązkowe dla uczestników** – i tak ma zostać. Uczestnik loguje się kilka razy w roku,
  często ze szkolnego komputera, a zgubiony drugi składnik w noc przed deadline'em kosztowałby go
  udział w zawodach.

### 5.1a. Włączenie i wyłączenie całej funkcji

```ini
# /opt/olimpiada/.env
TWO_FACTOR_ENABLED=1        # 0 (domyślnie) = funkcji nie ma
```

```bash
docker compose up -d web worker beat     # ustawienie czyta proces przy starcie
```

Kolejność przy **włączaniu** ma znaczenie i jest odwrotna, niż podpowiada odruch: najpierw
`TWO_FACTOR_ENABLED=1` z pustym `TWO_FACTOR_REQUIRED_ROLES` (komitet włącza 2FA dobrowolnie
i w swoim tempie), a dopiero potem § 5.3. Zrobione naraz, zamyka koordynatorowi drogę do
własnego panelu, zanim ktokolwiek zdąży zainstalować aplikację.

Przy **wyłączaniu** kolejności pilnować nie trzeba: wyłącznik główny wygrywa z listą ról, więc
`TWO_FACTOR_REQUIRED_ROLES` zostawione w `.env` po poprzedniej konfiguracji nie odeśle nikogo na
ekran, którego już nie ma.

### 5.2. Włączenie u siebie

`Twoje konto → Logowanie dwuskładnikowe` (`/account/2fa/`): kod QR, potwierdzenie sześciocyfrowym
kodem z aplikacji, dziesięć kodów zapasowych **pokazywanych raz**. Działa każda aplikacja TOTP
(Aegis, FreeOTP, Google Authenticator, menedżer haseł).

Kody zapasowe: wydrukować albo przepisać i schować **poza telefonem**. W bazie są wyłącznie ich
skróty, więc pokazać ich drugi raz nie sposób.

### 5.3. Wymuszenie dla ról (dopiero po tym, jak komitet ma już aplikacje)

```ini
TWO_FACTOR_REQUIRED_ROLES=coordinator,reviewer,appeals
```

Konto z tej grupy bez potwierdzonego urządzenia trafia na ekran konfiguracji i nie zrobi nic
innego, dopóki drugiego składnika nie włączy.

> **Kolejność ma znaczenie.** Włączenie tego w dniu wdrożenia zamyka koordynatorowi drogę do
> własnego panelu, zanim ktokolwiek zdąży zainstalować aplikację. Najpierw komitet włącza 2FA
> dobrowolnie, potem domykasz furtkę tą zmienną. Domyślna wartość jest pusta.

### 5.4. „Zgubiłem telefon”

1. **z kodem zapasowym** – właściciel wpisuje go w to samo pole, co kod z aplikacji, wchodzi na
   konto, wyłącza 2FA i włącza je od nowa na nowym urządzeniu,
2. **bez kodu zapasowego** – koordynator zdejmuje zabezpieczenie:
   `Panel → Konta → (konto) → Logowanie dwuskładnikowe → Zdejmij drugi składnik`.

   **Zanim to zrobisz, potwierdź tożsamość drogą inną niż e-mail z tego konta** (telefon do szkoły,
   rozmowa wideo). Prośba przysłana z przejętej skrzynki wygląda dokładnie tak samo jak prośba
   prawdziwa – a ten przycisk jest po to, żeby zdejmować zabezpieczenie, więc jest też najkrótszą
   drogą dla kogoś, kto chce je zdjąć cudzymi rękami. Reset zostaje w audycie pod Twoim nazwiskiem
   (`2fa.reset`).

Ślad audytowy: `2fa.enabled`, `2fa.disabled`, `2fa.reset`, `2fa.verified`, `2fa.failed`
(`Panel → Audyt`, filtr po akcji).

### 5.5. Rotacja `DJANGO_SECRET_KEY` unieważnia wszystkie drugie składniki

Sekrety TOTP są zaszyfrowane kluczem wyprowadzonym z `SECRET_KEY`. Po jego zmianie żaden kod nie
pasuje i żadne konto z 2FA się nie zaloguje. Jeśli musisz go wymienić:

1. **przed** zmianą: `TWO_FACTOR_REQUIRED_ROLES=` (pusta wartość),
2. wyczyść urządzenia:
   `docker compose exec web python manage.py shell -c "from apps.accounts.twofactor import TwoFactorDevice; TwoFactorDevice.objects.all().delete()"`,
3. zmień `SECRET_KEY`, zrestartuj `web worker beat`,
4. poproś komitet o ponowne włączenie 2FA, potem przywróć `TWO_FACTOR_REQUIRED_ROLES`.

Zmiana `SECRET_KEY` unieważnia przy okazji wszystkie sesje i linki resetu hasła – planuj ją poza
oknem zawodów.

Przy wyłączonym `TWO_FACTOR_ENABLED` rotacja `SECRET_KEY` nie wymaga żadnego z tych kroków: nikt
nie loguje się drugim składnikiem, więc nieczytelne sekrety niczego nie blokują. Znaczy to jednak,
że **po ponownym włączeniu funkcji urządzenia sprzed rotacji będą martwe** – wtedy trzeba je
skasować (§ 5.6) i poprosić komitet o konfigurację od nowa.

### 5.6. Skasowanie zapisanych urządzeń (osobno od wyłącznika)

Wyłącznik główny **nie kasuje** urządzeń i to jest zamierzone: wyłączenie ma być odwracalne jednym
wpisem w `.env`. Skasowanie ich jest inną decyzją – podejmuje się ją, gdy 2FA nie wróci albo gdy
sekrety i tak są już nieczytelne po rotacji `SECRET_KEY`:

```bash
docker compose exec web python manage.py shell -c \
  "from apps.accounts.twofactor import TwoFactorDevice; print(TwoFactorDevice.objects.count())"
docker compose exec web python manage.py shell -c \
  "from apps.accounts.twofactor import TwoFactorDevice; TwoFactorDevice.objects.all().delete()"
```

Operacja jest nieodwracalna i **nie zostawia wpisu w audycie** (idzie z powłoki, nie z panelu),
więc zanotuj ją sam: kto, kiedy i dlaczego. Sama utrata drugich składników nikogo nie odcina od
konta – hasło działa dalej.

---

## 6. Drugi konkurs na tej samej instalacji

Platforma prowadzi wiele niezależnych konkursów z jednej bazy i jednego wdrożenia
(`docs/UNIWERSALNY-ETAP-1.md`). Ten runbook jest kolejnością czynności **na produkcji** — opis
samej komendy i wariantu z prefiksem ścieżki jest w README § 3 („Kolejny konkurs na tej samej
instalacji”), a tutaj stoi to, czego README nie zna: co sprawdzić **przed** i czym przełączyć flagi.

Kolejność nie jest dowolna i od v0.38.4 (poprawki po audycie izolacji) **pilnuje jej kod**:
`create_competition` (komenda, ekran „Nowy konkurs” z § 6.5 i krok 6a wdrożenia) odmawia założenia
konkursu, dopóki którykolwiek **aktywny** konkurs ma wyłączone `memberships_enforced`. Powód: przy
wyłączonej fladze rolą jest globalna grupa Django, więc koordynator, recenzenci i komisja odwoławcza
istniejącego konkursu mieliby od pierwszej chwili role także w nowym (i odwrotnie). Odmowa przychodzi
przed jakimkolwiek zapisem, także przy `--dry-run`. Stąd kolejność: § 6.1 (pre-flight **i**
przełączenie flagi istniejącego konkursu), dopiero potem § 6.2.

Nowy konkurs dostaje `memberships_enforced` **włączone od założenia** (niezależnie od szablonu), a
koordynator wskazany przy zakładaniu – członkostwo w nim; dla niego pre-flight nie jest potrzebny.
Gdyby mimo to dwa aktywne konkursy liczyły role z grup (konkurs dopisany w `/admin/`, ponownie
włączony konkurs nieaktywny, ręcznie zdjęta flaga), zgłasza to kontrola systemowa `tenancy.E001`:
`docker compose exec -T web python manage.py check --database default`. Ta sama kontrola zatrzymuje
`migrate` (także start kontenera z `RUN_MIGRATIONS=1`); na czas naprawy: `migrate --skip-checks`.

### 6.1. Pre-flight: czy wolno przełączyć role na członkostwa

O tym, czy ktoś jest recenzentem, rozstrzyga dziś **globalna grupa Django**; po przełączeniu flagi
`memberships_enforced` rozstrzyga **wiersz `accounts.Membership` konkursu**. Różnicę pokazuje:

```bash
# na serwerze, w /opt/olimpiada
docker compose exec -T web python manage.py check_memberships          # kod 1, gdy jest rozjazd
docker compose exec -T web python manage.py check_memberships --all    # także role bez rozjazdu
docker compose exec -T web python manage.py check_memberships --fix    # dopisz brakujące
```

Komenda nigdy nie kasuje członkostw — `--fix` wyłącznie dopisuje. Czytając wynik:

- `UWAGA … bez członkostwa N z M` — **te osoby stracą dostęp** po przełączeniu flagi. Uruchom
  `--fix`, a potem komendę jeszcze raz bez flagi: ma wyjść zero.
- `info … członkostw bez grupy Django` — to nie jest rozjazd ról. Przed `scope_cms_access`
  (§ 6.7) oznacza brak dostępu do `/cms/` (panel redakcyjny wisi wtedy na uprawnieniach grupy
  `coordinator`, migracja `cms.0003_coordinator_permissions`) i naprawia się dodaniem do grupy
  w `/admin/ → Użytkownicy`. Po `scope_cms_access` dostęp do `/cms/` daje grupa `cms:<slug>`,
  do której wpisuje sam serwis, więc wpis ma znaczenie wyłącznie dla ról czytanych z grup.

Przy **jednym** konkursie w bazie komenda przyjmuje, że każdy członek globalnej grupy należy do
niego (bo innego nie ma). Od drugiego konkursu przypisuje wyłącznie osoby, które mają w konkursie
ślad: profil uczestnika, profil opiekuna szkolnego albo jakiekolwiek członkostwo. Członek grupy bez
takiego śladu nie jest przypisywany nigdzie — i to jest właściwa odpowiedź, bo zgadywanie dałoby
recenzentowi jednego konkursu wgląd w prace drugiego. Dlatego pre-flight i `--fix` robi się **przy
jednym konkursie**, zanim powstanie drugi.

Po zielonym wyniku (zero brakujących członkostw) **włącz `memberships_enforced` istniejącemu
konkursowi** – w panelu („Ustawienia konkursu” → „Role z członkostw w konkursie”) albo w `/admin/`
(§ 6.4) – i sprawdź logowanie jednej osoby z każdej roli. Bez tego kroku § 6.2 kończy się odmową:

```text
CommandError: Nie można założyć kolejnego konkursu: konkurs „kwantowa” ma wyłączony przełącznik
memberships_enforced, …
```

### 6.2. Założenie konkursu — najpierw na sucho

```bash
docker compose exec -T web python manage.py create_competition \
  --slug fizyczna --name "Olimpiada Fizyczna" --domain olimpiadafizyczna.pl \
  --from-template przedmiotowa --organizer "Polskie Towarzystwo Fizyczne" \
  --contact-email biuro@example.org --coordinator-email koordynator@example.org \
  --dry-run
```

`--dry-run` wykonuje **całość** i wycofuje transakcję, więc sprawdza to, co sprawdzi baza
(unikalność identyfikatora i domeny, więzy edycji, walidację modeli), a nie to, co o niej pamiętamy.
Powtórz bez `--dry-run`, gdy wydruk się zgadza.

Komenda zakłada przy okazji **pierwszą edycję** (bieżącą) i etapy z szablonu. Ich terminy są
wartością początkową odłożoną od pierwszego dnia następnego miesiąca — mają wyglądać na zastępcze,
bo są zastępcze. Harmonogram wpisuje koordynator w panelu; `--edition-label` nadpisuje domyślne
oznaczenie rocznika (`I edycja <rok>/<rok+1>`, liczone od września).

`--coordinator-email` wymaga **istniejącego** konta: komenda kont nie zakłada. Nadaje rolę
koordynatora w tym konkursie **i** dopisuje do grupy Django `coordinator`. Co to daje w `/cms/`,
zależy od tego, czy instalacja przeszła już `scope_cms_access` (§ 6.7): **przed** komendą grupa
`coordinator` ma prawa na całym drzewie stron i we wszystkich kolekcjach, więc nowy koordynator
redaguje wszystkie konkursy — dlatego drugi konkurs zakłada się **po** § 6.7. **Po** komendzie
grupa `coordinator` nie daje w `/cms/` niczego, a koordynator trafia do grupy `cms:<slug>` swojego
konkursu: widzi i edytuje wyłącznie jego strony, obrazy i dokumenty.

### 6.3. `.env`, wdrożenie, DNS

Dołożenie domeny musi zadziałać w **trzech** konfiguracjach naraz, bo każdy brak milczy inaczej:
brak w Caddym = brak certyfikatu i „no such site”, brak w `ALLOWED_HOSTS` = 400 na każde żądanie,
brak w `CSRF_TRUSTED_ORIGINS` = odmowa na każdym formularzu. Wpisuje się ją **w jednym** miejscu:

```dotenv
# /opt/olimpiada/.env
EXTRA_DOMAINS=olimpiadafizyczna.pl www.olimpiadafizyczna.pl
```

(Bez cudzysłowu albo w cudzysłowie – obie formy działają w compose, w generatorze proxy i w skryptach
kopii, które od 10.10.2026 czytają `.env` jako tekst przez `scripts/lib/env.sh` zamiast `. ./.env`.)

Django dokłada stąd hosty do `DJANGO_ALLOWED_HOSTS` i origins `https://…` do
`DJANGO_CSRF_TRUSTED_ORIGINS` samo (`config/settings/base.py`) — wpisanie ich wprost niczego nie
psuje, wartości ręczne zostają na początku list. Potem:

```bash
bash scripts/proxy_config.sh update && docker compose up -d web worker beat   # proxy: caddy reload
docker compose exec -T web python manage.py check_domains --all       # kontrola trzech miejsc
```

**DNS** jest ostatni, bo dopiero po nim Caddy może pobrać certyfikat: rekord A/AAAA
`olimpiadafizyczna.pl` → adres serwera (i `www.`, jeżeli ta nazwa ma działać). Osobny rekord `s3.`
nie jest potrzebny — bucket jest jeden i pliki idą przez `S3_PUBLIC_ADDRESS` domeny platformy.
Po zmianie DNS-u powtórz `check_domains` i otwórz stronę główną konkursu.

Ten sam konkurs da się założyć wdrożeniem (krok 6a, z `--skip-existing`, więc wdrożenie da się
powtórzyć):

```bash
NEW_COMPETITION_SLUG=fizyczna NEW_COMPETITION_NAME="Olimpiada Fizyczna" \
NEW_COMPETITION_DOMAIN=olimpiadafizyczna.pl NEW_COMPETITION_TEMPLATE=przedmiotowa \
NEW_COMPETITION_EDITION_LABEL="I edycja 2026/2027" \
NEW_COMPETITION_COORDINATOR_EMAIL=koordynator@example.org \
scripts/deploy.sh root@<host>
```

### 6.4. Przełączniki konkursu w `/admin/`

Flagi siedzą w polu `feature_flags` wiersza konkursu (`/admin/ → Konkursy → <konkurs>`), jako JSON
z **różnicami** wobec wartości domyślnych. Pusty słownik `{}` znaczy „jak dziś”.

```json
{"memberships_enforced": true, "competition_settings_page": true}
```

- **`memberships_enforced`** — przełącza autoryzację z globalnych grup Django na `Membership` tego
  konkursu. Przełączaj **wyłącznie po zielonym `check_memberships`** (§ 6.1). Cofnięcie to ta sama
  jedna wartość, bez wdrożenia: flaga zostaje w kodzie jeden sezon właśnie po to. **Cofać wolno
  tylko w instalacji z jednym aktywnym konkursem** – przy dwóch wyłączona flaga to role jednego
  organizatora w panelach drugiego (kontrola `tenancy.E001`). Konkurs zakładany komendą albo
  z panelu dostaje ją włączoną sam (v0.38.4).
- **`competition_settings_page`** — pokazuje koordynatorowi ekran „Ustawienia konkursu”
  (`/coordinator/competition/`): marka, organizator, kontakt. Adresowania (witryna, identyfikator,
  tryb, prefiks) nie ma tam z założenia — zmiana domeny wymaga dostępu do serwera, więc należy do
  operatora platformy, nie do koordynatora.
- **`path_prefix_routing`** — ustawiana **konkursowi platformy** (witryny domyślnej, u nas Olimpiadzie
  Kwantowej), a nie konkursowi pod prefiksem: otwiera jego domenę dla konkursów adresowanych
  prefiksem ścieżki (`/<prefiks>/…`, § 6.6). Wyłączona znaczy, że pod tą domeną `/<prefiks>/` jest
  zwykłym adresem jej drzewa stron (czyli 404). `create_competition --path-prefix` włącza ją sama
  i mówi o tym w wydruku. Wyłączenie zdejmuje z domeny **wszystkie** konkursy pod prefiksem naraz.
- **`participant_forum`** — otwiera forum uczestników (`/forum/`) i jego moderację
  (`/coordinator/forum/`). Wyłączona znaczy, że tych adresów **nie ma** (404) i że w żadnym menu nie
  przybywa ani jedna pozycja. Ta flaga różni się od pozostałych jednym: jej zapalenie nie jest
  decyzją techniczną, tylko **zobowiązaniem organizatora do dyżuru moderacyjnego**. Pod tym adresem
  piszą publicznie osoby niepełnoletnie, a domyślny tryb „przed publikacją” znaczy, że nieobsłużona
  kolejka to forum, które milczy. Nie zapalaj jej „na próbę” ani przed uzgodnieniem z organizatorem,
  kto i jak często zagląda do `/coordinator/forum/`. Pierwszy krok **po** zapaleniu: założyć co
  najmniej jeden dział (`/coordinator/forum/categories/`) — bez działu nikt nie napisze ani słowa.
  Szczegóły moderacji: `PODRECZNIK-ORGANIZATORA.md` § 6.4.
- **`student_status_certificate`** — zaświadczenia o statusie ucznia (v0.34.0): strona uczestnika
  `/me/status-ucznia/`, ekran koordynatora `/coordinator/student-status/`, wybór „tylko uczniowie
  z potwierdzonym statusem” przy paczkach ZIP. Wyłączona znaczy, że adresów **nie ma** (404). Zapalenie
  jest decyzją organizatora o **nowej kategorii danych** (skan dokumentu z datą urodzenia i podpisem
  dyrektora szkoły) — rejestr czynności dostaje przy niej własny wiersz. Szczegóły: § 15.
- **`workshop_materials`** — materiały z warsztatów (v0.34.0): wgrywanie przez koordynatora
  (`/coordinator/workshops/materials/`) i oglądanie po zalogowaniu (`/warsztaty/materialy/`).
  Wyłączona znaczy, że tych adresów **nie ma** (404), a strona „Warsztaty” i menu wyglądają jak dotąd.
  **Przed zapaleniem** trzy kroki operatora z § 16: polityka MinIO z uprawnieniami wgrywania
  wieloczęściowego, sprawdzenie miejsca na dysku i świadomość, że materiały nie wchodzą do kopii nocnej.
- **`ai_grading`** — ocena AI (sugestia punktów dla komitetu liczona przez Claude'a). Wyłączona
  znaczy, że `/coordinator/ai-grading/…` odpowiada 404, a panele wyglądają jak dziś. Zapalenie
  jest **decyzją prawną organizatora** (umowa powierzenia z Anthropic, polityka prywatności,
  regulamin), a nie techniczną — nie zapalaj jej przed jej potwierdzeniem. Szczegóły serwerowe: § 17.
- **`webinars`** — webinary w LiveKit (WEB-01): ekran koordynatora `/coordinator/webinars/`, strona
  odbiorców `/webinars/`, pokój `/webinars/<id>/room/`, link gościa `/zaproszenie/webinar/…`, webhook
  `/integrations/livekit/webhook/`. Wyłączona znaczy, że tych adresów **nie ma** (404). Działa dopiero
  z serwerem LiveKit w `.env` (§ 36); flaga bez serwera pokazuje koordynatorowi „serwer LiveKit nie
  jest skonfigurowany”, a odbiorcom nic.

Po każdym przestawieniu flagi: zaloguj się na konto jednej osoby z każdej roli i sprawdź, że widzi
to, co widziała. Flaga jest odwracalna w minutę, ale tylko wtedy, gdy ktoś zauważy w tej minucie.

### 6.5. Konkursy w subdomenach zakładane z panelu

Wszystko powyżej wymaga **operatora przy serwerze**: wpisu w `.env`, wdrożenia i rekordu DNS na
każdy konkurs. Ten tryb zdejmuje ten wymóg z konkursów, które mieszkają pod domeną platformy:
koordynator zakłada konkurs w panelu, a ten działa pod `<slug>.<domena platformy>` (np.
`fizyczna.olimpiadakwantowa.pl`) **od razu** — bez wdrożenia, bez edycji `.env` i bez nowego
rekordu DNS.

Konkurs z **własną** domeną (`olimpiadafizyczna.pl`) idzie nadal drogą z § 6.3 — tej ten tryb nie
zastępuje ani nie zmienia.

Ekran podlega tej samej odmowie, co komenda (§ 6, wstęp): dopóki konkurs, z którego się zakłada
(albo którykolwiek inny aktywny), ma wyłączone `memberships_enforced`, podgląd i potwierdzenie
kończą się komunikatem w formularzu i niczego nie zapisują. Najpierw § 6.1.

#### Jednorazowe przygotowanie (operator, raz na instalację)

1. **DNS: rekord wieloznaczny.** `*` → adres serwera, typ A, u operatora strefy (dla
   olimpiadakwantowa.pl: home.pl). Gotowy wpis i wyjaśnienie, czego ten rekord **nie** rusza
   (`www`, `s3`, `meet`, `mail`, sama domena, SPF/DKIM/DMARC): `deploy/dns-olimpiadakwantowa.pl.md`,
   sekcja „Rekord z gwiazdką”. Nic nie dzieje się automatycznie — rekord wpisuje człowiek w panelu
   rejestratora.
2. **Przełącznik w `/opt/olimpiada/.env`:**

   ```dotenv
   PLATFORM_SUBDOMAINS=1
   CADDY_CONFIG_DIR=./caddy   # wdrożenie ustawia to samo (§ 23)
   ```

3. **Wdrożenie** (`scripts/deploy.sh root@<host>`) albo, na miejscu, samo przegenerowanie proxy
   (render + `caddy validate` + `caddy reload`, bez restartu proxy – § 23):

   ```bash
   cd /opt/olimpiada && bash scripts/proxy_config.sh update && docker compose up -d web
   ```

   Krok 4/8 wdrożenia generuje wtedy konfigurację Caddy'ego z opcją globalną
   `on_demand_tls { ask http://web:8000/internal/tls-allowed }` i blokiem `*.<domena>`
   (`tls { on_demand }`). Na koniec wdrożenie wypisuje przypomnienie o rekordzie DNS — tylko wtedy,
   gdy przełącznik jest włączony. Bloki nazw stałych (`www.`, sama domena, `meet.`, `monitor.`,
   blok S3, `dj.`, `live.`, `errors.`, host laboratorium) dostają wtedy
   `tls force_automate { key_type p256 }` – `key_type` to wartość domyślna, ale zapisana jawnie:
   dzięki niej ich certyfikaty są zwykłe (wystawiane przy starcie i odnawiane ~30 dni przed końcem),
   a nie on-demand z bloku `*.`, bo `/internal/tls-allowed` tych nazw nie zna i by ich odmówił.
   `force_automate` wymaga Caddy ≥ 2.10 (od 2.10 nazwa pod `*.` bez tej opcji nie dostaje certyfikatu
   wcale – § 47.8); bloki z `EXTRA_DOMAINS` mają samo `tls force_automate`.
4. **Flaga `competition_creation`** na konkursie, **którego** koordynatorzy mają zakładać kolejne
   (`/admin/ → Konkursy → <konkurs> → feature_flags`, § 6.4):

   ```json
   {"competition_creation": true}
   ```

   Flaga jest przy konkursie, a nie globalna, celowo: uprawnienie do zakładania konkursów dostaje
   komitet, który już jedną olimpiadę prowadzi, a nie każdy koordynator w instalacji.

#### Co się dzieje przy zakładaniu konkursu

Koordynator wypełnia formularz w panelu; konkurs powstaje razem z witryną, drzewem stron i pierwszą
edycją (tak samo jak przy `create_competition`). Adres `<slug>.<domena>` odpowiada od razu, bo
rekord DNS `*` już istnieje. **Certyfikat powstaje przy pierwszym wejściu na ten adres**: Caddy
pyta aplikację pod `/internal/tls-allowed?domain=<host>`, dostaje 200 dla domeny aktywnego konkursu
i dopiero wtedy prosi Let's Encrypt. Pierwsze wejście trwa więc kilka sekund dłużej niż kolejne.

Adres `/internal/*` nie jest publiczny: odpowiada wyłącznie na wewnętrzną nazwę `web:8000` w sieci
compose, a konfiguracja proxy dodatkowo oddaje na niego 404 z każdej nazwy publicznej.

#### Sprawdzenie

```bash
curl -sI https://fizyczna.olimpiadakwantowa.pl/ | head -3      # 200/301 = działa, z certyfikatem
docker compose logs proxy | grep -i "certificate obtained"     # kiedy i dla jakiej nazwy
docker compose logs proxy | grep -i "on-demand\|permission"    # gdy certyfikatu nie ma
```

Odmowa w logu (`no OCSP…`, `permission denied`) znaczy, że aplikacja **nie** potwierdziła nazwy —
najczęściej dlatego, że konkurs jeszcze nie jest aktywny albo slug w adresie nie zgadza się z tym
w bazie. To jest odpowiedź poprawna, a nie awaria proxy.

#### Wyłączenie konkursu

`is_active=False` na wierszu konkursu (`/admin/ → Konkursy`). Od tej chwili aplikacja odpowiada na
tej nazwie 404, a endpoint zgody odmawia — więc **odnowienie** certyfikatu też nie nastąpi
i po wygaśnięciu nazwa przestaje mieć TLS. Certyfikat już wystawiony żyje do końca ważności; to
jest właściwość ACME, nie przeoczenie. Konkurs wraca do życia tą samą jedną wartością.

#### Granice tego trybu

- **Limit Let's Encrypt: 50 certyfikatów na domenę zarejestrowaną tygodniowo.** Liczy się cała
  `olimpiadakwantowa.pl`, razem z subdomenami. Przy kilku konkursach rocznie to limit niewidoczny;
  przy masowym zakładaniu i kasowaniu konkursów — jedyny, o który da się uderzyć.
- **Jeden poziom nazwy.** `fizyczna.olimpiadakwantowa.pl` tak, `i.fizyczna.olimpiadakwantowa.pl`
  nie: ani rekord `*`, ani blok `*.<domena>` nie schodzą głębiej.
- **Nazwy zarezerwowane** (`www`, `s3`, `mail`, `meet`, `monitor`, …) są odrzucane po stronie
  aplikacji — lista jest w kodzie, a nie w konfiguracji proxy, bo to aplikacja wie, co już zajęte.
  Rekordy jawne w DNS-ie i tak wygrywają z wieloznacznym, więc nawet slug przepuszczony przez
  pomyłkę nie przejmie `meet.` ani `mail.`.
- **Bloki dosłowne mają pierwszeństwo.** Caddy wybiera witrynę po najbardziej szczegółowym
  dopasowaniu nazwy, więc `meet.`, `monitor.`, `s3.` i domeny z `EXTRA_DOMAINS` działają dalej
  dokładnie tak, jak działały.

#### Wycofanie

`PLATFORM_SUBDOMAINS=0` (albo skasowanie linijki) w `/opt/olimpiada/.env` i wdrożenie — generator
wypuszcza wtedy konfigurację proxy **co do bajtu** taką, jaka jest dzisiaj, bez on-demand TLS
i bez bloku wieloznacznego (pilnuje tego `scripts/tests/render_caddyfile_test.sh`). Konkursy
z własnymi domenami i `EXTRA_DOMAINS` działają niezmiennie; te w subdomenach tracą adres do czasu,
aż przełącznik wróci. Rekord DNS `*` może zostać — sam z siebie niczego nie obsługuje.

### 6.6. Konkurs pod prefiksem ścieżki (`/<prefiks>/` na domenie platformy)

Tryb dla konkursu, który czeka na własny DNS (`docs/UNIWERSALNY-ETAP-1.md` § 2.3): adresy
`https://olimpiadakwantowa.pl/fizyczna/…`, bez wpisu w `.env`, bez Caddy'ego i bez DNS-u. Od zmiany
„drzewo CMS konkursu pod prefiksem” (`CHANGELOG.md`, uwaga T43) taki konkurs ma pod prefiksem
**własne drzewo stron CMS** — stronę główną, menu, dokumenty, przekierowania i ustawienia witryny
swojej, a nie platformy.

```bash
docker compose exec -T web python manage.py create_competition   --slug fizyczna --name "Olimpiada Fizyczna" --domain olimpiadafizyczna.pl   --path-prefix fizyczna --from-template przedmiotowa   --coordinator-email koordynator@example.org --dry-run      # potem bez --dry-run
```

- `--domain` jest domeną, **na którą konkurs czeka** — trafia do jego witryny Wagtaila
  (`/cms/ → Ustawienia → Witryny`). Do czasu DNS-u nic pod nią nie odpowiada i nie trzeba jej nigdzie
  wpisywać.
- Komenda zakłada witrynę konkursu z **własną stroną główną** i sekcjami z szablonu (drzewo obok
  drzewa platformy, nie pod nim) i włącza konkursowi platformy `path_prefix_routing` (§ 6.4) —
  wydruk mówi „włączono mu teraz” albo „był już włączony”. Bez konkursu platformy (brak aktywnego
  konkursu witryny domyślnej) komenda odmawia.
- Prefiks nie może być slugiem strony drugiego poziomu platformy ani adresem aplikacji
  (`Competition.clean`), a redaktor platformy nie założy potem strony o slugu równym prefiksowi
  (`CMSPage.clean`).

**Sprawdzenie po założeniu** (dwie minuty, w przeglądarce):

1. `https://<platforma>/fizyczna/` — strona główna **Olimpiady Fizycznej** (tytuł, menu z jej sekcji;
   logo i „Strona główna” prowadzą pod `/fizyczna/`).
2. `https://<platforma>/fizyczna/zadania/` — sekcja z jej drzewa; `https://<platforma>/fizyczna/<slug
   strony platformy>/` — **404** (strony platformy nie przeciekają pod prefiks, i odwrotnie).
3. W `/cms/` strona konkursu → „Podgląd” i „Zobacz na żywo” — adres pod `/fizyczna/`.
4. Wylogowany: `https://<platforma>/fizyczna/me/` przekierowuje na `/fizyczna/login/?next=…`.

**Czego ten tryb nie daje** — i dlatego nie jest domyślny: sesja i CSRF są **wspólne** z platformą
(jeden host, ciasteczka na ścieżce `/`), więc zalogowanie się w jednym konkursie loguje w drugim
(konto i tak jest jedno, § 3.8 etapu 1). Linki w listach wysyłanych poza żądaniem prowadzą pod
`https://<platforma>/fizyczna/…`.

**Przejście na własną domenę** (gdy DNS zadziała): § 6.3 dla domeny z `--domain`, potem w `/admin/ →
Konkursy` `routing_mode` = „własna domena” (prefiks można zostawić pusty). Drzewo stron zostaje to
samo — witryna już ma tę domenę. Stare adresy `/fizyczna/…` pod domeną platformy przestają wtedy
działać: jeśli były rozesłane, dopisz w `/cms/ → Ustawienia → Przekierowania` witryny **platformy**
przekierowanie `/fizyczna` na `https://olimpiadafizyczna.pl/` (Wagtail nie przekierowuje całych
poddrzew — tylko adresy dopisane z nazwy).

---

### 6.7. Uprawnienia `/cms/` per konkurs i superkoordynator (wydanie „uprawnienia CMS per konkurs”)

Do tego wydania globalna grupa `coordinator` ma prawa Wagtaila na **korzeniu** drzewa stron
i kolekcji mediów (`cms.0003`), więc koordynator drugiego konkursu edytowałby strony i media
Olimpiady Kwantowej. Wydanie niczego nie przestawia samo: po wdrożeniu `/cms/` działa **dokładnie
jak przed nim**, dopóki operator nie wykona dwóch komend poniżej. Kolejność jest jedna.

**Wdrożenie → superkoordynator → zawężenie → sprawdzenie.**

```bash
# na serwerze, w /opt/olimpiada — po zwykłym scripts/deploy.sh
# 1. obecni koordynatorzy dostają rolę platformy (wszystkie konkursy, całe /cms/, bez /admin/)
docker compose exec -T web python manage.py superkoordynator --all-current-coordinators --dry-run
docker compose exec -T web python manage.py superkoordynator --all-current-coordinators
docker compose exec -T web python manage.py superkoordynator --list

# 2. zawężenie /cms/ — najpierw na sucho, wydruk przeczytać do końca
docker compose exec -T web python manage.py scope_cms_access --dry-run
docker compose exec -T web python manage.py scope_cms_access
```

**Dlaczego superkoordynator idzie pierwszy.** Polecenie organizatora: „obecny koordynator ma nim
zostać”. `--all-current-coordinators` nadaje rolę każdemu **aktywnemu** kontu, które dziś ma rolę
koordynatora (grupa `coordinator` albo członkostwo z tą rolą) i wypisuje listę; konta nieaktywne
pomija z powodem. Uruchomiona **przed** zawężeniem sprawia, że nikt z obecnych koordynatorów ani
przez chwilę nie widzi mniej niż dziś. Komenda jest idempotentna, każde nadanie ma wpis audytu
`accounts.super_coordinator.granted` (`/coordinator/audit/`).

**Co robi `scope_cms_access`** (jedna transakcja, idempotentna):

1. zakłada grupę `superkoordynator` z prawami do korzenia drzewa i kolekcji oraz komunikatów
   i ustawień serwisu,
2. zakłada każdemu konkursowi grupę `cms:<slug>` (prawa do poddrzewa jego witryny) i kolekcję mediów,
3. przenosi obrazy i dokumenty z **korzenia** kolekcji do kolekcji konkursu — przy jednym konkursie
   sama; przy kilku tylko z `--root-media-to <slug>` (bez tej opcji pliki zostają w korzeniu i widzi
   je wyłącznie superkoordynator). Ograniczenie widoczności korzenia („tylko zalogowani”) przechodzi
   na kolekcję konkursu. Adresy obrazów i dokumentów na stronach się nie zmieniają,
4. zabiera grupie `coordinator` wszystkie uprawnienia `/cms/` (wiersze stron i kolekcji, uprawnienia
   modelowe Wagtaila i `apps.cms`); sama grupa **zostaje** — jest rolą koordynatora,
5. wpisuje koordynatorów każdego konkursu do jego `cms:<slug>` (dalej robi to serwis sam, przy
   każdej zmianie roli).

**Kontrola „przed i po” jest w komendzie.** Dla każdego koordynatora bez `is_superuser` komenda
liczy macierz możliwości (każda strona poniżej korzenia × 12 czynności, każdy obraz i dokument ×
zmiana/usunięcie/wybór, wgrywanie, komunikaty, ustawienia witryn) przed zmianą i po niej. Przy
**jednym** konkursie (dzisiejsza produkcja) macierze mają być równe — inaczej komenda wycofuje
całość, wypisuje różnicę i kończy się kodem 1. Najczęstsza przyczyna: strona wisząca w drzewie poza
witryną konkursu (bezpośrednio pod korzeniem). Wtedy przenieś ją pod stronę główną albo skasuj
i uruchom ponownie. Wydruk kończy się wierszem `bez zmian <e-mail>: te same możliwości w /cms/` dla
każdego koordynatora — to jest dowód dla organizatora.

**Sprawdzenie po komendzie** (5 minut):

- koordynator (konto bez roli superkoordynatora, jeżeli takie jest) loguje się do `/cms/`: widzi
  stronę główną swojego konkursu, bibliotekę obrazów i dokumentów w kolekcji „<nazwa konkursu>”;
  wgranie obrazu trafia do tej kolekcji,
- superkoordynator widzi całe drzewo, wszystkie kolekcje, komunikaty i ustawienia serwisu;
  w `/coordinator/` ma w menu sekcję „Konkursy platformy”,
- `docker compose exec -T web python manage.py scope_cms_access --dry-run` wypisuje „bez zmian”.

**Przed komendą nic się nie psuje.** Sygnały i zawężenie w `/cms/` rozpoznają stan „przed” po tym,
że grupa `coordinator` ma jeszcze prawa do korzenia — i wtedy nie robią niczego. Wydanie można więc
wdrożyć i zostawić bez komend; skutkiem jest wyłącznie dzisiejsze zachowanie.

**Wycofanie.** Komenda nie jest migracją, więc nie cofa się jej `migrate`. W
`/cms/ → Ustawienia → Grupy → coordinator` zaznacz ponownie „Dostęp do panelu”,
uprawnienia obrazów i dokumentów, prawa do strony „Root” (dodawanie, edycja, publikacja, blokowanie,
odblokowanie) i do kolekcji „Root”. Od chwili, w której grupa znów ma prawa do korzenia, instalacja
zachowuje się jak przed komendą. Grup `cms:<slug>` i `superkoordynator` nie trzeba kasować.

**Superkoordynator na co dzień.**

```bash
docker compose exec -T web python manage.py superkoordynator --grant adres@example.org
docker compose exec -T web python manage.py superkoordynator --revoke adres@example.org
docker compose exec -T web python manage.py superkoordynator --list
```

Albo w `/admin/ → Użytkownicy`: zaznacz konta i wybierz akcję „Nadaj rolę superkoordynatora” /
„Odbierz rolę superkoordynatora” — akcje widzi wyłącznie superużytkownik. Obie drogi zapisują wpis
audytu. Dopisanie grupy `superkoordynator` ręcznie w formularzu konta też działa, ale **bez** wpisu
audytu — nie rób tego. Rola nie daje `/admin/` (to zostaje dla `is_superuser`) ani zarządzania
kontami, grupami, witrynami i kolekcjami w `/cms/`.

## 7. Lista kontrolna incydentu

Otwórz, gdy przyszedł alarm albo telefon „nie działa”. Kolejność jest od najtańszego do
najdroższego i ma jeden cel: **nie zrobić niczego nieodwracalnego w pierwszych pięciu minutach.**

### Krok 1 – co widzi uczestnik (30 sekund)

```
https://olimpiadakwantowa.pl/status/
```

Ta strona mówi, który podsystem nie odpowiada, i jest tą samą stroną, którą trzeba podać
uczestnikom. Jeśli sama się nie otwiera – przejdź do kroku 2.

### Krok 2 – co widzi host (2 minuty)

```bash
ssh -i ~/.ssh/olimpiada_deploy root@olimpiadakwantowa.pl
cd /opt/olimpiada
docker compose ps --format 'table {{.Service}}\t{{.State}}\t{{.Health}}'
df -h /                     # wolne miejsce – najczęstsza przyczyna „nagle wszystko stanęło”
docker compose logs --tail 100 <usługa-która-nie-jest-healthy>
```

### Krok 3 – zatrzymaj utratę danych, zanim zaczniesz naprawiać

Jeśli awaria dotyczy **bazy albo magazynu plików**, a etap jest otwarty:

```bash
docker compose stop web        # uczestnicy widzą błąd zamiast po cichu gubić prace
```

Lepszy jest jawny brak dostępu niż serwis, który przyjmuje pracę i jej nie zapisuje. Zaraz potem
ogłoszenie w CMS-ie (`/cms/`, baner) – ten sam tekst zobaczą na `/status/`.

### Krok 4 – typowe przyczyny, w kolejności częstości

| Objaw | Najpierw sprawdź |
|-------|------------------|
| `queue` na czerwono | `docker compose logs worker beat --tail 100`; brak pulsu = nie żyje worker albo beat |
| `storage` na czerwono | `docker compose logs minio --tail 50`; `df -h` |
| `database` na czerwono | `df -h` (pełny dysk zatrzymuje zapisy), `docker compose logs db --tail 100` |
| wszystko na czerwono | `df -h`, `free -m`, `uptime` – host, nie aplikacja |
| dużo błędów 500 | `docker compose logs web --tail 200 \| grep -i traceback` |
| listy nie wychodzą | `docker compose logs mail --tail 100`; rekordy z `/opt/olimpiada/mail-dns.txt` |
| certyfikat wygasł | `docker compose logs proxy --tail 100`; rekord DNS domeny |

### Krok 5 – restart, od najwęższego

```bash
docker compose restart <jedna-usługa>
docker compose up -d --force-recreate <jedna-usługa>
docker compose down && docker compose up -d       # ostateczność; wolumeny zostają
```

`docker compose down -v` **kasuje wolumeny razem z bazą i pracami uczestników.** Tego polecenia
nie ma w tym runbooku i nie ma go po co znać.

### Krok 6 – po incydencie

1. sprawdź kopię: `docker compose exec web python manage.py record_backup_status --show`,
2. sprawdź, co zostało w audycie (`Panel → Audyt`),
3. jeśli uczestnicy stracili czas – przesunięcie terminu etapu robi koordynator w panelu,
   a nie nikt inny i nie w bazie,
4. zapisz w `docs/BACKLOG.md`, czego zabrakło, żeby wykryć to szybciej.

### Kiedy odtwarzać z kopii

Dopiero gdy dane są **nieodwracalnie** uszkodzone albo skasowane – nie po awarii, którą naprawia
restart. Odtworzenie do nowej bazy (§ 2) nic nie psuje i można je zrobić równolegle do diagnozy;
przełączenie serwisu na odtworzone dane (§ 2.3) jest osobną decyzją i kosztuje wszystko, co
zapisano od momentu wykonania kopii.

---

## 8. Lista kontrolna po wdrożeniu etapu 2 (v0.24.0)

Etap 2 (`docs/UNIWERSALNY-ETAP-2.md`) dokłada siedem obszarów konfiguracji i **żaden z nich nie ma
zmienić niczego w Olimpiadzie Kwantowej**. Ta sekcja zamienia listę z § 0.5 tamtego dokumentu na
komendy, które operator wykonuje po każdym wydaniu z serii E–K (`v0.24.0`–`v0.30.0`), w kolejności
wykonywania. Punkty 1–13 z etapu 1 (§ 0.3 `UNIWERSALNY-ETAP-1.md`) **obowiązują bez zmian** i idą
przed tymi.

**Co jest już sprawdzone testem, a czego tu nie ma.** Część listy § 0.5 pilnuje suita i nie ma
powodu powtarzać jej ręcznie: katalog przełączników i menu koordynatora bez flag
(`apps/tenancy/tests/test_golden_single_competition.py`, `apps/web/tests/test_coordinator_nav_flags.py`),
kontrakt `/status.json` razem z kolejnością kluczy, jeden `Locale` i brak prefiksu języka
(`apps/tenancy/tests/test_i18n.py`), uprawnienia grupy `coordinator` w `/cms/` przed i po `scope_cms_access`
(`apps/cms/tests/test_cms_scope.py`, `apps/cms/tests/test_cms_permissions_per_competition.py`), 404 na `/setup/` przy skonfigurowanej instalacji
(`apps/tenancy/tests/test_setup.py`) oraz przebieg dwóch konkursów obok siebie
(`apps/web/tests/test_e2e_two_competitions.py`, `e2e/check_stage2_*.py`). **Tutaj stoi to, czego
test sprawdzić nie może**: porównanie z produkcją sprzed wdrożenia i stan konkretnej bazy.

### 8.1. Przed wdrożeniem: materiał porównawczy

Bez tego kroku punkty 16–19 są niesprawdzalne — nie ma z czym porównywać. Wykonuje się go **przed**
`scripts/deploy.sh`, z katalogu roboczego poza repozytorium (brudnopis operatora), bo pliki niosą
dane osobowe i nie wolno ich commitować.

```bash
# na serwerze, w /opt/olimpiada
TAG=v0.24.0
mkdir -p /opt/olimpiada-backups/przed-${TAG} && cd /opt/olimpiada-backups/przed-${TAG}

# 1. strony złote: dokładnie te adresy, które wymienia § 0.5 (punkty 14, 16, 19, 21)
for path in / /register/ /wyniki/ /dokumenty/regulamin/ /dokumenty/rodo/ /status.json; do
  curl -sS -D nagl$(echo "$path" | tr '/' '_').txt \
       -o tresc$(echo "$path" | tr '/' '_').html "https://olimpiadakwantowa.pl$path"
done

# 2. każda ogłoszona tabela wyników – po jednym pliku na publikację (punkt 16)
docker compose exec -T web python manage.py shell -c "
from apps.results.models import ResultsPublication
print('\n'.join(str(row.stage_id) for row in ResultsPublication.objects.all()))
" | while read -r stage; do
  curl -sS -o wyniki-${stage}.html "https://olimpiadakwantowa.pl/results/${stage}/"
done

# 3. snapshoty publikacji jako dane (wydania I i J – § 3 planu etapu 2)
docker compose exec -T web python manage.py dumpdata results.ResultsPublication \
    --indent 2 > publikacje-przed-${TAG}.json
```

### 8.2. Po wdrożeniu: komendy

Kolejność jest istotna: najpierw pytamy, czy baza jest w stanie, w jakim miała być (migracje,
domeny, członkostwa), a dopiero potem porównujemy to, co widzi uczestnik. Odwrotna kolejność każe
diagnozować różnicę w HTML-u, której przyczyną jest niewykonana migracja.

```bash
# na serwerze, w /opt/olimpiada

# 1. żadnej migracji do wykonania – pusty wynik znaczy „wszystkie zastosowane”
docker compose exec -T web python manage.py showmigrations | grep '\[ \]'

# 2. modele zgodne z migracjami – wdrożenie z niezacommitowaną zmianą modelu kończy się tutaj
docker compose exec -T web python manage.py makemigrations --check --dry-run

# 3. role kontra członkostwa (§ 6.1) – ma wyjść zero rozjazdów
docker compose exec -T web python manage.py check_memberships

# 4. domena w trzech miejscach naraz: Caddy, ALLOWED_HOSTS, CSRF_TRUSTED_ORIGINS
docker compose exec -T web python manage.py check_domains --all

# 5. wersja odpowiadającej aplikacji – ma być tagiem, który właśnie wjechał
curl -sS https://olimpiadakwantowa.pl/status.json | python3 -m json.tool | grep -E '"(version|setup_pending|status)"'
```

Punkt 22 listy § 0.5 sprawdza się jedną linijką i ma dać **404**: kreator pierwszego uruchomienia
nie istnieje na instalacji, która ma konkurs i superużytkownika.

```bash
curl -sS -o /dev/null -w '%{http_code}\n' https://olimpiadakwantowa.pl/setup/     # oczekiwane: 404
```

### 8.3. Zapytania kontrolne do bazy

Wchodzi się przez `docker compose exec -T db psql -U olimpiada -d olimpiada -c "…"`. Każde
zapytanie ma **jedną** oczekiwaną odpowiedź i jest wypisana obok — wynik inny niż ta odpowiedź
zatrzymuje wdrożenie, a nie zaczyna dyskusję.

```sql
-- 1. przełączniki każdego konkursu. Olimpiada Kwantowa (slug „kwantowa”) ma mieć {} albo
--    wyłącznie flagi etapu 1 (memberships_enforced, competition_settings_page). Każda flaga
--    etapu 2 w tym wierszu to funkcja zapalona u działającej olimpiady bez decyzji organizatora.
select slug, routing_mode, path_prefix, feature_flags from tenancy_competition order by id;

-- 2. definicje zgód Konkursu #1: dokładnie 4 (regulamin, RODO, opiekun, publikacja nazwiska).
--    Wiersz nadmiarowy albo brakujący znaczy, że migracja przepisująca zgody zrobiła co innego
--    niż kopię stałej – a to jest jedyne miejsce, w którym treść oświadczenia mogłaby się zmienić.
select count(*) from accounts_consentdefinition
 where competition_id = (select id from tenancy_competition order by id limit 1);

-- 3. szablony dokumentów Konkursu #1: dokładnie 5 (laureat, finalista, uczestnik, opiekun,
--    warsztaty), wszystkie w tej samej wersji.
select version, count(*) from tenancy_documenttemplate
 where competition_id = (select id from tenancy_competition order by id limit 1)
 group by version;

-- 4. regiony Konkursu #1: 18 (kraj + 16 województw + „poza Polską”). Liczba inna znaczy, że
--    migracja z Voivodeship policzyła województwa drugi raz albo pominęła korzeń.
select count(*) from accounts_region
 where competition_id = (select id from tenancy_competition order by id limit 1);

-- 5. uczestnik należy do jednego konkursu i ma kod z jego prefiksu – zero wierszy w odpowiedzi.
select p.id, p.public_code from accounts_participant p
  join tenancy_competition c on c.id = p.competition_id
 where p.public_code not like c.public_code_prefix || '%';

-- 6. jeden język treści (punkt 20–21 listy) – ma być dokładnie jeden wiersz.
select count(*) from wagtailcore_locale;
```

### 8.4. Porównanie stron złotych

To jest punkt 16 listy § 0.5 wykonany narzędziem zamiast okiem. Wykonuje się go **po** § 8.2,
z tego samego katalogu brudnopisu, w którym leżą pliki z § 8.1.

```bash
TAG=v0.24.0
cd /opt/olimpiada-backups/przed-${TAG}
mkdir -p ../po-${TAG} && cd ../po-${TAG}

for path in / /register/ /wyniki/ /dokumenty/regulamin/ /dokumenty/rodo/; do
  curl -sS -o tresc$(echo "$path" | tr '/' '_').html "https://olimpiadakwantowa.pl$path"
done
diff -r ../przed-${TAG} . --exclude='nagl*' --exclude='*.json'
```

Czego `diff` **ma** nie pokazać: ani jednej różnicy w `/register/` (brzmienie czterech zgód
i odnośniki do `/dokumenty/regulamin/` oraz `/dokumenty/rodo/` — punkt 14), ani jednej w tabelach
wyników (punkt 16). Czego pokazanie jest w porządku: znacznika czasu w `/status.json` i numeru
wersji zasobu statycznego (`?v=…`), jeżeli wydanie przebudowało arkusz stylów.

Punkty, których nie da się porównać plikiem i które zostają ręczne: pobranie dyplomu wystawionego
**przed** wdrożeniem (ten sam numer, kod weryfikacyjny i linia podpisu — punkt 18), `/kalendarz.ics`
uczestnika (`PRODID`, `X-WR-CALNAME`, `UID` — punkt 19) oraz wejście do `/cms/` na koncie
koordynatora (drzewo stron, kolekcje mediów, brak nowego wyboru języka — punkt 20). Każdy z nich
wymaga zalogowanego konta, więc robi je człowiek, a nie `curl`.

### 8.5. Kolejność zapalania flag u drugiego konkursu

Flagi zapala się **pojedynczo i w tej kolejności**, wpisując je do `feature_flags` w
`/admin/ → Konkursy → <konkurs>` (§ 6.4). Kolejność nie jest dowolna: każda grupa zakłada, że
poprzednia już stoi, a zapalenie wszystkiego naraz zamienia pierwszą usterkę w piętnaście
podejrzanych.

| # | Flagi | Co sprawdzić, zanim zapalisz następną |
|---|---|---|
| 1 | `per_competition_consents`, `document_templates` | `/coordinator/consents/` i `/coordinator/documents/` otwierają się; `/register/` konkursu pokazuje **te same** zgody, co przed zapaleniem (definicje są kopią zestawu domyślnego) |
| 2 | `competition_branding_in_mail` | list aktywacyjny z rejestracji testowej ma temat i podpis tego konkursu, a nie platformy |
| 3 | `scoped_cms_permissions` | od wydania „uprawnienia CMS per konkurs” flaga **nie jest potrzebna**, jeżeli instalacja przeszła § 6.7 (po `scope_cms_access` każdy konkurs jest zawężony). Przed § 6.7 flaga daje konkursowi grupę `cms:<slug>` **obok** grupy globalnej — czyli nic nie zawęża; nie zapalaj jej zamiast § 6.7 |
| 4 | `custom_regions` | `/coordinator/regions/` pokazuje 18 wierszy startowych; lista województw w rejestracji nie zmienia się, dopóki regiony nie zostaną poprawione |
| 5 | `institution_types`, `custom_school_directory` | `/coordinator/registration-profile/` i `/coordinator/institutions/`; **podgląd** wgrania wykazu (bez potwierdzenia) przed pierwszym prawdziwym importem |
| 6 | `process_editor`, `categories` | `/coordinator/pipeline/` — konkurs założony komendą ma **pusty tor**: kroki dopisuje się przyciskiem „Dopisz krok”, po jednym na etap, zanim ktokolwiek policzy kwalifikację |
| 7 | `weighted_scoring`, `reviewer_roles`, `team_entries` | wagi i remisy na ekranie etapu; przeliczenie etapu próbnego daje tę samą tabelę, co przed zapaleniem, dopóki wagi są `1/1` |
| 8 | `fees`, `onsite_logistics` | `/coordinator/fees/` i `/coordinator/venues/`; rejestr należności **pusty**, dopóki cennik nie zostanie naliczony |
| 9 | `content_translations` | dopiero po ustawieniu `WAGTAIL_I18N_ENABLED` i drugiego `Locale` — flaga bez nich nie ma czego włączyć |
| 10 | `participant_forum` | **dopiero po uzgodnieniu dyżuru moderacyjnego** (§ 6.4): `/coordinator/forum/categories/` — założyć pierwszy dział, `/coordinator/forum/settings/` — potwierdzić tryb „przed publikacją”, a potem napisać wpis z konta uczestnika i sprawdzić, że odznaka przy „Forum uczestników” w menu panelu urosła o jeden |

Po każdej grupie: zaloguj się na konto jednej osoby z każdej roli **tego** konkursu i sprawdź, że
widzi to, co widziała. Cofnięcie jest tą samą jedną wartością w `feature_flags` i nie wymaga
wdrożenia — ale tylko wtedy, gdy ktoś zauważy w tej samej minucie.

Konkursu #1 ta tabela **nie dotyczy**: Olimpiada Kwantowa zostaje z `feature_flags` zawierającym
wyłącznie flagi etapu 1 i tak ma zostać przez cały sezon (decyzja D8, `docs/UNIWERSALNY-ETAP-2.md`
§ 6).

---

## 9. Aktualizacja frameworka (v0.26.0)

### 9.1. Co się zmieniło

Wydanie v0.26.0 nie dokłada ani jednej funkcji — podnosi stos, na którym stoi wszystko pozostałe:

| Pakiet | Było (v0.25.0) | Jest (v0.26.0) | Dlaczego |
|---|---|---|---|
| `django` | 5.1.15 | 6.1.1 | prośba organizatora; 5.1 wychodzi z obsługi bezpieczeństwa |
| `wagtail` | 6.3.8 | 8.0 | pierwsza linia zgodna z Django 6.1 (6.3 wymaga Django < 5.2) |
| `djangorestframework` | 3.15 | 3.18.1 | 3.15 nie deklaruje Django 6 |
| `django-redis` | 5.4 | 7.0.0 | jw. (`Django>=5.2` w metadanych) |
| `drf-spectacular` | 0.28 | 0.30.0 | jw. |
| `django-simple-captcha` | 0.6 | 0.7.0 | jw. |
| `django-environ` | 0.12 | 0.14.0 | jw. |
| `celery` | 5.5 | 5.6.3 | zgodność z `django-celery-beat` 2.9 |
| `django-celery-beat` | 2.8.1 | 2.9.0 | najnowsze wydanie — **z obejściem**, patrz § 9.2 |
| `django-allauth` | 65.x | 65.19.4 | jw. |

Zmian w kodzie aplikacji ta aktualizacja wymagała **jednej**: do `INSTALLED_APPS` doszło
`django.contrib.postgres`. Aplikacja nie wnosi tabel ani migracji — rejestruje `SearchVectorField`
i `GinIndex`, z których zbudowany jest model `wagtailsearch.IndexEntry` bazodanowej wyszukiwarki
Wagtaila. Django od 6.0 sprawdza to jawnie (`postgres.E005`), więc bez tego wpisu `manage.py check`
kończy się sześcioma błędami. Żadna migracja **naszych** aplikacji nie powstała
(`makemigrations --check --dry-run` jest czysty), żaden test nie został złagodzony.

Wymagania środowiska, które trzeba znać przed wdrożeniem: Django 6.1 wymaga **Pythona ≥ 3.12**
(obraz ma 3.12.14; od § 21 – 3.14) i **PostgreSQL-a ≥ 15** (compose stawiał wtedy `postgres:16-alpine`; od § 19 – `postgres:18-alpine`).
Obie granice są spełnione — ale gdyby ktoś kiedyś cofnął bazę do 14, aplikacja nie wstanie.

### 9.2. Obejście `django-celery-beat` (i kiedy je usunąć)

`django-celery-beat` 2.9.0 — najnowsze wydanie na 18.09.2026 — deklaruje w metadanych
`Django<6.1,>=2.2`. Bez obejścia `uv pip install -r pyproject.toml` w `backend/Dockerfile` kończy
się `ResolutionImpossible`, czyli **obraz produkcyjny w ogóle się nie buduje**.

Obejście jest jedną sekcją w `backend/pyproject.toml`:

```toml
[tool.uv]
override-dependencies = ["django>=6.1,<6.2"]
```

Nadpisywana jest deklaracja, która blokuje (wymaganie na `django`), a nie pakiet, który ją napisał.
Zakres override'a jest identyczny z pinem w `dependencies`, więc niczego nie poszerza. Sprawdzone:
uv **0.4.30** (ta wersja jest przypięta w `backend/Dockerfile`) czyta `[tool.uv]` z `pyproject.toml`
także dla `uv pip install -r pyproject.toml` — z sekcją resolver kończy pracę („Resolved 126
packages”), bez niej wypisuje wprost konflikt z `django-celery-beat`. Dockerfile nie wymagał zmiany.

Że deklaracja jest przesadną ostrożnością, a nie faktem, potwierdzone czterema dowodami na
Django 6.1.1:

1. wszystkie 21 migracji `django_celery_beat` aplikuje się na pustej bazie bez błędu,
2. `celery -A config beat --scheduler django_celery_beat.schedulers:DatabaseScheduler` startuje
   i chodzi (zatrzymany dopiero limitem czasu), bez jednego tracebacku,
3. do **pustej** bazy scheduler wpisał komplet zadań okresowych (8 pozycji z
   `CELERY_BEAT_SCHEDULE` + `celery.backend_cleanup`) i zaczął je wysyłać,
4. strony zadań okresowych w `/admin/` renderują się (200).

**Warunek usunięcia obejścia — jeden i sprawdzalny:** pierwsze wydanie `django-celery-beat`, które
w metadanych dopuszcza Django 6.1 (`Django<6.2` albo bez górnej granicy). Sprawdzenie zajmuje
chwilę:

```bash
docker compose exec -T web pip index versions django-celery-beat
docker compose exec -T web python -c "import importlib.metadata as m; print([r for r in m.requires('django-celery-beat') if r.lower().startswith('django')])"
```

Gdy warunek jest spełniony, znika **sekcja `[tool.uv]` i ostrzegawczy komentarz przy pinie
`django-celery-beat` w `dependencies`** — obie rzeczy naraz, bo opisują to samo.

### 9.3. Wycofanie (rollback)

**Migracji Wagtaila nie da się w praktyce cofnąć.** Aktualizacja aplikuje osiem migracji, z czego
siedem to Wagtail i `wagtailsearch` (`wagtailcore.0095`–`0098`, `wagtailadmin.0006`,
`wagtailsearch.0010`, `wagtailusers.0015`). Wagtail nie utrzymuje odwracalności migracji między
liniami głównymi, a `migrate wagtailcore <stara>` na produkcji jest operacją bez pokrycia testowego.
Dlatego **jedyną** przewidzianą drogą powrotu jest odtworzenie bazy z kopii, a nie migracja wstecz.

Procedura, w tej kolejności:

1. **Zatrzymaj aplikację, zostaw bazę.** `docker compose stop web worker beat` — proxy i `db`
   zostają, żeby nikt nie zapisał niczego w połowie odtwarzania.
2. **Weź kopię sprzed migracji.** Robi ją automatycznie krok `4a/8` w `scripts/deploy.sh`:
   `/opt/olimpiada-backups/pre-deploy-<data>-<wersja>.dump` (format `pg_dump -Fc`). Interesuje Cię
   ta, której znacznik niesie **poprzednie** wydanie: `ls -1t /opt/olimpiada-backups/pre-deploy-*.dump`.
3. **Odtwórz bazę** według § 2 („Odtwarzanie”) — ta sama procedura, ten sam plik, żadnego nowego
   narzędzia.
4. **Cofnij obraz.** W `.env` ustaw `APP_VERSION` na poprzednie wydanie (albo `WEB_IMAGE` na jego
   tag w GHCR) i `docker compose up -d web worker beat`. Obraz poprzedniej wersji nadal ma
   Django 5.1 i Wagtail 6.3, więc do **odtworzonej** bazy pasuje dokładnie.
5. **Sprawdź** `/status.json`, `/`, `/cms/` i `/admin/` oraz `docker compose ps` (trzy usługi
   `healthy`).

Czego **nie** robić: uruchamiać starego obrazu na nowej bazie. Baza po migracjach Wagtaila 8 ma
kolumny i tabele, o których Wagtail 6.3 nie wie — część panelu jeszcze się otworzy i to jest
najgorszy możliwy wariant, bo awaria wyjdzie dopiero przy zapisie strony.

### 9.4. Co sprawdzić po wdrożeniu

Poza listą z § 8.2 (ta obowiązuje nadal) — cztery rzeczy, które dotyczą wyłącznie tej aktualizacji:

| # | Sprawdzenie | Oczekiwane |
|---|---|---|
| 1 | `docker compose exec -T web python manage.py check` | „System check identified no issues” (gdyby wróciło `postgres.E005`, z `INSTALLED_APPS` wypadło `django.contrib.postgres`) |
| 2 | `curl -sI https://<domena>/ \| grep -ci '^content-security-policy'` | **1** — nagłówek jest nadal nasz (`apps/web/middleware.py`, z nonce'em). Django 6.0 ma **własny** `ContentSecurityPolicyMiddleware`; nie włączamy go i `SECURE_CSP` zostaje nieustawione, bo dwa nagłówki znaczą przecięcie polityk, a nie sumę |
| 3 | `docker compose logs beat --since 5m` | wpisy `Scheduler: Sending due task …`, zero tracebacków |
| 4 | `/cms/` → obraz w dowolnym artykule | rendition renderuje się. Wagtail 8 **przestał** automatycznie konwertować AVIF i WebP do PNG; gdyby redakcja miała takie źródła, wraca się do starego zachowania przez `WAGTAILIMAGES_FORMAT_CONVERSIONS` (dziś w repozytorium nieustawione, bo biblioteka jest w JPEG/PNG) |

### 9.5. Poczta: `EMAIL_*` → `MAILERS` (dług spłacony)

Django 6.1 oznaczyło wszystkie ustawienia `EMAIL_*` jako przestarzałe (znikają w 7.0) na rzecz
słownika `MAILERS` — i dawało z tego powodu **dziewięć** ostrzeżeń `RemovedInDjango70Warning` przy
każdym uruchomieniu. Konfiguracja jest już przeniesiona i tych ostrzeżeń nie ma.

**Dla operatora nie zmienia się nic.** Wejściem nadal są te same zmienne w `/opt/olimpiada/.env`:
`EMAIL_URL` (adres relaya razem z poświadczeniami i szyfrowaniem) oraz `EMAIL_TIMEOUT`.
`config/settings/base.py` składa z nich `MAILERS = {"default": {"BACKEND": …, "OPTIONS": {…}}}` —
te same wartości, które dotąd stały w `EMAIL_HOST`, `EMAIL_PORT`, `EMAIL_HOST_USER`,
`EMAIL_HOST_PASSWORD`, `EMAIL_USE_TLS`/`EMAIL_USE_SSL` i `EMAIL_TIMEOUT`, tylko w jednym słowniku
zamiast w siedmiu ustawieniach. `.env` nie wymaga **żadnej** edycji, a ostrzeżenie startowe
„`EMAIL_URL` wskazuje localhost:25” mówi dalej to samo i o tej samej zmiennej.

Czego pilnują testy, żeby to została prawda: `backend/apps/core/tests/test_mailers_config.py`.
Sprawdza cztery rzeczy naraz — że każda droga wysyłki kończy się w `mail.outbox` (w policzalnej
liczbie sztuk), że pod ustawieniami produkcyjnymi z podanym `EMAIL_URL` powstaje dokładnie ten
nadajnik SMTP, którego się spodziewamy, że żaden moduł ustawień nie definiuje już nazwy `EMAIL_*`
(moduł z jedną i drugą naraz Django odrzuca wyjątkiem, więc objawem byłby nieuruchamiający się
kontener) i że wysyłka nie wywołuje ostrzeżeń o wycofaniu.

**Drugi nadajnik — organizator z własną domeną.** Gdyby konkurs dołożony do platformy miał wysyłać
listy własnym relayem (bo SPF/DKIM jego domeny nie obejmują naszego), dopisuje się do `MAILERS`
drugi alias obok `"default"` — np. `"fizyczna"` z własnym hostem, użytkownikiem i hasłem z osobnej
zmiennej środowiskowej — a w miejscu wysyłki wskazuje się go argumentem `using="fizyczna"`
(`EmailMessage.send(using=…)`, `send_mail(…, using=…)`). Kosztem nie jest sam słownik, tylko
**wybór**: dzisiaj żadna droga wysyłki nie pyta o konkurs w tej sprawie, więc alias musiałby
dojść tam, gdzie dziś dochodzi nadawca — do `apps/core/tasks.py::mail_from` i do zadania
`send_mail_task`, jako kolejny prosty argument obok adresu nadawcy. To jest osobna decyzja
organizatora, razem z `Reply-To` i prefiksem tematu (`docs/UNIWERSALNY-ETAP-2.md` § 0.1), a nie
skutek uboczny tej migracji.

**Jedna pułapka na zapas**, gdyby ktoś przełączył `EMAIL_URL` na dostawcę zewnętrznego
z uwierzytelnieniem (README § 4.1, wariant B): powiadomienia **Wagtaila** (obieg redakcyjny w
`/cms/`) wysyłają listy przez przestarzałe `get_connection(username=None, password=None, …)`,
a Django przy włączonym `MAILERS` traktuje takie `None` jak jawne „bez poświadczeń” i nadpisuje
nimi to, co stoi w `OPTIONS`. Naszej poczty to nie dotyczy (przez `MAILERS` idzie wszystko,
co wysyła aplikacja), a dzisiejszego relaya w compose też nie, bo `smtp://mail:587` żadnego
logowania nie wymaga. Przy dostawcy z hasłem powiadomienie redakcyjne dostałoby jednak odmowę
`530` — objaw głośny, nie cichy. Znika to razem z Django 7.0, które `get_connection()` skasuje.

### 9.6. reportlab 5.x

Do v0.26.0 `backend/pyproject.toml` trzymał `reportlab>=4,<5`, więc produkcja składała wszystkie
dokumenty biblioteką **4.5.1**, podczas gdy obraz deweloperski niósł już **5.0.1** — rozjazd
starszy niż sama aktualizacja frameworka i niewygodny z jednego powodu: testy PDF-ów sprawdzały
bibliotekę, której produkcja nie uruchamiała. Od v0.26.1 pin brzmi `reportlab>=5.0,<6` i obie
strony mają 5.0.1 (najnowsze wydanie na dzień 18.09.2026; linia 5.x ma dotąd tylko 5.0.0 i 5.0.1).
Nic w drzewie zależności reportlaba nie ogranicza — w szczególności **nie** robi tego `pyhanko`,
który składu PDF-ów w ogóle nie dotyka: w rozwiązaniu `uv pip compile --extra dev` wiersz
`reportlab==5.0.1` ma jedno źródło, `olimpiada (pyproject.toml)`.

Przejście jest małe i to jest sedno decyzji. Wobec 4.5.1 wydanie 5.0 zmienia w kodzie biblioteki
jedenaście plików i niesie dokładnie jedną zmianę zachowania, która mogłaby nas dotyczyć:
`rl_config.trustedHosts = None` znaczy teraz „żaden host nie jest zaufany”, a nie „wszystkie”
(dotyczy `open_for_read`, czyli wczytywania zasobu **adresem**). Nas nie dotyczy, bo obrazy
podajemy zawsze bajtami — `ImageReader(BytesIO(...))` w `apps/results/certificates.py` — a kroje
ścieżką w repozytorium; ani jedno wywołanie nie wychodzi do sieci. Poza tym znikły dwa zaplecza
opcjonalne (`rl_renderPM`, `pyRXP`), a `Canvas.getpdfdata()` koduje latin1 zamiast utf-8 — żadnej
z tych trzech rzeczy nie używamy (`grep` po `apps/` i `config/` nie daje trafienia).

Sprawdzone porównaniem dokumentów, a nie deklaracją. Dwanaście dokumentów — pięć rodzajów dyplomu
w układzie wbudowanym, dyplom na szablonie graficznym (tło, logo, trzy podpisy, kod QR), wzór zgody
opiekuna, protokół etapu, trzy listy logistyczne i rachunek za wpisowe — złożono **obiema** wersjami
z tych samych danych (zamrożony zegar, `rl_config.invariant = 1`, baza testowa zakładana od zera,
ustalone ziarno fabryk i generatora kodów publicznych). Wszystkie dwanaście par wyszło **bajt
w bajt** identycznie: ta sama paginacja, ten sam format strony, ten sam tekst razem z polskimi
znakami, te same kroje (`DejaVuSans`, `DejaVuSans-Bold`), tyle samo obrazów i zerowe przesunięcie
przebiegów tekstu (porównanie pypdf, macierz `tm` przebieg po przebiegu). Że porównanie mierzy
wersję biblioteki, a nie szum przebiegu, potwierdza próba kontrolna: dwa uruchomienia na 5.0.1
dają pliki identyczne.

Osobno warty odnotowania skutek dotyczy `backend/apps/cms/fixtures/documents/zgoda-opiekuna.pdf` —
pliku składanego komendą `build_guardian_consent_pdf`, trzymanego w repozytorium i porównywanego
w testach **bajt w bajt** (`test_guardian_consent_pdf_is_rebuilt_byte_for_byte`). Z 5.0.1 wychodzi
dokładnie ten plik, który w repozytorium leży (to samo sha256), więc regeneracji nie było potrzeby
i jej nie zrobiono.

**Wycofanie.** Jedną linią i przebudową obrazu: w `backend/pyproject.toml` wróć do
`reportlab>=4,<5`, zbuduj obraz od nowa (lokalnie `docker compose build web`, na produkcji zwykłą
drogą z § 4.2) i odtwórz `web`, `worker` oraz `beat`. Migracji ani danych to nie dotyka: reportlab
niczego nie zapisuje w bazie, a dokumenty powstają od nowa przy każdym pobraniu
(`apps/results/certificates.py`), więc wycofanie jest natychmiastowe i bezstratne.

### 9.7. Reset hasła: host, język, nadawca, konta bez hasła (AUTH-01a, `docs/tasks/AUTH-01a.md`)

Jak działa: link w liście prowadzi pod **host, z którego przyszło żądanie** (`iqo-official.org`,
`olimpiadakwantowa.pl`, `/<prefiks>/` konkursu pod prefiksem), list jest w języku interfejsu tego
konkursu i – od AUTH-01a – wychodzi od **nadawcy konkursu** (`Competition.from_email`, pusty =
`DEFAULT_FROM_EMAIL`), tak jak aktywacja i zaproszenia. List idzie zadaniem na kolejce `mail`.
Konto z Google/Facebooka bez hasła dostaje link, gdy adres potwierdził dostawca albo nasza
aktywacja; konto przed aktywacją dostaje link resetu, którego zapis aktywuje konto; zaproszony uczeń
– ponowione zaproszenie (najwyżej raz na 10 min z formularzy publicznych); konto zablokowane
i zanonimizowane – nic. Strona odpowiedzi jest zawsze ta sama. Limit: 5/h na IP, na IP+adres
i **na adresata** (bez IP). Koordynator nie aktywuje ręcznie konta z niezaakceptowanym zaproszeniem
– wysyła zaproszenie ponownie.

**Nadawca a relay.** `ALLOWED_SENDER_DOMAINS` (domyślnie `SITE_DOMAIN`; lista rozdzielona spacją) czyta
i usługa `mail`, i aplikacja: nadawca konkursu spoza listy jest pomijany – listy idą od
`DEFAULT_FROM_EMAIL`, a w logu `web`/`worker` pada raz ostrzeżenie „Nadawca konkursu … jest spoza
ALLOWED_SENDER_DOMAINS”. Druga domena (np. `iqo-official.org`) – **wyłącznie** procedurą § 49
(MAIL-01): `scripts/mail_add_domain.sh <domena>` na serwerze (klucz DKIM, wpis w `.env`, rekordy DNS
do wklejenia), rekordy u operatora strefy, `--check`, odtworzenie `web`/`worker`/`beat`, a dopiero na
końcu `from_email` konkursu. Koordynator widzi ostrzeżenie na pulpicie, dopóki domena nadawcy jest
spoza relaya albo bez udanego `manage.py check_mail_dns`.
W wariancie B (zewnętrzny dostawca) wolno ustawić `*` – wtedy aplikacja nie ogranicza nadawców.

Do sprawdzenia na produkcji (jednorazowo i po każdej zmianie nadawcy konkursu):

1. **Nadawca każdego konkursu jest w `ALLOWED_SENDER_DOMAINS`.** Inaczej aplikacja po cichu (poza
   jednym ostrzeżeniem w logu) wysyła od `DEFAULT_FROM_EMAIL`. Sprawdzenie:
   `docker compose exec web python manage.py shell -c "from apps.tenancy.models import Competition as C; print(list(C.objects.values_list('slug','from_email')))"`
   i `docker compose logs web worker | grep ALLOWED_SENDER_DOMAINS`. Wyjście: pusty `from_email`
   (nadawca instalacji) albo druga domena w `ALLOWED_SENDER_DOMAINS` razem z SPF/DKIM/DMARC (§ 49).
2. **Odwrotny DNS i SPF/DKIM** domeny nadawcy – README § 4.2 (bez zmian).
3. **`https` w linku**: `SECURE_PROXY_SSL_HEADER` (production.py) + `X-Forwarded-Proto` z Caddy –
   każda domena z `EXTRA_DOMAINS` ma blok proxy z tym nagłówkiem (`scripts/render_caddyfile.sh`).
4. **Próba na żywo**: „Nie pamiętasz hasła?” na `https://iqo-official.org/password-reset/` i na
   `https://olimpiadakwantowa.pl/password-reset/` na skrzynkę testową – list po angielsku/polsku,
   link pod ten sam host, nadawca konkursu, worker loguje „Wysłano 1 wiadomości”.

## 10. CI: podział testów na shardy (v0.27.3)

Zadanie `pytest` w `.github/workflows/ci.yml` idzie w pięciu równoległych shardach
(`pytest-split`), a wymaganym statusem jest jeden: „pytest (wynik zbiorczy)”. Od 25.09.2026 każdy
shard biegnie dodatkowo równolegle (`-n auto`, pytest-xdist, własna baza na worker), a podział jest
na ciągłe kawałki zbioru według zmierzonych czasów (`backend/.test_durations`,
`--splitting-algorithm duration_based_chunks`). Postgres CI dostaje przed testami
`max_locks_per_transaction = 256` (jak produkcja i dev) i wyłączony `fsync`.

Od 8.10.2026 (CI-SPEED-01): migracje bazy testowej idą raz na shard, a workery dostają jej kopie
(`backend/ci_test_db.py`, `--reuse-db`); moduł testów migracji trafia w całości do jednego workera
(poprawka przekazania `loadgroup` workerom xdist w `backend/conftest.py`); każdy shard wystawia
artefakt `test-durations-<n>`, z którego `scripts/refresh_test_durations.py` odświeża plik czasów.

Uruchamianie lokalne (szybka pętla, xdist, markery), odświeżanie pliku czasów i zasady dopisywania
testów: **[`docs/TESTY.md`](TESTY.md)**.

## 11. Wydajność: WSGI, wątki, połączenia (v0.31.0)

Test obciążeniowy z 22.09.2026 zmierzył linię bazową: **~7 req/s** w nasyceniu, p95 **2,3 s**
przy 5 użytkownikach jednocześnie. Przyczyna: usługa `web` chodziła pod ASGI (gunicorn +
`UvicornWorker`), a aplikacja jest w 100% synchroniczna – Django wykonuje wtedy każdy widok
w **jednym wątku puli na proces** (`ThreadSensitiveContext`), więc `--workers 3` dawało dokładnie
trzy równoległe żądania, niezależnie od tego, ile CPU i RAM-u stało bezczynnie obok.

### 11.1. Model współbieżności

`web` (`docker-compose.yml`, `backend/Dockerfile`) chodzi teraz pod **WSGI + worker `gthread`**:

```
gunicorn config.wsgi:application --workers ${WEB_WORKERS:-4} --threads ${WEB_THREADS:-4} \
  --worker-class gthread --timeout 120 --graceful-timeout 30 \
  --max-requests 2000 --max-requests-jitter 200
```

Concurrency procesu to iloczyn `WEB_WORKERS × WEB_THREADS`, nie sama liczba workerów – przy
domyślnych 4×4 to **16** równoległych żądań na instancję `web`. `--max-requests` z rozrzutem
(`--max-requests-jitter`) restartuje worker po ok. 2000±200 żądaniach: łata powolny wyciek
pamięci w pojedynczym procesie bez wspólnego, widocznego restartu wszystkich naraz.

Reguła doboru `WEB_WORKERS`/`WEB_THREADS`: **workery** skalują z liczbą rdzeni (serwer produkcyjny
ma 6 vCPU – 4 workery zostawiają margines pozostałym usługom: `worker`, `beat`, `db`, `redis`,
`minio`, `clamav`), **wątki** skalują z udziałem czasu żądania spędzanym na I/O (baza, S3, SMTP) –
podnoszenie ich ponad ok. 8 przestaje pomagać, bo GIL i tak serializuje część pracy w Pythonie.

### 11.2. Budżet połączeń z Postgresem i pula połączeń

**Pula (od wydania po v0.35.0).** `web` bierze połączenia z puli `psycopg_pool`
(`DATABASES["default"]["OPTIONS"]["pool"]`, `backend/config/settings/base.py`, reguły doboru
w `backend/config/dbpool.py`). Pula jest **jedna na proces** gunicorna i wspólna dla jego wątków:
połączenie wraca do niej na końcu każdego żądania, proces nigdy nie otworzy więcej niż
`DB_POOL_MAX_SIZE`, a bezczynny nadmiar ponad `DB_POOL_MIN_SIZE` pula zamyka sama, stopniowo – jedno
połączenie na każde 10 minut, w których nie było potrzebne (po szczycie ruchu proces wraca z 4 do 1
w ok. pół godziny; granicę górną pula trzyma zawsze).
To jest różnica wobec `CONN_MAX_AGE`, które ogranicza liczbę połączeń tylko pośrednio (tyle, ile
żyje wątków, i pod warunkiem, że każdy posprząta) – dokładnie to założenie pękło w incydencie
z 09.09.2026 (92 bezczynne połączenia, „too many clients already”).

| Zmienna | Domyślnie | Znaczenie |
|---|---|---|
| `DB_POOL` | `1` (w procesach Celery i w obrazie bez `psycopg_pool`: `0`) | pula włączona; compose ustawia `DB_POOL=0` dla `worker` i `beat` |
| `DB_POOL_MAX_SIZE` | `WEB_THREADS` (4) | najwięcej połączeń na proces `web`; mniej niż wątków = wątki czekają |
| `DB_POOL_MIN_SIZE` | `1` | połączenia trzymane bez ruchu, na proces |
| `DB_POOL_TIMEOUT` | `10` | sekundy czekania na wolne połączenie, potem błąd 500 (licznik 5xx watchdoga) |
| `DB_CONN_MAX_AGE` | `60` | **tylko** procesy bez puli (`worker`, `beat`); przy puli ignorowane |
| `DB_APPLICATION_NAME` | per usługa w compose | `pg_stat_activity.application_name`: `olimpiada-web`, `olimpiada-worker`, `olimpiada-beat` |

**Pula i `CONN_MAX_AGE` wykluczają się**: Django przy puli wymaga `CONN_MAX_AGE=0` (inaczej
`ImproperlyConfigured` przy pierwszym zapytaniu – każda strona 500). Ustawienia robią to same:
przy `DB_POOL=1` zero jest wpisywane niezależnie od `DB_CONN_MAX_AGE`.

**Dlaczego `worker` i `beat` bez puli.** Pula ma wątki tła, a wątki nie przeżywają `fork()` –
Celery 5.6 wie o tym i w workerze `prefork` **zamyka całą pulę przed i po każdym zadaniu**
(`DjangoWorkerFixup._close_database`). Pula w workerze to więc otwarcie i zamknięcie połączeń przy
każdym zadaniu – drożej niż jedno zwykłe połączenie. `beat` jest jednym wątkiem z jednym
połączeniem, więc pula nie miałaby tam czego współdzielić. Poza `DB_POOL=0` w compose ustawienia
rozpoznają proces Celery same (`celery …` w `sys.argv`) – nowa usługa Celery bez tej zmiennej też
nie dostanie puli. Tak samo obraz **bez** pakietu `psycopg_pool` (nieprzebudowany po aktualizacji):
domyślnie chodzi wtedy bez puli, jak przed nią, zamiast dawać 500 na pierwszym zapytaniu – dlatego
po wdrożeniu sprawdź `import psycopg_pool` (niżej).

**Budżet** przy `max_connections=100` (domyślne Postgresa – `docker-compose.yml` go nie zmienia,
bo zmiana polecenia usługi `db` to restart bazy przy wdrożeniu):

| Usługa | Wzór | Połączenia (maks.) | W spoczynku |
|---|---|---|---|
| `web` | `WEB_WORKERS × DB_POOL_MAX_SIZE` = 4×4 | 16 | `WEB_WORKERS × DB_POOL_MIN_SIZE` = 4 |
| `worker` | `CELERY_CONCURRENCY` (proces główny bazy zwykle nie trzyma) | 2–3 | 0–2 |
| `beat` | proces jednowątkowy | 1 | 0–1 |
| `manage.py` (entrypoint, shell, komendy operatora) | własna pula na proces | 1–2 na proces | 0 |
| kopia zapasowa (`pg_dump`), `psql` dyżurnego | – | 1–2 | 0 |
| `superuser_reserved_connections` | ustawienie Postgresa | 3 | 3 |
| **razem** | | **ok. 25–27** | **ok. 8–10** |

Zapas do 100 jest świadomie duży: chwila nakładania się starego i nowego procesu przy rotacji
`--max-requests` albo przy wdrożeniu nie może wypchnąć aplikacji z puli. Podnosząc `WEB_WORKERS`
albo `WEB_THREADS`, licz `WEB_WORKERS × DB_POOL_MAX_SIZE`: powyżej ok. 6×8 (48) budżet zbliża się
do progu ostrzeżenia (80) i trzeba podnieść `max_connections` razem z nim.

#### Alarm zajętości połączeń

`backend/apps/core/dbconnections.py`: jedno zapytanie do `pg_stat_activity` (połączenia klientów
całego serwera, pogrupowane po `application_name` i stanie) plus `max_connections`, wynik
buforowany 30 s we wspólnym cache'u – dowolnie częste pukanie w `/healthz/` to najwyżej jedno
zapytanie na pół minuty.

| Gdzie | Co widać | Dla kogo |
|---|---|---|
| `/healthz/` | `"db_connections"`: `ok` / `warn` / `critical` / `unknown` – **kod HTTP się nie zmienia** | orkiestrator, monitor zewnętrzny |
| `/status.json` | to samo pole, przedostatni klucz (za nim `backup_offsite`, § 1.5); **nie** wpływa na `"status"` | monitor zewnętrzny (§ 3.1) |
| list watchdoga (`ALERT_EMAILS`) | liczby, progi, podział na usługi i stany | dyżurny |
| `manage.py db_connections` | to samo co list, odczyt świeży; kod wyjścia 0/1/2/3 = ok/warn/critical/brak odczytu | operator na serwerze |

Publiczne odpowiedzi niosą **wyłącznie poziom**: liczba połączeń i nazwy usług mówiłyby obcemu,
ile brakuje do położenia serwisu. Progi: `DB_CONNECTIONS_WARN_PERCENT` (80) i
`DB_CONNECTIONS_CRITICAL_PERCENT` (95), włącznie. Ostrzeżenie i stan krytyczny mają **osobne**
klucze wyciszenia (`db-connections:warn`, `db-connections:critical`), więc eskalacja z 80 % na 95 %
w ciągu godziny daje drugi list. `unknown` (odczyt się nie udał) nie jest osobnym alarmem –
niedziałającą bazę zgłasza już `service:database`.

**Jak czytać alarm i co zrobić:**

```bash
# na serwerze, w /opt/olimpiada
docker compose exec web python manage.py db_connections
```

- trzyma **`olimpiada-web`** i jest go więcej niż `WEB_WORKERS × DB_POOL_MAX_SIZE` – coś omija pulę
  albo działa drugi komplet kontenerów `web` (np. zawieszone wdrożenie): `docker compose ps`,
  potem `docker compose restart web`,
- trzyma **`olimpiada-worker`** / **`olimpiada-beat`** – `docker compose restart worker beat`,
- dużo **`idle in transaction`** – żądanie albo zadanie trzyma transakcję otwartą (błąd w kodzie):
  logi `web`/`worker` z tej samej minuty, restart zwalnia połączenia doraźnie,
- dużo **`(bez nazwy)`** – nie aplikacja: ręczne `psql`, kopia zapasowa, narzędzie spoza compose'a;
  szczegóły: `docker compose exec db psql -U "$POSTGRES_USER" -c "select pid, usename, client_addr,
  backend_start, state from pg_stat_activity where application_name = ''"`,
- budżet po prostu wyrósł (podniesione `WEB_WORKERS`/`WEB_THREADS`) – obniż je albo podnieś
  `max_connections` (restart `db`, poza godzinami oddawania prac).

**Sprawdzenie po wdrożeniu**, że pula działa (liczby dla domyślnych 4×4):

```bash
docker compose exec web python -c "import psycopg_pool"    # obraz ma psycopg[pool]
docker compose exec web python manage.py db_connections    # olimpiada-web: od 4 do 16 (+1–2 samej komendy)
curl -s https://<domena>/healthz/                          # … "db_connections": "ok"
```

### 11.3. Rollback

`WEB_WORKERS` i `WEB_THREADS` to zmienne `.env` – awaryjny powrót do mniejszej współbieżności (np.
podejrzenie, że nowa wartość przeciąża bazę albo maszynę) nie wymaga wdrożenia:

```bash
# na serwerze, w /opt/olimpiada
sed -i 's/^WEB_WORKERS=.*/WEB_WORKERS=2/; s/^WEB_THREADS=.*/WEB_THREADS=2/' .env
docker compose up -d web
```

Tak samo bez wdrożenia wyłącza się **pulę połączeń** (§ 11.2) – np. przy podejrzeniu, że to ona
zwraca błędy `PoolTimeout`/500 pod obciążeniem. `web` wraca wtedy do trwałych połączeń per wątek
(`DB_CONN_MAX_AGE`, domyślnie 60 s), czyli do stanu sprzed puli:

```bash
# na serwerze, w /opt/olimpiada
echo 'DB_POOL=0' >> .env
docker compose up -d web
```

Powrót do poprzedniej **wersji** obrazu (nie tylko konfiguracji) korzysta z tagu, który
`scripts/deploy.sh` (ostatni krok, „Porządki: stare obrazy”) świadomie zostawia obok bieżącego –
każde wdrożenie kasuje tagi `olimpiada/web` starsze niż bieżący i poprzedni, więc jeden krok wstecz
nie wymaga ponownego budowania:

```bash
# na serwerze, w /opt/olimpiada – docker images pokazuje zostawione tagi
docker compose stop web worker beat
sed -i 's/^APP_VERSION=.*/APP_VERSION=<poprzednia-wersja>/' .env
docker compose up -d web worker beat
```

Dwa kroki wcześniej (obraz już skasowany) wymaga ponownego budowania z odpowiedniego commitu –
`git checkout <tag>` na kopii repozytorium i `scripts/deploy.sh` bez `WEB_IMAGE`.
**Po przejściu na PostgreSQL 18 (§ 19.4) nie wdrażaj w ten sposób kodu sprzed v0.37.0** – jego
`docker-compose.yml` nie zna `POSTGRES_IMAGE`/`POSTGRES_VOLUME` i postawi 16 na starym `pg_data`
(stan sprzed przejścia, zapisy z 18 znikają z widoku; po sprzątnięciu `pg_data` z § 19.6 – pusta
baza). Starszą wersję aplikacji uruchamia się wtedy wyłącznie przez tag obrazu (`APP_VERSION`,
wyżej) albo `WEB_IMAGE=…` wdrażane kodem v0.37.0 lub nowszym.

## 12. Wyszukiwarka szkół: rozszerzenie `pg_trgm` (v0.31.0)

Migracja `schools.0006_pg_trgm_search_indexes` wymaga rozszerzenia PostgreSQL **`pg_trgm`**
(indeksy GIN pod `search_text`/`city_search`, klasa operatorów `gin_trgm_ops` – zastąpiły trzy
indeksy B-tree bez ani jednego skanu na produkcji, patrz `docs/CHANGELOG.md` v0.31.0). Rozszerzenie
zakłada sama migracja (`django.contrib.postgres.operations.TrigramExtension`,
`CREATE EXTENSION IF NOT EXISTS pg_trgm`) — nic nie trzeba robić ręcznie przed wdrożeniem, o ile
spełniony jest jeden warunek środowiska:

- **obraz bazy ma zawierać `pg_trgm`.** Obraz `postgres:18-alpine`, którego używa
  `docker-compose.yml` i produkcja (§ 19; wcześniej `postgres:16-alpine` – oba mają `pg_trgm` 1.6),
  zawiera go w pakiecie `contrib` domyślnie — nie trzeba doinstalowywać żadnego pakietu systemowego,
- **rola aplikacyjna nie potrzebuje uprawnień superużytkownika.** `pg_trgm` jest rozszerzeniem
  *zaufanym* (*trusted*) od PostgreSQL 13 — właściciel bazy (rola, na której działa aplikacja) może
  je założyć sam, tak jak każdą inną migrację. Gdyby instalacja kiedyś trafiła na PostgreSQL < 13
  albo na zarządzaną usługę, która nie oznacza `pg_trgm` jako zaufane, migracja przerwie się na
  `CREATE EXTENSION` z błędem uprawnień — rozwiązaniem jest jednorazowe `CREATE EXTENSION pg_trgm;`
  wykonane przez administratora bazy przed `python manage.py migrate`.

`CREATE EXTENSION IF NOT EXISTS` jest idempotentne, więc migracja jest bezpieczna do ponownego
uruchomienia (kolejne wdrożenie, przywrócenie z kopii zapasowej) i bezpieczna na bazie testowej —
`pytest-django` zakłada testową bazę tym samym mechanizmem migracji co produkcję. Czas blokady:
`CREATE INDEX` na ośmiu tysiącach wierszy `schools_school` to ułamek sekundy, więc migracja nie
wymaga osobnego okna serwisowego.

## 13. Cache całych stron publicznych (v0.31.0)

Anonimowe odsłony stron części informacyjnej (strona główna, harmonogram, warsztaty, dokumenty,
FAQ, partnerzy, kontakt, aktualności, wyniki, archiwum) i `/statystyki/` kosztowały na produkcji
250–500 ms CPU na odsłonę (profilowanie 22.09.2026) – głównie renderowanie szablonu, nie zapytania
(1–3 ms). Odpowiedź jest identyczna dla każdego anonimowego gościa tej samej witryny, więc
`apps.web.page_cache.PageCacheMiddleware` trzyma ją w Redisie (ten sam `CACHES["default"]`, co
reszta serwisu) przez `PAGE_CACHE_SECONDS` (domyślnie 120 s).

**Co jest cache'owane.** Wyłącznie allow-lista adresów (kod źródłowy w `apps/web/page_cache.py`,
stałe `ALLOWED_PATHS`/`ALLOWED_PREFIXES`), wyłącznie `GET`/`HEAD`, wyłącznie gość (niezalogowany,
bez sesji zmienionej w trakcie obsługi – przełącznik wysokiego kontrastu, i bez komunikatu
organizatora **wyświetlonego** w tym żądaniu – sprawdzenie niezależne od `session.modified`, patrz
niżej), wyłącznie odpowiedź 200 z `Content-Type: text/html` bez `Set-Cookie`, bez `Vary` i nie
większa niż 512 KiB. Parametr zapytania: tylko `?page=<liczba>`, każdy inny wyłącza cache dla tego
żądania.

**Czego cache nigdy nie obejmuje i dlaczego:** panel koordynatora, konto, API, `/cms/`, `/admin/`,
formularze rejestracji – każdy z nich renderuje coś zależnego od tożsamości albo przyjmuje POST,
a allow-lista (nie deny-lista) sprawia, że nowy adres jest bezpieczny z definicji, dopóki ktoś
świadomie nie dopisze go do listy. Nonce CSP i token CSRF (ten drugi wstrzykiwany do **każdej**
strony przez `templates/base.html`, atrybut `hx-headers`) nie są nigdy przechowywane – w cache'u
leży placeholder, a świeżą wartość dostaje każde żądanie osobno (patrz docstring modułu za pełne
uzasadnienie).

**Uwaga o komunikatach organizatora:** `request.session.modified` **nie wystarcza** jako sygnał
„komunikat został pokazany” – `MessageMiddleware` konsumuje kolejkę i zapisuje ją z powrotem do
sesji dopiero w swojej fazie odpowiedzi, a `PageCacheMiddleware` stoi niżej w łańcuchu (patrz
docstring modułu), więc widzi sesję **przed** tym zapisem. Warstwa sprawdza więc magazyn
komunikatów wprost (`request._messages.used`/`.added_new`) – ustawiany już w trakcie renderowania
szablonu (`{% if messages %}`).

**Odporność na awarię Redisa.** `CACHES["default"]["OPTIONS"]["IGNORE_EXCEPTIONS"]` każe
`django-redis` połykać błędy połączenia; sama warstwa dodatkowo opakowuje własne wywołania cache'a
(`_safe_get`/`_safe_set`/`_safe_incr`) w drugie, niezależne zabezpieczenie. Skutek: gdy Redis nie
odpowiada, strona renderuje się normalnie (BYPASS albo MISS bez zapisu) zamiast kończyć się
pięćsetką.

**Cache-Control.** Każda odpowiedź HIT i MISS z tej warstwy dostaje `Cache-Control: private,
no-store` (``setdefault`` – widok, który sam ustawił ten nagłówek, wygrywa). To jest wyłącznie
zaprzeczenie w drugą stronę: cache jest po stronie serwera, a nagłówek pilnuje, żeby żaden
pośredniczący proxy/CDN nie zbuforował po swojej stronie materializowanego nonce'u/tokenu CSRF.

**Klucz** niesie: wydanie (`APP_VERSION`, od OPS-04 – § 48), wersję globalną, wersję witryny
konkursu, identyfikator konkursu, język interfejsu, ścieżkę i `?page=`. Wydanie w kluczu sprawia, że
po wdrożeniu nikt nie dostanie HTML-a poprzedniej wersji z odnośnikami do plików statycznych, które
`collectstatic --clear` już skasował – nawet gdy krok wdrożenia `page_cache_clear` się nie powiedzie. Wersje to liczniki (`INCR`) – unieważnienie nigdy nie wylicza
istniejących wpisów, tylko podbija licznik, więc stare wpisy po prostu przestają być trafiane
i wygasają same po TTL.

**Unieważnianie jest automatyczne** przy: publikacji/wycofaniu/przeniesieniu/skasowaniu strony
Wagtaila, zapisie `cms.SiteSettings`, komunikacie organizatora (`cms.Announcement` – z konkursem:
tylko jego witryna, bez konkursu: wszystkie witryny naraz), zmianie edycji/etapu/wydarzenia
(`competitions.Edition`/`Stage`/`EditionEvent`), ogłoszeniu wyników (`results.ResultsPublication`)
i zapisie/skasowaniu plakatu do pobrania (`promo.PromoMaterial` – lista `/plakaty/` i odnośnik
w stopce, § 14), a od PERF-01 także przy wycofaniu publikacji wyników, ogłoszeniu/cofnięciu medali
(`medals.MedalScheme`) i zapisie konkursu (przełączniki). Każde unieważnienie z sygnału jest
**podwójne**: od razu i drugi raz po zatwierdzeniu transakcji – gość, który trafi między nimi,
renderuje jeszcze stare dane i bez drugiego podbicia zostawiłby je pod nowym kluczem (§ 42.5).
Ręczne wyczyszczenie (np. po imporcie z ominięciem sygnałów Django):

```bash
docker compose exec -T web python manage.py page_cache_clear
```

**Weryfikacja.** Nagłówek `X-Page-Cache: HIT|MISS|BYPASS` na każdej odpowiedzi (wyłącznie do
diagnozy – klient nic z niego nie wnioskuje). `BYPASS` na allow-liście najczęściej znaczy: gość
zalogowany, parametr zapytania spoza `?page=`, albo `PAGE_CACHE_ENABLED=False` w `.env`.

**Wyłączenie w razie incydentu** (np. redaktor zgłasza „strona nie aktualizuje się”, a sygnał
unieważnienia z jakiegoś powodu nie doszedł): `PAGE_CACHE_ENABLED=False` w `.env` i restart `web`,
albo doraźnie `PAGE_CACHE_SECONDS=0` – oba wyłączniki są od razu widoczne w `X-Page-Cache: BYPASS`.
Cache zostaje **wyłączony domyślnie** w środowisku testowym (`config/settings/test.py`), więc
budżety zapytań (`apps/tenancy/tests/test_invariants.py`) mierzą kod, nie trafienia bufora.

## 14. Plakaty do pobrania i statystyka pobrań (v0.32.0)

Ekran koordynatora `/coordinator/posters/`, strona publiczna `/plakaty/`, pobranie
`/plakaty/<id>/pobierz/` (aplikacja `apps.promo`, opis dla organizatora:
`PODRECZNIK-ORGANIZATORA.md` § 4.10). Dla operatora ważne są cztery rzeczy:

**Gdzie leżą pliki.** Plik plakatu idzie na storage `private_media` – na produkcji bucket
`submissions` pod prefiksem `problem-statements/promo/<id konkursu>/` (ten sam alias, co treści
zadań; prefiks `problem-statements` jest ustawieniem aliasu w `config/settings/production.py`).
Prywatny, bo każde pobranie ma przejść przez licznik – plik z publicznym adresem w buckecie dałoby
się pobierać z pominięciem statystyk. Miniatury leżą w `public-media` pod `promo/previews/`. Oba
buckety są już w kopii zapasowej (§ 1) – nie trzeba nic dopisywać.

**Pobranie idzie przez aplikację** (`FileResponse`, załącznik), jak dokumenty Wagtaila i treść
zadań. Plik do 50 MB zajmuje na czas wysyłki jeden wątek `gthread` (§ 11). Przy dzisiejszym ruchu
(kilkadziesiąt pobrań dziennie) to pomijalne; gdyby plakat zaczął być pobierany setkami na
godzinę, pierwszą dźwignią jest mniejszy plik (PDF do druku rzadko potrzebuje więcej niż 10 MB),
a nie konfiguracja serwera. Jeden adres IP może pobrać najwyżej 30 plików na minutę (scope
`poster_download` w `REST_FRAMEWORK["DEFAULT_THROTTLE_RATES"]`, licznik `apps.web.throttle`,
odpowiedź 429 z `Retry-After`); cała pracownia za jednym NAT-em mieści się w tym z zapasem.

**Pseudonim adresu IP i jego retencja.** Zdarzenie pobrania (`promo.PromoDownload`) niesie
`ip_hash` = HMAC-SHA256 adresu klienta z kluczem wyprowadzonym z `DJANGO_SECRET_KEY` (kontekst
`promo-ip-hash`). Adresu IP ani nagłówka przeglądarki w bazie nie ma. Adres bierze
`apps.core.models.client_ip` – `X-Real-IP` wyłącznie od `TRUSTED_PROXY_IPS`, jak w audycie.
Zadanie beat `promo-clear-expired-ip-hashes` (raz na dobę, `apps.promo.tasks.clear_expired_ip_hashes`)
zeruje skrót w zdarzeniach starszych niż 12 miesięcy; zdarzenia zostają. Ręcznie:

```bash
docker compose exec -T web python manage.py shell -c "from apps.promo.tasks import clear_expired_ip_hashes; print(clear_expired_ip_hashes())"
```

**Zmiana `DJANGO_SECRET_KEY`** zmienia klucz skrótu: pobrania sprzed i po zmianie z tego samego
adresu liczą się jako dwa unikalne adresy (tak samo, jak ta zmiana unieważnia sekrety 2FA, § 5).
Statystyka pobrań łącznie nie zmienia się.

**Odnośnik w stopce** czyta „czy konkurs ma opublikowany plakat” z Redisa (klucz
`promo:available:<id konkursu>`, TTL godzina, unieważniany i od razu przeliczany przy każdym zapisie
plakatu). Po imporcie z ominięciem sygnałów wystarczy `page_cache_clear` i odczekanie TTL albo
restart Redisa.

## 15. Zaświadczenia o statusie ucznia (v0.34.0)

Aplikacja `apps.student_status`, opis dla organizatora: `PODRECZNIK-ORGANIZATORA.md` § 10a. Funkcja
stoi za przełącznikiem konkursu **`student_status_certificate`** (domyślnie wyłączonym) — wdrożenie
wersji niczego nie zmienia, dopóki operator go nie zapali.

**Włączenie dla konkursu** (tu: Olimpiada Kwantowa, `slug=kwantowa`) — w `/admin/ → Konkursy →
<konkurs> → przełączniki` dopisać `"student_status_certificate": true` do JSON-a albo z powłoki:

```bash
docker compose exec -T web python manage.py shell -c "from apps.tenancy.models import Competition; c = Competition.objects.get(slug='kwantowa'); c.feature_flags = {**(c.feature_flags or {}), 'student_status_certificate': True}; c.save(update_fields=['feature_flags']); print(c.has_feature('student_status_certificate'))"
```

Wyłączenie — ta sama linijka z `False`. Wyłączenie **nie kasuje** wgranych skanów (zostają w storage
do retencji edycji albo usunięcia konta), tylko zamyka wszystkie adresy. Po zapaleniu: konto uczestnika
→ pulpit ma kafel „Zaświadczenie o statusie ucznia”, `/me/status-ucznia/wzor.pdf` pobiera PDF; konto
koordynatora → menu *Uczestnicy i konta* ma pozycję „Status ucznia”; `/coordinator/processing-register/`
ma wiersz „Weryfikacja statusu ucznia”.

**Migracje:** `student_status.0001_initial` (nowa pusta tabela) i `tenancy.0009_document_kind_student_status`
(wyłącznie lista wyboru rodzaju dokumentu, bez zmiany kolumny). Obie są addytywne — wycofanie wersji
nie wymaga cofania migracji.

**Gdzie leżą pliki.** Storage rozwiązań (`SUBMISSION_STORAGE_BACKEND`, produkcyjnie bucket `submissions`
na koncie `app-private`) pod prefiksem `student-status/<id konkursu>/<id edycji>/<kod uczestnika>/<uuid>/<sha256>.<ext>`.
Nazwa pliku od uczestnika nie jest zapisywana nigdzie. Bucket jest już w kopii zapasowej (§ 1).
Skany **są kasowane** przez aplikację (`DeleteObject`): po zastąpieniu nowszą wersją, po wykryciu wirusa,
przy anonimizacji/usunięciu konta i przez zadanie retencji — polityka `deploy/minio/policy-submissions.json`
ma to uprawnienie od początku, nic nie trzeba zmieniać.

**Skan antywirusowy** idzie tą samą kolejką `scan` i tym samym clamd, co rozwiązania
(`apps.student_status.tasks.scan_certificate_file`, ponowienia przy niedostępnym ClamAV jak w § o
rozwiązaniach). Plik czeka na skan w stanie „trwa skan antywirusowy” — koordynator nie może go
obejrzeć ani zaakceptować przed czystym wynikiem. Limit pliku 10 MB (poniżej `StreamMaxLength`).

**Retencja.** Zadanie beat `student-status-purge-expired-scans` (raz na dobę,
`apps.student_status.tasks.purge_expired_scans`) usuwa pliki edycji, którym upłynął okres retencji
(ten sam termin, co anonimizacja kont, § 9.1 podręcznika organizatora). Ręcznie:

```bash
docker compose exec -T web python manage.py shell -c "from apps.student_status.services import purge_expired_scans; print(purge_expired_scans())"
```

**Harmonogram beat** jest w bazie (`django_celery_beat`, `DatabaseScheduler`) — wpis z
`CELERY_BEAT_SCHEDULE` trafia tam przy starcie `beat`; po wdrożeniu sprawdź w `/admin/ → Periodic tasks`,
że `student-status-purge-expired-scans` istnieje i jest włączony.

## 16. Materiały z warsztatów (flaga `workshop_materials`)

Ekran koordynatora `/coordinator/workshops/materials/`, strona dla zalogowanych
`/warsztaty/materialy/` (aplikacja `apps.workshop_materials`, opis dla organizatora:
`PODRECZNIK-ORGANIZATORA.md` § 4.11). Flaga jest domyślnie **wyłączona**; zapalenie w `/admin/`
(§ 6.4) po krokach niżej.

### 16.1. Droga pliku – bez gunicorna, bez transkodowania

Film (do 4 GB) **nie przechodzi przez aplikację**. Przeglądarka koordynatora wysyła go częściami
po **16 MB** prosto do MinIO (`PUT` na adresy podpisane przez serwer, wgrywanie wieloczęściowe S3),
przez Caddy na `S3_PUBLIC_ADDRESS` (u nas `olimpiadakwantowa.pl:9000`). Serwer tylko zakłada
wgrywanie, podpisuje części (po 20 na żądanie, ważne godzinę) i w kroku „zakończ” pyta MinIO
o listę części (`ListParts`), składa plik, sprawdza rozmiar (`HeadObject`) i pierwsze 4 KB
(sygnatura MP4/WebM). Worker gunicorna jest zajęty milisekundy, nie minuty; pamięć `web` nie rośnie.
**Serwer niczego nie transkoduje** (6 vCPU z dużym *steal*, § 11) – widz dostaje plik tak, jak go
wgrano, a przewijanie działa żądaniami `Range` bezpośrednio do MinIO (odpowiedź 206).

Pliki (PDF, prezentacje, do 100 MB) idą tą samą drogą, a po złożeniu – przez ClamAV (zadanie
`apps.workshop_materials.tasks.scan_material`, kolejka `scan`). Filmy przez ClamAV **nie** idą:
`StreamMaxLength` clamd to 100 MB, a skan gigabajtów to kilkanaście minut rdzenia; bramką filmu jest
sygnatura kontenera, a adres dla widza wymusza `Content-Type: video/*` (uzasadnienie:
`apps/workshop_materials/tasks.py`).

Obiekty leżą w bucketcie **`submissions`** pod prefiksem **`workshop-materials/<id konkursu>/`**
(losowe nazwy, bez nazwy pliku od przesyłającego), dostęp wyłącznie przez podpis konta `S3_PRIVATE_*`.
Oglądanie: adres podpisany na **2 h** (film, osadzony w `<video>`) albo **5 min** (plik, przekierowanie).

### 16.2. Przed zapaleniem flagi (jednorazowo)

1. **Polityka MinIO.** Konto `app-private` potrzebuje trzech nowych uprawnień: `s3:AbortMultipartUpload`,
   `s3:ListMultipartUploadParts` (na obiektach) i `s3:ListBucketMultipartUploads` (na buckecie) –
   dopisane w `deploy/minio/policy-submissions.json`. `minio-init` nadpisuje politykę przy każdym
   przebiegu, więc po wdrożeniu wystarczy:

   ```bash
   # na serwerze, w /opt/olimpiada
   docker compose run --rm minio-init        # „Created policy `submissions-rw` successfully.”
   ```

   Bez tego wgrywanie kończy się błędem „Magazyn plików nie odpowiada” na kroku „zakończ”.

2. **Miejsce na dysku.** Nagranie godzinnych zajęć z platformy wideo to zwykle 0,5–1 GB (720p) albo
   1–2 GB (1080p); cykl 16 warsztatów to **10–30 GB** w wolumenie `minio_data`, plus chwilowo drugie
   tyle na części w trakcie wgrywania. Sprawdź `df -h /var/lib/docker` przed zapaleniem flagi i dopisz
   ten wolumen do obserwacji (watchdog alarmuje o wolnym miejscu – § 3.2). Limit pojedynczego filmu:
   `WORKSHOP_VIDEO_MAX_MB` w `.env` (domyślnie 4096), pliku: `WORKSHOP_FILE_MAX_MB` (domyślnie 100,
   i tak przycinane do limitu ClamAV).

3. **Kopia zapasowa.** `scripts/backup.sh` **pomija** prefiks `workshop-materials/`
   (`mc mirror --exclude "workshop-materials/*"`). Kopia nocna jest pełna (lustro → tar → gpg, 7 dni
   lokalnie, 30 dni poza serwerem), więc 20 GB filmów znaczyłoby ~60 GB chwilowo na dysku co noc
   i ~600 GB u dostawcy kopii. Po odtworzeniu z kopii wiersze materiałów zostają, a pliku nie ma –
   odtwarzacz pokaże błąd; koordynator usuwa materiał i wgrywa oryginał ponownie. Jednorazowa kopia
   materiałów, jeśli organizator jej chce:

   ```bash
   docker run --rm --network olimpiada_internal -v /opt/olimpiada-backups/materialy:/backup \
     -e MC_HOST_src="http://$MINIO_ROOT_USER:$MINIO_ROOT_PASSWORD@minio:9000" \
     --user 0:0 --entrypoint mc \
     bitnamilegacy/minio-client:2025.4.16@sha256:8a86e441decf053093c5977d49290298295f850c7843652f93e970ab15871dd1 \
     mirror --overwrite src/submissions/workshop-materials /backup
   ```

### 16.3. Caddy, CSP, CORS

- **Caddy** (`deploy/Caddyfile`, blok `{$S3_PUBLIC_ADDRESS}`): `request_body max_size {$MAX_UPLOAD_MB}MB`
  dotyczy **jednej części** (16 MB), nie całego filmu – `MAX_UPLOAD_MB` musi zostać **> 16** (domyślnie
  25). Bez zmian w konfiguracji. Bez `encode` w tym bloku (kompresja psułaby odpowiedzi 206) i bez
  `log` – podpisane adresy nie lądują w logu dostępu. Od v0.38.3 blok odmawia (404) API MinIO spod
  `/minio/*` i dokłada `nosniff`, HSTS oraz CSP `sandbox` (§ 24.5) – ścieżek bucketów, `Range`,
  CORS ani `ETag` to nie dotyka (`scripts/tests/s3_proxy_test.sh`), a CSP odpowiedzi nie dotyczy
  `PUT` części ani `<video>` (CSP działa na dokument budowany z odpowiedzi, nie na `fetch`).
- **CSP** (`apps/web/middleware.py`): `connect-src` (PUT części) i `media-src` (`<video>`) zawierają
  origin `S3_PUBLIC_ENDPOINT_URL` od dawna (ta sama reguła co pdf.js przy rozwiązaniach) – bez zmian.
  Sprawdzenie na produkcji: w nagłówku `Content-Security-Policy` strony
  `/warsztaty/materialy/<id>/` musi stać `https://olimpiadakwantowa.pl:9000` w `media-src`.
- **CORS**: przeglądarka wysyła `PUT` z `https://olimpiadakwantowa.pl` na `…:9000` (inny origin).
  MinIO domyślnie odpowiada na preflight `OPTIONS` dla każdego originu (`MINIO_API_CORS_ALLOW_ORIGIN`
  domyślnie `*`); nagłówka `ETag` z odpowiedzi skrypt **nie** potrzebuje (serwer bierze ETagi
  z `ListParts`), więc nie trzeba ustawiać `Expose-Headers`. Jeżeli kiedyś zawęzicie CORS MinIO,
  dopiszcie origin serwisu.

### 16.4. Sprzątanie i porzucone wgrywania

- Zadanie beat **`workshop-materials-cleanup`** (co godzinę, `apps.workshop_materials.tasks.cleanup`)
  kasuje materiały w stanie „wgrywanie” starsze niż **24 h**: porzuca wgrywanie w MinIO (części
  znikają od razu), kasuje obiekt i wiersz. To samo zadanie kasuje pseudonimy widzów starsze niż
  12 miesięcy (rejestr czynności 1.7, wiersz warunkowy „Statystyka wyświetleń materiałów z warsztatów”).
- Niezależnie od tego **MinIO sam** usuwa niezłożone części po dobie (`api stale_uploads_expiry`,
  domyślnie 24 h) – porzucone wgrywanie bez wiersza w bazie (np. awaria między założeniem wgrywania
  a zapisem wiersza) też nie zostaje na zawsze.
- Usunięcie materiału w panelu kasuje obiekt od razu. Obiekt, którego nie udało się skasować, zostaje
  w logu `web` (`Nie udało się skasować obiektu workshop-materials/…`) – do ręcznego `mc rm`.
- Plik, który utknął w „sprawdzaniu antywirusowym” (ClamAV leżał dłużej niż ponowienia zadania),
  koordynator odblokowuje przyciskiem „Sprawdź ponownie”; ręcznie:

  ```bash
  docker compose exec -T web python manage.py shell -c "from apps.workshop_materials.tasks import scan_material; scan_material.delay(<id>)"
  ```

### 16.5. Czego ta funkcja nie chroni

Podpisany adres filmu jest ważny 2 h dla **każdego**, kto go ma – zalogowany widz może go wyciągnąć
z narzędzi przeglądarki i przekazać dalej (działa do wygaśnięcia) albo nagrać ekran.
`controlsList="nodownload"` zdejmuje tylko przycisk w odtwarzaczu. To jest ochrona przed stałym
linkiem krążącym w sieci, nie DRM – organizator wie o tym z podręcznika (§ 4.11).

## 17. Ocena AI (`apps.ai_grading`, prośba organizatora z 24.09.2026)

Sugestia punktów dla komitetu liczona przez model językowy jednego z czterech dostawców: Anthropic
(Claude), OpenAI (GPT), Google (Gemini) albo Meta (Meta Model API, modele Muse Spark). Opis funkcji
dla organizatora: `PODRECZNIK-ORGANIZATORA.md` § 4.12; tutaj to, co dotyczy serwera.

### 17.1. Przełącznik i warunek jego zapalenia

Flaga konkursu **`ai_grading`**, domyślnie wyłączona (§ 6.4). **Nie zapalaj jej przed potwierdzeniem
przez organizatora warunków prawnych** z § 4.12 podręcznika organizatora (polityka prywatności,
regulamin, podstawa prawna). Po zapaleniu koordynator widzi w menu „Ocenianie → Ocena AI”. Od wersji
z dostawcami flaga **nie** wystarcza do wysyłania prac uczestników: każdy dostawca potrzebuje jeszcze
**klucza API** i **potwierdzenia umowy powierzenia** (koordynator w panelu; komenda z § 17.6 tylko
wyjątkowo). Bez nich dostawca może ocenić co najwyżej **pracę testową** koordynatora (§ 17.7).

```json
{"ai_grading": true}
```

### 17.2. Zależności

Zależności Pythona (oficjalne SDK dostawców, w zwykłych `dependencies` `pyproject.toml`):

| Pakiet | Dostawca | Uwagi |
|---|---|---|
| `anthropic>=1.8,<2` | Anthropic | ciągnie `httpx2`, `httpcore2`, `pydantic`, `jiter`, `anyio`, `truststore`, `docstring-parser` |
| `openai>=3.19,<4` | OpenAI **i Meta** | Meta Model API jest zgodne z SDK OpenAI (adres `https://api.meta.ai/v1`); linia 3.x używa `httpx2` jak `anthropic` |
| `google-genai>=2.25,<3` | Google | ciągnie `httpx`, `google-auth`, `requests`, `websockets`, `tenacity` |

Pakietu `llama-api-client` **nie** dokładamy: rozmawia z Llama API, które Meta wyłączyła 6.07.2026.

Obraz produkcyjny instaluje wszystko przy zwykłym budowaniu (`uv pip install -r pyproject.toml`).
Import każdego SDK jest leniwy – wewnątrz `apps.ai_grading.providers.<dostawca>` – więc konkurs bez
oceny AI bibliotek w ogóle nie ładuje, a **brak pakietu wyłącza jednego dostawcę** (panel pokazuje
„niedostępny – brak pakietu …”, zlecenie kończy się `AI_PROVIDER_UNAVAILABLE`), a nie serwis.

Na stacji deweloperskiej za firmowym proxy TLS `pip`/`docker compose build web` potrafi nie pobrać
pakietów. Testy z prawdziwymi klasami SDK uruchamia się wtedy z pakietami zainstalowanymi obok,
w katalogu roboczym, i dołączonymi na **koniec** `sys.path` (plik `.pth`, żeby nie przesłonić wersji
z obrazu):

```bash
uv pip install --system-certs --target sdk --python-platform x86_64-manylinux_2_28 --python-version 3.14 \
  "anthropic>=1.8,<2" "openai>=3.19,<4" "google-genai>=2.25,<3"
docker run --rm --user root -v "$PWD/backend:/app" -v "$PWD/sdk:/sdk:ro" -w /app --network olimpiadaclade_internal \
  -e DATABASE_URL=postgres://…@db:5432/olimpiada_ai --entrypoint "" olimpiada/web:dev \
  sh -c 'echo /sdk > /opt/venv/lib/python3.14/site-packages/zz_sdk.pth; pytest -q apps/ai_grading'
```

Bez pakietów testy wymagające SDK same się pomijają (`importorskip`); reszta testów oceny AI z SDK nie
korzysta (model jest podmieniony na poziomie dyspozytora `services.call_model`).

### 17.3. Klucze API

Klucze wpisuje **koordynator** w panelu, osobno dla każdego dostawcy – nie ma ich w `.env` ani w
żadnym ustawieniu instalacji. Leżą w `ai_grading_aiprovideraccount.api_key_encrypted` (wiersz na
konkurs i dostawcę) jako token Fernet z kluczem wyprowadzonym z `DJANGO_SECRET_KEY` (etykieta
`ai-grading-api-key`, ten sam zabieg co przy 2FA, § 5.5). Migracja `ai_grading.0002_providers`
przeniosła tam klucz Anthropic z v0.34.0 bez odszyfrowywania. Konsekwencje:

- **rotacja `DJANGO_SECRET_KEY` unieważnia zapisane klucze** – panel pokaże „wpisz klucz ponownie”,
  a zlecone oceny skończą się błędem `key_unreadable` (bez wywołania API),
- klucz **nie** jedzie przez Redisa: zadanie Celery dostaje wyłącznie identyfikator oceny i czyta
  klucz z bazy samo,
- klucz nie trafia do logów ani do audytu (wpis `ai_grading.key_set` ma tylko
  `{"replaced": …, "provider": …}`); komunikaty błędów są **nasze** – treść wyjątku SDK (która bywa
  cytatem odpowiedzi HTTP) nie trafia ani do bazy, ani do logu, loguje się kod, klasa wyjątku
  i identyfikator żądania. Klucz Google idzie nagłówkiem `x-goog-api-key`, nie w adresie.
  **Nie** ustawiaj na produkcji trybów diagnostycznych SDK (`ANTHROPIC_LOG=debug`,
  `OPENAI_LOG=debug`) ani poziomu `DEBUG` dla loggerów `httpx`/`httpx2` – logują szczegóły żądań.

### 17.4. Celery: kolejka z ogranicznikiem

Jedna ocena = jedno zadanie `apps.ai_grading.tasks.run_ai_assessment` na kolejce `default`. Zlecenie
**nie** wrzuca wszystkich zadań naraz: oceny czekają w bazie jako `PENDING`, a do Celery trafia ich
tyle, ile mieści `AI_GRADING_MAX_CONCURRENCY` (domyślnie **1** w całej instalacji). Koniec każdej
oceny wypuszcza następną. Powód: worker ma dwa miejsca (`CELERY_CONCURRENCY=2`), wywołanie modelu
trwa minuty, a drugie miejsce musi zostać dla skanu antywirusowego i poczty.

| Ustawienie (`.env`) | Domyślnie | Znaczenie |
|---|---|---|
| `AI_GRADING_MAX_CONCURRENCY` | 1 | ile ocen liczy się naraz; podnosić **razem** z `CELERY_CONCURRENCY`, nigdy do jego wartości |
| `AI_GRADING_STALE_MINUTES` | 30 | po ilu minutach ocena „w locie” jest uznana za zgubioną (> twardy limit zadania 16 min) |
| `AI_GRADING_REQUEST_TIMEOUT` | 600 | limit czasu jednego żądania HTTP do API (s) |
| `AI_GRADING_SDK_MAX_RETRIES` | 2 | ponowienia wewnątrz SDK (429, 5xx, sieć) w obrębie jednego wywołania |
| `AI_GRADING_MAX_TOKENS` | 32000 | górna granica odpowiedzi – bezpiecznik kosztu jednej oceny |
| `AI_GRADING_MAX_BATCH` | 500 | najwięcej prac w jednym zleceniu |

Ponowienia są niezależne od dostawcy: każdy dostawca tłumaczy wyjątki swojego SDK na jeden z rodzajów
(`apps.ai_grading.providers.base.FailureKind`): **auth**, **rate_limit**, **transient**, **permanent**,
**refusal**, **too_large**. Ponawiane są wyłącznie `rate_limit` (429) i `transient` (5xx, sieć, czas)
– do 4 razy z wykładniczym opóźnieniem (60 s, 120 s, … maks. 15 min; `retry-after` z odpowiedzi ma
pierwszeństwo, przycięte do 15 min). 429 oznaczający **wyczerpane środki** u dostawcy
(`insufficient_quota` i pokrewne u OpenAI, 402 u Google i Mety) nie jest ponawiany. Odpowiedź, którą
API **oddało** (także odmowa, blokada filtra bezpieczeństwa i ucięcie na limicie), nie jest ponawiana
automatycznie – jest policzona i kończy się błędem z komunikatem dla koordynatora. Zadanie ma twardy
limit 16 minut (`soft_time_limit` 15 min).

Siatka asekuracyjna: zadanie beat **`ai-grading-pump`** (co 5 min, `pump_ai_assessments`) zamienia
oceny `RUNNING` starsze niż `AI_GRADING_STALE_MINUTES` w błąd „przerwana” (a nie w ponowienie –
wywołanie mogło zostać policzone po stronie dostawcy, zanim worker padł) i wypuszcza oceny,
których zadanie zniknęło z brokera. `DatabaseScheduler` dopisze wpis sam przy starcie beatu.

Podgląd kolejki:

```bash
docker compose exec -T web python manage.py shell -c "from apps.ai_grading.models import AiAssessment as A; from django.db.models import Count; print(list(A.objects.values('provider', 'status').annotate(n=Count('id'))))"
```

Awaryjne zatrzymanie wszystkiego bez wdrożenia: zdjąć flagę `ai_grading` (oceny czekające w kolejce
skończą się błędem `disabled` bez wywołania API) albo ustawić koordynatorowi limit wydatków 0. Jednego
dostawcy – koordynator usuwa jego klucz albo wycofuje potwierdzenie umowy (prace czekające w kolejce
kończą się błędem `no_key` / `dpa` przed wysyłką).

### 17.5. Logi i koszt

Każde wywołanie loguje dostawcę, model, `stop_reason` i identyfikator żądania (Anthropic
`request-id`, OpenAI i Meta `x-request-id`, Google `response_id`) – po nim wsparcie dostawcy znajduje
żądanie. Treści pracy ani odpowiedzi w logach nie ma. Zużycie tokenów i szacowany koszt liczy
aplikacja: stawki domyślne w `apps.ai_grading.catalog.DEFAULT_PRICES` (stan z 24.09.2026, źródła
w docstringu modułu), nadpisywane przez koordynatora w tabeli cen (`AiGradingSettings.price_overrides`);
mnożniki cache są własnością dostawcy (`providers.<dostawca>.cache_*_multiplier`). Model bez ceny ma
koszt „nieznany”: tokeny się liczą, kwota nie, a licznik `total_unpriced_calls` rośnie – przy
ustawionym limicie wydatków taki model jest odrzucany przed wysyłką (`AI_PRICE_UNKNOWN`). Przy zmianie
cennika dostawcy poprawić `DEFAULT_PRICES` (wydanie) albo tabelę w panelu (od razu). Fakturę wystawia
dostawca organizatorowi, na którego jest klucz.

### 17.6. Potwierdzenie umowy powierzenia komendą (`confirm_ai_provider_dpa`)

Potwierdzenie umowy powierzenia (DPA) z dostawcą jest **oświadczeniem organizatora**, więc żadna
migracja go nie wpisuje – także dla Anthropic z v0.34.0. Po wdrożeniu wersji z dostawcami **żaden
dostawca nie dostaje prac uczestników**, dopóki go nie potwierdzi **koordynator osobiście w panelu**
(`/coordinator/ai-grading/` → „Potwierdź umowę powierzenia” → strona z informacją o dostawcy →
oświadczenie → „Potwierdzam”; zapis niesie wersję pokazanej informacji). **To jest zwykła droga –
decyzja organizatora z 24.09.2026: operator nie wpisuje potwierdzeń za koordynatora.** Komenda niżej
zostaje wyłącznie na sytuacje wyjątkowe (np. panel niedostępny, a organizator potwierdził umowę
na piśmie) i zapisuje potwierdzenie **bez** wersji informacji – karta dostawcy pokazuje wtedy
„wpisane komendą operatora”:

```bash
docker compose exec -T web python manage.py confirm_ai_provider_dpa \
  --competition kwantowa --provider all \
  --confirmed-by <e-mail konta organizatora> \
  --note "potwierdzone przez organizatora w rozmowie 24.09.2026"
```

- `--provider` – `anthropic`, `openai`, `google`, `meta` albo `all`,
- `--confirmed-by` – adres **istniejącego, aktywnego** konta; to ono figuruje jako potwierdzający
  (konto bez roli koordynatora w tym konkursie dostaje ostrzeżenie, ale zapis przechodzi),
- zapis jest dokładnie taki jak z panelu: data, konto i wpis `ai_grading.dpa_confirmed` w dzienniku
  zdarzeń konkursu z uwagą i `"via": "command"`,
- komenda jest **idempotentna**: umowa już potwierdzona zostaje z pierwotną datą i osobą, bez nowego
  wpisu; nieznany konkurs albo adres kończy się błędem bez żadnego zapisu,
- dostawca bez klucza API zostaje potwierdzony, ale działa dopiero po dodaniu klucza (komenda to
  wypisuje).

Wycofanie potwierdzenia – wyłącznie w panelu (świadoma decyzja koordynatora, też w dzienniku).

### 17.7. Tryb testowy (praca testowa koordynatora)

Koordynator może wgrać na karcie zadania **pracę testową** (własny przykład: PDF, JPG, PNG, `.py`,
`.ipynb`) i ocenić ją **każdym dostawcą z kluczem – bez potwierdzonej umowy powierzenia**. Po stronie
serwera:

- plik przechodzi walidację treści prac uczestników (`apps.submissions.validators`; PNG – sygnatura)
  i skan antywirusowy zadaniem `apps.ai_grading.tasks.scan_ai_test_work` na kolejce **`scan`**
  (plik zainfekowany jest od razu usuwany ze storage'u),
- leży w buckecie prac (`S3_SUBMISSIONS_BUCKET`) pod prefiksem **`ai-test/<konkurs>/<zadanie>/`** –
  żaden mechanizm prac uczestników (paczki ZIP, przekazywanie, retencja) go nie czyta; usunięcie
  pracy testowej w panelu kasuje obiekt po zatwierdzeniu transakcji,
- plik o tym samym SHA-256 co plik pracy uczestnika konkursu jest odrzucany (`AI_TEST_IS_SUBMISSION`),
- oceny testowe idą tą samą kolejką (ten sam ogranicznik) i liczą się do zużycia i limitu wydatków;
  w bazie to wiersze `AiAssessment` z `test_work` zamiast `submission`, więc nie ma ich w panelu
  recenzenta, uczestnika, eksporcie danych ani statystykach.

## 18. Dowolne wartości ocen: migracja kolumn punktów (v0.35.0)

Wydanie zmienia typ kolumn punktów z liczb całkowitych na `numeric(p, 2)` (oceny 4,25) i dokłada
przełącznik etapu `ScoringScale.free_values`. Migracje: `competitions.0032_free_scores`,
`grading.0011_decimal_scores`, `appeals.0003_decimal_new_score`. Żadnej flagi, żadnej zmiany `.env`,
żadnego nowego zadania beat. Każdy istniejący etap zostaje w trybie „tylko wartości ze skali” –
przełącza go dopiero organizator na ekranie skali.

### 18.1. Co robi migracja z danymi i ile trwa

`ALTER TABLE … ALTER COLUMN … TYPE numeric(7|10, 2)` jest **rzutowaniem bezstratnym** (5 → 5.00),
ale PostgreSQL **przepisuje przy nim całą tabelę** pod blokadą `ACCESS EXCLUSIVE` – na czas
przepisania ani odczyt, ani zapis tej tabeli nie przejdzie. Dotknięte tabele:

| Tabela | Kolumny | Rząd wielkości (produkcja) | Szacowany czas |
|---|---|---|---|
| `grading_review` | `score` | ~2 recenzje × prace edycji: dziesiątki tysięcy | < 1–3 s |
| `grading_finalgrade` | `score` | liczba prac: tysiące – dziesiątki tysięcy | < 1 s |
| `competitions_stageentry` | `total_points` | wpisy do etapów: tysiące – dziesiątki tysięcy | < 1 s |
| `competitions_problem`, `…_qualificationrule`, `…_transitionrule`, `…_interviewscore`, `appeals_appealdecision` | maksima, progi, punkty | dziesiątki – setki | pomijalny |

Szacunek przy przepustowości przepisania rzędu 50–100 tys. wierszy/s na tym VPS-ie (z zapasem na
kradzież CPU hosta, patrz § 11); dokłada się do tego walidacja nowych więzów `CHECK (… >= 0)` – jedno
przejście po tabeli, bez blokady dłuższej niż samo przepisanie. Wdrożenie mimo to **poza godzinami
oceniania** (recenzent zapisujący ocenę w trakcie przepisania `grading_review` dostanie czekanie
zakończone zapisem albo – po `statement_timeout` – błąd z prośbą o ponowienie).

Przed wdrożeniem, na produkcji, sprawdź liczność tabel (odczyt, bez blokad):

```bash
docker compose exec -T db psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "SELECT relname, n_live_tup FROM pg_stat_user_tables WHERE relname IN ('grading_review','grading_finalgrade','competitions_stageentry') ORDER BY 1;"
```

Powyżej ~1 mln wierszy w którejś z nich zaplanuj okno serwisowe.

### 18.2. Po wdrożeniu

```bash
docker compose exec -T web python manage.py showmigrations competitions grading appeals | tail -n 5
docker compose exec -T db psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "SELECT data_type, numeric_precision, numeric_scale FROM information_schema.columns WHERE table_name='grading_review' AND column_name='score';"
```

Oczekiwane: `numeric`, `7`, `2`. Ogłoszone tabele wyników (snapshoty JSON) **nie są** przepisywane –
liczby całkowite zostają w nich liczbami całkowitymi i renderują się jak dotąd.

### 18.3. Rollback

Cofnięcie migracji (`migrate grading 0010`, `migrate appeals 0002`, `migrate competitions 0031`)
zamienia kolumny z powrotem na całkowite; **ocena ułamkowa wystawiona po wdrożeniu zostałaby wtedy
zaokrąglona przez bazę**, a zadanie z samym maksimum 12,5 – ucięte. Cofać wolno wyłącznie, dopóki
żaden etap nie został przełączony na dowolne wartości:

```bash
docker compose exec -T db psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "SELECT count(*) FROM competitions_scoringscale WHERE free_values;"
```

musi dać `0`. Jeśli nie daje – nie cofaj, napraw w przód: kod v0.34.0 na kolumnach dziesiętnych
co prawda wystartuje, ale oceny ułamkowej nie przyjmie ani poprawnie nie pokaże („5,00”).

### 18.4. Uzupełnienie: ułamki w rubrykach i teście (po v0.35.0)

Dwie migracje, obie **bezstratne** i na małych tabelach – bez okna serwisowego:

| Migracja | Tabela, kolumny | Zmiana | Rząd wielkości | Czas |
|---|---|---|---|---|
| `grading.0012_rubric_decimal_points` | `grading_rubriccriterion.max_points` | `smallint` → `numeric(7,2)`; więz `…_max_points_positive` z `>= 1` na `> 0` (ta sama nazwa) | dziesiątki – setki wierszy | pomijalny |
| `ai_grading.0003_points_precision` | `ai_grading_aiassessment.proposed_points`, `max_points` | `numeric(6,2)` → `numeric(7,2)` (jak maksimum zadania) | setki – tysiące | < 1 s |

Każda istniejąca wartość zostaje tą samą liczbą (4 → 4.00, 4.50 → 4.50). Punkty za kryteria
zapisanych recenzji (`grading_review.rubric`, JSON) **nie są** przepisywane – liczby całkowite zostają
w nich liczbami całkowitymi. Żadnej flagi, zmiany `.env`, zadania beat ani nowej zależności.

**Zmiany zachowania, które warto zapowiedzieć organizatorowi**:

- w etapie z **dowolnymi wartościami** wynik **testu online** wchodzi do tabeli wyników co do 0,01
  (dotąd zawsze do pełnych punktów). Etapy „tylko ze skali” – bez zmian. Tabele **już ogłoszone**
  (snapshoty) się nie zmieniają; zmienia się dopiero kolejne przeliczenie etapu testowego w trybie
  dowolnym – sprawdź przed wdrożeniem, czy taki etap jest w toku:

  ```bash
  docker compose exec -T db psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "SELECT s.id FROM competitions_stage s JOIN competitions_scoringscale sc ON sc.stage_id = s.id WHERE s.format = 'QUIZ' AND sc.free_values;"
  ```

- kwota za pytanie testu z oceną częściową jest zaokrąglana **połówka w górę** (0,125 → 0,13; dotąd
  bankierskie 0,12). Zapisane wyniki podejść się nie zmieniają; „Przelicz punkty” po wdrożeniu może
  przesunąć wynik podejścia o 0,01 – wpis audytu `quiz.regraded` poda liczbę zmienionych podejść,
- eksport CSV wyników testu pisze punkty bez zbędnych zer (`7.5`, `3`), a eksport danych uczestnika
  – punkty sugestii AI jako liczby JSON (`6`, `4.5`) zamiast tekstu („6.00”).

Po wdrożeniu:

```bash
docker compose exec -T web python manage.py showmigrations grading ai_grading | tail -n 3
docker compose exec -T db psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "SELECT table_name, column_name, numeric_precision, numeric_scale FROM information_schema.columns WHERE (table_name, column_name) IN (('grading_rubriccriterion','max_points'),('ai_grading_aiassessment','proposed_points'),('ai_grading_aiassessment','max_points'));"
```

Oczekiwane: trzy wiersze `7`, `2`. **Rollback** (`migrate grading 0011`, `migrate ai_grading 0002`)
wolno wykonać, dopóki żadne kryterium nie ma ułamkowego maksimum i żadna sugestia AI nie przekracza
9 999,99 pkt – inaczej baza zaokrągli maksimum kryterium albo odmówi zawężenia kolumny:

```bash
docker compose exec -T db psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "SELECT count(*) FROM grading_rubriccriterion WHERE max_points <> trunc(max_points);"
```

musi dać `0`.

## 19. PostgreSQL 16 → 18 (zrzut i odtworzenie, `scripts/upgrade_postgres18.sh`)

Usługa `db` przechodzi z `postgres:16-alpine` (produkcja: 16.15) na `postgres:18-alpine`
(18.6 w chwili przejścia). Aplikacja nie zmienia się ani o linijkę: pełny zestaw testów przechodzi
na 18 bez zmian, migracje od zera też. Zmienia się **gdzie leżą dane** i **jak na nie przejść** –
stąd osobny skrypt i ten rozdział zamiast zwykłego wdrożenia.

### 19.1. Co się zmienia

- **Nowy wolumen `pg18_data`, montowany w `/var/lib/postgresql`.** Obraz 18 ma PGDATA zależne od
  wersji (`/var/lib/postgresql/18/docker`) i deklaruje VOLUME `/var/lib/postgresql` – nie
  `/var/lib/postgresql/data` jak 16 (sprawdzone na obrazie: `docker image inspect postgres:18-alpine`,
  i w dokumentacji obrazu). Pliki klastra 16 są dla serwera 18 nieczytelne, więc przejście to zrzut
  i odtworzenie do **nowego** wolumenu; stary `pg_data` zostaje nietknięty jako droga powrotu.
  Montaż całego `/var/lib/postgresql`, a nie `…/18/docker`: przy następnej wersji głównej dane 19
  wylądują obok 18 na tym samym wolumenie, co pozwoli na `pg_upgrade --link`, gdy baza urośnie za
  duża na zrzut.
- **Obraz i wolumen są parametrami compose** (`POSTGRES_IMAGE`, `POSTGRES_VOLUME` w `.env`). Bez nich
  – 18 na `pg18_data`. Przypięcie do 16 (`POSTGRES_IMAGE=postgres:16-alpine`,
  `POSTGRES_VOLUME=pg_data:/var/lib/postgresql/data`) wpisuje `scripts/deploy.sh` (krok 4/8 – pierwsza czynność, przed
  buildem obrazu; przez `scripts/upgrade_postgres18.sh --pin-if-needed`) na serwerze, który ma wolumen `pg_data` i nie ma
  `pg18_data` – **samo wdrożenie tej wersji niczego w bazie nie zmienia**, kontener `db` nie jest
  nawet odtwarzany. Bez tego zabezpieczenia pierwsze `up -d db` postawiłoby pustą bazę 18,
  a entrypoint `web` zmigrowałby ją od zera – serwis wstałby pusty.
- **Porządek sortowania bez zmian.** Obraz alpine (musl) nie ma locale libc: `--locale=pl_PL.utf8`
  z `POSTGRES_INITDB_ARGS` przechodzi, ale porównanie tekstu jest w obu wersjach bajtowe (kolejność
  „Ala, Lublin, Zz, Ząb, ala, cebula, zebra, ó, ćma, Łódź, żaba” – identyczna na 16 i 18,
  sprawdzone). `upper()`/`lower()` polskich liter działa w obu tak samo. Aplikacja nie używa
  jawnych collation (ICU jest w obrazie, ale nieużywane). Indeksy są budowane od nowa przy
  odtwarzaniu, więc nie ma ryzyka indeksu zbudowanego pod inną kolejność.
- **Sumy kontrolne stron danych włączone.** PostgreSQL 18 domyślnie robi `initdb --data-checksums`
  (16 – nie). Klaster po przejściu ma `data_checksums = on`: cicha korupcja pliku na dysku kończy
  się błędem zapytania zamiast złej odpowiedzi. Koszt CPU przy tej bazie pomijalny.
- **Hasła: SCRAM, bez zmian.** Konto aplikacji ma hasło w SCRAM-SHA-256 od początku (domyślne
  `password_encryption` od PostgreSQL 14), `pg_hba.conf` obrazu 18 to nadal
  `host all all all scram-sha-256`. Ostrzeżenia 18 o wycofywaniu MD5 nas nie dotyczą.
- **Rozszerzenia:** jedyne to `pg_trgm` (`schools.0006`, § 12) – wersja 1.6 w obu obrazach.
- **Narzędzia kopii zapasowych.** `pg_dump`/`pg_restore` biegną **w kontenerze `db`**
  (`backup.sh`, `restore.sh`, `deploy.sh` krok 4a, `pull_prod_data.sh`) – klient ma więc zawsze
  wersję serwera; obraz aplikacji nie ma `postgresql-client` i nie potrzebuje. `backup_verify.sh`
  stawia tymczasowy Postgres w wersji z `.env` (`POSTGRES_IMAGE`, domyślnie `postgres:18-alpine`)
  i montuje tmpfs tam, gdzie obraz deklaruje VOLUME (16 i 18 mają to w innym miejscu).
  **Uwaga dla `pull_prod_data.sh`:** zrzut `-Fc` z produkcji na 18 ma format archiwum, którego
  `pg_restore` 16 nie przeczyta („unsupported version (1.16) in file header”) – lokalne środowisko
  musi być na 18 (§ 19.7) albo odtwarzać klientem 18.
- **CI**: usługa `postgres` w `.github/workflows/ci.yml` – `postgres:18-alpine`.

### 19.2. Dlaczego zrzut i odtworzenie, a nie `pg_upgrade`

Baza ma ok. 1,4 MB w zrzucie gzip (kilkadziesiąt MB na dysku, ~175 tabel). `pg_dump` + `pg_restore`
trwa przy tym rozmiarze sekundy, a daje rzeczy, których `pg_upgrade` nie daje:

- stary klaster zostaje **nietknięty** (`pg_upgrade --link` go unieważnia; bez `--link` i tak trzeba
  dwóch kopii) – wycofanie to przestawienie dwóch zmiennych, nie odtwarzanie,
- nie wymaga binariów **obu** wersji w jednym kontenerze (oficjalny obraz ma jedną; `pg_upgrade`
  w Dockerze to osobny obraz społeczności i ręczne montowanie obu katalogów),
- klaster 18 powstaje od nowa z domyślnymi ustawieniami 18 (sumy kontrolne – `pg_upgrade` wymaga
  zgodności ustawienia z klastrem 16, czyli przeniósłby „off”),
- indeksy i tabele są zbudowane od nowa (bez rozdęcia), a porównanie liczby wierszy **każdej** tabeli
  16 ↔ 18 jest prostym, pełnym dowodem, że nic nie zginęło.

Ceną jest przestój na czas zrzutu i odtworzenia – przy tej bazie pomijalny w porównaniu ze startem
`web`. `pg_upgrade --link` ma sens dopiero przy bazie rzędu dziesiątek GB; układ wolumenu
(`/var/lib/postgresql`) jest na to przygotowany na przyszłość.

Zrzut do odtworzenia robi **klient 18** (`pg_dump` z obrazu 18 łączący się z serwerem 16 w sieci
compose) – tak zaleca dokumentacja PostgreSQL. Obok powstaje zrzut **klientem 16** (w kontenerze
`db`), bo tylko ten przeczyta `pg_restore` 16 przy ewentualnym powrocie.

### 19.3. Próba generalna (lokalnie, 25.09.2026)

Izolowany projekt compose (`pg18rh`, własne podsieci, bez `clamav`/`mail`/`proxy`) z kodem tej
gałęzi, produkcyjnymi ustawieniami (`config.settings.production`), bazą 16 na `pg_data`
zmigrowaną i zasianą (`seed_cms`, `seed_regulamin`, `seed_edition_kwantowa`, `seed_schools`,
`seed_demo`: 175 tabel, 9 634 wiersze, 32 MB):

1. `--pin-if-needed` wpisał przypięcie, drugie wywołanie – „bez zmian”, `docker compose up -d` nie
   odtworzył kontenera `db` (ten sam identyfikator, nadal 16.15),
2. `backup.sh` + `backup_verify.sh` na przypiętej 16 – test odtwarzania na `postgres:16-alpine` OK,
3. `--dry-run` – kontrole wstępne i plan, nic nie zmienione,
4. **awaria wstrzyknięta** (`PG18_IMAGE=postgres:17-alpine`: nowa baza nie wstaje w kroku 5) –
   skrypt sam wrócił na 16, skasował utworzony w tym przebiegu `pg18_data`, podniósł aplikację,
5. przejście właściwe: wszystkie 7 porównań zgodne (175 tabel, 157 sekwencji, rozszerzenia, role,
   obiekty), `/status.json` → `ok` (database/cache/storage/queue: true), `db_connections` → `ok`;
   **przerwa 1 min 8 s**, cały skrypt z kontrolami wstępnymi 109 s,
6. na 18: `manage.py check`, `showmigrations` (0 niezastosowanych), `makemigrations --check`,
   `db_connections`, `scope_cms_access --dry-run`, `check_memberships`, wyszukiwarka szkół
   (plan zapytania używa `schools_search_trgm_idx`), strony publiczne i panel,
7. `backup.sh` + `backup_verify.sh` na 18 (tymczasowy `postgres:18-alpine`) – OK,
8. konto założone na 18, potem `--rollback --yes` (cały przebieg 42 s) → 16 na `pg_data`
   ze stanem sprzed przejścia (konta nie ma – zgodnie z § 19.5, jest w zrzucie
   `pg18-rollback-*.dump`), aplikacja zdrowa; drugie `--rollback --yes` – „nic do zrobienia”;
   ponowne przejście odmówiło bez `--recreate-pg18-volume`, z flagą – przeszło (przerwa 47 s);
   kolejne uruchomienie – „przejście zostało zrobione wcześniej” (kod 0).

Niezależnie: pełny zestaw testów na `postgres:18-alpine` 18.6 z tym samym `command` i locale co
produkcja – **6152 passed, 0 failed**; `migrate` od zera (378 migracji, `pg_trgm` 1.6), `check`,
`makemigrations --check` – czyste.

### 19.3a. Próba kolejności ze stroną prac technicznych (`scripts/tests/maintenance_pg18_rehearsal.sh`)

Wymóg organizatora (25.09.2026): na 18 trafia wyłącznie zrzut zrobiony po włączeniu strony prac
technicznych i zatrzymaniu aplikacji. Skrypt próby stawia osobny projekt compose (`olimpmaint`,
własne podsieci, proxy na `127.0.0.1:18443`) z bazą 16, uruchamia **pisarza** (zapis znacznika do
bazy co ~0,2 s aż do pojawienia się flagi `maintenance/on`) i **sondę** (`/healthz/` i `/` przez
proxy co ~0,5 s), po czym puszcza `upgrade_postgres18.sh` i sprawdza:

- kolejność etapów z `timeline.txt` (strona → stop → zero klientów → zrzut 16 → zrzut 18 →
  odtworzenie → porównanie → przełączenie → healthy → kontrole → strona wyłączona),
- start obu zrzutów **po** włączeniu strony, SHA-256 odtworzonego pliku = zapisany w `dumps.sha256`,
- **każdy** potwierdzony zapis pisarza jest w 18, w tym ostatni sprzed włączenia strony,
- ani jednej odpowiedzi 502/504; w przerwie 503 + JSON `maintenance` i 503 + strona HTML; strona
  tylko między włączeniem a wyłączeniem; na końcu 200 i flaga zdjęta,
- potem `--rollback --yes`: ta sama kolejność (strona → stop → zrzut 18 → 16 → kontrole → strona
  wyłączona), baza 16 z przypięciem, wszystkie zapisy sprzed przejścia na miejscu, 0 × 502.

Wynik lokalny (25.09.2026, 176 tabel): 44 z 44 kontroli (dwa pełne przebiegi przejścia, jeden
z wycofaniem); ostatni zapis 0,02–0,63 s przed włączeniem strony jest w 18 (26 zapisów, 0
brakujących); zrzut do odtworzenia zaczęty ~15 s po włączeniu strony; ~216 próbek proxy na
przebieg – ~37 × 200, ~180 × 503, 0 × 502; przerwa 2 min 2 s (aplikacja healthy po 49 s, reszta to
czekanie na `status=ok` kolejki); wycofanie ok. 40 s. Uruchomienie:
`scripts/tests/maintenance_pg18_rehearsal.sh` (`--keep` zostawia stos, `REHEARSAL_WEB_IMAGE=`
wskazuje obraz aplikacji). W Git Bashu brak bazy stref czasowych – planowana godzina końca jest
wtedy pomijana (na serwerze Ubuntu: CET/CEST).

### 19.4. Przejście na produkcji

**Kiedy:** poza godzinami zgłoszeń i oceniania, nie w oknie kopii nocnej (3:15 i test odtwarzania
4:40 – skrypt odmówi, gdy kopia trwa). Dzień wcześniej koordynator może wystawić komunikat na
stronie („przerwa techniczna ok. 5 minut o …”). Przez czas przerwy proxy podaje stronę
**„Prace techniczne”** (503, § 20) z planowaną godziną końca – włącza ją i wyłącza sam skrypt.

**Kolejność jest wymuszona** (wymóg organizatora z 25.09.2026): na 18 trafia **wyłącznie zrzut
zrobiony po włączeniu strony prac technicznych i zatrzymaniu aplikacji** – i dokładnie ten zrzut.
Wcześniejsze kopie (nocna, `pre-deploy-*` z wdrożenia) są dobre jako zabezpieczenie, ale nigdy
nie są odtwarzane na 18. Skrypt przerywa przebieg, gdy którykolwiek warunek nie jest spełniony:

1. kontrole wstępne – serwis działa normalnie (w tym: proxy widzi katalog strony, jest przepustka
   `MAINTENANCE_BYPASS_TOKEN`),
2. **strona prac technicznych WŁĄCZONA** (`scripts/maintenance.sh on`; proxy potwierdza flagę),
3. stop `web`/`worker`/`beat`; w `pg_stat_activity` nie może zostać żaden klient poza skryptem –
   30 s na rozejście się, potem `pg_terminate_backend` maruderów, a jeśli ktoś wciąż się łączy –
   przerwanie,
4. **zrzuty końcowe** (ten do odtworzenia klientem 18 + droga powrotu klientem 16): przed każdym
   ponowna kontrola „strona włączona, aplikacja stoi, zero klientów”; znacznik startu zrzutu musi
   być późniejszy niż włączenie strony; SHA-256 i rozmiar do `dumps.sha256`; ponowny stan 16 po
   zrzutach musi być identyczny ze stanem sprzed nich,
5. odtworzenie **tego** zrzutu na 18 – SHA-256 sprawdzany tuż przed `pg_restore`,
6. porównanie liczby wierszy każdej tabeli (i sekwencji, ról, obiektów) z **zatrzymaną** 16, do
   której nikt już nie może pisać,
7. przełączenie, start aplikacji, kontrole od środka i **przez proxy z przepustką operatora**,
8. **strona prac technicznych WYŁĄCZONA**.

Każdy etap ma znacznik czasu w `timeline.txt` katalogu przebiegu. Po błędzie od kroku 2 strona
**zostaje włączona** (skrypt mówi to głośno ramką `!!!`) – operator sprawdza serwis z przepustką
i wyłącza ją sam. Dowód kolejności na prawdziwym stosie: `scripts/tests/maintenance_pg18_rehearsal.sh`
(§ 19.3a).

**Szacowany przestój: 2–5 minut** (próba lokalna: 1 min 8 s; na produkcji dłuższy start `web`
– entrypoint robi `migrate` i `collectstatic`, a VPS traci część CPU na rzecz hosta, § 11 / notatka
o kradzieży vCPU). Zrzut i odtworzenie tej bazy to kilka–kilkanaście sekund.

Kolejność (z komputera operatora, potem na serwerze):

```bash
# 0. Wdrożenie kodu z PostgreSQL 18 – NIE zmienia bazy (krok 4/8 wpisuje przypięcie do 16)
SSH_KEY=~/.ssh/olimpiada_deploy scripts/deploy.sh root@169.58.242.197
#    w logu kroku 4/8: „PostgreSQL: dane są na 16 (wolumen olimpiada_pg_data) … przypinam 16 w .env”

ssh -i ~/.ssh/olimpiada_deploy root@169.58.242.197
cd /opt/olimpiada
scripts/upgrade_postgres18.sh --status       # przypięcie 16, pg_data jest, pg18_data brak, 16.15
scripts/upgrade_postgres18.sh --dry-run      # kontrole wstępne + plan; kod 0 = można
scripts/maintenance.sh status                # proxy widzi katalog strony, przepustka ustawiona
docker pull postgres:18-alpine               # (robi to też skrypt, przed przerwą)

# 1. Przejście (przerwa = strona „Prace techniczne” od kroku 1/9 do 9/9)
MAINTENANCE_MINUTES=10 scripts/upgrade_postgres18.sh
#    koniec: „Gotowe: PostgreSQL 18.x na wolumenie olimpiada_pg18_data.” + czas przerwy
#    ślad: /opt/olimpiada-backups/pg18-upgrade-<data>/{upgrade.log,timeline.txt,dumps.sha256}

# 2. Po przejściu
scripts/upgrade_postgres18.sh --status       # bez przypięcia, 18.x
curl -fsS https://olimpiadakwantowa.pl/status.json
docker compose exec -T web python manage.py db_connections
scripts/backup.sh && scripts/backup_verify.sh   # pierwsza kopia z 18 i test jej odtworzenia
```

Co robi skrypt (każdy krok drukuje polecenia i wyniki; log, stany, zrzuty, `timeline.txt`
i `dumps.sha256` w `/opt/olimpiada-backups/pg18-upgrade-<data>/`):

| Krok | Co | Zatrzymuje się, gdy |
|---|---|---|
| 0 | kontrole: przypięcie 16, wolumeny, wersja serwera = 16, miejsce (≥ 5× baza, min. 2 GB) na katalogu kopii i Dockera, kopia nocna ≤ 26 h (`--allow-stale-backup` świadomie), nie trwa `backup.sh`, `docker pull` obrazu 18, każde rozszerzenie bazy jest w obrazie 18, proxy widzi `/srv/maintenance`, `MAINTENANCE_BYPASS_TOKEN` ≥ 32 znaki | cokolwiek się nie zgadza – **przed** przerwą |
| 1 | `scripts/maintenance.sh on` (komunikat + planowany koniec = teraz + `MAINTENANCE_MINUTES`) | proxy nie potwierdza flagi – nic jeszcze nie zatrzymane |
| 2 | `stop web worker beat`, czeka aż zniknie każde połączenie klienta; po 30 s `pg_terminate_backend` maruderów | po rozłączeniu wciąż ktoś podłączony |
| 3 | stan 16: `count(*)` każdej tabeli, `last_value` każdej sekwencji, rozszerzenia, role, kodowanie/locale, ustawienia ról/bazy, liczby obiektów schematu | – |
| 4 | **zrzuty końcowe**: `pg_dump -Fc` klientem 16 (powrót), `pg_dumpall --roles-only` i `pg_dump -Fc` klientem 18 (do odtworzenia); przed każdym: strona włączona (host i proxy), aplikacja stoi, zero klientów, czas > włączenia strony; SHA-256 + rozmiar do `dumps.sha256`; spis treści przez `pg_restore -l` 18; ponowny stan 16 = stan sprzed zrzutów | którykolwiek warunek / pusty zrzut / nieczytelny spis / stan 16 się zmienił |
| 5 | `stop db` (16), `up -d db` z obrazem 18 na `pg18_data` (ten sam `command`, locale, hasło – z compose); czeka na TCP (nie na gniazdo – patrz komentarz w skrypcie) | serwer nie wstaje / wersja ≠ 18 / baza nie jest pusta |
| 6 | `sha256sum -c dumps.sha256`, role, `pg_restore --exit-on-error --single-transaction` **tego** zrzutu (właściciele bez zmian), `ANALYZE` | suma się nie zgadza / pierwszy błąd odtwarzania |
| 7 | stan 18 i `diff` ze stanem zatrzymanej 16 | **jakakolwiek** różnica |
| 8 | zdjęcie przypięcia z `.env` (kopia `env.before-upgrade`), `up -d db web worker beat`, `web` healthy, `db_connections`, `showmigrations`, `/status.json` = `ok` od środka (do 5 min – kolejka wstaje ostatnia) i `https://<domena>/status.json` **przez proxy z nagłówkiem `X-Maintenance-Bypass`** | web nie wstaje / status nie `ok` |
| 9 | `scripts/maintenance.sh off` | proxy nie potwierdza wyłączenia |

**Błąd w krokach 2–7 sam przywraca bazę sprzed przejścia:** `.env` wciąż przypina 16, więc skrypt
robi `up -d db` (16 na `pg_data`), kasuje `pg18_data` utworzony w tym przebiegu (niesie najwyżej
częściowe odtworzenie; zrzuty zostają w katalogu przebiegu), podnosi aplikację i kończy się kodem
≠ 0. Po usunięciu przyczyny – uruchomić ponownie. Błąd w kroku 8 (po zdjęciu przypięcia) **nie**
wycofuje sam: baza jest już na 18 i mogła przyjąć zapisy – decyzja należy do operatora (§ 19.5).
**Po każdym błędzie od kroku 1 strona prac technicznych zostaje włączona** (ramka `!!!` na końcu
logu): sprawdzić serwis z przepustką (`curl -H "X-Maintenance-Bypass: <token>"
https://olimpiadakwantowa.pl/status.json` albo przeglądarką przez
`/__maintenance/bypass?token=<token>`) i dopiero wtedy `scripts/maintenance.sh off`.
`--no-maintenance` wyłącza stronę w tym skrypcie (np. proxy sprzed tej funkcji) – przerwa jest
wtedy gołym 502, ale kolejka zatrzymanie → zero klientów → zrzut → odtworzenie zostaje ta sama.

### 19.5. Wycofanie (powrót na 16)

```bash
cd /opt/olimpiada
scripts/upgrade_postgres18.sh --rollback --dry-run   # plan
scripts/upgrade_postgres18.sh --rollback --yes
```

Włącza stronę prac technicznych, zatrzymuje aplikację (zero klientów bazy), robi zrzut bazy 18
(`pg18-rollback-<data>/pg18-rollback-*.dump`, SHA-256 w `dumps.sha256`), wpisuje przypięcie 16 do
`.env`, stawia 16 na **starym** wolumenie `pg_data`, sprawdza wersję, podnosi aplikację, sprawdza
`/status.json` od środka i przez proxy z przepustką, wyłącza stronę (przestój ~1–3 min). Wolumen
`pg18_data` zostaje nietknięty. Błąd po włączeniu strony zostawia ją włączoną (jak wyżej).

**Zapisy wykonane na 18 od chwili przejścia nie wracają same** – baza 16 ma stan z chwili przejścia.
Są w zrzucie `pg18-rollback-*.dump`; przeniesienie ich na 16 jest ręczne (np. `pg_restore -t
<tabela>` klientem 18 do bazy pomocniczej i `INSERT … SELECT`), dlatego decyzję o wycofaniu
podejmuje się **zaraz** po przejściu (w pierwszych godzinach), a nie po tygodniu. Bez skryptu,
ręcznie: dopisać do `.env` dwie linijki `POSTGRES_IMAGE=postgres:16-alpine`
i `POSTGRES_VOLUME=pg_data:/var/lib/postgresql/data`, potem `docker compose up -d db web worker beat`.

Ponowne przejście po wycofaniu: `scripts/upgrade_postgres18.sh --recreate-pg18-volume` (bez flagi
skrypt odmawia, bo `pg18_data` niesie dane z pierwszego podejścia).

### 19.6. Sprzątanie: stary wolumen `pg_data`

Najwcześniej **14 dni** po przejściu bez wycofania, i dopiero gdy: `scripts/upgrade_postgres18.sh
--status` pokazuje 18 bez przypięcia, w tym czasie przeszło co najmniej jedno niedzielne
`backup_verify.sh` na 18 (`/status.json`: `backup_last_verified: true`), a zrzut klientem 16
z przejścia (`/opt/olimpiada-backups/pg18-upgrade-*/db-pg16-*.dump`) jest skopiowany poza serwer:

```bash
cd /opt/olimpiada
scripts/upgrade_postgres18.sh --status
docker volume rm olimpiada_pg_data           # nieodwracalne – koniec drogi powrotu na 16
```

Wpis `pg_data:` w `docker-compose.yml` może zostać (compose nie zakłada wolumenu, którego nic nie
montuje) – usunąć go razem z wariantem 16 w komentarzach przy następnej porządkowej zmianie.
Katalogi `pg18-upgrade-*`/`pg18-rollback-*` nie podlegają retencji `backup.sh` (ta sprząta tylko
`*.gpg`) – skasować ręcznie po tym samym terminie, bo zawierają niezaszyfrowane zrzuty i kopię `.env` (`env.before-upgrade`).

### 19.7. Środowisko deweloperskie

Lokalny stos na 16 po pobraniu tej wersji bez przygotowania wstałby na **pustym** `pg18_data`.
Dwie drogi:

```bash
# a) przejść tak jak produkcja (dane zostają; zrzuty poza repozytorium)
export COMPOSE_FILE="docker-compose.yml;docker-compose.dev.yml"   # Windows; Linux/macOS: ':'
bash scripts/upgrade_postgres18.sh --pin-if-needed
# --no-maintenance: lokalny stos zwykle nie ma proxy, a bez niego nie ma kto podać strony (§ 20)
BACKUP_DIR="$HOME/olimpiada-pg18-upgrade" bash scripts/upgrade_postgres18.sh --allow-stale-backup --no-maintenance
# b) zostać na 16: wpisać przypięcie do .env (jak w § 19.5) i przejść później
```

`scripts/e2e.sh` (reset) kasuje oba wolumeny – `pg18_data` i `pg_data`.

## 20. Strona „Prace techniczne” (`scripts/maintenance.sh`, prośba organizatora z 25.09.2026)

Zamiast gołego **502** z Caddy'ego – w czasie wdrożenia, przejścia na PostgreSQL 18 czy awarii
`web` – uczestnik widzi stronę „Prace techniczne – serwis wróci za kilka minut” (PL + jedno zdanie
EN, kontakt contact@qaif.org, odświeżanie co 45 s, jasny/ciemny motyw). Stronę podaje **Caddy**, nie
Django, więc działa, gdy `web` i baza leżą. Odpowiedź: **503**, `Retry-After: 60`,
`Cache-Control: no-store`, własne CSP (bez skryptów, bez zasobów z zewnątrz). Dla `/status.json`,
`/healthz/` i `/api/*` – JSON `{"status":"maintenance","retry_after":60}` z tym samym 503, żeby
monitoring i klienci API rozumieli, co się dzieje (Uptime Kuma zgłosi przerwę – to prawda).

### 20.1. Dwa tryby

| Tryb | Kiedy | Kto włącza |
|---|---|---|
| **planowy** | istnieje plik `/opt/olimpiada/maintenance/on` | `scripts/maintenance.sh on`, `upgrade_postgres18.sh`, `deploy.sh --maintenance` |
| **nieplanowy** | `web` nie odpowiada: Caddy dostaje błąd połączenia/timeout (502/503/504) | nikt – działa zawsze (`handle_errors` w `deploy/Caddyfile`) |

Tryb nieplanowy zasłania też krótką przerwę przy restarcie `web` w **zwykłym** wdrożeniu (krok 4b).
Odpowiedzi, które wysłała sama aplikacja (także jej własne 500/503), przechodzą bez zmian.

Zakres: domena główna, domeny z `EXTRA_DOMAINS` i subdomeny platformy (`import maintenance`
w każdym bloku aplikacji; generator `scripts/render_caddyfile.sh`). **Nie** dotyczy: `meet.`
(Jitsi), `monitor.` (monitoring ma działać właśnie wtedy) i endpointu S3 (`:9000`/`s3.`) –
przerwane wgrywanie ma się skończyć zwykłym błędem, a nie stroną HTML. Wyzwanie ACME
(`/.well-known/acme-challenge/*`) nigdy nie jest przechwytywane. W trybie planowym strona
zasłania także `/static/*` (strona i tak niczego stamtąd nie wczytuje).

### 20.2. Polecenia (na serwerze, w `/opt/olimpiada`)

```bash
scripts/maintenance.sh on --message "Aktualizacja bazy danych." --until "21:30"   # czas polski
scripts/maintenance.sh status      # stan, od kiedy, komunikat; co widzi proxy; kody HTTP
scripts/maintenance.sh off
```

Przełączenie to utworzenie/skasowanie pliku – Caddy sprawdza go przy **każdym** żądaniu (matcher
`file`), więc nie ma przeładowania ani restartu (sprawdzone na działającym proxy: odpowiedź zmienia
się przy następnym żądaniu). Skrypt po każdej zmianie pyta kontener proxy, czy widzi to samo co
host; jeśli nie – kod 2 i podpowiedź `docker compose up -d --force-recreate proxy` (katalog
skasowany i utworzony od nowa po starcie proxy). `--message` (do 300 znaków) i `--until` trafiają na
stronę; znaki HTML i klamry są zamieniane na encje (plik przechodzi przez `templates` Caddy'ego).

**Przepustka operatora** – żeby obejrzeć serwis przed zdjęciem strony. Token
`MAINTENANCE_BYPASS_TOKEN` w `.env` (≥ 32 znaki; generuje go `deploy.sh`, krok 4/8):

```bash
TOKEN="$(sed -n 's/^MAINTENANCE_BYPASS_TOKEN=//p' /opt/olimpiada/.env)"
curl -H "X-Maintenance-Bypass: $TOKEN" https://olimpiadakwantowa.pl/status.json
# przeglądarka: https://olimpiadakwantowa.pl/__maintenance/bypass?token=<token>
#   -> ciasteczko olimpiada_maintenance_bypass (Secure, HttpOnly, 12 h) i przekierowanie na /
```

Token pusty albo krótszy niż 32 znaki nie przepuszcza **nikogo**. Zmiana tokenu: nowa wartość w
`.env`, potem `docker compose up -d proxy` (proxy czyta go ze środowiska). Adres z tokenem zostaje
w historii przeglądarki – po przerwie można go zmienić.

### 20.3. Wdrożenie z `--maintenance`

```bash
SSH_KEY=~/.ssh/olimpiada_deploy scripts/deploy.sh --maintenance root@169.58.242.197
# opcjonalnie: MAINTENANCE_MESSAGE="…" MAINTENANCE_MINUTES=15
```

Bez flagi wdrożenie przebiega jak dotąd (kopia `pre-deploy-*` przy działającej aplikacji, restart
`web` zasłonięty trybem nieplanowym). Z flagą – ta sama zasada co przy PostgreSQL 18 (§ 19.4):
po zbudowaniu obrazu **strona włączona** → stop `web`/`worker`/`beat` → zero klientów bazy (30 s,
potem rozłączenie maruderów, inaczej przerwanie) → **kopia przed migracjami** (krok 4a; wolno ją
zrobić wyłącznie przy włączonej stronie i zatrzymanej aplikacji, jej znacznik musi być późniejszy
niż włączenie strony; SHA-256 obok pliku: `pre-deploy-*.dump.sha256`) → start z migracjami (4b) →
`web` healthy i `https://<domena>/healthz/` = 200 **z przepustką** → **strona wyłączona** (krok
5a). Błąd w którymkolwiek miejscu zostawia stronę włączoną i kończy wdrożenie ramką `!!!` z
poleceniami `status`/`off`. `--maintenance` wymaga proxy, które już ma montaż `/srv/maintenance` –
pierwsze wdrożenie tej wersji robi się **bez** flagi.

### 20.4. Jak to jest zbudowane

- Treść: `deploy/maintenance/index.html` (jeden plik, CSS i logo w środku, zero zewnętrznych żądań).
- Stan: `/opt/olimpiada/maintenance/` (w repozytorium – `.gitignore`), montowany do proxy tylko do
  odczytu jako `/srv/maintenance` (`MAINTENANCE_DIR` zmienia położenie). Zawiera `on` (flaga +
  kto/od kiedy/komunikat), `info.html` (komunikat na stronę) i `page/` (kopia strony).
- Dlaczego kopia, a nie montaż `deploy/maintenance`: krok 2/8 `deploy.sh` kasuje katalogi z kodem
  i rozpakowuje je od nowa, a działający kontener widziałby wtedy stary, skasowany (pusty) katalog
  aż do restartu – czyli strona zniknęłaby właśnie po wdrożeniu. Katalog `maintenance/` krok 2/8
  omija, a `scripts/maintenance.sh sync` (krok 4/8) nadpisuje w nim pliki w miejscu.
- Caddy 2.8: `handle_errors` **bez** listy kodów i własny matcher kodu – wariant `handle_errors 502
  503 504` nadpisuje w 2.8.4 matchery zagnieżdżonych `handle` (sprawdzone `caddy adapt`; JSON łapał
  wtedy każde żądanie). Pilnuje tego `scripts/tests/render_caddyfile_test.sh` (także `caddy
  validate` i kolejność tras po `caddy adapt`, gdy jest Docker).

### 20.5. Na serwerze po pierwszym wdrożeniu tej wersji

Nic ręcznie: krok 2/8 zostawia `maintenance/`, krok 4/8 dopisuje `MAINTENANCE_BYPASS_TOKEN` do
`.env` i kopiuje stronę, krok 4b odtwarza proxy (nowy montaż i zmienna – kilka sekund bez HTTPS,
jednorazowo). Sprawdzenie:

```bash
cd /opt/olimpiada
scripts/maintenance.sh status          # „wyłączone”, proxy: flaga off, strona: jest
scripts/maintenance.sh on --message "Test strony prac technicznych." && sleep 5 && scripts/maintenance.sh off
```

Zapisz token (`grep MAINTENANCE_BYPASS_TOKEN .env`) w menedżerze haseł organizatora razem z
`BACKUP_PASSPHRASE`.

## 21. Python 3.14 (interpreter obrazu)

### 21.1. Co się zmieniło

| Gdzie | Było | Jest |
|---|---|---|
| obraz (`backend/Dockerfile`, oba etapy) | `python:3.12-slim-bookworm` (3.12.14, Debian 12) | `python:3.14-slim-trixie` (3.14.7, Debian 13) |
| CI (`.github/workflows/ci.yml`, `PYTHON_VERSION`) | `3.12` | `3.14` |
| `backend/pyproject.toml` | `requires-python = ">=3.12"`, ruff `py312` | `">=3.14"`, ruff `py314` |

Baza Debiana: `trixie`, bo na niej stoją tagi bez sufiksu (`3.14-slim`, `3-slim`) oficjalnych
obrazów (`docker-library/python`, sprawdzone 25.09.2026); `bookworm` jest już `oldstable`. Pakiety
z warstwy apt (`libpq5`, `curl`, `procps`, `gettext`) są w trixie pod tymi samymi nazwami –
Dockerfile poza linijkami `FROM` się nie zmienił. Kroje dla reportlaba (DejaVu) leżą
w repozytorium (`backend/static/fonts/`), `psycopg-binary` ma własny `libpq`, a klient ClamAV to
nasz kod na gołym gnieździe (`apps.submissions.antivirus`) – żadna z tych rzeczy nie zależy od
pakietów systemu obrazu.

Zależności: rozwiązanie `pyproject.toml` dla 3.12 i dla 3.14 daje **identyczny** zestaw wersji,
a każdy pakiet binarny instaluje się z gotowego koła `cp314`/`abi3` (nic nie buduje się ze źródeł).
Podniesione są tylko dwie dolne granice: `psycopg[binary,pool]>=3.2.10` (starsze wydania nie mają
koła dla 3.14, a `psycopg-binary` nie wychodzi jako źródła) i `ruff>=0.12` (starszy nie zna `py314`).

Kod: bez zmian zachowania. `ruff` pod `py314` zdjął cudzysłowy z dwóch adnotacji (odwołania
w przód są w 3.14 leniwe – PEP 649), a `ruff format` zapisuje wyjątki bez nawiasów:
`except (A, B):` → `except A, B:` (PEP 758 – składnia 3.14 o tym samym znaczeniu; przy `as`
nawiasy zostają). Dlatego `requires-python` jest twarde: na 3.12 te pliki się nie parsują.

### 21.2. Wdrożenie

Nic ponad zwykłe `scripts/deploy.sh`: krok 4/8 robi `docker compose build --pull web`, czyli
pobiera nowy obraz bazowy i instaluje zależności od zera. Pierwszy build po zmianie trwa dłużej
(pobranie `python:3.14-slim-trixie`). Migracji nie ma. Po wdrożeniu:

```bash
docker compose exec -T web python -VV          # Python 3.14.x
docker compose ps                              # web, worker, beat: healthy
docker compose logs --since 10m worker beat | grep -iE 'error|traceback' || echo czysto
```

### 21.3. Rollback

Wydanie nie zmienia bazy, więc powrót to sam obraz – bez odtwarzania kopii. `scripts/deploy.sh`
zostawia na serwerze tag poprzedniej wersji (§ 11.3), zbudowany jeszcze na 3.12:

```bash
# na serwerze, w /opt/olimpiada
docker compose stop web worker beat
sed -i 's/^APP_VERSION=.*/APP_VERSION=<poprzednia-wersja>/' .env
docker compose up -d web worker beat
```

Gdy tamtego tagu już nie ma i baza jest **jeszcze na 16**: `scripts/deploy.sh` z commitu sprzed
zmiany (`git checkout <poprzedni-tag>`). **Po przejściu na PostgreSQL 18 (§ 19.4) nie wdrażaj kodu
sprzed v0.37.0** – jego `docker-compose.yml` nie zna `POSTGRES_IMAGE`/`POSTGRES_VOLUME` i postawi
16 na starym `pg_data` (stan sprzed przejścia; zapisy z 18 znikają z widoku, a po § 19.6 – pusta
baza). Powrót Pythona wyłącznie przez tag obrazu (`APP_VERSION`, wyżej) albo `WEB_IMAGE=…`
z kodem v0.37.0 lub nowszym. Cache w Redisie (strony, sesje) jest serializowany `pickle`, którego protokół
jest wspólny dla 3.12 i 3.14 – przełączenie w żadną stronę nie wymaga czyszczenia cache.

### 21.4. Lokalne środowisko (lint poza kontenerem)

Venv w `backend/.venv` trzeba **utworzyć od nowa** – interpretera w istniejącym venvie się nie
podmienia. `uv` sam pobierze Pythona 3.14, jeśli nie ma go w systemie; za firmowym proxy TLS
dopisz `--system-certs` do obu poleceń `uv`:

```bash
cd backend
rm -rf .venv
uv venv --python 3.14 .venv
uv pip install --python .venv -r pyproject.toml --extra dev
.venv/Scripts/ruff.exe check . && .venv/Scripts/ruff.exe format --check .   # Linux: .venv/bin/ruff
```

---

## 22. Wersja porównawcza na django CMS (`dj.<domena>`, docs/tasks/DJ-01.md)

Równoległa, publiczna, ale **nieindeksowana** wersja części informacyjnej serwisu pod
`dj.olimpiadakwantowa.pl`, redagowana w django CMS – do porównania z Wagtailem (`/cms/`). Treść
redakcyjna żyje w osobnej bazie `olimpiada_djcms` (stan początkowy z importu drzewa Wagtaila), dane
zawodów (terminy, zadania, wyniki, komunikaty) djcms pobiera na żywo z wewnętrznego API aplikacji
głównej (`/internal/djcms/v2/`, per konkurs, token w nagłówku; API v1 z DJ-01 usunięte w DJ-02k).
Logowanie, rejestracja i panele zostają w aplikacji głównej.

**Domyślnie wyłączone.** Bez `DJCMS_ENABLED=1` w `/opt/olimpiada/.env` konfiguracja proxy,
`docker compose config` i przebieg `scripts/deploy.sh` są co do polecenia takie jak przed DJ-01
(pilnują tego `scripts/tests/render_caddyfile_test.sh`, `compose_profiles_test.sh`
i `deploy_djcms_test.sh`). **Włączenie na produkcji wymaga zgody organizatora** (DJ-01 § 11 p. 6).

### 22.1. Co robi przełącznik `DJCMS_ENABLED=1`

| Miejsce | Zmiana |
|---|---|
| Caddy (`scripts/render_caddyfile.sh`) | od DJ-02: w **każdym** bloku aplikacji (domena główna, `EXTRA_DOMAINS`, `*.`) sekcja tras djcms – `/djcms/media/*` z wolumenu `djcms_media`, `/djcms/*` do `djcms:8000`, adresy aplikacji do `web`, strony publiczne wg `DJCMS_PRIMARY` i ciasteczka `djcms_view` (§ 22.8); blok `dj.{$SITE_DOMAIN}` już tylko przekierowuje (302) na `/djcms/preview/` domeny głównej; odmowa `/internal/*` (404) w każdym bloku |
| `.env` (krok 4/8 wdrożenia, tylko dopisuje) | `DJCMS_SECRET_KEY` (64), `DJCMS_DB_PASSWORD` (32), `DJCMS_INTERNAL_TOKEN` (48), `DJCMS_SSO_KEY` (64, § 22.3) – istniejących nie rusza; `DJCMS_INITIAL_IMPORT=pending`; `COMPOSE_FILE=docker-compose.yml:docker-compose.djcms.yml`; `COMPOSE_PROFILES=djcms` |
| compose | usługa `djcms` (profil `djcms`) i nakładka `docker-compose.djcms.yml` – montaż `djcms_media` do `proxy` tylko do odczytu i stały adres `proxy` w sieci `internal` (`DJCMS_PROXY_IP`, domyślnie 172.30.2.250 – jedyny adres, od którego djcms przyjmuje `X-Real-IP` i `X-Djcms-Mode`). Oba przez `COMPOSE_FILE`/`COMPOSE_PROFILES` w `.env`, więc **każde** `docker compose …` w `/opt/olimpiada` (także ręczne i `scripts/backup.sh`) widzi djcms |
| baza | rola i baza `olimpiada_djcms` w tym samym kontenerze `db` (`scripts/djcms_db.sh`, idempotentnie, przy każdym wdrożeniu) |
| wdrożenie | build obrazu `djcms` (albo `DJCMS_IMAGE` z rejestru), kopia `djcms-db-pre-<stamp>.dump` obok `pre-deploy-*` (10 ostatnich), start `djcms` w 4b (migracje w entrypoincie), czekanie na `djcms=healthy`, na końcu krok „dj.”: grupy redakcji (`setup_djcms_groups`, § 22.3), konto administratora (gdy podano), rejestr konkursów (`sync_competitions --import-missing` – treść dla witryn bez stron, § 22.8), **jednorazowy** import treści |

Pliki redaktorów (`/djcms/media/*`, od DJ-02 na każdym hoście konkursu) podaje Caddy z nagłówkiem
`X-Content-Type-Options: nosniff`, a wszystko poza PDF-em dodatkowo z
`Content-Security-Policy: default-src 'none'; …; sandbox` – wgrany SVG albo HTML otwarty wprost nie
wykona skryptu w origin aplikacji (DJ-01 § 7 reguła 12, DJ-02 S9).

### 22.2. Włączenie (jednorazowo, z komputera operatora)

1. **DNS.** Rekord `*` (albo `dj`) → adres serwera. Dla olimpiadakwantowa.pl `*` już istnieje
   (`deploy/dns-olimpiadakwantowa.pl.zone`); sprawdzenie: `dig +short dj.olimpiadakwantowa.pl`.
2. **Wdrożenie z przełącznikiem i kontem administratora dj.** (konto tylko djcms – osobne od kont
   aplikacji głównej; hasło przechodzi przez stdin ssh, nie przez argumenty procesów):

   ```bash
   DJCMS_ENABLE=1 DJCMS_ADMIN_EMAIL=redakcja@qaif.org DJCMS_ADMIN_PASSWORD='…' \
     SSH_KEY=~/.ssh/olimpiada_deploy scripts/deploy.sh root@169.58.242.197
   ```

   `DJCMS_ENABLE=1` dopisuje `DJCMS_ENABLED=1` do `.env` – kolejne wdrożenia idą już bez tej
   zmiennej (i bez `DJCMS_ADMIN_*`, chyba że trzeba dołożyć konto). Inna wartość niż `1/true`
   zatrzymuje wdrożenie, zanim cokolwiek dotknie serwera – wyłączenia nie robi się tą zmienną
   (§ 22.6).
3. Co zobaczysz w logu: `dj.: wygenerowano DJCMS_…` (krok 4/8), budowanie obrazu djcms,
   `djcms_db: rola i baza olimpiada_djcms gotowe`, kopię `djcms-db-pre-*.dump` (4a), a na końcu
   krok `==> dj. Wersja porównawcza django CMS…` z importem i adresem.
   **Pierwsze włączenie odtwarza kontener `proxy`** (nowy montaż) – kilka sekund bez HTTPS na
   wszystkich domenach, jak przy każdej zmianie konfiguracji proxy; certyfikat `dj.` (HTTP-01)
   powstaje zaraz po jego starcie.
4. **Sprawdzenie:**

   ```bash
   curl -sI https://dj.olimpiadakwantowa.pl/zadania/ | grep -iE '^(HTTP|location)'  # 302 → https://olimpiadakwantowa.pl/djcms/preview/?next=/zadania/
   curl -sI https://olimpiadakwantowa.pl/ | grep -i x-djcms-mode                    # nic (PRIMARY=0, bez ciasteczka – Wagtail)
   curl -sI -H 'Cookie: djcms_view=dj' https://olimpiadakwantowa.pl/ | grep -iE '^(x-djcms-mode|x-robots-tag)'   # preview, noindex
   curl -s -o /dev/null -w '%{http_code}\n' https://olimpiadakwantowa.pl/djcms/healthz/                 # 200
   curl -s -o /dev/null -w '%{http_code}\n' https://olimpiadakwantowa.pl/internal/djcms/v2/competitions     # 404
   curl -s -o /dev/null -w '%{http_code}\n' https://dj.olimpiadakwantowa.pl/internal/djcms/v2/competitions  # 404
   # na serwerze, w /opt/olimpiada:
   docker compose ps djcms                     # healthy
   grep '^DJCMS_INITIAL_IMPORT=' .env          # done
   ```

Gdy import się nie uda (najczęściej: brak konta superusera djcms, bo nie podano `DJCMS_ADMIN_*`),
wdrożenie kończy się kodem ≠ 0 **po** wszystkich krokach głównego serwisu, a `.env` zostaje
z `DJCMS_INITIAL_IMPORT=pending` – kolejne wdrożenie (z `DJCMS_ADMIN_*`) spróbuje ponownie.

### 22.3. Redaktorzy: logowanie z `/cms/` (SSO) i uprawnienia per konkurs

**Redaktorzy nie mają w djcms kont zakładanych ręcznie ani haseł** (DJ-02 D6, decyzja organizatora
z 26.09.2026). Kto redaguje który konkurs, rozstrzyga aplikacja główna – tym samym pytaniem, co
dostęp do `/cms/` – i przekazuje wynik jednorazowym tokenem przy każdym wejściu.

Jak wchodzi redaktor (instrukcja dla redakcji: docs/PODRECZNIK-ORGANIZATORA.md § 7.3a):

1. `/cms/` **swojego** konkursu, na jego hoście (`https://fizyczna.olimpiadakwantowa.pl/cms/`,
   konkurs pod prefiksem: `https://olimpiadakwantowa.pl/druga/cms/`),
2. w menu Wagtaila **„Edytuj w django CMS”** (`/cms/django-cms/`) → przycisk przejścia (POST z CSRF),
3. przeglądarka sama wysyła formularz z tokenem na `/djcms/sso/` **tego samego** hosta i trafia do
   listy stron witryny konkursu w `/djcms/admin/`.

Pozycja menu jest widoczna tylko przy ustawionym kluczu i dla konta, które może edytować korzeń
drzewa stron witryny konkursu. Konto bez tego prawa dostaje na `/cms/django-cms/` stronę odmowy
(403), a przy pustym kluczu – stronę „przejście wyłączone” (503).

**Konto w djcms** powstaje przy pierwszym wejściu: `web:<id konta w aplikacji>`, „W zespole”, bez
hasła, nigdy superużytkownik; e-mail, imię i nazwisko aktualizuje każde wejście. **Hasłem loguje się
wyłącznie techniczny superużytkownik** (`bootstrap_djcms_admin`, `DJCMS_ADMIN_*` przy wdrożeniu) –
konto personelu z hasłem ustawionym ręcznie w panelu i tak się nim nie zaloguje (liczy się jak
nieudana próba). Po 5 nieudanych próbach na parę (IP, login) logowanie jest blokowane na 15 minut.
Hasło superużytkownika zmienione w panelu **nie** jest nadpisywane kolejnym wdrożeniem
z `DJCMS_ADMIN_*` (ręcznie: `bootstrap_djcms_admin --reset-password`).

**Grupy** – przy każdym wejściu **zastępowane** listą z tokenu (także grupa dopisana ręcznie
w panelu djcms znika, uprawnienia indywidualne konta są czyszczone):

| Prawo w `/cms/` (korzeń witryny konkursu) | Grupa w djcms | Zasięg |
|---|---|---|
| edycja i publikacja | `redakcja:<slug>` | strony witryny konkursu: dodawanie, zmiana, usuwanie, przenoszenie, publikacja |
| edycja bez publikacji | `redakcja:<slug>:bez-publikacji` | to samo bez publikacji |
| konto bez ograniczeń w `/cms/` (superużytkownik, superkoordynator, grupa z prawami do korzenia drzewa) **i** edycja z publikacją w każdym aktywnym konkursie | `redakcja:platforma` | wszystkie witryny i wszystkie foldery |

Każda grupa konkursu ma `GlobalPagePermission` zawężone do witryny konkursu (nigdy uprawnienia na
pojedynczych stronach – bufor uprawnień django CMS nie rozróżnia witryn) i uprawnienia modeli
treści (strony, wtyczki, wersje, pliki, przekierowania); **bez** zarządzania uprawnieniami, kontami
i grupami. Redaktor widzi panel wyłącznie pod hostami swoich konkursów: witryna spoza zasięgu
(także przez `?site=` w drzewie stron), obiekt innej witryny (strona, wtyczka, wersja,
przekierowanie) i folder filera innego konkursu → 403 (DJ-02 S12).

**Pliki (filer)**: każdy konkurs ma folder najwyższego poziomu `Konkurs: <nazwa> (<slug>)` (tam też
trafiają obrazy z importu) – odczyt, zmiana i podfoldery dla obu jego grup; konkurs domeny głównej
dodatkowo folder importu sprzed DJ-02 („Import z Wagtaila”). Folder **„Wspólne”** – do odczytu dla
każdego redaktora, zapis: `redakcja:platforma` i superużytkownik. Uprawnienia folderów porządkują
bibliotekę redakcji, a **nie** ukrywają plików: każdy plik filera jest publiczny pod
`/djcms/media/…` (DJ-01 § 7 reguła 12, przełącznik „prywatny” jest ukryty i zablokowany).

**`setup_djcms_groups`** zakłada i aktualizuje grupy `redakcja:*`, ich uprawnienia i uprawnienia
folderów **przy każdym wdrożeniu** (idempotentnie; zestaw uprawnień grupy wynika z kodu – ręczna
zmiana w panelu zniknie). Przy pierwszym uruchomieniu po DJ-02g usuwa grupę **„Redaktorzy”** z DJ-01
(przy `CMS_PERMISSION = True` i tak nie dawała żadnej strony). Grupy nowego konkursu powstają też
same przy pierwszym wejściu jego redaktora. Ręcznie: `docker compose exec -T djcms python manage.py
setup_djcms_groups`.

**Klucz i sesja:**

- `DJCMS_SSO_KEY` – klucz HMAC tokenu, **ten sam** w `web` (czyta `.env`) i w `djcms` (compose
  przekazuje ten sam wpis). Generuje go wdrożenie (krok 4/8, 64 znaki); ręcznie: co najmniej
  32 znaki, inny niż `DJCMS_INTERNAL_TOKEN`, `DJANGO_SECRET_KEY` i `DJCMS_SECRET_KEY` (ostrzeżenia
  `cms.W013` w `web` i `dj_sites.W001` w djcms). Pusty albo krótszy = przejście wyłączone. Po
  zmianie klucza w `.env`: `docker compose up -d` (odtwarza `web` i `djcms`; oba muszą mieć tę samą
  wartość – inaczej każde wejście kończy się „Link logowania jest nieważny”).
- `DJCMS_SSO_SESSION_SECONDS` (opcjonalnie, domyślnie `7200` = 2 h) – najdłuższa sesja po wejściu,
  liczona **od logowania**, nie od ostatniego kliknięcia. Po niej djcms wylogowuje, a redaktor wchodzi
  ponownie przez `/cms/` (uprawnienia liczone od nowa). Wylogowanie z aplikacji głównej (strona,
  `/cms/`) kończy sesję djcms na tym samym hoście od razu.
- Token: ważny 60 s, jednorazowy (nonce), tylko dla hosta, na którym go wystawiono, wyłącznie `POST`
  z nagłówkiem `Origin` tego hosta; nie trafia do adresu ani do dzienników (format: docs/API.md § 8.6).

**Odebranie uprawnień** działa w djcms przy **najbliższym wejściu** przez `/cms/` (grupy
zastępowane), a w sesji otwartej wcześniej – **najpóźniej po `DJCMS_SSO_SESSION_SECONDS`**.
Natychmiastowa blokada konta (np. wyciek, odejście z redakcji):

1. superużytkownik djcms: `https://<domena>/djcms/admin/` → Użytkownicy → `web:<id>` → odznacz
   „Aktywny” → Zapisz. Sesja tego konta przestaje działać od następnego żądania, a kolejne wejście
   z `/cms/` kończy się „Konto w django CMS jest zablokowane” – SSO konta **nie** odblokowuje
   (odblokowanie: zaznacz „Aktywny” z powrotem),
2. w aplikacji głównej odbierz prawa w `/cms/` (grupa, konto) – inaczej po odblokowaniu konto
   wróciłoby z dotychczasowym zasięgiem.

Identyfikator konta (`<id>`) jest w dzienniku djcms (`SSO djcms: web:<id> zalogowany (konkurs …)`)
i w dzienniku `web` (`SSO do django CMS: konto #<id>, host …`).

### 22.4. Import treści z Wagtaila

Wdrożenie importuje **raz** (`DJCMS_INITIAL_IMPORT=pending` → `done`), komendą
`import_cms_bundle --from-api --if-empty` – istniejących stron dj. nigdy nie nadpisuje. Pełny
ponowny import (kasuje strony dj. i obrazy z folderu „Import z Wagtaila”, **cała redakcja w dj.
przepada**) – wyłącznie ręcznie, po kopii:

```bash
cd /opt/olimpiada
docker compose exec -T djcms python manage.py import_cms_bundle --from-api --dry-run   # raport bez zapisu
docker compose exec -T djcms python manage.py import_cms_bundle --from-api --replace
```

Zmieniając szablon w `backend/templates/cms/`, zmień też port w `djcms/templates/dj/` – wygląd
dwóch wersji nie synchronizuje się sam (DJ-01 § 13, ryzyko 3).

### 22.5. Kopie

Przed każdą migracją wdrożenie robi `djcms-db-pre-<stamp>.dump` w katalogu kopii (10 ostatnich);
polecenie odtworzenia wypisuje log kroku 4a.

Kopia nocna (`scripts/backup.sh`, § 1.2) przy `DJCMS_ENABLED=1` obejmuje bazę
(`djcms-db-<stamp>.dump.gpg`) i wolumen plików (`djcms-files-<stamp>.tar.gpg`) – zaszyfrowane,
wysyłane i sprzątane razem z kopią główną; conocny test odtwarzania sprawdza je razem z nią
(§ 1.4, § 43). Kopia plików wymaga **działającego** kontenera `djcms` – zatrzymany `djcms` w nocy daje
przebieg nieudany (kopia główna mimo to powstaje). Odtwarzanie: § 2.4.

```bash
ls -lh /opt/olimpiada-backups/djcms-*                         # paczki djcms z ostatnich 7 dni
grep -E '1b/5|2b/5|UWAGA' /var/log/olimpiada-backup.log | tail  # co zrobiła ostatnia noc
```

### 22.6. Wyłączenie i usunięcie

Wyłączenie (dane zostają – ponowne `DJCMS_ENABLE=1` wraca do tego samego stanu; sekrety bazy
i klucz zostają w `.env`, token API trzeba wtedy wygenerować od nowa – wdrożenie zrobi to samo):

```bash
cd /opt/olimpiada
docker compose stop djcms && docker compose rm -f djcms       # póki COMPOSE_* jeszcze są w .env
sed -i 's/^DJCMS_ENABLED=.*/DJCMS_ENABLED=0/' .env
sed -i '/^COMPOSE_FILE=docker-compose.yml:docker-compose.djcms.yml$/d; /^COMPOSE_PROFILES=djcms$/d' .env
sed -i '/^DJCMS_INTERNAL_TOKEN=/d' .env                        # brak tokenu = API wyłączone w web
bash scripts/proxy_config.sh update && docker compose up -d web
```

Od tej chwili konfiguracja proxy i compose'a jest ta sama co przed DJ-01, a wdrożenia nie wykonują
żadnego polecenia djcms. `COMPOSE_FILE`/`COMPOSE_PROFILES`, które operator zmienił ręcznie (np.
dopisany profil `monitoring`), popraw ręcznie zamiast drugiego `sed`.

Po wyłączeniu kopia nocna nie obejmuje już `dj.` (§ 1.2) – ostatnie paczki `djcms-*` to te
z nocy przed wyłączeniem (lokalnie 7 dni, poza serwerem 30 dni w `daily/`, miesięczne rok).

Usunięcie danych (po decyzji organizatora, po ostatniej kopii z § 22.5):

```bash
cd /opt/olimpiada
docker compose exec -T db psql -U olimpiada -d olimpiada -c 'DROP DATABASE olimpiada_djcms' -c 'DROP ROLE olimpiada_djcms'
docker volume rm olimpiada_djcms_media
sed -i '/^DJCMS_/d' .env                                       # po wyłączeniu wyżej
docker image ls 'olimpiada/djcms' -q | xargs -r docker rmi
```

### 22.7. Jak to jest zbudowane (dla utrzymującego skrypty)

- `scripts/render_caddyfile.sh` czyta `DJCMS_ENABLED` jak `PLATFORM_SUBDOMAINS` (środowisko > `.env`,
  `1|true|yes|on` / `''|0|false|no|off`, inna wartość = błąd). Przy obu włączonych odmowa
  `/internal/*` trafia do bloku głównego **raz**; `dj.` jako nazwa dosłowna wygrywa z `*.`.
- CSP `sandbox` dla `/media/*` poza PDF-em, a nie dla listy rozszerzeń z DJ-01 § 8.8: `*` w środku
  wzorca `path` Caddy'ego nie przechodzi przez `/`, więc `path /media/*.svg` nie pasował do żadnego
  pliku filera (`/media/filer_public/…/x.svg`) – sprawdzone na działającym caddy:2.8 w teście.
- Montaż mediów w nakładce, a nie w `docker-compose.yml`: wpis w pliku podstawowym zmieniałby
  konfigurację `proxy` na każdej instalacji (i odtwarzał proxy), także bez dj. Serwowanie mediów
  przez samego djcms odrzucone – `static.serve` przez gunicorna nie jest do produkcji, a WhiteNoise
  nie widzi plików wgranych po starcie procesu.
- `scripts/deploy.sh` czyta przełącznik z `.env` serwera raz, po kroku 4/8 (jedno `ssh … sed`, bez
  dockera); przy wyłączonym każde kolejne polecenie jest znak w znak dzisiejsze. Krok „dj.” stoi
  na samym końcu (DJ-01 § 8.10 przewidywał krok 6), żeby błąd wersji porównawczej nie zatrzymał
  kroków 6a–8/8 głównego serwisu.
- `--maintenance`: `djcms` jest zatrzymywany razem z `web/worker/beat` (inaczej kontrola „zero
  klientów bazy” by nie przeszła). Od DJ-02 trasy djcms są w blokach aplikacji, więc przerwę
  (planową i 502/503/504 z djcms) zasłania ta sama strona „Prace techniczne”; `dj.` tylko przekierowuje.
- Konfiguracja proxy (trasy djcms, tryb `DJCMS_PRIMARY`) jest w `caddy/Caddyfile` i trafia do
  działającego Caddy'ego przy **każdym** wdrożeniu (krok 4c/8, `caddy reload`) – § 23. Dawny krok
  „dj.” porównujący sumy i odtwarzający `proxy` (tylko przy `DJCMS_ENABLED=1`) został zastąpiony
  tym mechanizmem. Generator i przełącznik piszą plik **w miejscu** (`cat >`).

### 22.8. Serwis publiczny na django CMS: trasy, podgląd, przełącznik `DJCMS_PRIMARY` (DJ-02)

djcms odpowiada na **prawdziwych hostach konkursów** (domena główna, subdomeny platformy,
`EXTRA_DOMAINS`, konkursy pod prefiksem ścieżki). Która aplikacja podaje daną ścieżkę, rozstrzyga
Caddy (docs/tasks/DJ-02.md § 3); `web` nie widzi żadnego nowego hosta.

| Ścieżka (w każdym bloku aplikacji) | `DJCMS_PRIMARY=0` | `DJCMS_PRIMARY=1` |
|---|---|---|
| `/internal/*` | 404 | 404 |
| `/static/*` | pliki `web` | pliki `web` |
| `/djcms/media/*` | pliki redaktorów (CSP `sandbox` poza PDF, `nosniff`, `max-age=86400`) | to samo |
| `/djcms/*` (na domenie głównej także `/<prefiks>/djcms/*`) | djcms, `X-Djcms-Mode: preview` | djcms, `primary` |
| adresy aplikacji – `APP_RE` z `backend/djcms_contract/app_routes.env` (na domenie głównej także `APP_RE_PREFIXED`: `/<prefiks>/login/` …) | `web` | `web` |
| pozostałe (strony, `/robots.txt`, `/sitemap.xml`, `/favicon.ico`) | `web`; z ciasteczkiem `djcms_view=dj` – djcms (`preview`, noindex) | djcms (`primary`); z `djcms_view=wagtail` – `web` |
| `dj.<domena>/*` | 302 → `https://<domena>/djcms/preview/?next=<adres>` | 302 → `https://<domena><adres>` |

- `X-Djcms-Mode` ustawia wyłącznie Caddy (`request_header -X-Djcms-Mode` zdejmuje wartość od
  klienta z każdego żądania, `header_up` nadaje ją przy djcms); djcms ufa mu tylko od adresu
  `proxy` (`TRUSTED_PROXY_IPS` = `DJCMS_PROXY_IP`), w każdym innym przypadku przyjmuje `preview`.
- Odpowiedzi poza statykami mają `Vary: Cookie` (ta sama ścieżka – różna treść zależnie od
  ciasteczka `djcms_view`).
- Podgląd: ciasteczko `djcms_view` ustawia djcms (`/djcms/preview/` na hoście konkursu, formularz
  POST z CSRF, `HttpOnly`, `Secure`, `SameSite=Lax`, 8 h) – jest host-only, więc każdy host
  włącza się osobno; strona `/djcms/preview/` domeny głównej wymienia wszystkie konkursy.
  Ciasteczko nie jest zabezpieczeniem (treść publiczna); roboty go nie wysyłają.
- Nowy adres aplikacji w `web` = `manage.py djcms_routes --write` (CI pilnuje `--check`) i wdrożenie
  – generator wkleja wyrażenia do każdego bloku przy każdym wdrożeniu.

Przełącznik (na serwerze, `cd /opt/olimpiada`; **na produkcji wyłącznie po zgodzie organizatora**,
zwykle przez `scripts/djcms_cutover.sh` – zamrożenie Wagtaila, import, weryfikacja, `on`):

```bash
bash scripts/djcms_switch.sh status   # .env, plik wygenerowany, co widzi proxy, zamrożenie Wagtaila
bash scripts/djcms_switch.sh on       # strony publiczne z djcms (DJCMS_PRIMARY=1)
bash scripts/djcms_switch.sh off      # powrót do Wagtaila (~2 s), działa też przy leżącym djcms
bash scripts/djcms_switch.sh check    # sama kontrola dymna trybu z .env
```

`on`/`off`: plik kandydujący + `caddy validate` w kontenerze proxy (błąd = nic nie zmienione) →
`DJCMS_PRIMARY` w `.env` → render w miejscu + sprawdzenie, że proxy widzi tę treść → `caddy reload`
(bez restartu `web`/`djcms`, bez zrywania połączeń) → kontrola dymna przez `https://<host>` na
127.0.0.1 dla hostów z `sync_competitions --list-hosts` (`/` i `/<prefiks>/` z djcms albo z `web`,
`/login/` z `web`, `/static/css/app.css` 200, `/internal/tls-allowed` 404, `/robots.txt` przy `on`).
Porażka po `on` = automatyczny powrót do `DJCMS_PRIMARY=0` i kod 1. `off` nie wymaga zdrowego djcms
(hosty wtedy z `SITE_DOMAIN`/`EXTRA_DOMAINS`), a proxy ze starą treścią pliku odtwarza samo.
Wycofanie jest stratne: Wagtail pokazuje treść z chwili zamrożenia; edycję w `/cms/` odblokowuje
dopiero `docker compose exec -T web python manage.py cms_freeze off` (po decyzji).
Wdrożenie trybu nie zmienia: przy `DJCMS_PRIMARY=1` kończy się `djcms_switch.sh check`.

Rejestr witryn przy każdym wdrożeniu: `sync_competitions --import-missing` – witryna nowego
konkursu i treść dla **każdej** aktywnej witryny, która nie ma ani jednej strony (drzewo startowe
z eksportu tego konkursu). Witryn ze stronami wdrożenie nie rusza. Obraz djcms sprzed tej flagi
(np. `DJCMS_IMAGE` w starszej wersji) dostaje samo `sync_competitions` – wdrożenie sprawdza flagę
w `--help`.

Zachowanie przełącznika przy awariach: `on` dopisuje do `.env` `DJCMS_EVER_PRIMARY=<czas>` (raz,
przed zmianą trybu – znacznik „djcms był publiczny” dla `djcms_cutover.sh`); przerwanie `on` sygnałem
(Ctrl-C, zerwane ssh, `kill`) od zmiany `.env` do końca kontroli dymnej wraca do Wagtaila jak
porażka kontroli. Kontrola dymna traktuje błąd uścisku TLS / certyfikatu (curl 35, 60) jako
ostrzeżenie dla tej nazwy, a nie błąd tras – ale bez ani jednego sprawdzonego hosta nie przechodzi.
Przepustka prac technicznych idzie do curla konfiguracją na stdin (`-K -`), nie w argumentach
widocznych w `ps`. Wdrożenie z `.env` w innym trybie niż konfiguracja w działającym proxy
(przerwane przełączenie, ręczna zmiana `DJCMS_PRIMARY`) staje w kroku 4/8 (§ 23). Wdrożenie przy
`DJCMS_PRIMARY=1` porównuje też kontrakt tras na hoście (`backend/djcms_contract/app_routes.env`)
z obrazem `web` – rozjazd (np. `WEB_IMAGE` w innej wersji niż kod) to kod ≠ 0 z podpowiedzią `off`.

### 22.9. Przełączenie serwisu publicznego na django CMS (`scripts/djcms_cutover.sh`)

Jedno polecenie na serwerze robi całe przejście: kopia → zamrożenie edycji stron w Wagtailu →
końcowy import z Wagtaila → weryfikacja → przełącznik. **Na produkcji wyłącznie po zgodzie
organizatora** (DJ-02 § 12 p. 7). Treść djcms do chwili przełączenia jest jednorazowa – końcowy
import ją **zastępuje** (DJ-02 D8); od chwili przełączenia źródłem prawdy jest djcms.

Przed (dzień wcześniej):

1. Uprzedź redakcje: od chwili przełączenia strony w `/cms/` są tylko do odczytu; edycja w djcms
   (`/cms/` konkursu → „Edytuj w django CMS”, § 22.3). Zmiany zrobione w djcms **w czasie
   podglądu** zostaną nadpisane – chyba że konkurs pójdzie z `--skip <slug>` (jego treść djcms
   zostaje, bez importu).
2. Próba bez zmian (kilka minut – z testem odtwarzania ostatniej kopii):

   ```bash
   cd /opt/olimpiada
   bash scripts/djcms_cutover.sh --check                         # same kontrole, kod 0/1
   bash scripts/djcms_cutover.sh --dry-run [--skip fizyczna]      # kontrole + plan z dokładnymi poleceniami
   ```

   Kontrole (każda `ok`/`FAIL`, porażki zebrane w jednym przebiegu): `DJCMS_ENABLED=1`, proxy montuje
   katalog `caddy/` (`CADDY_CONFIG_DIR=./caddy`, § 23) i widzi bieżącą treść `caddy/Caddyfile`, `web` i `djcms` healthy, `cms_freeze status`
   odpowiada, `djcms_routes --check` w `web` i `backend/djcms_contract/app_routes.env` na hoście =
   kontrakt z obrazu `web`, brak aliasów językowych aktywnych konkursów (D12), API v2 i rejestr
   (`sync_competitions --dry-run`), `import_cms_bundle --all --replace --dry-run` (każda paczka
   pobrana i zaimportowana w wycofanej transakcji), wolne miejsce (≥ 2048 MB w katalogu instalacji
   i w `/opt/olimpiada-backups`, `DJCMS_CUTOVER_MIN_FREE_MB`), `backup_verify.sh` ostatniej kopii
   (`--no-backup-verify` pomija – szybka próba).

Przełączenie – **w `tmux`/`screen`** (albo `setsid`), nie wprost w sesji ssh: zerwane połączenie
wysyła SIGHUP i przerywa przebieg w środku (skrypt kończy się wtedy ramką `!!!` ze stanem, a
przerwany przełącznik wraca do Wagtaila – ale kopia, import i weryfikacja zostają do powtórzenia):

```bash
tmux new -s cutover            # po zerwaniu: tmux attach -t cutover
cd /opt/olimpiada
bash scripts/djcms_cutover.sh [--skip SLUG …]      # pyta: wpisz PRZEŁĄCZ; bez terminala: --yes
# bez tmux: setsid -w bash scripts/djcms_cutover.sh --yes [--skip …] </dev/null   (dziennik – niżej)
```

| Krok | Co | Błąd = |
|---|---|---|
| 0 | kontrole jak `--check` (bez testu odtwarzania) | nic nie zmienione |
| 1/7 | `scripts/backup.sh` (baza główna, baza i pliki djcms) + `scripts/backup_verify.sh` **tej** kopii | nic w serwisie nie zmienione |
| 2/7 | `cms_freeze on --message "Edycja treści przeniesiona do django CMS" --wait` (`--wait`: 12 s, aż zamrożenie zobaczą wszystkie workery `web` – zapis strony tuż przed nim nie minie importu) | stan zamrożenia niepewny – `djcms_switch.sh status` |
| 3/7 | `sync_competitions` (djcms) | Wagtail zamrożony, publicznie dalej Wagtail |
| 4/7 | `import_cms_bundle --from-api --all --replace [--skip …]` – każdy konkurs we własnej transakcji | jw.; konkursy z błędem mają poprzednią treść djcms |
| 5/7 | `verify_cutover` – tabela per konkurs (strony djcms/paczka, adresy 200, przekierowania) | jw.; porażka konkursu z `--skip` to tylko ostrzeżenie (liczba stron z definicji inna) |
| 6/7 | `DJCMS_CUTOVER_DONE=<czas>` w `.env` (PRZED przełącznikiem – przerwanie po nim nie gubi znacznika), potem `bash scripts/djcms_switch.sh on` (§ 22.8) | przełącznik sam wraca do `DJCMS_PRIMARY=0`; Wagtail zamrożony; ponowienie samego przełączenia: `djcms_switch.sh on` (pełny przebieg – tylko z `--force-reimport`) |
| 7/7 | podsumowanie | – |

Przy każdym błędzie skrypt kończy się kodem ≠ 0 i ramką `!!!` z opisem stanu i dwiema drogami
dalej. Strony publiczne **nigdy** nie zostają w stanie pośrednim: do kroku 6 podaje je Wagtail.
Zamrożenia skrypt sam **nie** zdejmuje (decyzja operatora, DJ-02 § 10.1 p. 5):

- poprawka i ponowienie – bezpieczne (zamrożenie idempotentne, `--replace` daje ten sam stan):
  `bash scripts/djcms_cutover.sh [--skip …]`,
- rezygnacja – `bash scripts/djcms_cutover.sh --rollback --unfreeze` (edycja w `/cms/` znów otwarta).

Ponowne uruchomienie po udanym przełączeniu (`DJCMS_PRIMARY=1`) nic nie robi (kod 0) – import
skasowałby redakcję djcms – **o ile Wagtail jest zamrożony**: `DJCMS_PRIMARY=1` przy otwartej edycji
w `/cms/` (np. po ręcznym `djcms_switch.sh on`) to kod 1 z poleceniem `cms_freeze on` (skrypt nie
zamraża sam). Pełny przebieg odmawia bez `--force-reimport` także wtedy, gdy w `.env` jest
`DJCMS_EVER_PRIMARY` – ślad po `djcms_switch.sh on` wywołanym ręcznie, poza tym skryptem.
Dziennik całego przebiegu: `/var/log/olimpiada-djcms-cutover-<data>.log` (`DJCMS_CUTOVER_LOG_DIR`).

Jedna blokada zmian serwisu publicznego – `caddy/.lock` (katalog stanu, § 23): biorą ją ten skrypt,
`djcms_switch.sh`, `proxy_config.sh` i **wdrożenie** (od kroku 2/8 do końca). Przełączenie w trakcie
wdrożenia (albo wdrożenie w trakcie przełączenia) odmawia od razu (`--rollback` i `djcms_switch.sh
off` czekają do 2 min); przełącznik wołany przez ten skrypt dziedziczy blokadę.

Po przełączeniu: `bash scripts/djcms_switch.sh status`, w przeglądarce kilka stron każdego konkursu,
`/robots.txt`, `/sitemap.xml`, logowanie i panel (`/login/`, `/me/`, `/coordinator/`). Porównanie
z Wagtailem: `/djcms/preview/` na hoście konkursu (ciasteczko `djcms_view=wagtail`).

W czasie zamrożenia: konkurs założony po przełączeniu dostaje w Wagtailu strony startowe (zamrożone,
bez edycji), a djcms buduje jego drzewo startowe sam, kilka sekund po pierwszej wizycie na jego
adresie – stron-danych (warsztaty, partnerzy) taki konkurs nie ma do DJ-03. Strony-dane – jedyny
wyjątek od zamrożenia – edytuje się i publikuje w `/cms/` dalej, ale nie zdejmuje z publikacji
(dla aplikacji to ich usunięcie), a
`publish_scheduled` platforma nie uruchamia – nie uruchamiaj go ręcznie, dopóki Wagtail jest zamrożony.

### 22.10. Wycofanie (powrót do Wagtaila)

```bash
cd /opt/olimpiada
bash scripts/djcms_cutover.sh --rollback              # = djcms_switch.sh off (~2 s), Wagtail zostaje zamrożony
bash scripts/djcms_cutover.sh --rollback --unfreeze   # dodatkowo cms_freeze off – dopiero po decyzji
```

`--rollback` nie wymaga zdrowego djcms (to droga ratunkowa – przełącznik sam odtwarza proxy ze starą
treścią pliku), niczego nie importuje i nie kasuje. Woła `djcms_switch.sh off` **zawsze** (przy
`DJCMS_ENABLED=1`), także gdy `.env` mówi już `DJCMS_PRIMARY=0` – po przerwanym przełączeniu `.env`,
`caddy/Caddyfile` i konfiguracja załadowana w proxy mogą się różnić, a `off` jest idempotentne. **Wycofanie jest stratne**: Wagtail pokazuje
treść z chwili zamrożenia, a zmiany zrobione w djcms po przełączeniu do Wagtaila **nie wracają**
(D8). Dopóki Wagtail jest zamrożony, redakcja nie ma gdzie poprawiać stron publicznych – odmrażaj
wyłącznie, gdy powrót ma potrwać dłużej.

Ponowne przejście na djcms po wycofaniu:

- **bez utraty zmian z djcms** (zwykła droga – treść djcms jest ta sama, co przed `off`):
  `bash scripts/djcms_switch.sh on`,
- **od nowa z Wagtaila** (np. redakcja pracowała w odmrożonym `/cms/`): `bash scripts/djcms_cutover.sh
  --force-reimport [--skip SLUG …]` – bez `--force-reimport` skrypt odmawia, bo w `.env` jest
  `DJCMS_CUTOVER_DONE` (albo `DJCMS_EVER_PRIMARY`) i ponowny import skasowałby redakcję djcms.

Monitoring trybu (zalecane po przełączeniu): w Uptime Kuma monitor HTTP(s) na `https://<domena>/`,
który sprawdza **nagłówek odpowiedzi** `X-Djcms-Mode: primary` (monitor „HTTP(s) – Keyword” czyta
treść, nie nagłówki – najprościej monitor typu „Push” zasilany z crona sondą
`curl -sI https://<domena>/ | grep -qi '^x-djcms-mode: primary'`). Brak nagłówka przy
`DJCMS_PRIMARY=1` znaczy, że djcms przestał ufać proxy (np. proxy straciło stały adres w sieci
`internal` z nakładki docker-compose.djcms.yml) i podaje strony jak w podglądzie – z `noindex`.
Znane ograniczenie: ciasteczka djcms (`djcms_view`, sesja) nie mają prefiksu `__Host-` – środowisko
deweloperskie działa po HTTP, a prefiks wymaga `Secure`.

## 23. Konfiguracja proxy: `caddy reload` przy każdym wdrożeniu (`scripts/proxy_config.sh`)

### 23.1. Błąd, który to naprawia

Krok 2/8 `scripts/deploy.sh` kasuje katalog `deploy/` na serwerze i rozpakowuje go od nowa. Proxy
montowało wygenerowany plik `deploy/Caddyfile.generated` jako **pojedynczy plik** – bind mount
trzyma i-węzeł z chwili startu kontenera, więc po wdrożeniu Caddy widział skasowaną, **starą**
treść. `docker compose up -d` w kroku 4b odtwarza kontener wyłącznie przy zmianie jego
konfiguracji compose'a (obraz, montaże, środowisko), a nie treści pliku – nowe nagłówki, trasy
i domeny nie docierały na produkcję aż do ręcznego `docker compose up -d --force-recreate proxy`.
Na gałęzi djcms naprawione było to tylko przy `DJCMS_ENABLED=1` (porównanie sum i odtworzenie).

### 23.2. Jak jest teraz

| Element | Stan |
|---|---|
| Plik konfiguracji | `/opt/olimpiada/caddy/Caddyfile` – składany z `deploy/Caddyfile` i `.env` (`EXTRA_DOMAINS`, `PLATFORM_SUBDOMAINS`, `DJCMS_*`) przez `scripts/render_caddyfile.sh` |
| Montaż w `proxy` | **katalog** `${CADDY_CONFIG_DIR:-./deploy}` → `/etc/caddy` (tylko do odczytu); serwer ma w `.env` `CADDY_CONFIG_DIR=./caddy`, środowisko deweloperskie montuje `deploy/` z plikiem źródłowym |
| Krok 2/8 | omija `caddy/` (jak `maintenance/`, `secrets/`, `.env`) – katalog, który montuje działający kontener, nigdy nie znika |
| Krok 4/8 | `bash scripts/proxy_config.sh render`: plik obok (`caddy/Caddyfile.next`) → `caddy validate` w działającym proxy → dopiero wtedy zapis do `caddy/Caddyfile` (w miejscu). Odrzucony = wdrożenie staje **przed** budowaniem i przed stroną prac technicznych; plik i proxy bez zmian |
| Krok 4c/8 | `bash scripts/proxy_config.sh apply` po starcie usług: kontener widzi ten sam plik → `caddy reload` (bez restartu, bez zrywania połączeń; niezmieniona konfiguracja = no-op). Kontener nie działa albo widzi inną treść → `up -d --force-recreate --no-deps proxy` (kilka sekund bez HTTPS) i ponowne sprawdzenie sumy |
| Punkty powrotu | pierwszy `render` na serwerze zaczyna od kopii tego, co widzi działające proxy (katalog `caddy/` montowany po zmianie `.env` nigdy nie jest pusty); każda nowa treść zostawia poprzednią w `caddy/Caddyfile.prev`. Reload odrzucony albo Caddy niewstający po odtworzeniu → `caddy/Caddyfile` wraca do `.prev` (przy odtworzeniu proxy startuje z niej ponownie), kod 1 |

Rozważone warianty: (a) przy każdym wdrożeniu porównywać sumę pliku z tym, co widzi kontener,
i przy różnicy odtwarzać `proxy` – proste, ale **każda** zmiana konfiguracji to kilka sekund bez
HTTPS na wszystkich domenach (zerwane wgrywania, połączenia odrzucone jeszcze przed stroną prac
technicznych); (b) montaż katalogu, który krok 2/8 omija, i `caddy reload` – bez przerwy.
Wybrane (b), z (a) jako drogą awaryjną w 4c/8. Sam montaż **katalogu** `deploy/` niczego by nie
naprawił: krok 2/8 kasuje także ten katalog, a bind mount katalogu też trzyma stary i-węzeł –
dlatego konfiguracja mieszka w katalogu stanu poza kodem.

Kolejność z `--maintenance` (§ 20.3) się nie zmienia: walidacja w 4/8 jest przed włączeniem strony
(odrzucona konfiguracja = strona w ogóle nie jest włączana), `caddy reload` w 4c/8 jest po starcie
usług i **przed** kontrolą z przepustką (5a), więc `https://<domena>/healthz/` przechodzi już przez
nową konfigurację. Błąd reloadu po włączeniu strony zostawia ją włączoną z komunikatem pułapki –
jak każdy inny błąd po 4/8.

### 23.3. Polecenia (na serwerze, `cd /opt/olimpiada`)

```bash
bash scripts/proxy_config.sh status   # CADDY_CONFIG_DIR, czy plik zgadza się z .env, co widzi kontener
bash scripts/proxy_config.sh update   # po zmianie EXTRA_DOMAINS / PLATFORM_SUBDOMAINS w .env: render + reload
bash scripts/proxy_config.sh render   # sam render z walidacją (bez przeładowania)
bash scripts/proxy_config.sh apply    # samo przeładowanie (albo odtworzenie kontenera, gdy trzeba)
```

- Generator czyta **wyłącznie** `.env` – zmienna z powłoki operatora nie wygrywa z plikiem.
- `scripts/djcms_switch.sh on|off` zmienia ten sam plik; blokadę `caddy/.lock` biorą `proxy_config.sh`,
  `djcms_switch.sh`, `djcms_cutover.sh` i wdrożenie – to ostatnie od kroku 2/8 do końca (sesja ssh
  w tle; `proxy_config.sh` w krokach wdrożenia dziedziczy ją przez `OLIMPIADA_PROXY_LOCK=held`).
  Wdrożenie czeka na cudzą zmianę do 2 min, potem odmawia – zanim cokolwiek skasuje (§ 22.9).
- Przy `DJCMS_ENABLED=1` `render` porównuje tryb z `.env` (`DJCMS_PRIMARY`) z trybem konfiguracji
  w **działającym** proxy (`header_up X-Djcms-Mode …`): różne = przerwane przełączenie albo ręczna
  zmiana `.env` – odmowa (kod 1, nic nie zapisane) z poleceniem `djcms_switch.sh on|off`. Tryb
  zmienia wyłącznie przełącznik (kontrola dymna, powrót przy porażce), nigdy wdrożenie.
- `caddy validate` idzie w obrazie i środowisku **działającego** kontenera. Gdy obraz proxy
  z `docker compose config` różni się od obrazu działającego kontenera (wydanie podbija `caddy`,
  DEP-02), walidacja idzie w jednorazowym kontenerze **nowego** obrazu
  (`docker run --rm --network none --env-file <zmienne proxy z docker compose config>
  -v caddy/Caddyfile.next:/etc/caddy/Caddyfile:ro <nowy obraz> caddy validate …`; brakujący obraz
  `docker run` pobierze) – stary Caddy odrzuciłby składnię nowego (`tls force_automate`). Nie
  `docker compose run proxy`: proxy ma w sieciach compose'a stałe `ipv4_address`, zajęte przez
  działające proxy („Address already in use” – przerwane wdrożenie v0.48.5). Komunikat rozróżnia
  „walidacja nie wystartowała” (kod 125–127 Dockera: obraz, sieć, uruchomienie – błąd Dockera nad
  komunikatem) od „caddy validate odrzucił nową konfigurację” (błąd Caddy'ego nad komunikatem);
  w obu przypadkach plik i proxy zostają bez zmian. Wydanie, które dokłada wyłącznie
  zmienną środowiskową proxy, dalej sprawdza plik w starym środowisku; taki kontener i tak jest
  odtwarzany w 4b, a ewentualny błąd pokaże `docker compose logs proxy` i krok 5/8.
- Nie edytuj `caddy/Caddyfile` ręcznie – kolejne wdrożenie złoży go od nowa z `deploy/Caddyfile`
  i `.env`. Zmiana konfiguracji = zmiana `deploy/Caddyfile` w repozytorium albo `.env`.

### 23.4. Pierwsze wdrożenie tej wersji

Nic ręcznie. Krok 4/8 usuwa z `.env` dawny wpis `CADDYFILE_PATH=./deploy/Caddyfile.generated`
(z jego dwulinijkowym komentarzem) i dopisuje `CADDY_CONFIG_DIR=./caddy`; `render` kopiuje do
`caddy/Caddyfile` konfigurację, którą widzi stary kontener (punkt powrotu), a walidacja nowej idzie
jeszcze w starym kontenerze. W 4b `up -d` **jednorazowo** odtwarza `proxy` (zmienił się montaż –
kilka sekund bez HTTPS, po tym, jak `web` jest healthy), a 4c/8 kończy się `caddy reload` bez
zmian. Gdyby nowy Caddy nie wstał, 4c/8 wraca do skopiowanej konfiguracji i odtwarza proxy z niej.
`CADDYFILE_PATH` wpisany ręcznie z inną wartością (własny plik proxy) zatrzymuje wdrożenie przed
budowaniem – przenieś zmiany do `deploy/Caddyfile` i usuń tę linijkę. Sprawdzenie po wdrożeniu:

```bash
cd /opt/olimpiada
bash scripts/proxy_config.sh status   # „zgodny”, „kontener proxy: widzi caddy/Caddyfile”
docker compose config proxy | grep -A3 'target: /etc/caddy'   # source: /opt/olimpiada/caddy
```

Testy: `scripts/tests/proxy_config_test.sh` (skrypt na atrapie dockera) i
`scripts/tests/deploy_djcms_test.sh` część 10 (całe wdrożenie na atrapach ssh/dockera: zmiana
`deploy/Caddyfile` dochodzi do proxy przez reload, stary montaż, migracja `.env`, odrzucona
walidacja i odrzucony reload – także z `--maintenance`).

---

## 24. Utwardzenie infrastruktury po audycie bezpieczeństwa (v0.38.3, 1.10.2026)

Pakiet „infrastruktura” audytu: sieci compose'a, Redis, ClamAV, MinIO, blok S3 w Caddym, obrazy
usług i workflow wdrożenia. Każda zmiana jest zgodna wstecz z działającym serwerem – wdrożenie
robi wszystko samo (§ 24.7), a ręcznie zostaje tylko konfiguracja GitHuba i kontrole po wdrożeniu.
Wiersze checklisty: `docs/SECURITY_CHECKLIST.md` 2.4, 2.9, 5.8–5.10, 9.2, 9.5–9.8, 11.4.

### 24.1. Sieci compose'a

Stan od 10.10.2026 (audyt bezpieczeństwa, S20 – § 54): `TRUSTED_PROXY_IPS` to już nie podsieci,
tylko dwa stałe adresy `proxy`, a `mynetworks` Postfiksa – wyłącznie sieć `mail` (plus podsieć
GlitchTipa `errors_egress` z jednym nadawcą, § 44). Sieci LiveKitu i GlitchTipa (§ 36, § 44) – 172.30.5–9.

| Sieć | Podsieć | `internal` | Członkowie | Zaufanie |
|------|---------|------------|------------|----------|
| `edge` | 172.30.1.0/24 | nie | proxy (**172.30.1.250**), web, monitor, uptime | `TRUSTED_PROXY_IPS`: tylko 172.30.1.250/32 |
| `internal` | 172.30.2.0/24 | tak | proxy (**172.30.2.250**), web, worker, beat, db, minio, minio-init, clamav, monitor, djcms | `TRUSTED_PROXY_IPS` (web i djcms): tylko 172.30.2.250/32 |
| `cache` | 172.30.3.0/24 | tak | **redis**, web, worker, beat | – |
| `clamav_egress` | 172.30.4.0/24 | nie | **clamav** | – |
| `mail` | 172.30.10.0/24 (`MAIL_SUBNET`) | tak | **mail**, web, worker, beat, notebook-worker, uptime | `mynetworks` Postfiksa (cała podsieć) |
| `mail_egress` | 172.30.11.0/24 | nie | **mail** (wyjście do MX-ów, port 25 – § 49.9) | – |
| `meet` | 172.30.12.0/24 | tak | proxy (+ `jitsi-web` z osobnego projektu, sieć `<projekt>_meet`) | – |

- Redis wyszedł z `internal`: był tam osiągalny dla każdej usługi (minio, clamav, poczta, djcms,
  monitor), a jest i cache'em z serializacją `pickle` (zapis = wykonanie kodu przy odczycie), i brokerem
  Celery (zapis = zadanie w kolejce workera). Teraz sięgają go wyłącznie jego klienci.
- `clamav_egress` istnieje po to, żeby `freshclam` miał wyjście do internetu (§ 24.3). Nie `edge`,
  bo `edge` jest na liście zaufanych proxy aplikacji i klientów relaya poczty.
- Obu nowych sieci **nie** dopisujemy do `TRUSTED_PROXY_IPS` (`.env`) – proxy w nich nie stoi.
- Projekty testowe obok deweloperskiego przesuwają podsieci: `docker-compose.e2e-djcms.yml`
  (172.31.1–4.0/24, zmienne `E2E_*_SUBNET`) i `scripts/tests/maintenance_pg18_rehearsal.sh`
  (172.30.81–84.0/24, `REHEARSAL_SUBNET_*`). Docker nie założy dwóch sieci na tej samej podsieci.
- Pilnuje tego `scripts/tests/compose_profiles_test.sh` (przypadki 10a–10c, 12–17).

### 24.2. Redis z hasłem

`REDIS_PASSWORD` w `.env` (wyłącznie `[A-Za-z0-9]`, ≥ 16 znaków – wklejane do adresu bez kodowania).
`docker-compose.yml` przekazuje je Redisowi jako `--requirepass` i dokleja `:<hasło>@` do `REDIS_URL`
i `CELERY_BROKER_URL` – **tylko wtedy, gdy jest niepuste**: pusta wartość (albo brak linijki) daje
Redisa bez hasła i adresy co do znaku sprzed zmiany, więc serwer z dawnym `.env` wstaje bez zmian.
Hasło generuje `scripts/deploy.sh` (nowa instalacja – krok 3/8, istniejąca – krok 4/8, raz; wartości
istniejącej nie rusza, wartość spoza `[A-Za-z0-9]` zatrzymuje wdrożenie przed budowaniem).

Healthcheck uwierzytelnia się (`REDISCLI_AUTH`) i sprawdza odpowiedź `PONG` – samo `redis-cli ping`
kończy się kodem 0 także przy `NOAUTH`, więc dawny healthcheck nie odróżniał „działa” od „odmawia”.

Serializator cache'a zostaje `pickle` – audyt pokazał, że cache przechowuje obiekty modeli,
renditions Wagtaila, odpowiedzi HTTP, `bytes`, `Decimal`/`datetime` i słowniki z kluczami `int`, których
`JSONSerializer` nie przeniesie (lista z miejscami: komentarz przy `CACHES` w
`backend/config/settings/base.py`). Ochroną przed wstrzyknięciem `pickle` jest więc to, kto może
pisać do Redisa: hasło i sieć `cache`.

Zmiana hasła (rotacja): nowa wartość w `.env`, potem `docker compose up -d redis web worker beat`
(wszystkie cztery naraz – kto zostanie ze starym adresem, dostaje `NOAUTH`). Cache startuje pusty
(strony publiczne chwilę idą bez bufora); zadania Celery czekające w kolejce zostają – leżą
w wolumenie `redis_data`, nie w haśle.

Sprawdzenie na serwerze:

```bash
cd /opt/olimpiada
docker compose ps redis                                   # (healthy)
docker compose exec redis redis-cli ping                  # NOAUTH Authentication required.
docker compose exec -T web python manage.py shell -c "from django.core.cache import cache; cache.set('audyt', 1, 5); print(cache.get('audyt'))"   # 1
docker compose ps worker beat                             # worker (healthy): jego healthcheck to `celery inspect ping` przez broker z hasłem
```

### 24.3. ClamAV: aktualizacje sygnatur

Do v0.38.3 `clamav` stał wyłącznie w `internal` (`internal: true`, bez wyjścia na świat), więc
`freshclam` od startu kontenera nie dosięgał mirrorów – na produkcji 1.10.2026 baza miała 25 dni.
Teraz kontener jest też w `clamav_egress` (§ 24.1) i ma `no-new-privileges` (entrypoint `/init` obrazu
`clamav/clamav:1.4` biegnie jako root i niczego nie uruchamia z bitem setuid; `freshclam --user=clamav`
i clamd zrzucają uprawnienia same – sprawdzone 1.10.2026 na tym obrazie: freshclam i clamd działają
jako nie-root, `NoNewPrivs: 1`, `clamdcheck.sh` → „Clamd is up”, freshclam połączył się z mirrorem
i zgłosił nowszą bazę `daily`). Po wdrożeniu:

```bash
docker compose logs clamav --since 2h | grep -iE 'daily|updated|up-to-date|fail|connect'   # bez „Can't connect”
docker compose exec clamav sh -c 'sigtool --info /var/lib/clamav/daily.c[lv]d | grep -E "Build time|Version"'
```

`freshclam` sprawdza aktualizacje raz na dobę (`FRESHCLAM_CHECKS=1` – domyślna wartość obrazu).
Pierwsze sprawdzenie idzie zaraz po starcie kontenera, więc kilkudziesięciomegabajtowe pobranie
zaległej bazy `daily` i przeładowanie clamd (chwilowo ~2 GB pamięci – limit `3g`) zdarzy się
w trakcie wdrożenia.

### 24.4. MinIO: bez listowania `public-media`, typ pliku z rozszerzenia

**Polityka anonimowa.** `mc anonymous set download` (do v0.38.3) daje `s3:GetObject` **i**
`s3:ListBucket` – `https://<domena>:9000/public-media/` zwracało każdemu XML z listą wszystkich
obiektów (także dokumentów, do których strona nigdzie nie linkuje). Teraz `minio-init` ustawia
`deploy/minio/policy-anonymous-public-media.json` (`mc anonymous set-json`): wyłącznie
`s3:GetObject` na `public-media/*`. `set-json` zastępuje politykę w całości, `minio-init` biegnie przy
każdym wdrożeniu (krok 4b wymienia go z nazwy), więc nic ręcznie. Sprawdzone 1.10.2026 na tym
samym obrazie MinIO i `mc`: po zmianie anonimowy GET obiektu działa, listowanie – „Access Denied”.

```bash
curl -s -o /dev/null -w '%{http_code}\n' https://olimpiadakwantowa.pl:9000/public-media/      # 403 (było 200 z listą)
curl -s -o /dev/null -w '%{http_code}\n' "https://olimpiadakwantowa.pl:9000/public-media/<ścieżka obrazu ze strony>"   # 200
```

**Typ pliku.** Media zapisywane przez django-storages (alias `default` – obrazy i dokumenty Wagtaila
w `public-media`; `private_media` – treści zadań) dostają `Content-Type` z rozszerzenia nazwy,
a nie z nagłówka przeglądarki, i `Content-Disposition: attachment` dla wszystkiego poza obrazem,
filmem, dźwiękiem i PDF-em (SVG też `attachment`) – `backend/apps/core/storage.py`. Dotyczy plików
wgranych **po** wdrożeniu. Obiekty starsze mają typ, jaki podała wtedy przeglądarka; przed skryptem
w nich chroni już CSP `sandbox` z bloku S3 (§ 24.5), ale warto je przejrzeć. Lista obiektów
`public-media` z typem innym niż obraz/film/dźwięk/PDF (**tylko odczyt**; `run --no-deps` zakłada
jednorazowy kontener `mc`, nie dotyka działających usług):

```bash
cd /opt/olimpiada
docker compose run --rm --no-deps -T --entrypoint sh minio-init -c \
  'mc alias set local http://minio:9000 "$MINIO_ROOT_USER" "$MINIO_ROOT_PASSWORD" >/dev/null && mc stat --recursive --json local/public-media' \
  | grep -oE '"name":"[^"]*"|"Content-Type":"[^"]*"' | paste - - \
  | grep -vE '"Content-Type":"(image/(png|jpeg|gif|webp|avif|x-icon|vnd\.microsoft\.icon)|video/[^"]*|audio/[^"]*|application/pdf)"'
# Najgroźniejsze z nich (aktywna treść): dopisz na końcu  | grep -iE 'html|svg|xml|javascript'
```

Wynik to pary `"name":"public-media/<klucz>"  "Content-Type":"<typ>"`. Zwykłe dokumenty (`.docx`,
`.xlsx`) z poprawnym typem są niegroźne. Obiekt z typem aktywnym, który nie pasuje do rozszerzenia,
zgłoś przed zmianą – poprawka to ponowne wgranie pliku w `/cms/` albo, po uzgodnieniu,
`mc cp --attr "Content-Type=<typ>;Content-Disposition=attachment" local/public-media/<klucz> local/public-media/<klucz>`
(kopia w miejscu z nowymi metadanymi; poza tym poleceniem nic tu nie zmienia danych).

### 24.5. Blok S3 w Caddym (`{$S3_PUBLIC_ADDRESS}`)

Produkcja ma S3 pod **`olimpiadakwantowa.pl:9000`** (brak rekordu DNS `s3.`), czyli pod tą samą
nazwą co serwis – a ciasteczka nie rozróżniają portów. Dlatego blok (`deploy/Caddyfile`):

- odpowiada **404** na `/minio/*` (API administracyjne, metryki v2/v3/prometheus, KMS, kworum
  `/minio/health/cluster`) – poza `/minio/health/live` i `/minio/health/ready`, które sprawdza
  monitor nr 4 (`deploy/monitoring/README.md`; na produkcji adres
  `https://olimpiadakwantowa.pl:9000/minio/health/live`). Nazwa bucketu `minio` jest w MinIO
  zarezerwowana, więc żaden obiekt nie leży pod tym prefiksem;
- dokłada `X-Content-Type-Options: nosniff`, `Strict-Transport-Security: max-age=31536000` (MinIO
  wysyła własne z `includeSubDomains` – zastąpione) i `Content-Security-Policy: default-src 'none';
  img-src 'self' data:; media-src 'self'; style-src 'unsafe-inline'; sandbox` dla wszystkiego poza
  PDF-em (wbudowane przeglądarki PDF nie działają pod `sandbox`) – z `defer`, czyli po nagłówkach
  MinIO, każdy dokładnie raz;
- nie rusza ścieżek bucketów, zapytań (podpis, `uploadId`, `partNumber`), `Range`, CORS ani `ETag`.

```bash
curl -s -o /dev/null -w '%{http_code}\n' https://olimpiadakwantowa.pl:9000/minio/admin/v3/info     # 404
curl -s -o /dev/null -w '%{http_code}\n' https://olimpiadakwantowa.pl:9000/minio/health/live       # 200
curl -sI "https://olimpiadakwantowa.pl:9000/public-media/<ścieżka obrazu>" | grep -iE 'content-security|nosniff|strict-transport'
```

Testy: `scripts/tests/render_caddyfile_test.sh` § 25 (treść bloku we wszystkich wariantach
generatora) i `scripts/tests/s3_proxy_test.sh` (żywy Caddy z atrapą MinIO: 25 żądań, w tym warianty
`/MINIO/`, `%2F`, `//`, `/./` i `Range` → 206).

### 24.6. Wdrożenie: świeże obrazy i przypięty klucz hosta

- Krok 4/8 wykonuje `docker compose pull --ignore-buildable --quiet` (po zbudowaniu `web`, przed
  stroną prac technicznych): caddy, postgres, redis, minio, mc, clamav, postfix i – przy profilu –
  pozostałe obrazy bez `build:`. Dotąd obrazy cudze nie były nigdy pobierane ponownie: tag pływający
  (`caddy:2.8`, `redis:7-alpine`, `clamav/clamav:1.4`, `postgres:18-alpine`) stał na łatce z dnia
  instalacji. Niedostępny rejestr = ostrzeżenie „UWAGA: nie udało się pobrać obrazów…”, a wdrożenie
  idzie dalej na obrazach z serwera. `--ignore-buildable` wymaga Compose ≥ 2.x z tą flagą – sprawdzenie
  (tylko odczyt): `docker compose pull --help | grep ignore-buildable`; bez niej pobranie kończy się
  tym samym ostrzeżeniem przy każdym wdrożeniu.
- Gdy pobranie zbiorcze się nie uda, krok pobiera **każdą usługę osobno** (`docker compose config
  --services`, potem `pull --ignore-buildable --quiet <usługa>`), a ostrzeżenie wymienia tylko te,
  których obrazu rejestr odmówił. Powód: `docker compose pull` przerywa całe pobieranie na pierwszej
  odmowie. Tak było przy wdrożeniu v0.38.3 (2.10.2026): `minio/minio` nie jest już do pobrania
  z Docker Hub („repository does not exist”), więc nie odświeżył się żaden obraz. Ostrzeżenie
  „…(minio)” było potem **stanem oczekiwanym** aż do zastąpienia obrazu serwera (następny punkt
  po `minio/mc`).
- To samo spotkało `minio/mc` (wdrożenie v0.51.0, 19.10.2026: „pull access denied for minio/mc,
  repository does not exist”; quay.io/minio/mc wymaga logowania, dl.min.io zwraca 410). Klient mc
  – usługa `minio-init`, lustro kubełków w `scripts/backup.sh` (krok 2/5) i `scripts/restore.sh` –
  pochodzi od tej wersji z `bitnamilegacy/minio-client:2025.4.16@sha256:8a86e441…` (pełny digest
  w `docker-compose.yml`): zamrożone wydanie Bitnami z **tym samym** `mc` (commit b00526b,
  2025-04-16T18-13-26Z), więc składnia `mc mirror`/`mc admin` bez zmian. Obraz biegnie domyślnie
  jako uid 1001, dlatego `backup.sh` i `restore.sh` uruchamiają go z `--user 0:0` (katalog lustra
  należy do roota). Bitnami nie wydaje już łatek tego obrazu – to most do czasu zastąpienia MinIO.
  **Krok operatora przed pierwszą nocną kopią po wdrożeniu tej wersji** (nocna kopia sama obrazu nie
  pobiera, a `docker run` bez obrazu w cache pobrałby go dopiero w trakcie – albo nie, przy kłopocie
  z rejestrem): `docker pull
  bitnamilegacy/minio-client:2025.4.16@sha256:8a86e441decf053093c5977d49290298295f850c7843652f93e970ab15871dd1`.
  Krok 4/8 wdrożenia pobiera go zresztą sam (usługa `minio-init`), więc wystarczy sprawdzić
  `docker image ls bitnamilegacy/minio-client`; ostrzeżenie kroku 4/8 wymienia odtąd znowu tylko
  `(minio)`, bez `minio-init`.
- **Serwer MinIO** (usługa `minio`, wolumen `minio_data` z pracami uczestników) do v0.51.1 wskazywał
  `minio/minio:RELEASE.2025-04-22T22-12-26Z`, którego nie da się pobrać (wdrożenie v0.51.1,
  19.10.2026: „pull access denied for minio/minio, repository does not exist”) – produkcja działała
  wyłącznie z obrazu w cache, więc nowy serwer, odtwarzanie po awarii albo `docker image prune -a`
  nie postawiłyby MinIO. Od następnej wersji: `bitnamilegacy/minio:2025.4.22@sha256:50cec18a…`
  (pełny digest w `docker-compose.yml`) – zamrożone wydanie Bitnami z serwerem z **tego samego**
  commitu (0d7408f, Go 1.24.2; Bitnami buduje ze źródeł, stąd `minio --version` →
  `DEVELOPMENT.2025-04-22T22-12-26Z`). Wolumen zostaje bez migracji: compose pomija skrypty Bitnami
  (`entrypoint: ["minio"]`, `server /data`, jak dotąd), a `user: "0:0"` odpowiada dawnemu obrazowi,
  który biegł jako root – pliki na `minio_data` należą do roota (Bitnami domyślnie: uid 1001 i dane
  w `/bitnami/minio/data`). Zmienne `MINIO_ROOT_*` i healthcheck `mc ready local` bez zmian
  (`mc` jest w obrazie; `MC_CONFIG_DIR=/tmp/.mc` jak w dawnym). Sprawdzone 19.10.2026 na kopii
  danych w obie strony (stary obraz → nowy → stary): obiekty, konta serwisowe, polityki kont
  i polityka anonimowa `public-media` (GET 200, listowanie 403, `submissions` 403) bez zmian.
  Obraz deklaruje też `VOLUME /bitnami/minio/data` i `/certs` – Compose zakłada na nie dwa puste
  wolumeny anonimowe (serwer ich nie używa; po `docker compose rm minio` zostają jako wiszące,
  `docker volume prune` je sprząta). Bitnami nie wydaje już łatek – to most do czasu zastąpienia
  MinIO.
  **Krok operatora przy pierwszym wdrożeniu tej wersji:**
  1. Przed wdrożeniem (bez wpływu na działający serwer): `docker pull
     bitnamilegacy/minio:2025.4.22@sha256:50cec18ac4184af4671a78aedd5554942c8ae105d51a465fa82037949046da01`
     – gdyby rejestr odmówił, nie wdrażać (krok 4/8 i tak pobiera obraz, ale wtedy tylko ostrzega,
     a `up -d` w kroku 4b/8 nie miałby z czego postawić MinIO).
  2. Wdrożenie najlepiej `--maintenance` albo poza oknem etapu: krok 4b/8 (`up -d`) **odtwarza
     kontener `minio`** (nowy obraz) – kilka–kilkanaście sekund bez S3 (wgrywanie i pobieranie prac
     kończą się wtedy błędem). `minio-init` przechodzi potem jak przy każdym wdrożeniu.
  3. Po wdrożeniu: `docker compose ps minio` → `healthy`; `docker compose exec minio minio --version`
     → `DEVELOPMENT.2025-04-22T22-12-26Z (commit-id=0d7408fc…)`; `docker compose logs minio-init`
     kończy się `done`; ostrzeżenie kroku 4/8 nie wymienia już `(minio)`. Kontrola dymna (5b/8) i
     najbliższa kopia nocna (lustro kubełków) potwierdzają odczyt danych.
  4. Dawny obraz `minio/minio:RELEASE.2025-04-22T22-12-26Z` nie jest już potrzebny bieżącej wersji
     (`scripts/rollback.sh` nie dotyka `minio`), ale ponowne wdrożenie tagu ≤ v0.51.1 znowu by go
     wymagało – zostawić go w cache, dopóki taki powrót wchodzi w grę.
- Workflow GitHuba (§ 4.2): przypięty klucz hosta (`DEPLOY_SSH_KNOWN_HOSTS`) i
  `SSH_STRICT_HOST_KEY_CHECKING=yes`; `scripts/deploy.sh` przyjmuje wyłącznie `yes` albo `accept-new`.

### 24.7. Pierwsze wdrożenie tej wersji na produkcji – co się stanie

Zalecane `scripts/deploy.sh --maintenance root@olimpiadakwantowa.pl` (zmienia się Redis i może
zmienić się obraz Postgresa – punkt 1); bez flagi też zadziała, z krótkimi błędami w trakcie
(zapytania w chwili restartu bazy albo Redisa).

1. **Krok 4/8:** do `.env` dopisuje się `REDIS_PASSWORD` (w logu: „Redis: wygenerowano
   REDIS_PASSWORD…”); konfiguracja proxy z nowym blokiem S3 przechodzi `caddy validate` w działającym
   proxy; `pull --ignore-buildable` pobiera nowsze łatki obrazów (kilka minut; to normalne).
   `up -d db` odtworzy Postgresa **tylko**, jeśli pobrał się nowszy `postgres:18-alpine` – kilka
   sekund bez bazy (przy `--maintenance` aplikacja już wtedy stoi).
2. **Krok 4b/8 (`up -d`):** odtwarzane są `redis` (polecenie, środowisko, sieć – cache startuje
   pusty, kolejka Celery zostaje w wolumenie), `web`/`worker`/`beat` (nowe adresy Redisa i sieć `cache`;
   jak przy każdym wdrożeniu), `clamav` (sieci, `no-new-privileges`; clamd wczytuje bazę 1–2 min,
   a `worker` czeka na jego `healthy` – skany z tego czasu czekają w kolejce), `minio-init` (nowa
   polityka), a `proxy`, `mail`, `minio` – tylko przy nowym obrazie z kroku 4/8. Docker zakłada dwie
   nowe sieci; stara `internal` zostaje. Krok 4b trwa o 1–2 min dłużej niż zwykle (czekanie na ClamAV).
3. **Krok 4c/8:** `caddy reload` ładuje nowy blok S3 bez restartu proxy.
4. **Ręcznie po wdrożeniu (tylko odczyt):** kontrole z § 24.2–24.5; lista obiektów z § 24.4.
5. **Ręcznie w GitHubie, przed następnym użyciem workflow:** zmienna `DEPLOY_SSH_KNOWN_HOSTS`
   i środowisko `production` z *Required reviewers* (§ 4.2). Bez zmiennej workflow kończy się błędem
   w kroku „Klucz hosta” – nic nie dotyka serwera.

**Wycofanie** (wdrożenie poprzedniej wersji): `REDIS_PASSWORD` zostaje w `.env`, ale stary
`docker-compose.yml` go nie czyta – Redis i adresy wracają do wersji bez hasła, spójnie. Sieci `cache`
i `clamav_egress` zostają jako nieużywane (nieszkodliwe; `docker network prune` je zdejmie). Stary
`minio-init` przywraca politykę `download` (z listowaniem).

## 25. Jitsi tylko z przepustką platformy (JWT, v0.39.0, „wariant A”)

Do v0.38 własne Jitsi (`meet.<domena>`, `deploy/jitsi/`) było otwarte: każdy, kto otworzył
`meet.<domena>/<cokolwiek>`, zakładał pokój. Ochroną pokoju rozmowy była wyłącznie losowa końcówka
nazwy. Od v0.39.0 Prosody wpuszcza **wyłącznie** z tokenem JWT (HS256) podpisanym sekretem, który zna
portal. Token powstaje w chwili kliknięcia „Dołącz” w panelu albo „Dołącz” na stronie
linku-zaproszenia – po sprawdzeniu, kto wchodzi i czy wolno mu teraz wejść.

### 25.1. Co się zmienia dla ludzi

- **Uczestnik:** w panelu (karta „Rozmowa kwalifikacyjna”) zamiast adresu pokoju są dwa przyciski:
  „Dołącz do rozmowy” i „Sprawdź kamerę i mikrofon”. Rozmowa otwiera się `JITSI_JWT_LEAD_MINUTES`
  (15) minut przed terminem i działa do `JITSI_JWT_GRACE_MINUTES` (60) minut po jego końcu. Listy
  (potwierdzenie, przypomnienie) niosą adres widoku wejścia w panelu, a nie adres pokoju.
  **Adresu pokoju nie da się już podyktować przez telefon** – bez przepustki nie zadziała.
- **Koordynator:** na ekranie terminów („Rozmowy”) w kolumnie „Link” jest „dołącz jako gospodarz”
  (moderator) i „test sprzętu”. Ekran „Komunikacja → Pokoje wideo” – pokoje bez terminu (§ 25.8).
- **Komisja prowadzi rozmowy:** karta „Rozmowy kwalifikacyjne” w panelu recenzenta i komisji
  odwoławczej (terminy z zapisami na 14 dni, uczestnicy jako imię i inicjał) z „Dołącz jako gospodarz”
  (`/review/interview-slots/<id>/join/`, okno i prawa jak koordynatora, audyt `interview.joined`
  z rolą `committee`).
- **Komisja:** karta „Pokoje wideo komisji” w panelu recenzenta i komisji odwoławczej (pokoje
  udostępnione przez koordynatora); z uprawnieniem od koordynatora – własny ekran
  `/review/video-rooms/`.
- Pokój **poza** naszym Jitsi (publiczne `meet.jit.si`, BBB uczelni wpisane ręcznie przy terminie)
  i etap bez dostawcy wideo działają dokładnie jak przed v0.39.0.

### 25.2. Konfiguracja

Portal (`/opt/olimpiada/.env`, czyta `web`; szczegóły w `.env.example`):

| Zmienna | Domyślnie | Znaczenie |
|---|---|---|
| `JITSI_JWT_APP_SECRET` | pusty = funkcja wyłączona | sekret HS256; ≥ 32 znaki (skrypt generuje 64); ten sam co `JWT_APP_SECRET` w `jitsi/.env` |
| `JITSI_JWT_APP_ID` | `olimpiada` | claim `iss` = `JWT_APP_ID` Jitsi |
| `JITSI_JWT_HOST` | `meet.<SITE_DOMAIN>` | przepustki dostają wyłącznie pokoje pod tym hostem |
| `JITSI_JWT_AUDIENCE` / `JITSI_JWT_SUBJECT` | `jitsi` / `meet.jitsi` | claimy `aud` i `sub` (`XMPP_DOMAIN`) |
| `JITSI_JWT_LEAD_MINUTES` / `GRACE_MINUTES` | 15 / 60 | okno wejścia na rozmowę |
| `JITSI_JWT_PRECHECK_MINUTES` | 30 | przepustka do pokoju „na próbę” (`…-test`) |
| `JITSI_JWT_SESSION_MINUTES` | 180 | wejście z panelu do pokoju bez terminu |
| `JITSI_JWT_GATEWAY_MINUTES` | 10 | wejście linkiem-zaproszeniem (czas na przejście do pokoju) |
| `JITSI_JWT_ROOM_MAX_DAYS` / `COMMITTEE_ROOM_MAX_DAYS` | 60 / 30 | najdłuższa ważność pokoju bez terminu |

Kontrola `manage.py check`: `competitions.W001` – sekret niepusty, ale krótszy niż 32 znaki (działa
jak pusty) albo równy `SECRET_KEY` / `DJCMS_INTERNAL_TOKEN` / `DJCMS_SSO_KEY`.

Jitsi (`/opt/olimpiada/jitsi/.env`, czyta `docker-compose.jitsi.yml`): `ENABLE_AUTH` (1 = przepustki),
`JWT_APP_SECRET`, `JWT_APP_ID`, `JWT_ACCEPTED_AUDIENCES`, `ENABLE_AUTO_OWNER` (0), `JITSI_IMAGE_VERSION`
(**przypięte** `stable-11031` zamiast pływającego `stable`), opcjonalnie `TOKEN_AUTH_URL` (adres,
na który Jitsi odsyła wejście bez tokenu – domyślnie pusty, niesprawdzony). Compose ustawia na stałe
`AUTH_TYPE=jwt`, `ENABLE_GUESTS=0`, `JWT_ALLOW_EMPTY=0`, `XMPP_MUC_MODULES=token_affiliation`,
w jicofo `JICOFO_ENABLE_AUTH=0`.

**Moderator** (sprawdzone na stable-11031, § 25.6): nadaje go wyłącznie `mod_token_affiliation`
tokenowi z `context.user.moderator = true` (komisja, koordynator, link gospodarza). Jicofo musi mieć
**wyłączone** i „pierwszy zostaje moderatorem” (`ENABLE_AUTO_OWNER=0`), i własne uwierzytelnianie
(`JICOFO_ENABLE_AUTH=0`): jicofo z `authentication.type = JWT` po kilku sekundach nadawał właściciela
**każdemu** zalogowanemu tokenem – także uczestnikowi rozmowy.

**Gdzie jest token:** we fragmencie adresu (`https://meet…/<pokój>#jwt="<token>"`), nie w zapytaniu
– fragment nie jedzie do serwera (nginx w `jitsi-web`, Caddy), a front Jitsi stable-11031 czyta go
w pierwszej kolejności (sprawdzone w przeglądarce). Caddy nie ma access logu, blok `meet.` dostał
`Referrer-Policy: no-referrer`, a odpowiedzi platformy z przepustką są `no-store` i `no-referrer`.

### 25.3. Wdrożenie na produkcji – kolejność, która nikogo nie zamyka

1. `scripts/deploy.sh root@olimpiadakwantowa.pl` – nowy kod (migracje `accounts.0035`,
   `competitions.0033`: jedna kolumna z wartością domyślną i jedna nowa tabela, bez blokad na
   dłużej niż chwila) i nowy `deploy/Caddyfile` (krok 4/8 składa i przeładowuje konfigurację proxy
   – blok `meet.` dostaje `Referrer-Policy`). Sekretu jeszcze nie ma: portal zachowuje się **dokładnie**
   jak v0.38.
2. `scripts/deploy_jitsi.sh root@olimpiadakwantowa.pl`:
   - krok 2/5: generuje `JITSI_JWT_APP_SECRET` w `/opt/olimpiada/.env` (raz; potem nie rusza),
     przepisuje go do `jitsi/.env` (`JWT_APP_SECRET`, przy każdym przebiegu – rozjazd naprawia się
     sam), dopisuje brakujące `JWT_APP_ID`, `JWT_ACCEPTED_AUDIENCES`, `ENABLE_AUTO_OWNER=0`, zamienia
     `JITSI_IMAGE_VERSION=stable` na `stable-11031`. Sekret nie jest nigdzie wypisywany.
   - krok 3/5: sprawdza (po SHA-256), czy działający `web` widzi ten sam sekret; jeśli nie –
     `docker compose up -d --no-deps web worker beat` (kilka sekund przerwy, zasłania ją strona
     zastępcza proxy) i ponowne sprawdzenie. **Dopiero potem** dopisuje `ENABLE_AUTH=1` do `jitsi/.env`.
     Gdy `web` nie widzi sekretu, skrypt kończy się błędem, a Jitsi zostaje otwarte – nikt nie traci
     wejścia. Od tej chwili portal wystawia przepustki, które otwarte jeszcze Jitsi ignoruje.
   - krok 4/5: `pull` (obrazy stable-11031 – kilka minut przy pierwszym razie) i `up -d`: prosody,
     jicofo, web, jvb są **odtwarzane**. **Trwające rozmowy zostają przerwane** (kilkadziesiąt
     sekund); po starcie wejście tylko przez platformę. Uruchamiaj poza godzinami rozmów.
3. Koordynator nic nie przestawia: etapy z `video_base_url = https://meet.<domena>/` dostają
   przepustki same; zapisy sprzed wdrożenia też (adres pokoju jest ten sam, zmienia się droga wejścia).

Uczestnik, który ma w skrzynce list sprzed wdrożenia z gołym adresem pokoju, po kliknięciu zobaczy
w Jitsi prośbę o zalogowanie – wchodzi z panelu. Przypomnienie dzień przed rozmową, wysłane już po
wdrożeniu, niesie adres panelu.

### 25.4. Jak sprawdzić (wyłącznie odczyt)

```sh
cd /opt/olimpiada/jitsi
# Prosody: uwierzytelnianie tokenem, identyfikator aplikacji, moduły MUC (wartość sekretu zakryta).
docker compose -p olimpiada-jitsi exec -T prosody grep -nE 'authentication|app_id|asap_accepted|token_' \
  /config/conf.d/jitsi-meet.cfg.lua | sed 's/app_secret = .*/app_secret = <ukryty>/'
# Jicofo: bez własnego uwierzytelniania i bez auto-właściciela.
docker compose -p olimpiada-jitsi exec -T jicofo grep -nE 'enable-auto-owner|authentication' /config/jicofo.conf
# Portal widzi sekret (skrót, nie wartość) i ten sam skrót ma Jitsi:
cd /opt/olimpiada && docker compose exec -T web python -c \
  'import hashlib,os;print(hashlib.sha256(os.environ["JITSI_JWT_APP_SECRET"].encode()).hexdigest())'
printf '%s' "$(sed -n 's/^JWT_APP_SECRET=//p' jitsi/.env | tail -n1)" | sha256sum
docker compose exec -T web python manage.py check --tag security   # bez competitions.W001
```

Oczekiwane: `authentication = "token"`, `app_id = "olimpiada"`, `asap_accepted_issuers = { "olimpiada" }`,
`asap_accepted_audiences = { "jitsi" }`, w komponencie MUC `token_affiliation` i `token_verification`;
w jicofo `enable-auto-owner = false` i brak bloku `authentication {`; dwa identyczne skróty.
Ręcznie: `https://meet.<domena>/test-bez-tokenu` w przeglądarce prosi o logowanie i nie otwiera pokoju;
koordynator na ekranie „Rozmowy” klika „dołącz jako gospodarz” przy terminie w oknie – wchodzi
z prawami moderatora; konto testowe uczestnika wchodzi bez nich.

### 25.5. Rotacja sekretu

Zmiana sekretu unieważnia **wszystkie** wydane przepustki (rozmowy, próby, wejścia z panelu
i z linków-zaproszeń – każda żyje najwyżej kilka godzin, więc szkoda jest mała). Linki-zaproszenia
pokoi bez terminu **nie** są tokenami (§ 25.8) i rotacja ich nie dotyczy – działają dalej.

1. Poza godzinami rozmów. W `/opt/olimpiada/.env` usuń linię `JITSI_JWT_APP_SECRET=…`.
2. `scripts/deploy_jitsi.sh root@…` – wygeneruje nowy sekret, przepisze go do `jitsi/.env`, odtworzy
   `web worker beat` (bo widzą stary) i odtworzy kontenery Jitsi z nowym `JWT_APP_SECRET`.
3. Kontrole z § 25.4 (dwa identyczne skróty).

Między krokiem 3/5 a 4/5 skryptu (kilkadziesiąt sekund) portal wystawia przepustki z nowym sekretem,
a Jitsi zna jeszcze stary – wejścia w tej chwili się nie udadzą; po kroku 4/5 trzeba kliknąć „Dołącz”
jeszcze raz. Dlatego poza godzinami rozmów.

### 25.6. Co sprawdzono uruchomieniem (2.10.2026, lokalnie, obrazy stable-11031)

Osobny projekt compose (`-p jitsi-jwt-test`, własna sieć zamiast `edge`, porty tylko na 127.0.0.1),
klient XMPP po WebSocket (uwierzytelnienie SASL z tokenem w adresie, jak robi to front Jitsi), potem
`down -v`:

- odmowa uwierzytelnienia: bez tokenu („token required”), zły podpis, `exp` w przeszłości, `nbf`
  w przyszłości, obce `aud`, obce `iss`,
- odmowa wejścia do pokoju („room-mismatch”): token na pokój A w pokoju B, token pokoju w pokoju
  `…-test` i odwrotnie; wejście z tokenem na właściwy pokój – przyjęte,
- role: token z `context.user.moderator = true` → `owner`/`moderator`; bez – `member`/`participant`,
  także po kilku sekundach samotności w pokoju i po wejściu moderatora (z `JICOFO_ENABLE_AUTH=0`;
  z uwierzytelnianiem jicofo uczestnik dostawał `owner` – stąd ta zmienna),
- tokeny wystawione **kodem platformy** (`apps.competitions.jitsi_jwt.issue`) – przyjęte, role jak wyżej,
- front: `…/pokój#jwt="<token>"` – stan aplikacji Jitsi ma token i nazwę z `context.user.name`,
- wycofanie `ENABLE_AUTH=0` – wejście bez tokenu znowu działa.

Nie sprawdzono uruchomieniem: pełnej rozmowy z mediami (JVB), aplikacji mobilnej Jitsi (przejście
z przeglądarki telefonu do aplikacji z tokenem we fragmencie) i `TOKEN_AUTH_URL`.

### 25.7. Wycofanie

Otwarte pokoje jak przed v0.39.0, bez cofania kodu portalu:

```sh
cd /opt/olimpiada/jitsi
sed -i 's/^ENABLE_AUTH=.*/ENABLE_AUTH=0/; s/^ENABLE_AUTO_OWNER=.*/ENABLE_AUTO_OWNER=1/' .env
docker compose -p olimpiada-jitsi --env-file .env -f docker-compose.jitsi.yml up -d
```

`ENABLE_AUTO_OWNER=1` przywraca „pierwszy w pokoju zostaje moderatorem” – bez tokenów nikt inny
moderatora by nie nadał. Portal dalej przekierowuje z przepustką (otwarte Jitsi ją ignoruje), więc
nic po jego stronie nie trzeba zmieniać. Pełne wyłączenie po stronie portalu: usuń
`JITSI_JWT_APP_SECRET` z `.env` i odtwórz `web worker beat` – panel pokazuje wtedy znowu adresy
pokoi, a ekrany „Pokoje wideo” znikają (wiersze pokoi zostają w bazie).

### 25.8. Pokoje bez terminu i linki-zaproszenia

Model `competitions.VideoRoom` (konkurs, etykieta, nazwa pokoju, dwa klucze linków, kto i w jakiej
roli założył, ważność, dostęp komisji, zamknięcie). **Tokenów w bazie nie ma.** Link-zaproszenie to
adres na platformie, `https://<domena>/zaproszenie/wideo/<klucz>/` (klucz: 192 bity z `secrets`),
osobny dla gospodarza i gościa. Bramka: GET pokazuje stronę z etykietą i polem nazwy (nic nie
wystawia – podglądy linków i skanery poczty nie otwierają pokoju), POST „Dołącz” (CSRF, limit
`video_gateway` 120/h na adres IP) wystawia przepustkę na `JITSI_JWT_GATEWAY_MINUTES` minut.
Skutki:

- **zamknięcie pokoju, wygaśnięcie i „Wygeneruj nowy link” działają od razu** dla każdego, kto
  jeszcze nie wszedł; kto jest w trwającej rozmowie, zostaje do jej opuszczenia (Jitsi nie pyta
  platformy drugi raz),
- klucze są przechowywane jawnie (koordynator ma widzieć linki także później) – traktujemy je jak
  poświadczenie: nie trafiają do audytu, logów ani eksportów; pokazanie linków to osobna czynność
  (POST, `no-store`, wpis `video.room_links_viewed`),
- uprawnienie członka komisji do zakładania pokoi (`CommitteeMember.video_room_issuer`) nadaje
  i odbiera koordynator. Odebranie albo zawieszenie członka od razu zamyka mu ekran i wejście
  z panelu do jego pokoi; jego linki-zaproszenia działają, dopóki koordynator nie zamknie jego pokoi
  (przycisk „Zamknij pokoje tej osoby” w tym samym wierszu) – to celowo osobna decyzja,
- limity: zakładanie pokoi i wymiana linków `video_rooms` 10/h na konto, wejścia z panelu `video`
  60/h na konto.

Audyt (bez tokenów, kluczy i nazw gości): `video.room_created`, `video.room_links_viewed`,
`video.room_link_rotated`, `video.room_closed`, `video.room_joined` (rola: `coordinator`,
`committee`, `creator`, `host_link`, `guest_link`), `video.issuer_granted`, `video.issuer_revoked`;
wejścia na rozmowy: `interview.joined` (`participant`/`coordinator`, `interview`/`precheck`).

**Retencja:** wiersze `VideoRoom` są danymi operacyjnymi; jedyną daną osobową jest `created_by`
(znika razem z kontem – `SET_NULL`). Etykieta pokoju jest tekstem koordynatora – podręcznik prosi,
żeby nie wpisywać w nią nazwisk gości.

### 25.9. LiveKit jako alternatywa dla pokoi rozmów (STAGE-LK-01)

Koordynator może dla etapu w formie rozmowy wybrać dostawcę **„LiveKit (pokój na platformie)”**
(`docs/tasks/STAGE-LK-01.md`). Opcja pojawia się w formularzu etapu dopiero przy skonfigurowanym LiveKit
(§ 36). Uprawnienia, okna i widoki wejścia są **te same**, co w tym rozdziale – reguła mieszka w
`apps.competitions.room_access` i obsługuje oba serwery; Jitsi działa jak dotąd. Nadzór zdalny rozmowy
(tylko LiveKit) – § 39.5. Wycofanie: zmiana dostawcy etapu na Jitsi przed zapisami. Pokój jest
przypisany **terminowi**: zapisy już zrobione zostają w LiveKit do końca etapu, a **nowe zapisy na
termin, który ma już zapis w LiveKit, też trafiają do LiveKit** (ten sam pokój – osoby jednego
terminu mają się spotkać); nowy dostawca dotyczy terminów bez zapisów. Zmiana dostawcy z LiveKit przy
włączonym nadzorze zdalnym jest odrzucana – najpierw wyłącz nadzór (§ 39.5). Polecenia moderatora:
`POST /coordinator/interview-slots/<id>/room-control/` i `/review/interview-slots/<id>/room-control/`.

## 26. Języki interfejsu per konkurs (I18N-01, `docs/tasks/I18N-01.md`)

Od tego wydania **konkurs** decyduje, w jakich językach mówi jego interfejs:
`tenancy.Competition.interface_languages` (zbiór) obok `default_language` (język domyślny). Przełącznik
„angielska wersja interfejsu” w `/cms/` → Ustawienia → Dane serwisu **zniknął** – migracja
`tenancy.0011` przepisała go do zbioru (włączony – na witrynie konkursu albo jego aliasu – →
`["pl", "en"]`, wyłączony → `[język domyślny]`). Kolumna zostaje w tym wydaniu, nieczytana (§ 26.5).

Instalacja zna 11 języków (`settings.LANGUAGES`): polski oraz dziesięć najczęściej używanych języków
świata – `en`, `zh-hans`, `hi`, `es`, `ar` (od prawej do lewej), `fr`, `bn`, `pt`, `ru`, `id`.

### 26.1. Co ustawić

- **Olimpiada Kwantowa (`kwantowa`) – nic.** Migracja zostawia `["pl"]`: brak przełącznika języka,
  strona po polsku niezależnie od przeglądarki, ciasteczka i zapisu na koncie.
- **International Quantum Olympiad (`iqo`)** – po wdrożeniu, jedną z trzech dróg:
  ```sh
  docker compose exec web python manage.py competition_languages iqo \
      en zh-hans hi es ar fr bn pt ru id pl --default en
  ```
  albo ekran koordynatora `/coordinator/competition/` („Języki interfejsu”, „Język domyślny”),
  albo `/admin/` → Konkursy. Komenda bez kodów tylko pokazuje stan; zapis zostawia wpis audytu
  `competition.languages_changed`. Dopiero po tym kroku `iqo` pokazuje menu języków (glob w pasku
  konta), a gość bez ustawień przeglądarki dostaje angielski.
- **`iqo` – marka w listach:** treść i tematy listów do uczestników niosą nazwę konkursu dopiero przy
  przełączniku `competition_branding_in_mail` (`/admin/` → Konkursy → `iqo` → „przełączniki”:
  `"competition_branding_in_mail": true`). Bez niego listy `iqo` mówią „Quantum Olympiad” (przekład
  marki Olimpiady Kwantowej). Olimpiada Kwantowa ma go wyłączonego i tak ma zostać.

### 26.2. Jak serwis wybiera język

Zapis na koncie → ciasteczko `django_language` → `Accept-Language` (warianty: `zh-CN` → `zh-hans`,
`pt-BR` → `pt`) → `default_language` konkursu → pierwszy język zbioru. Każde źródło jest przycięte
do zbioru konkursu. Listy do uczestnika idą w jego języku (`language_for`), a gdy go nie wybrał –
w języku domyślnym konkursu.

### 26.3. Tłumaczenia – maszynowe, do przeglądu

Katalogi `backend/locale/<kod>/LC_MESSAGES/django.po` dla `zh_Hans`, `hi`, `es`, `ar`, `fr`, `bn`,
`pt`, `ru`, `id` są **tłumaczeniem maszynowym** (model językowy, z polskiego z angielskim jako
odniesieniem). Przed szeroką komunikacją do uczestników z danego kraju warto dać plik `.po` do
przeglądu native speakerowi (każdy edytor PO, np. Poedit). Po poprawkach: `django-admin
compilemessages` (obraz robi to przy budowaniu; testy `apps/core/tests/test_translations.py`
pilnują kompilacji, kompletu tłumaczeń i zgodności placeholderów). Przegląd **w serwisie** przez
wolontariuszy (kierowników delegacji) bez plików i bez gita: § 33.

### 26.4. Czego nie tłumaczymy

- **Treść stron w `/cms/`** – jest jednojęzyczna (dla `iqo`: angielska). Interfejs dookoła niej
  (menu, stopka, formularze, panel uczestnika) mówi językiem wybranym przez czytelnika. Drugie
  drzewo treści w innym języku to istniejący mechanizm aliasu witryny (`content_translations`,
  `WAGTAIL_I18N_ENABLED`, osobna subdomena) – bez zmian w kodzie, ale z DNS-em i Caddym.
- **Ekrany koordynatora, komisji i operatora** – zostają po polsku.
- **Napisy w skryptach JS** (podgląd wgrywanego pliku, wybór szkoły, szyfrowanie czatu) – po polsku;
  lista w `docs/tasks/I18N-01.md` § 14.
- Treść zadań: pola `title_en`/`statement_pdf_en` obsługują **każdy** język poza polskim.
- Nazwa „Olimpiada Kwantowa” w dyplomach PDF, protokołach i nagłówkach kilku stron publicznych
  (zgoda opiekuna, przyjęcie zaproszenia) – do osobnego zadania marki.

### 26.5. Kolumna `cms.SiteSettings.english_interface_enabled` – usunięcie w następnym wydaniu

Kolumna jest od tego wydania **nieczytana** i nie ma jej w panelu. Nie kasujemy jej w tym samym
wydaniu, bo w chwili `migrate` stare procesy `worker` i `beat` jeszcze działają na starym kodzie
i czytają ją przy każdej wysyłce listu – skasowana wywracałaby ich zapytania do czasu restartu.
Następne wydanie dokłada migrację `RemoveField` (i usuwa pole z modelu); do tego czasu kolumna
jest martwa, a jej wartość niczego nie zmienia.

## 27. Kraje zamiast województw (REG-01, `docs/tasks/REG-01.md`)

Konkurs międzynarodowy (`iqo`) dzieli uczestników na **kraje**. Przestawienie to jedna komenda –
idempotentna, w jednej transakcji, z wpisem audytu `regions.countries_enabled`:

```sh
docker compose exec web python manage.py regions_countries --competition iqo --dry-run   # podgląd
docker compose exec web python manage.py regions_countries --competition iqo
```

Komenda włącza flagę `custom_regions`, zakłada brakujące kraje z `apps/accounts/countries.py`
(199 pozycji, kody ISO 3166-1 alfa-2 małymi literami, nazwy angielskie), **dezaktywuje** 16 województw
i „poza Polską” (wiersze zostają – mogą na nie wskazywać profile), a region `pl` przemianowuje na
„Poland”, o ile nikt wcześniej nie zmienił jego nazwy. Wydruk podaje liczbę uczestników, których region
jest teraz nieaktywny – tych trzeba przypisać do kraju ręcznie w karcie uczestnika.

Nowy konkurs od razu z krajami: `create_competition … --regions countries` (domyślnie
`voivodeships` – bez zmiany zachowania). **Olimpiada Kwantowa nie wymaga niczego** (flaga
`custom_regions` wyłączona, formularze i wydruki co do bajtu jak dotąd).

Kolejność dla `iqo` po wdrożeniu: § 26.1 (języki) i ta komenda – niezależne od siebie.

## 28. Delegacje krajowe – rejestracja przez opiekunów drużyn (DEL-01, `docs/tasks/DEL-01.md`)

W konkursie w trybie **`DELEGATIONS`** uczniów zgłaszają opiekunowie drużyn narodowych (team leaders)
zaproszeni przez koordynatora. Samodzielna rejestracja uczestnika jest wtedy zamknięta **na każdej
drodze**: formularz `/register/`, `POST /api/auth/register/participant/`, Google/Facebook (konto nowe),
import listy klasowej (opiekun szkolny i koordynator) oraz rejestracja opiekuna szkolnego
(`/register/supervisor/` → 404). Logowanie istniejących kont działa normalnie.

**Domyślnie każdy konkurs ma tryb `OPEN`** (migracja `tenancy.0013` wpisuje `OPEN` wszystkim
istniejącym konkursom; `create_competition`, ekran „Nowy konkurs” i kreator `/setup/` zakładają
`OPEN`, a katalog szablonów nie ma tego pola). Olimpiada Kwantowa nie wymaga niczego.

### 28.1. Przestawienie `iqo` (kolejność)

1. Kraje (§ 27): `docker compose exec web python manage.py regions_countries --competition iqo`.
2. Bieżąca edycja `iqo` musi istnieć, a jej okno rejestracji (`/coordinator/registration/`) **obowiązuje
   opiekunów**: dodanie ucznia wymaga `registration_enabled = tak` oraz daty „teraz” między otwarciem
   a zamknięciem (puste daty = bez ograniczenia). Przy zamkniętym oknie opiekun nie doda ucznia, a pulpit
   koordynatora pokazuje „przez delegacje krajowe – okno dla opiekunów drużyn zamknięte”.
   Tryb `DELEGATIONS` da się zapisać dopiero, gdy konkurs ma aktywne kraje (walidacja modelu).
3. Tryb rejestracji – jedna z dróg:
   - panel: `/coordinator/competition/` (ekran „Ustawienia konkursu”, flaga `competition_settings_page`)
     → „Tryb rejestracji uczestników” = „przez delegacje krajowe”, opcjonalnie „Domyślny limit uczniów
     delegacji” (domyślnie 6); zapis zostawia wpis audytu `competition.registration_mode_changed`,
   - `/admin/` → Konkursy → `iqo` → te same dwa pola,
   - powłoka (bez panelu):
     ```sh
     docker compose exec web python manage.py shell -c "from apps.tenancy.models import Competition; c = Competition.objects.get(slug='iqo'); c.registration_mode = 'DELEGATIONS'; c.save(update_fields=['registration_mode'])"
     ```
4. W menu panelu `iqo` pojawia się „Uczestnicy i konta → Delegacje” (`/coordinator/delegations/`).
   „Zaproś opiekuna”: adres e-mail + kraj. Delegacja kraju powstaje przy pierwszym zaproszeniu; kolejny
   opiekun tego kraju dołącza do niej. List idzie w języku domyślnym konkursu (dla `iqo` – angielskim).

Nowy konkurs od razu w tym trybie: `create_competition … --regions countries --registration delegations`
(delegacje wymagają podziału na kraje; domyślnie `--registration open`).

### 28.2. Zaproszenie, konto opiekuna, uczniowie

- Zaproszenie: ważne 14 dni, jednorazowe, w bazie tylko skrót SHA-256 tokenu; „Wyślij ponownie” wymienia
  token (stary link przestaje działać); „Cofnij” unieważnia. Adres prowadzący już delegację innego kraju
  w tej edycji dostaje odmowę.
- Przyjęcie (`/delegation/accept/<token>/`): adres bez konta zakłada je od razu aktywne (kliknięcie linku
  potwierdza adres) i składa zgody (regulamin, RODO); adres z kontem musi się zalogować – zaproszenie nie
  zmienia hasła; zalogowany na inne konto dostaje odmowę.
- Panel opiekuna `/delegation/`: uczniowie kraju, współopiekunowie, „Dodaj ucznia”. Uczeń dostaje list
  z linkiem `/zaproszenie/<token>/` (ten sam mechanizm, co import listy klasowej): sam ustawia hasło
  i składa zgody, kraj jest krajem delegacji. Limit delegacji liczony pod blokadą wiersza.
- Wypisanie ucznia przez opiekuna (do startu pierwszego etapu): konto **nieuruchomione** jest usuwane;
  konto **uruchomione** zostaje – opiekun tylko odpina je od delegacji, uczeń dostaje list, a ekran
  delegacji pokazuje go w sekcji „Wypisani przez opiekuna – czekają na decyzję”. Usunięcie takiego konta
  należy do koordynatora (karta konta w „Uczestnicy i konta”).
- Odwołanie opiekuna zostawia jego wiersz ze znacznikiem `removed_at` (dowody zgód zostają); opiekun
  bez delegacji w bieżącej edycji widzi pod `/delegation/` wyjaśnienie, a nie błąd.
- Zamknięcie delegacji (ekran delegacji) zamraża listę uczniów. Eksport CSV: przycisk na liście delegacji.
- Opiekun drużyny **nie** ma dostępu do wiadomości (`apps/chat`) ani do prac i ocen.

### 28.3. Kontrakt adresów

Nowy pierwszy segment adresu aplikacji: `delegation/` (`RESERVED_SLUGS`, `backend/djcms_contract/` –
zaktualizowane w tym wydaniu). Wdrożenie przez `scripts/deploy.sh` przenosi kontrakt; jeśli Caddyfile
jest renderowany z `app_routes.env` osobno, trzeba go wyrenderować ponownie.

### 28.4. Wycofanie

Przestawienie trybu z powrotem na `OPEN` otwiera samodzielną rejestrację i ukrywa ekrany delegacji (404);
dane delegacji, opiekunów i uczniów zostają w bazie. Migracje `accounts.0036`–`0038` i `tenancy.0013` są
odwracalne (nowe tabele i kolumny nullowalne albo z wartością domyślną).

## 29. Statystyki szkół (STAT-01, flaga `school_statistics`)

Funkcja liczy agregaty z istniejących danych; jedyna tabela to `school_stats_frozenmembership`
(migracja `school_stats.0001_initial`, odwracalna) – przynależność wpisów do szkół zamrożona przy
publikacji wyników (`docs/tasks/STAT-01.md` § 10, M3). Wdrożenie nie wymaga kroku ręcznego poza
zwykłym `migrate`; etapy ogłoszone wcześniej zamrażają się same przy pierwszym wejściu na ekran.
Flaga jest domyślnie **wyłączona** (adresy `/supervisor/statistics/…`
i `/coordinator/school-stats/…` dają 404, menu i pulpit opiekuna bez zmian).

**Zapalenie** (`/admin/ → Konkursy → <konkurs> → feature_flags`, § 6.4):

```json
{"school_statistics": true}
```

Razem z flagą rejestr czynności konkursu dostaje wiersz „Statystyki szkół i opiekunów szkolnych”
(wersja 1.12) – zapalenie jest więc decyzją organizatora o nowym celu przetwarzania (opiekun widzi
przebieg ucznia przez edycje), nie skutkiem wdrożenia. Przed zapaleniem warto zweryfikować opiekunów
(`SchoolSupervisor.verified` + szkoła z wykazu) – bez tego opiekun widzi swoich uczniów, województwo
i całość, ale nie agregat szkoły i nie pobierze raportu PDF.

**Pamięć podręczna** (Redis): klucze `school_stats:v2:<oś>:<edycja>:<odcisk publikacji>`; doba dla
edycji zamkniętej publikacjami albo nie bieżącej, 5 minut dla bieżącej w toku. Ponowna publikacja zmienia
odcisk, więc nic nie trzeba czyścić ręcznie. W kluczach są wyłącznie agregaty (bez identyfikatorów
osób).

**Tłumaczenia:** napisy aplikacji mają własny katalog `backend/apps/school_stats/locale/` (maszynowe,
jak § 26.3). Obraz kompiluje od tego wydania także katalogi aplikacji (`apps/*/locale`), a test
`apps/core/tests/test_translations.py` sprawdza je tą samą miarą co katalog wspólny.

**IQO:** oś grupowania to dziś szkoła z profilu uczestnika (`apps/school_stats/grouping.py`). Oś
`delegation` (delegacje krajowe z § 28, region = kraj) jest przygotowanym punktem zaczepienia
(`axis_for`) – dołożenie jej nie zmienia ekranów ani reguł progu.

**Panel nauczyciela (UX-PANEL-02, `docs/tasks/UX-PANEL-02.md`).** Od tego wydania `/supervisor/` to „Start”
z kaflami, a lista uczniów ze stanem prac jest w „Postępie klasy” (`/supervisor/progress/`, eksport
`/supervisor/progress/export.csv|xlsx` – wpis `export.generated`, `kind=supervisor_class_progress`).
Statystyki szkół dostają pozycję w menu nauczyciela („Szkoła → Statystyki szkoły”), gdy flaga
`school_statistics` jest włączona. Druga flaga, **`supervisor_class_details`** (domyślnie wył.), dokłada
nauczycielowi stan zaświadczenia o statusie ucznia, zgodę rodzica (niepełnoletni) i liczbę obecności na
warsztatach. Zapalenie (`{"supervisor_class_details": true}` w `feature_flags`) jest decyzją organizatora
o poszerzeniu wglądu: zmienia informację dla ucznia (strona zgody, list z prośbą o zgodę, opis pola
„Adres e-mail opiekuna szkolnego”) i dokłada wiersz rejestru czynności „Panel nauczyciela – formalności
i obecność uczniów” (wersja 1.26). Uczniów, którzy wskazali nauczyciela wcześniej, organizator informuje
komunikatem przed zapaleniem. Kroków operatora poza flagą nie ma (bez migracji, bez `.env`).

## 30. Motywy wizualne (THEME-01, `docs/tasks/THEME-01.md`)

Wygląd konkursu zmienia się **paczką motywu** (ZIP: `manifest.json`, `theme.css`, `tokens.json`,
`assets/`, opcjonalnie `templates/theme/*.html` i `screenshot.png`), bez wydania aplikacji. Paczka nie
wykonuje kodu Pythona i nie dokłada JavaScriptu; przy wgraniu przechodzi walidację (ścieżki ZIP, bomba
ZIP, typy i magiczne bajty plików, CSS przez parser, SVG oczyszczane, lint i kompilacja szablonów,
tokeny) i skan ClamAV. Konkurs bez motywu (Olimpiada Kwantowa) nie zmienia się ani o bajt HTML.

### 30.1. Wgranie i aktywacja na produkcji

```sh
# 1. paczka na serwer (z laptopa)
scp -i ~/.ssh/olimpiada_deploy iqo-quantum-1.0.0.zip deploy@<serwer>:/tmp/
# 2. wgranie (walidacja + ClamAV + publikacja do bucketu public-media) i aktywacja w konkursie
ssh -i ~/.ssh/olimpiada_deploy deploy@<serwer>
cd /opt/olimpiada
docker compose exec -T web python manage.py theme_install - --activate iqo < /tmp/iqo-quantum-1.0.0.zip
```

Kod wyjścia ≠ 0 = paczka odrzucona (błędy na ekranie, wersja „odrzucona” z raportem w katalogu).
Bez `--activate` motyw czeka w katalogu; wybiera go koordynator konkursu w panelu
(**„Motyw serwisu”**, przełącznik konkursu `themes` – włącza operator jak każdą flagę, § 6) albo
superkoordynator w `/coordinator/platform/themes/` (katalog: wgranie przez przeglądarkę, raport,
usunięcie nieużywanej wersji). Aktywacja czyści pełnostronicowy cache gościa tego konkursu sama.

**Cofnięcie:** wybór poprzedniej wersji (albo „Klasyczny”) w panelu. Z konsoli (z wpisem audytu):

```sh
docker compose exec -T web python manage.py shell -c "from apps.tenancy.models import Competition; from apps.themes.services import activate; activate(Competition.objects.get(slug='iqo'), None)"
```

Wersje zostają, dopóki operator ich nie usunie; wersji używanej przez konkurs nie da się usunąć
(`PROTECT`).

**Awaryjnie** (motyw psuje stronę): superkoordynator dopisuje do adresu `?theme=off` – strona
renderuje się bez motywu tylko dla niego; ekran „Motyw serwisu” i katalog motywów są zawsze bez
motywu, więc przycisk przywrócenia „Klasycznego” jest zawsze widoczny. Szablony slotów z paczki
działają wyłącznie na stronach publicznych (CMS, statystyki, plakaty, wyniki, weryfikacja dyplomu);
panele, logowanie i formularze mają zawsze ramę aplikacji (tokeny i arkusz motywu – tak).

### 30.2. Pliki w buckecie, CSP, CORS

- Pliki publiczne leżą w `public-media` pod **niezmiennym** prefiksem `themes/<slug>/<wersja>-<sha8>/`
  z `Cache-Control: public, max-age=31536000, immutable` (nowa wersja = nowy prefiks). Szablony
  i manifest nie trafiają do bucketu (są w bazie), paczka ZIP – do bucketu prywatnego.
- **CSP:** strona z motywem dostaje origin bucketu (`S3_PUBLIC_ENDPOINT_URL`) także w `style-src`
  i `font-src` (w `img-src` był już wcześniej). `script-src` nie zmienia się nigdy; strona bez motywu
  ma politykę co do bajtu dawną.
- **CORS dla krojów:** przeglądarka pobiera `woff2` z innego originu (`:9000`) w trybie CORS. MinIO
  odpowiada `Access-Control-Allow-Origin` z originem żądania dla każdego originu (ustawienie domyślne
  `MINIO_API_CORS_ALLOW_ORIGIN=*`, § 16.3), a blok S3 w Caddy nagłówków CORS nie rusza – sprawdzone
  w devie (`curl -H "Origin: https://olimpiadakwantowa.pl" -I …/public-media/themes/…/x.woff2`).
  **Jeżeli kiedyś zawęzicie CORS MinIO**, dopiszcie do listy domeny wszystkich konkursów – inaczej
  motyw cicho spadnie na kroje systemowe.
- Arkusz motywu odwołuje się do swoich plików adresami **względnymi** (`url("assets/…")`), więc
  przeniesienie bucketu pod własną domenę S3 nie wymaga ponownego wgrywania motywów.

### 30.3. Nowa zależność

`tinycss2` (parser CSS) jest w `backend/pyproject.toml` – obraz `web`/`worker` musi być **przebudowany**
(CI buduje go z pyproject). Bez niej import walidatora się nie powiedzie dopiero przy wgraniu paczki;
render stron z już aktywnym motywem jej nie potrzebuje.

### 30.4. Menu serwisu z panelu (THEME-02, `docs/tasks/THEME-02.md` § 1)

Koordynator konkursu z flagą `themes` ustawia menu stron publicznych w **„Motyw serwisu → Menu
serwisu”** (`/coordinator/competition/theme/menu/`): kolejność, ukrycie, nazwy per język interfejsu,
własne odnośniki (`https://…`, `http://…` albo ścieżka `/…`; nic innego – `javascript:`, `data:`,
`//host` są odrzucane) i grupy rozwijane (jeden poziom). Działa z każdym motywem, także z „Klasycznym”.

- **Dane:** tabela `themes_sitemenu` (wiersz na konkurs, lista JSON + rewizja). Rewizja jest powielona
  w `Competition.theme_options["menu"]`; bez tego klucza menu buduje się jak dotąd i **bez zapytania**
  (Olimpiada Kwantowa bez nadpisań – bez zmian). Zapis unieważnia cache gościa konkursu.
- **Audyt:** `theme.menu_saved` (przed/po), `theme.menu_reset`.
- **Cofnięcie:** przycisk „Przywróć menu domyślne” albo z konsoli:
  ```sh
  docker compose exec -T web python manage.py shell -c "from apps.tenancy.models import Competition; from apps.themes.services import reset_menu; reset_menu(Competition.objects.get(slug='iqo'))"
  ```
- Nowa strona dodana w `/cms/` po zapisaniu menu pojawia się **na końcu** menu (nic nie znika po cichu);
  własny odnośnik do strony wycofanej z publikacji znika z menu sam.

### 30.5. Kolory, schemat, logo i kroje z panelu (THEME-02 § 2)

**„Motyw serwisu → Kolory i opcje motywu”** (`/coordinator/competition/theme/customize/[?version=<id>]`):
schemat (jasny/ciemny/systemowy – gdy `tokens.json` motywu ma obie palety), wariant logo i para krojów
(nowe, opcjonalne pola manifestu `logos`/`fonts`), warianty układów i kolor każdego tokenu palety
z `tokens.json`. Kontrast liczony na serwerze: para poniżej WCAG AA (4.5:1 tekst, 3:1 obwódka fokusu),
którą zmienił koordynator, **blokuje zapis**.

- **Dane:** `themes_themecustomization` (konkurs + wersja motywu); kopia opcji wersji aktywnej
  w `Competition.theme_options` (`scheme`, `logo`, `font`, `colors`). Powrót do wcześniejszej wersji
  w galerii przywraca jej kolory.
- **Arkusz:** `/_theme/custom.css?s=<podpis>` z własnej domeny (CSP `'self'` – **polityka bez zmian**),
  dołączany **po** `theme.css` (kolejność: `tokens.css` → `theme.css` → `custom.css` → akcent marki),
  `Cache-Control: immutable`; podpis (`SECRET_KEY`, sól `apps.themes.custom`) obejmuje konkurs, wersję
  i opcje, więc adres nie generuje arkuszy z dowolnymi kolorami ani dla cudzego konkursu.
  **Zmiana `SECRET_KEY`** unieważnia te adresy: strony w cache gościa (≤ `PAGE_CACHE_SECONDS`)
  przez chwilę linkują arkusz 404 (motyw bez dostosowania), potem renderują się z nowym podpisem.
- **Audyt:** `theme.customized` (przed/po, wersja, czy aktywna), `theme.customization_reset`.
- **Cofnięcie:** „Przywróć domyślne” na ekranie albo:
  ```sh
  docker compose exec -T web python manage.py shell -c "from apps.tenancy.models import Competition; from apps.themes.models import ThemeVersion; from apps.themes.services import reset_customization; c = Competition.objects.get(slug='iqo'); reset_customization(c, c.theme_version)"
  ```
- Tryb wysokiego kontrastu (`data-contrast="high"`) dalej wygrywa – dostosowanie zmienia tokeny
  `--t-*`, a tryb kontrastu nadpisuje role.

### 30.6. Limit i uprawnienia

Oba ekrany: wyłącznie koordynator konkursu, którego domeną przyszło żądanie (inny konkurs – 403),
flaga `themes` (wyłączona – 404), POST-y limitem `theme_settings` = **120/h na konto**
(`REST_FRAMEWORK["DEFAULT_THROTTLE_RATES"]`). Ekrany renderują się zawsze **bez** motywu.

### 30.7. Nowy slot `nav` i paczka IQO Quantum 1.1.0

Lista slotów ma nowy, ósmy slot `nav` (samo menu serwisu – `templates/theme/nav.html`); domyślny
nagłówek woła go w miejscu dawnego `<nav class="nav nav--cms">` (Olimpiada Kwantowa co do bajtu).
Paczka `themes/iqo-quantum/` w wersji **1.1.0** korzysta z `nav`, `logos`, `fonts` i obu palet,
więc wymaga aplikacji z THEME-02 – manifest ma `min_app_version` **0.44.0** (wgranie na starszej
wersji: błąd „Motyw wymaga wersji aplikacji 0.44.0…”; `APP_VERSION=dev` pomija porównanie).

Wdrożenie (po wdrożeniu aplikacji z THEME-02 – migracja `themes.0003` idzie w `scripts/deploy.sh`):

```sh
python themes/iqo-quantum/build_zip.py                     # → themes/iqo-quantum/dist/iqo-quantum-1.1.0.zip
scp -i ~/.ssh/olimpiada_deploy themes/iqo-quantum/dist/iqo-quantum-1.1.0.zip deploy@<serwer>:/tmp/
ssh -i ~/.ssh/olimpiada_deploy deploy@<serwer>
cd /opt/olimpiada
docker compose exec -T web python manage.py theme_install - --activate iqo < /tmp/iqo-quantum-1.1.0.zip
```

`--activate` przenosi z wersji dotychczasowej **wyłącznie** warianty układów (te, które 1.1.0 też ma),
akcent marki, schemat, logo i kroje (o ile 1.1.0 je deklaruje) oraz menu – **bez** kolorów i promieni
dostosowania (tokeny nowej wersji mogą znaczyć co innego). Kolory zapisane wcześniej dla samej 1.1.0
wracają, o ile przechodzą kontrolę kontrastu; odrzucone komenda wypisuje jako „kolory dostosowania
pominięte (kontrast)”. **Uwaga:** `iqo` ma dziś `footer=compact` z 1.0.0, a ten wariant
istnieje też w 1.1.0 – zostanie, choć nowym domyślnym jest `columns`; nagłówek `minimal` w 1.1.0 nie
istnieje, więc wraca do domyślnego `split`. Po aktywacji: galeria → karta 1.1.0 → stopka `columns` →
„Zapisz opcje” (albo „Kolory i opcje motywu”). Bez `--activate` wersja czeka w galerii („Podgląd”,
potem „Aktywuj”). Sprawdzenie po wgraniu: strona główna gościa w en i ar (`curl -s https://iqo-official.org/
| grep -o 'data-theme="[^"]*"'` → `iqo-quantum`), `/coordinator/competition/theme/customize/` pokazuje
obie palety. Cofnięcie: aktywacja 1.0.0 w galerii (wersja zostaje w katalogu).

Kontekst szablonów paczek dostał w THEME-02 także `sponsor_slider` (same napisy i liczby – IQO 1.1.0
stawia taśmę sponsorów w stopce), a dostosowanie – promienie `radius-*` z `tokens.json`
(0–48 px albo 0–3 rem; IQO: `radius-leaf`, kształt przycisków).

## 31. Logistyka finału dla delegacji (LOG-01, `docs/tasks/LOG-01.md`)

Aplikacja `apps.delegation_logistics`: dane pobytu członków delegacji (paszport do wizy, przylot,
pokój, dieta, koszulka, kontakt alarmowy, zdjęcie), listy zapraszające do wizy z rejestrem numerów,
identyfikatory z kodem QR i odhaczanie obsługi na telefonach. Działa **wyłącznie** w konkursie
w trybie `DELEGATIONS` (§ 28) **z** flagą `onsite_logistics`. Olimpiada Kwantowa nie widzi niczego.

### 31.1. Włączenie dla `iqo` (kolejność)

1. Migracje wydania: `delegation_logistics.0001`–`0002` (nowe tabele; dieta szyfrowana) i
   `tenancy.0015_document_kind_visa_invitation` (nowy rodzaj szablonu dokumentu „list zapraszający
   (wiza)” – sama lista wyboru, po `tenancy.0014_merge_20261004_1935`). `scripts/deploy.sh` je wykona.
2. Flaga konkursu (jedna z dróg):
   - `/admin/` → Konkursy → `iqo` → `feature_flags`: dopisać `"onsite_logistics": true`,
   - powłoka:
     ```sh
     docker compose exec web python manage.py shell -c "from apps.tenancy.models import Competition; c = Competition.objects.get(slug='iqo'); c.feature_flags = {**(c.feature_flags or {}), 'onsite_logistics': True}; c.save(update_fields=['feature_flags'])"
     ```
   Flaga włącza też istniejące ekrany logistyki etapu (`/coordinator/venues/`, przyjazdy i obecność
   etapu) – w `iqo` nieszkodliwe, a przełącznik „zbieraj potrzeby szczególne” na ekranie
   `/coordinator/venues/` jest **tą samą** decyzją D21 dla danych o zdrowiu w logistyce finału.
3. Panel `iqo` → „Uczestnicy i konta → Logistyka finału” (`/coordinator/logistics/`) → „Ustawienia
   i dostęp”: nazwa, miasto, daty finału, terminy pięciu sekcji, retencja (dni po ostatnim dniu,
   domyślnie 30), prefiks numeru listów (np. `IQO`). **Bez ostatniego dnia finału serwis nie przyjmuje
   danych paszportowych ani o zdrowiu** – retencja nie miałaby od czego liczyć terminu usunięcia.
4. **Oficer logistyki** – przydział „oficer logistyki” dla 1–2 koordynatorów (pierwszy przydział może
   nadać dowolny koordynator; kolejne – superkoordynator albo oficer). Tylko oficer widzi dane osób.
5. **Obsługa rejestracji** – przydział „obsługa rejestracji” dla kont wolontariuszy (konto musi
   istnieć; rola w konkursie niepotrzebna). Nadaje go **oficer** (albo superkoordynator), nigdy samemu
   sobie. Przypomnienia o brakach wysyła również wyłącznie oficer. Punkty kontroli („Przyjazd”, „Ceremonia otwarcia”…)
   w tej samej zakładce.
6. Dane o zdrowiu (dieta, alergie, uwagi medyczne) – dopiero po decyzji organizatora: `/coordinator/venues/`
   → „zbieraj potrzeby szczególne”. Bez niej sekcja „Wyżywienie i zdrowie” nie istnieje.
7. Tekst listu wizowego: przy fladze `document_templates` – „Szablony dokumentów” → „list zapraszający
   (wiza)” (znaczniki `{event}`, `{event_dates}`, `{city}`, `{venue}`, `{country}`, `{number}`, `{date}`,
   `{organizer}`). Bez szablonu obowiązuje tekst wbudowany po angielsku. Podpisy: bloki podpisu
   z szablonu graficznego dyplomów (rodzaj „wszystkie”); pieczęć elektroniczna – jak dyplomy
   (`CERT_SIGN_P12_PATH`).

### 31.2. Szyfrowanie i klucz

Numer, data ważności i nazwisko z paszportu, data urodzenia, dane o zdrowiu (z dietą) i kontakt alarmowy są
szyfrowane w bazie (Fernet, klucz wyprowadzony z `SECRET_KEY` z etykietą `delegation-logistics`).
**Rotacja `SECRET_KEY`**: stary klucz **musi** zostać w `SECRET_KEY_FALLBACKS` do końca retencji
finału – inaczej zapisane dane stają się nieczytelne (ekran pokaże puste pola, w logu ostrzeżenie
„nie udało się odszyfrować pola”). Kopia zapasowa bazy bez `SECRET_KEY` nie odsłania tych danych.

### 31.3. Zdjęcia i skan

Zdjęcia do identyfikatorów idą do prywatnego magazynu rozwiązań (`final-badges/…`) i przez ClamAV
(kolejka `scan`, zadanie `apps.delegation_logistics.tasks.scan_badge_photo`) – worker `scan` musi
działać. Zdjęcie jest widoczne dopiero po czystym skanie; zainfekowane jest usuwane. Po czystym skanie
jest przekodowywane (Pillow) do JPEG-a najwyżej 600×800 bez metadanych EXIF; obraz ponad 40 Mpx jest
odrzucany już przy wgraniu, a plik nieczytelny dla Pillow kończy jak błąd skanu. Skan porzucony po
wyczerpaniu ponowień (ClamAV niedostępny) też kończy się błędem – opiekun widzi prośbę o ponowne wgranie.

### 31.4. Retencja

Zadanie dobowe `delegation-logistics-purge-expired` (`CELERY_BEAT_SCHEDULE`, `DatabaseScheduler`
dopisze je przy starcie beat) usuwa po `ends_on + retencja` wszystkie dane członków delegacji edycji
(z plikami zdjęć) i migawki osób z listów; rejestr listów zostaje (numer, kraj, data, liczba osób).
Ręcznie (np. test na kopii):
```sh
docker compose exec web python manage.py shell -c "from apps.delegation_logistics.privacy import purge_expired; print(purge_expired())"
```

### 31.5. Obsługa na miejscu

Identyfikatory: „Osoby” → wybór kraju → „Identyfikatory PDF (ten kraj)” albo karta osoby (A4, cztery
karty A6). Wydruku wszystkich naraz nie ma – kilkaset kart ze zdjęciami w jednym żądaniu WWW to
pamięć i limit czasu workera. Kod QR zawiera wyłącznie adres
`/coordinator/logistics/checkin/<token>/` – bez danych osobowych; aparat telefonu otwiera go sam
(obsługa musi być zalogowana). Zgubiona karta: karta osoby → „Wydaj nowy identyfikator” (stary kod
przestaje działać). Limity żądań: `onsite_logistics` 600/h i `onsite_checkin` 3000/h na konto.

### 31.6. Wycofanie

Wyłączenie flagi ukrywa ekrany (404) i pozycję menu; dane zostają do retencji albo do ręcznego
`purge_event`. Migracje są odwracalne (nowe tabele; `tenancy.0015` zmienia wyłącznie listę wyboru).

### 31.7. Pokoje po zmianie danych albo daty finału

Zmiana płci, daty urodzenia albo „bez noclegu” u osoby z pokojem **zdejmuje przydział**, gdy osoba
przestaje spełniać zasady pokoju (wpis audytu `logistics.room_unassigned`, komunikat dla zapisującego).
Zmiana pierwszego dnia finału niczego nie przenosi sama – pokoje z naruszeniem są oznaczone na
zakładce „Pokoje” i w kolumnie „naruszenie zasad pokoju” rooming listy CSV, a komunikat po zapisie
ustawień podaje ich liczbę. Niepełnoletni z płcią „inna” mieszka w pokoju jednoosobowym.

### 31.8. Listy zapraszające – wnioski, weryfikacja, unieważnienie (VISA-01, `docs/tasks/VISA-01.md`)

Ekrany wniosków stoją na tej samej bramce (flaga `onsite_logistics` + tryb `DELEGATIONS`) – **nic do
włączenia** poza krokami § 31.1. Strona weryfikacji ma bramkę własną: istnieje w konkursie, który
wystawił choć jeden list – także po wyłączeniu logistyki albo zmianie trybu rejestracji (list leży
w konsulacie dłużej niż trwa logistyka finału). Wdrożenie:

0. **Przed wdrożeniem – slug `visa` na produkcji.** Adres `/visa/…` należy od tego wydania do aplikacji;
   strona CMS o slugu `visa` na drugim poziomie drzewa stałaby się nieosiągalna pod `/visa/verify/…`.
   W repozytorium (seed, fikstury) takiej strony nie ma; na produkcji sprawdź:
   ```sh
   docker compose exec web python manage.py shell -c "from wagtail.models import Page; print(list(Page.objects.filter(slug='visa').values_list('url_path', flat=True)))"
   ```
   Wynik z `…/visa/` na trzecim poziomie (`/home/visa/`) – zmień slug strony przed wdrożeniem.
1. Migracja `delegation_logistics.0003_visa_letter_workflow` (`scripts/deploy.sh`): nowa tabela
   wniosków, nowe kolumny rejestru listów; listy wystawione wcześniej dostają kod weryfikacyjny
   i migawkę wydarzenia z ustawień finału (adres weryfikacji tych listów liczy się z bieżącego
   adresowania). **Nie cofaj tej migracji po wystawieniu pierwszego listu**: cofnięcie usuwa kolumnę
   z kodami, a ponowne zastosowanie nadaje kody **nowe** – kody wydrukowane na listach przestają działać.
2. **Kontrakt tras:** nowy pierwszy segment adresu `visa/` (`/visa/verify/`, `/visa/verify/<kod>/`) –
   `RESERVED_SLUGS` i `backend/djcms_contract/` zaktualizowane w tym wydaniu. Jeśli Caddyfile jest
   renderowany z `app_routes.env` osobno, wyrenderuj go ponownie (inaczej po przełączeniu na djcms
   adres weryfikacji trafi do djcms i kod QR na listach przestanie działać).
3. Limit żądań `visa_verify` – 60/h na adres IP (`REST_FRAMEWORK["DEFAULT_THROTTLE_RATES"]`).
   Konsulat sprawdzający kolejkę wnioskodawców za jednym adresem mieści się z zapasem.
4. **Teksty listów w 7 językach** (`apps/delegation_logistics/letter_texts.py`: en, pl, es, fr, pt, ru,
   id) są tłumaczeniem maszynowym poza angielskim – przed pierwszym listem w danym języku daj tekst do
   przejrzenia prawnikowi organizatora. Chiński, hindi, bengalski i arabski nie są dostępne (krój
   DejaVu nie ma tych znaków). Szablon z bazy (`document_templates`, „list zapraszający (wiza)”) jest
   jednojęzyczny i ma pierwszeństwo – wtedy język zmienia tylko etykiety tabeli i ramkę weryfikacji;
   w szablonie można użyć `{code}` (kod weryfikacyjny).
5. Przydział oficera logistyki (§ 31.1 p. 4) jest warunkiem decyzji – zwykły koordynator dostaje 403.
   Oficer klikający kody w rejestrze listów nie zużywa limitu `visa_verify`.
6. Strony `/visa/verify/…` i `/dyplomy/<kod>/` nie ładują tagu Google Analytics (`no_analytics`
   w `base.html`) – kod z dokumentu w adresie nie trafia do statystyk.

**Reguły, które warto znać przy obsłudze zgłoszeń:**
- nowy list imienny (z wniosku albo wystawiony przez oficera z karty osoby) unieważnia wcześniejszy
  list tej osoby **tylko**, gdy zmienił się numer paszportu, nazwisko z paszportu albo obywatelstwo;
  przy tych samych danych oba listy zostają ważne. Ekran wniosków pokazuje „unieważni list …” przed
  zatwierdzeniem; list **delegacji** z nieaktualnymi danymi nie jest unieważniany sam – rejestr listów
  oznacza go „nieaktualne dane: …”,
- wypisanie osoby z delegacji (uczeń odpięty, opiekun odwołany, gość usunięty) unieważnia jej listy
  imienne z powodem „osoba wypisana z delegacji”; usunięcie konta przed końcem wydarzenia czyści dane
  osoby z listu, a strona weryfikacji pokazuje list jako „nieważny”. Retencja po finale tylko czyści
  dane (i powody unieważnień) – strona mówi wtedy „dane usunięte”.

**Zmiana domeny albo prefiksu konkursu po wystawieniu listów.** Kod QR niesie adres z chwili wystawienia
(`InvitationLetter.verification_base_url`), także w PDF-ie pobranym ponownie. Po zmianie adresowania:
```sh
docker compose exec web python manage.py visa_letter_redirects iqo --dry-run   # ile listów ma stary adres
docker compose exec web python manage.py visa_letter_redirects iqo             # przekierowania Wagtaila
```
Komenda zakłada przekierowania ze starej ścieżki z kodem (np. `/stary-prefiks/visa/verify/<kod>/`) na
dzisiejszy adres listu; działa, dopóki stary host trafia na nasz serwer. Gdy stara **domena** trafia do
innego konkursu z listami, widok weryfikacji przekierowuje sam (po zapamiętanym adresie listu). Domena
porzucona całkiem (DNS wskazuje gdzie indziej) – kody działają już tylko przez nowy adres i formularz
`/visa/verify/` (kod przepisany ręcznie).

Sprawdzenie po wdrożeniu (na `iqo`, z oficerem): wystaw list próbny z karty osoby → pobierz PDF → zeskanuj
QR telefonem (ma otworzyć `https://<domena iqo>/visa/verify/<kod>/` ze stanem „ważny”) → „Unieważnij”
z powodem „test” → strona pokazuje „unieważniony”.

Wycofanie: wyłączenie flagi ukrywa ekrany wniosków i rejestru, ale **nie** strony weryfikacji (te
istnieją, dopóki konkurs ma wystawione listy). Migracja jest odwracalna schematem (nowa tabela, nowe
kolumny nullowalne albo z wartością domyślną) – z zastrzeżeniem kodów z punktu 1.

## 32. Okna czasowe etapu według stref (TZ-01, `docs/tasks/TZ-01.md`)

Etap zdalny konkursu z flagą **`stage_time_windows`** może pracować w kilku oknach czasowych (np. trzy
starty co 8 h, każdy po 5 h) z przydziałem krajów według strefy. Bez flagi (Olimpiada Kwantowa) nic się
nie zmienia: żadna bramka okien nie pyta bazy, ekranu nie ma (404), menu i panel uczestnika są te same.

### 32.1. Włączenie dla `iqo`

1. Wdrożenie zakłada tabele aplikacji `time_windows` (migracja `time_windows.0001`, same nowe tabele –
   żadna istniejąca tabela się nie zmienia). Nowych segmentów adresów nie ma (`coordinator/…`,
   `delegation/…` są już w kontrakcie).
2. Flaga – `/admin/` → Konkursy → `iqo` → „Feature flags”: dopisz `"stage_time_windows": true`, albo:
   ```sh
   docker compose exec web python manage.py shell -c "from apps.tenancy.models import Competition; c = Competition.objects.get(slug='iqo'); c.feature_flags = {**(c.feature_flags or {}), 'stage_time_windows': True}; c.save(update_fields=['feature_flags'])"
   ```
3. Koordynator ustawia okna **przed otwarciem etapu**: „Etapy → <etap> → Okna czasowe”
   (`PODRECZNIK-ORGANIZATORA.md` § 10e). Rama etapu (otwarcie – termin oddania) musi obejmować wszystkie
   okna razem z dodatkowym czasem uczniów; beat zamyka etap (`LOCKED`) dopiero po ramie.

### 32.2. Czego nie robić

- **Nie wyłączaj flagi, dopóki trwają okna** (od startu pierwszego okna do końca ostatniego z dodatkowym
  czasem – „moment ujawnienia” na ekranie okien). Bez flagi etap wraca do jednej ramy: treść zadań staje
  się jawna dla wszystkich od otwarcia ramy, a premoderacja forum/czatu trzyma się samej ramy.
- Nie zmieniaj okien przez `/admin/` – modele są tam tylko do odczytu, bo reguły „po starcie nie wolno”
  i audyt są w serwisie.

### 32.3. Co pilnuje serwer

Upload (HTML i `POST /api/submissions/…`), `is_late`, PDF treści (`/api/competitions/problems/<id>/statement/`),
lista zadań w API bieżącej edycji, strona „Zadania” w CMS (i jej API dla django CMS), archiwum, test
online (start podejścia, termin podejścia, wynik „po zamknięciu”), premoderacja forum i czatu, publikacja
wyników (`WINDOWS_NOT_FINISHED`), zmiana ramy etapu (`STAGE_WINDOWS_OUTSIDE`). Strefę czasową ucznia
aktywuje warstwa `apps.time_windows.middleware.ParticipantTimezoneMiddleware` (tylko konkurs z flagą
i zalogowany uczestnik bez roli personelu, wyłącznie w widokach panelu uczestnika – panele koordynatora,
recenzenta, `/admin/` i `/cms/` zostają w czasie polskim; podpis „czas polski” zamienia się wtedy na nazwę
strefy). Od startu pierwszego okna przydział domyślny krajów jest zapisywany w bazie, więc aktualizacja
`tzdata` albo mapy stref w trakcie zawodów nie przenosi kraju do innego okna. Migracja `time_windows.0002`
zmienia wyłącznie zachowanie kluczy obcych (`RESTRICT`).

### 32.4. RODO i tłumaczenia

Nowa czynność w rejestrze „Okna czasowe etapu” (tylko konkursy z flagą), sekcja `okna_czasowe` w eksporcie
danych konta; anonimizacja usuwa strefę ucznia i powód wyjątku (okno i dodatkowy czas zostają jako
dokumentacja warunków pracy). Katalogi tłumaczeń aplikacji (`backend/apps/*/locale`) kompilują obraz
(`backend/Dockerfile`), CI i `backend/conftest.py`.

### 32.5. Wycofanie

Usunięcie planu (ekran okien, przed otwarciem etapu) przywraca etapowi jedną ramę. Migracja
`time_windows.0001` jest odwracalna (`migrate time_windows zero` usuwa wyłącznie tabele tej aplikacji).

## 33. Przegląd tłumaczeń przez native speakerów (L10N-01, `docs/tasks/L10N-01.md`)

Wolontariusze z rolą **tłumacza** (np. kierownicy delegacji `iqo`) przeglądają napisy interfejsu
w swoim języku pod `/translations/`, proponują poprawki i głosują; **recenzent tłumaczeń** zatwierdza.
Zatwierdzona poprawka działa bez wydania (nakładka z bazy na katalogi gettext), a do repozytorium
trafia komendą `export_translations` jako zwykły PR. Kiedy ją widać: proces, który ją zatwierdził –
od razu; pozostałe procesy `web`/`worker` – po najwyżej 5 s (`TRANSLATION_OVERRIDES_CHECK_SECONDS`);
bufor stron dla gości (`apps.web.page_cache`, 120 s) jest czyszczony przy każdej zmianie. Dlaczego
nie Weblate: spec § 1 (nowy serwer albo zasoby produkcji, klucz z prawem zapisu do repozytorium,
drugi system kont). Serwis publiczny na django CMS (`djcms`) to osobny proces – nakładka go nie
obejmuje.

### 33.1. Role

- **Tłumacz** (proponuje, głosuje, zgłasza błąd ze stopki) – nadaje koordynator konkursu z więcej niż
  jednym językiem interfejsu: „Ustawienia → Tłumacze interfejsu” (`/coordinator/translators/`),
  wyłącznie osobom związanym z konkursem (członkostwo albo profil uczestnika) i wyłącznie w językach
  interfejsu tego konkursu.
- **Nadanie koordynatora należy do konkursu**: widzi je i odbiera każdy koordynator tego konkursu
  (także po odejściu nadającego), a działa **tylko dopóki** osoba jest z konkursem związana – po
  wypisaniu, odebraniu roli albo usunięciu profilu rola tłumacza przestaje działać sama (wiersz
  zostaje na liście koordynatora do usunięcia).
- **Recenzent tłumaczeń** (zatwierdza, odrzuca, cofa, potwierdza, zamyka zgłoszenia) – nadaje
  **wyłącznie superkoordynator** (ten sam ekran, pod adresem dowolnego konkursu); jego nadania są
  platformowe (bez konkursu). Superkoordynator jest recenzentem każdego języka.
- Każde nadanie, odebranie i każda decyzja – wpis audytu `translation.*` (bez treści zgłoszeń).

### 33.2. Decyzje recenzenta – co trafia do serwisu

- **Poprawka** (zatwierdzona propozycja) – trafia do gettext, ale tylko dopóki `msgstr` w katalogu
  jest ten sam, co w chwili decyzji. Jeśli wydanie zmieni go w międzyczasie, wygrywa katalog,
  a napis ma na liście znacznik „do ponownego przeglądu”.
- **Potwierdzenie** („Obecne tłumaczenie jest poprawne”) – **nigdy** nie trafia do gettext; to sam
  znacznik „przejrzane”, który eksport zapisuje jako `# l10n-reviewed`.

### 33.3. Z bazy do repozytorium (po serii poprawek)

```sh
# produkcja – zrzut zatwierdzonych decyzji (sam tekst tłumaczeń, bez danych osób)
docker compose exec -T web python manage.py export_translations --to-json - > overrides.json
scp olimpiada:/opt/olimpiada/overrides.json backend/overrides.json   # do checkoutu dewelopera

# checkout dewelopera (DEBUG=1, montowany backend, .git podpięty do kontenera) – zapis do .po, potem PR
docker compose -f docker-compose.yml -f docker-compose.dev.yml run --rm -v "$PWD/.git:/.git:ro" \
    web python manage.py export_translations --from-json /app/overrides.json --dry-run
docker compose -f docker-compose.yml -f docker-compose.dev.yml run --rm -v "$PWD/.git:/.git:ro" \
    web python manage.py export_translations --from-json /app/overrides.json
rm backend/overrides.json

# produkcja, PO wdrożeniu tego PR-a – usunięcie nakładek, które są już w skompilowanych katalogach
docker compose exec web python manage.py export_translations --prune
```

- Zapis do `.po` jest **odmawiany** poza checkoutem dewelopera (`DEBUG` i katalog `.git` w `backend`
  albo nad nim – stąd podpięte `.git` w poleceniu wyżej); w kontenerze produkcyjnym trafiłby do
  warstwy obrazu i rozjechał z `.mo`. Świadome obejście: `--force`.
- Eksport zmienia wyłącznie linie `msgstr` poprawek i dopisuje `# l10n-reviewed` (potwierdzenie:
  sam znacznik). Tekst z JSON-a przechodzi tę samą walidację, co w panelu; poprawka podjęta wobec
  innego `msgstr` niż dzisiejszy jest wypisana jako **konflikt** i nie nadpisuje nowszego tekstu;
  wpis, którego nie ma już w katalogach – jako „nieaktualny”.
- `--prune` usuwa poprawkę tylko wtedy, gdy **skompilowany** katalog (`.mo` – to on trafia do
  gettext) oddaje już dokładnie jej tekst, a potwierdzenie – gdy wpis ma znacznik. Przed wdrożeniem
  nie usunie niczego. Nakładki napisów usuniętych z kodu tylko wypisuje; usuwa je `--prune-stale`.

### 33.4. Wyłączenie i awarie

- `TRANSLATION_OVERRIDES_ENABLED=0` w `.env` + restart `web`, `worker`, `beat` – serwis wraca do samych
  katalogów z repozytorium; decyzje zostają w bazie. Cofnięcie pojedynczej decyzji: „Przywróć
  tłumaczenie z katalogu” na ekranie napisu (recenzent).
- W Redisie stoi tylko numer wersji nakładki (bez terminu ważności); każdy proces po zmianie wersji
  buduje nakładkę z bazy sam (jedno zapytanie). Po restarcie Redisa – nowa wersja i to samo. Błąd
  nakładki nigdy nie psuje strony – log `apps.translation_review.runtime` i katalog z repozytorium.
- Limit POST-ów w panelu tłumacza: scope `translations` (120/h na konto).

### 33.5. Wdrożenie tej wersji

`migrate` (`translation_review.0001`–`0002`, tylko nowe tabele i kolumny) – bez kroków ręcznych.
Obraz kompiluje teraz także katalogi aplikacji (`apps/*/locale`). Zmienił się manifest adresów
(`/translations/` – `backend/djcms_contract/app_routes.*`), więc konfiguracja proxy z § 23 musi
zostać przeładowana (robi to `deploy.sh`). Odnośnik „Zgłoś tłumaczenie” stoi w domyślnej stopce
(`templates/theme/footer.html`); paczka motywu, która nadpisuje slot `footer`, dołącza go tym samym
fragmentem: `{% include "web/_translation_report_link.html" with css_class="footer__link" %}`. Olimpiada Kwantowa
(sam polski) nie widzi żadnej zmiany: brak pozycji w menu, brak odnośnika w stopce, brak wiersza
w rejestrze czynności.

## 34. Tłumaczenia zadań przez delegacje (TR-01, `docs/tasks/TR-01.md`)

Funkcja istnieje wyłącznie w konkursie w trybie **`DELEGATIONS`** (§ 28) – w Olimpiadzie Kwantowej
nie ma ani ekranów (404), ani pozycji menu, ani odnośnika na karcie zadania. Nowa aplikacja
`apps.problem_translations` (migracje `problem_translations.0001`–`0002`, same nowe tabele i kolumny – odwracalne).

### 34.1. Wdrożenie

- `scripts/deploy.sh` jak zwykle (migracja + `collectstatic`). KaTeX jest **zwendorowany**
  (`apps/problem_translations/static/problem_translations/vendor/katex/`, wersja 0.19.0, MIT) – CSP bez
  zmian (KaTeX nie idzie z CDN-u; htmx i Alpine strony bazowej – jak w całym serwisie – z CDN-ów przypiętych
  SRI, bez treści zadania w żądaniu). Wersja, skróty i sposób przycięcia CSS: `vendor/katex/VERSION`.
- Obraz kompiluje teraz także katalogi tłumaczeń aplikacji (`apps/*/locale/*/LC_MESSAGES/django.po`,
  `backend/Dockerfile`) – bez przebudowy obrazu ekrany opiekuna byłyby po polsku.
- Nowy scope throttlingu `translation` (1200/h na konto) – bez zmian w `.env`.
- Wgranie PDF-u tłumaczenia skanuje clamd **synchronicznie**; gdy clamd nie odpowiada, wgranie jest
  odrzucane (komunikat „spróbuj ponownie”), edytor tekstowy działa dalej. Przed nocą tłumaczeń:
  `docker compose ps clamav` (healthy).

### 34.2. Przebieg (koordynator)

1. „Etapy → Tłumaczenia zadań” (`/coordinator/translations/`) → etap → **okno tłumaczeń** (otwarcie,
   zamknięcie ≤ otwarcie etapu) i tryb: *osobne* (każda delegacja tłumaczy sama) albo *wspólne* (jedno
   tłumaczenie na język). Trybu nie da się zmienić, gdy w etapie są już tłumaczenia.
2. Wersja oficjalna: tytuł i PDF – jak dotąd na ekranie zadań etapu; **tekst** (Markdown + LaTeX) –
   „Tekst oficjalny” przy zadaniu. Każda zmiana tekstu, tytułu albo PDF-u podnosi wersję; tłumaczenia
   oparte na starszej dostają znacznik „nieaktualne”, a opiekunowie – list.
3. Opiekunowie deklarują języki (`/delegation/translations/`) i w oknie tłumaczą (edytor z autozapisem
   albo PDF), potem „Wyślij do akceptacji”.
4. Kolejka „Do przeglądu” → „Zatwierdź” albo „Zwróć do poprawy” (komentarz obowiązkowy). Zatwierdzone
   jest zablokowane; nieaktualnego nie da się zatwierdzić.
5. Po otwarciu etapu uczeń ma na karcie zadania „Treść w języku: …” (zatwierdzona wersja) obok wersji
   oficjalnej.
6. Finał stacjonarny: ekran etapu → „Eksport do druku” → PDF (serwer) albo „Widok do druku”
   (przeglądarka → „Zapisz jako PDF”; konieczny dla wzorów i pism CJK/indyjskich/arabskich).

### 34.3. Poufność i dziennik

Źródło przed otwarciem etapu widzi koordynator i opiekun z delegacją w bieżącej edycji – **tylko
w otwartym oknie**. Odpowiedzi mają `Cache-Control: no-store`. Dziennik (`/coordinator/audit/`,
akcje `translation.*`): `source_viewed`, `source_downloaded`, `file_downloaded`, `reviewed`,
`file_reviewed`, `student_viewed`, `student_downloaded`, `exported`, `submitted`, `withdrawn`,
`reopened`, `approved`, `returned`, `pdf_uploaded`, `languages_declared`, `student_language_set`,
`window_set`, `source_changed`. Kto pobrał arkusz przed zawodami:

```sh
docker compose exec web python manage.py shell -c "from apps.core.models import AuditLog; [print(a.at, a.actor_id, a.action, a.target_id, a.diff) for a in AuditLog.objects.filter(action__in=['translation.source_downloaded','translation.file_downloaded','translation.source_viewed']).order_by('at')]"
```

PDF-y pobrane przez opiekuna mają znak wodny: kod kraju, „CONFIDENTIAL”, data i id konta.

### 34.4. Wycofanie

Wyłączenie trybu delegacji ukrywa wszystkie ekrany (404); dane zostają. Wycofanie kodu: `migrate
problem_translations zero` (usuwa tabele tłumaczeń – najpierw eksport do druku, jeśli potrzebny).

## 35. Płatności online za udział – Stripe, Przelewy24, przelew, faktury (PAY-01, `docs/tasks/PAY-01.md`)

Opłaty za udział płacone online: przez **delegacje** (IQO, cennik delegacji w EUR) i – w konkursach
z rejestracją otwartą – przez **uczestników** (należność z ekranu „Wpisowe”, zwykle PLN). Wszystko za
flagą konkursu **`fees`** (domyślnie wyłączona – Olimpiada Kwantowa nie widzi ani adresu, ani pozycji
menu). Aplikacja `apps.payments`, migracja `payments.0001` (nowe tabele, odwracalna).

### 35.1. Zmienne środowiskowe (`.env`, usługi `web` i `worker`)

| Zmienna | Wartość | Uwagi |
|---|---|---|
| `STRIPE_SECRET_KEY` | `sk_test_…` (test) / `sk_live_…` | Stripe → Developers → API keys → Secret key. Może być *restricted key* z prawem zapisu do Checkout Sessions i Refunds. |
| `STRIPE_WEBHOOK_SECRET` | `whsec_…` | Signing secret endpointu webhooka; kilka po przecinku (rotacja, kilka endpointów). |
| `P24_MERCHANT_ID` | liczba | Panel Przelewy24 → Moje dane → Dane API. |
| `P24_POS_ID` | liczba | Zwykle = merchant ID. |
| `P24_API_KEY` | napis | „Klucz do raportów” (REST API). |
| `P24_CRC` | napis | Klucz CRC (podpis SHA-384). |
| `P24_SANDBOX` | `true`/`false` | `true` = `sandbox.przelewy24.pl` (osobne konto sandbox). |

Pusty klucz = operator wyłączony: przycisk płatności się nie pokazuje, a jego webhook odpowiada **404**.
Sekrety nie trafiają do bazy ani do audytu. Po zmianie `.env`: `docker compose up -d web worker`
(restart, nie reload). Ekran `/coordinator/payments/prices/` pokazuje, czy operator jest skonfigurowany
i czy Stripe jest w **trybie testowym**.

### 35.2. Stripe – konfiguracja panelu (najpierw tryb testowy)

1. Stripe Dashboard → przełącznik **Test mode** → Developers → API keys → skopiuj *Secret key* do
   `STRIPE_SECRET_KEY`.
2. Developers → **Webhooks** → *Add endpoint*: URL `https://<domena-konkursu>/payments/webhooks/stripe/`
   (jeden endpoint na instalację – płatność odnajdujemy po identyfikatorze sesji, nie po domenie; może
   to być domena dowolnego konkursu z tej instalacji). Zdarzenia: `checkout.session.completed`,
   `checkout.session.async_payment_succeeded`, `checkout.session.async_payment_failed`,
   `checkout.session.expired`, `refund.updated`, `refund.failed`. *Signing secret* → `STRIPE_WEBHOOK_SECRET`.
3. Settings → Payment methods: karty (opcjonalnie inne metody; metody odroczone, np. SEPA, kończą się
   `async_payment_succeeded` i są obsługiwane). Settings → Branding: nazwa i logo organizatora.
4. Próba: konkurs z `fees`, cennik, opiekun wystawia pro formę → „Zapłać kartą” → karta testowa
   `4242 4242 4242 4242` (dowolna przyszła data, dowolny CVC) → po kilku sekundach zamówienie „zapłacone”,
   faktura `…/FV/<rok>/0001`, list do płacącego. W panelu Stripe → Webhooks → endpoint: odpowiedzi 200.
   Lokalnie: `stripe listen --forward-to https://<host>/payments/webhooks/stripe/` (CLI poda własny `whsec_`).
5. Zwrot próbny z ekranu zamówienia koordynatora („Zleć zwrot”) – w Stripe pojawia się Refund.
6. **Produkcja**: wyłącz Test mode, powtórz kroki 1–2 z kluczami live (endpoint live ma inny `whsec_`),
   wpisz `sk_live_…`, restart, jedna płatność kontrolna i jej zwrot.

### 35.3. Przelewy24 – konfiguracja panelu (tylko PLN)

1. Konto sandbox (`sandbox.przelewy24.pl`) → Moje dane → Dane API: merchant ID, POS ID, klucz do
   raportów, klucz CRC → `P24_*`, `P24_SANDBOX=true`.
2. Adres powiadomień (`urlStatus`) wysyłamy przy rejestracji każdej transakcji:
   `https://<domena-konkursu>/payments/webhooks/przelewy24/` (zwroty: `…/przelewy24/refund/`). W panelu
   P24 nie trzeba go wpisywać; jeśli konto ma listę dozwolonych adresów powiadomień – dopisz oba.
3. Wpłata jest zapisywana dopiero po udanym `PUT /transaction/verify` – nieudany verify daje 503 i P24
   ponawia powiadomienie. Limit transakcji 15 min: nowa próba tego samego zamówienia jest możliwa po
   20 min (ochrona przed podwójną zapłatą).
4. **Stan:** adapter P24 jest zaimplementowany i przetestowany na atrapie HTTP (podpisy z dokumentacji
   REST v1), **nie** na sandboxie – przed włączeniem na produkcji zrób płatność i zwrot w sandboxie.

### 35.4. Włączenie w konkursie

1. Flaga: `/admin/` → Konkursy → `feature_flags` → `"fees": true` (albo powłoką jak w § 28.1).
2. `/coordinator/payments/prices/`: **Sprzedawca, rachunek i dokumenty** – NIP/VAT ID, IBAN, SWIFT, bank,
   prefiks numeracji (domyślnie slug, np. `IQO/FV/2026/0001`), adnotacja VAT, uwagi, termin pro formy,
   metody płatności. Nazwa, adres i dane rejestrowe sprzedawcy pochodzą z pól organizatora konkursu.
3. Cennik delegacji edycji (konkurs w trybie delegacji): waluta, „cena wczesna do”, „cena późna od”,
   siatka cen (delegacja, uczeń, opiekun, obserwator × wczesna/podstawowa/późna).
4. Konkurs z rejestracją otwartą: cennik i naliczenie należności na ekranie „Wpisowe” (`/coordinator/fees/`)
   – uczestnik dostaje przycisk „Zapłać online” na kaflu „Wpisowe”.
5. **Wzór faktury** (pro forma i faktura, PDF) zatwierdza księgowa organizatora przed pierwszym konkursem
   z opłatami: system numeruje dokumenty ciągle (per konkurs, rodzaj i rok), ale nie liczy VAT, nie
   prowadzi rejestru VAT/JPK i nie wystawia korekt (decyzja D15 po zmianie z 4.10.2026).

### 35.5. Przelew tradycyjny, dowody wpłat, eksport

- Płacący widzi IBAN i **kod referencyjny** (tytuł przelewu). Koordynator na ekranie zamówienia
  „Wpływ przelewu”: data wpływu, notatka, opcjonalnie dowód (PDF/JPG/PNG ≤ 10 MB) – plik idzie do bucketu
  prac (prefiks `payments/`) i do skanu ClamAV (kolejka `scan`); do pobrania dopiero po werdykcie „czysty”,
  zawsze jako załącznik. Plik zainfekowany jest usuwany, wpłata zostaje. Wpłatę zapisuje się
  **wyłącznie na zamówienie otwarte** – przelew z kodem zamówienia anulowanego zwraca się płacącemu
  w banku (poza systemem) albo zalicza po wystawieniu przez opiekuna nowej pro formy.
- **Zwroty** wskazuje się **pozycjami i ilościami** (np. 1 × uczeń); kwotę liczy system. Zwrócone miejsca
  przestają być opłacone. Wpłata „do wyjaśnienia” (podwójna, rozbieżna, po anulowaniu) wraca w całości.
  Brak odpowiedzi operatora przy zwrocie → zwrot zostaje „w toku” i jest ponawiany automatycznie z tym
  samym kluczem idempotencji (bez ryzyka podwójnego zwrotu); odmowa operatora → „nieudany”.
- `/coordinator/payments/export.csv?edition=<id>` – jeden wiersz na zamówienie (nabywca, VAT ID, kwota,
  waluta, stan, metoda, identyfikator transakcji, zwroty, numery pro formy i faktury). Zdarzenie w audycie.

### 35.6. Kontrakt adresów i limity

Nowy pierwszy segment `payments/` (`RESERVED_SLUGS`, `backend/djcms_contract/` – zaktualizowane). Webhooki
`/payments/webhooks/*` są **bez** sesji i CSRF (podpis), limit `payment_webhooks` (600/min per IP; stub
z wydania K zostaje przy `payments`, 60/min). Nowe stawki
`checkout` (20/h per konto: „Wystaw pro formę”, „Zapłać”) i `payments_admin` (120/h, czynności koordynatora).
Stub `/api/v1/payments/<slug>/` z wydania K zostaje bez zmian.

**Sprzątanie (beat `payments-sweep`, co 15 min, `apps.payments.tasks.sweep_payments`)** – wymaga
działającego `beat` i `worker`: próba Stripe starsza niż czas życia sesji (60 min + 10) → `GET` sesji
(wygasła → przerwana, zapłacona a webhook zginął → wpłata rozliczona jak ze zdarzenia); próba bez
identyfikatora sesji starsza niż 30 s → przerwana; P24 starsza niż 80 min → przerwana; zwrot „w toku”
bez identyfikatora operatora starszy niż 2 min → zlecony ponownie. Bez flagi `fees` w żadnym konkursie
zadanie robi dwa puste zapytania.

### 35.7. Diagnoza i wycofanie

- Dziennik doręczeń: `/admin/` → Płatności → „Doręczenia od dostawców” (panel płatności w `/admin/` jest
  tylko do odczytu – zmiany stanu wyłącznie przez ekrany koordynatora, z audytem).
  `outcome`: `succeeded`, `mismatch` (kwota/waluta inna niż zamówienie – pulpit „Do wyjaśnienia”),
  `unknown_payment`, `duplicate` (nie zapisywane – odpowiedź), `ignored`, `mode_mismatch` (zdarzenie live
  przy kluczu `sk_test_…` albo odwrotnie – pominięte; sprawdź, czy endpoint i klucz są z tego samego trybu).
- 400 w panelu Stripe = zły `STRIPE_WEBHOOK_SECRET` (albo endpoint test/live pomylony); 404 = brak klucza
  w `.env` usługi `web`.
- Wycofanie: wyłączenie flagi `fees` ukrywa ekrany (404); dane zostają. Migracje `payments.0001`–`0002` są
  odwracalna, ale **dokumenty księgowe** trzeba przed tym wyeksportować (5 lat przechowywania).

## 36. Webinary w LiveKit (WEB-01, `docs/tasks/WEB-01.md`)

Koordynator planuje webinary w panelu (`Komunikacja → Webinary`); uczestnicy, komisja i (opcjonalnie)
goście wchodzą do **pokoju na platformie** (`/webinars/<id>/room/`, nasz interfejs, motyw konkursu,
11 języków). Obraz i dźwięk przenosi **LiveKit** (Apache 2.0, serwer własny). Platforma: wystawia
tokeny wejścia (10 min), wydaje polecenia serwerowe (głos, usunięcie, zamknięcie pokoju, nagrywanie
i transmisja – Egress), przyjmuje podpisane webhooki (stan pokoju, obecność, koniec nagrania).
Bez konfiguracji i bez flagi `webinars` (§ 6.4) nic się nie zmienia – także polityka CSP.

### 36.1. Gdzie postawić LiveKit – dwa warianty

- **(a) Osobna maszyna – zalecane przy dużych wydarzeniach.** VPS produkcyjny traci 12–37 % CPU na
  „steal” (ukryte podkradanie procesora przez hosta), a serwer mediów i egress (Chrome składający
  nagranie) to najbardziej wrażliwe na opóźnienia procesy, jakie mamy. Maszyna 4–8 vCPU (najlepiej
  dedykowane rdzenie), Ubuntu 22.04/24.04, Docker, rekord DNS `live.<domena>` na jej adres.
  Instalacja wg dokumentacji LiveKit („Deploy → VM”: generator `livekit/generate` daje compose z
  Caddy, Redisem, egressem i TURN/TLS) albo z plików `deploy/livekit/` (nakładka jako wzór).
  Portal dostaje wyłącznie `LIVEKIT_URL=wss://live.<domena>` i klucze; `LIVEKIT_PROXY=0`.
  Egress zapisuje nagrania do S3 platformy przez adres publiczny (`S3_PUBLIC_ENDPOINT_URL`, dziś
  `https://<domena>:9000`) – w `egress.yaml` `endpoint: <ten adres>`.
- **(b) Ten sam host – małe spotkania (do kilkudziesięciu osób).** Nakładka compose z profilem
  `livekit` (`deploy/livekit/docker-compose.livekit.yml`: `livekit`, `livekit-egress`, `livekit-redis`),
  sygnalizacja przez Caddy pod `live.<domena>` (`LIVEKIT_PROXY=1`), media UDP 7882 (jeden port z multipleksacją) i TCP 7881
  prosto do kontenera. TURN wyłączony (port 443 zajmuje Caddy) – uczestnicy za zaporami, które
  przepuszczają wyłącznie HTTPS, nie połączą się; dla nich wariant (a) z TURN/TLS na 443.

### 36.2. Wdrożenie wariantu (b) – kroki operatora (na serwerze, `cd /opt/olimpiada`)

1. `scripts/deploy.sh root@olimpiadakwantowa.pl` – kod, migracje `webinars.0001`–`0002` (nowe tabele,
   bez blokad), zadanie beat `webinars-reminders` (co 5 min: przypomnienia, uzgadnianie wiszących nagrań,
   retencja; bez flagi nie robi nic), kontrakt tras djcms (nowe segmenty `webinars`, `integrations`).
   Compose dokłada do `proxy` sieć `livekit_signal` (172.30.5.0/24) – przy pierwszym wdrożeniu Caddy
   jest odtwarzany (kilka sekund, zasłania to strona zastępcza). Sieć jest w pliku podstawowym, a nie
   w nakładce, bo zwykłe wdrożenie odtwarzałoby proxy bez niej i odcinało sygnalizację LiveKit.
2. SDK przeglądarkowe (jednorazowo, na laptopie z repozytorium, wynik commitowany):
   `scripts/vendor_livekit_client.sh` – pobiera `livekit-client` z rejestru npm, **sprawdza sumę
   paczki z rejestrem**, kopiuje `livekit-client.umd.js` + `LICENSE` do `backend/static/vendor/livekit-client/`
   i zapisuje `VERSION` i `SHA384`. Bez tego pliku pokój mówi „brakuje komponentu wideo”, zamiast działać.
   Skrypt **usuwa ostatni wiersz paczki** (`//# sourceMappingURL=…map`) – mapy nie dostarczamy, a
   `collectstatic` z manifestem kończyłby się na nim błędem i `web` by nie wstał (VERSION to odnotowuje,
   pilnuje tego `apps/webinars/tests/test_static.py`).
3. DNS: rekord `A live.<domena>` → adres serwera. **Zapora:** porty 7881/tcp i 7882/udp publikuje
   Docker, a Docker wpisuje własne reguły iptables **przed** ufw – `ufw allow` jest tu dokumentacją,
   a `ufw deny` niczego nie zamknie. Zamyka się je zdjęciem `ports:` z nakładki albo regułą w łańcuchu
   `DOCKER-USER` (np. `iptables -I DOCKER-USER -p udp --dport 7882 -j DROP` na czas wyłączenia).
   Sieć mostkowa, a nie `network_mode: host`: host dałby LiveKitowi wszystkie usługi hosta i porty
   compose'a na 127.0.0.1, a ceną mostka jest jeden docker-proxy na porcie UDP 7882 (multipleksacja – wszyscy uczestnicy na jednym porcie).
4. Klucze: `openssl rand -hex 32` (sekret) i dowolny klucz (np. `APIolimp1`). W `.env`:
   `LIVEKIT_URL=wss://live.<domena>`, `LIVEKIT_API_KEY=…`, `LIVEKIT_API_SECRET=…`,
   `LIVEKIT_API_URL=http://livekit:7880`, `LIVEKIT_PROXY=1`.
5. Konto MinIO dla egress (zapis wyłącznie do `submissions/webinars/*`). Egress zapisuje przez
   **publiczny** adres S3 (`S3_PUBLIC_ENDPOINT_URL`) – nie stoi w sieci `internal`, więc nie widzi bazy,
   `web`, poczty ani MinIO od środka (sieci: `livekit` wewnętrzna + `livekit_signal`):

   ```sh
   docker compose cp deploy/livekit/policy-egress.json minio:/tmp/policy-egress.json
   docker compose exec minio mc admin policy create local webinars-egress /tmp/policy-egress.json
   docker compose exec minio mc admin user add local livekit-egress '<hasło 32+ znaki>'
   docker compose exec minio mc admin policy attach local webinars-egress --user livekit-egress
   ```

   (alias `local` w kontenerze `minio`: `mc alias set local http://localhost:9000 <root> <hasło>`).
6. Konfiguracja LiveKit: `mkdir -p livekit && cp deploy/livekit/livekit.yaml.example livekit/livekit.yaml &&
   cp deploy/livekit/egress.yaml.example livekit/egress.yaml && chmod 600 livekit/*.yaml &&
   chown 1001:0 livekit/egress.yaml && chmod 640 livekit/egress.yaml` (egress działa jako użytkownik `egress`,
   uid 1001 – z samym `chmod 600` i właścicielem root kończy się `open /etc/egress.yaml: permission denied`,
   sprawdzone 18.10.2026), podmienić
   `<…>` (klucz i sekret jak w `.env`, `SITE_DOMAIN`, konto egress z kroku 5, `endpoint` = publiczny
   adres S3). `livekit.yaml` ma `room.auto_create: false`: pokój zakłada wyłącznie platforma przed
   wystawieniem tokenu, więc token sprzed „Zakończ” nie otworzy pokoju na nowo. Obok położyć profil
   seccomp piaskownicy Chrome dla egressu: `livekit/chrome-sandboxing-seccomp-profile.json` z
   repozytorium `livekit/egress` w tagu `v1.14.1` (README egress, „Chrome sandboxing”); bez niego
   `livekit-egress` nie wystartuje. Polecenia `docker compose` z tego paragrafu – z `/opt/olimpiada`
   (ścieżki w nakładce są względne).

   Wersje przypięte w nakładce (zmienne `LIVEKIT_SERVER_VERSION`, `LIVEKIT_EGRESS_VERSION`):
   serwer **v1.13.7**, egress **v1.14.1**; SDK przeglądarkowe **livekit-client 2.22.3**
   (`scripts/vendor_livekit_client.sh`). Aktualizacja = zmiana pinów i próba z kroku 10.
7. Start: `docker compose -f docker-compose.yml -f deploy/livekit/docker-compose.livekit.yml --profile livekit up -d livekit livekit-egress livekit-redis`,
   potem `bash scripts/proxy_config.sh update` (blok `live.` w Caddy) i
   `docker compose up -d --no-deps web worker beat` (nowe zmienne `.env`).
8. Sprawdzenie (tylko odczyt): `curl -s https://live.<domena>/` → `OK`; w przeglądarce
   `/coordinator/webinars/` nie mówi już „nie jest skonfigurowany”.
9. Flaga konkursu: `/admin/ → Konkursy → <konkurs> → feature_flags` → `{"webinars": true}`.
10. Próba (staging, potem produkcja): webinar testowy na za 5 minut, „Rozpocznij i wejdź do pokoju”
    (koordynator), drugie konto uczestnika – „Dołącz”, podniesienie ręki, „Daj głos”, „Usuń z pokoju”
    (powrót ma zostać odrzucony) i „Wpuść ponownie”, nagranie 1 min → po kilku minutach wiersz „gotowe”
    (webhook `egress_ended`) i odtwarzanie. **Nagrywanie sprawdza łączność egressu z pokojem**: egress
    dołącza jak uczestnik pod adres ogłaszany przez `use_external_ip` (publiczny adres serwera), czyli
    wymaga, żeby ruch z kontenera do własnego publicznego adresu wracał do hosta (hairpin NAT). Gdy
    nagranie kończy się stanem „błąd” po ~30 s, a `docker compose logs livekit-egress` mówi o ICE/timeout,
    ustaw w `livekit.yaml` `rtc.node_ip: <adres publiczny>` i dopisz `rtc.ips.includes: [172.30.5.0/24]`
    (kandydaci z sieci `livekit_signal` dla egressu), restart `livekit`, próba jeszcze raz. Na koniec
    w panelu: lista obecności z czasami (webhooki dochodzą).

### 36.3. TURN/TLS i duże wydarzenia

Uczestnik w sieci, która przepuszcza tylko HTTPS (część szkół), potrzebuje TURN na 443/TLS. W wariancie
(a): `turn.enabled: true`, `domain: turn.<domena>`, `tls_port: 443`, certyfikat (generator LiveKit
robi to sam). Pojemność: jedna maszyna 8 vCPU obsługuje setki widzów jednego prowadzącego (widzowie
nie nadają); egress room composite zajmuje 2–4 vCPU na nagranie – na wariancie (b) nagrywaj tylko małe
spotkania. Kilkuset uczestników = wariant (a), ewentualnie kilka węzłów z Redisem (dokumentacja LiveKit).

### 36.4. Działanie i bezpieczeństwo

- Token wejścia: `identity` = pseudonim HMAC (bez e-maila i `pk`), `name` = „Imię N.”, prowadzący
  `canPublish`/`roomAdmin`, widz `canPublish=false` (+ czat i ręka po kanale danych). Głos daje
  prowadzący przez platformę (`UpdateParticipant`). Token w odpowiedzi JSON `no-store`, nigdy w HTML-u.
- Webhook `/integrations/livekit/webhook/`: podpis obowiązkowy (HS256 sekretem, `iss` = klucz,
  skrót treści), powtórki odcina identyfikator zdarzenia i wiek (15 min). Bez podpisu – 401.
- Nagrania: `submissions/webinars/<konkurs>/<pokój>/<czas>.mp4`; platforma tylko podpisuje odczyt
  (2 h) i kasuje. Kopia nocna – jak materiały z warsztatów (§ 16): bucket `submissions` w kopii jest.
- Transmisja YouTube: klucz strumienia nie jest zapisywany (idzie tylko do egress).
- CSP: `connect-src` + `wss://live.<domena>` i `https://live.<domena>` – tylko przy konfiguracji.
- Limity: `webinar_join` 60/h na konto (tokeny), `webinar_control` 600/h na konto (polecenia
  prowadzącego – osobny kubełek, żeby sesja pytań nie odcinała prowadzącego), `webinar_guest` 120/h
  na IP. Odmowa dla pokoju to JSON 429 z `Retry-After` (pokój pokazuje komunikat).
- „Usuń z pokoju” zapamiętuje osobę (`removed_at`) – nowego tokenu nie dostanie, dopóki koordynator
  nie kliknie „Wpuść ponownie” na liście obecności. Gość z nową sesją ma nowy identyfikator – wtedy
  „Wygeneruj nowy link” (stary od razu 404; ponowne włączenie linku też daje nowy).
- Nagranie „nagrywa” bez webhooka `egress_ended` uzgadnia zadanie beat (`ListEgress`) po 10 minutach;
  koordynator ma też „Sprawdź / oznacz jako nieudane”.
- Retencja: nagrania (plik i wiersz) i lista obecności znikają `WEBINAR_RETENTION_DAYS` (365) dni po
  webinarze; usunięcie konta kasuje obecność tej osoby; eksport danych konta ma sekcję `webinary`.
  Przed wejściem do pokoju webinaru z nagrywaniem jest informacja o nagrywaniu, a w trakcie – stały
  znacznik „Trwa nagrywanie”.

### 36.5. Wyłączenie i rotacja

Awaryjnie bez wdrożenia: zdjąć flagę `webinars` (adresy 404) albo wyczyścić `LIVEKIT_URL` i odtworzyć
`web worker beat`. Rotacja sekretu: nowy wpis w `keys:` i `webhook.api_key` w `livekit.yaml`,
`egress.yaml`, `.env`; restart `livekit livekit-egress` i `web worker beat` (trwające połączenia
przerywa restart serwera LiveKit – poza godzinami webinarów). Zatrzymanie wariantu (b):
`docker compose -f docker-compose.yml -f deploy/livekit/docker-compose.livekit.yml --profile livekit stop livekit livekit-egress livekit-redis`
i `LIVEKIT_PROXY=0` + `scripts/proxy_config.sh update`.

## 37. Medale olimpiady międzynarodowej, dyplomy w języku ucznia i ranking krajów (MED-01, `docs/tasks/MED-01.md`)

Złoto, srebro, brąz i wyróżnienia liczone z rankingu etapu (domyślnie jak IPhO: 8 % / kolejne 17 % /
kolejne 25 %), ręczne zmiany z uzasadnieniem, ogłoszenie (zamrożenie), dyplomy medalowe i zaświadczenia
o udziale **w języku ucznia**, publiczna strona medali i nieoficjalny ranking krajów. Cała funkcja stoi
za flagą konkursu **`medals`** (domyślnie wyłączona) – Olimpiada Kwantowa nie wymaga niczego i nie widzi
żadnej zmiany (tytuł laureata, dyplomy i tabela wyników bez zmian).

### 37.1. Włączenie dla `iqo`

1. Wdrożenie (migracje `medals.0001`, `results.0008`, `tenancy.0015_documenttemplate_award_kinds` – nowe tabele i same listy wyboru,
   bez zmiany danych).
2. Flaga: `/admin/` → Konkursy → `iqo` → `feature_flags` → dopisz `"medals": true`, albo powłoka:
   ```sh
   docker compose exec web python manage.py shell -c "from apps.tenancy.models import Competition; c = Competition.objects.get(slug='iqo'); c.feature_flags = {**(c.feature_flags or {}), 'medals': True}; c.save(update_fields=['feature_flags'])"
   ```
3. W panelu `iqo` pojawia się „Raporty → Medale” (`/coordinator/medals/`). Ekran pokazuje też **stan składu
   dokumentów dla każdego z 11 języków** – wszystkie mają mieć „składany”.

### 37.2. Zależność `uharfbuzz` (kształtowanie pisma)

Arabski, hindi (dewanagari) i bengalski wymagają kształtowania (HarfBuzz) – nowa zależność
`uharfbuzz>=0.56,<0.57` w `backend/pyproject.toml` (koło abi3, bez kompilacji; wąski przedział, bo skład
korzysta z wnętrza ReportLaba – kontrakt pilnuje test `test_reportlab_shaping_internals_are_still_there`).
**Obraz `olimpiada/web` trzeba przebudować** (robi to CI/`deploy.sh`). Bez niej:

- przy **wystawieniu** dokument ucznia z arabskim, hindi albo bengalskim dostaje przypięty angielski, a raport
  „Wystaw dokumenty” wypisuje numery takich dokumentów (ostrzeżenie dla koordynatora, wpis `WARNING`),
- przy **pobraniu** dokumentu już przypiętego do jednego z tych języków serwer **odmawia** (wpis `ERROR`
  „Dokumentu … nie da się złożyć w języku ar”, uczeń widzi komunikat, ZIP koordynatora – błąd z numerem),
  zamiast po cichu wydać ten sam numer w innym języku. Ekran medali pokazuje wtedy ostrzeżenie z listą
  języków. Naprawa: przebudowa obrazu z `uharfbuzz`.

Chiński, rosyjski i języki łacińskie kształtowania nie wymagają.

Kroje są w repozytorium (`backend/apps/medals/fonts/`, licencje SIL OFL 1.1 i Apache 2.0, źródła
w `SOURCES.txt`) i są osadzane w PDF-ie jako podzbiory – serwer ani czytelnik nie potrzebują fontów
systemowych. Znak spoza wszystkich krojów (np. emoji w nazwisku) staje się `?` z wpisem w logu.

### 37.3. Przebieg na zawodach

1. Wyniki etapu – jak zawsze (`/coordinator/stages/<id>/results/`, publikacja w trybie `CODE` albo
   `FULL_ALL`; nazwiska wyłącznie za zgodą).
2. `/coordinator/medals/<etap>/`: progi, podgląd (pule, progi punktowe, rzeczywiste odsetki), ręczne
   zmiany z uzasadnieniem → „Ogłoś medale”. Ogłoszenie wymaga **opublikowanych** wyników, a bieżąca
   tabela musi być tą ogłoszoną: te same wpisy, te same sumy i te same liczności stanów (zakwalifikowani,
   niezakwalifikowani, zdyskwalifikowani – porównanie z wpisem audytu `results.qualification_applied`
   publikacji). Dyskwalifikacja albo nowy wpis po publikacji → 409 „opublikuj wyniki ponownie”.
3. „Wystaw dokumenty” (dyplomy medalowe + opcjonalnie zaświadczenia o udziale) → „Pobierz paczkę ZIP”.
   Język dokumentu: język ucznia z konta (o ile konkurs go oferuje), inaczej język domyślny konkursu;
   **przypinany przy wystawieniu** (zaświadczenie wystawione z dawnego panelu – przy pierwszym pobraniu). Przed galą warto pobrać po jednym dokumencie w `ar`, `hi`, `bn`,
   `zh-hans` i obejrzeć je – tłumaczenia są maszynowe.
4. „Lista na galę (PDF)” i „Eksport CSV” – z nazwiskami, każde pobranie w audycie (`medals.exported`).
5. Publiczne strony: `/results/<etap>/medals/` (filtr `?country=`; kraj przy wierszu tylko w trybie
   `CODE` albo przy nazwisku opublikowanym za zgodą w trybie imiennym – nie przy „inicjałach i szkole”)
   i `/results/<etap>/countries/` (`?sort=medals`; suma i średnia punktów tylko dla krajów z co najmniej
   3 wynikami, przy publikacji „tylko awansujący” – wyłącznie z wyników nagrodzonych); odnośniki pojawiają
   się na `/results/<etap>/` po ogłoszeniu.

Korekta po ogłoszeniu: „Odmroź medale” (z uzasadnieniem w audycie) → zmiany → ponowne ogłoszenie.
Dyplom medalowy, którego rodzaj nie zgadza się z ogłoszoną nagrodą (albo gdy medale są odmrożone),
jest **nieaktualny**: strona `/dyplomy/<kod>/` mówi to wprost, a w „Moich dyplomach” ucznia go nie ma
(pobranie – 404). Wiersz rejestru zostaje, a „Wystaw dokumenty” wypisuje numery takich dyplomów.

### 37.4. Limit żądań i wycofanie

Czynności ekranu medali (także usunięcie ręcznej zmiany oraz pobrania CSV, PDF i ZIP) mają limit `medals`
(120/h, `REST_FRAMEWORK["DEFAULT_THROTTLE_RATES"]`).
Wyłączenie flagi ukrywa ekrany i strony publiczne (404) i przywraca polski skład zaświadczeń
`UCZESTNIK`; dane (`MedalScheme`, `MedalOverride`, `CertificateLanguage`) zostają. Migracje są
odwracalne.

## 38. Sieć absolwentów i mentoring (ALUM-01, `docs/tasks/ALUM-01.md`)

Funkcja jest za flagą konkursu **`alumni`** (domyślnie wyłączona) i nie ma jej w ekranie
„Ustawienia konkursu” – to nowa czynność przetwarzania na podstawie zgody i kontakt dorosłych
mentorów z małoletnimi, więc włącza ją operator po decyzji organizatora (jak forum, § 6.4):

```sh
docker compose exec web python manage.py shell -c "from apps.tenancy.models import Competition as C; c=C.objects.get(slug='kwantowa'); c.feature_flags={**(c.feature_flags or {}), 'alumni': True}; c.save(update_fields=['feature_flags'])"
```

Po włączeniu koordynator ustawia w `/coordinator/alumni/`: kto może dołączyć (domyślnie finaliści),
mentoring (domyślnie wyłączony) i publiczną ścianę (domyślnie wyłączona). Mentoring wymaga
włączonych Wiadomości (`/coordinator/chat/settings/`).

**Wdrożenie:** migracje `alumni.0001_initial` i `alumni.0002_review_safeguards` (nowe tabele
i kolumny wyłącznie w `alumni_*`, bez zmian w istniejących), nowy segment
adresu `/alumni/` w kontrakcie tras (`backend/djcms_contract/app_routes.*` – generator Caddy'ego
wkleja go przy wdrożeniu, § 23), nowy zakres limitu `alumni` w `REST_FRAMEWORK`. Nic do zrobienia
ręcznie poza ewentualnym włączeniem flagi.

**Retencja:** aktywna zgoda absolwenta (profil nieukryty, konto aktywne) wstrzymuje **pełną**
anonimizację konta (`apps.accounts.retention`, przeszkoda „należy do sieci absolwentów (zgoda)” na
ekranie `/coordinator/retention/`, sprawdzana **po** reklamacjach i nieogłoszonych wynikach). Przebieg
retencji robi wtedy **minimalizację** (`apps.alumni.services.minimise_participant`, wpis audytu
`account.minimised_by_retention`): czyści telefon, szkołę (nazwę i powiązania ze słownikami), region
i województwo, klasę, adresy opiekuna szkolnego i rodzica oraz dzień urodzenia (zostaje rocznik).
Zostają imię, nazwisko, adres e-mail, kod publiczny, wpisy do etapów i dyplomy (z nich liczą się
osiągnięcia) i wiersze sieci. Pełnoletność potrzebna regułom mentoringu jest zapisana na profilu
absolwenta (`adult_confirmed_at`). Wycofanie zgody, ukrycie profilu albo wyłączenie flagi przywraca
zwykłą retencję przy najbliższym przebiegu nocnym.

**Co dzieje się z danymi po wyłączeniu flagi (dokładnie):** adresy `/alumni/…`, katalog, prośby,
zaproszenia i ekrany koordynatora dają 404; `/me/alumni/` zostaje **wyłącznie** dla osób z profilem
i pokazuje jedno – wycofanie zgody (działa także przy wyłączonej fladze). Profile, dowody zgody,
relacje i zgłoszenia zostają w bazie bez zmian, ale nikomu nie są pokazywane ani używane (nie ma
zaproszeń, statystyk ani katalogu). Rozmowy mentorskie w Wiadomościach są tylko do odczytu („Organizator
wstrzymał mentoring”) – sprawdzenie kosztuje jedno zapytanie przy wiadomości P2P wyłącznie w konkursie,
który flagę **kiedyś** zapisał (konkurs, który jej nigdy nie włączał, nie płaci nic). Wstrzymanie
retencji przestaje działać – przy najbliższym przebiegu przeterminowane konta są anonimizowane, a wraz
z nimi znikają profile absolwentów (`erase_for_user`). Ponowne włączenie flagi przywraca wszystko
w stanie sprzed wyłączenia.

**Dokumentacja bezpieczeństwa mentoringu:** strony relacji, daty, kanał, powód zakończenia, notatka
organizatora, zgłoszenia (także automatyczne: wzorce danych kontaktowych w notatce, zmiana daty
urodzenia osoby w otwartej relacji, rozmowa szyfrowana pod wymuszoną moderacją) i wpisy dziennika
zdarzeń zostają do anonimizacji kont stron. Przy anonimizacji znika notatka prośby, treść zgłoszeń tej
osoby i zapisana przy akceptacji data urodzenia mentee. **Zakończonej relacji nie da się wznowić**
(także koordynatorowi): mentee wysyła nową prośbę, a po akceptacji rozmowa sprzed relacji znów
przyjmuje wiadomości na zasadach mentoringu.

**Zmiana treści zgody:** podbicie `ALUMNI_CONSENT_VERSION` (`apps/alumni/models.py`) usypia profile
z poprzednią wersją (znikają z katalogu, ściany i zaproszeń) do czasu potwierdzenia nowej treści na
`/me/alumni/`. Dowód zgody zapisuje wersję, język i skrót SHA-256 pokazanej treści.

**Moderacja mentoringu:** wiadomości rozmów mentorskich trafiają do istniejącej kolejki
`/coordinator/chat/moderation/` (premoderacja przy małoletnim mentee i zasadzie „ta sama grupa
wiekowa” albo przy wyłączonych rozmowach uczestników; przy „bez ograniczeń” premoderacja pierwszych
5 wiadomości nowej pary, potem postmoderacja). Notatki próśb małoletnich i opisy mentorów widoczne dla
małoletnich czekają na akceptację w `/coordinator/alumni/mentoring/` i `/coordinator/alumni/`. Przy
włączonym mentoringu z małoletnimi organizator musi mieć dyżur moderacyjny.

**Definitywne wycofanie funkcji:** wyłączenie flagi (skutki wyżej) i – bo zgoda dotyczyła działającej
sieci – usunięcie profili (`AlumniProfile.objects.filter(participant__competition=c).delete()`).

## 39. Nadzór zdalny etapów online (PROC-01, `docs/tasks/PROC-01.md`)

Koordynator włącza nadzór **dla wybranego etapu online** (`Etapy → Nadzór zdalny`); uczeń przechodzi
w konsoli `/me/proctoring/<etap>/` zgodę, sprawdzenie sprzętu, (opcjonalnie) zdjęcie dokumentu
i nadaje kamerę do pokoju LiveKit; nadzorujący pracują w siatce `/proctoring/<etap>/`. Serwer LiveKit,
klucze i webhook – **te same, co webinary** (§ 36). Bez flagi `proctoring` nic się nie zmienia: adresy
404, bramka treści etapu i strażnicy w serwisach wysyłki i testu nie robią zapytań.

### 39.1. Włączenie (kolejność)

1. Wdrożenie z migracjami `proctoring.0001`–`0002` (obraz kompiluje też `apps/*/locale/`).
2. Serwer LiveKit wg § 36 – przy nadzorze **wariant (a)** (osobna maszyna, § 39.3). Webhook ten sam
   (`/integrations/livekit/webhook/`); nadzór używa `participant_joined/left`,
   `track_published/unpublished`, `egress_ended`.
3. Nagrywanie (tylko gdy organizator je włączy): polityka konta egress w MinIO obejmuje także
   `submissions/proctoring/*` – zaktualizuj ją z `deploy/livekit/policy-egress.json`
   (`mc admin policy create local egress-livekit policy-egress.json` → `mc admin policy attach …`)
   i ustaw w `egress.yaml` `cpu_cost.track_cpu_cost` (komentarz w przykładzie).
4. Restart `web worker beat` (zadanie beat `proctoring-purge`, 03:40 – retencja nośników i zdjęć).
5. Flaga konkursu `proctoring` w `/admin/` (`feature_flags`) – **po** decyzji organizatora i ocenie
   skutków (DPIA, `docs/PODRECZNIK-ORGANIZATORA.md` § 10m), aktualizacji polityki prywatności
   (sekcja „Nadzór zdalny”), wzoru zgody opiekuna i regulaminu etapu.
6. Okna w strefach (TZ-01): gdy w instalacji jest `apps.time_windows`, nadzór bierze okno ucznia
   **sam** (`apps.time_windows.access.effective_window` → `opens_at`, `deadline_at` + tolerancja
   etapu). `PROCTORING_WINDOW_ADAPTER` zostaje wyłącznie na inny, własny kalendarz.
7. Próba generalna na etapie testowym (rodzaj „Runda”) z dwoma kontami uczniów i jednym nadzorującym:
   siatka, wiadomość, incydent, raport, (gdy włączone) nagranie; awaria – zatrzymaj LiveKit i sprawdź
   zachowanie `block`/`allow`.

Zmienne (`.env`, opcjonalne): `PROCTORING_LEAD_MINUTES` (30), `PROCTORING_GRACE_MINUTES` (30),
`PROCTORING_RETENTION_DAYS` (30), `PROCTORING_MAX_RETENTION_DAYS` (180), `PROCTORING_WINDOW_ADAPTER`,
`PROCTORING_UNPROCTORED_AFTER_FAILURES` (3), `PROCTORING_LATE_START_MINUTES` (15).

### 39.2. Bezpieczeństwo – jak to działa

- **Bramka** (`ProctoringGateMiddleware`): w oknie etapu z nadzorem PDF zadania, wysyłka (WWW i API),
  start i strona testu (oraz – po scaleniu TR-01 – tłumaczenia zadań) widzą wyłącznie uczniowie etapu
  z gotową sesją i personel (koordynator, komisja). Niezalogowany – logowanie albo 403, zalogowany bez
  zgłoszenia – 403. Konto liczone w kolejności DRF (token przed sesją). Wysyłka rozwiązania i start
  testu powtarzają regułę w serwisach (druga linia obrony).
- **Pokoje per grupa**: `proc-<konkurs>-<klucz>-<grupa>`; grupa = `a<przydział>` (uczeń przydzielony
  koordynatorowi albo członkowi komisji – także uczeń delegacji), `d<delegacja>` (uczeń delegacji bez
  przydziału albo przydzielony swojemu opiekunowi), `m` (bez przydziału). Token nadzorującego otwiera
  **jeden** pokój; opiekun drużyny – wyłącznie pokój swojej delegacji, członek komisji – pokoje swoich
  uczniów. Grupa `m` powyżej 250 osób – ostrzeżenie na ekranie koordynatora (rozdziel uczniów).
- Uczeń: `canSubscribe=false`, `canPublishData=false`, `canPublishSources` = kamera (+ ekran/mikrofon,
  gdy wymagane), pusta nazwa. Nadzorujący: `hidden`, bez nadawania. Wiadomości przez serwer (`SendData`).
- **Wyproszenia** (`RoomService/RemoveParticipant`): wycofanie zgody i anonimizacja konta – uczeń
  (i stop aktywnych nagrań); odpięcie przydziału – nadzorujący i jego uczniowie (wracają z nowym
  tokenem do nowego pokoju); odwołanie opiekuna w DEL-01 – sygnał wyprasza go z pokoju delegacji;
  zmiana przydziału / „Rozdziel” – uczeń ze starego pokoju.
- **Zgoda** ważna tylko dla bieżącej wersji **i ustawień etapu** (nagrywanie, mikrofon, ekran, zdjęcie –
  w skrócie dowodu); zmiana ustawień = nowa zgoda. Niepełnoletni: potwierdzona online zgoda opiekuna,
  sprawdzana przy każdym tokenie i w bramce (wycofana – gasi zgodę na nadzór), plus oświadczenie
  ucznia o wiedzy i zgodzie opiekuna na nadzór.
- **Praca bez nadzoru**: domyślnie **`block`**. Przy `allow` – wyłącznie gdy serwer nieskonfigurowany,
  nieosiągalny dla platformy albo po `PROCTORING_UNPROCTORED_AFTER_FAILURES` zgłoszonych nieudanych
  połączeniach; odmowa/odłączenie kamery – prośba o alternatywę. Powód widać w siatce, raporcie i CSV.
- Limity per konto: `proctoring_token` 60/h, `proctoring_coordinator_token` 1200/h (przełączanie
  ~100 grup w IQO), `proctoring_action` 600/h, `proctoring_client` 600/h – odpowiedź 429 w JSON-ie.
- Nagrania (Track Egress, WebM, bez transkodowania): `submissions/proctoring/<konkurs>/<klucz>/<pseudonim>/…`,
  odczyt adresem na 15 min, wyłącznie koordynator i komisja odwoławcza, audyt `proctoring.recording_viewed`.

### 39.3. Pojemność – szacunek dla 300 uczniów (kamera 320×240, 10 kl./s)

| Pozycja | Szacunek |
|---|---|
| Strumień kamery (VP8, limit 150 kb/s, bez simulcastu) | ~100–150 kb/s + ~10 % narzutu RTP/SRTP |
| Wejście do SFU, 300 kamer | **~45–50 Mb/s** |
| Wyjście do nadzorujących (np. 15 osób × 20 kafli widocznej strony) | ~45 Mb/s (+3–4 Mb/s na każdą stronę 24 kafli koordynatora) |
| Ekran (gdy wymagany; 2 kl./s, ≤ 300 kb/s) | +~90 Mb/s wejścia przy 300 uczniach; wyjście tylko „na żądanie” |
| Mikrofon (gdy wymagany; Opus) | +~30 kb/s na ucznia; nadzorujący odbiera dźwięk jednego kafla naraz |
| Transfer w etapie 3 h (sama kamera) | ~60 GB wejścia + ~60 GB wyjścia |
| Nagrania (tylko przy `record`) | ~65 MB/h na ucznia → **~60 GB** na etap 3 h × 300 uczniów |
| Platforma (Django) | puls 300/min (5 żądań/s), odpytanie wiadomości co 20 s (~15 żądań/s), webhooki w falach przy starcie |

Zalecenie: **osobna maszyna LiveKit 8 vCPU (dedykowane, nie VPS z „steal” – § 36.1), 8–16 GB RAM,
łącze ≥ 500 Mb/s symetryczne**; SFU przy tak niskich przepływnościach ma duży zapas CPU (przekazuje
pakiety, nie koduje). Pokoje per przydział/delegację rozkładają się na węzły klastra (Redis). Porty:
przy kilkuset uczestnikach zakres 50000–50100 nie wystarczy – ustaw `rtc.udp_port` (multipleksowanie
UDP na jednym porcie) albo szerszy zakres i zaporę. Nagrywanie: Track Egress nie transkoduje, ale każdy
egress to osobny proces – na 300 nagrań naraz zaplanuj 2–3 węzły egress (8 vCPU / 16 GB,
`track_cpu_cost` 0.1–0.2) i **próbę obciążeniową** przed etapem; ~60 GB w buckecie na etap.

### 39.4. Awarie, retencja i wyłączenie

- LiveKit niedostępny w trakcie etapu: `block` (domyślne) – treść zamknięta, koordynator zatwierdza
  alternatywę uczniom, którzy zgłoszą się w konsoli; `allow` – „Kontynuuj bez nadzoru” z powodem.
- Awaryjnie: zdjąć flagę `proctoring` (bramka znika natychmiast) albo przestawić etap na `allow`.
- Retencja: beat `apps.proctoring.tasks.purge_expired` (codziennie) – zdjęcia dokumentu po etapie,
  nagrania, dziennik, wiadomości i uwagi do prośby o alternatywę 30 dni po wynikach i oknie reklamacji;
  ręcznie – `docker compose exec web python manage.py shell -c "from apps.proctoring.services import purge_expired; print(purge_expired())"`.
  Wstrzymanie usunięcia ucznia – pole „powód wstrzymania” na ekranie nadzoru etapu.

### 39.5. Rozmowy etapu w LiveKit i nadzór rozmowy (STAGE-LK-01)

- Etap-rozmowa z dostawcą `livekit` (§ 25.9) używa tego samego serwera i webhooka; adres pokoju przy
  zapisie to `livekit://olimpiada-…` (identyfikator, nie link). Nowa migracja: `competitions.0034`
  (lista wyboru dostawcy).
- Uprawnienia LiveKit odwzorowują Jitsi: każda rola nadaje i odbiera; **żaden token przeglądarki
  nie ma `roomAdmin`** – moderator (koordynator, aktywna komisja) wydaje polecenia przez platformę
  (odbierz/oddaj głos, usuń, wpuść ponownie; `…/room-control/`, limit `interview_control` 600/h,
  audyt `interview.room_control` z pseudonimem osoby). Token ważny w oknie terminu.
- Przed każdym tokenem (rozmowa, próba sprzętu, pokoje nadzoru `proc-…`) platforma woła
  `RoomService/CreateRoom` (idempotentnie) – serwer ma `room.auto_create: false`; awaria = 502.
- Decyzje moderatora przeżywają ponowne wejście: osoba usunięta nie dostaje nowego tokenu na ten
  termin, osoba bez głosu – token bez nadawania, dopóki moderator nie kliknie „Wpuść ponownie” /
  „Oddaj głos” (lista na stronie pokoju moderatora).
- Próba sprzętu ma **osobny pokój na zapis** (`…-b<zapis>-test`; komisja – `…-s<konto>-test`) – uczniowie
  jednego terminu nie spotykają się bez moderatora i bez nadzoru.
- `livekit://…` jest zawsze pokojem platformy (nigdy linkiem w ekranach i listach); bez serwera
  wejście odpowiada „Serwer wideo nie odpowiada” (502), a nie 404.
- Nagrywania pokoi rozmów **nie ma** (jak w Jitsi), chyba że etap ma nadzór z `record` – wtedy
  nagrywana jest kamera ucznia **z ważną zgodą** (zgoda obejmuje `record`; włączenie nagrywania
  w trakcie wymaga nowej zgody), nigdy ucznia z zatwierdzoną alternatywą; sesji nadzoru nie zakłada
  webhook (Track Egress, retencja § 39.4).
- Zmiana dostawcy etapu z LiveKit przy włączonym nadzorze – odmowa w formularzu; etap, który przestał
  być LiveKit (np. z `/admin/`), ma nadzór ignorowany.
- Pojemność: rozmowa to kilka osób w pokoju – pomijalne obciążenie wobec § 39.3.

## 40. Notatniki kwantowe: JupyterLite i piaskownica (QC-01, `docs/tasks/QC-01.md`)

Zadania z notatnikiem Jupytera w przeglądarce i sprawdzaniem automatycznym. Trzy części, każda
z innym krokiem operatora:

| Część | Gdzie | Krok operatora |
|---|---|---|
| JupyterLite (statyczne, ~40 MB na dysku, do ~19 MB po kompresji przy pierwszym otwarciu) | etap `notebook-lab` w `backend/Dockerfile` → `/app/notebook_lab_dist` → `entrypoint.sh` kopiuje do `staticfiles/notebook-lab/<BUILD_ID>/` | nic – buduje się z obrazem (sieć **w czasie budowy**: PyPI, GitHub, cdn.jsdelivr.net; w czasie działania żadnej) |
| CSP ścieżki laboratorium | fragment `(notebook_lab)` w `deploy/Caddyfile`, `import notebook_lab` w każdym bloku aplikacji | nic – krok 4/8 wdrożenia (§ 23) przeładowuje proxy |
| Piaskownica `notebook-runner` i worker oceny `notebook-worker` (kolejka Celery `notebooks`) | `docker-compose.yml`, profil `notebooks`, wolumen `notebook_spool` (tylko te dwie usługi) | **dopisać** `COMPOSE_PROFILES=notebooks` w `.env` (obok `djcms`: `COMPOSE_PROFILES=djcms,notebooks`) |

### 40.1. Włączenie

1. `.env` serwera: `COMPOSE_PROFILES=notebooks` (z przecinkiem, jeśli jest już `djcms`), opcjonalnie
   `NOTEBOOK_RUNNER_SLOTS` (domyślnie 2 zadania naraz) i `NOTEBOOK_RUNNER_MEMORY_MB` (768).
   `NOTEBOOK_RUNNER_MEMORY_MB` jest **górną granicą operatora**: limit zadania to
   `min(wartość nadzorcy, limit z ustawień zadania, sufit 2048)`, więc zadanie z ustawionym 1024 MB
   dostanie 768 MB, dopóki nie podniesiesz tej zmiennej (pamiętaj o `mem_limit: 1536m` kontenera
   przy kilku slotach). Tak samo czas: `NOTEBOOK_RUNNER_WALL_SECONDS` (75), `…_CPU_SECONDS` (60).
2. Wdrożenie (`scripts/deploy.sh`) – zbuduje obraz z JupyterLite i podniesie `notebook-runner`
   oraz `notebook-worker`. Ręcznie: `docker compose up -d notebook-worker notebook-runner`.
   **Od wydania z poprawkami po przeglądzie** zadania oceny idą na kolejkę Celery `notebooks`, którą
   obsługuje wyłącznie `notebook-worker` (jeden proces, `mem_limit 768m`, krótkie limity czasu zadań
   60/75 s i 90/120 s); główny `worker` (`-Q default,scan,mail`) nie ma już wolumenu `notebook_spool`.
   Po aktualizacji ze starszej konfiguracji: `docker compose up -d worker notebook-worker`
   (worker traci wolumen, nowy worker wstaje).
3. Flaga konkursu `quantum_notebooks` w `/admin/` (Konkursy → przełączniki), jak `ai_grading`.
4. Sprawdzenie (wyłącznie odczyt):

```sh
docker compose ps notebook-runner notebook-worker   # oba "healthy" (runner: znacznik życia < 60 s)
docker compose logs --tail 5 notebook-runner        # "notebook runner: spool /spool, 2 slot(s), uid switching True"
docker compose exec web cat staticfiles/notebook-lab/current.json   # build_id, rozmiary, licencje
curl -sI https://<domena>/static/notebook-lab/<build_id>/lab/index.html | grep -i content-security
docker compose exec web python manage.py check      # notebooks.E001 = NOTEBOOK_RUNNER_INLINE w produkcji
```

Bez profilu `notebooks` wszystko poza sprawdzaniem działa (notatnik w przeglądarce, oddawanie
`.ipynb`), a przebiegi oceny kończą się po `limit + 60 s` błędem „środowisko sprawdzania nie
odpowiedziało na czas” – nic nie wisi.

### 40.2. Izolacja piaskownicy (co gwarantuje kontener)

`network_mode: none`, `read_only`, tmpfs `/tmp` z `noexec,nosuid,nodev` (512 MB), **bez** `env_file`
(żadnego sekretu w środowisku), `cap_drop: ALL` + `SETUID, SETGID, KILL`, `no-new-privileges`,
`pids_limit: 128`, `mem_limit: 1536m`, `cpus: 2`. Nadzorca (root bez innych uprawnień) uruchamia
każde zadanie jako **losowy, nieużywany w tej chwili UID** z puli `60000 … 109999` bez grup,
z limitami `setrlimit`; czas ścienny i `killpg` pilnuje nadzorca, a **po każdym zadaniu** uruchamia
jako ten UID sprzątanie: `kill(-1, SIGKILL)` (każdy proces tego UID, także taki, który wyszedł
z grupy procesów) i usunięcie plików tego UID w `/tmp`. Resztki zadania (gdyby sprzątanie zawiodło)
należą do innego UID niż następne zadanie. Wolumen `notebook_spool` (`2770`, grupa workera) widzi
`notebook-worker` i nadzorca – dziecko nie. Healthcheck: pętla nadzorcy dotyka
`/tmp/notebook-runner.heartbeat` co pół sekundy; starszy niż 60 s = `unhealthy`.

Hak audytowy w dziecku (sieć, podprocesy, `fork`, `ctypes`, wątki, pliki, rozszerzenia natywne
spoza bibliotek) to **obrona w głąb, a nie granica bezpieczeństwa** – Python sam to zastrzega, a kod
ucznia działa w tym samym procesie co hak. Granicą są kontener i osobny UID z limitami; hak daje
czytelne błędy i utrudnia nadużycia. Szczegóły w `apps/notebooks/runner/__init__.py`.

Ocena wyników (symulacja obwodu ucznia w `notebook-worker`) ma budżet: koszt `Σ 2^(n+k)` po
operacjach liczony przed symulacją, najwyżej 2·10⁸ na artefakt i 10⁹ na przebieg – obwód ponad
budżet kończy test błędem „obwód za duży do oceny” bez liczenia (`docs/tasks/QC-01.md` § 5).

Odbiór z 4.10.2026 (lokalnie, obraz z pierwszej wersji – stałe UID slotów, przed losowaniem UID
i sprzątaniem; ustawienia kontenera jak w compose): dziecko UID 60001 bez grup; `socket`, `os.fork`, `ctypes.CDLL`, zapis do `/app`, listowanie `/spool` –
odmowa; pętla nieskończona – zabita po limicie. Bez haka (proces jako 60000 w sieci `none`):
`/spool` – `Permission denied`, `1.1.1.1` – `Network is unreachable`, `redis`/`db` – brak nazwy.

### 40.3. Rozwiązywanie problemów

- **„Środowisko sprawdzania jest niedostępne”** – `notebook-worker` nie widzi `/spool` albo nie
  działa wcale (zadania czekają w kolejce `notebooks`; beat zamyka przebiegi `PENDING` starsze niż
  30 minut tym komunikatem): `docker compose ps notebook-worker`, `docker compose up -d notebook-worker`.
  Po naprawie – „Przelicz wszystko” w wynikach zadania.
- **„…nie odpowiedziało na czas”** – `notebook-runner` nie działa albo nie nadąża:
  `docker compose ps notebook-runner`, `docker compose logs notebook-runner`; więcej slotów
  `NOTEBOOK_RUNNER_SLOTS` (każdy slot to do `NOTEBOOK_RUNNER_MEMORY_MB` pamięci).
- **Przeliczenie po awarii** – koordynator: „Przelicz wszystko” w wynikach zadania; zgubione
  przebiegi `RUNNING` beat domyka po 15 minutach (`notebooks-pump`).
- **Laboratorium „nie jest zainstalowane”** – obraz bez etapu `notebook-lab` albo `web`
  wystartował z `RUN_COLLECTSTATIC=0`: `docker compose restart web`.
- **Uczestnik widzi „Select Kernel” z samym „No Kernel”** – karta laboratorium ładowała się w tle
  (JupyterLab nie odświeża listy jąder w ukrytej karcie). Nie jest to błąd serwera: *Kernel → Change
  Kernel… → Python (Pyodide)* albo odświeżenie karty (podręcznik uczestnika § 3a).

### 40.4. Aktualizacja JupyterLite / Pyodide

Wersje są przypięte w `backend/apps/notebooks/labbuild/` – `requirements.in` → `requirements.txt`
(`uv pip compile --generate-hashes`), `pyodide.json` (wersja, adres i SHA-256 rdzenia; pakiety
z `pyodide-lock.json`). Wersje muszą pasować do tabeli zgodności `jupyterlite-pyodide-kernel`
(0.8.x ↔ Pyodide 314.x), a NumPy w `backend/pyproject.toml` – do linii NumPy tej wersji Pyodide
(testy widoczne w przeglądarce i ukryte na serwerze liczy ten sam kod). Nowa budowa = nowy
`BUILD_ID` w adresie, więc pamięć podręczna przeglądarek (`immutable`) nie przeszkadza; praca
uczniów w IndexedDB zostaje (stała nazwa magazynu).

### 40.5. Dev i testy

- Laboratorium lokalnie: `docker build --target notebook-lab -t notebook-lab backend`, potem
  `docker create --name nl notebook-lab`, `docker cp nl:/opt/notebook-lab backend/notebook_lab_dist`,
  `docker rm nl`. Przy `DJANGO_DEBUG=1` WhiteNoise podaje katalog spod `/static/notebook-lab/` z tą
  samą polityką CSP (`apps/web/middleware.py`). Uwaga na `manage.py runserver`: jego własna obsługa
  `/static/` omija middleware, więc laboratorium przychodzi **bez** polityki i COOP/COEP – do odbioru
  laboratorium `runserver --nostatic` (albo gunicorn jak w compose).
- Sprawdzanie bez kontenera piaskownicy: `NOTEBOOK_RUNNER_INLINE=1` (wyłącznie z `DJANGO_DEBUG=1`;
  przy `DEBUG=0` start zatrzymuje `notebooks.E001`). Testy używają tego trybu.
- Kolejka `notebooks` w dev: `docker compose --profile notebooks up -d notebook-worker`
  (`docker-compose.dev.yml` montuje mu `./backend` jak pozostałym) – bez tego zadania oceny czekają
  w Redisie, a dev-owy `worker` (`-Q default,scan,mail`) ich nie weźmie. Doraźnie można też
  uruchomić `docker compose exec worker celery -A config worker -Q notebooks -c 1` (z trybem inline).
- Testy zgodności `docker-compose.yml` i `deploy/Caddyfile` w CI (`CI=true`) **nie** dają się pominąć –
  brak pliku to błąd. Testy z prawdziwym Qiskitem (`*_with_real_qiskit`) w CI są pominięte z powodem
  `QISKIT-PARITY` (Qiskit nie jest zależnością); uruchom je w obrazie z `pip install qiskit` przy
  zmianach `backend/qclab` (obraz nie ma systemowego pipa od SEC-02 – najpierw
  `docker compose exec -u root web python -m ensurepip`).

### 40.6. Personel bez laboratorium; osobny host laboratorium (§ 40.7)

Bez `NOTEBOOK_LAB_HOST` (§ 40.7) laboratorium działa na domenie serwisu, więc kod z notatnika wykonuje się w przeglądarce osoby,
która je otworzyła, w originie serwisu. Polityka CSP ścieżki laboratorium (źródła zawężone do
`/static/notebook-lab/` i `/notebook-starter/`, `form-action 'none'`, COOP/COEP) blokuje z niego API,
panele i formularze serwisu, ale to nie jest pełna izolacja.

Co blokuje polityka w tej samej domenie (odbiór w przeglądarce 4.10.2026, `docs/tasks/QC-01.md`
§ 3.3a): `fetch`/XHR/obrazy do `/api/`, `/me/`, `/coordinator/` i obcych hostów – ze strony i z workera
jądra (żądanie nie wychodzi), formularze (`form-action 'none'`), osadzanie w ramce; serwer dodatkowo
odrzuca (403) żądania zmieniające stan, `/api/` i żądania skryptowe (`Sec-Fetch-Dest: empty`)
z `Referer` laboratorium (pas bezpieczeństwa – `Referer` da się wyciąć). COOP `same-origin` + COEP
`require-corp` dają `crossOriginIsolated`: okna serwisu otwarte z laboratorium trafiają do innej grupy
kontekstów, a jądro synchronizuje pliki przez `SharedArrayBuffer` bez service workera – **nie zdejmuj
COEP**, bo bez niego (i bez działającego service workera) pliki zapisane z Pythona nie trafią do
JupyterLab. Czego polityka **nie** blokuje: odczytu magazynów całego originu (`localStorage`,
IndexedDB, ciasteczka bez `HttpOnly`, np. `csrftoken`), nawigacji karty na dowolny adres (w tym obcy –
dane mogą wyjść w adresie) i zwykłych nawigacji GET do stron serwisu. Dlatego flaga
`quantum_notebooks` jest domyślnie wyłączona, a ekrany koordynatora pokazują ostrzeżenie.

**Stan obecny (decyzja koordynatora):** laboratorium otwierają **wyłącznie konta uczestników bez
żadnej roli personelu** (superużytkownik, `is_staff`, koordynator, recenzent, komisja, opiekun
szkolny, opiekun delegacji – w **którymkolwiek** konkursie instalacji). Personel dostaje podgląd
notatnika tylko do odczytu (nic się nie wykonuje; HTML/JS z wyjść pominięte). Operator nie ma tu nic
do zrobienia, ale: **nie nadawaj ról personelu kontom, z których ktoś rozwiązuje zadania** – po
nadaniu roli laboratorium znika z tego konta (osoba testująca zadania potrzebuje osobnego konta
uczestnika).

**Naprawa: osobny host laboratorium (QC-02, § 40.7).** Zbudowana, włączana jedną zmienną
`NOTEBOOK_LAB_HOST` – opis wyżej dotyczy instalacji **bez** niej. Z nią magazyny originu serwisu
(`csrftoken`, `localStorage`, IndexedDB) są poza zasięgiem kodu z notatnika, a serwis odrzuca żądania
z laboratorium. Subdomena `lab.<domena>` (DNS już jest) zostawia ryzyka „same-site”: kod z notatnika
może **podrzucić** ciasteczko z `Domain=<domena>` na ~400 dni – podrzucony `csrftoken` to 403 na każdym
formularzu serwisu (DoS), podrzucony `sessionid` – wylogowanie albo cudza sesja; obrona CSRF opiera
się na `Origin`. Te skutki łatają warstwy z § 40.7 (prefiks `__Host-`, wygaszanie duplikatów, strażnik
także w djcms), ale **zalecany jest wariant z osobną domeną rejestrowalną** (np. `olimpiada-lab.pl`),
przy którym podrzucenie jest niemożliwe. Bramka ról zostaje (zdjęcie – osobna decyzja po odbiorze).

### 40.7. Laboratorium na osobnym hoście (QC-02, `docs/tasks/QC-02.md`)

**Co robi `NOTEBOOK_LAB_HOST=<host>`** (`.env`; czytają ją Django i `scripts/render_caddyfile.sh`):

- Caddy: nowy blok `<host>` na końcu `caddy/Caddyfile` – wyłącznie `/static/notebook-lab/*` (pliki
  z wolumenu statycznego, nagłówki fragmentu `(notebook_lab)`: CSP zawężona do ścieżki, COOP/COEP/CORP)
  i `/notebook-starter/*` (do `web`); reszta 404; `Referrer-Policy: strict-origin`; bez strony prac
  technicznych. Bloki serwisu (domena główna, `EXTRA_DOMAINS`, `*.`) importują `notebook_lab_moved`:
  ścieżka laboratorium → **302** na `<host>`, `/notebook-starter/*` → 404,
- Django: host w `ALLOWED_HOSTS`, **nie** w `CSRF_TRUSTED_ORIGINS`; `NotebookLabHostMiddleware` robi
  ten sam rozdział hostów (druga zapora, jedyna w dev); notatnik startowy na `<host>` bez sesji –
  podpisany token (osobna sól, ważny 2 h) i bramki uczestnika na bieżącym stanie konta;
  `NotebookLabRequestGuardMiddleware` odrzuca (403) na hostach serwisu każde żądanie z `Origin`/`Referer`
  hosta laboratorium poza zwykłą nawigacją GET – także gdy wzorzec `https://*.<domena>` uznałby ten
  origin za zaufany dla CSRF,
- strona zadania podaje adresy bezwzględne na `<host>` (laboratorium i „Pobierz notatnik startowy”),
  ramka ostrzeżenia koordynatora podaje host; etykieta `lab` jest zarezerwowana dla konkursów.

**Ciasteczka:** wszystkie ciasteczka aplikacji są host-only (`sessionid`, `csrftoken`, `django_language`,
`djcms_*`, `olimpiada_maintenance_bypass` – bez `Domain`), więc `<host>` ich nie dostaje (test
`apps/notebooks/tests/test_labhost.py::test_platform_cookies_are_host_only`). **Nie ustawiaj**
`SESSION_COOKIE_DOMAIN`/`CSRF_COOKIE_DOMAIN`. Wyjątek: ciasteczka Google Analytics `_ga*` (po zgodzie)
leżą na domenie rejestrowalnej i w wariancie `lab.<domena>` widzi je laboratorium (pseudonimowy
identyfikator, nie sekret).

**Podrzucone ciasteczka (wariant `lab.<domena>`, przegląd QC-02 M1/M2):**

- produkcja z `NOTEBOOK_LAB_HOST` ma ciasteczka **`__Host-sessionid`** i **`__Host-csrftoken`**
  (`config/settings/production.py`) – tych laboratorium nie podrzuci. **Włączenie wylogowuje
  wszystkich jeden raz** (stara nazwa nie jest przyjmowana – to ją da się podrzucić); po wyłączeniu
  – znowu raz. Polityka prywatności (strona CMS z listą ciasteczek) powinna wtedy podawać nowe nazwy,
- duplikat nazwy sesji/CSRF/języka w nagłówku `Cookie` (podrzucone obok prawdziwego) → jedno
  przekierowanie z wygaszeniem kopii z `Domain=<domena>`; w logu `web`: „Zdublowane ciasteczka … –
  wygaszam”. Powtarzający się wpis „mimo wygaszenia” = ktoś podrzuca z niestandardowymi atrybutami –
  żądanie idzie wtedy bez obu kopii (użytkownik widzi wylogowanie); pomoże wyczyszczenie ciasteczek
  domeny w przeglądarce,
- djcms ma ten sam strażnik i wygaszanie (`apps.pages.labguard`, zmienna `NOTEBOOK_LAB_HOST`
  przekazywana w `docker-compose.yml`) – inaczej wzorzec `https://*.<domena>` w jego CSRF
  przepuściłby zapis z laboratorium z podrzuconym `djcms_csrftoken`,
- żądania same-site zmieniające stan z `Origin: null` albo bez `Origin`/`Referer` (kod z notatnika
  wycina nagłówki) – 403, gdy laboratorium jest same-site z hostem żądania.

**Warianty – kompromisy:**

| | `lab.<SITE_DOMAIN>` | osobna domena (np. `olimpiada-lab.pl`) |
|---|---|---|
| DNS / koszt | nic (rekord `*.olimpiadakwantowa.pl` → 169.58.242.197, sprawdzone `nslookup` 5.10.2026) | zakup domeny + rekord A |
| magazyny serwisu, sesja, `csrftoken` | odcięte | odcięte |
| ciasteczka `Lax` serwisu na `fetch`/POST z laboratorium | **jadą** (same-site) – bronią CSP laboratorium, strażnik `Origin`, CSRF | nie jadą (cross-site) |
| podrzucenie ciasteczka na domenę nadrzędną (`sessionid` cudzej sesji) | **możliwe** – zostaje ostrzeżenie uczestników | niemożliwe |
| IQO (`iqo-official.org`) | cross-site już teraz | cross-site |

Zalecenie: **osobna domena** (wariant B) – kupić i przełączyć, zanim laboratorium zacznie służyć
w etapie z nagrodami. `lab.olimpiadakwantowa.pl` jest lepsze niż laboratorium w originie serwisu,
ale zostawia podrzucanie ciasteczek (DoS/fiksacja łatane warstwami wyżej, nie usunięte u źródła).

**Włączenie (produkcja):**

1. (tylko osobna domena) rekord A domeny laboratorium → IP serwera; `nslookup <host>`.
2. `.env`: `NOTEBOOK_LAB_HOST=lab.olimpiadakwantowa.pl` (sama nazwa, bez `https://` i portu).
3. `bash scripts/proxy_config.sh update && docker compose up -d web` – albo `scripts/deploy.sh`.
   Start `web` zatrzymuje `notebooks.E002`, gdy wartość nie jest nazwą hosta albo jest hostem serwisu,
   usługi platformy (`www.`/`dj.`/`live.`/`meet.`/`monitor.`/`errors.`/`s3.`, S3, Jitsi) lub – przy
   `migrate` – istniejącego konkursu. Uprzedź użytkowników o jednorazowym wylogowaniu (`__Host-`).
4. Sprawdzenie (odczyt):

```sh
curl -sI https://<host>/static/notebook-lab/<build_id>/lab/index.html | grep -iE 'content-security|cross-origin'
curl -sI https://<domena>/static/notebook-lab/<build_id>/lab/index.html | grep -i '^location'   # https://<host>/…
curl -sI https://<host>/ | head -1             # 404
curl -sI https://<domena>/notebook-starter/x/y.ipynb | head -1   # 404
```

5. Odbiór w przeglądarce (konto uczestnika): laboratorium pod `<host>`, jądro wstaje, notatnik
   startowy się wczytuje; w konsoli laboratorium `document.cookie` puste, `fetch('https://<domena>/me/',
   {credentials:'include'})` zablokowany przez CSP.

**Przełączaj przed etapem:** praca uczniów w IndexedDB jest per origin – po zmianie adresu notatniki
z poprzedniego originu nie są widoczne (pobrane `.ipynb` i oddane prace nie giną). **Wyłączenie:**
usuń zmienną i powtórz krok 3 (wynik generatora wraca bajt w bajt do QC-01).

**Dev:** `NOTEBOOK_LAB_HOST=lab.localhost:8000` przy `runserver --nostatic` na `localhost:8000`
(przeglądarki rozwiązują `*.localhost` lokalnie; port dopuszcza tylko Django, nie generator proxy).

## 41. Logowanie dwuskładnikowe personelu (SEC-01, `docs/tasks/SEC-01.md`)

Rozszerza § 5 (protokół TOTP, kody zapasowe, poczekalnia, reset) o **politykę wymogu dla personelu**,
okres przejściowy, blokadę konta, „zapamiętaj to urządzenie”, listy do właściciela i zawężenie resetu
cudzego 2FA personelu do superkoordynatora. Kod: `apps/staff_mfa/` + `apps/accounts/twofactor.py`.

### 41.1. Ustawienia (`/opt/olimpiada/.env`, wszystkie bez znaczenia przy `TWO_FACTOR_ENABLED=0`)

```ini
TWO_FACTOR_ENABLED=1                              # wyłącznik główny (§ 5), domyślnie 0
TWO_FACTOR_REQUIRED_ROLES=superkoordynator,admin  # role PLATFORMY – wymagane w każdym konkursie
TWO_FACTOR_GRACE_DAYS=14                          # okres przejściowy (dni)
TWO_FACTOR_REMEMBER_DAYS=7                        # „zapamiętaj to urządzenie” (0 = bez tej opcji)
```

Klucze ról: `superkoordynator`, `admin` (`is_staff`/superuser – dostęp do `/admin/`), `coordinator`
(także oficer logistyki), `team_leader`, `logistics` (przydział w logistyce finału, także obsługa
rejestracji), `reviewer`, `appeals`, `supervisor`. **`participant` jest odrzucany** – uczestnika
nie da się objąć wymogiem żadną drogą. Nieznany klucz jest pomijany z ostrzeżeniem w logu.

> **Uwaga przy aktualizacji `.env`:** pusta wartość `TWO_FACTOR_REQUIRED_ROLES=` (stara wartość
> z `.env.example`) **wyłącza** role platformy. Wpisz `superkoordynator,admin` jawnie.

Po zmianie: `docker compose up -d web worker beat`.

### 41.2. Polityka konkursu – `/coordinator/security/2fa/` („Raporty → Bezpieczeństwo logowania”)

- tryb **automatyczny** (domyślny, także bez zapisanego wiersza): konkurs z funkcją wrażliwą –
  tryb delegacji, `fees`, `onsite_logistics`, `proctoring` – wymaga 2FA od `coordinator`,
  `team_leader`, `logistics`; konkurs bez nich nie wymaga niczego ponad role platformy
  (Olimpiada Kwantowa bez płatności i logistyki: wymóg tylko dla superkoordynatora i `/admin/`),
- tryb **wybrane role**: dokładnie zaznaczone role konkursu (pusta lista = nic ponad platformę),
- okres przejściowy konkursu (puste = `TWO_FACTOR_GRACE_DAYS`, 0 = od razu, maks. 90),
- „pozwól zapamiętać urządzenie” (wyłączone = kod przy każdym logowaniu).

**Zmienia wyłącznie superkoordynator** (koordynator widzi samą politykę; POST = 403)
albo operator w `/admin/` (`staff_mfa → polityki 2FA konkursów`). Zapis: audyt `2fa.policy_changed`
(przed → po) i nowa wersja polityki – działające sesje liczą wymóg od następnego żądania.
Lista personelu (role, 2FA tak/nie, termin okresu przejściowego, odnośnik do konta) – **wyłącznie
dla superkoordynatora**: „kto nie ma 2FA” to lista najłatwiejszych celów.

### 41.3. Okres przejściowy i wymuszanie

- pierwsze żądanie konta objętego wymogiem bez urządzenia zakłada `TwoFactorGrace` (audyt
  `2fa.grace_started`); do terminu – baner na każdej stronie serwisu (także w motywie IQO),
- po terminie – poczekalnia „skonfiguruj” dla **całej** sesji (panel, `/cms/`, `/admin/`, `/api/`,
  także `/account/…`); wolno tylko `/account/2fa/…`, wylogowanie, preferencje i `/status/`,
- okres jest **jednorazowy**: wyłączenie 2FA ani reset go nie odnawiają (konto konfiguruje 2FA od razu
  po zalogowaniu hasłem). Wydłużyć go można wyłącznie zmianą `grace_days` w polityce konkursu,
- wymóg liczony per konkurs żądania: ten sam koordynator może musieć mieć 2FA na `iqo-official.org`,
  a nie musieć na olimpiadakwantowa.pl. Urządzenie jest jedno dla konta – kto je ma, podaje kod wszędzie,
- uczestnik nigdy nie dostaje banera ani poczekalni „skonfiguruj” (2FA włączone dobrowolnie działa jak dotąd),
- termin dla ról **platformy** (`superkoordynator`, `admin`) liczy się wyłącznie z
  `TWO_FACTOR_GRACE_DAYS` – polityka konkursu go nie wydłuży; przy rolach z obu źródeł – wcześniejszy,
- zmiana ról w trakcie sesji: nadanie roli personelu (grupa, `Membership`, przydział logistyki,
  opiekun delegacji) i zmiana przełączników konkursu podbijają wersję polityki – działające sesje
  liczą wymóg od następnego żądania. Znacznik „nie musisz” żyje najwyżej 10 min; konto bez żadnej
  roli personelu (uczestnik) nie czyta przy każdym żądaniu wersji z Redisa, więc rola nadana
  uczestnikowi zadziała u niego najpóźniej po 10 min,
- włączenie, wyłączenie i reset 2FA zamykają **inne** sesje konta (reset – wszystkie),
- po wdrożeniu SEC-01 każda sesja przechodzi bramkę od nowa (klucz sesji `2fa_passed` zamiast
  `2fa_verified`).

### 41.4. Bezpieczeństwo kodów

- **blokada konta**: 5 złych kodów w 15 min → 15 min blokady (w blokadzie nawet dobry kod jest
  odrzucany); audyt `2fa.locked`, list do właściciela, API `429 TWO_FACTOR_LOCKED`. Próba jest
  liczona **przed** sprawdzeniem kodu – równoległa seria nie przekroczy limitu. Licznik w Redisie –
  awaria Redisa wyłącza blokadę (błąd w logu, logowanie działa; limit `two_factor` 10/min per IP też
  stoi w Redisie),
- jednorazowość kodu TOTP (warunkowy `UPDATE`) i kodu zapasowego (`select_for_update`) odporna na
  równoległe żądania,
- wyłączenie 2FA i nowy komplet kodów (`/account/2fa/codes/regenerate/`) wymagają hasła **i** kodu,
- „zapamiętaj to urządzenie”: podpisane ciasteczko `2fa_trust` (`HttpOnly`, `SameSite=Lax`, `Secure`
  jak sesja), ważne wyłącznie w konkursie, który je wydał (konkurs pod prefiksem ścieżki dzieli
  ciasteczka z gospodarzem), unieważniane zmianą hasła, wyłączeniem i resetem 2FA oraz przyciskiem
  „Zapomnij wszystkie urządzenia” na `/account/2fa/` (audyt `2fa.devices_forgotten`); audyt `2fa.remembered`,
- ekrany 2FA: `Cache-Control: private, no-store`; pełnostronicowy cache ich nie dotyczy.

### 41.5. „Zgubiłem telefon” – reset przez organizatora

`Panel → Konta → (konto) → Logowanie dwuskładnikowe → Zdejmij drugi składnik`:

- konto **personelu** – rola z § 41.1 poza `supervisor` w **dowolnym** konkursie (grupy, `Membership`,
  przydział logistyki, opiekun delegacji, `is_staff`), także konto **zablokowane**: **wyłącznie
  superkoordynator**; koordynator widzi zdanie „wyłącznie superkoordynator”, POST = 403,
- wyjątek, gdy na platformie nie ma żadnego aktywnego superkoordynatora: koordynator może zresetować
  personel **swojego** konkursu – nigdy konto `admin`/superkoordynatora ani personel innego konkursu.
  Przy `migrate`/`manage.py check` pojawia się wtedy ostrzeżenie `staff_mfa.W002`,
- uczestnik i opiekun szkolny: koordynator, jak dotąd,
- zawsze: potwierdź tożsamość drogą inną niż e-mail z tego konta (§ 5.4); audyt `2fa.reset`; właściciel
  dostaje list – także na **poprzedni** adres, jeśli adres konta zmieniono w ostatnich 30 dniach;
  wszystkie sesje właściciela zostają zamknięte. Nadanie roli superkoordynatora: komenda
  `superkoordynator` (`--help`),
- **zmiana adresu e-mail** konta z 2FA albo konta personelu (przy `TWO_FACTOR_ENABLED=1`): wyłącznie
  superkoordynator albo `/admin/`. Koordynator dostaje odmowę – zmiana adresu to pierwszy krok
  przejęcia (nowy adres → reset hasła),
- **reset z powłoki** (droga ostatnia, np. konto `admin` bez superkoordynatora):

  ```bash
  docker compose exec web python manage.py reset_2fa adres@example.org \
    --note "zgłoszenie tel. 4.10, tożsamość potwierdzona wideo – J. Kowalski"
  ```

  Audyt `2fa.reset` bez wykonawcy z panelu (`via: cli`, notatka), list do właściciela, zamknięte sesje.

### 41.6. Listy do właściciela konta

Włączenie, wyłączenie, nowe kody zapasowe, użycie kodu zapasowego, reset przez organizatora,
blokada po złych kodach – kolejka `mail`, w języku konta, bez sekretów i bez linków logowania.
List o resecie i o wyłączeniu idzie też na poprzednie adresy konta z ostatnich 30 dni
(`staff_mfa.PreviousEmail`, zapisywane przy zmianie adresu tylko przy `TWO_FACTOR_ENABLED=1`;
znikają z kontem i przy anonimizacji).

### 41.7. API

- `POST /api/auth/login/`: konto wymagane bez urządzenia – w okresie przejściowym token jak dotąd,
  po nim `403 TWO_FACTOR_SETUP_REQUIRED`; konto z urządzeniem – pole `code` (§ 5, `docs/API.md`),
- token konta wymaganego bez urządzenia po terminie → `401`; token sprzed potwierdzenia urządzenia → `401`,
- klucze integracji (`/api/v1/`, `apps.integrations`) to osobny mechanizm bez sesji – poza SEC-01.

### 41.8. Wdrożenie na produkcji (kolejność)

1. wdrożenie (migracje `staff_mfa.0001`–`0002` – cztery puste tabele, bez przerwy),
2. `.env`: `TWO_FACTOR_REQUIRED_ROLES=superkoordynator,admin`, `TWO_FACTOR_GRACE_DAYS=14`,
   `TWO_FACTOR_REMEMBER_DAYS=7`, a dopiero potem `TWO_FACTOR_ENABLED=1`; `docker compose up -d web worker beat`,
3. komunikat do personelu (koordynatorzy, opiekunowie drużyn IQO, oficerowie logistyki): „w ciągu
   14 dni włącz 2FA w `Twoje konto → Logowanie dwuskładnikowe`”,
4. po kilku dniach: `/coordinator/security/2fa/` – kto jeszcze nie ma; w razie potrzeby polityka
   `custom` z `reviewer`/`appeals`,
5. wycofanie: `TWO_FACTOR_ENABLED=0` (urządzenia i okresy przejściowe zostają w bazie; § 5.6).

Po kroku 2 sprawdź `docker compose exec web python manage.py check`: `staff_mfa.W001` = puste
`TWO_FACTOR_REQUIRED_ROLES`, `staff_mfa.W002` = brak aktywnego superkoordynatora.

### 41.9. Znane ograniczenia

- **Redis** niesie licznik blokady, wersję polityki i limit `two_factor`: jego awaria wyłącza blokadę
  i limit (logowanie działa, błąd w logu), a wyczyszczenie go to jednorazowe przeliczenie bramki
  w każdej sesji,
- **zmiana roli** dociera do sesji uczestnika (konta bez roli personelu) najpóźniej po 10 min,
  do pozostałych – od następnego żądania (wersja polityki); zmiana `is_staff` – najpóźniej po 10 min,
- **okres przejściowy** liczy się od pierwszego wejścia konta po objęciu wymogiem, a nie od
  włączenia funkcji – konto, które nie loguje się miesiącami, dostanie pełne 14 dni przy pierwszym
  logowaniu (także przejmujący z samym hasłem; hasło nadal jest potrzebne),
- **klucze integracji** (`/api/v1/`, `apps.integrations`) nie podlegają 2FA – to osobny mechanizm
  bez sesji użytkownika (§ 41.7),
- **WebAuthn/passkeys** – brak (wymagałyby nowej zależności).

---

## 42. Test obciążenia i plan pojemności (PERF-01, `docs/tasks/PERF-01.md`)

### 42.1. Po co i czego to nie robi

Przed etapem międzynarodowym IQO trzeba wiedzieć, ilu uczniów naraz wytrzyma jeden VPS Contabo
(6 vCPU / 11 GB, 12–37 % ukradzionego czasu CPU – pomiar z 22.09.2026) i co ustawić na dzień zawodów.
Test biegnie **wyłącznie lokalnie**, na osobnym, jednorazowym stosie compose. Generator odmawia
każdego hosta spoza listy lokalnej, a domen i adresu produkcji – zawsze. Test na serwerze to osobna
procedura (§ 42.6), za osobną zgodą właściciela serwisu.

### 42.2. Jak uruchomić

```bash
# w katalogu repozytorium, na komputerze deweloperskim (Docker Desktop)
WEB_WORKERS=6 WEB_THREADS=4 LOADTEST_WEB_CPUS=4 scripts/loadtest/run.sh up   # stos olimpiada-loadtest
scripts/loadtest/run.sh seed --students 3000                                 # dane + runs/loadtest/manifest.json
scripts/loadtest/run.sh run smoke --profile smoke                            # 30 s, sprawdzenie stosu
LOADTEST_SHARDS=6 scripts/loadtest/run.sh run t3000 --profile stage-open-3000
scripts/loadtest/run.sh down                                                 # kasuje stos i jego wolumeny
```

- wynik: `runs/loadtest/<nazwa>/summary.md` (p50/p95/p99, błędy, req/s, trafienia cache'u – per adres
  i faza `login`/`burst`/`steady`), `timeline.csv` (kubełki 10 s), `requests.csv` (każde żądanie),
  `stats.csv` (`docker stats` co 5 s), `pg_top.txt` (`pg_stat_statements`), `web_errors.txt`,
- **`LOADTEST_SHARDS`** – liczba procesów generatora. Jeden proces Pythona to jeden rdzeń; od ok.
  90 żądań/s sam staje się wąskim gardłem (serwer bezczynny, generator 100 % rdzenia). Od 1000
  uczniów: 6 procesów; `stats.csv` pokazuje, czy żaden kontener `loadgen` nie dobija do 100 %,
- profile: `smoke`, `stage-open-300/1000/3000` (okno logowania, T0 rozłożone na `--burst` s, 300 s
  stanu ustalonego), `steady-1000`; parametry nadpisuje się flagami (`loadgen.py --help`), np.
  `--students-per-ip 30` (sala za jednym NAT-em), `--quiz-share`, `--chat-share`, `--upload-mb`,
- zmienne stosu (przy `up`): `WEB_WORKERS`, `WEB_THREADS`, `WEB_MAX_REQUESTS`, `WEB_KEEPALIVE`,
  `CHAT_POLL_SECONDS`, `LOADTEST_WEB_CPUS`/`_DB_CPUS`/`_PROXY_CPUS`, `LOADTEST_BACKEND_DIR` (inny
  katalog `backend`, np. `git archive origin/main backend` – pomiar A/B w jednej sesji),
- koszt CPU i liczba zapytań gorących adresów bez sieci:
  `docker compose -f scripts/loadtest/docker-compose.loadtest.yml exec -T web python manage.py shell < scripts/loadtest/profile_endpoints.py`.

Różnice wobec produkcji: HTTP bez TLS, generator na tej samej maszynie, rdzeń komputera
deweloperskiego (i9-14900K) szybszy od vCPU Contabo – stąd współczynnik w § 42.4.

### 42.3. Wyniki lokalne (5.10.2026)

Stos: `web` 6×4 z limitem 4 CPU, `db` 2 CPU; scenariusz z `docs/tasks/PERF-01.md` § 2 (40 % uczniów
w teście online z autozapisem co 20 s, 60 % w etapie pisemnym z wysyłką skanów 1–5 MB, połowa z otwartym
czatem, 3 PDF-y treści po 600 KB w T0, goście 5–8/s, 5 koordynatorów z eksportami CSV).

**Koszt adresów** (`profile_endpoints.py`, mediana, A/B przeplatane w jednej sesji; CPU ms to rdzeń
i9 – rozrzut między sesjami ±30 %, liczba zapytań jest deterministyczna):

| adres | przed: CPU ms / zapytań | po: CPU ms / zapytań |
|---|---:|---:|
| `GET /` gość (trafienie cache'u) | 3 / 3 | 3 / 3 |
| `GET /?utm_source=…` gość | 21 / 24 | 3 / 2 |
| `GET /results/<id>/` (3000 wierszy) gość | 157–166 / 10 | 5–7 / 2 |
| `GET /wyniki/` gość (1,3 MB) | ~160 / 16 | 6 / 2 |
| `GET /me/` | 37–38 / 38 | 30–32 / 30 |
| `GET` PDF treści (600 KB) | 12–13 / 6 | 12–13 / 6 |
| `GET` odpytanie czatu (204) | 11 / 13 | 10–14 / 12 |
| `POST` autozapis testu (20 odp.) | 26–37 / 95 | 12–23 / 15 |
| `GET /coordinator/` | 28–30 / 31 | ~30 / 31 |
| `GET` eksport CSV uczestników (3000) | 170–190 / 12 | bez zmian |
| `POST /login/` (PBKDF2 1,5 mln) | ~150 (sam skrót) | bez zmian |

**Przebiegi end-to-end** (p50 / p95 w ms; „przed” = `origin/main` z 4.10.2026, „po” = ta gałąź):

| przebieg | faza | req/s | przed p50 / p95 | po p50 / p95 | błędy przed → po |
|---|---|---:|---:|---:|---:|
| 1000 uczniów | logowanie (180 s) | 27 | 31 / 227 | 18 / 187 | 0 → 0 |
| 1000 uczniów | T0 (wszyscy w 60 s) | 76 → 86 | 2730 / 7829 | 29 / 169 | 0 → 0 |
| 1000 uczniów | stan ustalony | 62–64 | 58 / 1961 | 21 / 70 | 0,05 % → 0,01 % |
| 3000 uczniów | logowanie (300 s) | 48 | 43 / 343 | 42 / 339 | 0 → 0 |
| 3000 uczniów | T0 (wszyscy w 60 s) | 116 → 129 | 22 079 / 44 101 | 18 727 / 32 128 | 0,1 % → 0 |
| 3000 uczniów | stan ustalony | 97 → 101 | 24 123 / 39 122 | 15 992 / 45 780 | 1,2 % → 1,0 % |
| 3000 uczniów, dzień zawodów¹ | T0 | 136 | – | 16 987 / 25 083 | – → 0 |
| 3000 uczniów, dzień zawodów¹ | stan ustalony | 100 | – | 8 207 / 17 548 | – → 0,004 % |

¹ Ta gałąź + konfiguracja z § 42.5: `WEB_MAX_REQUESTS=0`, `CHAT_POLL_SECONDS=45`.

Jak to czytać:

- **1000 uczniów na 4 rdzeniach i9 – zdrowo po poprawkach** (p95 < 200 ms także w T0). Przed
  poprawkami ten sam ruch był tuż za kolanem krzywej: T0 kolejkował żądania do 8–10 s. Uwaga: przebiegi
  1000 przed/po nie były przeplatane (rozrzut maszyny ±30 %), więc różnica jest częściowo „kolanem”,
  a nie tylko kodem – przebiegi 3000 są A/B w jednej sesji,
- **3000 uczniów z czatem co 15 s przekracza 4 rdzenie i9** niezależnie od poprawek (CPU `web` 330–
  410 %, kolejka w gunicornie) – poprawki dają +11 % przepustowości w T0 i −15 % p50, ale nie
  zmieniają rzędu wielkości. Popyt stanu ustalonego to ok. 185 żądań/s, z czego **100/s to samo
  odpytywanie czatu** (co 15 s × 1500 otwartych rozmów),
- błędy przy 3000 to prawie wyłącznie **rotacja workera** (`--max-requests`): wychodzący worker
  `gthread` zrywa żądania w toku (`RuntimeError: cannot schedule new futures after interpreter
  shutdown` w `s3transfer` – 212–267 wystąpień na 10 min) → 500/502 na PDF-ach i **wysyłkach
  rozwiązań** (do 4,5 % wysyłek). Z `WEB_MAX_REQUESTS=0`: 224 błędy → 1 na 52 tys. żądań,
- `CHAT_POLL_SECONDS=45` zdejmuje ok. 70 odpytań/s: stan ustalony przy 3000 p50 16 → 8 s, p95 46 → 18 s
  (nadal przeciążony na 4 rdzeniach i9 – to jest granica sprzętu, nie kodu),
- koszt stanu ustalonego przy zdrowym obciążeniu (1000 uczniów): **~19 ms CPU rdzenia i9 na żądanie**
  w `web` + ~5 ms w Postgresie; w nasyceniu efektywność spada (40 ms/żądanie – przełączanie tysięcy
  połączeń w kolejce gunicorna),
- logowanie: PBKDF2 ~150 ms CPU i9 na próbę – 3000 logowań to 450 s pracy rdzenia,
- pamięć `web`: 1,3–1,6 GB RSS przy 6 workerach, stabilna w przebiegach (brak wzrostu bez rotacji),
- Postgres: najwyżej 27 połączeń (pula działa), 30–120 % CPU; Redis, MinIO, Caddy < 0,5 rdzenia.

### 42.4. Ekstrapolacja na serwer produkcyjny

Założenia (każde z zakresem, bo żadnego nie mierzyliśmy na serwerze – § 42.6 to zmienia):

- `web` dostaje ok. **4 z 6 vCPU** (reszta: Postgres, Caddy z TLS i kompresją, MinIO, worker z ClamAV
  przy wysyłkach, Redis); Jitsi/LiveKit i sandboksy notatników na tym samym hoście zabierają więcej,
- vCPU EPYC Contabo jest **1,7–2,5×** wolniejszy od rdzenia i9 w kodzie jednowątkowym (przyjęte 2),
- kradzież hiperwizora **12–37 %** (pomiar 22.09.2026),
- docelowe wykorzystanie CPU 70 % (powyżej kolejka gunicorna rośnie nieliniowo – § 42.3).

Efektywnie: `4 × (1 − kradzież) / współczynnik` = **1,0–2,1 (typowo 1,5) rdzenia i9** dla `web`.

| | typowo | zakres |
|---|---:|---:|
| przepustowość stanu ustalonego (19 ms/żądanie, 70 %) | ~55 żądań/s | 37–77 |
| uczniów w stanie ustalonym, czat co 15 s (0,062 żądania/s na ucznia) | **~900** | 600–1250 |
| uczniów w stanie ustalonym, czat co 45 s (0,040 żądania/s na ucznia) | **~1400** | 900–1900 |
| T0: ~100 ms CPU i9 na ucznia (panel, 3 PDF-y, start testu/czatu) | 15 uczniów/s | 10–21 |
| T0 dla 1000 uczniów bez kolejki dłuższej niż ~10 s | rozłożenie na ≥ 70 s | 50–100 s |
| logowania (PBKDF2, 0,3 s CPU vCPU na próbę) przy 50 % CPU | ~3 logowania/s | 2–5 |
| 3000 logowań | **≥ 15–25 min przed T0** | |

Dla porównania: na tym samym serwerze 22.09.2026 nasycenie było przy 7 → 8–16 żądaniach/s (v0.30 → v0.31,
5 równoległych klientów), a p95 rozciąga kradzież CPU niezależnie od kodu.

### 42.5. Konfiguracja na dzień zawodów (bez wdrożenia, `.env` + `docker compose up -d web`)

| Zmienna | Zalecenie | Dlaczego |
|---|---|---|
| `WEB_MAX_REQUESTS` | `0` (wyłączona rotacja) na czas etapu; po etapie z powrotem `2000` | każda rotacja pod obciążeniem zrywa żądania w toku (wysyłki!), pamięć w przebiegach stabilna |
| `WEB_MEM_LIMIT` | `3g` przy `WEB_WORKERS=6` | 6 workerów = 1,4–1,6 GB RSS, limit 2g za blisko |
| `CHAT_POLL_SECONDS` | `45` na czas etapu | odpytywanie czatu to ponad połowa ruchu stanu ustalonego; wiadomość dochodzi do 45 s później (od razu po powrocie do karty) |
| `WEB_WORKERS` × `WEB_THREADS` | bez zmian (6×4) na obecnym VPS; na serwerze z dedykowanymi rdzeniami: workery = rdzenie − 2, wątki 4 | więcej workerów niż rdzeni nie dodaje przepustowości, dodaje pamięci |
| `PAGE_CACHE_SECONDS` | bez zmian (120) | od tej gałęzi w cache'u są też `/results/<id>/`, `/wyniki/` i linki z `utm_*` (parametry śledzące są zdejmowane z żądania przed widokiem, więc nie trafiają do zapisanej strony, np. do pola `next`) |

Organizacyjnie (najtańsze, a najwięcej dające):

- **logowanie 15–30 min przed startem** (komunikat w panelu i mailu: „zaloguj się wcześniej, sesja
  trwa”), a start etapu dla uczniów rozłożony na **kilka minut** (okna czasowe TZ-01 albo po prostu
  otwarcie PDF-ów 5 min przed formalnym startem) – T0 w 60 s dla 3000 uczniów to 300 s pracy CPU,
- sale za jednym NAT-em (delegacje, pracownie): limit wysyłek liczony już per konto (U5), ale limit
  **nieudanych logowań** `login` (10/min) jest per IP – zebrać z góry adresy sal; przy masowych
  pomyłkach podnieść na czas etapu `REST_FRAMEWORK` → `login` (zmiana kodu/ustawień, nie `.env`),
- na czas etapu **nie** uruchamiać na tym hoście webinarów (LiveKit), Jitsi ani sandboksów notatników,
- dyżur: `/healthz/` i `manage.py db_connections` (§ 11.2), `docker stats`, log `web` pod kątem
  `PoolTimeout`/`WORKER TIMEOUT`.

### 42.6. Opcjonalny test na staging/serwerze – bezpieczna procedura (WYŁĄCZNIE za osobną zgodą)

Nie wykonywać bez pisemnej zgody właściciela serwisu na **konkretny termin**. Preferowany cel:
osobny serwer staging o tej samej klasie co produkcja (klon z `scripts/restore.sh`); produkcja
tylko poza jakimkolwiek etapem, rejestracją i oknem reklamacji.

1. **Termin**: noc lokalna (np. 2:00–4:00 CET), co najmniej 48 h od najbliższego etapu, poza
   kopią zapasową (3:15) i testem odtwarzania (4:40) – czyli 1:00–3:00 – po komunikacie w serwisie
   (`/coordinator/announcements/`) z wyprzedzeniem 24 h,
2. **Przed**: świeża kopia (`scripts/backup.sh`) i jej weryfikacja; osobny konkurs/edycja testowa
   **na osobnej bazie** – `loadtest_seed` odmówi bazy bez `loadtest` w nazwie, więc na serwerze
   tylko na stagingu z bazą `olimpiada_loadtest`; na produkcji danych testowych nie zakładamy,
   test ograniczony do stron publicznych (goście) i zalogowanych kont testowych założonych ręcznie,
3. **Strona prac technicznych** (§ 20) włączona dla wszystkich poza przepustką operatora
   (`MAINTENANCE_BYPASS_TOKEN` – generator dokłada nagłówek `X-Maintenance-Bypass`),
4. **Generator z zewnątrz** (nie z tego samego hosta): `--allow-remote-host <host>` z dokładną
   nazwą, `--remote-max-students` ≤ 200 w pierwszym przebiegu, potem schodkami ×2 (200 → 400 → 800),
   każdy schodek ≤ 5 min, przerwa 5 min między schodkami,
5. **Kryteria przerwania** (generator przerywa sam, operator też): błędy > 2 % w oknie 30 s
   (`--abort-error-rate 0.02`), p95 > 5 s (`--abort-p95-ms 5000`), `db_connections` = `warn`,
   pamięć `web` > 85 % limitu, load average > 3× liczba vCPU przez 2 min, jakikolwiek alarm watchdoga,
6. **Po**: wyłączenie strony prac technicznych, `page_cache_clear`, kontrola `/healthz/` i
   `/status.json`, na stagingu `run.sh`-owe dane do kosza (baza testowa); raport do
   `docs/OPERACJE.md` § 42.3 jako kolumna „serwer” – to zastąpi założenia z § 42.4 pomiarem.

### 42.7. Rekomendacja

| Spodziewana liczba uczniów **naraz** w etapie IQO | Rekomendacja |
|---|---|
| ≤ 600 | **zostać** na obecnym VPS z konfiguracją z § 42.5 i logowaniem przed T0 |
| 600–1500 | obecny VPS **tylko** z § 42.5 (czat 45 s, bez rotacji), T0 rozłożone na ≥ 2 min i bez LiveKit/Jitsi/notatników na tym hoście; bezpieczniej: serwer z **dedykowanymi vCPU** |
| 1500–3000+ | **dedykowane vCPU, nie większy VPS tej samej klasy**: Contabo VDS albo Hetzner CCX43 (16 dedykowanych vCPU, 64 GB) – zysk z braku kradzieży (+25–60 %) i szybszych rdzeni (×1,5–2) mnoży się z liczbą rdzeni; `WEB_WORKERS` 12–14 × 4 wątki, `max_connections` Postgresa 150+ (§ 11.2); LiveKit (webinary, pokoje rozmów, nadzór) i sandboksy notatników **na osobnych hostach** |

Uzasadnienie „dedykowane zamiast większego VPS”: większy VPS tej samej klasy dokłada rdzeni, ale nie
usuwa kradzieży, która rozciąga p95 niezależnie od kodu (pamięć „Contabo vCPU steal”, § 11);
dedykowane rdzenie dają przewidywalny czas odpowiedzi w T0, kiedy wszyscy czekają na PDF-y naraz.
Wydzielenie LiveKit jest konieczne niezależnie od liczby uczniów, jeśli etap ma nadzór wideo
(PROC-01/STAGE-LK-01): SFU przy setkach strumieni zajmie całe vCPU i łącze tego hosta. Kolejny krok
pomiarowy: § 42.6 na stagingu klasy docelowej, zanim organizator zamówi serwer.

---

## 43. Test odtwarzania kopii (OPS-01, `docs/tasks/OPS-01.md`)

### 43.1. Po co

Kopia, której nikt nie odtworzył, jest hipotezą. Co noc `scripts/backup_verify.sh` **udowadnia**,
że najnowsza kopia daje się odtworzyć do działającej platformy – tą samą drogą, co prawdziwa
awaria – i podnosi alarm, gdy się nie da albo gdy najnowszej kopii brakuje. Do 4.10.2026 test był
cotygodniowy i liczył wiersze w pięciu tabelach; zepsutą kopię wykrywał po tygodniu, a obciętej do
połowy nie wykrywał wcale.

### 43.2. Jak to działa

Cron hosta (`/etc/cron.d/olimpiada-backup`, zakłada go `scripts/deploy.sh`): kopia o **3:15**, test
o **4:40**, codziennie, oba pod jednym `flock` (`/var/lock/olimpiada-backup.lock`) – test nigdy nie
czyta paczki, którą kopia jeszcze pisze. Log: `/var/log/olimpiada-backup.log`.

| Krok | Co | Gdzie |
|---|---|---|
| 1 | najnowsza `db-*.dump.gpg` i `files-<ten sam stamp>.tar.gpg` z `/opt/olimpiada-backups` | host |
| 2 | liczności tabel kluczowych w **żywej** bazie (`restore_check live-counts`) | kontener `web` |
| 3 | tymczasowy Postgres (`POSTGRES_IMAGE`), sieć `--internal`, dane na `tmpfs`, `--memory 3g --cpus 1` | nowy kontener `olimpiada-restore-check-<pid>` |
| 4 | `gpg \| pg_restore --exit-on-error` **strumieniem** – jawny zrzut nie dotyka dysku | host → tymczasowy Postgres |
| 5 | `gpg \| tar -tf -` – pełny odczyt paczki plików, sama lista obiektów | host (`nice`, `ionice -c3`) |
| 5b | wersja porównawcza `dj.` (§ 22), gdy jest jej paczka z tej samej nocy | tymczasowy Postgres |
| 6 | `restore_check verify` – sprawdzenia aplikacji (§ 43.3) | jednorazowy kontener z **obrazem i środowiskiem działającego `web`**, wyłącznie w sieci tymczasowej, `--read-only`, `--memory 1g` |
| 7 | `restore_check record` – cache, audyt `backup.restore_check`, list przy porażce; wiersz w `/opt/olimpiada-backups/restore-checks.jsonl` | kontener `web`, host |

**Bezpieczeństwo.** Cel odtworzenia to zawsze nowy kontener na nowej sieci bez wyjścia – nie widzi
bazy produkcyjnej, Redisa ani MinIO. Podwójna bramka: skrypt odmawia, gdy cel jest kontenerem
usługi `db`, a komenda `verify` – gdy baza nie ma przedrostka `restorecheck_`, nazywa się jak
`POSTGRES_DB`, leży na hoście `db` albo brak `RESTORE_CHECK_ISOLATED=1`; sesja bazy jest tylko do
odczytu. Hasło kopii idzie przez deskryptor (`--passphrase-fd`), hasło bazy tymczasowej jest losowe,
plik ze środowiskiem `web` (z `SECRET_KEY`) leży w katalogu `700` i znika zaraz po sprawdzeniach.
Wynik niesie wyłącznie nazwy i liczby – żadnych wartości pól; treść błędów `pg_restore` (może
cytować wiersz) zostaje w logu crona, do listu idzie tylko kod.

### 43.3. Jak czytać wynik

```bash
docker compose exec web python manage.py restore_check show          # ostatni wynik ze szczegółami
docker compose exec web python manage.py record_backup_status --show  # znaczniki + poziom testu
tail -3 /opt/olimpiada-backups/restore-checks.jsonl                    # historia (JSON na noc)
grep -A14 '5/6 Sprawdzenia' /var/log/olimpiada-backup.log | tail -15   # ostatni przebieg w logu
```

Poziom (`/healthz/`, `/status.json` → `backup_restore_check`, pierwsza linia `show`):

| Poziom | Znaczy |
|---|---|
| `ok` | ostatni test udany, nie starszy niż 36 h |
| `failed` | ostatni test **nieudany** – kopia z tej nocy nie daje się odtworzyć albo jest niepełna; alarm co godzinę do pierwszego udanego testu |
| `stale` | ostatni test udany, ale starszy niż 36 h – test przestał chodzić (cron, `flock`, `web` nie działał) |
| `unknown` | brak wyniku (świeża instalacja, wyczyszczony Redis) |

Sprawdzenia (`ok` / `warn` – wynik nadal udany / `fail` – wynik nieudany / `skip`):

| Sprawdzenie | `fail`, gdy | `warn`, gdy |
|---|---|---|
| `backup_age` | kopia starsza niż 26 h (`RESTORE_CHECK_MAX_BACKUP_AGE_HOURS`) | – |
| `migrations` | brak `django_migrations`, historia niespójna, brak migracji, które działająca wersja miała już przy zrzucie | migracje wdrożone **po** zrzucie (dokończy je `migrate`), migracje nieznane kodowi (wycofanie wersji) |
| `row_counts` | tabela kluczowa poza widełkami 90–105 % ± 20 wierszy względem żywej bazy, brak tabeli, 0 kont | – |
| `models_readable` | któryś model nie czyta odtworzonej bazy (rozjazd schematu z kodem) | – |
| `sequences` | sekwencja klucza głównego za `max(id)` – pierwszy zapis po odtworzeniu by się wywrócił | – |
| `superuser` | – | brak aktywnego superużytkownika |
| `fernet` | szyfrogram pola logistyki nie odszyfrowuje się `SECRET_KEY` ani `SECRET_KEY_FALLBACKS` | odszyfrowuje się wyłącznie kluczem z `SECRET_KEY_FALLBACKS` |
| `files_archive` | brak `files-<stamp>.tar.gpg` albo paczka nieczytelna | – |
| `media_sample` | z losowej próbki 20 plików prac (`clean`) + mediów CMS brakuje w paczce > 10 % (min. 1) | brak w granicy tolerancji |
| `djcms_db`, `djcms_files` | jak w § 1.4 | – |

Przebieg przerwany przed sprawdzeniami melduje **nazwę kroku** zamiast listy: `no-backup`,
`live-counts`, `app-image`, `app-env`, `postgres`, `guard`, `decrypt`, `pg_restore`, `checks`.

### 43.4. RTO i RPO (pomiar lokalny, 4.10.2026)

`scripts/tests/restore_check_e2e.sh` na stacji roboczej (Docker Desktop, WSL2), obraz
`olimpiada/web:dev`, `postgres:18-alpine`:

| Baza żywa | Zrzut `-Fc` | `pg_restore` (rozszyfrowanie w strumieniu) | Paczka plików (`tar -t`) | Sprawdzenia aplikacji | Cały test |
|---|---|---|---|---|---|
| po migracjach + dane testowe | 1,1 MB | 1,9 s | 0,2 s | 2,6 s | 17 s |
| 426 MB (+1 mln wierszy audytu) | 10 MB | 8,3 s | 0,2 s | 3,5 s | 26 s |

Około 10 s „całego testu” to start trzech procesów Django i kontenera Postgresa – stała, niezależna
od rozmiaru. **RTO bazy** (od paczki do działającej bazy) rośnie liniowo z jej rozmiarem: lokalnie
ok. 20 s na 1 GB odtworzonej bazy; na produkcji (VPS traci część czasu procesora na rzecz sąsiadów)
licz 2–4 razy więcej. **Pełne RTO awarii serwera** to dodatkowo nowy host,
`git` + obraz, ściągnięcie paczek z miejsca poza serwerem i odtworzenie kubełków (§ 2) – test go nie
mierzy. Rzeczywiste liczby z produkcji: `restore_check show` (pole `czasy`) po pierwszym przebiegu –
wpisz je tutaj.

**RPO** – kopia raz na dobę o 3:15: w najgorszym razie tracimy ok. 24 h zmian (awaria tuż przed
3:15). Test dowodzi, że ta kopia jest **użyteczna**; zepsutą kopię widać najpóźniej ok. 4:45 tej samej
nocy (list), a brak kopii – po 26 h (`backup_age`) i po 36 h (watchdog `backup`).

### 43.5. Co zrobić, gdy test się nie udał

1. `docker compose exec web python manage.py restore_check show` – które sprawdzenie albo który krok.
2. Według przyczyny:

| Wynik | Najczęstsza przyczyna | Reakcja |
|---|---|---|
| `no-backup`, `backup_age` | kopia nocna nie powstała (§ 1.2, log `/var/log/olimpiada-backup.log`) | napraw kopię, `scripts/backup.sh`, potem test ręcznie (§ 43.6) |
| `decrypt` | `BACKUP_PASSPHRASE` w `.env` inne niż to, którym zaszyfrowano kopię | **pilne**: porównaj z menedżerem haseł (§ 1.3); kopie zaszyfrowane nieznanym hasłem są stracone – zrób nową kopię od razu |
| `pg_restore` | paczka obcięta (pełny dysk przy kopii), zrzut z innej wersji Postgresa | `df -h`, log `pg_restore` w `/var/log/olimpiada-backup.log`, nowa kopia |
| `migrations` (fail) | zrzut z innej instalacji albo w połowie migracji | sprawdź, czy kopia jest z tej nocy; nowa kopia |
| `row_counts` | zrzut obcięty **albo** masowe kasowanie w bazie żywej od nocy | porównaj liczby w `show`; jeśli zniknęło z bazy żywej – to incydent danych (§ 7), nie kopii |
| `models_readable`, `sequences` | rozjazd kopii z wdrożonym kodem / brak `setval` w zrzucie | zgłoś programiście z wynikiem `show`; kopia sprzed wdrożenia odtworzy się po `migrate` |
| `fernet` | zmieniony `SECRET_KEY` bez wpisania starego do `SECRET_KEY_FALLBACKS` (§ 31.2) | **pilne przed finałem**: przywróć stary klucz do `SECRET_KEY_FALLBACKS` w `.env`, `docker compose up -d web worker beat` |
| `files_archive`, `media_sample` | lustro MinIO nie powstało albo jest niepełne (§ 1.2, krok 2) | log kopii, `docker compose ps minio`, nowa kopia |
| `checks` | kontener sprawdzeń bez wyniku (pamięć, obraz) | log crona; `RESTORE_CHECK_APP_MEMORY=2g` w `.env` |
| `postgres` | brak pamięci na `tmpfs` (baza > 3 GB) | `RESTORE_CHECK_PG_MEMORY` i `RESTORE_CHECK_TMPFS` w `.env` (np. `6g`), jeśli host ma zapas |

3. Po naprawie – test ręcznie (§ 43.6). Udany wynik gasi alarm (`backup-restore-check`).

Progi (w `.env` serwera, czyta je skrypt i przekazuje do sprawdzeń): `RESTORE_CHECK_MAX_BACKUP_AGE_HOURS`
(26), `RESTORE_CHECK_MIN_RATIO` (0.90), `RESTORE_CHECK_MAX_RATIO` (1.05), `RESTORE_CHECK_SLACK_ROWS`
(20), `RESTORE_CHECK_MEDIA_SAMPLE` (20), `RESTORE_CHECK_MEDIA_MAX_MISSING_RATIO` (0.10); limity:
`RESTORE_CHECK_PG_MEMORY` (3g), `RESTORE_CHECK_TMPFS` (3g), `RESTORE_CHECK_PG_CPUS` (1),
`RESTORE_CHECK_APP_MEMORY` (1g), `RESTORE_CHECK_CPU_SHARES` (256).

### 43.6. Uruchomienie ręczne i test lokalny

```bash
# na serwerze (czeka na ewentualnie trwającą kopię; kilka minut)
cd /opt/olimpiada && flock -w 3600 /var/lock/olimpiada-backup.lock scripts/backup_verify.sh
# konkretna paczka, np. ściągnięta z miejsca poza serwerem (§ 2.2: restore.sh --fetch)
scripts/backup_verify.sh /opt/olimpiada-backups/db-20261003T031500Z.dump.gpg
```

Kod wyjścia 0 = wynik `ok`, 1 = nieudany (meldunek i list poszły). Lokalnie, bez serwera:
`scripts/tests/restore_check_e2e.sh` (pełny cykl na Dockerze: kopia → test → `ok`; zrzut uszkodzony →
`failed` + list; kopia sprzed 30 h; brak paczki plików; bramka), `RESTORE_CHECK_E2E_AUDIT_ROWS=1000000`
dokłada balast do pomiaru RTO. Polecenia skryptu na atrapach: `scripts/tests/backup_offsite_test.sh`
(przypadki 14 i 16), sprawdzenia aplikacji: `pytest apps/core/tests/test_restore_check.py`.

### 43.7. Kroki operatora na produkcji (po wdrożeniu wersji z OPS-01, za zgodą organizatora)

1. Wdrożenie zwykłą drogą (`scripts/deploy.sh`) – krok 8/8 przepisuje `/etc/cron.d/olimpiada-backup`.
   Sprawdzenie: `cat /etc/cron.d/olimpiada-backup` (dwie linie z `flock`, test `40 4 * * *`)
   i `command -v flock` (pakiet `util-linux`, na Ubuntu jest zawsze).
2. `grep ^ALERT_EMAILS= /opt/olimpiada/.env` – bez adresów list alarmowy nie wyjdzie (§ 3.2).
3. Rozmiar bazy wobec limitu `tmpfs` (3 GB):
   `docker compose exec db sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -Atc "SELECT pg_size_pretty(pg_database_size(current_database()))"'`
   i `free -h` (test zajmuje w nocy do 3 GB + 1 GB RAM). Baza > 2 GB – podnieś
   `RESTORE_CHECK_PG_MEMORY`/`RESTORE_CHECK_TMPFS` w `.env`.
4. Pierwszy test od razu (poza godzinami zgłoszeń):
   `cd /opt/olimpiada && flock -w 3600 /var/lock/olimpiada-backup.lock scripts/backup_verify.sh`,
   potem `docker compose exec web python manage.py restore_check show` – poziom `ok`.
5. Czasy z `show` (pole `czasy`: `db_restore_s`, `total_s`) wpisz do § 43.4 jako RTO produkcji.
6. `curl -s https://olimpiadakwantowa.pl/status.json | python3 -m json.tool | grep backup_restore_check`
   – `"ok"`. W monitorze zewnętrznym (§ 3.1) dodaj monitor słowa kluczowego
   `"backup_restore_check": "ok"` na `/status.json`.
7. (Opcjonalnie) próba listu alarmowego: `docker compose exec web python manage.py restore_check
   record --failure proba-alarmu --detail "próba listu"` – list do `ALERT_EMAILS`; alarm gaśnie po
   kolejnym udanym teście (krok 4).
8. Następnego ranka: `grep -A14 '5/6 Sprawdzenia' /var/log/olimpiada-backup.log | tail -15` – przebieg
   z crona o 4:40.

Wycofanie: wdrożenie poprzedniej wersji przywraca cotygodniowy wpis crona; po teście zostają tylko
wpisy audytu `backup.restore_check`, klucz `backup:restore_check` w Redisie i plik
`restore-checks.jsonl` (ok. 2 KB na noc, bez danych osobowych).

---

## 44. Monitoring błędów i dostępności (OPS-02, `docs/tasks/OPS-02.md`)

Trzy rzeczy, każda **wyłączona domyślnie** – serwer bez nowych wpisów w `.env` działa i odpowiada
tak jak przed tym wydaniem (HTML, CSP, lista warstw, konfiguracja Caddy'ego):

| Co | Gdzie | Włącza |
|---|---|---|
| śledzenie błędów aplikacji (ślad stosu, grupowanie, wydanie, konkurs) | GlitchTip (zgodny z Sentry, otwarte oprogramowanie) na tym serwerze, `errors.<domena>` | `SENTRY_DSN` + profil `monitoring` + `ERRORS_PROXY=1` |
| sprawdzanie dostępności i certyfikatów z listami | usługa `uptime` (profil `monitoring`) albo kopia skryptu na innej maszynie | `docker compose --profile monitoring up -d uptime` |
| błędy JavaScriptu z przeglądarek | loader z naszego `/static/` → GlitchTip | `SENTRY_BROWSER=1` |

Jedyna zmiana widoczna bez włączania czegokolwiek: trzy nowe, puste sieci compose'a (`errors_ingest`,
`errors_front`, `errors_egress` – § 44.2a), do których należą `web`/`worker`/`beat`, `proxy` i `mail`,
oraz osobna zmienna listy klientów relaya (`MAIL_CLIENT_NETWORKS`, domyślnie dotychczasowa wartość;
od audytu 10.10.2026 zastąpiona siecią `mail` i `MAIL_SUBNET` – § 54.2).
Pierwsze wdrożenie tej wersji odtworzy więc te kontenery (jak przy każdej zmianie sieci).

To jest **trzecia** warstwa obok watchdoga (§ 3.2 – dysk, kopie, kolejka, seria 5xx) i Kumy (§ 3.1):
watchdog mówi „jest 10 błędów 500 w 15 minut”, GlitchTip – **który** wiersz kodu, w którym konkursie
i od którego wydania.

### 44.1. Co wychodzi z aplikacji (prywatność)

Klient (`sentry-sdk`, `backend/apps/monitoring/sentry.py`) wysyła zdarzenia **wyłącznie** do własnego
GlitchTipa, z **zamkniętą** listą integracji (Django, Celery, Redis, logowanie, wywołania HTTP – bez
samowłączających się, czyli m.in. bez integracji SDK oceny AI, które zapisywałyby treść prac). Filtr
(`backend/apps/monitoring/scrubbing.py`) działa przed wysyłką, w aplikacji:

- **nigdy**: treść żądań i formularzy, ciasteczka, parametry zapytania, adres IP, nagłówki poza
  `Host`/`Content-Type`/`Accept…`, identyfikator i dane konta, zmienne lokalne programu (wyłączone
  globalnie), argumenty zadań Celery, linia poleceń procesu, klucze i wartości Redisa,
- **ścieżka adresu** = wzorzec trasy Django (`/reset/{uidb64}/{token}/`); gdy trasy nie ma (404) –
  ścieżka z zamaskowanymi segmentami: wszystko po `reset/`, `zgoda/`, `zaproszenie/`, `activate/`,
  `unsubscribe/`, `verify/`, `dyplomy/`, `new/` … i każdy segment wyglądający na token. To samo dla
  adresów w okruszkach (także webhooki i wywołania wychodzące), w komunikatach i w loaderze JS,
- w każdym napisie: e-mail, PESEL, telefon, adres IPv4/IPv6, `token=`/`key=`/…, `Bearer`, JWT, cała
  linia `DETAIL:` i `Failing row contains (…)` z błędów Postgresa → `[Filtered]`; napis przycięty
  do 2 KB, wyrażenia liniowe (spreparowany komunikat nie zatrzyma wysyłki),
- tag `competition` = sam slug konkursu; `release` = `APP_VERSION`.

To jest **pseudonimizacja, nie anonimizacja**: filtr usuwa to, co rozpoznaje, a komunikat błędu
w nowym kodzie może wyjątkowo nieść coś, czego nie rozpozna – dlatego retencja jest krótka (30 dni),
a dostęp do panelu wąski (§ 44.3). Rejestr czynności (1.21) dostaje wiersz „Monitorowanie błędów
aplikacji” przy niepustym `SENTRY_DSN` **albo** włączonych błędach przeglądarek: podmiot przetwarzający
wewnętrzny (ten serwer, Contabo, Niemcy), bez przekazania do państwa trzeciego.

### 44.2. GlitchTip – uruchomienie (raz, na serwerze, `cd /opt/olimpiada`)

1. **DNS**: rekord `errors.<domena>` typu A na adres serwera (dla Olimpiady Kwantowej
   `errors.olimpiadakwantowa.pl A 169.58.242.197`, `deploy/dns-olimpiadakwantowa.pl.md`). Slug `errors`
   jest zarezerwowany – żaden konkurs go nie zajmie.
2. **Sekrety** w `.env` (każdy osobno: `openssl rand -hex 32`):
   ```ini
   GLITCHTIP_SECRET_KEY=<64 znaki hex>
   GLITCHTIP_DB_PASSWORD=<64 znaki hex>
   ```
   GlitchTip **nie** dostaje `.env` platformy (w compose wyłącznie jawna lista zmiennych).
3. **Start bez adresu publicznego** – GlitchTip wyłącza samorejestrację dopiero **po** pierwszym koncie,
   więc najpierw konto, potem Caddy:
   ```bash
   docker compose up -d web worker beat proxy mail     # nowe sieci (pierwsze wdrożenie tej wersji robi to samo)
   docker compose --profile monitoring up -d glitchtip-db glitchtip
   docker compose --profile monitoring ps glitchtip          # healthy po ~1–2 min (migracje)
   docker compose --profile monitoring exec glitchtip ./manage.py createsuperuser
   ```
4. **Kontrola przed adresem publicznym** – musi wypisać liczbę ≥ 1:
   ```bash
   docker compose --profile monitoring exec -T glitchtip ./manage.py shell -c \
     "from django.contrib.auth import get_user_model as U; print(U().objects.count())"
   ```
   Dopiero wtedy w `.env` `ERRORS_PROXY=1` i `bash scripts/proxy_config.sh update` (render + `caddy
   validate` + `caddy reload`). `scripts/deploy.sh` przy każdym wdrożeniu ostrzega, gdy `ERRORS_PROXY=1`,
   a GlitchTip nie ma kont albo nie działa. Blok `errors.<domena>` → `glitchtip:8000`: HSTS, `nosniff`,
   `X-Frame-Options DENY`, limit żądania 10 MB, **bez** strony prac technicznych.
5. **Zabezpieczenie konta**: w ustawieniach profilu GlitchTipa włącz **logowanie dwuskładnikowe
   (TOTP)** dla każdego konta. Opcjonalnie panel tylko z biura/VPN: `ERRORS_UI_ALLOW=203.0.113.7 198.51.100.0/24`
   w `.env` + `bash scripts/proxy_config.sh update` – Caddy odpowiada 403 na wszystko poza
   przyjmowaniem zdarzeń (`/api/<nr>/envelope|store|minidump|security/`) i `/_health/`, które muszą
   zostać otwarte dla przeglądarek uczestników i monitora.
6. **Projekt i limit (obowiązkowo)**: `https://errors.<domena>/` → organizacja (np. „Olimpiada”) →
   projekt typu **Django** („platforma”). *Settings → Projects → platforma → Client Keys (DSN)* –
   skopiuj DSN i **ustaw limit zdarzeń klucza** (rate limit, np. 300 zdarzeń / 60 s). Bez limitu pętla
   błędów albo ktoś z publicznym kluczem przeglądarki (§ 44.6) zapełni bazę GlitchTipa. Caddy w
   obrazie `caddy:2.10` (jak wcześniej w 2.8) nie ma modułu limitu żądań (wymagałby własnego obrazu z wtyczką) – limit jest
   po stronie GlitchTipa, plus limity zasobów kontenerów niżej.
7. **Aplikacja**: w `.env` **DSN wewnętrzny** (sieć `errors_ingest` – `worker` i `beat` nie mają wyjścia
   do internetu, więc adres publiczny dla nich nie działa):
   ```ini
   SENTRY_DSN=http://<klucz>@glitchtip:8000/<nr projektu>
   # SENTRY_ENVIRONMENT=production   SENTRY_SAMPLE_RATE=1.0   SENTRY_TRACES_SAMPLE_RATE=0.0
   ```
   i `docker compose up -d web worker beat`.
8. **Sprawdzenie**: `docker compose exec web python -c "import django; django.setup();
   import sentry_sdk; sentry_sdk.capture_message('OPS-02 test'); sentry_sdk.flush()"` – zdarzenie
   „OPS-02 test” pojawia się w projekcie w ciągu kilku sekund (to samo z `worker`).

### 44.2a. Sieci i poczta GlitchTipa

GlitchTip **nie** stoi w `edge` ani w `internal` (pierwsza jest w `TRUSTED_PROXY_IPS` aplikacji, druga
ma bazę platformy). Ma cztery wąskie sieci:

| Sieć | Członkowie | Po co |
|---|---|---|
| `errors_front` (internal) | `proxy`, `glitchtip` | Caddy: `errors.<domena>` → `glitchtip:8000` |
| `errors_ingest` (internal) | `web`, `worker`, `beat`, `glitchtip` | zgłoszenia przez DSN wewnętrzny |
| `errors_egress` | `glitchtip`, `mail` | wyjście (webhooki, zewnętrzny SMTP) i relay |
| `errors` (internal) | `glitchtip`, `glitchtip-db` | baza |

Poczta (reguły alarmów, zaproszenia, reset hasła GlitchTipa) idzie przez relay serwisu (`mail:587`),
ale z podsieci `errors_egress` relay przyjmuje **wyłącznie** nadawcę `glitchtip@<SITE_DOMAIN>` – każdy
inny dostaje 554 (`smtpd_sender_restrictions` przy usłudze `mail`, sprawdzone na boky/postfix 5.1.0).
Domena `SITE_DOMAIN` musi zostać w `ALLOWED_SENDER_DOMAINS`. Zamiast relaya: `GLITCHTIP_EMAIL_URL=
smtp+tls://użytkownik:hasło@smtp.dostawca:587` (wychodzi przez `errors_egress`), a bez poczty w ogóle:
`GLITCHTIP_EMAIL_URL=consolemail://` (listy w logu kontenera; alarmy GlitchTipa wtedy nie działają).

Zasoby: `glitchtip` 768 MB / 1 CPU (w spoczynku ~170 MB), `glitchtip-db` 512 MB / 1 CPU. Kolejka i cache
w Postgresie GlitchTipa (`VALKEY_URL` pusty) – Redis platformy nie jest mu ani potrzebny, ani dostępny.
Retencja 30 dni (`GLITCHTIP_RETENTION_DAYS` – sprawdzone w obrazie 6.2.6: zdarzenia, transakcje, pliki,
logi i uptime = 30; wydania 365, bez danych osób). Katalog `/code/uploads` (wolumen `glitchtip_uploads`)
jest zapisywalny dla użytkownika obrazu (uid 5000). **Dysk**: baza GlitchTipa leży na tym samym dysku co
serwis – watchdog (§ 3.2) alarmuje przy < 10 % wolnego miejsca; przy alarmie sprawdź
`docker system df -v | grep glitchtip` i w razie potrzeby obniż `GLITCHTIP_RETENTION_DAYS`. Wolumeny
`glitchtip_pg` i `glitchtip_uploads` **nie** są w kopii zapasowej – zdarzenia błędów nie są danymi do
odtwarzania.

### 44.3. Reguły alarmów i konta w GlitchTipie

W projekcie: *Settings → Projects → platforma → Project Alerts → Create*:

| Reguła | Ustawienie | Po co |
|---|---|---|
| nowy rodzaj błędu | „new issue” (domyślnie), e-mail do zespołu | jeden list na nowy problem, a nie na każde wystąpienie |
| seria | „more than **20** events in **10** minutes” | awaria w trakcie oddawania prac |
| powrót błędu | „regression” | wydanie, które coś zepsuło na nowo |

Dyżurni: samorejestracja jest wyłączona, a zaproszenie (*Organization → Members → Invite*) działa
wyłącznie dla istniejącego konta. Konto **bez hasła** (nic nie zostaje w historii powłoki):

```bash
docker compose --profile monitoring exec glitchtip ./manage.py shell -c \
  "from django.contrib.auth import get_user_model as U; U().objects.create_user('dyzurny@qaif.org', None)"
```

potem zaproszenie do organizacji; osoba ustawia hasło przez „Forgot password” na stronie logowania
(wymaga działającej poczty, § 44.2a) i od razu włącza TOTP.

### 44.4. Monitor dostępności (`uptime`)

```bash
docker compose --profile monitoring up -d uptime
docker compose --profile monitoring logs -f uptime        # „ok / FAIL” każdego celu co minutę
```

Program: `backend/apps/monitoring/uptime.py` – jeden plik, sama biblioteka standardowa (parsuje się na
Pythonie 3.10). Cele z tych samych zmiennych, z których Caddy składa konfigurację:
`https://<SITE_DOMAIN>/` i `/healthz/` (`"status": "ok"`), to samo dla każdej domeny z `EXTRA_DOMAINS`
(dla nas `iqo-official.org`; bez `www.`), `https://<SITE_DOMAIN>/status.json`, `https://live.<…>/`
(gdy `LIVEKIT_URL`), `https://errors.<domena>/_health/` (gdy `ERRORS_PROXY=1`), laboratorium
notebooków `https://<SITE_DOMAIN>/static/notebook-lab/current.json` (gdy `UPTIME_NOTEBOOK_LAB=1`, § QC-01;
wykonawca `notebook-runner` nie ma sieci – jego stan pokazuje healthcheck compose'a) oraz
`UPTIME_EXTRA_URLS` (sufiks `|json` = wymagaj `"status": "ok"`). Do tego certyfikat TLS każdego hosta.

| Zdarzenie | List |
|---|---|
| 3 porażki pod rząd (≈ 3 min) | „AWARIA” – raz |
| awaria trwa | przypomnienie po 1 h, 2 h, 4 h, 8 h … najrzadziej raz na 24 h |
| 2 sukcesy pod rząd po awarii | „POWRÓT” z czasem przerwy – tylko, jeśli poszedł list o awarii |
| certyfikat < 14 dni albo nieważny | „CERTYFIKAT” od razu, potem raz na dobę; po odnowieniu „CERTYFIKAT OK” |

Wszystko z jednego przebiegu to **jeden** list (śmierć hosta ≠ dziesięć listów), a twardy limit to
6 listów na godzinę – nadmiar czeka i jedzie w następnym. Odbiorcy: `UPTIME_ALERT_EMAILS`, a gdy pusty –
`ALERT_EMAILS` (watchdog). **Przerwa planowa** (`scripts/maintenance.sh on` – plik `maintenance/on`,
montowany tylko do odczytu) nie daje listów o porażkach HTTP; przerwa nieplanowana (strona zastępcza
przy leżącym `web`, bez pliku `on`) alarmuje normalnie. Stan (trwające awarie, zaległe listy) leży
w wolumenie `uptime_state` i przeżywa restart. `uptime` stoi w sieci `edge` (wyjście na adresy
publiczne, relay `mail`) – bez sekretów i bez `.env`.

Usługa chodzi na obrazie aplikacji; `scripts/deploy.sh` odtwarza ją na nowym obrazie przy każdym
wdrożeniu (jeśli w ogóle działa).

### 44.5. Monitor spoza tego serwera (zalecane – wybór operatora)

`uptime` i Kuma stoją na tej samej maszynie co serwis: śmierć hosta, sieci u dostawcy albo zasilania
zabiera je razem z nim i **nikt nie dostaje listu**. Dwa warianty, do wyboru:

- **(a) kopia skryptu na innej maszynie** (dowolny Linux z Pythonem ≥ 3.10 i dostępem do SMTP):
  ```bash
  scp backend/apps/monitoring/uptime.py inna-maszyna:/opt/uptime/uptime.py
  # crontab -e na tamtej maszynie:
  * * * * * SITE_DOMAIN=olimpiadakwantowa.pl EXTRA_DOMAINS=iqo-official.org \
    UPTIME_ALERT_EMAILS=dyzurny@qaif.org UPTIME_SMTP_HOST=smtp.dostawca.example \
    UPTIME_SMTP_PORT=587 UPTIME_SMTP_STARTTLS=1 UPTIME_FROM=uptime@qaif.org \
    UPTIME_STATE_FILE=/opt/uptime/state.json python3 /opt/uptime/uptime.py --once
  ```
  (relay serwisu jest stamtąd nieosiągalny – potrzebny serwer SMTP, który przyjmie list z tamtej
  maszyny bez hasła, np. jej własny relay; nadawca w domenie, która na to pozwala),
- **(b) darmowa usługa zewnętrzna** (UptimeRobot, Better Stack, HetrixTools – plan bezpłatny co 5 min):
  monitor słowa kluczowego na `https://olimpiadakwantowa.pl/status.json` i
  `https://iqo-official.org/healthz/`, szukane `"status": "ok"` (albo `"status":"ok"` – zależnie od
  formatowania odpowiedzi), powiadomienie e-mail; do tego „SSL expiry” 14 dni. Usługa widzi wyłącznie
  publiczne adresy i poziomy z § 3.1 (bez liczb i dat), więc nie jest odbiorcą danych osobowych.

### 44.6. Błędy JavaScriptu (opcjonalnie)

`SENTRY_BROWSER=1` i **publiczny** DSN dla przeglądarek w `.env` + `docker compose up -d web`:

```ini
SENTRY_BROWSER=1
SENTRY_BROWSER_DSN=https://<klucz>@errors.<domena>/<nr>     # wyłącznie https i nazwa z kropką
```

Najlepiej **osobny projekt** w GlitchTipie (osobny klucz z własnym limitem – § 44.2 krok 6): klucz
przeglądarki jest jawny w HTML-u każdej strony. Gdy `SENTRY_BROWSER_DSN` jest pusty, loader bierze
`SENTRY_DSN` – ale tylko jeśli ten jest publiczny (`https://…`); DSN wewnętrzny (`http://…@glitchtip…`)
wyłącza loader. Każda strona publiczna dostaje `<script nonce src="/static/monitoring/errors.js">`
(bez SDK i bez CDN), a CSP – origin `errors.<domena>` w `connect-src` (nic więcej). Loader wysyła
najwyżej 5 zdarzeń na stronę, bez duplikatów, z adresem strony bez zapytania i z zamaskowanymi
tokenami w ścieżce, komunikatem po tym samym filtrze co serwer; żadnych ciasteczek, User-Agenta ani
identyfikatora konta.

### 44.7. Wyłączenie i wycofanie

- błędy aplikacji: `SENTRY_DSN=` i `SENTRY_BROWSER=0` w `.env`, `docker compose up -d web worker beat` –
  klient nie startuje, CSP i strony wracają do stanu sprzed OPS-02, wiersz rejestru znika,
- adres: `ERRORS_PROXY=0`, `bash scripts/proxy_config.sh update`,
- usługi: `docker compose --profile monitoring stop glitchtip glitchtip-db uptime`; dane usuwa dopiero
  `docker compose --profile monitoring rm -sf glitchtip glitchtip-db` +
  `docker volume rm <projekt>_glitchtip_pg <projekt>_glitchtip_uploads` (prefiks z `docker volume ls`),
- aktualizacja GlitchTipa: nowy tag **i** skrót w `docker-compose.yml` (osobny commit), potem
  `docker compose --profile monitoring pull glitchtip && docker compose --profile monitoring up -d glitchtip`
  (migracje przy starcie). Przed przeskokiem wersji głównej – notatki wydania na glitchtip.com/blog
  (GlitchTip 6 łączy web i worker w jednym procesie; następne wersje odrzucają `SERVER_ROLE=worker`).

## 45. Zmiana hasła w panelu konta (AUTH-01b, `docs/tasks/AUTH-01b.md`)

Nowa aplikacja `apps.password_change` – **bez migracji, bez zmiennych środowiskowych, bez flagi**:
ekran `/account/password/` działa po wdrożeniu dla każdego zalogowanego konta, we wszystkich konkursach
(także pod prefiksem ścieżki).

- **Jedna droga do hasła i adresu.** Zmiana hasła i adresu e-mail żąda **aktualnego hasła**
  (`apps.accounts.reauth`); konto bez hasła (Google/Facebook) ustawia je najpierw linkiem na obecny
  adres. Pozostałe drogi są zamknięte: `WAGTAIL_PASSWORD_MANAGEMENT_ENABLED = False` i
  `WAGTAIL_EMAIL_MANAGEMENT_ENABLED = False` (w `/cms/account/` nie ma paneli „Hasło” ani pola e-mail),
  `/admin/password_change/` i `/admin/password_change/done/` przekierowują na `/account/password/`.
  Superużytkownik zmienia **cudze** hasło w `/admin/` jak dotąd (formularz użytkownika) – to czynność
  operatora, nie samoobsługa.
- **Seria pomyłek:** 5 kolejnych złych haseł w jednej sesji (wspólnie: zmiana hasła i zmiana adresu)
  kończy sesję – dalsze próby idą przez logowanie (limit `login`, 2FA). W audycie `diff.consecutive`
  i `diff.session_ended`. Licznik żyje w sesji, nie trzeba go czyścić.
- **Limit:** `password_change` – 10 POST-ów na godzinę **na konto** (`REST_FRAMEWORK["DEFAULT_THROTTLE_RATES"]`,
  licznik `apps.web.throttle` w Redisie). Zmiana adresu e-mail i przycisk „Wyślij mi link do ustawienia
  hasła” liczą się w scope `password_reset` (5/h) – od AUTH-01b też **na konto**, nie na adres IP.
  Odmowa mówi „na tym koncie”, nie „z tego adresu”.
- **Sesje:** zmiana hasła wylogowuje pozostałe sesje konta w aplikacji (skrót hasła w sesji Django) i kasuje
  tokeny API; bieżąca sesja i znacznik 2FA zostają (także gdy `check_password` podniósł skrót po zmianie
  `PASSWORD_HASHERS`). **Sesje edytora django CMS** (osobna baza, ciasteczko `djcms_sessionid`) zmiana
  hasła **nie** kończy – wygasają po `DJCMS_SSO_SESSION_SECONDS` (domyślnie 2 h). Redaktor dostaje o tym
  zdanie na ekranie i w liście; przy podejrzeniu przejęcia zablokuj konto w django CMS (§ 22.3).
- **Poczta:** list „Hasło do konta zostało zmienione” idzie kolejką `mail` (worker) w języku żądania,
  od nadawcy konkursu, z godziną w strefie ucznia (TZ-01) albo konkursu (`Competition.time_zone`) i
  linkiem do `/password-reset/` pod hostem konkursu. Kolejkowanie jest odporne na awarię brokera:
  zmiana się udaje, a w logu `web` zostaje `Nie udało się zakolejkować listu o zmianie hasła dla konta <id>`
  – wtedy sprawdź Redis/worker jak przy innych listach.
- **Audyt:** `password.changed`, `password.change_failed`, `account.email_change_failed`,
  `password.set_link_sent` – bez sekretów.
- **Motyw IQO:** w pasku konta adres e-mail jest odnośnikiem do ustawień konta (fragment
  `web/_account_who.html`). Panele mają to od razu; na **stronach publicznych** z motywem `iqo-quantum`
  odnośnik pojawi się po wgraniu paczki **1.1.1** (nagłówek i jedna reguła CSS; `min_app_version`
  **0.45.0**, czyli dopiero po wdrożeniu wydania z AUTH-01b – na starszej aplikacji wgranie jest odrzucane):

```sh
python themes/iqo-quantum/build_zip.py   # → themes/iqo-quantum/dist/iqo-quantum-1.1.1.zip (laptop)
scp -i ~/.ssh/olimpiada_deploy themes/iqo-quantum/dist/iqo-quantum-1.1.1.zip deploy@<serwer>:/tmp/
docker compose exec -T web python manage.py theme_install - --activate iqo < /tmp/iqo-quantum-1.1.1.zip
```

  Bez tego kroku nic się nie psuje – 1.1.0 pokazuje adres jako zwykły tekst. Cofnięcie: aktywacja 1.1.0
  (§ 30.1).
- **Wycofanie funkcji:** usunięcie wiersza `apps.password_change` z `INSTALLED_APPS` i rozwinięcia
  wzorców w `apps/web/urls.py` oraz sekcji „Hasło” w `web/account/profile.html` (danych do sprzątania
  nie ma – funkcja niczego nie przechowuje poza `accounts.User.password` i audytem). Wymóg hasła przy
  zmianie adresu i zamknięcie dróg Wagtaila/admina zostają – to poprawki bezpieczeństwa, nie część ekranu.

## 46. Monitoring z zewnątrz (OPS-03, `docs/tasks/OPS-03.md`)

Watchdog (§ 3.2) i Uptime Kuma (§ 3.1) stoją na tym samym VPS-ie, co serwis – śmierć hosta, sieci
u dostawcy albo zasilania zabiera je razem z nim. Workflow **`.github/workflows/uptime.yml`** chodzi
na infrastrukturze GitHuba (repozytorium publiczne – zero kosztów, zero nowych kont, zero sekretów:
tylko wbudowany `GITHUB_TOKEN` z `contents: read` i `issues: write`) i co 10 minut uruchamia
`scripts/uptime_external.py` (sama biblioteka standardowa, Python ≥ 3.10).

### 46.1. Co jest sprawdzane

| Sprawdzenie | Awaria | Ostrzeżenie |
|---|---|---|
| `GET /` na `olimpiadakwantowa.pl` i `iqo-official.org` | brak odpowiedzi w 20 s, kod ≠ 200 | odpowiedź > 5 s |
| `GET /healthz/` (obie witryny) | kod ≠ 200, `status` ≠ `ok` | > 5 s |
| `GET /status.json` → `status` (obie) | ≠ `ok` (`degraded` z listą podsystemów, `maintenance`) | > 5 s |
| `GET /status.json` → `backup_restore_check` | `failed`, `stale` (§ 43.5) | `unknown`/brak |
| `GET https://live.olimpiadakwantowa.pl/` | kod ≠ 200 albo treść ≠ `OK` | > 5 s |
| certyfikat TLS (3 hosty) | uzgodnienie nieudane (wygasły, zła nazwa), < 7 dni | < 14 dni |

Awaria jest **potwierdzona**, gdy to samo sprawdzenie nie przejdzie w dwóch próbach odległych
o 2 minuty w tym samym przebiegu (druga próba tylko wtedy, gdy pierwsza coś znalazła).
Ostrzeżenia nie zakładają zgłoszenia – widać je w podsumowaniu przebiegu (*Actions → Uptime*) i
w treści otwartego zgłoszenia. Inną listę adresów ustawia się bez zmiany kodu: *Settings → Secrets
and variables → Actions → Variables* `UPTIME_SITES` / `UPTIME_LIVE` (adresy `https://` rozdzielone
spacją; pusta zmienna = domyślne).

### 46.2. Alarm: zgłoszenie `awaria`

- **Potwierdzona awaria, brak otwartego zgłoszenia** → nowe zgłoszenie z etykietą `awaria` (etykietę
  workflow zakłada sam). GitHub wysyła list **każdemu, kto obserwuje repozytorium** (*Watch → All
  Activity* albo *Custom → Issues*) – dyżurni muszą obserwować repozytorium, inaczej list nie przyjdzie.
- **Zgłoszenie otwarte, ten sam zestaw awarii** → nic (bez komentarza co 10 minut).
- **Zgłoszenie otwarte, inny zestaw** → komentarz „Nowe/Wróciły” i odświeżona treść.
- **Wszystko przechodzi** → komentarz i **zamknięcie**. Przy migotaniu (porażka w jednej z dwóch
  prób) zgłoszenie zostaje otwarte.
- Własne zgłoszenie workflow rozpoznaje po znaczniku `<!-- uptime-external -->` w treści; zgłoszeń
  `awaria` zakładanych ręcznie nie dotyka. Zamknięcie zgłoszenia ręką przy trwającej awarii = nowe
  zgłoszenie w następnym przebiegu.
- Przebieg kończy się na zielono także przy awarii serwisu (alarmem jest zgłoszenie). **Czerwony
  przebieg znaczy, że zepsuł się sam monitoring** (np. `gh` odmówił) – list o nim dostaje osoba,
  która ostatnio zmieniła crona w `uptime.yml`.

Ograniczenia, które trzeba znać:

- cron GitHuba bywa **opóźniony** (kilkanaście–kilkadziesiąt minut w godzinach szczytu) i gubi
  pojedyncze przebiegi – to alarm „w ciągu kwadransa–pół godziny”, nie „w ciągu minuty”,
- po **60 dniach bez commitów** w repozytorium GitHub **wyłącza** zaplanowane workflow (jeden list do
  osób z prawem zapisu). Sprawdzenie i włączenie: `gh workflow list --all` → `gh workflow enable uptime.yml`
  (albo *Actions → Uptime → Enable workflow*). Między wydaniami olimpiady zajrzyj tam raz w miesiącu,
- cron chodzi wyłącznie z `main` – workflow działa od scalenia; przebieg ręczny: *Actions → Uptime →
  Run workflow* albo `gh workflow run uptime.yml`.

### 46.3. Co zrobić, gdy przyszło zgłoszenie `awaria`

1. Treść zgłoszenia mówi, **które** sprawdzenia padły. Wszystko naraz (`/`, `/healthz/`, TLS,
   LiveKit) = host albo sieć: konsola dostawcy VPS (stan maszyny, restart), potem § 7.
2. Tylko `/status.json`/`/healthz/` = aplikacja: `docker compose ps`, § 3.3.
3. `tryb prac technicznych` = strona z § 20 jest włączona – zamierzenie albo zapomniane
   `scripts/maintenance.sh off`. Na zaplanowane, dłuższe okno (np. § 19) można wyłączyć workflow
   (`gh workflow disable uptime.yml`) i **włączyć z powrotem** po oknie – albo pozwolić mu założyć
   zgłoszenie i samemu je zamknąć.
4. `backup_restore_check = failed/stale` = § 43.5. TLS < 7 dni = Caddy nie odnawia certyfikatu:
   `docker compose logs proxy | grep -i acme`, rekordy DNS, port 80.
5. Zgłoszenie zamknie się samo po powrocie; zostaw w nim komentarz z przyczyną – to jest historia awarii.

Lokalnie (laptop, dowolna maszyna z Pythonem ≥ 3.10): `python3 scripts/uptime_external.py`
(bez `--issues` niczego nie zapisuje w GitHubie).

### 46.4. Druga opinia: darmowy pinger (ręcznie, opcjonalnie)

Workflow GitHuba to wciąż jedna firma i cichy wyłącznik po 60 dniach. Zalecany drugi, niezależny
monitor – np. UptimeRobot (plan darmowy, *Keyword* `"status": "ok"` na `/status.json` obu witryn,
co 5 min, powiadomienia na adres spoza domeny serwisu). Konto zakłada człowiek; instrukcja krok po
kroku: `deploy/monitoring/README.md` § 5.

## 47. Skanowanie zależności (SEC-02, `docs/tasks/SEC-02.md`)

Wszystko dzieje się w GitHub Actions – **na serwerze nie ma nic do wdrożenia** (bez migracji, bez
zmiennych, bez nowych kontenerów). Ten rozdział mówi, co oznacza czerwony job, jak dopisać wyjątek
i co zrobić z raportem okresowym.

| Gdzie | Kiedy | Co sprawdza | Skutek |
|---|---|---|---|
| CI `pip-audit` | każdy PR, `main`, `v*` | zależności Pythona: backend, djcms, narzędzia budowy JupyterLite (OSV) | czerwono przy podatności **z poprawką** |
| CI `trivy (obraz web/djcms)` | jw., po `image` | pakiety Debiana i Pythona w zbudowanym obrazie | czerwono przy CRITICAL/HIGH **z poprawką**; SARIF → Security |
| CI `łańcuch dostaw` | jw. | SHA akcji, wyjątki Trivy, vendor JS ↔ zapis wersji/skrótów | czerwono przy złamaniu reguły |
| `security-scan.yml` | poniedziałek 4:17 UTC | obrazy usług z compose + nasz `olimpiada-web:main` z GHCR | zgłoszenie `security-scan` (raport) |
| `vendor-upstream.yml` | 1. dzień miesiąca | JS zwendorowany i z CDN vs npm, OSV, SRI | zgłoszenie `vendor-js` (raport) |
| Dependabot | poniedziałek 6:00 | pip (backend), uv (djcms), docker, docker-compose, akcje | PR-y z etykietą `dependencies` |

### 47.1. Czerwony `pip-audit`

Podsumowanie joba (zakładka *Summary*) wymienia pakiet, identyfikator (GHSA/PYSEC + CVE) i wersję
z poprawką. Kolejność decyzji:

1. **Podnieś wersję.** Backend: poprawka mieści się zwykle w zakresie z `backend/pyproject.toml` –
   wtedy wystarczy przebudować obraz (`scripts/deploy.sh` instaluje najnowsze w zakresie), a w PR
   wystarczy podnieść dolną granicę (`>=6.1.3`), żeby obraz nie mógł wziąć wersji podatnej. Poza
   zakresem – przesunięcie granicy to zwykła zmiana zależności z pełnym przebiegiem testów. djcms:
   zmiana pinu w `djcms/pyproject.toml` + `uv lock` (w katalogu `djcms/`).
2. **Wyjątek** – tylko gdy podatność nas nie dotyczy albo poprawka wymaga większej pracy.
   Dopisz do `.security/pip-audit-ignore.toml`:

   ```toml
   [[ignore]]
   id = "GHSA-xxxx-xxxx-xxxx"          # albo CVE-… z raportu
   package = "nazwa-pakietu"
   reason = "Dlaczego nas nie dotyczy / na co czekamy – pełne zdanie, sprawdzalne."
   expires = 2026-12-31                 # data bez cudzysłowów, najdalej 180 dni od dziś
   ```

   Po terminie wpis przestaje działać i job znów jest czerwony – wtedy przegląd od nowa (przedłużenie
   = nowa data **i** aktualny powód). Ostrzeżenie „wyjątki, które niczego nie dotyczą” = usuń wpis.

Podatność **bez** poprawki jest ostrzeżeniem (żółta adnotacja), nie blokadą – wraca w każdym
przebiegu, dopóki nie wyjdzie poprawka, i wtedy job zrobi się czerwony sam.

Lokalnie (gdy ktoś ma `uv`; **z katalogu `backend/`** – tylko tak uv widzi `[tool.uv]` z override'em
Django): `cd backend && uv pip compile pyproject.toml --extra dev --python-version 3.14
--python-platform x86_64-manylinux_2_28 -o /tmp/req.txt && uvx pip-audit -r /tmp/req.txt --no-deps
--disable-pip --vulnerability-service osv`.

### 47.2. Czerwony `trivy (obraz web)` / `trivy (obraz djcms)`

Log kroku „Trivy – bramka” ma tabelę: pakiet, zainstalowana wersja, wersja z poprawką. Pełny obraz
(także podatności bez poprawki) – zakładka **Security → Code scanning** (kategoria `trivy-web` /
`trivy-djcms`) albo artefakt `trivy-<obraz>` przebiegu (SARIF).

- **Pakiet Debiana** (`libssl3t64`, `libc6`…): warstwa runtime obu Dockerfile'ów robi
  `apt-get upgrade` (łatki z `trixie-security`, których obraz bazowy jeszcze nie ma – pierwszy
  przypadek: libpcre2, CVE-2026-103111). Warstwa jest w cache'u, dopóki nie zmieni się obraz bazowy;
  gdy poprawka wyszła później, przebuduj bez cache'u albo poczekaj na nowy digest
  `python:3.14-slim-trixie` (zwykle dzień–dwa). Brak poprawki w Debianie = wyjątek niżej.
- **Pakiet Pythona** w `/opt/venv`: jak w § 47.1 – Trivy widzi to, co faktycznie zainstalowano.
  Systemowego `pip` z obrazu bazowego nie ma (usuwany w Dockerfile'ach): pip 26.2.1 niesie zwendorowane
  urllib3/msgpack/setuptools ze znanymi podatnościami, a aplikacja go nie używa.
- **Wyjątek** – `.security/trivyignore.yaml` (format Trivy):

  ```yaml
  vulnerabilities:
    - id: CVE-2026-12345
      purls:
        - "pkg:deb/debian/libexample@1.2.3-1?distro=debian-13"   # opcjonalnie: zawęź do pakietu
      statement: "Dlaczego nas nie dotyczy – pełne zdanie."
      expired_at: 2026-12-31
  ```

  Job `łańcuch dostaw` odrzuci wpis bez `statement`, bez `expired_at`, przeterminowany albo z terminem
  dalej niż 180 dni. Trivy sam przestaje honorować wpis po `expired_at`.

Wysłanie SARIF nie blokuje (`continue-on-error`) – gdyby code scanning wyłączono w ustawieniach,
wynik i tak jest w artefakcie, a bramka działa niezależnie.

### 47.3. Zgłoszenie „Skan obrazów kontenerów” (`security-scan`, co tydzień)

Jedno otwarte zgłoszenie, treść podmieniana co tydzień; komentarz (czyli powiadomienie) tylko wtedy,
gdy wyniki się zmieniły. Tabela: obraz, plik compose, digest skanowanego tagu, liczba CRITICAL/HIGH
i ile z nich ma poprawkę; rozwijane listy CVE z poprawką; pełne JSON-y w artefakcie przebiegu (90 dni).

Co zrobić:
- **„z poprawką” > 0** – sprawdź, czy dostawca wydał nowszy tag (zwykle tak; Dependabot
  `docker-compose` mógł już otworzyć PR). Podbij tag w pliku compose, przejdź procedurę danej usługi
  (Postgres – § 19, MinIO – § 24.4 i polityki w `deploy/minio/`, LiveKit – § 36) i wdróż zwykłą
  ścieżką.
- **tylko bez poprawki** – nic do zrobienia od ręki; oceń ekspozycję (czy usługa wystaje do
  internetu – Caddy, LiveKit, Jitsi – czy siedzi w sieci `internal`).
- **„błąd skanu”** – zwykle limit Docker Hub albo tag usunięty z rejestru; log w artefakcie
  (`<obraz>.error`).
- `olimpiada-web:main` z GHCR – podatności w już opublikowanym obrazie: nowe wydanie (przebudowa)
  zwykle je usuwa.

Ręczne uruchomienie: Actions → „Skan obrazów (tygodniowy)” → *Run workflow*.

### 47.4. Zgłoszenie „JS spoza repozytorium” (`vendor-js`, co miesiąc) i rejestr `.security/vendor.toml`

Rejestr opisuje każdą bibliotekę JS spoza repozytorium: zwendorowane (`livekit-client`, KaTeX), z CDN
z SRI (htmx, Alpine CSP, Swagger UI, pdf.js) i zewnętrzne bez wersji (gtag.js). Job CI
`łańcuch dostaw` (`scripts/security/vendor_check.py check`) wywraca się, gdy:
- plik w katalogu biblioteki nie ma skrótu w `VERSION`/`SHA384`/`SHA256SUMS` (podmieniony albo
  dorzucony bez aktualizacji zapisu),
- pojawił się katalog `vendor/<x>` albo `<script src="https://…">` w szablonie, którego nie ma
  w rejestrze,
- wersja z CDN jest wpisana w różnych plikach różnie (pdf.js: `review-annotations.js` i `upload-preview.js`).

Zgłoszenie miesięczne mówi: nowsza wersja w npm (albo nowa wersja główna), znane podatności naszej
wersji (OSV), czy suma paczki npm zgadza się z zapisaną przy wendorowaniu i czy SRI zgadza się
z plikiem na CDN. **Rozjazd SRI albo sumy** = pilne (przeglądarki odrzucą skrypt / ktoś podmienił
paczkę) – sprawdź ręcznie przed czymkolwiek innym. Nowsza wersja = decyzja, nie obowiązek:

- livekit-client: `LIVEKIT_CLIENT_VERSION=x.y.z scripts/vendor_livekit_client.sh`, test pokoju (§ 36),
- KaTeX: procedura w `backend/apps/problem_translations/static/problem_translations/vendor/katex/VERSION`
  + nowy `SHA256SUMS` (`cd …/katex && sha256sum fonts/*.woff2 > SHA256SUMS`),
- CDN (htmx, Alpine, Swagger UI, pdf.js): nowa wersja i nowy skrót SRI w szablonie/ustawieniach
  (`curl -s <url> | openssl dgst -sha384 -binary | base64`).

Nowa biblioteka JS = nowy wpis w `.security/vendor.toml` w tym samym PR.

### 47.5. Akcje GitHuba przypięte SHA

Każde `uses:` w `.github/workflows/` ma postać `właściciel/akcja@<40 znaków SHA> # vX.Y.Z`
(`scripts/security/policy_check.py`, job `łańcuch dostaw`). Nowa akcja: SHA wydania z
`gh api repos/<właściciel>/<akcja>/git/matching-refs/tags/vX` (przy tagu adnotowanym – SHA commita,
na który wskazuje). Wersje podbija Dependabot (ekosystem `github-actions`). Wersje skanerów
(`TRIVY_VERSION`, `PIP_AUDIT_VERSION` w `ci.yml`, `TRIVY_VERSION` w `security-scan.yml`) podbija się
ręcznie, kilka dni po wydaniu.

### 47.6. Dependabot

PR-y w poniedziałki: drobne podbicia zebrane w jeden PR na ekosystem, wersje główne osobno, każde
wydanie „odleżałe” 7 dni. Backend (`pip`, bez blokady) dostaje PR wyłącznie, gdy wydanie wychodzi poza
zakres w `backend/pyproject.toml` – łatki w zakresie wchodzą same przy budowaniu obrazu. djcms idzie
ekosystemem `uv` (pyproject + `uv.lock` razem). Python 3.14 → 3.15 oraz wersje główne Postgresa
i Redisa są ignorowane – to decyzje z własną procedurą. Tak samo (DEP-01, 5.10.2026; uzasadnienia
w komentarzach `.github/dependabot.yml`): numpy ≥ 2.5 (linia Pyodide w notebook-lab, QC-01),
wersja główna Uptime Kumy (2.x migruje dane bez drogi powrotu) i obraz
Playwrighta (idzie w parze z `playwright==` w `e2e/requirements.txt`; oba podbite do 1.65.2
29.11.2026). Wpis dla redis-py ≥ 6.5 (kombu 5.6 deklarował `redis<6.5`) zniknął 21.11.2026 razem
z przejściem na Celery/kombu 5.7 (`redis>=6.4,<9`), a 29.11.2026 zniknęła i granica `<6.5`
w pyproject: klient to linia 8.2 (`redis>=8.2,<8.3`; co zmienia RESP3 i domyślne limity czasu –
komentarz przy pinie); kolejne wydania mniejsze 8.x przychodzą zwykłymi PR-ami, a 9.x czeka
także na kombu. PR Dependabota
przechodzi ten sam CI co każdy inny (testy + skany); scalanie ręcznie, po przeglądzie.

### 47.7. Jednorazowo w ustawieniach repozytorium (administrator GitHuba)

```sh
gh label create dependencies   --color 0366d6 --description "Aktualizacje zależności" --force
gh label create python         --color 3572A5 --force
gh label create docker         --color 0db7ed --force
gh label create github-actions --color 000000 --force
# security-scan i vendor-js zakładają workflowy same.
```

- *Settings → Code security*: włącz **Dependabot alerts** i **Dependabot security updates**
  (bez tego Dependabot otwiera wyłącznie PR-y z wersjami, nie z poprawkami bezpieczeństwa),
  **Code scanning** – przyjmowanie SARIF (repozytorium publiczne: bez dodatkowej licencji).
- *Settings → Branches → main*: dopisz do wymaganych checków `pip-audit (zależności Pythona)`,
  `łańcuch dostaw (SHA akcji, vendor JS, wyjątki)`, `trivy (obraz web)`, `trivy (obraz djcms)`.
- Workflowy okresowe ruszają dopiero po scaleniu do `main` (harmonogram działa tylko na gałęzi
  domyślnej); pierwszy przebieg najlepiej wywołać ręcznie (*Run workflow*).

### 47.8. Obrazy usług compose: Caddy 2.10, ClamAV 1.5 (DEP-02, 5.10.2026)

PR Dependabota `compose-images`: `caddy` 2.8 → 2.10, `clamav/clamav` 1.4 → 1.5, `louislam/uptime-kuma`
1.23.16 → 1.23.17 (łatka bezpieczeństwa linii 1.x, reguła `ignore` dla 2.x zostaje), `axllent/mailpit`
v1.24 → v1.30 (wyłącznie profil `dev`). Wchodzą `scripts/deploy.sh` (krok 4/8 `pull`, 4b odtwarza
`proxy` i `clamav`). Bez migracji i bez nowych zmiennych.

**Caddy 2.10 – zmiana, która bez poprawki zdjęłaby certyfikaty.** Od 2.10 Caddy nie zarządza
certyfikatem nazwy, którą pokrywa zarządzana nazwa wieloznaczna z konfiguracji (caddyserver/caddy#6959,
„wildcards used by default”). Przy `PLATFORM_SUBDOMAINS=1` blok `*.{$SITE_DOMAIN}` jest taką nazwą –
choć z `on_demand` nigdy nie dostaje certyfikatu wieloznacznego (on-demand wystawia na nazwę z SNI
przez HTTP-01/TLS-ALPN; DNS-01 nie mamy i 2.10 go nie próbuje – sprawdzone). Skutek bez poprawki
(żywy caddy:2.10, ACME na nieosiągalnym CA): przy starcie zarządzane wyłącznie domena główna
i `iqo-official.org`; `www.`, `meet.`, `monitor.`, `dj.`, `live.`, `lab.`, `errors.` – bez certyfikatu
(polityka nie on-demand → błąd TLS). Poprawka w `scripts/render_caddyfile.sh`: przypięcie
`tls force_automate { key_type p256 }` w tych blokach i `tls force_automate` w blokach `EXTRA_DOMAINS`;
`scripts/tests/render_caddyfile_test.sh` § 19 pilnuje listy `certificates.automate` po `caddy adapt`,
a `djcms_routing_test.sh` – uzgadniania TLS `www.`/`dj.` na żywym Caddym. `tls force_automate` nie
istnieje w 2.8, dlatego `proxy_config.sh render` waliduje plik w nowym obrazie (§ 23.3), a **powrót do
`caddy:2.8` wymaga cofnięcia całego PR-u** (sam tag obrazu z nowym generatorem nie wystartuje).
Pozostałe zmiany 2.9/2.10 bez wpływu na nas: ECH i profile ACME tylko z jawną opcją (nie mamy),
ARI przy odnowieniach (certmagic), wymiana klucza X25519MLKEM768 domyślnie, nagłówek `Via` zamiast
podwójnego `Server` z `reverse_proxy`, `GOMEMLIMIT` z limitu kontenera; ostrzeżenia
„Unnecessary header_up X-Forwarded-Proto” i „input is not formatted” – te same co w 2.8.

**ClamAV 1.5** (1.5.4): `StreamMaxLength` dalej 100 MB (`CLAMAV_STREAM_MAX_BYTES` bez zmian), TCP 3310,
`no-new-privileges` działa (freshclam i clamd jako `clamav`), ~1,0 GB w spoczynku (limit 3g wystarcza),
freshclam pobiera też nowe pliki podpisów `*.cvd.sign`. Klient z `apps/submissions/antivirus.py` na żywym
1.5: PING, EICAR → `Eicar-Test-Signature`, czysty plik wieloczęściowy, 99 MB – w porządku.

**Po wdrożeniu – sprawdź** (na serwerze, `cd /opt/olimpiada`):

```bash
docker compose exec -T proxy caddy version                    # v2.10.x
docker compose logs --since 15m proxy | grep -E '"level":"error"|could not get certificate' | tail
# Certyfikat każdej nazwy (wystawca, ważność) – przez proxy na tym serwerze, bez DNS:
# (pusta kolumna = brak certyfikatu)
for h in olimpiadakwantowa.pl www.olimpiadakwantowa.pl iqo-official.org www.iqo-official.org \
         live.olimpiadakwantowa.pl lab.olimpiadakwantowa.pl dj.olimpiadakwantowa.pl \
         meet.olimpiadakwantowa.pl monitor.olimpiadakwantowa.pl errors.olimpiadakwantowa.pl; do
  printf '%-34s %s\n' "$h" "$(echo | openssl s_client -connect 127.0.0.1:443 -servername "$h" 2>/dev/null \
    | openssl x509 -noout -issuer -enddate 2>/dev/null | tr '\n' ' ')"
done
echo | openssl s_client -connect 127.0.0.1:9000 -servername olimpiadakwantowa.pl 2>/dev/null \
  | openssl x509 -noout -subject -enddate                       # S3 pod :9000
curl -sS -o /dev/null -w '%{http_code}\n' https://olimpiadakwantowa.pl/status.json
# Subdomena konkursu (on-demand, zgoda z /internal/tls-allowed) – istniejący slug, np. z panelu:
curl -sS -o /dev/null -w '%{http_code}\n' --resolve <slug>.olimpiadakwantowa.pl:443:127.0.0.1 https://<slug>.olimpiadakwantowa.pl/
# ClamAV: wersja, PING i EICAR przez klienta aplikacji
docker compose exec -T clamav clamd --version                 # ClamAV 1.5.x/<daily>
docker compose exec -T clamav clamdcheck.sh                   # Clamd is up
# EICAR zakodowany base64 – bez `!` i `$` w wierszu polecenia (rozwinięcia powłoki interaktywnej)
docker compose exec -T web python manage.py shell -c "import base64,io; from apps.submissions.antivirus import ping,scan_stream; e=base64.b64decode('WDVPIVAlQEFQWzRcUFpYNTQoUF4pN0NDKTd9JEVJQ0FSLVNUQU5EQVJELUFOVElWSVJVUy1URVNULUZJTEUhJEgrSCo='); print(ping(), scan_stream(io.BytesIO(e)))"
docker compose logs --since 30m clamav | grep -E 'daily.c[lv]d (updated|is up-to-date)|ERROR' | tail -3
```

Oczekiwane: każda nazwa z wystawcą Let's Encrypt (albo ZeroSSL) i datą końca w przyszłości (nazwy,
których rekordu DNS jeszcze nie ma, np. `errors.`, mogą czekać na certyfikat – to nie regresja), 200
z `status.json`, `True ('INFECTED', 'Eicar-Test-Signature')`. Brak certyfikatu `www.`/`dj.`/`live.`
mimo tej wersji = proxy działa na starym pliku: `bash scripts/proxy_config.sh status`.

## 48. Smoke test i wycofanie wdrożenia (OPS-04, `docs/tasks/OPS-04.md`)

Każde wdrożenie (`scripts/deploy.sh`) kończy się **kontrolą dymną** z serwera, a gdy ta nie
przechodzi – automatycznym powrotem do poprzednich obrazów aplikacji, o ile to bezpieczne. Baza
danych i wolumeny **nigdy** nie są przy tym ruszane.

### 48.1. Co się dzieje przy wdrożeniu

| Krok | Co | Gdzie zostaje ślad |
|---|---|---|
| 2/8 | katalog `deploy-state/` jest omijany przy kasowaniu kodu (jak `.env`) | – |
| **2a/8** | `scripts/rollback.sh snapshot`: obraz **działającego** `web` (i `djcms`, gdy `DJCMS_ENABLED=1`) dostaje tag `olimpiada/web:previous` (`olimpiada/djcms:previous`), zapis wersji i zastosowanych migracji (`django_migrations`, baza główna i djcms) | `deploy-state/previous.env`, `migrations-before.txt`, `djcms-migrations-before.txt` |
| 4b–5a | jak dotąd (migracje i `collectstatic --clear` w entrypoincie `web`, czekanie na healthy, strona prac technicznych) | – |
| **5b/8** | `manage.py page_cache_clear` – bufor całych stron gościa (§ 13) wszystkich konkursów gaśnie przed kontrolą; niepowodzenie = ostrzeżenie (klucz bufora i tak zawiera `APP_VERSION`) | – |
| **5b/8** | `scripts/smoke.sh --server /opt/olimpiada --expect-version <wersja>` | `deploy-state/last-smoke.txt` |
| 5b/8 – przeszła | `rollback.sh record-success` (wersja, commit, obrazy), dalej kroki 6–8 i „dj.” | `deploy-state/deployed.env` |
| 5b/8 – nie przeszła | `rollback.sh auto` → wycofanie albo decyzja człowieka (§ 48.3), list do `ALERT_EMAILS`, ramka w logu, **kod 1** – kroki 6–8 i „dj.” się nie wykonują | `deploy-state/last-rollback.env`, `rollback-smoke.txt` |

**Nowy `web`, który nie wstaje** (najczęstsze złe wydanie): `docker compose up -d` w kroku 4b kończy
się błędem (proxy zależy od `web: healthy`). Wdrożenie nie urywa się wtedy, tylko pomija kroki 4c–5a
i przechodzi do 5b/8: kontrola dymna i `rollback.sh auto --reason …` – także przy `DEPLOY_SMOKE=0|warn`
i nawet gdy kontrola przypadkiem przejdzie (nieudany start jest porażką sam w sobie). Przy
`--maintenance` strona prac technicznych zostaje włączona (wycofanie jej nie rusza) – wyłącz ją po
sprawdzeniu serwisu z przepustką.

Wycofanie wraca razem z `web`/`worker`/`beat` także **działające** usługi w profilach na tym samym
obrazie: `notebook-worker`, `notebook-runner` (profil `notebooks`) i `uptime` (`monitoring`);
niedziałających nie włącza. Migawka ostrzega (i zapisuje `PREV_SMOKE_VERIFIED=0`), gdy obraz `:previous`
nie jest tym, który ostatnio przeszedł kontrolę (`deploy-state/deployed.env`) – np. po wdrożeniu
z `DEPLOY_SMOKE=0`; decyzja `auto` mówi wtedy o tym w uzasadnieniu i w liście. Kontrola dymna śledzi
przekierowania sama i wyłącznie w obrębie hosta (bez `curl -L`) – przepustka prac technicznych nie
trafia pod adres z `Location` na innym hoście.

Porządki po wdrożeniu nie kasują tagu `:previous` (nie liczy się do dwóch zostawianych tagów
`olimpiada/web`). Migawka sprzed wdrożenia przeżywa więc także wdrożenie tej samej wersji, które
odbiera staremu obrazowi tag wersji (`docker image prune` skasowałby obraz bez tagu).

### 48.2. Co sprawdza kontrola dymna

Wyłącznie żądania `GET` (bez logowania i formularzy), przez proxy **tego** serwera
(`curl --resolve <host>:<port>:127.0.0.1` – wynik nie zależy od DNS ani od sieci operatora),
z przepustką strony prac technicznych w konfiguracji curla (`-K -`, nie w argumentach). Hosty:
`SITE_DOMAIN` i aktywne konkursy z własnym hostem (`manage.py check_domains --hosts`; obraz bez tej
opcji albo niedziałający `web` – `EXTRA_DOMAINS`). Dla każdego hosta:

- `/` – 200 i nagłówek `Content-Security-Policy`; `SMOKE_PAGES` (domyślnie `/status/ /password-reset/`) – 200,
- `/healthz/` – 200 i `"status": "ok"`; `/status.json` – 200 i `"status": "ok"` (inna `version` niż
  wdrażana = **ostrzeżenie**: odpowiedź jest buforowana 30 s),
- `/login/` – 200, pole `csrfmiddlewaretoken`, ciasteczko `csrftoken`, CSP,
- plik statyczny z hashem manifestu i arkusze motywu (`/themes/…`, `/_theme/…` – np. IQO) **ze strony
  logowania** – 200 (strona główna bywa w buforze całych stron, § 13, z odnośnikami do plików sprzed
  `collectstatic --clear`),
- `/api/competitions/editions/current/` – 200 albo 404, zawsze JSON,
- raz: `https://live.<domena>/` < 500 przy `LIVEKIT_PROXY=1`; `/djcms/healthz/` = 200 i
  `/djcms/preview/` < 500 przy `DJCMS_ENABLED=1`.

Każde sprawdzenie do 3 prób co 5 s (`SMOKE_RETRIES`, `SMOKE_RETRY_DELAY`), limit 15 s na żądanie
(`SMOKE_TIMEOUT`), czas każdego w wydruku. Błąd TLS hosta innego niż `SITE_DOMAIN` (certyfikat, którego
jeszcze nie ma) – ostrzeżenie: wycofanie wydania certyfikatu nie naprawi. Ręcznie, w dowolnej chwili:

```sh
ssh … "cd /opt/olimpiada && bash scripts/smoke.sh --server /opt/olimpiada"   # jak wdrożenie
scripts/smoke.sh https://olimpiadakwantowa.pl https://<host-iqo>             # z laptopa (przez DNS)
```

Kod 0 – przeszła (ostrzeżenia dozwolone), 1 – co najmniej jeden błąd, 2 – złe wywołanie.

### 48.3. Decyzja: wycofać automatycznie czy nie

| Stan | Decyzja | Co robi wdrożenie |
|---|---|---|
| migawka jest, obraz `:previous` jest, **żadna** migracja (baza główna i djcms) nie przybyła od migawki | `auto` | wycofuje `web`, `worker`, `beat` (+`djcms`) do obrazów `:previous`, ponawia kontrolę z oczekiwaną poprzednią wersją, list „WYCOFANE” – kod skryptu 10 (albo 12, gdy po wycofaniu nadal źle) |
| przybyła migracja albo stanu migracji nie da się odczytać | `manual` | **nic nie wycofuje**, strona prac technicznych zostaje wyłączona (serwis działa na nowej wersji), list „potrzebna decyzja” z listą migracji i procedurą § 48.5 – kod 11 |
| brak migawki (pierwsza instalacja) albo obrazu `:previous` | `impossible` | jak wyżej – kod 11 |

Dlaczego tak: stary kod na nowszym schemacie bazy potrafi zgubić albo zepsuć dane (kolumna
`NOT NULL` bez wartości domyślnej, zmieniona semantyka pola), a cofnięcie migracji to już operacja na
danych. Automat robi tylko to, co jest odwracalne jednym poleceniem. Migracje czyta z tabeli
`django_migrations` (`SELECT` w kontenerze `db`) – to te same wiersze, które `showmigrations --plan`
pokazuje jako `[X]`, ale odczyt nie wymaga działającego `web`, a po nieudanym wdrożeniu `web` zwykle
nie działa.

Wycofanie zmienia w `.env` wyłącznie `APP_VERSION`, `WEB_IMAGE` i `DJCMS_IMAGE` (kopia całego pliku:
`deploy-state/env.before-rollback`) i wykonuje `docker compose up -d --no-deps --no-build web worker beat
[djcms]` – bez `down`, bez `-v`, bez `db`/`redis`/`minio`/`proxy`. Entrypoint `web` poprzedniego obrazu
robi `migrate` (no-op) i `collectstatic --clear` (pliki statyczne poprzedniej wersji – wolumen
`static_files` jest pochodną obrazu). Kod w `/opt/olimpiada` i konfiguracja proxy **zostają** w nowej
wersji – pełny powrót to wdrożenie poprzedniego tagu (`git checkout <tag> && scripts/deploy.sh …`).

### 48.4. Polecenia (na serwerze, `cd /opt/olimpiada`)

```sh
bash scripts/rollback.sh status                         # ostatnie udane wdrożenie, migawka, ostatnie wycofanie, decyzja
bash scripts/rollback.sh decide                         # auto (0) / manual (3) / impossible (4) z uzasadnieniem
bash scripts/rollback.sh run                            # wycofanie ręczne (pyta: wpisz TAK)
bash scripts/rollback.sh run --yes                      # bez pytania (np. ssh bez terminala)
bash scripts/rollback.sh run --yes --allow-migrations   # świadomie mimo nowych migracji (§ 48.5)
```

`run` bierze tę samą blokadę co wdrożenie i przełączniki djcms (`caddy/.lock`). Furtki przy
wdrożeniu (z laptopa): `DEPLOY_SMOKE=warn scripts/deploy.sh …` – porażka kontroli to tylko
ostrzeżenie, bez wycofania, wdrożenie idzie dalej; `DEPLOY_SMOKE=0` – bez kontroli (np. gdy kontrola
myli się z powodu niezwiązanego z wydaniem – i trzeba to potem poprawić w `smoke.sh`).

### 48.5. Procedura ręczna (kontrola nie przeszła, a automat nie wycofał)

1. **Co nie działa:** `cat deploy-state/last-smoke.txt`, `docker compose logs --tail 200 web`.
2. **Jakie migracje przybyły:** `bash scripts/rollback.sh decide`.
3. **Migracje wstecznie zgodne** (stary kod ich nie zauważa: nowe tabele, nowe kolumny z wartością
   domyślną albo `NULL`, nowe indeksy) – `bash scripts/rollback.sh run --allow-migrations`. Przy
   wdrożeniu poprawionej wersji migracje są już zastosowane (no-op).
4. **Inaczej:** naprawa do przodu (poprawka i kolejne wdrożenie – zwykle najszybciej) **albo** powrót
   bazy do kopii sprzed migracji: `bash scripts/maintenance.sh on`, `docker compose stop web worker
   beat` (strona włączona i aplikacja zatrzymana **przed** odtworzeniem), odtworzenie
   `pre-deploy-<znacznik>-<wersja>.dump` z `/opt/olimpiada-backups` (§ 2), `bash scripts/rollback.sh run
   --yes --allow-migrations`, kontrola `bash scripts/smoke.sh --server /opt/olimpiada` (z przepustką),
   `bash scripts/maintenance.sh off`. Wszystko, co uczestnicy zapisali między wdrożeniem a odtworzeniem,
   przepada – decyzja organizatora.
5. Po incydencie – § 7, krok 6.

### 48.6. `sync_competitions` przy wdrożeniu (koniec czerwonych wdrożeń „dj.”)

Krok „dj.” kończył prawie każde wdrożenie błędem `Lista konkursów z API niedostępna: timeout`, choć
ręczne ponowienie minutę później przechodziło. Przyczyna: komenda pytała API `web` z limitem odsłony
strony (1 s na operację gniazda, 2 s całość), a pierwsze żądanie do świeżo zrestartowanego `web` trwa
dłużej. Teraz komendy djcms (`sync_competitions`, importer) mają własny limit 30 s
(`djcms/apps/live/client.py`, `COMMAND_TIMEOUT_SECONDS`; strony – bez zmian), a wdrożenie ponawia
`sync_competitions` przy tym jednym błędzie do 4 razy z przerwami 5/10/20 s (`DJCMS_SYNC_RETRY_DELAYS`).
Inny błąd (np. importu treści) kończy krok od razu, jak dotąd. Obraz djcms sprzed tej zmiany
(`DJCMS_IMAGE` z rejestru) ma jeszcze stary limit – wtedy pomaga samo ponawianie.

### 48.7. Pierwsze wdrożenie tej wersji

Nic do zrobienia ręcznie. Krok 2a/8 biegnie już skryptem z nowego kodu, a kontener `web` poprzedniej
wersji działa – migawka powstaje i automatyczne wycofanie obejmuje także to wdrożenie. Ustaw
`ALERT_EMAILS` w `.env` (§ 3.2), jeśli jeszcze nie jest ustawione – bez niego list o nieudanym wdrożeniu
nie wyjdzie (log wdrożenia i tak to mówi). Testy: `scripts/tests/smoke_test.sh`,
`scripts/tests/rollback_test.sh`, `scripts/tests/deploy_djcms_test.sh` (część 11).

## 49. Poczta z domeny konkursu (MAIL-01, `docs/tasks/MAIL-01.md`)

Listy konkursu mogą wychodzić z **jego** domeny (IQO: `noreply@iqo-official.org`) tym samym relayem
`mail`. Relay podpisuje DKIM-em każdą domenę z `ALLOWED_SENDER_DOMAINS` (obsługa wielu domen jest
w obrazie boky/postfix – osobny klucz i osobny wiersz `KeyTable`/`SigningTable` na domenę).
Kolejność kroków jest **twarda**: nadawcę konkursu zmienia się na samym końcu, po weryfikacji DNS.

**Stan `iqo-official.org` z 5.10.2026** (sprawdzone `check_mail_dns`): DNS w Squarespace, rekord A →
nasz serwer, **brak MX**, SPF `v=spf1 -all` („z tej domeny nie wychodzi żadna poczta”), DMARC
`v=DMARC1; p=reject; sp=reject; adkim=s; aspf=s`. Znaczy to, że list od `@iqo-official.org` wysłany
**dziś** zostałby **odrzucony** przez każdego dużego odbiorcę. DMARC zostaje bez zmian (ścisłe
dopasowanie `adkim=s`/`aspf=s` przechodzi: podpis `d=iqo-official.org` i koperta
`noreply@iqo-official.org` są dokładnie w tej domenie) – zmieniamy SPF i dokładamy DKIM.

### 49.1. Krok 1 – serwer: klucz i rekordy (operator, ~1 min)

```sh
ssh -i ~/.ssh/olimpiada_deploy root@169.58.242.197
cd /opt/olimpiada
scripts/mail_add_domain.sh iqo-official.org
```

Skrypt (idempotentny – można go powtórzyć): dopisuje domenę do `ALLOWED_SENDER_DOMAINS` w `.env`
(kopia `.env.bak-mail-<czas>`), generuje klucz DKIM **w kontenerze `mail`** (istniejącego nigdy nie
nadpisuje), odtwarza **tylko** `mail` (kilka sekund; kolejka zostaje na wolumenie) i wypisuje rekordy,
zapisując je też do `/opt/olimpiada/mail-dns-iqo-official.org.txt`. `web`/`worker`/`beat` nie są
ruszane – patrz krok 4. `scripts/mail_add_domain.sh --print iqo-official.org` wypisze rekordy
ponownie bez żadnych zmian.

### 49.2. Krok 2 – Squarespace: trzy decyzje w panelu DNS (właściciel domeny, ~10 min)

Squarespace → **Domains** → `iqo-official.org` → **DNS** (DNS Settings). Wartości kopiuj z
`mail-dns-iqo-official.org.txt`, **nie** z tej instrukcji (klucz DKIM jest inny na każdym serwerze).

1. **SPF – ZMIEŃ istniejący rekord, nie dodawaj drugiego.** Znajdź TXT o hoście `@` z wartością
   `v=spf1 -all` i zmień wartość na tę z pliku – dla dzisiejszego stanu:
   `v=spf1 ip4:169.58.242.197 -all`. Jeśli ten rekord jest częścią presetu Squarespace, którego nie
   da się edytować, usuń go (ikona kosza przy presecie/rekordzie) i dodaj w **Custom records**:
   Type `TXT`, Host `@`, Data = wartość z pliku. **Dwa rekordy `v=spf1` naraz unieważniają SPF.**
2. **DKIM – DODAJ nowy rekord** w Custom records: Type `TXT`, Host `olimpiada._domainkey`,
   Data = cała linia `v=DKIM1; h=sha256; k=rsa; s=email; p=MIIB…` z pliku (jedna wartość, bez
   cudzysłowów). Gdyby panel odrzucił długość: na serwerze
   `docker compose exec mail rm /etc/opendkim/keys/iqo-official.org.private /etc/opendkim/keys/iqo-official.org.txt`
   i `DKIM_BITS=1024 scripts/mail_add_domain.sh iqo-official.org` (klucz 1024 bitów – ostateczność).
3. **DMARC – NIE ruszaj.** Domena ma już `_dmarc` (`p=reject`); drugi rekord unieważniłby oba.
   Opcjonalnie dopisz do istniejącego `; rua=mailto:<skrzynka>`, żeby dostawać raporty – adres
   w innej domenie (np. `contact@qaif.org`) działa dopiero z rekordem zgody
   `iqo-official.org._report._dmarc.qaif.org TXT "v=DMARC1"` w strefie qaif.org. Domena **bez**
   DMARC (inny konkurs) dostaje w pliku `p=none` z planem: po ok. 2 tygodniach czystych raportów
   zmień na `p=quarantine`.
4. **MX i wszystkie pozostałe rekordy – bez zmian** (A, CNAME `www`, weryfikacje). Relay tylko wysyła.

Propagacja: zwykle minuty, do kilku godzin (TTL starego rekordu SPF).

### 49.3. Krok 3 – weryfikacja (operator)

```sh
cd /opt/olimpiada
scripts/mail_add_domain.sh --check iqo-official.org
```

Dwa niezależne sprawdzenia: `opendkim-testkey` w kontenerze `mail` (klucz w DNS-ie = klucz prywatny
relaya; „key not secure” = brak DNSSEC, to normalne) i `manage.py check_mail_dns` w `web` (ocena SPF
dla `169.58.242.197`, DKIM z porównaniem klucza, DMARC). Kod 0 i „ZWERYFIKOWANA” = dalej. Wynik
zapisuje się w bazie (`mail_domains.SenderDomain`) – z niego pulpit koordynatora bierze ostrzeżenie.
Samo sprawdzenie, bez skryptu: `docker compose exec web python manage.py check_mail_dns iqo-official.org`
(`--nameserver 1.1.1.1` omija pamięć podręczną resolwera Dockera, `--json` – raport maszynowy).

### 49.4. Krok 4 – aplikacja wczytuje nową listę domen (operator, krótka przerwa web)

```sh
docker compose up -d web worker beat
```

Albo przy najbliższym wdrożeniu. Bez tego aplikacja nadal uważa `iqo-official.org` za domenę spoza
relaya (`MAIL_ALLOWED_SENDER_DOMAINS`) i każdy list IQO szedłby od `DEFAULT_FROM_EMAIL`.

### 49.5. Krok 5 – nadawca konkursu (DOPIERO TERAZ)

Panel IQO → **Ustawienia konkursu** (`/coordinator/competition/`, flaga `competition_settings_page`)
→ „Nadawca listów” = `noreply@iqo-official.org` → Zapisz (audyt `competition.updated`). Bez ekranu
ustawień (flaga wyłączona) – z serwera, bez wpisu w audycie:

```sh
docker compose exec web python manage.py shell -c "from apps.tenancy.models import Competition as C; print(C.objects.filter(slug='iqo').update(from_email='noreply@iqo-official.org'))"
```

Pulpit koordynatora IQO i ekran ustawień pokazują ostrzeżenie „Nadawca listów konkursu”, dopóki domena
jest spoza relaya albo bez udanego `check_mail_dns`; po krokach 3–4 ostrzeżenie znika.

### 49.6. Krok 6 – próba na żywo

1. „Nie pamiętasz hasła?” na `https://iqo-official.org/password-reset/` na skrzynkę Gmail: w „Pokaż
   oryginał” – `SPF: PASS`, `DKIM: PASS (iqo-official.org)`, `DMARC: PASS`.
2. Log relaya: `docker compose logs mail --tail 50 | grep -E "DKIM-Signature|status="` –
   `DKIM-Signature field added (s=olimpiada, d=iqo-official.org)` i `status=sent`.
3. Opcjonalnie list na `check-auth@verifier.port25.com` (odpowiedź z wynikami SPF/DKIM/DMARC).

### 49.7. Poczta zwrotna (bounce)

Relay nie doręcza lokalnie, więc zawiadomienie o niedoręczeniu na `noreply@<domena>` szło przez
rekord A domeny z powrotem do tego samego serwera („mail for … loops back to myself”) i wisiało
w kolejce. Od MAIL-01 skrypt startowy `deploy/mail/docker-init.d/50-bounces.sh` kieruje odbicia na
`noreply@<każda domena z ALLOWED_SENDER_DOMAINS>`, na nadawców monitoringu (`glitchtip@`, `uptime@`,
OPS-02) i podwójne odbicia na `postmaster@mail.<domena>`:

- `MAIL_BOUNCE_TARGET=capture` (domyślnie w compose od MAIL-02) – zawiadomienia do skrzynki Maildir,
  którą czyta worker: lista adresów niedoręczalnych, baner, wstrzymanie wysyłki – **§ 52**.
- `MAIL_BOUNCE_TARGET=discard` (domyślnie do MAIL-02) – wyrzucenie. Ślad zostaje: list pierwotny
  `status=bounced (…powód…)`, odbicie `postfix/discard … status=sent (olimpiada-bounce)`.
  Lista niedoręczonych: `docker compose logs mail | grep status=bounced`.
- `MAIL_BOUNCE_TARGET=ops@qaif.org` w `.env` – przekierowanie na skrzynkę operatora (odbicia od
  `MAILER-DAEMON`, bez DKIM – mogą wpaść do spamu tej skrzynki). Inna lista adresów:
  `MAIL_BOUNCE_ADDRESSES="noreply@a.pl bounces@b.org"`. Zmiana: `docker compose up -d mail`.
- Sprawdzenie: `docker compose logs mail | grep olimpiada-bounces` (linia przy starcie z celem
  i adresami), `docker compose exec mail postconf transport_maps virtual_alias_maps`.

Restrykcji OPS-02 i audytu (`mynetworks` z sieci `mail`, § 54.2; GlitchTip tylko jako `glitchtip@`) skrypt
nie dotyka – ustawia wyłącznie `transport_maps` i `virtual_alias_maps`.

### 49.8. Wdrożenia, klucze, wycofanie

- **Wdrożenie nie rusza kluczy** (wolumen `mail_dkim`). Krok 7/8 porównuje klucz każdej domeny
  z zapisanym (`mail-dns.txt`, `mail-dns-<domena>.txt`) i przy rozjeździe pisze `!!! UWAGA … INNY` –
  wolumen odtworzony od zera dał nowy klucz: `scripts/mail_add_domain.sh --print <domena>`, nowy
  rekord DKIM w Squarespace, `--check`. Wolumenu `mail_dkim` nie ma w kopiach zapasowych (§ 1) –
  pliki `mail-dns-*.txt` są jedynym zapisem opublikowanych wartości.
- **Wycofanie natychmiastowe:** wyczyść „Nadawca listów” konkursu (listy od `DEFAULT_FROM_EMAIL`).
  Pełne: usuń domenę z `ALLOWED_SENDER_DOMAINS` w `.env` i `docker compose up -d mail web worker beat`;
  rekordy w Squarespace mogą zostać (nie szkodzą) albo wróć SPF do `v=spf1 -all` i usuń
  `olimpiada._domainkey`. Klucz na wolumenie zostaje – ponowne dodanie domeny użyje tego samego.
- **Kolejny konkurs z własną domeną:** te same kroki 1–6 z jego domeną; inny panel DNS – te same
  trzy decyzje (SPF zmień/scal, DKIM dodaj, DMARC nie dubluj, MX nie ruszaj).

### 49.9. Poczta przychodząca: postmaster@, abuse@, zdalne odbicia (MAIL-03)

Do 9.10.2026 relay był wyłącznie wychodzący: port 25 nie był publikowany, więc MX domeny
(`mail.<domena>`) nie przyjmował niczego. Microsoft (SNDS, JMRP, odblokowanie IP po błędzie
`S3150`) potwierdza adres listem na **postmaster@** albo **abuse@** domeny z rekordu PTR, a zdalne
serwery odsyłają odbicia na `noreply@` – żaden z tych listów nie miał dokąd dojść.

- **Włączenie** (`.env`): `MAIL_INBOUND_FORWARD=<skrzynka operatora>` i `MAIL_INBOUND_BIND=0.0.0.0`,
  potem `docker compose up -d mail`. Bez `MAIL_INBOUND_BIND` port 25 słucha tylko na `127.0.0.1` hosta.
- **Kto jest przyjmowany** (`deploy/mail/docker-init.d/60-inbound.sh`): wyłącznie postmaster@ i abuse@
  każdej domeny z `ALLOWED_SENDER_DOMAINS` (`MAIL_INBOUND_LOCALPARTS`), przekierowane aliasem na
  `MAIL_INBOUND_FORWARD`, oraz adresy skrzynki odbić z § 49.7 (`noreply@` w trybie `capture` – trafiają
  do Maildira workera, § 52). Każdy inny adresat: `550 … User unknown in relay recipient table` jeszcze
  w rozmowie SMTP, nic nie wchodzi do kolejki.
- **Bez relaya:** usługa `smtp` (port 25) ma własne `mynetworks=127.0.0.0/8` i
  `smtpd_relay_restrictions=reject_unauth_destination` – globalne `permit` obrazu zostaje wyłącznie na
  587 (sieć compose). Gdy nadpisanie się nie uda, skrypt wyłącza usługę portu 25
  (`master_service_disable=smtp/inet`) – wysyłka przez 587 działa dalej.
- **Sprawdzenie z zewnątrz:** `swaks --to postmaster@<domena> --server mail.<domena>` dochodzi do
  skrzynki operatora; `--to ktokolwiek@<domena>` i `--to ktos@gmail.com` dostają 550/554. Log:
  `docker compose logs mail | grep -E "relay=|reject"`.
- **Wyłączenie:** `MAIL_INBOUND_FORWARD=` (pusty) albo `MAIL_INBOUND_BIND` usunięty i
  `docker compose up -d mail`.

### 49.10. Listy do domen Microsoftu przez zewnętrzny relay (MAIL-04)

Outlook.com/Hotmail odrzucają pocztę z `169.58.242.197` błędem `S3150` (blokada całego zakresu
Contabo); Microsoft odmówił odblokowania („Not qualified for mitigation”). Skrypt
`deploy/mail/docker-init.d/70-relay.sh` kieruje listy do wybranych domen przez serwer SMTP dostawcy –
**reszta poczty idzie jak dotąd**, wprost do MX-ów. Podpis DKIM nadal robi nasz relay (list wychodzi do
dostawcy już podpisany), restrykcje nadawców (OPS-02) i skrzynka odbić (§ 52) bez zmian. Specyfikacja:
`docs/tasks/MAIL-04.md`.

| Zmienna (`.env`) | Znaczenie |
|---|---|
| `MAIL_RELAY_HOST` | `[host]:587` dostawcy. Pusty = wyłączone. Zawsze port STARTTLS (587/2525/2587), **nie** 465. |
| `MAIL_RELAY_DOMAINS` | pusty = `outlook.com hotmail.com live.com msn.com outlook.pl hotmail.pl live.pl passport.com`; własna lista spacjami (np. z dopisaną domeną szkoły w Microsoft 365); `*` = cała poczta (awaryjnie). |
| `MAIL_RELAY_USER`, `MAIL_RELAY_PASSWORD` | SASL; oba puste = bez SASL (Google z uwierzytelnieniem adresem IP). |
| `MAIL_RELAY_TLS_LEVEL` | `encrypt` (domyślnie, TLS wymagany) albo `secure` (TLS + certyfikat z nazwą hosta relaya – lepsze, gdy dostawca ma zwykły certyfikat publiczny; sprawdź próbą). |

**Wybór dostawcy – kroki u każdego** (stan dokumentacji dostawców z 18.10.2026; wartości rekordów
zawsze kopiuj z panelu dostawcy, nie stąd). W każdym przypadku: **jeden** rekord `v=spf1` na domenę
(scalać, nie dodawać drugiego – § 49.2), DMARC bez zmian, MX domeny bez zmian (zostaje `mail.<domena>`,
§ 49.9), umowa powierzenia (DPA) z dostawcą przed włączeniem – dostaje adresy i treść listów.

| Dostawca | `MAIL_RELAY_HOST` i logowanie | Domena nadawcy u dostawcy | SPF domeny | Koperta, odbicia, uwagi |
|---|---|---|---|---|
| **Google Workspace** (SMTP relay) | `[smtp-relay.gmail.com]:587`. Konsola administratora → Gmail → Routing → **SMTP relay service**: „Only accept mail from the specified IP addresses” = `169.58.242.197`, „Allowed senders” = „Only addresses in my domains”, „Require TLS encryption” zaznaczone. Login i hasło puste (opcja „Require SMTP Authentication” wymaga konta Workspace i hasła, a Google wycofuje logowanie samym hasłem – lepiej IP). | domena musi należeć do konta Workspace (dodana i zweryfikowana w konsoli). Dokumentacja Google mówi o domenie **podstawowej** i jej subdomenach – czy przejdzie domena dodatkowa (np. `iqo-official.org`), sprawdzić próbą przed włączeniem. | **dopisać** `include:_spf.google.com`, np. `v=spf1 ip4:169.58.242.197 include:_spf.google.com -all` – koperta zostaje `noreply@<domena>`, więc SPF jest sprawdzany na adresach Google. To kilka zapytań DNS z limitu 10. | koperta bez zmian: odbicia od Microsoftu wracają na `noreply@` przez nasz MX (§ 49.9). Limity Google: m.in. 100 odbiorców na transakcję, 10 000 odbiorców na dobę na użytkownika (gdy nadawca koperty jest kontem Workspace). |
| **Brevo** | `[smtp-relay.brevo.com]:587`; login SMTP i **klucz SMTP** (nie klucz API) z ustawień „SMTP & API”, karta SMTP. | Senders, Domains & Dedicated IPs → Domains → dodaj i uwierzytelnij: kod Brevo (TXT), DKIM (dwa CNAME `brevo1._domainkey`/`brevo2._domainkey` albo TXT – jak pokaże panel), DMARC – **nie** dodawać drugiego, gdy domena już ma. | bez zmian na współdzielonym IP – koperta jest w domenie Brevo, DMARC przechodzi przez DKIM Brevo z `d=<domena>`. | odbicia trafiają do Brevo (panel), nie do § 52. **Wyłączyć śledzenie otwarć i kliknięć** – przepisuje treść i łamie nasz podpis DKIM. |
| **Mailgun EU** | `[smtp.eu.mailgun.org]:587` (domena założona w regionie EU – dane logowania są per region); login i hasło SMTP domeny z Sending → Domain Settings → SMTP Credentials (zwykle `postmaster@<domena>`). | dodać domenę wysyłkową w regionie EU, w DNS rekord DKIM (TXT) z panelu. Rekordów MX Mailguna (`mxa`/`mxb.mailgun.org`) **nie** ustawiać na domenie głównej – służą do odbioru, a MX zostaje nasz. | **dopisać** `include:mailgun.org`. | odbicia do Mailguna (panel, webhooki). Wyłączyć śledzenie (CNAME śledzenia niepotrzebny). |
| **Amazon SES** | `[email-smtp.<region>.amazonaws.com]:587`, np. region `eu-central-1`; **dane SMTP** z konsoli SES (to nie klucze dostępu AWS; osobne dla każdego regionu). | tożsamość typu domena z Easy DKIM – trzy CNAME `<token>._domainkey.<domena>` z panelu; wniosek o wyjście z trybu sandbox (w sandboxie listy tylko na zweryfikowane adresy). | bez zmian – koperta domyślnie w subdomenie `amazonses.com`. Opcjonalnie własna domena MAIL FROM (subdomena: MX `10 feedback-smtp.<region>.amazonses.com` i TXT `v=spf1 include:amazonses.com ~all`). | odbicia do SES (powiadomienia). SES przepisuje `Message-ID`, a nasz OpenDKIM go podpisuje – nasz podpis nie przejdzie, DMARC przechodzi przez Easy DKIM z `d=<domena>`. |

`iqo-official.org` ma ścisły DMARC (`adkim=s; aspf=s`, § 49): u każdego z czterech dostawców przechodzi
przez DKIM z `d=iqo-official.org` (nasz albo dostawcy), przez SPF – tylko przy Google.

**Włączenie** (na serwerze, `/opt/olimpiada`):

1. U dostawcy: domeny z `ALLOWED_SENDER_DOMAINS` zweryfikowane, dane logowania (albo IP serwera
   dopisane), SPF wg tabeli. `docker compose exec web python manage.py check_mail_dns <domena>` – SPF
   dla naszego IP ma dalej przechodzić (rekord bez przekroczenia limitu 10 zapytań).
2. `.env`: `MAIL_RELAY_HOST=[smtp-relay.gmail.com]:587` (oraz `MAIL_RELAY_USER` i `MAIL_RELAY_PASSWORD`,
   jeśli dostawca wymaga SASL), potem `docker compose up -d mail` (tylko relay; kolejka zostaje).
3. `docker compose logs mail | grep olimpiada-relay` – jedna linia
   `relay [host]:587 (TLS encrypt, SASL jako … / bez SASL …) dla: outlook.com hotmail.com …`.
   `OSTRZEŻENIE` = zła wartość, relay **nie** jest włączony (poczta jak przed zmianą). Hasła w logu nie
   ma nigdy; plik `/etc/postfix/olimpiada_relay_sasl` ma prawa 600.
4. `docker compose exec mail postconf transport_maps smtp_tls_policy_maps` – w `transport_maps` dwie
   tablice (odbicia z § 49.7 pierwsze, relay drugi);
   `docker compose exec mail postmap -q outlook.com lmdb:/etc/postfix/olimpiada_relay_transport`
   → `smtp:[smtp-relay.gmail.com]:587`.

**Test na adres w outlook.com** (skrzynka testowa operatora):

1. `docker compose exec web python manage.py sendtestemail <adres>@outlook.com` (albo „Nie pamiętasz
   hasła?” dla konta z tym adresem).
2. `docker compose logs mail --since 10m | grep -E "outlook.com>|TLS connection established to"` –
   `relay=<host dostawcy>[…]:587 … status=sent (250 …)` i `TLS connection established to <host dostawcy>`.
   Przed włączeniem było tu `status=bounced (… S3150 …)`.
3. W Outlook.com (Odebrane albo Wiadomości-śmieci) → wyświetl źródło wiadomości → `Authentication-Results`:
   `dkim=pass header.d=<domena>` i `dmarc=pass`.
4. Kontrola, że reszta idzie wprost: list na Gmaila – w logu `relay=gmail-smtp-in.l.google.com[…]:25`.

Typowe błędy w logu: `SASL authentication failed` – zły login albo hasło (np. klucz API zamiast klucza
SMTP); `TLS is required, but was not offered` – port bez STARTTLS; odmowa 5xx od dostawcy (nadawca
niezweryfikowany, IP niedopisane, sandbox SES) – list wraca jako lokalne odbicie i adres trafia do § 52
jak każdy inny. Listy odłożone (4xx) Postfix ponawia sam; po poprawce `docker compose up -d mail`
i `docker compose exec mail postqueue -f`.

**Wyłączenie:** `MAIL_RELAY_HOST=` (pusty) w `.env` i `docker compose up -d mail` – w logu
`[olimpiada-relay] wyłączony`. Nowy kontener nie ma żadnych tablic relaya. Rekordy dostawcy mogą
zostać, ale po rezygnacji z dostawcy usuń jego `include:` z SPF – autoryzuje cudze serwery.

**Ograniczenia:** domeny szkół w Microsoft 365 (własna domena, MX `*.mail.protection.outlook.com`) nie
pasują do listy domyślnej – Postfix wybiera transport po adresie, nie po MX; dopisz domenę do
`MAIL_RELAY_DOMAINS` albo użyj `*`. Przy `*` przekierowana poczta przychodząca (`MAIL_INBOUND_FORWARD`,
§ 49.9) idzie dalej wprost – ma cudzą kopertę, której relay dostawcy nie przyjmie. Odbicia wygenerowane
przez dostawcę nie trafiają na listę z § 52 (inny `Reporting-MTA` albo inna koperta) – przy Brevo,
Mailgunie i SES patrz panel dostawcy.

## 50. Dostępność (A11Y-01, `docs/tasks/A11Y-01.md`)

Serwis ma spełniać WCAG 2.1 AA. Pilnuje tego suita **axe-core + klawiatura** (`e2e/a11y/`), która
biegnie w CI (job `a11y`) i lokalnie jednym poleceniem. Organizator publikuje **deklarację
dostępności** (`/dokumenty/deklaracja-dostepnosci/`, odnośnik w stopce obu motywów).

### 50.1. Uruchomienie testów lokalnie

```sh
./scripts/a11y.sh                       # pełny przebieg (ok. 5 min): serwer + 119 testów, sprzątanie
./scripts/a11y.sh -k iqo                # argumenty idą do pytest
A11Y_SERVE_ONLY=1 ./scripts/a11y.sh     # tylko serwer (zostaje w sieci olimpiada-a11y-net)
A11Y_REUSE=1 ./scripts/a11y.sh -k home  # testy na serwerze z poprzedniego kroku
```

Wymaga Dockera, obrazu `olimpiada/web:dev` (kod montowany z hosta) i obrazu Playwrighta scenariusza E2E.
Obraz deweloperski starszy od `pyproject.toml` (brak nowej zależności, np. `numpy` z QC-01) –
`A11Y_EXTRA_PIP="numpy>=2.4,<2.5" ./scripts/a11y.sh` doinstaluje pakiet na czas przebiegu.
Stosu compose dewelopera **nie dotyka**: własna sieć, własny Postgres w tmpfs, ustawienia
`config.settings.a11y` (bez Redisa, MinIO, ClamAV i workera; tylko do testów – `DEBUG` na sztywno).
Raport: `e2e/artifacts/a11y/report.md` (+ `report.json`, zrzuty `FAIL-*.png`); w CI – artefakt
`a11y-report`. Podgląd naruszeń jednego ekranu dla autora szablonu (serwer z `A11Y_SERVE_ONLY=1`):
`python a11y/probe.py /sciezka/` w kontenerze Playwrighta (opis w pliku).

### 50.2. Co przewraca CI i co z tym zrobić

- **nowe naruszenie `critical`/`serious`** (axe, reguły WCAG 2.1 A/AA, oraz reguła własna
  `a11y-idref` – `aria-describedby` do nieistniejącego `id`) na którymkolwiek z ~70 ekranów,
- każdy niezaliczony test klawiatury, fokusu, RTL, reflow (320 px / 200 %) albo powiązania błędów pól.

Kolejność postępowania: **naprawić** (zwykle szablon albo token koloru); gdy naprawa nie jest możliwa
w tym wydaniu – dopisać wpis do `e2e/a11y/baseline.json` (`page`, `rule`, `reason`) **z uzasadnieniem**
i zadaniem w `docs/BACKLOG.md`. `A11Y_UPDATE_BASELINE=1 ./scripts/a11y.sh` dopisuje bieżące naruszenia
z powodem „TODO…”, ale taki wpis przewraca kolejny przebieg, dopóki ktoś nie wpisze prawdziwego powodu.
Nowy ekran do audytu = jeden wiersz w `e2e/a11y/pages.py` (dane, jeśli potrzebne – `e2e/a11y/seed.py`).

Aktualizacja silnika: `AXE_CORE_VERSION=4.x.y scripts/vendor_axe_core.sh` (suma paczki sprawdzana
z rejestrem npm), przebieg, przegląd raportu – nowa wersja axe potrafi dołożyć regułę.

### 50.3. Deklaracja dostępności – wdrożenie (za zgodą organizatora)

1. Po wdrożeniu wydania z A11Y-01 projekt deklaracji dla każdego konkursu (wersja robocza):

   ```sh
   docker compose exec -T web python manage.py seed_accessibility_statement kwantowa   # polska
   docker compose exec -T web python manage.py seed_accessibility_statement iqo        # angielska
   ```

2. Organizator w `/cms/` → Dokumenty → „Deklaracja dostępności” (podgląd): uzupełnia **datę publikacji
   serwisu**, **osobę kontaktową**, adres siedziby (sekcja „Dostępność architektoniczna”), poprawia
   listę treści niedostępnych, usuwa ramkę „Projekt – do zatwierdzenia”, zmienia pole „status”
   i **publikuje**. Odnośnik w stopce pojawia się sam po publikacji (pamięć podręczna unieważniana
   sygnałem Wagtaila); wycofanie publikacji w `/cms/` chowa go z powrotem.
3. Aktualizacja raz w roku (wzór deklaracji) i po każdej istotnej zmianie serwisu – data w treści.
   Ponowne uruchomienie komendy na opublikowanej stronie jest odmawiane (`--force` zapisuje nowy
   projekt jako wersję roboczą, opublikowanej nie rusza).

### 50.4. Motyw IQO Quantum 1.1.2

Poprawka kontrastu pasków ramy aplikacji (logowanie, panele, weryfikacja listu) i odnośnik deklaracji
w stopce. `min_app_version` **0.47.0** – wgranie dopiero po wdrożeniu wydania z A11Y-01:

```sh
python themes/iqo-quantum/build_zip.py   # → themes/iqo-quantum/dist/iqo-quantum-1.1.2.zip (laptop)
scp -i ~/.ssh/olimpiada_deploy themes/iqo-quantum/dist/iqo-quantum-1.1.2.zip deploy@<serwer>:/tmp/
docker compose exec -T web python manage.py theme_install - --activate iqo < /tmp/iqo-quantum-1.1.2.zip
```

Cofnięcie: aktywacja 1.1.1 (§ 30.1). Bez 1.1.2 IQO działa, ale paski ramy aplikacji mają za niski
kontrast, a stopka – bez odnośnika do deklaracji.

### 50.5. Zmiany w aplikacji, o których warto wiedzieć

- **Nowa aplikacja** `apps.accessibility` (bez modeli, bez migracji, bez adresów) – komenda deklaracji
  i katalog tłumaczeń odnośnika. Wycofanie: usunięcie wiersza z `INSTALLED_APPS` i odnośników ze stopek.
- Podpowiedzi pól w szablonach mają `id="<auto_id>_helptext"` (reguła pilnowana testem
  `apps/accessibility/tests/test_form_descriptions.py`) – nowy szablon z ręcznie rysowanym
  `{{ field.help_text }}` musi ją powtórzyć.
- Menu panelu koordynatora dostaje atrybut `open` od 900 px (`static/js/coordinator-nav.js`).
- Tryb wysokiego kontrastu: `.btn--accent` z czarnym napisem na żółci.
- Nowych zależności Pythona nie ma; `axe-core` jest wyłącznie w `e2e/vendor/` (poza obrazem) i jest
  wpisany do rejestru `.security/vendor.toml` (§ 47.4: wersja, integrity npm, SHA384; miesięczny
  przegląd `upstream` pokaże nowe wydanie i znane podatności). Job CI `a11y` ma akcje przypięte SHA
  i `permissions: contents: read`.

## 51. Uzupełnienie zgód po zalogowaniu (CONS-01, `docs/tasks/CONS-01.md`)

Zalogowany **uczestnik**, któremu brakuje wymaganej zgody (regulamin, RODO, od małoletniego także
oświadczenie o zgodzie opiekuna) **albo** którego zgoda dotyczy innej wersji dokumentu niż bieżąca,
dostaje przed obszarem uczestnika (`/me/…`, `/forum/`, `/webinars/`, `/warsztaty/`, `/payments/`,
`/notebook-starter/`, API zgłoszeń/zadań/reklamacji) ekran `/me/consents/complete/`. Personel, anonim,
`/account/…` (eksport danych, usunięcie konta, hasło, język), wylogowanie, strony publiczne
i `/zgoda/<token>/` – bez zmian. Nowa aplikacja `apps.consent_gate` (bez modeli i migracji),
warstwa `ConsentGateMiddleware` między 2FA a bramką nadzoru (PROC-01).

### 51.1. Przed wdrożeniem: ilu uczestników zobaczy ekran

Wersja jest porównywana **dokładnie**: ekran zobaczy każdy, kto zaakceptował dokument pod wcześniejszą
wersją albo nie ma wpisu dowodowego w ogóle. Odczyt produkcji z 5.10.2026 (kwantowa): regulamin
„z 20 września 2026” – 361 uczestników, stara wersja „1.0 z 2 września 2026” – **2**; RODO, zgoda
opiekuna i publikacja nazwiska – wszyscy na bieżących wersjach. Skutek wdrożenia to więc ok. 2 osoby
plus konta bez żadnych wpisów – **liczbę sprawdź komendą** (tylko czyta, bez danych osobowych), przed
wdrożeniem na kopii bazy albo zaraz po nim:

```sh
docker compose exec -T web python manage.py consent_gate_report
# <slug>: <N> uczestników z brakującymi zgodami
#   <RODZAJ> (wymagana wersja: <wersja>): <liczba>
```

Duża liczba przed etapem z terminem → uzgodnij z organizatorem komunikat do uczestników („zaloguj się
i potwierdź nowy regulamin”, `/coordinator/messages/`) **przed** wdrożeniem. Listę osób koordynator
pobiera z pulpitu (kafelek „Uczestnicy z brakującymi zgodami” → CSV).

**Praca w toku nie jest blokowana** (przegląd H1 i decyzja koordynatora): arkusz i „Zakończ” testu,
wysyłka rozwiązania (WWW i API `submissions`), reklamacja i laboratorium notatnika przechodzą z banerem
„potwierdź nową wersję” (klient API – nagłówek `X-Consents-Required`), gdy:

- brak jest **ponowieniem** (uczestnik zgodził się na poprzednią wersję dokumentu) – bez zapytań, albo
- brakuje zgody **nowej** (np. koordynator przestawił zgodę na wymaganą w trakcie etapu), a uczestnik ma
  wpis w **trwającym** etapie: otwartym, niezamkniętym, z otwartym oknem oddawania (z tolerancją), oknem
  reklamacji albo podejściem do testu w toku – jedno zapytanie, wyłącznie na tej ścieżce.

Konto bez wpisu w trwającym etapie pracy nie oddaje. Pozostałe ekrany (panel, start testu, czat, forum)
zawsze odsyłają na ekran zgód. Mimo to zestaw zgód zmieniaj **poza** oknem etapu, jeśli się da.

### 51.2. Wyłącznik (incydent)

Pomyłkowa zmiana wersji dokumentu w trakcie etapu odsyła do ekranu wszystkich naraz. Wyłączenie bez
wdrożenia:

```sh
cd /opt/olimpiada
echo 'CONSENT_GATE_ENABLED=false' >> .env
docker compose up -d web          # restart web, ~10 s
```

Potem napraw przyczynę (cofnij wersję na ekranie „Zgody konkursu” – zmiana trafia do audytu jako
`consent_definition.version_changed`) i przywróć `CONSENT_GATE_ENABLED=true` albo usuń wiersz.
Wyłączona bramka nie zmienia niczego innego: ekran i CSV działają, kafelek mówi, że bramka jest wyłączona.

### 51.3. Koszt i pamięć podręczna

- Anonim, `is_staff`/superużytkownik i adresy spoza obszaru – zero zapytań.
- Uczestnik – odczyt Redisa; przy chybieniu **jedno** zapytanie (profil + wpisy zgód), wynik na 5 min
  (`consent_gate:v1:state:<konkurs>:<konto>`). Zestaw zgód konkursu z flagą `per_competition_consents` –
  osobny wpis na 5 min (`consent_gate:v1:defs:<konkurs>`). API z tokenem na adresach z bramką – jedno
  zapytanie o token (jak w bramce nadzoru).
- Unieważnianie: sygnały zapisu `ConsentRecord`, `Participant` i `ConsentDefinition`. Zapis z pominięciem
  ORM-u (ręczny SQL, `update()` na definicjach) zadziała najpóźniej po 5 min; od razu:
  `docker compose exec -T web python manage.py shell -c "from django.core.cache import cache; cache.delete_pattern('consent_gate:v1:*')"`.
- Awaria Redisa: bramka liczy stan zapytaniem przy każdym żądaniu (jak przy chybieniu) – działa, wolniej.
- Pulpit koordynatora: +1 zapytanie na zimno (kafelek, pamięć 60 s).

### 51.4. Dowód zgody i RODO

Każda uzupełniona zgoda to `ConsentRecord` (wersja, czas, droga `panel`, adres IP wg `TRUSTED_PROXY_IPS`
– ta sama reguła co w audycie). Wpis audytu `participant.consents_completed` niesie język interfejsu
i SHA-256 treści oświadczenia; `consent_gate.exported` – pobranie CSV przez koordynatora. Nowych
kategorii danych osobowych nie ma (IP przy zgodzie zbierała już zgoda opiekuna online), rejestr
czynności przetwarzania bez zmian.

Przy okazji poprawione: potwierdzenie zgody opiekuna online zapisuje wersję wzoru **z zestawu konkursu**
(dotąd ze stałej) – w konkursie z własną wersją wzoru dowód wskazywał wersję, której konkurs nie znał.

### 51.5. Wycofanie

Usunięcie wiersza `apps.consent_gate.middleware.ConsentGateMiddleware` z `MIDDLEWARE` (albo
`CONSENT_GATE_ENABLED=false`) zatrzymuje bramkę; wpisy zgód zebrane przez ekran zostają poprawnymi
dowodami. Aplikacja nie ma migracji – wycofanie wydania nie wymaga cofania bazy.

## 52. Literówki w adresach i odbicia poczty (MAIL-02, `docs/tasks/MAIL-02.md`)

Dwie rzeczy: formularze łapią literówkę w domenie adresu **zanim** konto powstanie, a serwis zapisuje
odbicia (bounce) listów, które już wyszły – i mówi o nich właścicielowi adresu oraz koordynatorowi.
Prawdziwe przypadki z logu relaya (5.10.2026): `kcadera@o2.plo` (relay: „Domain not found”) i kilka
adresów `…@gmail.com` z odpowiedzią Google'a 550 5.1.1 „user not found”.

### 52.1. Formularze: „Czy chodziło Ci o …?” i blokada martwej domeny

Pola adresu w rejestracji uczestnika, komitetu i opiekuna szkolnego, w zmianie adresu (`/account/email/`),
w koncie edytowanym przez koordynatora, w zaproszeniu opiekuna drużyny (DEL-01) i w uczniu dodawanym
przez opiekuna drużyny (adres ucznia i rodzica):

- **literówka w domenie** (`gmial.com`, `o2.plo`, `wp.pll`, `firma.con`; od REG-UX-01 także `.pl.pl`,
  `gmail.com.pl`, `gmail.pl`, `wp.com` i adres bez kropki w domenie `jan@gmailcom`) – po opuszczeniu pola
  skrypt podpowiada poprawkę z przyciskiem „Użyj …”; po wysłaniu formularz wraca **raz** z pytaniem
  i przyciskami „Tak, adres … jest poprawny” (pierwszy w DOM – Enter zostawia adres) i „Popraw na …”
  (serwer przyjmuje go tylko dla adresu, którego podpowiedź dotyczy). Ponowne wysłanie tego samego adresu
  przechodzi – nietypowy adres da się zawsze zostawić. Listy znanych dostawców, marek i literówek TLD:
  `apps/email_delivery/typos.py` (kopia w `static/email_delivery/email-check.js`; test pilnuje zgodności).
  Import uczniów: ta sama podpowiedź w podglądzie, bez pytań DNS (`bulk_registration.apply_email_fixes`),
- **domena, która na pewno nie przyjmuje poczty** (brak MX i A albo „null MX”) – błąd bez możliwości
  pozostawienia. Pytanie DNS zadaje `web` **dopiero po** całej pozostałej walidacji formularza
  (CAPTCHA, antyspam, hasła), najwyżej 4 naraz w procesie (resolwer z `/etc/resolv.conf`, limit 1,5 s,
  wynik w cache: „tak” 24 h, „nie” 1 h, „nie wiadomo” 5 min). **Każdy błąd DNS przepuszcza adres**.
  Adres rodzica w panelu uczestnika (`/me/guardian/`) ma wyłącznie blokadę (ekran nie rysuje pola ponownie).

Wyłącznik blokady (np. przy kłopotach z DNS serwera): `EMAIL_DOMAIN_DNS_CHECK=false` w `.env` i
`docker compose up -d web`. Podpowiedzi literówek działają dalej (nie pytają DNS-u).

### 52.2. Skąd serwis wie o niedoręczeniu

- **Odmowa relaya** w chwili wysyłki (backend `apps.email_delivery.backends.TrackingSMTPBackend`,
  podstawiany przy `EMAIL_BOUNCE_TRACKING`): odmowa twarda wg tablicy kodów (np. `5.1.1`) dla **każdego**
  odbiorcy – zapis i koniec bez trzech ponowień; każda inna (np. `450 4.1.2 … Domain not found` –
  `unknown_address_reject_code` relaya zostaje domyślny, chwilowy NXDOMAIN nie może zgubić listu
  aktywacyjnego; `554 5.7.1` – polityka/konfiguracja relaya) leci jak dotąd: ponowienia, log workera,
  GlitchTip. Polityka i konfiguracja **nie** są zapisywane przy adresie odbiorcy.
- **Zawiadomienie o niedoręczeniu (DSN)** po przyjęciu listu przez relay (np. 550 5.1.1 od Gmaila):
  `MAIL_BOUNCE_TARGET=capture` (domyślne w compose od MAIL-02) kieruje zawiadomienia na `noreply@<domena>`
  agentem `virtual` Postfiksa do skrzynki Maildir na wolumenie `mail_bounces`
  (`mail:/var/mail/olimpiada/bounces/`, `worker:/var/mail-bounces/bounces/`, pliki UID/GID 1000).
  Worker co 5 minut (`apps.email_delivery.tasks.process_bounce_mailbox`, wpis beat `email-bounces`)
  czyta `new/`, zapisuje odbicia i **kasuje** pliki (zawiadomienie niesie kopię listu – z linkiem
  aktywacyjnym). Plik, którego nie udało się przetworzyć, leży w `bounces/cur/` 7 dni. Podwójne odbicia
  i nadawcy monitoringu (`postmaster@`, `glitchtip@`, `uptime@`) – nadal `discard`.
- **Podrzucone zawiadomienie** z sieci compose nie przejdzie: relay odrzuca pusty nadawcę koperty
  (`MAIL FROM:<>`) od każdego klienta SMTP (`check_sender_access inline:{ <>=REJECT }`, 554 5.7.1 –
  prawdziwe zawiadomienia powstają w samym relayu, z pominięciem smtpd), a worker przyjmuje tylko DSN
  z `Reporting-MTA` = `MAIL_BOUNCE_REPORTING_MTA` (compose: `mail.<SITE_DOMAIN>`) i czyta wyłącznie
  części najwyższego poziomu (nie raport schowany w załączonym liście).
- Logów relaya aplikacja **nie** czyta (wymagałoby to gniazda Dockera w kontenerze) – `docker compose
  logs mail | grep -E "status=bounced|NOQUEUE"` zostaje narzędziem operatora.

Klasyfikacja wyłącznie po kodzie rozszerzonym (tablica w `apps/email_delivery/bounces.py`): twarde =
`5.1.1`, `5.1.2`, `5.1.3`, `5.1.6`, `5.1.10`, `5.2.1`, `5.4.4`; miękkie (liczone, bez skutków) = pozostałe
kody adresu i skrzynki (`4.1.2`, `5.2.2` …); reszta (`5.7.x`, `5.0.350` Microsoftu z treścią „mailbox
unavailable”, opóźnienia `4.4.x`) – tylko linia w logu workera. Odbicia 5.7.x od dużych odbiorców to
sygnał o **naszej** reputacji (SPF/DKIM/DMARC, § 49), nie o adresie.

### 52.3. Co się dzieje z adresem, który twardo odbił

- **Baner** dla zalogowanego właściciela: „Nie możemy dostarczyć poczty na adres …” z odnośnikiem do
  zmiany adresu i przyciskiem „Mój adres jest poprawny” (wznawia wysyłkę; audyt
  `email.undeliverable_confirmed`). Konto nieaktywowane (link aktywacyjny nie dotarł) zalogować się
  nie może – takie konta widzi koordynator.
- **Panel koordynatora → Raporty → „Adresy niedoręczalne”** (`/coordinator/undeliverable-emails/`,
  tylko konta tego konkursu): data, kod, powód, liczba odbić miękkich, CSV (audyt
  `email.undeliverable_exported`) i „Oznacz jako doręczalny” (audyt `email.undeliverable_cleared`).
  Poprawny adres wpisuje się w „Kontach” – zmiana adresu kasuje wpis sama.
- **Wstrzymanie listów nieobowiązkowych**: powiadomienia forum, czatu, webinarów, sieci absolwentów
  i komunikaty grupowe nie wychodzą na taki adres (komunikat liczy go jako obsłużony). Aktywacja, reset
  hasła, zmiana adresu, zgody, wyniki, rozmowy, płatności i biuro wsparcia – wychodzą zawsze.
- **Reset**: zmiana adresu konta (każda droga), „Mój adres jest poprawny”, decyzja koordynatora,
  usunięcie konta.

### 52.4. Wdrożenie (operator)

1. Wdrożenie wydania z MAIL-02 (`scripts/deploy.sh`) – compose zakłada wolumen `mail_bounces`,
   odtwarza `mail` (nowe zmienne) i `worker` (nowy wolumen). Migracja `email_delivery.0001` idzie
   w `web` jak każda.
2. Jeśli `.env` serwera ma `MAIL_BOUNCE_TARGET=discard` albo adres skrzynki – **usuń** ten wiersz
   (albo wpisz `capture`) i `docker compose up -d mail`. Z adresem skrzynki operator dostaje odbicia
   pocztą, ale serwis ich nie widzi – obu naraz nie ma.
3. Sprawdzenie:

   ```sh
   docker compose logs mail | grep olimpiada-bounces    # „poczta zwrotna -> capture (/var/mail/olimpiada/bounces/, 1000:1000)”
   docker compose exec mail postconf smtpd_sender_restrictions virtual_mailbox_base transport_maps
   docker compose exec worker ls -la /var/mail-bounces/ # bounces/ właściciela 1000 (po pierwszym odbiciu)
   ```

   Próba na żywo: zmiana adresu konta testowego na nieistniejącą skrzynkę Gmaila
   (`ktos-kogo-nie-ma-2026@gmail.com` – domena istnieje, więc formularz go przepuści); list
   potwierdzający odbije, po ≤ 5 minutach adres stoi na liście koordynatora z kodem 5.1.1.
4. Zaległe odbicia sprzed wdrożenia (log relaya) – wypisanie i ręczny zapis:

   ```sh
   docker compose logs mail --since 720h | grep -E "status=bounced|NOQUEUE: reject" | grep -oE "to=<[^>]+>" | sort -u
   docker compose exec web python manage.py shell -c "from apps.email_delivery.bounces import Bounce; from apps.email_delivery.services import record_bounce; record_bounce(Bounce(email='adres@domena', hard=True, status='5.1.1', reason='z logu relaya'))"
   ```

### 52.5. RODO, retencja, wyłączenie

- Rejestr czynności 1.22: wiersz „Doręczalność poczty” (warunkowy – `EMAIL_BOUNCE_TRACKING`);
  eksport danych konta: sekcja `doreczalnosc_poczty`.
- Retencja: stan adresu kasuje zadanie dzienne `email-delivery-purge` po 365 dniach bez zdarzenia;
  pliki Maildir – po przetworzeniu (nieczytelne po 7 dniach). Wolumen `mail_bounces` jest poza kopiami
  zapasowymi (§ 1) – pliki żyją kilka minut, a stan adresów jest w bazie.
- Wyłączenie: `EMAIL_BOUNCE_TRACKING=false` i `MAIL_BOUNCE_TARGET=discard` w `.env`,
  `docker compose up -d mail web worker beat`; stare wpisy kasuje retencja albo od razu:
  `docker compose exec web python manage.py shell -c "from apps.email_delivery.models import DeliveryStatus as D; print(D.objects.all().delete())"`.
- Zawiadomienia trafiają do skrzynki wyłącznie dla adresów `noreply@<domena z ALLOWED_SENDER_DOMAINS>`
  (albo `MAIL_BOUNCE_ADDRESSES`). Konkurs z nadawcą innym niż `noreply@…` (`Competition.from_email`) –
  dopisz jego adres do `MAIL_BOUNCE_ADDRESSES`, inaczej jego odbicia nie wrócą do serwisu.

### 52.6. Raport wysyłki komunikatu (STATS-02, `docs/tasks/STATS-02.md`)

- Każdy list komunikatu grupowego ma nagłówek `X-Olimpiada-Broadcast: <id>:<podpis>` (podpis
  `SECRET_KEY` – zmiana klucza unieważnia przypisanie odbić listów wysłanych przed zmianą). Odbicie
  z DSN relaya (kopia listu albo jego nagłówki) i odmowa relaya w trakcie wysyłki trafiają do raportu
  komunikatu – **także** odrzucenia z powodu polityki (np. Microsoft `S3150`), których stan adresu
  (§ 52.3) nie zapisuje. Bez `EMAIL_BOUNCE_TRACKING` raport ma tylko liczby zakolejkowanych i pominiętych.
- Migracja `coordinator_stats.0001` (dwie tabele, bez danych) idzie w `web` jak każda. Nowe zadanie
  beat `broadcast-bounces-purge` (03:25 UTC) kasuje adresy odbić starsze niż 365 dni – liczniki zostają.
- Sprawdzenie po wdrożeniu: komunikat testowy na nieistniejący adres Gmaila; po ≤ 5 minutach
  `/coordinator/messages/<id>/report/` pokazuje 1 odbicie „adres nie istnieje” w grupie Gmail.

## 53. Komunikaty z datą przyszłą (MSG-SCHED-01, `docs/tasks/MSG-SCHED-01.md`)

Koordynator planuje komunikat na `/coordinator/messages/` (pole „Wyślij później”). Wiersz
`accounts.MessageBroadcast` czeka w stanie `SCHEDULED` z terminem (`scheduled_for`) i parametrami
grupy (`parameters`) – **bez adresów**. Wysyła go zadanie beat:

| Wpis `CELERY_BEAT_SCHEDULE` | Zadanie | Co ile |
|---|---|---|
| `dispatch-scheduled-broadcasts` | `apps.accounts.messaging.dispatch_scheduled_broadcasts` | 60 s |

Przebieg bierze do 25 komunikatów z terminem do teraz, każdy w osobnej transakcji
(`select_for_update(skip_locked=True)` + warunek stanu – list wychodzi raz także przy dwóch
workerach), liczy odbiorców **w tej chwili** (bieżąca edycja z chwili wysyłki) i kolejkuje porcje na
kolejkę `mail`, jak wysyłka natychmiastowa. Stany po przebiegu: `QUEUED` → `SENT`, `EMPTY` (grupa
pusta – nic nie wysłano), `EXPIRED` (termin minął ponad **24 h** temu – worker albo beat leżał; nie
wysyłamy spóźnionych przypomnień, koordynator wysyła ręcznie). Wyjątek przy jednym komunikacie
zostawia go `SCHEDULED` (ponowienie za minutę) i trafia do logu workera; błąd trwały kończy się
po dobie stanem `EXPIRED`.

**Wdrożenie.** Migracja `accounts.0041` (dwie kolumny z wartościami domyślnymi, bez przepisywania
danych). Beat działa na `DatabaseScheduler`, który wpisy z `CELERY_BEAT_SCHEDULE` przepisuje do bazy
przy starcie – po wdrożeniu musi wstać nowy `beat` (`scripts/deploy.sh` odtwarza `web worker beat`).
Sprawdzenie:

```sh
docker compose logs beat --since 5m | grep dispatch-scheduled-broadcasts   # „Sending due task …” co minutę
docker compose exec -T web python manage.py shell -c "from django_celery_beat.models import PeriodicTask as P; print(P.objects.filter(name='dispatch-scheduled-broadcasts').values_list('enabled', 'task'))"
```

**Zaplanowanie z powłoki** (bez klikania; ta sama walidacja co ekran: termin 5 min – 90 dni, aktor musi
być koordynatorem tego konkursu, wklejonej listy adresów zaplanować się nie da). Godzina bez strefy to
czas polski:

```sh
docker compose exec web python manage.py shell
```

```python
from datetime import datetime
from apps.accounts.messaging import schedule_broadcast, resolve_scheduled_recipients
from apps.accounts.models import User
from apps.tenancy.models import Competition

c = Competition.objects.get(slug="kwantowa")
b = schedule_broadcast(
    group="ALL_PARTICIPANTS",                       # kody grup: apps.accounts.models.BroadcastGroup
    subject="Przypomnienie: …",
    body="…",
    scheduled_for=datetime(2026, 10, 10, 6, 0),     # sobota 10.10.2026, 06:00 czasu polskiego
    competition=c,
    actor=User.objects.get(email="koordynator@…"),
    parameters={"include_past_editions": False},    # grupy etapowe: {"stage": <id>}, szkoła: {"school": "sio:<id>"} …
)
print(b.pk, b.scheduled_for, len(resolve_scheduled_recipients(b)))   # liczba odbiorców „gdyby wyszło teraz”
```

Podgląd i anulowanie – na ekranie (sekcja „Zaplanowane”, przycisk „Anuluj”) albo w powłoce:
`cancel_scheduled_broadcast(b, actor=<koordynator>)` (`False` = już wysłany lub anulowany). Audyt:
`broadcast.scheduled`, `broadcast.cancelled`, `broadcast.sent` (aktor = autor planu, z `scheduled_for`),
`broadcast.expired`, `broadcast.empty`.

**Nadzór.** Zaległe komunikaty (powinny być puste poza minutą przebiegu):

```sh
docker compose exec -T web python manage.py shell -c "from datetime import timedelta; from django.utils import timezone; from apps.accounts.models import MessageBroadcast as M; print(list(M.objects.filter(status='SCHEDULED', scheduled_for__lt=timezone.now() - timedelta(minutes=5)).values_list('pk', 'scheduled_for')))"
```

Niepusty wynik = beat albo worker nie działa (§ 3.3, `docker compose logs worker beat --tail 100`).

### 53.1 Automatyczne przypomnienia (MSG-AUTO-01, `docs/tasks/MSG-AUTO-01.md`)

Reguły (`message_rules.MessageRule`, ekran `/coordinator/messages/rules/`) zamieniają harmonogram
warsztatów (strona „Warsztaty” konkursu) i terminy etapów (`Stage.deadline_at`) w zwykłe komunikaty
planowane (`MessageBroadcast` w stanie `SCHEDULED`) – wysyła je dalej wpis `dispatch-scheduled-broadcasts`
z § 53. Generowanie:

| Wpis `CELERY_BEAT_SCHEDULE` | Zadanie | Co ile |
|---|---|---|
| `generate-message-rule-broadcasts` | `apps.message_rules.tasks.generate_rule_broadcasts` | 300 s |

Przebieg bierze reguły włączone (i wyłączone, które mają jeszcze czekające komunikaty), każdą w osobnej
transakcji z `select_for_update(skip_locked=True)` na wierszu reguły. Wystąpienia z terminem wysyłki od
**teraz + 5 min do teraz + 7 dni** stają się komunikatami przez `schedule_broadcast` (aktor = autor
reguły; audyt `broadcast.scheduled`). Idempotencja: tabela `message_rules.MessageRuleOccurrence`,
unikalne `(rule, key)` – wiersz zostaje także po ręcznym „Anuluj”, więc anulowany komunikat nie wraca.
Czekający komunikat, którego wystąpienie zniknęło (warsztat odwołany, bez daty, reguła wyłączona) albo
zmieniło treść/termin, jest wycofywany (`CANCELLED`, audyt `broadcast.cancelled` z `reason`) i –
jeśli trzeba – generowany na nowo. Błąd jednej reguły (np. autor bez roli koordynatora) trafia do
`MessageRule.last_error` i logu workera, reszta reguł biegnie dalej.

**Wdrożenie.** Nowa aplikacja `apps.message_rules`, migracja `message_rules.0001` (dwie nowe tabele,
bez zmian w istniejących). Po wdrożeniu musi wstać nowy `beat` (`scripts/deploy.sh` odtwarza
`web worker beat`). Nowych zmiennych środowiska ani DNS nie ma. Sprawdzenie:

```sh
docker compose logs beat --since 15m | grep generate-message-rule-broadcasts   # „Sending due task …” co 5 min
docker compose exec -T web python manage.py shell -c "from apps.message_rules.models import MessageRule as R; print(list(R.objects.values_list('pk', 'name', 'enabled', 'last_run_at', 'last_error')))"
```

**Reguła z powłoki** (ta sama walidacja co ekran; reguła produkcyjna z PODRĘCZNIK-ORGANIZATORA § 6.1):

```python
import datetime as dt
from apps.accounts.models import User
from apps.message_rules import services
from apps.tenancy.models import Competition

c = Competition.objects.get(slug="kwantowa")
rule, result = services.create_rule(
    competition=c, actor=User.objects.get(email="koordynator@…"), kind="WORKSHOP",
    name="Warsztaty — sobota 6:00", enabled=True, group="ALL_PARTICIPANTS_AND_TEACHERS",
    parameters={"include_past_editions": False}, target={"past_editions": False, "label": "bieżąca edycja"},
    subject_template="Dziś warsztat: {temat}",
    body_template="Dziś ({data}, {godziny}) warsztat „{temat}”, prowadzi {prowadzacy}. Link: {link}",
    link="https://meet.google.com/izu-qrvp-kuw", timing="DAY_AT", days_before=[0], send_time=dt.time(6, 0),
)
print(rule.pk, result)          # SyncResult(created=…, withdrawn=…, error=…)
print(services.upcoming(rule))  # 3 najbliższe wysyłki z tekstem i stanem
```

Ręczny przebieg (np. po awarii beatu): `docker compose exec -T web python manage.py shell -c "from apps.message_rules.services import generate_all; print(generate_all())"`.

## 54. Utwardzenie infrastruktury po audycie bezpieczeństwa (10.10.2026)

Pełne opisy znalezisk: `docs/AUDYT-BEZPIECZENSTWA-2026-10-10.md` (W6, S16, S17, S19, S20, S21 i pozycje
niskie z „Infrastruktura i operacje”). Tu – co się zmieniło w działaniu i co robi operator.

### 54.1. Środowisko aplikacji: jawna lista zamiast całego `.env` (W6)

`web`, `worker` i `beat` nie mają już `env_file: .env`. Dostają wyłącznie zmienne z kotwicy
`x-app-env` w `docker-compose.yml` – to, co aplikacja czyta (`env(…)`/`os.environ` w `backend/config`
i `backend/apps`, plus `backend/entrypoint.sh`). Wpis bez wartości (`NAZWA:`) bierze wartość z `.env`,
a gdy jej tam nie ma, zmiennej w kontenerze nie ma wcale – dokładnie jak dawniej z `env_file`.

Do kontenerów aplikacji **nie** trafiają: `BACKUP_*`, `REMOTE_*`, `MINIO_ROOT_*`, `POSTGRES_PASSWORD`
(hasło jest w `DATABASE_URL`), `REDIS_PASSWORD` (jest w `REDIS_URL`), `DJCMS_SECRET_KEY`,
`DJCMS_DB_PASSWORD`, `MAINTENANCE_BYPASS_TOKEN`. Produkcja wymaga więc kont serwisowych
`S3_PUBLIC_*` i `S3_PRIVATE_*` (tworzy je `minio-init`, `scripts/deploy.sh` wpisuje je do `.env` od
T-09) – bez nich `web` nie wstaje (`config/settings/production.py`). Sprawdzenie przed wdrożeniem:
`grep -cE '^S3_(PUBLIC|PRIVATE)_(ACCESS|SECRET)_KEY=.' /opt/olimpiada/.env` musi dać 4.

**Nowa zmienna w kodzie = nowa linijka w `x-app-env`.** Pilnuje tego `scripts/tests/compose_env_test.sh`
(zmienna czytana, a nieprzekazana; sekret spoza aplikacji na liście; martwy wpis).

### 54.2. Sieci i zaufane proxy (S20)

- `proxy` ma stałe adresy: `172.30.1.250` w `edge` (`PROXY_EDGE_IP`) i `172.30.2.250` w `internal`
  (`DJCMS_PROXY_IP` – nazwa sprzed tej zmiany, dawniej przypinana tylko nakładką djcms).
- `TRUSTED_PROXY_IPS` domyślnie = te dwa adresy `/32`. `scripts/deploy.sh` (krok 4/8) usuwa z `.env`
  dawną wartość domyślną `172.30.1.0/24,172.30.2.0/24`; wartość wpisaną ręcznie zostawia.
- Postfix (`mail`) stoi wyłącznie w sieciach `mail` (z web, worker, beat i `uptime`; `MAIL_SUBNET`,
  domyślnie 172.30.10.0/24), `mail_egress` (wyjście do MX-ów i port 25 z § 49.9) i `errors_egress`
  (GlitchTip, § 44). `mynetworks` = `127.0.0.0/8` + `MAIL_SUBNET` + podsieć `errors_egress` (z niej
  wyłącznie nadawca `glitchtip@<domena>`). Zmienna `MAIL_CLIENT_NETWORKS` z OPS-02 nie jest już czytana.
- `jitsi-web` (projekt `olimpiada-jitsi`) dołącza do sieci `<projekt>_meet` (tylko z proxy) zamiast
  `<projekt>_edge`. Po wdrożeniu portalu **uruchom ponownie `scripts/deploy_jitsi.sh`** – wpisze
  `PROXY_MEET_NETWORK` do `jitsi/.env` i odtworzy kontenery. Do tego czasu Jitsi działa dalej przez
  `edge` (proxy jest w obu sieciach). Krok 2/8 wdrożenia nie kasuje już katalogu `jitsi/`.

### 54.3. Proxy (Caddy 2.10) – S16, S18, S20

- Obraz `caddy:2.10@sha256:…` (zamiast `caddy:2.8`), `read_only`, `cap_drop: [ALL]` +
  `NET_BIND_SERVICE`, `no-new-privileges`, `/tmp` na tmpfs (walidacja w `proxy_config.sh`).
- **Caddy ≥ 2.10 nie wystawia certyfikatu nazwie objętej blokiem `*.<domena>`** (zakłada certyfikat
  wieloznaczny, a nasz `*.` jest on-demand). Przy `PLATFORM_SUBDOMAINS=1` generator dopisuje więc
  w blokach nazw stałych `tls force_automate { key_type p256 }` – bez tego `www.`, `dj.`, `meet.`,
  `monitor.` i `s3.` straciłyby certyfikat. Sprawdza to `scripts/tests/djcms_routing_test.sh`.
- Limity odczytu żądania: `read_header 15s`, `read_body 600s` (cała treść; 25 MB w 600 s = ok.
  0,33 Mbit/s). WebSocketów (Jitsi, Kuma) nie przerywają – sprawdzone na 2.10.
- `request_buffers {$MAX_UPLOAD_MB}MiB` przy każdym `reverse_proxy` do web i djcms: treść żądania
  w całości w pamięci Caddy'ego, zanim zajmie wątek gunicorna (slow-POST nie blokuje już 16 wątków).
  **Koszt: pamięć proxy** – do ok. 26 MB na każdy trwający upload. 50 równoczesnych uploadów na
  granicy limitu = ok. 1,3 GB RAM w kontenerze `proxy` (bez `mem_limit` – świadomie: zabity proxy to
  awaria całego serwisu). Obserwuj `docker stats` w dniu terminu; przy podnoszeniu `MAX_UPLOAD_MB`
  przelicz.
- Do djcms idą wyłącznie ciasteczka `djcms_*` (`header_up Cookie`, przykład w
  `scripts/render_caddyfile.sh`). Wiadomości jednorazowe Django (`messages`) djcms powinien trzymać
  w sesji (`MESSAGE_STORAGE`) – inaczej po zapisaniu w panelu djcms komunikat „zapisano” się nie pokaże.
- `ADMIN_ALLOWED_IPS` (opcjonalna, w `.env`): `/admin/`, `/cms/` (także `/<prefiks>/…`) i
  `/djcms/admin/` tylko z podanych adresów/sieci, reszta 403. Pusta = bez ograniczeń.
  Po zmianie: `bash scripts/proxy_config.sh update`.
- Blok `meet.`: `X-Frame-Options: SAMEORIGIN`, `frame-ancestors 'self'` (pokoju z kamerą nie da się
  wstawić w cudzą stronę).

### 54.4. Ciasteczka `__Host-` (S19)

Produkcja (`SESSION_COOKIE_SECURE`/`CSRF_COOKIE_SECURE` = 1) używa nazw `__Host-sessionid`
i `__Host-csrftoken` – zawsze, a nie dopiero przy `NOTEBOOK_LAB_HOST` (tak było od QC-02 § 5; włączenie
laboratorium niczego już w ciasteczkach nie zmienia). **Wdrożenie wylogowuje wszystkich** (stare `sessionid` nie jest czytane) –
zaplanuj je poza godzinami testu/terminu i uprzedź komisję. Otwarte formularze sprzed wdrożenia
dostaną raz błąd CSRF (odświeżenie strony pomaga). Dev po http (`*_COOKIE_SECURE=0`) – bez zmian.

### 54.5. Kopie zapasowe (S17, W6)

- `backup.sh`, `backup_verify.sh` i `restore.sh` czytają `.env` jako tekst (`scripts/lib/env.sh`),
  nie `. ./.env`. Wartości ze spacją – z cudzysłowem albo bez; `$(…)` w wartości nic nie uruchamia.
- Hasło roota MinIO idzie do `mc` przez `--env-file` (600), nie w argumentach `docker run`.
- **Klucz do magazynu poza serwerem bez prawa kasowania (zalecane, jeszcze NIE włączone).** Dziś
  `backup.sh` sam kasuje stare kopie (`rclone delete --min-age`, krok 4/5) i plik próbny
  `--offsite-test`, więc klucz musi mieć `DeleteObject`. Kto przejmie serwer, przejmie ten klucz –
  i może skasować kopie poza serwerem. Docelowo:
  1. u dostawcy reguła cyklu życia (lifecycle) zamiast `rclone delete`: prefiks `daily/` – usuwanie
     po 30 dniach, `monthly/` – po 365 (Backblaze B2: „Lifecycle Settings” kubełka,
     `daysFromUploadingToHiding` + `daysFromHidingToDeleting`; S3/MinIO/Wasabi: `Expiration` per
     prefiks); najlepiej z Object Lock (tryb compliance, 30 dni) – wtedy kopii nie skasuje nawet
     właściciel klucza;
  2. klucz aplikacyjny tylko `listBuckets`, `listFiles`, `readFiles`, `writeFiles` (B2) albo
     `s3:PutObject`, `s3:GetObject`, `s3:ListBucket` (S3) – bez `deleteFiles`/`s3:DeleteObject`;
  3. w skryptach: przełącznik pomijający retencję i kasowanie pliku próbnego (np.
     `BACKUP_REMOTE_RETENTION=provider`) – **do zrobienia w kodzie**; z kluczem bez kasowania przed tą
     zmianą każda noc kończy się `--failed` na kroku 4/5, a `--offsite-test` błędem.

### 54.6. Wdrożenie (`scripts/deploy.sh`)

- Krok 6/8: `manage.py migrate_documents_to_private --dry-run`, potem bez `--dry-run` – przenosi
  dokumenty Wagtaila do prywatnego magazynu po migracji `cms.0032` (bez tego `/documents/…` nie
  działa). Idempotentne; plan przeniesienia jest w logu wdrożenia.
- `COORDINATOR_EMAIL`/`COORDINATOR_PASSWORD` idą na serwer przez stdin, nie w argumentach ssh.
- Access log gunicorna maskuje tokeny w adresach (`config/gunicorn_logging.py`): `/activate/***/`,
  `/reset/***/***/`, `?token=***` itd.

### 54.7. Zależności (S21)

- `backend/uv.lock` (commitowany) – obraz instaluje `uv sync --frozen --no-dev`. Zmiana zależności:
  edycja `backend/pyproject.toml`, potem `uv lock` w `backend/` (aktualizacja jednego pakietu:
  `uv lock --upgrade-package django`). CI sprawdza `uv lock --check`.
- Obraz `runtime` bez narzędzi deweloperskich; dev (`docker-compose.dev.yml`) buduje etap `dev`.
  Po tej zmianie lokalnie: `docker compose -f docker-compose.yml -f docker-compose.dev.yml build web`.
- Obrazy bazowe (`python:3.14-slim-trixie`, `ghcr.io/astral-sh/uv:0.11.23`) przypięte skrótem –
  łatki systemu bazowego to świadoma zmiana skrótu (`docker buildx imagetools inspect …`).
- CI: zadanie `audit` (pip-audit na `uv.lock` backendu i djcms) – informacyjne, nie blokuje.
- `uvicorn[standard]` usunięty (serwis jest WSGI).

### 54.8. `scripts/pull_prod_data.sh`

Zrzut bez danych `authtoken_token` i `django_session` (plus `TRUNCATE` lokalnie po imporcie); bucket
`submissions` (prace uczestników) tylko z `--with-submissions`. Nagłówek skryptu – ostrzeżenie RODO.

### 54.9. Kroki operatora przy pierwszym wdrożeniu tej wersji

1. Sprawdź 4 klucze `S3_P…` w `.env` (§ 54.1). Jeśli `TRUSTED_PROXY_IPS` w `.env` ma wartość inną niż
   dawna domyślna – zdecyduj, czy jest potrzebna (zwykle: usuń linijkę).
2. Wdrożenie w oknie bez użytkowników (wylogowanie wszystkich – § 54.4). Proxy, web, worker, beat
   i mail zostaną odtworzone (nowe sieci, nowe środowisko).
3. Po wdrożeniu: `scripts/deploy_jitsi.sh` (sieć `meet`, § 54.2), jeśli Jitsi jest używane.
4. Sprawdź pocztę (reset hasła na koncie testowym – Postfix w nowej sieci) i certyfikaty:
   `https://www.<domena>/`, `https://meet.<domena>/` (przy `PLATFORM_SUBDOMAINS=1` – § 54.3).
5. Opcjonalnie: `ADMIN_ALLOWED_IPS` (§ 54.3) i klucz kopii bez kasowania (§ 54.5, po zmianie skryptu).


## 55. Edytor LaTeX webTEX (TEX-01, TEX-02, `docs/tasks/TEX-01.md`)

Uczestnik pisze rozwiązanie w przeglądarce, w edytorze LaTeX z podglądem PDF (webTEX, katalog
`webtex/`, usługa compose `webtex`), i składa skompilowany PDF przyciskiem na karcie zadania. Złożenie
idzie zwykłą ścieżką rozwiązań – deadline, skan antywirusowy, wersje, anonimizacja i potwierdzenie
mailem działają tak samo jak przy wgraniu pliku. Edytor jest osobną aplikacją na **osobnym hoście**
(własne konta tworzone z jednorazowych tokenów platformy, własna sesja), otwieraną w nowej karcie.

### 55.1. Włączenie

1. DNS: rekord `tex.<SITE_DOMAIN>` (albo osobna domena) na serwer – rekord `*.<SITE_DOMAIN>` wystarcza.
2. `.env`: `WEBTEX_HOST=tex.<domena>`, `WEBTEX_URL=https://tex.<domena>`,
   `WEBTEX_SHARED_KEY=` (≥ 32 znaki, inny niż pozostałe sekrety:
   `tr -dc 'A-Za-z0-9' </dev/urandom | head -c 48`), `COMPOSE_PROFILES` z `latex`
   (np. `COMPOSE_PROFILES=latex` albo `notebooks,latex`).
3. `bash scripts/proxy_config.sh update` (blok hosta edytora w Caddym), potem
   `docker compose up -d --build webtex web worker`. Pierwsze budowanie pobiera pełny TeX Live
   (obraz ok. 9 GB po rozpakowaniu; mniejszy: argument budowania `TEXLIVE_IMAGE`, `webtex/README.md`).
4. `/admin/` → Konkursy → przełączniki: flaga `latex_editor`. Bez niej adresów edytora na platformie
   nie ma (404), a karta zadania wygląda co do bajtu jak dotąd.
5. Kontrola: `docker compose logs webtex | grep -i landlock` po pierwszej kompilacji – ma być
   „local compiles sandboxed with Landlock”.

**Aktualizacja edytora przy wdrożeniu** (od wersji następnej po v0.51.3): przy profilu `latex`
w `COMPOSE_PROFILES` `scripts/deploy.sh` sam buduje obraz `webtex` w kroku 4/8 (z `WEBTEX_IMAGE`
w `.env` – pobiera go z rejestru), uruchamia go w kroku 4b/8 i w kroku 5/8 czeka do 90 s na
`webtex=healthy`. Edytor, który nie wstaje, daje tylko `UWAGA: webtex nie jest healthy…` – wdrożenie
platformy, kontrola dymna i ewentualne wycofanie go nie dotyczą (nic nie zależy od `webtex`). Porządki
zostawiają dwa ostatnie tagi `olimpiada/webtex`. Do v0.51.3 włącznie wdrożenie edytora nie ruszało
(v0.51.2 działało jeszcze na obrazie v0.51.0) – po takim wdrożeniu ręcznie:
`docker compose build webtex && docker compose up -d --wait webtex`. Wdrożenie buduje **bez**
`--pull`: baza `texlive/texlive:latest-full` (~9 GB) odświeża się tylko ręcznym
`docker compose build --pull webtex && docker compose up -d webtex`.

### 55.2. Bezpieczeństwo kompilacji

TeX kompiluje pliki uczniów, więc kontener edytora jest odcięty: sieci `tex_front` (tylko Caddy)
i `tex_api` (tylko web/worker), obie bez wyjścia do internetu i bez dostępu do bazy, Redisa i MinIO;
`read_only`, `cap_drop: ALL`, `no-new-privileges`, limity pamięci i procesów. Każda kompilacja jest
dodatkowo zamknięta w katalogu swojego projektu przez **Landlock** (TeX Live 2026 nie egzekwuje już
`openin_any`) – **jądro serwera musi go mieć** (Ubuntu 22.04+, Debian 12+; Docker Desktop/WSL2 też).
Bez Landlocka tryb integracji odmawia kompilacji (budowa PDF zwraca 503). Ponadto: bez shell-escape,
latexmk z `-norc` (bez `latexmkrc` z projektu), biber przez strażnika ścieżek, LuaLaTeX wyłączony.
API serwer–serwer (`/api/integration/build|sharing|ai|health`) jest podpisane HMAC i Caddy blokuje je
z zewnątrz – platforma woła je siecią `tex_api` (`WEBTEX_INTERNAL_URL=http://webtex:3000`).

### 55.3. Udostępnianie linków i asystent AI

Domyślnie każdy uczestnik pracuje sam: linków udostępniania nie ma. Koordynator może je włączyć
**dla etapu** (`/coordinator/stages/<id>/latex/`, np. etap treningowy albo drużynowy); wyłączenie
natychmiast odcina współpracowników. Tamże drugi przełącznik – **asystent AI** w edytorze –
domyślnie wyłączony, bo na zawodach to pomoc niedozwolona. Obie zmiany trafiają do dziennika zdarzeń
i są wysyłane do edytora zadaniem Celery (z ponawianiem).

Asystent potrzebuje dostawcy modeli. Lokalny serwer (Ollama, vLLM, LiteLLM) w sieci `tex_api` nie
wymaga wyjścia do internetu; dostawcy w chmurze (OpenAI, Anthropic, Gemini, Mistral, Cohere, Azure,
Bedrock…) – tak: nakładka `docker-compose.webtex-ai.yml` (`COMPOSE_FILE=docker-compose.yml:docker-compose.webtex-ai.yml`)
daje usłudze `webtex` sieć z wyjściem i przekazuje `LLM_ENABLED` oraz klucze dostawców (lista
zmiennych: `webtex/README.md`). Klucze zostają po stronie serwera edytora, przeglądarka ich nie widzi.

### 55.4. Dane i kopie

Projekty uczniów (szkice) leżą w wolumenie `webtex_data`: baza SQLite `/data/webtex.db` (konta
edytora, projekty, członkostwa, powiązania z platformą, spis wersji z historii – § 55.5),
`/data/projects/<id>/` (stan dokumentów, pliki projektu i w `history/` treść jego wersji) oraz
`/data/compiles/` i `/data/outputs/` (katalogi robocze i PDF-y kompilacji).
**Złożone** rozwiązania są w MinIO i w kopii zapasowej jak każde inne. **Niezłożone szkice** trafiają
do kopii nocnej, gdy profil `latex` jest włączony: paczka `webtex-<stamp>.tar.gpg` (§ 1.2, podkrok 2c)
z migawką bazy i `projects/` – bez `compiles/` i `outputs/`, które edytor odtwarza przy następnej
kompilacji. Historia wersji (§ 55.5) jest w tej samej paczce: spis wersji w bazie, ich treść
w `projects/<id>/history/` – osobnego kroku kopii nie ma. Kopia jest z 3:15, więc po odtworzeniu
brakuje tego, co uczestnicy napisali od tamtej pory (wersje z tego czasu też). Projekty kopiowane są sekundy po migawce bazy – plik dodany albo usunięty dokładnie w tych
sekundach może być w `projects/`, a nie w bazie (lub odwrotnie); treść tekstu jest w `projects/`.

**Odtwarzanie** (ręczne – `scripts/restore.sh` tej paczki nie obsługuje poza `--fetch`; zasada jak
w § 2.1: najpierw kopia bieżącego stanu obok, dopiero potem podmiana). Edytor jest na czas podmiany
zatrzymany – inaczej serwer z otwartą bazą i dokumentami w pamięci nadpisałby odtworzone pliki.

```bash
cd /opt/olimpiada
S=20261019T031500Z                                     # znacznik z: scripts/restore.sh --list
# 1. paczka – gdy jest tylko poza serwerem (ściąga do /opt/olimpiada-backups/ i sprawdza sumą)
./scripts/restore.sh --fetch webtex-$S.tar.gpg
# 2. rozszyfrowanie (hasło = BACKUP_PASSPHRASE) i podgląd: webtex.db, projects/<id>/…
cd /opt/olimpiada-backups
gpg --pinentry-mode loopback --decrypt --output webtex-restore-$S.tar webtex-$S.tar.gpg
chmod 600 webtex-restore-$S.tar
tar -tvf webtex-restore-$S.tar | head
cd /opt/olimpiada
# 3. edytor stop; bieżąca zawartość wolumenu (bez compiles/ i outputs/) do pliku obok kopii
docker compose stop webtex
docker compose --profile latex run --rm --no-deps -T --entrypoint sh webtex \
  -c 'cd /data && tar -cf - --exclude=./compiles --exclude=./outputs .' \
  > /opt/olimpiada-backups/webtex-przed-$S.tar
tar -tf /opt/olimpiada-backups/webtex-przed-$S.tar | head   # MUSI się wylistować, zanim pójdziesz dalej
# 4. podmiana: stara baza RAZEM z -wal i -shm (stary WAL nałożony na odtworzoną bazę ją psuje),
#    projekty i katalogi kompilacji precz, potem rozpakowanie kopii (jako uid 1000, jak serwer)
docker compose --profile latex run --rm --no-deps -T --entrypoint sh webtex \
  -c 'cd /data && rm -rf webtex.db webtex.db-wal webtex.db-shm projects compiles outputs && tar -xf -' \
  < /opt/olimpiada-backups/webtex-restore-$S.tar
docker compose up -d webtex
docker compose logs --tail 20 webtex                    # start bez błędów bazy; /api/health zdrowy
```

`docker compose run` montuje ten sam wolumen co usługa (nazwy wolumenu nie trzeba znać) i działa
z obrazu edytora jako uid 1000, więc odtworzone pliki mają właściciela, z którym serwer je zapisuje.
Po odtworzeniu uczestnik otwiera edytor z karty zadania jak zwykle; projekt ma stan z nocy, a PDF
powstaje na nowo przy pierwszej kompilacji.
Plik `webtex-przed-$S.tar` i rozszyfrowany `webtex-restore-$S.tar` trzymaj tydzień, jak bazę
`…_przed_awaria` (§ 2.3), potem skasuj – są **nieszyfrowane** i zawierają prace uczniów.

Na **nowym** serwerze: wdrożenie z profilem `latex` (§ 55.1), `docker compose up -d webtex` raz
(powstaje wolumen), potem kroki 1–4. Bez profilu `latex` (edytor wyłączony) paczki nie powstają;
ostatnią kopią szkiców jest ta z ostatniej nocy przed wyłączeniem (30 dni w `daily/`, 365 w `monthly/`).

**Jeden projekt zamiast całego wolumenu.** Gdy szkic zepsuł się jednemu uczestnikowi, zwykle
wystarczy historia wersji w edytorze (§ 55.5) – bez odtwarzania kopii i bez zatrzymywania edytora.

### 55.5. Historia wersji

Edytor sam zapisuje wersje każdego projektu: po chwili bez zmian (2 min), co 10 min ciągłej pracy,
przy każdej udanej kompilacji uruchomionej przez uczestnika (przycisk, Ctrl+S – nie automatyczna po
pisaniu) i przy **złożeniu rozwiązania** – ta wersja ma podpis „Złożone jako rozwiązanie – wersja N”
(N z serwisu, w języku uczestnika) i jest dowodem przy odwołaniu: pokazuje szkic w chwili złożenia.
Uczestnik i współpracownicy z prawem edycji mogą też zapisać wersję z nazwą. Panel **Historia**
w edytorze: lista wersji z autorami zmian, porównanie z bieżącym stanem (plik po pliku), pobranie
wersji jako `.zip`, przywrócenie całego projektu albo jednego pliku. Przywrócenie to nowa zmiana
(współpracownicy widzą ją na żywo), a stan sprzed niej zostaje zapisany jako wersja – „Cofnij
przywrócenie”. Osoby z dostępem tylko do odczytu historię oglądają, nie przywracają; po wyłączeniu
udostępniania na etapie (§ 55.3) współpracownicy tracą ją razem z projektem.

**Przechowywanie.** Wszystkie wersje z ostatniej doby, potem jedna na godzinę do 7 dni, potem jedna
na dzień; nic starszego niż `WEBTEX_HISTORY_KEEP_DAYS` dni – to dotyczy także złożeń (domyślnie
365, `0` = bez limitu). Ponad `WEBTEX_HISTORY_MAX_MB` na projekt (domyślnie 100) znikają najstarsze wersje
automatyczne; złożenia i wersje z nazwą zostają (przerzedzanie ich nie dotyczy), najnowsza też.
Treść jest zapisana raz, choćby była w wielu wersjach (identyczne pliki i stany – po sha256), więc
typowy szkic to kilkadziesiąt–kilkaset KB historii. Zmiana zmiennych: `.env`, potem
`docker compose up -d webtex`; nowe zasady obejmują stare wersje przy najbliższym przeglądzie (co godzinę).

**Wersja dla komisji (odwołanie).** Uczestnik może ją pobrać sam (`.zip` w panelu Historia). Bez
niego – na serwerze, po identyfikatorze użytkownika platformy (`sub` w tokenie SSO = `User.pk`):

```bash
docker compose exec -T webtex node server/history-cli.js list 1234     # id, czas UTC, rodzaj, projekt, podpis
docker compose exec -T webtex node server/history-cli.js zip <id> > wersja.zip
```

Projekt to `<konkurs>/s<etap>/p<zadanie>`, rodzaj `submission` – złożenie (podpis z numerem wersji
z serwisu). `.zip` zawiera pliki projektu w stanie z tej chwili. Treść leży w wolumenie jako
`projects/<id>/history/states/<sha256>.gz` (stan dokumentów Yjs) i `history/blobs/<sha256>` (obrazy
itp.), spis w tabeli `snapshots` bazy edytora. Wyłączenie historii: `HISTORY_ENABLED=false`
w środowisku usługi `webtex` (compose tej zmiennej nie przekazuje – nakładka
`docker-compose.override.yml`); zapisane wersje zostają na dysku.

### 55.6. Termin składania: kolejka kompilacji i obciążenie

W ostatniej godzinie przed terminem setki uczestników kompilują naraz (auto-kompilacja co kilka
sekund pisania) i składają PDF przyciskiem „Złóż PDF z edytora”, a wszystko to robi **jeden** kontener
`webtex` (`mem_limit` 2g, `pids_limit` 512). Bez limitu każde żądanie od razu uruchamiało własny
latexmk: w teście obciążeniowym 150 uczestników dobiło pamięć kontenera do 2047 MiB (limit), latexmk
mielił ~19 s zamiast 0,4 s, budowanie do złożenia czekało do 47–75 s (Django czeka 120 s) i część
połączeń zrywało. Dlatego wszystkie kompilacje idą przez kolejkę (`webtex/server/compileQueue.js`):

- najwyżej **`WEBTEX_COMPILE_CONCURRENCY`** kompilacji naraz (domyślnie 6), nigdy dwie tego samego projektu,
- **złożenia mają pierwszeństwo**: `POST /api/integration/build` (platforma) wchodzi przed kompilacje
  z edytora, więc czeka tylko na zwolnienie miejsca – a wątki gunicorna platformy nie wiszą,
- kolejne kompilacje tego samego projektu czekające w kolejce **zlewają się** w jedną (najnowszą);
  każdy uczestnik ma najwyżej jedną kompilację w toku i jedną w kolejce (trzecia: 429),
- gdy czeka już **`WEBTEX_COMPILE_QUEUE_MAX`** kompilacji z edytora (domyślnie 150; złożenia mają
  własne tyle samo miejsc) albo kompilacja czekała dłużej niż 120 s (złożenie: 60 s) – odpowiedź
  **503 `compiler_busy`**. Edytor pokazuje wtedy „Kompilator jest teraz bardzo obciążony…” i sam ponawia
  z rosnącą przerwą (5 s, 10 s, 20 s… do minuty); platforma przy złożeniu – „Edytor LaTeX kompiluje
  teraz bardzo wiele rozwiązań naraz… Jeśli termin jest blisko, pobierz PDF z edytora i wyślij go
  zwykłym formularzem” (`backend/apps/webtex/client.py`),
- przycisk kompilacji pokazuje miejsce w kolejce: **„W kolejce (n)”**; auto-kompilacja po kompilacji,
  która czekała, odczekuje dłużej (połowę tego czekania, do 20 s),
- każdy proces TeX-a ma własne limity (`webtex/server/tex/limits.pl`, rlimity dziedziczone przez wszystko,
  co uruchomi kompilacja, w Landlocku jak dotąd): pamięć **`WEBTEX_COMPILE_MEMORY`** (1g przestrzeni
  adresowej na proces), czas procesora = `WEBTEX_COMPILE_TIMEOUT`, plik do 256 MB, bez zrzutów pamięci,
  `nice 10` (pełna kolejka oddaje procesor `web` i bazie). Po przekroczeniu czasu ginie cała grupa
  procesów kompilacji (latexmk, pdflatex, biber), a `init: true` w compose sprząta osierocone procesy –
  wcześniej zabijany był sam latexmk, a pdflatex z pętli w dokumencie kręcił się dalej.

**Obserwowanie w czasie terminu** (na serwerze, w `/opt/olimpiada`):

```bash
# stan kolejki co 5 s (licznik `queue` widać tylko z wnętrza kontenera – przez Caddy /api/health go nie ma)
watch -n5 "docker compose exec -T webtex node -e \"fetch('http://127.0.0.1:3000/api/health').then(r=>r.json()).then(j=>console.log(JSON.stringify(j.queue,null,1)))\""
docker stats --no-stream $(docker compose ps -q webtex)        # pamięć (limit 2 GiB) i PIDs (512)
docker compose logs -f --since 10m webtex | grep -E 'queue wait|dropped after'
```

Pola `queue`: `running`/`concurrency` – kompilacje w toku; `queued` (w tym `queuedBuilds` – złożenia)
i `oldestQueuedMs` – ile czeka najstarsza; `avgWaitMs`, `p95WaitMs`, `maxWaitMs` – czekanie kompilacji
rozpoczętych w ostatnich 5 min; liczniki od startu: `completed`, `coalesced` (zlane), `rejected`
(503/429), `expired` (odrzucone po czasie), `abandoned` (przeglądarka zamknięta w kolejce). W logu
**`compile queue wait N s`** pojawia się, gdy kompilacja czekała ponad 30 s (najwyżej raz na 30 s, z liczbą
pominiętych), a **`dropped after N s in the queue`** – gdy odpadła po czasie. Ten sam obiekt `queue`
zwraca podpisane `GET /api/integration/health` (sieć `tex_api`).

Jak czytać: `oldestQueuedMs` stale powyżej ~30 s i rosnące `rejected` = popyt ponad moc – uczestnicy
dostają „przeciążony”, ale złożenia (pierwszeństwo) przechodzą; rosnące **`expired` przy `queuedBuilds`
> 0** = nie przechodzą także złożenia, wtedy (najlepiej przed terminem) przedłużyć termin etapu albo
przypomnieć o zwykłym formularzu. Podnoszenie `WEBTEX_COMPILE_CONCURRENCY` powyżej liczby vCPU **nie
pomaga** (niżej) – zjada tylko pamięć.

**Test obciążeniowy** (`webtex/scripts/load-test.mjs`): gra platformę (tokeny SSO z `WEBTEX_SHARED_KEY`,
podpisane budowanie) i przeglądarki uczestników (kompilacje z ciasteczkiem sesji), zakłada projekty
`load-…` (30% z cięższym dokumentem: TikZ, quantikz, 6 stron), raportuje p50/p95, odmowy, błędy,
liczniki kolejki i szczyt pamięci/PIDs z `docker stats`. Uruchamiać na serwerze testowym albo lokalnie,
**nie** na produkcji (zostawia konta i projekty testowe w `webtex_data`):

```bash
cd webtex
WEBTEX_SHARED_KEY=<klucz z .env> node scripts/load-test.mjs --url http://localhost:3001 \
  --users 150 --rounds 3 --builds 150 --spread 30 --json /tmp/wynik.json
```

Wyniki z 22.10.2026 (stos deweloperski z tym samym `webtex` co w produkcji – obraz z pełnym TeX Live 2026,
Landlock, `mem_limit` 2g, `pids_limit` 512 – ograniczony do 6 CPU jak serwer produkcyjny; każdy uczestnik
3 kompilacje z edytora jedna po drugiej, do tego jedno złożenie na uczestnika, wszystko w ciągu 30 s;
najwyżej 16 złożeń naraz, jak wątki gunicorna platformy):

| Uczestnicy | `COMPILE_CONCURRENCY` | Edytor p50 / p95 | Złożenie p50 / p95 (max) | latexmk p50 | Szczyt pamięci | PIDs | Błędy |
|---:|---:|---:|---:|---:|---:|---:|---|
| 50 | 6 | 0,6 / 1,3 s | 0,7 / 1,4 s (1,5) | 0,4 s | 326 MiB | 28 | 0 |
| 150 | 3 | 21,7 / 43,3 s | 4,5 / 5,4 s (6,0) | 0,4 s | 264 MiB | 21 | 0 |
| 150 | 4 | 18,7 / 36,8 s ¹ | 3,5 / 4,5 s (5,2) ¹ | 0,4 s | 301 MiB | 24 | 0 |
| 150 | **6** | **9,8 / 16,9 s** | **0,9 / 1,7 s (2,0)** | 0,4 s | **411 MiB** | 30 | 0 |
| 150 | 12 | 13,4 / 24,4 s | 2,2 / 4,0 s (4,8) | 1,0 s | 714 MiB | 48 | 0 |
| 150 | 300 (≈ bez kolejki) | 20,6 / 37,4 s | 5,2 / 37,2 s (47,4) | 18,9 s | **2047 MiB = limit** | 224 | 2 zerwane połączenia |
| 300 (kolejka 100) | 6 | 6,9 / 46,5 s | 6,2 / 17,4 s (19,1) | 0,4 s | 450 MiB | 30 | 0; 600 odmów 503 z edytora, 14 złożeń 503 (300 złożeń naraz, bez limitu 16) |

¹ Pomiar na końcowym obrazie równolegle z pełnym przebiegiem testów backendu na tym samym hoście – czasy
o 20–40% gorsze niż w pozostałych wierszach. W tych samych warunkach 150 uczestników przy 6 naraz:
edytor 13,3 / 23,6 s, złożenie 1,7 / 2,7 s (max 3,4), 420 MiB – proporcje bez zmian.

Wnioski i zalecenia:

- **`WEBTEX_COMPILE_CONCURRENCY` = liczba vCPU serwera** (produkcja: **6**, domyślna wartość compose).
  Kompilacja jest ograniczona procesorem: 12 naraz na 6 CPU to dwa razy wolniejszy latexmk i gorsze
  czasy wszystkich, a „bez kolejki” – pamięć na limicie i zerwane połączenia. Mniej niż vCPU (3–4)
  marnuje moc: kolejka dłuższa, złożenia 3–5× wolniejsze. TeX działa z `nice 10`, więc `web` i baza
  dostają procesor mimo pełnej kolejki.
- **`WEBTEX_MEM_LIMIT=2g` wystarcza** przy 6 naraz (szczyt ~0,4 GiB; przy 12 – 0,7 GiB). Zapas jest
  na dokumenty z dużymi obrazkami i na tmpfs `/tmp` (do 512 MB, liczy się do limitu). Przy większym
  serwerze: ok. 0,3 GiB + 0,15 GiB × `COMPILE_CONCURRENCY` + tmpfs, czyli 2g do ok. 8 naraz, powyżej
  `WEBTEX_MEM_LIMIT=3g`.
- `WEBTEX_COMPILE_QUEUE_MAX=150` – przy 150 uczestnikach odmów nie było (każdy ma w kolejce najwyżej jedną
  kompilację, więc kolejka z edytora nie przekracza liczby piszących). Przy kilkuset piszących naraz
  kolejka się zapełnia, a czekanie w niej przekracza minutę – lepiej szybka odmowa z ponowieniem niż
  przycisk „W kolejce (250)”.
- Wąskim gardłem przy terminie jest moc obliczeniowa, nie pamięć: 6 vCPU to ok. 12 kompilacji/s.
  Przy zawodach z kilkuset uczestnikami piszącymi w LaTeX-u na raz warto na ten dzień większy serwer
  (i proporcjonalnie `WEBTEX_COMPILE_CONCURRENCY`).

## 56. Zasady Organizacji Zawodów etapu i planowana publikacja zadań (ZOZ-01, PUB-01)

Dokument „Zasady Organizacji Zawodów” (ZOZ) jest osobny dla każdego etapu (`docs/tasks/ZOZ-01.md`)
i mieszka w bazie (`competitions.StageRules`), nie w repozytorium. Wersje dodaje koordynator
w panelu (etap → „Zasady (ZOZ)”) albo operator komendą `import_stage_rules`. Strona publiczna:
`/dokumenty/zasady/<id etapu>/`. Migracje: `competitions.0036_stage_rules`, `competitions.0037_problem_publish_at`
(nowa tabela i kolumna z NULL-em – natychmiastowe, bez okna serwisowego).

### 56.1. Import wersji z pliku

Pliki (HTML w UTF-8 i opcjonalny PDF) muszą być widoczne w kontenerze `web`. Komenda jest
idempotentna: drugie uruchomienie z tymi samymi plikami kończy się komunikatem „bez zmian”.

```bash
# z komputera operatora
scp -i ~/.ssh/olimpiada_deploy zoz-etap-1-v1.0.html ZOZ_Etap_I_Olimpiada_Kwantowa_v1.0_final.pdf \
    root@<serwer>:/opt/olimpiada-import/
# na serwerze, w /opt/olimpiada
docker compose cp /opt/olimpiada-import/zoz-etap-1-v1.0.html web:/tmp/zoz-etap-1-v1.0.html
docker compose cp /opt/olimpiada-import/ZOZ_Etap_I_Olimpiada_Kwantowa_v1.0_final.pdf \
    web:/tmp/ZOZ_Etap_I_Olimpiada_Kwantowa_v1.0.pdf
docker compose exec -T web python manage.py import_stage_rules --competition kwantowa \
    --stage "Etap I" --version 1.0 --date 2026-11-12 \
    --html /tmp/zoz-etap-1-v1.0.html --pdf /tmp/ZOZ_Etap_I_Olimpiada_Kwantowa_v1.0.pdf --publish
```

- `--stage` przyjmuje identyfikator etapu, nazwę („Etap I”) albo rodzaj (`ELIM`) w bieżącej edycji
  konkursu (inna edycja: `--edition "<year_label>"`). Niejednoznaczne wskazanie – błąd z listą etapów.
- Nazwa pliku PDF w kontenerze jest nazwą pliku, który pobierze czytelnik – stąd zmiana nazwy przy
  `docker compose cp`.
- Bez `--publish` wersja zostaje projektem: podgląd w panelu (`/coordinator/stage-rules/<pk>/preview/`),
  publikacja przyciskiem.
- Inna treść dla **opublikowanej** wersji to błąd – nowa wersja dostaje nowy numer (`--version 1.1`).
  Poprawka transkrypcji bez zmiany numeru: `--replace-published` (ślad w audycie `stage_rules.updated`).
- Kontrola: `curl -sI https://<domena>/dokumenty/zasady/<id etapu>/` → 200; harmonogram i spis
  `/dokumenty/` pokazują odnośnik (cache stron jest unieważniany przy zapisie wersji).

### 56.2. Planowana publikacja zadań

`Problem.publish_at` (PUB-01) – puste znaczy „z otwarciem etapu”. Ustawia je koordynator (formularz
zadania albo „Publikacja wszystkich zadań” na liście zadań etapu). Bramka liczy się zegarem serwera
przy każdym żądaniu – nie ma zadania Celery ani beatu do pilnowania. Po zmianie czasu serwera albo
strefy (`TIME_ZONE=Europe/Warsaw`) publikacja przesuwa się razem z nią – zegar serwera ma chodzić
z NTP (`timedatectl`). Powiadomienie uczestników w chwili publikacji: komunikat z datą przyszłą
(§ 53).

## 57. Załączniki zadań (PUB-02, `docs/tasks/PUB-02.md`)

Pliki danych przy treści zadania (`competitions.ProblemAttachment`, migracja
`competitions.0038_problem_attachment` – nowa tabela, bez okna serwisowego). Leżą w prywatnym
buckecie `submissions` (storage `private_media`, obejmuje go kopia nocna) i wychodzą wyłącznie przez
`/api/competitions/problems/<pk>/attachments/<id>/` z bramką treści zadania. Wgrywa koordynator
w panelu (edycja zadania → „Załączniki”) albo operator komendą:

```bash
# na serwerze, w /opt/olimpiada (pliki najpierw do kontenera web)
docker compose cp /opt/olimpiada-import/jony2.npy web:/tmp/jony2.npy   # tak samo jony3, jony4
docker compose exec -T web python manage.py add_problem_attachment --competition kwantowa     --stage <id etapu> --number <nr zadania> /tmp/jony2.npy /tmp/jony3.npy /tmp/jony4.npy
```

- Nazwa pliku w kontenerze jest nazwą, którą pobierze uczestnik (po oczyszczeniu).
- Idempotencja po (zadanie, nazwa, SHA-256): drugie uruchomienie – „bez zmian”. Ta sama nazwa
  z inną treścią – błąd; podmiana: `--replace` (audyt `problem.attachment_replaced`).
- `--stage` przyjmuje identyfikator etapu albo nazwę/rodzaj w bieżącej edycji; `--description`
  ustawia opis. Identyfikator etapu: `/coordinator/stages/<id>/problems/` w panelu.
- Kontrola przed publikacją: jako koordynator `curl` adresu załącznika daje 200, anonimowo 404.

## 58. Mapa uczestników (MAP-01, `docs/tasks/MAP-01.md`)

Publiczna strona `/dokumenty/mapa-uczestnikow/` (flaga konkursu `participant_map`, domyślnie
wyłączona): z jakich miejscowości są uczestnicy bieżącej edycji – same agregaty, miejscowość z mniej
niż 3 uczestnikami (próg konkursu) zbiorczo jako „pozostałe miejscowości” województwa. Nowe tabele:
`schools.TownLocation` (migracja `schools.0007_town_location`) i `participant_map.MapSettings`
(`participant_map.0001_initial`) – bez okna serwisowego.

### 58.1. Punkty miejscowości

Wdrożenie samo wgrywa punkty, zaraz po słowniku szkół (`scripts/deploy.sh`):

```bash
docker compose exec -T web python manage.py seed_town_locations
```

- Plik: `backend/apps/schools/fixtures/miejscowosci-wspolrzedne.json` (OSM Nominatim, © OpenStreetMap
  contributors, ODbL – źródło i licencja w pliku i w `fixtures/README.md`). Tabela jest lustrem pliku:
  nowy punkt dochodzi, zmieniony się poprawia, usunięty z pliku znika. Wgranie zmiany gasi
  zapamiętane agregaty map wszystkich konkursów.
- Miejscowość bez punktu jest na liście, ale nie na mapie; nazwy takich miejscowości pokazuje ekran
  koordynatora „Mapa uczestników”. Poprawka: dopisać wiersz `["Gmina", "slug-województwa", szer., dł.]`
  do pliku (punkt musi leżeć w województwie – pilnuje test `test_bundled_fixture_points_lie_in_their_voivodeships`)
  i wydać wersję; po odświeżeniu wykazu SIO (`seed_schools` z nowym plikiem) – dogeokodować nowe gminy
  (MAP-01 § 3).
- Plik odrzucony (nieznane województwo, współrzędne poza Polską, zdublowana para) przerywa komendę
  przed zapisem – wdrożenie zatrzymuje się na tym kroku.

### 58.2. Włączenie i odświeżanie

```bash
docker compose exec -T web python manage.py participant_map kwantowa            # stan i liczby
docker compose exec -T web python manage.py participant_map kwantowa --enable   # włącza i przelicza
docker compose exec -T web python manage.py participant_map kwantowa --refresh  # przelicza teraz
docker compose exec -T web python manage.py participant_map kwantowa --disable
```

To samo robi koordynator w panelu (Raporty → Mapa uczestników): przełącznik, próg ochrony (3–50)
i przycisk „Odśwież mapę uczestników” (limit `participant_map` 30/h na konto, wpisy audytu
`participant_map.refreshed` i `participant_map.settings_changed`). Bez przycisku agregat odświeża się
sam po `PARTICIPANT_MAP_CACHE_SECONDS` (domyślnie 3600 s). Włączenie dokłada wiersz
„mapa-uczestnikow” do rejestru czynności przetwarzania konkursu (wersja 1.29).
