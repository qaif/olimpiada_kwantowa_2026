#!/usr/bin/env bash
# Wdrożenie produkcyjne przez SSH (klucz, bez hasła): kod z `git archive HEAD`, Docker, .env, compose, seedy.
#
# Użycie (z katalogu repo, Git Bash/Linux):
#   scripts/deploy.sh root@olimpiadakwantowa.pl            # pełne wdrożenie / aktualizacja
#   SSH_KEY=~/.ssh/olimpiada_deploy scripts/deploy.sh root@169.58.242.197
#   scripts/deploy.sh eouser@124.197.41.207            # zwykłe konto z sudo BEZ hasła (bez logowania roota)
#
# Konto inne niż root (OPS-SUDO, docs/OPERACJE.md § 4.4): gdy część celu przed `@` nie jest `root`
# (albo przy DEPLOY_SUDO=1 – np. dla aliasu z ~/.ssh/config bez `użytkownik@`), KAŻDE polecenie
# zdalne idzie jako `sudo -n -H -- bash -c '<to samo polecenie>'` (scripts/lib/remote.sh), a krok 0
# sprawdza `sudo -n true` i bez NOPASSWD kończy wdrożenie, zanim cokolwiek się zmieni. Skrypty po
# stronie serwera (rollback.sh, smoke.sh, proxy_config.sh, cron kopii w /etc/cron.d) działają więc
# jako root, jak dotąd. DEPLOY_SUDO=0 wyłącza sudo. Dla `root@…` polecenia ssh są bajt w bajt te same,
# co przed tą zmianą (scripts/tests/deploy_sudo_test.sh).
#
# Wymagane zmienne przy PIERWSZYM wdrożeniu (tworzą .env na serwerze; potem .env nie jest nadpisywany):
#   SITE_DOMAIN            np. olimpiadakwantowa.pl
#   ACME_EMAIL             e-mail do Let's Encrypt
#   COORDINATOR_EMAIL      pierwsze konto koordynatora (superuser + grupa coordinator)
#   COORDINATOR_PASSWORD   hasło tego konta (do serwera przez stdin ssh, nie argument; nie zapisywane w repo)
# Opcjonalne: S3_PUBLIC_ADDRESS (domyślnie <domena>:9000; po dodaniu rekordu DNS: s3.<domena>),
#             MAKE_EDITION_CURRENT=1 (edycja „I edycja 2026/2027” jako bieżąca), APP_VERSION,
#             DMARC_RUA (adres raportów DMARC, domyślnie contact@qaif.org),
#             MAIL_PUBLIC_IP (adres do rekordu SPF, gdy serwer wychodzi przez inny IP niż własny),
#             BACKUP_DIR (katalog kopii przed migracjami, domyślnie /opt/olimpiada-backups),
#             SSH_STRICT_HOST_KEY_CHECKING (yes | accept-new – domyślnie; workflow GitHuba: yes).
#
# Przy KAŻDYM wdrożeniu (od 1.10.2026, audyt bezpieczeństwa): krok 4/8 dopisuje do istniejącego .env
# brakujące REDIS_PASSWORD (Redis z hasłem) i pobiera świeże obrazy usług bez `build:` (caddy,
# postgres, redis, minio, mc, clamav, postfix – `docker compose pull --ignore-buildable`; rejestr
# niedostępny = ostrzeżenie, nie błąd), a 4b uruchamia znów `minio-init` (polityki bucketów).
#
# Edytor LaTeX webTEX (profil `latex` w COMPOSE_PROFILES w .env, docs/OPERACJE.md § 55): krok 4/8
# buduje obraz `webtex` (albo pobiera WEBTEX_IMAGE z .env), 4b go uruchamia, porządki zostawiają dwa
# tagi `olimpiada/webtex`. Bez profilu `latex` polecenia dockera są takie jak przed tą zmianą.
#
# Gotowy obraz zamiast budowania na serwerze (opcjonalnie, docs/UNIWERSALNY-ETAP-2.md § 1.7.2):
#   WEB_IMAGE=ghcr.io/qaif/olimpiada-web:v0.24.0 scripts/deploy.sh root@<host>
# Krok 4/8 pobiera wtedy obraz z rejestru zamiast go budować, a wartość trafia do <REMOTE_DIR>/.env,
# żeby każde kolejne `docker compose` na serwerze (start, restart, `up -d proxy`) widziało ten sam
# obraz. BEZ tej zmiennej wdrożenie robi dokładnie to, co robiło: `docker compose build --pull web`
# na serwerze – i to jest droga domyślna dla Olimpiady Kwantowej. Powrót do budowania = kolejne
# wdrożenie bez WEB_IMAGE (skrypt usuwa wtedy wpis z .env).
#
# Nowy konkurs (platforma wielokonkursowa, docs/UNIWERSALNY-ETAP-1.md § 4.5) – krok 6a wykonuje się
# WYŁĄCZNIE wtedy, gdy ustawiono NEW_COMPETITION_SLUG. Bez tej zmiennej wdrożenie nie woła komendy
# `create_competition` ani razu, więc przebieg dla Olimpiady Kwantowej jest taki, jak był:
#   NEW_COMPETITION_SLUG=fizyczna NEW_COMPETITION_NAME="Olimpiada Fizyczna" \
#   NEW_COMPETITION_DOMAIN=olimpiadafizyczna.pl NEW_COMPETITION_TEMPLATE=przedmiotowa \
#   [NEW_COMPETITION_ORGANIZER="Polskie Towarzystwo Fizyczne"] \
#   [NEW_COMPETITION_EDITION_LABEL="I edycja 2026/2027"] \
#   [NEW_COMPETITION_COORDINATOR_EMAIL=koordynator@example.org] scripts/deploy.sh root@<host>
# Komenda zakłada też pierwszą edycję (bieżącą) i etapy z szablonu – ich terminy są wartością
# początkową odłożoną od pierwszego dnia następnego miesiąca i poprawia je koordynator w panelu.
# Domena konkursu musi jeszcze trafić do EXTRA_DOMAINS, DJANGO_ALLOWED_HOSTS
# i DJANGO_CSRF_TRUSTED_ORIGINS w <REMOTE_DIR>/.env – komenda wypisuje gotowe linijki, a rozjazd
# wykrywa `manage.py check_domains`, wołane na końcu wdrożenia.
#
# Konkursy w subdomenach platformy (docs/OPERACJE.md § 6.5) – `PLATFORM_SUBDOMAINS=1`
# w <REMOTE_DIR>/.env. Wtedy krok 4/8 generuje konfigurację proxy z blokiem `*.<domena>`
# i on-demand TLS za zgodą aplikacji, a koordynator zakłada kolejne konkursy z panelu, bez
# wdrożenia. BEZ tej zmiennej (domyślnie) konfiguracja proxy jest co do bajtu ta, co dotąd.
#
# Krok 7 wypisuje i zapisuje do <REMOTE_DIR>/mail-dns.txt rekordy SPF/DKIM/DMARC/PTR dla usługi
# `mail` (własny Postfix). Dopóki ich nie dodasz w DNS-ie, poczta idzie do spamu albo jest odrzucana.
#
# Strona „Prace techniczne” (docs/OPERACJE.md § 20). Bez flagi wdrożenie przebiega jak dotąd, a krótką
# przerwę przy restarcie `web` (krok 4b) zasłania strona zastępcza proxy (tryb nieplanowy, 502 -> 503).
# Z flagą `--maintenance` ryzykowna część jest owinięta stroną w trybie planowym:
#   scripts/deploy.sh --maintenance root@<host>
#   [MAINTENANCE_MESSAGE="…"] [MAINTENANCE_MINUTES=10]
# Kolejność (ta sama zasada co w scripts/upgrade_postgres18.sh): po zbudowaniu obrazu strona WŁĄCZONA
# -> stop web/worker/beat -> w bazie zero klientów -> kopia przed migracjami (krok 4a: dopiero teraz,
# ze znacznikiem czasu późniejszym niż włączenie strony, SHA-256) -> start z migracjami (4b) ->
# healthy + /healthz/ przez proxy z przepustką operatora -> strona WYŁĄCZONA. Błąd po włączeniu
# zostawia stronę włączoną i mówi to głośno. Wymaga proxy, które już ma montaż /srv/maintenance
# (czyli co najmniej jednego wdrożenia tej wersji BEZ flagi).
#
# Wersja porównawcza na django CMS pod dj.<domena> (docs/tasks/DJ-01.md § 8.10, docs/OPERACJE.md
# § 22) – DOMYŚLNIE WYŁĄCZONA. Wszystko, co jej dotyczy, wykonuje się wyłącznie przy
# `DJCMS_ENABLED=1` w <REMOTE_DIR>/.env; bez tego wpisu przebieg wdrożenia jest co do polecenia
# dockera ten, co przed DJ-01 (scripts/tests/deploy_djcms_test.sh). Włączenie z wdrożenia:
#   DJCMS_ENABLE=1 DJCMS_ADMIN_EMAIL=redakcja@example.org DJCMS_ADMIN_PASSWORD='…' \
#     scripts/deploy.sh root@<host>
# `DJCMS_ENABLE=1` dopisuje `DJCMS_ENABLED=1` do .env (kolejne wdrożenia już bez tej zmiennej),
# krok 4/8 generuje sekrety djcms (DJCMS_SECRET_KEY, DJCMS_DB_PASSWORD, DJCMS_INTERNAL_TOKEN –
# istniejących nie rusza), dopisuje nakładkę docker-compose.djcms.yml do COMPOSE_FILE, buduje obraz
# djcms (albo pobiera DJCMS_IMAGE z rejestru) i zakłada bazę (scripts/djcms_db.sh); 4a robi też kopię
# bazy djcms; 4b startuje usługę `djcms` (migracje w jej entrypoincie); krok „dj.” na końcu ustawia
# grupę „Redaktorzy”, konto administratora (DJCMS_ADMIN_* – tylko gdy podane, idempotentnie)
# i jednorazowo importuje treść z Wagtaila (`import_cms_bundle --from-api --if-empty`).
# Wyłączenie i usunięcie – ręcznie, docs/OPERACJE.md § 22.6.
#
# Serwis publiczny na django CMS (docs/tasks/DJ-02.md § 3, § 10) – `DJCMS_PRIMARY` w .env (0/1) czyta
# generator konfiguracji proxy w kroku 4/8 (1 bez DJCMS_ENABLED=1 zatrzymuje wdrożenie przed
# budowaniem). Wdrożenie trybu NIE zmienia – przełącza scripts/djcms_switch.sh on|off (bez restartu
# kontenerów). Przy DJCMS_ENABLED=1 krok „dj.” dodatkowo uzgadnia rejestr konkursów djcms
# (`sync_competitions --import-missing` – treść dla witryn bez stron; flaga tylko przy obrazie
# djcms, który ją zna), a przy DJCMS_PRIMARY=1 kończy kontrolą dymną (`djcms_switch.sh check`).
# Samo przełączenie treści i trybu: scripts/djcms_cutover.sh (docs/OPERACJE.md § 22.9).
#
# Konfiguracja proxy (docs/OPERACJE.md § 23) – przy KAŻDYM wdrożeniu, bez przełącznika. Krok 4/8
# składa <REMOTE_DIR>/caddy/Caddyfile (scripts/proxy_config.sh render: deploy/Caddyfile + .env,
# `caddy validate` w działającym proxy – odrzucona konfiguracja zatrzymuje wdrożenie, zanim
# cokolwiek zostanie zbudowane albo zatrzymane), a krok 4c/8, po starcie usług, ładuje ją
# `caddy reload` (bez restartu proxy i bez zrywania połączeń). Proxy montuje katalog caddy/
# (CADDY_CONFIG_DIR=./caddy w .env), który krok 2/8 omija; dawny montaż pojedynczego pliku
# z deploy/ zostawał po kroku 2/8 przy skasowanej, starej treści. Kontener, który mimo to widzi
# inną treść (albo nie działa), 4c/8 odtwarza – kilka sekund bez HTTPS.
#
# Kontrola dymna i wycofanie (docs/OPERACJE.md § 48, docs/tasks/OPS-04.md) – przy KAŻDYM wdrożeniu.
# Krok 2a/8 (scripts/rollback.sh snapshot) taguje obraz DZIAŁAJĄCEGO web (i djcms) jako
# olimpiada/web:previous i zapisuje zastosowane migracje w <REMOTE_DIR>/deploy-state/ (krok 2/8 go
# omija). Krok 5b/8 (scripts/smoke.sh --server) sprawdza każdy host konkursu przez proxy tego
# serwera; porażka = scripts/rollback.sh auto: bez nowych migracji – powrót web/worker/beat/djcms do
# obrazów :previous (baza i wolumeny nietknięte), z nowymi – BEZ wycofania; w obu przypadkach list do
# ALERT_EMAILS, ramka w logu i kod 1 (kroki 6–8 się nie wykonują). Furtka operatora:
#   DEPLOY_SMOKE=warn  – porażka kontroli = ostrzeżenie, wdrożenie idzie dalej, bez wycofania;
#   DEPLOY_SMOKE=0     – bez kontroli (np. awaria certyfikatu niezwiązana z wydaniem).
# Wycofanie ręczne: ssh <cel> "cd /opt/olimpiada && bash scripts/rollback.sh run".
set -euo pipefail

MAINTENANCE=0
ARGS=()
for arg in "$@"; do
  case "$arg" in
    --maintenance) MAINTENANCE=1 ;;
    *) ARGS+=("$arg") ;;
  esac
done
set -- "${ARGS[@]+"${ARGS[@]}"}"
TARGET="${1:?użycie: scripts/deploy.sh [--maintenance] user@host}"
SSH_KEY="${SSH_KEY:-$HOME/.ssh/olimpiada_deploy}"
REMOTE_DIR="${REMOTE_DIR:-/opt/olimpiada}"
# Weryfikacja klucza hosta. Domyślnie `accept-new` (laptop operatora: pierwszy kontakt zapisuje klucz
# w ~/.ssh/known_hosts, każdy późniejszy MUSI się z nim zgadzać). Workflow GitHuba ustawia `yes`:
# runner jest za każdym razem świeży, więc `accept-new` przyjęłoby na ślepo dowolny klucz – także
# podstawiony – a klucz przypięty w zmiennej repozytorium zapisuje do known_hosts krok przed tym
# skryptem (.github/workflows/deploy.yml). Innych wartości (zwłaszcza `no`) nie przyjmujemy.
SSH_HOST_KEY_CHECKING="${SSH_STRICT_HOST_KEY_CHECKING:-accept-new}"
case "$SSH_HOST_KEY_CHECKING" in
  yes|accept-new) ;;
  *) echo "deploy: SSH_STRICT_HOST_KEY_CHECKING=„$SSH_HOST_KEY_CHECKING” – dozwolone wyłącznie yes albo accept-new" >&2; exit 2 ;;
esac
SSH=(ssh -i "$SSH_KEY" -o BatchMode=yes -o StrictHostKeyChecking="$SSH_HOST_KEY_CHECKING" "$TARGET")
# Każde polecenie zdalne przez `remote` (scripts/lib/remote.sh): dla root@ – te same argumenty ssh co
# dotąd, dla innego konta (albo DEPLOY_SUDO=1) – owinięte w `sudo -n -H -- bash -c '…'`.
# shellcheck source=lib/remote.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib/remote.sh"
remote_sudo_init || exit 2
APP_VERSION="${APP_VERSION:-$(git describe --tags --always)}"
DEPLOY_SMOKE="${DEPLOY_SMOKE:-1}"
case "$DEPLOY_SMOKE" in
  1|warn|0) ;;
  *) echo "deploy: DEPLOY_SMOKE=„$DEPLOY_SMOKE” – dozwolone 1 (domyślnie), warn albo 0" >&2; exit 2 ;;
esac

log() { printf '\n==> %s\n' "$*"; }

# DJCMS_ENABLE umie wyłącznie WŁĄCZYĆ dj. – sprawdzane tutaj, zanim cokolwiek dotknie serwera.
# Wyłączenie to więcej niż wpis w .env (zatrzymanie usługi, nakładka compose'a, decyzja o danych),
# więc nie udaje go żadna wartość tej zmiennej (docs/OPERACJE.md § 22.6).
if [ -n "${DJCMS_ENABLE:-}" ]; then
  case "$(printf '%s' "$DJCMS_ENABLE" | tr '[:upper:]' '[:lower:]')" in
    1|true|yes|on) DJCMS_ENABLE=1 ;;
    *) echo "deploy: DJCMS_ENABLE=„$DJCMS_ENABLE” – wdrożenie umie tylko włączyć dj. (DJCMS_ENABLE=1); wyłączenie: docs/OPERACJE.md § 22.6" >&2; exit 2 ;;
  esac
fi

# Stan strony prac technicznych przy --maintenance, dla komunikatu po błędzie:
#   0 – na pewno nie włączona przez to wdrożenie;
#   2 – krok 4/8 w toku: `maintenance.sh on` jest w środku tego kroku (po buildzie), więc przy
#       błędzie pytamy serwer, czy flaga faktycznie istnieje (nieudany build albo `on` z kodem 2
#       przy proxy bez montażu nie zostawiają strony włączonej – wtedy ramki nie ma);
#   1 – strona włączona (krok 4/8 zakończony) aż do potwierdzonego wyłączenia w 5a.
MAINT_MAYBE_ON=0
# Nowe kontenery aplikacji: 0 – jeszcze nie wystartowały, 1 – wystartowały (4b), a kontrola dymna
# (5b) jeszcze nie rozstrzygnęła; 2 – rozstrzygnięte (przeszła albo zajął się tym rollback.sh auto).
NEW_STARTED=0
maintenance_exit() {
  local rc=$?
  if [ "$rc" -ne 0 ] && [ "$NEW_STARTED" = "1" ]; then
    printf '\n!!! Wdrożenie przerwane (kod %s) PO starcie nowych kontenerów, przed kontrolą dymną.\n' "$rc" >&2
    printf '!!! Kontrola:  ssh %s "cd %s && %sbash scripts/smoke.sh --server ."\n' "$TARGET" "$REMOTE_DIR" "$RSUDO" >&2
    printf '!!! Wycofanie: ssh %s "cd %s && %sbash scripts/rollback.sh run"   (docs/OPERACJE.md § 48)\n' "$TARGET" "$REMOTE_DIR" "$RSUDO" >&2
  fi
  if [ "$rc" -ne 0 ] && [ "$MAINT_MAYBE_ON" = "2" ]; then
    if remote "test -f '$REMOTE_DIR/maintenance/on'" 2>/dev/null; then
      MAINT_MAYBE_ON=1
    else
      printf '
Strona „Prace techniczne” nie została włączona (brak flagi %s/maintenance/on).
' "$REMOTE_DIR" >&2
    fi
  fi
  if [ "$rc" -ne 0 ] && [ "$MAINT_MAYBE_ON" = "1" ]; then
    printf '\n!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!\n' >&2
    printf '!!! Wdrożenie przerwane (kod %s), a strona „PRACE TECHNICZNE” jest (najpewniej) WŁĄCZONA.\n' "$rc" >&2
    printf '!!! Stan:      ssh %s "cd %s && %sscripts/maintenance.sh status"\n' "$TARGET" "$REMOTE_DIR" "$RSUDO" >&2
    printf '!!! Wyłącz po sprawdzeniu serwisu z przepustką (X-Maintenance-Bypass):\n' >&2
    printf '!!!            ssh %s "cd %s && %sscripts/maintenance.sh off"\n' "$TARGET" "$REMOTE_DIR" "$RSUDO" >&2
    printf '!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!\n' >&2
  fi
}
trap maintenance_exit EXIT

# Krok 0 (tylko konto z sudo): `sudo -n true` – bez NOPASSWD koniec tu, przed jakąkolwiek zmianą.
# Dla root@ nic nie robi i nic nie wypisuje.
remote_sudo_check

log "1/8 Docker na serwerze"
remote bash -s <<'REMOTE'
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
if ! command -v docker >/dev/null 2>&1; then
  apt-get update -qq
  # Pakiety Ubuntu (docker.io + docker-compose-v2): dostępne od razu dla każdego wydania, bez zależności od
  # tego, czy repozytorium Dockera zna już nazwę kodową systemu (26.04).
  apt-get install -y -qq ca-certificates curl ufw docker.io docker-compose-v2 >/dev/null
  systemctl enable --now docker
fi
docker --version && docker compose version
# Zapora: SSH, HTTP/HTTPS, port S3 dla presigned URL. Reszta (db, redis, clamav) nie jest publikowana.
if command -v ufw >/dev/null 2>&1; then
  ufw allow 22/tcp >/dev/null; ufw allow 80/tcp >/dev/null; ufw allow 443/tcp >/dev/null; ufw allow 9000/tcp >/dev/null
  ufw --force enable >/dev/null
  ufw status | head -8
fi
REMOTE

log "2/8 Kod: git archive HEAD -> $REMOTE_DIR"
# Blokada zmian serwisu publicznego (<REMOTE_DIR>/caddy/.lock – ta sama, którą biorą
# scripts/djcms_switch.sh, scripts/djcms_cutover.sh i scripts/proxy_config.sh), trzymana od tej
# chwili do końca wdrożenia: wdrożenie w trakcie przełączenia restartowałoby web/djcms w środku
# importu, składało konfigurację proxy z połowicznie zmienionego .env i ścigało się z `sed -i .env`.
# Kroki są osobnymi sesjami ssh, więc blokadę trzyma osobna sesja w tle (flock + `cat` czekający na
# koniec wejścia) – zamknięcie wejścia przy wyjściu z tego skryptu (także po błędzie albo zerwaniu
# połączenia) ją zwalnia. Kroki, które same biorą tę blokadę (proxy_config.sh), dostają
# OLIMPIADA_PROXY_LOCK=held. Czekanie do 2 min; dłużej = inny proces zmienia serwis – przerwanie,
# zanim cokolwiek zostanie skasowane. Bez flock na serwerze – bez blokady (z komunikatem).
# shellcheck disable=SC2016
# Sesja blokady kończy się WYŁĄCZNIE zamknięciem wejścia (także po nieudanym flock – `zajete`
# i czekanie), więc tablica PROXY_LOCK nie znika, zanim odczytamy odpowiedź.
coproc PROXY_LOCK { remote "mkdir -p '$REMOTE_DIR/caddy' && if command -v flock >/dev/null 2>&1; then flock -w 120 '$REMOTE_DIR/caddy/.lock' sh -c 'echo zablokowane; exec cat >/dev/null' || { echo zajete; exec cat >/dev/null; }; else echo bez-flock; exec cat >/dev/null; fi" 2>&1; }
LOCK_STATE=""
IFS= read -r -t 150 LOCK_STATE <&"${PROXY_LOCK[0]:-}" || true
case "$LOCK_STATE" in
  zablokowane) echo "blokada zmian serwisu ($REMOTE_DIR/caddy/.lock) – wzięta na czas wdrożenia" ;;
  bez-flock) echo "UWAGA: brak flock na serwerze – wdrożenie bez blokady zmian serwisu" ;;
  *) echo "BŁĄD: od 2 min serwis zmienia inny proces (djcms_cutover.sh, djcms_switch.sh albo drugie wdrożenie) – nic nie zostało zmienione, ponów później${LOCK_STATE:+ ($LOCK_STATE)}" >&2
     exit 1 ;;
esac
# `maintenance` (stan strony prac technicznych: flaga, komunikat, kopia strony) zostaje: montuje go
# działające proxy, a katalog skasowany i utworzony od nowa proxy widziałoby jako pusty (bez strony).
# `secrets` (token Dysku Google dla kopii poza serwerem, odświeżany przez rclone – scripts/lib/
# backup_offsite.sh) zostaje z tego samego powodu, co `.env`: nie ma go w repozytorium.
# `caddy` (konfiguracja proxy, scripts/proxy_config.sh) – jak `maintenance`: montuje go działające
# proxy, a katalog skasowany i utworzony od nowa widziałoby jako stary (OPERACJE § 23).
# `jitsi` (projekt Jitsi Meet, scripts/deploy_jitsi.sh) – tam leży jitsi/.env z JWT_APP_SECRET
# i hasłami JICOFO/JVB, którego nie ma w repozytorium: skasowany przy zwykłym wdrożeniu zostawiał
# działające kontenery Jitsi bez pliku, z którego da się nimi zarządzać (audyt 10.10.2026).
# `deploy-state` (migawka do wycofania i zapis ostatniego udanego wdrożenia, scripts/rollback.sh) –
# jak `.env`: stan serwera, nie kod; skasowany razem z kodem odebrałby wycofaniu wszystko, co wie.
# `livekit` (livekit.yaml, egress.yaml i profil seccomp – sekrety serwera webinarów, OPERACJE § 36.2,
# poza repozytorium): do 18.10.2026 brakowało go na tej liście, więc KAŻDE wdrożenie kasowało pliki,
# a działający kontener trzymał tylko skasowany i-węzeł – po pierwszym restarcie LiveKit nie wstał
# (montowanie nieistniejącego pliku, Docker tworzy w jego miejscu pusty katalog).
# `mail-dns*.txt` (rekordy DKIM z scripts/mail_add_domain.sh – jedyny zapis opublikowanych wartości,
# OPERACJE § 49.8) – z tego samego powodu.
remote "mkdir -p '$REMOTE_DIR' && find '$REMOTE_DIR' -mindepth 1 -maxdepth 1 ! -name .env ! -name 'e2e' ! -name maintenance ! -name secrets ! -name caddy ! -name jitsi ! -name deploy-state ! -name livekit ! -name 'mail-dns*.txt' -exec rm -rf {} +"
git archive --format=tar HEAD | remote "tar -x -C '$REMOTE_DIR'"

log "2a/8 Migawka do wycofania: obrazy działających kontenerów i zastosowane migracje"
# Teraz, a nie później: .env ma jeszcze APP_VERSION sprzed wdrożenia (krok 3/8 go zmienia), obraz
# poprzedniej wersji jeszcze działa (budowanie w 4/8 może mu odebrać tag), a migracje nowej wersji
# jeszcze nie ruszyły (entrypoint web w 4b). Skrypt jest już z NOWEGO kodu (krok 2/8). Nieudana
# migawka nie zatrzymuje wdrożenia – wyłącza tylko wycofanie automatyczne w kroku 5b/8.
remote "cd '$REMOTE_DIR' && bash scripts/rollback.sh snapshot </dev/null" \
  || echo "UWAGA: migawka nieudana – wycofanie automatyczne w tym wdrożeniu niemożliwe (wdrożenie idzie dalej)"

log "3/8 .env (tworzony tylko przy pierwszym wdrożeniu)"
remote env SITE_DOMAIN="${SITE_DOMAIN:-}" ACME_EMAIL="${ACME_EMAIL:-}" S3_PUBLIC_ADDRESS="${S3_PUBLIC_ADDRESS:-}" APP_VERSION="$APP_VERSION" REMOTE_DIR="$REMOTE_DIR" bash -s <<'REMOTE'
set -euo pipefail
cd "$REMOTE_DIR"
gen() { tr -dc 'A-Za-z0-9' </dev/urandom | head -c "$1"; }
if [ ! -f .env ]; then
  : "${SITE_DOMAIN:?SITE_DOMAIN wymagane przy pierwszym wdrożeniu}"
  : "${ACME_EMAIL:?ACME_EMAIL wymagane przy pierwszym wdrożeniu}"
  S3_ADDR="${S3_PUBLIC_ADDRESS:-$SITE_DOMAIN:9000}"
  cat > .env <<EOF
APP_VERSION=$APP_VERSION
SITE_DOMAIN=$SITE_DOMAIN
ACME_EMAIL=$ACME_EMAIL
S3_PUBLIC_ADDRESS=$S3_ADDR
MAX_UPLOAD_MB=25

DJANGO_SECRET_KEY=$(gen 64)
DJANGO_DEBUG=0
DJANGO_ALLOWED_HOSTS=$SITE_DOMAIN,www.$SITE_DOMAIN,web,127.0.0.1,localhost
DJANGO_CSRF_TRUSTED_ORIGINS=https://$SITE_DOMAIN,https://www.$SITE_DOMAIN
# WSGI + gthread (v0.31.0): concurrency = WEB_WORKERS × WEB_THREADS. Budżet połączeń Postgresa
# (max_connections=100, DB_CONN_MAX_AGE=60 – config/settings/base.py) przy 4×4: 16 z web + 2
# (worker) + 1 (beat) ≈ 19–20 z 100.
WEB_WORKERS=4
WEB_THREADS=4
CELERY_CONCURRENCY=2

POSTGRES_DB=olimpiada
POSTGRES_USER=olimpiada
POSTGRES_PASSWORD=$(gen 32)

# Hasło Redisa (cache + broker Celery) – docker-compose.yml wkleja je do REDIS_URL/CELERY_BROKER_URL
# bez kodowania, więc wyłącznie [A-Za-z0-9].
REDIS_PASSWORD=$(gen 32)

MINIO_ROOT_USER=minio-root
MINIO_ROOT_PASSWORD=$(gen 32)
S3_PRESIGNED_TTL_SECONDS=600
S3_PUBLIC_ENDPOINT_URL=https://$S3_ADDR
S3_PUBLIC_ACCESS_KEY=wagtail-media
S3_PUBLIC_SECRET_KEY=$(gen 32)
S3_PRIVATE_ACCESS_KEY=app-private
S3_PRIVATE_SECRET_KEY=$(gen 32)

# Zaufane proxy (X-Real-IP): bez wpisu – stałe adresy kontenera proxy z docker-compose.yml
# (172.30.1.250/32, 172.30.2.250/32). Wpis tylko, gdy przed Caddym stoi jeszcze jedno proxy.

# Poczta wychodząca: własny Postfix z usługi \`mail\` (send-only relay + DKIM), bez zewnętrznego
# dostawcy. Port 587 nie jest publikowany – relay widzi tylko sieć compose. Aby użyć dostawcy
# zewnętrznego, podmień na EMAIL_URL=smtp+tls://uzytkownik:haslo@host:587 (README § 4.1, wariant B).
EMAIL_URL=smtp://mail:587
DEFAULT_FROM_EMAIL=noreply@$SITE_DOMAIN
EMAIL_TIMEOUT=10
EOF
  chmod 600 .env
  # Znacznik dla kroku 6/7: seedy treści uruchamiają się same wyłącznie przy pierwszym wdrożeniu.
  touch .first-deploy
  echo ".env utworzony"
else
  sed -i "s/^APP_VERSION=.*/APP_VERSION=$APP_VERSION/" .env
  echo ".env istnieje – zachowany (zaktualizowano APP_VERSION)"
fi
REMOTE

if [ -n "${WEB_IMAGE:-}" ]; then
    log "4/8 Konfiguracja proxy (EXTRA_DOMAINS), obraz z rejestru ($WEB_IMAGE) i start samej bazy"
else
    log "4/8 Konfiguracja proxy (EXTRA_DOMAINS), build obrazu i start samej bazy"
fi
# Rozdzielenie dawnego kroku „build i start usług” na 4 / 4a / 4b bierze się z jednego faktu:
# migracje uruchamia entrypoint kontenera `web` (backend/entrypoint.sh), więc jedyne miejsce, w
# którym da się zrobić kopię bazy **sprzed** migracji, jest między startem `db` a startem `web`.
# Polecenie startujące komplet usług (krok 4b) zostaje co do znaku takie, jakie było.
[ "$MAINTENANCE" = "1" ] && MAINT_MAYBE_ON=2
# ssh skleja argumenty w JEDEN napis dla powłoki zdalnej – wartość ze spacją („Aktualizacja
# serwisu.”) rozpadłaby się tam na dwa słowa i `env` próbowałby uruchomić „serwisu.” jako program
# (tak padło pierwsze wdrożenie v0.37.0). Każda wartość idzie więc zacytowana przez printf %q.
printf -v REMOTE_ENV '%q ' \
  "REMOTE_DIR=$REMOTE_DIR" "WEB_IMAGE=${WEB_IMAGE:-}" "MAINTENANCE=$MAINTENANCE" \
  "MAINTENANCE_MESSAGE=${MAINTENANCE_MESSAGE:-Aktualizacja serwisu.}" \
  "MAINTENANCE_MINUTES=${MAINTENANCE_MINUTES:-10}" "OLIMPIADA_PROXY_LOCK=held"
# Zmienne dj. dokładane do polecenia **tylko wtedy, gdy są ustawione** – bez nich polecenie ssh
# jest znak w znak takie, jak przed DJ-01.
[ -n "${DJCMS_ENABLE:-}" ] && printf -v REMOTE_ENV '%s%q ' "$REMOTE_ENV" "DJCMS_ENABLE=$DJCMS_ENABLE"
[ -n "${DJCMS_IMAGE:-}" ] && printf -v REMOTE_ENV '%s%q ' "$REMOTE_ENV" "DJCMS_IMAGE=$DJCMS_IMAGE"
remote "env $REMOTE_ENV bash -s" <<'REMOTE'
set -euo pipefail
cd "$REMOTE_DIR"
# PostgreSQL 16 -> 18: docker-compose.yml stawia domyślnie 18 na NOWYM wolumenie `pg18_data`.
# Serwer, którego dane leżą jeszcze na 16 (`pg_data`), dostaje w .env przypięcie do 16 – inaczej
# `up -d db` niżej postawiłby pustą bazę 18, a entrypoint web zmigrowałby ją od zera. Pierwsza
# rzecz w tym kroku, przed jakimkolwiek innym `docker compose`: od tej chwili każde polecenie
# compose na serwerze (także ręczne, po przerwanym wdrożeniu) widzi bazę 16. Samo przejście
# (zrzut, odtworzenie, porównanie) to osobna czynność operatora: scripts/upgrade_postgres18.sh,
# docs/OPERACJE.md § 19. Na nowej instalacji i po przejściu – no-op.
bash scripts/upgrade_postgres18.sh --pin-if-needed
# Przepustka operatora przez stronę „Prace techniczne” (docs/OPERACJE.md § 20): tworzona raz, jak
# pozostałe sekrety; istniejącej wartości skrypt nie rusza. Proxy dostaje ją ze środowiska
# (docker-compose.yml), więc nowa wartość działa po odtworzeniu proxy w kroku 4b.
if ! grep -qE '^MAINTENANCE_BYPASS_TOKEN=.' .env; then
  sed -i '/^MAINTENANCE_BYPASS_TOKEN=$/d' .env
  {
    echo
    echo "# Przepustka operatora przez stronę „Prace techniczne” (nagłówek X-Maintenance-Bypass albo"
    echo "# https://<domena>/__maintenance/bypass?token=…). Wygenerowane przez scripts/deploy.sh."
    echo "MAINTENANCE_BYPASS_TOKEN=$(tr -dc 'A-Za-z0-9' </dev/urandom | head -c 40)"
  } >> .env
  chmod 600 .env
fi
# Hasło Redisa (audyt z 1.10.2026) – ten sam wzorzec: tworzone raz, istniejącej wartości skrypt nie
# rusza, pusta linijka (np. z kopii .env.example) jest zastępowana. Serwer, którego .env powstał
# wcześniej, dostaje je przy pierwszym wdrożeniu tej wersji; krok 4b odtwarza wtedy redis, web,
# worker i beat z nowym środowiskiem (Redis z `requirepass`, adresy z `:hasło@`). Wartość ręczną
# sprawdzamy od razu, a nie przy starcie: znak spoza [A-Za-z0-9] rozbiłby REDIS_URL w compose.
if ! grep -qE '^REDIS_PASSWORD=.' .env; then
  sed -i '/^REDIS_PASSWORD=$/d' .env
  {
    echo
    echo "# Hasło Redisa (cache i broker Celery; docker-compose.yml wkleja je do REDIS_URL bez kodowania,"
    echo "# więc wyłącznie [A-Za-z0-9]). Wygenerowane przez scripts/deploy.sh."
    echo "REDIS_PASSWORD=$(tr -dc 'A-Za-z0-9' </dev/urandom | head -c 32)"
  } >> .env
  chmod 600 .env
  echo "Redis: wygenerowano REDIS_PASSWORD (krok 4b odtworzy redis, web, worker i beat)"
fi
# Do zmiennej, a nie `| grep -q` (SIGPIPE pod pipefail – komentarz przy `docker compose ps` niżej).
# Odczyt jak w scripts/render_caddyfile.sh: ostatnie wystąpienie, bez cudzysłowów i CR (compose
# czyta .env tak samo).
REDIS_PW="$(sed -n 's/^REDIS_PASSWORD=//p' .env | tail -n 1 | tr -d '\r\042\047')"
case "$REDIS_PW" in
  *[!A-Za-z0-9]*) REDIS_PW_OK=0 ;;
  *) if [ "${#REDIS_PW}" -ge 16 ]; then REDIS_PW_OK=1; else REDIS_PW_OK=0; fi ;;
esac
unset REDIS_PW
[ "$REDIS_PW_OK" = 1 ] \
  || { echo "BŁĄD: REDIS_PASSWORD w .env – wyłącznie [A-Za-z0-9], co najmniej 16 znaków (trafia do REDIS_URL bez kodowania)"; exit 1; }
# Zaufane proxy (audyt bezpieczeństwa 10.10.2026, S20): .env z pierwszego wdrożenia ma dawną
# wartość domyślną – całe podsieci `edge` i `internal`, czyli „zaufanym proxy” był każdy kontener
# w nich (djcms, monitor, minio, clamav, poczta). Usuwamy WYŁĄCZNIE linijkę z dokładnie tą wartością:
# bez niej docker-compose.yml daje dwa stałe adresy proxy (/32). Wartość wpisaną ręcznie (inne
# proxy przed Caddym) zostawiamy. Krok 4b odtwarza wtedy web, worker i beat z nową listą.
if grep -qxE 'TRUSTED_PROXY_IPS=172\.30\.1\.0/24,172\.30\.2\.0/24' .env; then
  sed -i '/^TRUSTED_PROXY_IPS=172\.30\.1\.0\/24,172\.30\.2\.0\/24$/d' .env
  chmod 600 .env
  echo "TRUSTED_PROXY_IPS: dawne podsieci usunięte z .env – web ufa wyłącznie stałym adresom proxy"
fi
# Treść strony do katalogu stanu (<REMOTE_DIR>/maintenance/page), który krok 2/8 omija: działające
# proxy widzi nową wersję strony bez restartu (scripts/maintenance.sh, funkcja sync_page).
bash scripts/maintenance.sh sync
# Dwie zmienne wielokonkursowości dokładane do .env **tylko wtedy, gdy ich nie ma**. Istniejących
# wartości ten skrypt nie rusza (tak samo jak krok 3/8 nie rusza całego pliku), a serwer, na
# którym .env powstał przed wielokonkursowością, dostaje je przy pierwszym wdrożeniu po zmianie –
# bez ręcznej edycji pliku, której nikt by nie pamiętał.
if ! grep -qE '^EXTRA_DOMAINS=' .env; then
  {
    echo
    echo "# Domeny kolejnych konkursów, rozdzielone spacjami (docs/UNIWERSALNY-ETAP-1.md § 2.5)."
    echo "# Ta sama lista wchodzi do bloków Caddy'ego (scripts/render_caddyfile.sh), do"
    echo "# ALLOWED_HOSTS i do CSRF_TRUSTED_ORIGINS – wpisana w dwóch miejscach z trzech daje"
    echo "# albo 400 na każde żądanie, albo odmowę CSRF na każdym formularzu."
    echo "EXTRA_DOMAINS="
  } >> .env
  chmod 600 .env
fi
# Subdomeny platformy: przełącznik dokładany **zakomentowany**, więc domyślną odpowiedzią jest
# „wyłączone” i konfiguracja proxy zostaje taka, jaka była. Wpis istnieje po to, żeby operator
# znalazł przełącznik w swoim `.env`, a nie w dokumentacji (docs/OPERACJE.md § 6.5). Wzorzec
# `^#? *PLATFORM_SUBDOMAINS=` dopasowuje także wersję zakomentowaną – inaczej każde wdrożenie
# dopisywałoby ten sam akapit jeszcze raz.
if ! grep -qE '^#? *PLATFORM_SUBDOMAINS=' .env; then
  {
    echo
    echo "# Konkursy w subdomenach platformy: <slug>.<SITE_DOMAIN> zakładane z panelu koordynatora,"
    echo "# bez wdrożenia i bez wpisu w tym pliku (docs/OPERACJE.md § 6.5). Wymaga rekordu DNS"
    echo "# *.<SITE_DOMAIN> wskazującego ten serwer; certyfikat powstaje przy pierwszym wejściu,"
    echo "# a zgody na jego wystawienie udziela aplikacja (/internal/tls-allowed), więc limit"
    echo "# Let's Encrypt (50 certyfikatów na domenę tygodniowo) zużywają tylko istniejące konkursy."
    echo "# PLATFORM_SUBDOMAINS=1"
  } >> .env
  chmod 600 .env
fi
# Katalog konfiguracji proxy (OPERACJE § 23). Dawny wpis CADDYFILE_PATH (montaż pojedynczego pliku
# z deploy/, który krok 2/8 kasuje) wpisało to samo wdrożenie – znika razem ze swoim komentarzem,
# bo compose już go nie czyta. Wartość inną niż ta, którą wdrożenie wpisało, ustawił ktoś ręcznie
# (własny plik proxy) – nie wyrzucamy jej po cichu, tylko zatrzymujemy się z instrukcją.
if grep -qE '^CADDYFILE_PATH=' .env; then
  case "$(sed -n 's/^CADDYFILE_PATH=//p' .env | tail -n 1 | tr -d '\r\042\047')" in
    ./deploy/Caddyfile.generated|deploy/Caddyfile.generated) ;;
    *) echo "BŁĄD: CADDYFILE_PATH w .env wskazuje własny plik proxy – przenieś go do deploy/Caddyfile albo usuń tę linijkę (docs/OPERACJE.md § 23)"; exit 1 ;;
  esac
  sed -i -e '/^# Konfiguracja proxy montowana do kontenera: plik składany z deploy\/Caddyfile$/d' \
    -e '/^# i EXTRA_DOMAINS przez scripts\/render_caddyfile.sh (patrz docker-compose.yml)\.$/d' \
    -e '/^CADDYFILE_PATH=/d' .env
  chmod 600 .env
fi
if ! grep -qE '^CADDY_CONFIG_DIR=' .env; then
  {
    echo "# Konfiguracja proxy: katalog caddy/ (plik Caddyfile składany z deploy/Caddyfile i tego .env"
    echo "# przez scripts/proxy_config.sh) montowany do kontenera jako /etc/caddy – OPERACJE § 23."
    echo "CADDY_CONFIG_DIR=./caddy"
  } >> .env
  chmod 600 .env
fi
# --- Wersja porównawcza django CMS (dj.<domena>, docs/tasks/DJ-01.md § 8.10) ---------------------
# Cały blok działa wyłącznie przy DJCMS_ENABLED=1 w .env (albo DJCMS_ENABLE=1 z wdrożenia, które ten
# wpis dopisuje). Przy wyłączonym przełączniku nie zmienia w .env ani bajtu i nie woła dockera –
# żadnego „przygotowania na zapas”: .env serwera, na którym dj. nigdy nie włączono, ma zostać
# taki, jaki był (scripts/tests/deploy_djcms_test.sh porównuje go przed i po).
if [ "${DJCMS_ENABLE:-}" = "1" ]; then
  if grep -qE '^DJCMS_ENABLED=' .env; then
    sed -i 's/^DJCMS_ENABLED=.*/DJCMS_ENABLED=1/' .env
  else
    {
      echo
      echo "# Wersja porównawcza na django CMS pod dj.<SITE_DOMAIN> (docs/OPERACJE.md § 22). Wpisane"
      echo "# przez scripts/deploy.sh (DJCMS_ENABLE=1). Wyłączenie to więcej niż zmiana na 0 – § 22.6."
      echo "DJCMS_ENABLED=1"
    } >> .env
  fi
  chmod 600 .env
fi
# Odczyt jak w scripts/render_caddyfile.sh (ostatnie wystąpienie, bez cudzysłowów i CR). Wartość
# spoza listy nie jest tu błędem tylko dlatego, że zaraz niżej zatrzyma ją generator konfiguracji
# proxy – z komunikatem, zanim cokolwiek zostanie zbudowane.
DJCMS_FLAG="$(sed -n 's/^DJCMS_ENABLED=//p' .env | tail -n 1 | tr -d '\r\042\047[:space:]' | tr '[:upper:]' '[:lower:]')"
case "$DJCMS_FLAG" in 1|true|yes|on) DJCMS_ON=1 ;; *) DJCMS_ON=0 ;; esac
if [ "$DJCMS_ON" = "1" ]; then
  # Sekrety djcms – wzorzec MAINTENANCE_BYPASS_TOKEN: tworzone raz, istniejącej wartości skrypt
  # nie rusza (zmiana DJCMS_SECRET_KEY wylogowuje redaktorów, zmiana hasła bazy wymaga ponownego
  # scripts/djcms_db.sh – ten i tak biegnie niżej). Pusta linijka (np. z kopii .env.example) jest
  # zastępowana. Wyłącznie [A-Za-z0-9]: hasło trafia do DATABASE_URL w docker-compose.yml, gdzie
  # `@ : / # ? %` zmieniają znaczenie adresu (scripts/djcms_db.sh odmawia takiego hasła).
  djcms_secret() {  # djcms_secret <NAZWA> <długość> <opis do komentarza>
    if ! grep -qE "^$1=." .env; then
      sed -i "/^$1=\$/d" .env
      {
        echo
        echo "# $3 Wygenerowane przez scripts/deploy.sh (DJCMS_ENABLED=1)."
        echo "$1=$(tr -dc 'A-Za-z0-9' </dev/urandom | head -c "$2")"
      } >> .env
      chmod 600 .env
      echo "dj.: wygenerowano $1"
    fi
  }
  djcms_secret DJCMS_SECRET_KEY 64 "Klucz Django serwisu dj. (djcms) – osobny od DJANGO_SECRET_KEY."
  djcms_secret DJCMS_DB_PASSWORD 32 "Hasło roli Postgresa olimpiada_djcms (scripts/djcms_db.sh)."
  djcms_secret DJCMS_INTERNAL_TOKEN 48 "Token wewnętrznego API /internal/djcms/ (web i djcms; < 32 znaki = API wyłączone)."
  djcms_secret DJCMS_SSO_KEY 64 "Klucz tokenu SSO redaktorów z /cms/ do djcms (web i djcms; osobny od pozostałych sekretów)."
  # Wartości wpisane ręcznie sprawdzamy od razu, a nie dopiero przy starcie djcms: krótki token
  # nie daje błędu, tylko po cichu wyłączone API (dj. bez terminów i wyników), a hasło ze znakiem
  # spoza listy – rolę z jednym hasłem i adres bazy z innym.
  djv() { sed -n "s/^$1=//p" .env | tail -n 1 | tr -d '\r\042\047'; }
  printf '%s' "$(djv DJCMS_DB_PASSWORD)" | grep -Eq '^[A-Za-z0-9_-]{16,}$' \
    || { echo "BŁĄD: DJCMS_DB_PASSWORD w .env – wyłącznie [A-Za-z0-9_-], co najmniej 16 znaków"; exit 1; }
  DJ_TOKEN="$(djv DJCMS_INTERNAL_TOKEN)"
  [ "${#DJ_TOKEN}" -ge 32 ] \
    || { echo "BŁĄD: DJCMS_INTERNAL_TOKEN w .env krótszy niż 32 znaki – API dla dj. byłoby wyłączone"; exit 1; }
  unset DJ_TOKEN
  # Znacznik jednorazowego importu treści z Wagtaila (krok „dj.” na końcu wdrożenia): `pending`
  # przy pierwszym włączeniu, `done` po udanym imporcie. W .env, a nie jako plik w katalogu
  # wdrożenia, bo krok 2/8 kasuje wszystko poza .env – przerwane wdrożenie zgubiłoby znacznik.
  if ! grep -qE '^DJCMS_INITIAL_IMPORT=' .env; then
    {
      echo
      echo "# Pierwszy import treści Wagtaila do dj. (scripts/deploy.sh, import_cms_bundle --if-empty):"
      echo "# pending = przy najbliższym wdrożeniu, done = wykonany. Pełny ponowny import: OPERACJE § 22.4."
      echo "DJCMS_INITIAL_IMPORT=pending"
    } >> .env
    chmod 600 .env
  fi
  # Nakładka docker-compose.djcms.yml (montaż wolumenu `djcms_media` do proxy – pliki redaktorów
  # pod dj.<domena>/media/) i profil `djcms` – przez COMPOSE_FILE / COMPOSE_PROFILES w .env, bo
  # docker compose czyta je stamtąd sam. Dzięki temu KAŻDE polecenie compose'a na serwerze (to
  # wdrożenie, scripts/backup.sh, ręczne `docker compose up -d proxy` po awarii) widzi tę samą
  # konfigurację, a nie tylko te, które ktoś pamiętał wywołać z `-f … --profile djcms`. Przy
  # wyłączonym przełączniku obu linijek nie ma, więc `docker compose config` jest ten sam co
  # przed DJ-01 (scripts/tests/compose_profiles_test.sh). Wartości już ustawionej inaczej nie
  # przerabiamy sedem (cudzysłowy, własne nakładki operatora) – zatrzymujemy się z instrukcją.
  if ! grep -qE '^COMPOSE_FILE=' .env; then
    {
      echo
      echo "# Nakładka dj. (docs/OPERACJE.md § 22) – wpisane przez scripts/deploy.sh przy DJCMS_ENABLED=1."
      echo "COMPOSE_FILE=docker-compose.yml:docker-compose.djcms.yml"
    } >> .env
    chmod 600 .env
  else
    case "$(djv COMPOSE_FILE)" in
      *docker-compose.djcms.yml*) ;;
      *) echo "BŁĄD: COMPOSE_FILE w .env nie zawiera docker-compose.djcms.yml – dopisz „:docker-compose.djcms.yml” ręcznie"; exit 1 ;;
    esac
  fi
  if ! grep -qE '^COMPOSE_PROFILES=' .env; then
    echo "COMPOSE_PROFILES=djcms" >> .env
    chmod 600 .env
  else
    case ",$(djv COMPOSE_PROFILES | tr -d '[:space:]')," in
      *,djcms,*) ;;
      *) echo "BŁĄD: COMPOSE_PROFILES w .env nie zawiera profilu djcms – dopisz „,djcms” ręcznie"; exit 1 ;;
    esac
  fi
fi
# Generator chodzi przy każdym wdrożeniu, także gdy EXTRA_DOMAINS jest puste: deploy/Caddyfile
# mogło się zmienić razem z kodem. Przy pustej liście i wyłączonym PLATFORM_SUBDOMAINS wynik jest
# kopią deploy/Caddyfile co do bajtu (scripts/tests/render_caddyfile_test.sh).
#
# Obie zmienne generator czyta **sam**, z <REMOTE_DIR>/.env: skrypt wywołuje go z katalogu
# wdrożenia, więc jego `ROOT` to ten katalog. Dlatego PLATFORM_SUBDOMAINS trafia do konfiguracji
# proxy tą samą drogą co EXTRA_DOMAINS i wdrożenie nie musi nic przekazywać przez środowisko
# (ani nie da się przez pomyłkę nadpisać wartości z serwera zmienną z własnej powłoki).
#
# Nowy plik trafia do caddy/Caddyfile dopiero po `caddy validate` w działającym proxy; odrzucony
# zatrzymuje wdrożenie TUTAJ – przed budowaniem i przed stroną prac technicznych. Proxy ładuje go
# w kroku 4c/8 (po starcie usług, z których nowa konfiguracja może korzystać).
bash scripts/proxy_config.sh render </dev/null
# Źródło obrazu aplikacji: rejestr albo build na miejscu. Rozgałęzienie, a nie podmiana – bez
# WEB_IMAGE wykonuje się dokładnie to polecenie, które wykonywało się dotąd
# (docs/UNIWERSALNY-ETAP-2.md § 0.2 pkt 11 i § 1.7.2).
if [ -n "${WEB_IMAGE:-}" ]; then
  # Wpis w .env, bo compose czyta zmienne stamtąd: krok 4b i każde późniejsze `docker compose`
  # na serwerze (restart usługi, `up -d proxy`, praca ręczna w awarii) muszą widzieć ten sam
  # obraz. Bez wpisu compose wróciłby do wartości domyślnej, czyli do **budowania** obrazu
  # w pierwszym poleceniu `up`, o którym nikt by się nie dowiedział.
  if grep -qE '^WEB_IMAGE=' .env; then
    sed -i "s|^WEB_IMAGE=.*|WEB_IMAGE=$WEB_IMAGE|" .env
  else
    {
      echo
      echo "# Obraz aplikacji z rejestru zamiast budowanego na serwerze – wpisuje scripts/deploy.sh,"
      echo "# gdy wdrożenie dostanie WEB_IMAGE=… . Brak linijki WEB_IMAGE niżej znaczy: obraz budowany"
      echo "# na serwerze (skrypt kasuje ją sam przy wdrożeniu bez tej zmiennej)."
      echo "WEB_IMAGE=$WEB_IMAGE"
    } >> .env
  fi
  chmod 600 .env
  docker compose pull web
else
  # Powrót do budowania na serwerze musi też sprzątnąć po sobie: wpis z poprzedniego wdrożenia
  # z rejestru trzymałby stary obraz przy życiu mimo świeżego kodu w katalogu.
  if grep -qE '^WEB_IMAGE=' .env; then
    sed -i '/^WEB_IMAGE=/d' .env
  fi
  # APT_REFRESH: świeże łatki Debiana raz dziennie (Dockerfile – cache warstwy apt-get upgrade).
  APT_REFRESH="$(date -u +%F)" docker compose build --pull web
fi
if [ "$DJCMS_ON" = "1" ]; then
  # Obraz djcms – to samo rozgałęzienie co dla `web` wyżej: rejestr (DJCMS_IMAGE, zapamiętany
  # w .env dla kolejnych poleceń compose'a) albo build na serwerze (wpis z .env znika). Przed
  # stroną prac technicznych, jak build `web`: budowanie nie wymaga zatrzymania czegokolwiek.
  # `--profile djcms` jawnie, choć COMPOSE_PROFILES w .env już go włącza – polecenie ma działać
  # niezależnie od tego, co ktoś zrobił z tą linijką.
  if [ -n "${DJCMS_IMAGE:-}" ]; then
    if grep -qE '^DJCMS_IMAGE=' .env; then
      sed -i "s|^DJCMS_IMAGE=.*|DJCMS_IMAGE=$DJCMS_IMAGE|" .env
    else
      {
        echo "# Obraz djcms z rejestru zamiast budowanego na serwerze – wpisuje scripts/deploy.sh (DJCMS_IMAGE=…)."
        echo "DJCMS_IMAGE=$DJCMS_IMAGE"
      } >> .env
    fi
    chmod 600 .env
    docker compose --profile djcms pull djcms
  else
    if grep -qE '^DJCMS_IMAGE=' .env; then
      sed -i '/^DJCMS_IMAGE=/d' .env
    fi
    APT_REFRESH="$(date -u +%F)" docker compose --profile djcms build --pull djcms
  fi
fi
# Obraz webTEX (profil `latex`, OPERACJE § 55) – do 19.10.2026 wdrożenie go nie budowało ani nie
# uruchamiało, więc edytor zostawał na obrazie z ręcznego `up -d --build webtex` (v0.51.2 wciąż na
# v0.51.0). Przed stroną prac technicznych, jak build `web`. Bez `--pull`: baza
# `texlive/texlive:latest-full` to tag pływający na ~9 GB, więc świeży TeX Live = ręczne
# `docker compose build --pull webtex` (OPERACJE § 55.1), a wdrożenie przebudowuje z cache tylko
# warstwy edytora. WEBTEX_IMAGE w .env (obraz z rejestru) – pobranie zamiast budowania.
case ",$(sed -n 's/^COMPOSE_PROFILES=//p' .env | tail -n 1 | tr -d '\r\042\047[:space:]')," in
  *,latex,*)
    if grep -qE '^WEBTEX_IMAGE=.' .env; then
      docker compose --profile latex pull webtex
    else
      docker compose --profile latex build webtex
    fi ;;
esac
# Obrazy cudze (caddy, postgres, redis, minio, mc, clamav, postfix – wszystko bez `build:`; zestaw
# usług jak przy każdym `docker compose` tutaj, czyli z COMPOSE_FILE/COMPOSE_PROFILES z .env, więc
# z djcms, gdy jest włączony) – świeże przy każdym wdrożeniu (audyt z 1.10.2026). Bez tego `up -d`
# brał wyłącznie to, co już leżało na serwerze: tag pływający (`caddy:2.8`, `redis:7-alpine`,
# `clamav/clamav:1.4`, `postgres:18-alpine`) zostawał na łatce z dnia pierwszej instalacji, a poprawki
# bezpieczeństwa wydane pod tym samym tagiem nie docierały nigdy. Obraz, który się zmienił, krok 4b
# odtwarza (`up -d`), obraz bazy – już `up -d db` niżej (restart Postgresa na kilka sekund).
# `--ignore-buildable`: web/worker/beat/djcms budujemy albo pobieramy wyżej (WEB_IMAGE/DJCMS_IMAGE).
# Przed stroną prac technicznych, jak build: pobieranie nie wymaga zatrzymania czegokolwiek.
# Rejestr niedostępny (awaria Docker Hub, limit pobrań) NIE zatrzymuje wdrożenia: obrazy z poprzedniego
# pobrania leżą na serwerze i usługi wstaną na nich, jak wstawały dotąd – ostrzeżenie w logu.
#
# Jedno polecenie dla wszystkich usług jest drogą szybką, ale `docker compose pull` przerywa CAŁE
# pobieranie, gdy rejestr odmówi jednego obrazu (wdrożenie v0.38.3, 2.10.2026: `minio/minio` nie jest
# już do pobrania z Docker Hub – „repository does not exist” – i przez to nie odświeżył się żaden
# z pozostałych). Po błędzie próbujemy więc każdej usługi osobno: odmowa dla jednej nie zabiera
# poprawek pozostałym, a ostrzeżenie mówi, której usługi dotyczy.
if ! docker compose pull --ignore-buildable --quiet; then
  PULL_FAILED=""
  PULL_SERVICES="$(docker compose config --services 2>/dev/null || true)"
  for pull_service in $PULL_SERVICES; do
    docker compose pull --ignore-buildable --quiet "$pull_service" >/dev/null 2>&1 \
      || PULL_FAILED="$PULL_FAILED $pull_service"
  done
  if [ -z "$PULL_SERVICES" ] || [ -n "$PULL_FAILED" ]; then
    echo "UWAGA: nie udało się pobrać obrazów cudzych usług${PULL_FAILED:+ (${PULL_FAILED# })} – wdrożenie idzie dalej"
    echo "       na obrazach, które są już na serwerze. Pozostałe usługi pobrano osobno."
    echo "       Ponów później: docker compose pull --ignore-buildable <usługa> && docker compose up -d"
  fi
fi
if [ "${MAINTENANCE:-0}" = "1" ]; then
  # --maintenance: strona włączona, zanim cokolwiek z aplikacji zostanie zatrzymane, i PRZED kopią
  # z kroku 4a – kopia ma odpowiadać stanowi, którego nikt już nie zmieni (OPERACJE § 20.3).
  # Proxy, które nie widzi flagi (sprzed tej funkcji), kończy się tu kodem 2 – nic nie jest jeszcze
  # zatrzymane, wystarczy wdrożyć raz bez --maintenance.
  bash scripts/maintenance.sh on --message "$MAINTENANCE_MESSAGE" --in "$MAINTENANCE_MINUTES"
  date +%s.%N > maintenance/.deploy-maintenance-on
  docker compose stop web worker beat
  # djcms też: jego połączenia z bazą (healthcheck co 15 s) zatrzymałyby kontrolę „zero klientów”
  # niżej, a kopia bazy djcms z kroku 4a ma powstać przed migracjami jego entrypointu (4b).
  # `dj.` nie ma strony prac technicznych – na czas przerwy odpowiada błędem proxy.
  if [ "$DJCMS_ON" = "1" ]; then docker compose stop djcms; fi
fi
docker compose up -d db
# Stan usług do zmiennej, a nie `docker compose ps | grep -q`: grep kończy czytanie po pierwszym
# trafieniu, a `docker` piszący dalej (i atrapa w scripts/tests/deploy_djcms_test.sh – bash pisze
# linijka po linijce) dostaje SIGPIPE; pod `pipefail` potok jest wtedy fałszywy mimo trafienia –
# pętla robi zbędny obrót (dodatkowe `ps`), a kontrola twarda niżej przerywa wdrożenie.
for _ in $(seq 1 30); do
  PS_OUT="$(docker compose ps --format '{{.Service}}={{.Health}}')" || PS_OUT=""
  grep -q 'db=healthy' <<<"$PS_OUT" && break
  sleep 2
done
# Twardo: bez działającej bazy nie ma kopii z kroku 4a, a bez kopii nie wolno migrować.
PS_OUT="$(docker compose ps --format '{{.Service}}={{.Health}}')"
grep -q 'db=healthy' <<<"$PS_OUT"
if [ "$DJCMS_ON" = "1" ]; then
  # Rola i baza `olimpiada_djcms` (idempotentnie; hasło z .env ustawiane przy każdym przebiegu).
  # Przed kontrolą klientów przy --maintenance: psql skryptu kończy się, zanim ona zacznie liczyć.
  # </dev/null: skrypt nie może czytać stdin, bo to strumień tego skryptu.
  bash scripts/djcms_db.sh </dev/null
fi
if [ "${MAINTENANCE:-0}" = "1" ]; then
  # Aplikacja stoi – w bazie nie może zostać żaden klient. 30 s na rozejście się połączeń, potem
  # rozłączenie maruderów i ostatnia kontrola; ktoś, kto wciąż pisze, zatrzymuje wdrożenie.
  PG_USER="$(sed -n 's/^POSTGRES_USER=//p' .env | tail -n 1)"
  PG_DB="$(sed -n 's/^POSTGRES_DB=//p' .env | tail -n 1)"
  q() { docker compose exec -T db psql -X -U "$PG_USER" -d "$PG_DB" -Atc "$1" </dev/null | tr -d '\r'; }
  CLIENTS="SELECT count(*) FROM pg_stat_activity WHERE datname IS NOT NULL AND pid <> pg_backend_pid() AND backend_type = 'client backend'"
  n="?"
  for _ in $(seq 1 30); do n="$(q "$CLIENTS")"; [ "$n" = "0" ] && break; sleep 1; done
  if [ "$n" != "0" ]; then
    echo "UWAGA: po 30 s wciąż $n klient(ów) bazy – rozłączam"
    q "SELECT count(pg_terminate_backend(pid)) FROM pg_stat_activity WHERE datname IS NOT NULL AND pid <> pg_backend_pid() AND backend_type = 'client backend'" >/dev/null
    sleep 3
    n="$(q "$CLIENTS")"
    [ "$n" = "0" ] || { echo "BŁĄD: do bazy wciąż ktoś się łączy ($n) – przerywam przed kopią i migracjami"; exit 1; }
  fi
  echo "aplikacja zatrzymana, w bazie zero klientów – strona prac technicznych włączona"
fi
REMOTE
# Krok 4/8 zakończony: przy --maintenance strona jest na pewno włączona.
[ "$MAINTENANCE" = "1" ] && MAINT_MAYBE_ON=1

# Czy dj. (django CMS) jest włączone – odczyt <REMOTE_DIR>/.env po kroku 4/8 (DJCMS_ENABLE=1 już
# dopisał tam wpis, a wartość spoza listy zatrzymała generator Caddy'ego). Jedno odczytanie,
# bez dockera; od niego zależą dalsze kroki, a przy wyłączonym przełączniku każde z ich poleceń
# jest znak w znak takie jak przed DJ-01 (scripts/tests/deploy_djcms_test.sh).
# Przypisanie, a nie `case "$(…)"`: nieudane ssh zatrzymuje wtedy wdrożenie (set -e), zamiast
# po cichu dać „wyłączone” na serwerze, na którym dj. działa.
DJCMS_FLAG="$(remote "sed -n 's/^DJCMS_ENABLED=//p' '$REMOTE_DIR/.env' | tail -n 1" | tr -d '\r\042\047[:space:]' | tr '[:upper:]' '[:lower:]')"
DJCMS_ON=0
case "$DJCMS_FLAG" in 1|true|yes|on) DJCMS_ON=1 ;; esac
# To samo dla edytora webTEX: profil `latex` w COMPOSE_PROFILES (krok 4/8 zbudował już jego obraz).
# Od niego zależy start w 4b i porządki obrazów; bez profilu polecenia są takie jak przed tą zmianą.
LATEX_PROFILES="$(remote "sed -n 's/^COMPOSE_PROFILES=//p' '$REMOTE_DIR/.env' | tail -n 1" | tr -d '\r\042\047[:space:]')"
LATEX_ON=0
case ",$LATEX_PROFILES," in *,latex,*) LATEX_ON=1 ;; esac

log "4a/8 Kopia bazy przed migracjami (pg_dump -Fc)"
# Format `custom` (-Fc), a nie zwykły SQL: pozwala odtworzyć wybraną tabelę zamiast całej bazy,
# co przy pomyłce w migracji jest różnicą między dziesięcioma minutami a wieczorem. Kopia jest
# **warunkiem** wdrożenia (`set -e` + sprawdzenie rozmiaru): niepowodzenie zatrzymuje skrypt,
# zanim entrypoint `web` wykona `migrate` (docs/UNIWERSALNY-ETAP-1.md § 0.2).
remote env REMOTE_DIR="$REMOTE_DIR" APP_VERSION="$APP_VERSION" BACKUP_DIR="${BACKUP_DIR:-/opt/olimpiada-backups}" MAINTENANCE="$MAINTENANCE" bash -s <<'REMOTE'
set -euo pipefail
cd "$REMOTE_DIR"
PG_USER="$(grep -E '^POSTGRES_USER=' .env | cut -d= -f2-)"
PG_DB="$(grep -E '^POSTGRES_DB=' .env | cut -d= -f2-)"
mkdir -p "$BACKUP_DIR"
chmod 700 "$BACKUP_DIR"
# Znacznik: czas i wydanie. Czas, bo w jednym dniu bywa kilka wdrożeń tego samego tagu; wydanie,
# bo przy odtwarzaniu pytanie brzmi „sprzed której wersji”, a nie „z której godziny”.
STAMP="$(date +%Y%m%d-%H%M%S)-$(printf '%s' "$APP_VERSION" | tr -cs 'A-Za-z0-9._-' '-')"
DUMP="$BACKUP_DIR/pre-deploy-$STAMP.dump"
if [ "${MAINTENANCE:-0}" = "1" ]; then
  # Warunki kopii przy --maintenance – każdy niespełniony zatrzymuje wdrożenie przed migracjami:
  # strona włączona (host i proxy), aplikacja zatrzymana, zero klientów bazy, czas > włączenia strony.
  [ -f maintenance/on ] && [ -f maintenance/.deploy-maintenance-on ] \
    || { echo "BŁĄD: strona prac technicznych nie jest włączona – kopii przed migracjami nie robię"; exit 1; }
  docker compose exec -T proxy test -f /srv/maintenance/on </dev/null \
    || { echo "BŁĄD: proxy nie widzi flagi prac technicznych – przerywam"; exit 1; }
  running="$(docker compose ps --status running --services | grep -xE 'web|worker|beat' | tr '\n' ' ' || true)"
  [ -z "$running" ] || { echo "BŁĄD: działa jeszcze: $running– kopia wyłącznie przy zatrzymanej aplikacji"; exit 1; }
  n="$(docker compose exec -T db psql -X -U "$PG_USER" -d "$PG_DB" -Atc "SELECT count(*) FROM pg_stat_activity WHERE datname IS NOT NULL AND pid <> pg_backend_pid() AND backend_type = 'client backend'" </dev/null | tr -d '\r')"
  [ "$n" = "0" ] || { echo "BŁĄD: w bazie są klienci ($n) – przerywam"; exit 1; }
  MAINT_ON_AT="$(cat maintenance/.deploy-maintenance-on)"
  DUMP_START="$(date +%s.%N)"
  awk -v a="$DUMP_START" -v b="$MAINT_ON_AT" 'BEGIN { exit !(a + 0 > b + 0) }' \
    || { echo "BŁĄD: znacznik kopii nie jest późniejszy niż włączenie strony"; exit 1; }
  echo "kopia zaczęta $(awk -v a="$DUMP_START" -v b="$MAINT_ON_AT" 'BEGIN { printf "%.1f", a - b }') s po włączeniu strony prac technicznych (aplikacja zatrzymana, zero klientów)"
fi
# </dev/null: `exec` nie może czytać stdin, bo to strumień tego skryptu.
docker compose exec -T db pg_dump -U "$PG_USER" -d "$PG_DB" -Fc > "$DUMP" </dev/null
chmod 600 "$DUMP"
[ -s "$DUMP" ] || { echo "Kopia przed migracjami jest pusta – przerywam wdrożenie."; exit 1; }
ls -lh "$DUMP"
if [ "${MAINTENANCE:-0}" = "1" ]; then
  # Suma obok kopii: przy odtwarzaniu po nieudanej migracji wiadomo, że to ten plik (sha256sum -c).
  ( cd "$BACKUP_DIR" && sha256sum "$(basename "$DUMP")" > "$(basename "$DUMP").sha256" )
  echo "sha256 $(cut -c1-64 "$DUMP.sha256")"
fi
# Zostaje dziesięć ostatnich kopii przedwdrożeniowych. Bez tego katalog rośnie o pełny zrzut bazy
# przy każdym wdrożeniu i po pół roku to on wywoła awarię, przed którą miał chronić. Kopie
# nocne (scripts/backup.sh) są osobnym zestawem plików i ten limit ich nie dotyczy.
ls -1t "$BACKUP_DIR"/pre-deploy-*.dump 2>/dev/null | tail -n +11 | xargs -r rm -f
for sum in "$BACKUP_DIR"/pre-deploy-*.dump.sha256; do
  [ -e "$sum" ] && [ ! -e "${sum%.sha256}" ] && rm -f "$sum"
done
true
echo "Odtworzenie: docker compose exec -T db pg_restore -U $PG_USER -d $PG_DB --clean --if-exists < $DUMP"
REMOTE

if [ "$DJCMS_ON" = "1" ]; then
  # Kopia bazy djcms przed migracjami (entrypoint `djcms` wykonuje je w 4b) – osobne wywołanie,
  # żeby skrypt kopii bazy głównej wyżej został taki, jaki był. Ten sam format, katalog i limit
  # dziesięciu plików; osobny prefiks, więc limity obu zestawów się nie mieszają. Przy
  # --maintenance djcms stoi od kroku 4/8, więc kopia odpowiada stanowi sprzed wdrożenia.
  log "4a/8 dj.: kopia bazy olimpiada_djcms przed migracjami"
  remote env REMOTE_DIR="$REMOTE_DIR" APP_VERSION="$APP_VERSION" BACKUP_DIR="${BACKUP_DIR:-/opt/olimpiada-backups}" bash -s <<'REMOTE'
set -euo pipefail
cd "$REMOTE_DIR"
PG_USER="$(grep -E '^POSTGRES_USER=' .env | cut -d= -f2-)"
PG_DB="$(grep -E '^POSTGRES_DB=' .env | cut -d= -f2-)"
exists="$(docker compose exec -T db psql -X -U "$PG_USER" -d "$PG_DB" -Atc "SELECT 1 FROM pg_database WHERE datname = 'olimpiada_djcms'" </dev/null | tr -d '\r')"
if [ "$exists" != "1" ]; then
  echo "baza olimpiada_djcms nie istnieje – nie ma czego kopiować"
  exit 0
fi
STAMP="$(date +%Y%m%d-%H%M%S)-$(printf '%s' "$APP_VERSION" | tr -cs 'A-Za-z0-9._-' '-')"
DUMP="$BACKUP_DIR/djcms-db-pre-$STAMP.dump"
docker compose exec -T db pg_dump -U "$PG_USER" -d olimpiada_djcms -Fc > "$DUMP" </dev/null
chmod 600 "$DUMP"
[ -s "$DUMP" ] || { echo "Kopia bazy djcms przed migracjami jest pusta – przerywam wdrożenie."; exit 1; }
ls -lh "$DUMP"
ls -1t "$BACKUP_DIR"/djcms-db-pre-*.dump 2>/dev/null | tail -n +11 | xargs -r rm -f
echo "Odtworzenie: docker compose exec -T db pg_restore -U $PG_USER -d olimpiada_djcms --clean --if-exists < $DUMP"
REMOTE
fi

log "4b/8 Start usług (migracje wykonuje entrypoint kontenera web)"
# Przy DJCMS_ENABLED=1 lista dostaje `djcms` na końcu; bez niego polecenie jest znak w znak dzisiejsze.
DJCMS_SVC=""
[ "$DJCMS_ON" = "1" ] && DJCMS_SVC=" djcms"
# webTEX na końcu listy, z profilem `latex`. Nic od niego nie zależy (`service_healthy`), więc edytor,
# który nie wstaje, nie psuje `up -d` i nie wyzwala wycofania aplikacji – widać go w kroku 5/8 jako
# ostrzeżenie i w `docker compose ps webtex`.
LATEX_SVC=""
[ "$LATEX_ON" = "1" ] && LATEX_SVC=" webtex"
NEW_STARTED=1
# Najczęstsze złe wydanie – nowy web, który nie wstaje (błąd importu, migracja, crash-loop) – kończy
# TO polecenie błędem: proxy zależy od `web: service_healthy`, więc compose zwraca kod ≠ 0. Pod
# `set -e` wdrożenie urwałoby się tutaj, przed kontrolą dymną i decyzją o wycofaniu – a to dokładnie
# przypadek, dla którego wycofanie istnieje. Kod zapamiętujemy: kroki 4c–5a (proxy, czekanie,
# strona prac technicznych) są wtedy pomijane, a 5b/8 idzie prosto do kontroli i `rollback.sh auto`
# (który wycofa wyłącznie wtedy, gdy nie przybyły migracje) – niezależnie od DEPLOY_SMOKE.
UP_RC=0
remote "cd '$REMOTE_DIR' && docker compose up -d --remove-orphans db redis minio minio-init clamav mail web worker beat proxy$DJCMS_SVC$LATEX_SVC" || UP_RC=$?
if [ "$UP_RC" -ne 0 ]; then
  printf '\n!!! docker compose up -d zakończył się kodem %s (zwykle: nowy web nie staje się healthy –\n' "$UP_RC" >&2
  printf '!!! docker compose logs web). Pomijam kroki 4c–5a; kontrola dymna i decyzja o wycofaniu (5b/8).\n' >&2
fi

if [ "$UP_RC" = 0 ]; then
log "4c/8 Konfiguracja proxy: caddy reload"
# `up -d` wyżej odtwarza proxy wyłącznie przy zmianie jego konfiguracji compose'a (obraz, montaże,
# środowisko) – zmiana samej treści caddy/Caddyfile z kroku 4/8 do działającego Caddy'ego nie
# dochodzi bez przeładowania. `caddy reload` podmienia konfigurację bez restartu kontenera i bez
# zrywania połączeń (niezmieniona = no-op). Proxy, które nie działa albo widzi inną treść (montaż
# sprzed CADDY_CONFIG_DIR), skrypt odtwarza. Po starcie usług, a nie w kroku 4/8: nowe trasy mogą
# prowadzić do usług, które dopiero wstały. Przy --maintenance: przed kontrolą z przepustką (5a),
# więc ta sprawdza serwis już przez nową konfigurację; błąd zostawia stronę włączoną (pułapka EXIT).
# Nowa konfiguracja odrzucona przez reload albo niewstające po odtworzeniu proxy: caddy/Caddyfile
# wraca do poprzedniej treści (caddy/Caddyfile.prev), proxy działa na niej, wdrożenie – kod 1.
remote "cd '$REMOTE_DIR' && OLIMPIADA_PROXY_LOCK=held bash scripts/proxy_config.sh apply </dev/null"

log "5/8 Oczekiwanie na healthy"
# Przy DJCMS_ENABLED=1 warunek dostaje trzeci człon (djcms=healthy); bez niego tekst skryptu jest
# znak w znak dzisiejszy. Pojedyncze cudzysłowy: `$s` ma się rozwinąć na serwerze, nie tutaj.
DJCMS_WAIT=""
# shellcheck disable=SC2016
[ "$DJCMS_ON" = "1" ] && DJCMS_WAIT=' && echo "$s" | grep -q '\''djcms=healthy'\'''
remote bash -s <<REMOTE
set -euo pipefail
cd '$REMOTE_DIR'
for i in \$(seq 1 60); do
  s=\$(docker compose ps --format '{{.Service}}={{.Health}}' | tr '\n' ' ')
  echo "\$s" | grep -q 'web=healthy' && echo "\$s" | grep -q 'proxy=healthy'$DJCMS_WAIT && { echo "\$s"; break; }
  sleep 5
done
REMOTE
# webTEX poza warunkiem wyżej: edytor, który nie wstaje, nie zatrzymuje wdrożenia aplikacji ani jej
# kontroli dymnej – tylko ostrzeżenie (healthcheck co 30 s, więc domyślnie do 18 × 5 s = 90 s czekania;
# WEBTEX_WAIT_TRIES – liczba prób, test skraca ją do jednej).
if [ "$LATEX_ON" = "1" ]; then
  WEBTEX_WAIT_TRIES="${WEBTEX_WAIT_TRIES:-18}"
  remote "cd '$REMOTE_DIR' && for i in \$(seq 1 $WEBTEX_WAIT_TRIES); do docker compose ps --format '{{.Service}}={{.Health}}' webtex | grep -qx 'webtex=healthy' && { echo 'webtex: healthy'; exit 0; }; sleep 5; done; echo 'UWAGA: webtex nie jest healthy po $((WEBTEX_WAIT_TRIES * 5)) s – edytor LaTeX może nie działać (docker compose logs webtex)'" || true
fi

if [ "$MAINTENANCE" = "1" ]; then
  log "5a/8 Kontrola z przepustką operatora i wyłączenie strony „Prace techniczne”"
  # Strona schodzi dopiero, gdy web jest healthy, a /healthz/ PRZEZ PROXY (z przepustką, bo strona
  # wciąż wisi) odpowiada 200 – czyli wtedy, gdy uczestnik po jej zdjęciu zobaczy działający serwis.
  # Niepowodzenie zostawia stronę włączoną (komunikat pułapki EXIT).
  remote env REMOTE_DIR="$REMOTE_DIR" bash -s <<'REMOTE'
set -euo pipefail
cd "$REMOTE_DIR"
# Do zmiennej, nie `| grep -q` (SIGPIPE pod pipefail – komentarz w kroku 4/8).
PS_OUT="$(docker compose ps --format '{{.Service}}={{.Health}}' || true)"
grep -qx 'web=healthy' <<<"$PS_OUT" \
  || { echo "BŁĄD: web nie jest healthy – strona prac technicznych zostaje włączona (docker compose logs web)"; exit 1; }
DOMAIN="$(sed -n 's/^SITE_DOMAIN=//p' .env | tail -n 1 | tr -d '\r\042\047')"
TOKEN="$(sed -n 's/^MAINTENANCE_BYPASS_TOKEN=//p' .env | tail -n 1 | tr -d '\r\042\047')"
ok=0
for _ in $(seq 1 12); do
  # Przepustka konfiguracją curla na stdin (`-K -`), nie w argumentach – te widzi `ps` każdego konta.
  code="$(printf 'header = "X-Maintenance-Bypass: %s"\n' "$TOKEN" | curl -s -o /dev/null -w '%{http_code}' --max-time 10 -K - "https://$DOMAIN/healthz/" || true)"
  [ "$code" = "200" ] && { ok=1; break; }
  sleep 5
done
echo "https://$DOMAIN/healthz/ z przepustką operatora: ${code:-?}"
[ "$ok" = "1" ] || { echo "BŁĄD: serwis przez proxy nie odpowiada 200 – strona prac technicznych zostaje włączona"; exit 1; }
bash scripts/maintenance.sh off
rm -f maintenance/.deploy-maintenance-on
REMOTE
  MAINT_MAYBE_ON=0
fi
fi  # UP_RC = 0 (kroki 4c–5a)

log "5b/8 Bufor całych stron gościa: page_cache_clear"
# Nowa wersja wstała, a jej entrypoint zrobił `collectstatic --clear` – pliki statyczne poprzedniej
# wersji zniknęły. Strony z bufora (OPERACJE § 13, do 120 s) odsyłałyby do nich (strona bez stylów
# i skryptów), więc bufor wszystkich konkursów gaśnie TERAZ, przed kontrolą dymną. Niepowodzenie nie
# zatrzymuje wdrożenia: klucz bufora i tak zawiera wydanie (APP_VERSION, OPS-04), więc HTML
# poprzedniej wersji nie trafi do nikogo – to jest tylko sprzątanie zawczasu.
remote "cd '$REMOTE_DIR' && docker compose exec -T web python manage.py page_cache_clear </dev/null" \
  || echo "UWAGA: page_cache_clear nieudane – bufor stron wygaśnie sam (klucz zawiera wydanie)"

if [ "$DEPLOY_SMOKE" = "0" ] && [ "$UP_RC" = 0 ]; then
  log "5b/8 Kontrola dymna – POMINIĘTA (DEPLOY_SMOKE=0)"
  NEW_STARTED=2
else
  log "5b/8 Kontrola dymna (scripts/smoke.sh) – po porażce decyzja o wycofaniu (scripts/rollback.sh)"
  # Na serwerze, przez jego proxy (curl --resolve <host>:443:127.0.0.1): wynik nie zależy od DNS,
  # od sieci operatora ani od pośredniczącego proxy firmowego, które na laptopie podmienia
  # certyfikaty – fałszywa porażka oznaczałaby tu wycofanie dobrej wersji. Po kroku 5a, więc przy
  # --maintenance strona jest już wyłączona; przepustkę i tak dostaje (gdyby wisiała z innego powodu).
  # Przed seedami (krok 6): wersja, która nie przechodzi kontroli, nie pisze już niczego do bazy.
  SMOKE_RC=0
  remote "cd '$REMOTE_DIR' && mkdir -p deploy-state && bash scripts/smoke.sh --server '$REMOTE_DIR' --expect-version $(printf '%q' "$APP_VERSION") --report deploy-state/last-smoke.txt </dev/null" || SMOKE_RC=$?
  # Nieudany start usług (4b) jest porażką także wtedy, gdy kontrola przypadkiem przeszła (np. stary
  # kontener web jeszcze odpowiada) – i nie podlega furtce DEPLOY_SMOKE=warn.
  RB_REASON=""
  if [ "$UP_RC" -ne 0 ]; then
    RB_REASON="docker compose up -d (krok 4b/8) zakończył się kodem $UP_RC – nowe kontenery nie wstały"
    [ "$SMOKE_RC" -ne 0 ] || SMOKE_RC=1
  fi
  if [ "$SMOKE_RC" -ne 0 ] && [ "$DEPLOY_SMOKE" = "warn" ] && [ "$UP_RC" = 0 ]; then
    printf '\n!!! Kontrola dymna wersji %s NIE przeszła (kod %s) – DEPLOY_SMOKE=warn: bez wycofania, wdrożenie idzie dalej.\n' "$APP_VERSION" "$SMOKE_RC" >&2
    printf '!!! Wycofanie ręczne: ssh %s "cd %s && %sbash scripts/rollback.sh run"\n' "$TARGET" "$REMOTE_DIR" "$RSUDO" >&2
  elif [ "$SMOKE_RC" -ne 0 ]; then
    RB_RC=0
    remote "cd '$REMOTE_DIR' && OLIMPIADA_PROXY_LOCK=held bash scripts/rollback.sh auto --failed-version $(printf '%q' "$APP_VERSION")${RB_REASON:+ --reason $(printf '%q' "$RB_REASON")} </dev/null" || RB_RC=$?
    NEW_STARTED=2
    case "$RB_RC" in
      10) printf '\nWdrożenie %s NIEUDANE i WYCOFANE do poprzednich obrazów (kontrola po wycofaniu przeszła).\n' "$APP_VERSION" >&2 ;;
      12) printf '\nWdrożenie %s NIEUDANE, wycofane – ale serwis NADAL nie przechodzi kontroli. Incydent: docs/OPERACJE.md § 7.\n' "$APP_VERSION" >&2 ;;
      11) printf '\nWdrożenie %s NIEUDANE i NIE wycofane (migracje albo brak migawki) – decyzja ręczna, docs/OPERACJE.md § 48.5.\n' "$APP_VERSION" >&2 ;;
      *) printf '\nWdrożenie %s NIEUDANE; scripts/rollback.sh auto zakończył się kodem %s – sprawdź stan: bash scripts/rollback.sh status\n' "$APP_VERSION" "$RB_RC" >&2 ;;
    esac
    exit 1
  fi
  # Zapis „ta wersja działa” – źródło PREV_GIT_COMMIT dla migawki następnego wdrożenia.
  GIT_COMMIT="$(git rev-parse HEAD 2>/dev/null || true)"
  remote "cd '$REMOTE_DIR' && bash scripts/rollback.sh record-success --git-commit $(printf '%q' "$GIT_COMMIT") </dev/null" \
    || echo "UWAGA: nie zapisano deploy-state/deployed.env (wycofanie działa i bez tego)"
  NEW_STARTED=2
fi

log "6/8 Seedy treści i konto koordynatora"
# Seedy treści (seed_cms, seed_regulamin, seed_legacy_content, seed_partners) są narzędziami
# importującymi: każdy przebieg nadpisuje strony CMS treścią z plików repozytorium. Po pierwszym
# wdrożeniu treść należy do redakcji (/cms/), a terminy etapów do koordynatora (panel), więc
# kolejne wdrożenia ich nie uruchamiają – chyba że jawnie: RUN_CONTENT_SEEDS=1.
# ``seed_edition_kwantowa`` bez ``--sync-dates`` tworzy wyłącznie brakujące etapy i nie rusza
# istniejących terminów, dlatego zostaje w każdym wdrożeniu.
#
# Dane konta koordynatora przez STANDARDOWE WEJŚCIE (pierwsze linijki skryptu), jak DJCMS_ADMIN_*
# w kroku dj. niżej – do 10.10.2026 szły w argumentach `env` po ssh, czyli hasło było widać w `ps`
# każdego konta na serwerze przez cały krok, a powłoka zdalna interpretowała je (znak `$`, spacja
# albo apostrof w haśle psuły polecenie). `printf %q` cytuje wartość dla powłoki zdalnej, a do
# `docker compose exec` idą jako `-e NAZWA` bez wartości (compose bierze ją ze środowiska).
{
  printf 'COORDINATOR_EMAIL=%q\n' "${COORDINATOR_EMAIL:-}"
  printf 'COORDINATOR_PASSWORD=%q\n' "${COORDINATOR_PASSWORD:-}"
  cat <<'REMOTE'
set -euo pipefail
export COORDINATOR_EMAIL COORDINATOR_PASSWORD
cd "$REMOTE_DIR"
# </dev/null: exec nie może czytać stdin, bo to strumień tego skryptu (inaczej połknąłby dalsze polecenia).
dc() { docker compose exec -T web "$@" </dev/null; }
# Dokumenty Wagtaila w prywatnym magazynie (migracja cms.0032 przepina pole na nowy storage; pliki
# przenosi to polecenie). Po `migrate` (entrypoint web, krok 4b) i przed seedami. Idempotentne:
# drugi przebieg nie ma czego przenosić. Najpierw plan w logu wdrożenia, potem właściwe przeniesienie
# – bez niego /documents/… odpowiada błędem po wdrożeniu. docs/OPERACJE.md (wdrożenie).
dc python manage.py migrate_documents_to_private --dry-run
dc python manage.py migrate_documents_to_private
# ``auto``: tylko przy pierwszym wdrożeniu (znacznik zostawia krok 3/7 przy tworzeniu .env).
if [ "$RUN_CONTENT_SEEDS" = "1" ] || { [ "$RUN_CONTENT_SEEDS" = "auto" ] && [ -f .first-deploy ]; }; then
  dc python manage.py seed_cms
  dc python manage.py seed_regulamin
  dc python manage.py seed_legacy_content
  dc python manage.py seed_partners          # po seed_legacy_content: dopisuje logotypy do /partnerzy/
  rm -f .first-deploy
else
  echo "seedy treści pominięte – strony CMS zostają takie, jak zredagowano na serwerze (RUN_CONTENT_SEEDS=1 wymusza)"
fi
EDITION_ARGS=""
[ "$MAKE_EDITION_CURRENT" = "1" ] && EDITION_ARGS="$EDITION_ARGS --make-current"
[ "$SYNC_STAGE_DATES" = "1" ] && EDITION_ARGS="$EDITION_ARGS --sync-dates"   # przestawia terminy istniejących etapów
dc python manage.py seed_edition_kwantowa $EDITION_ARGS
# Słownik szkół (SIO/RSPO) – dane referencyjne, nie treść redakcyjna, więc **poza** bramką
# .first-deploy: nikt go nie edytuje w panelu, a przebieg jest idempotentny (upsert po RSPO,
# szkoły spoza wykazu tylko wygasza). Bez tego wyszukiwarka w rejestracji nie ma czego pokazać.
dc python manage.py seed_schools
# Punkty miejscowości mapy uczestników (MAP-01, OSM/ODbL) – te same zasady, co słownik szkół wyżej:
# dane referencyjne z fixture'u, idempotentnie, przy każdym wdrożeniu (docs/OPERACJE.md § 58).
dc python manage.py seed_town_locations
if [ -n "$COORDINATOR_EMAIL" ] && [ -n "$COORDINATOR_PASSWORD" ]; then
  docker compose exec -T -e COORDINATOR_EMAIL -e COORDINATOR_PASSWORD web \
    python manage.py bootstrap_coordinator </dev/null
fi
docker compose ps --format 'table {{.Service}}\t{{.State}}\t{{.Health}}'
REMOTE
} | remote env MAKE_EDITION_CURRENT="${MAKE_EDITION_CURRENT:-0}" SYNC_STAGE_DATES="${SYNC_STAGE_DATES:-0}" RUN_CONTENT_SEEDS="${RUN_CONTENT_SEEDS:-auto}" REMOTE_DIR="$REMOTE_DIR" bash -s

log "6a/8 Nowy konkurs (tylko przy NEW_COMPETITION_SLUG)"
# Krok opcjonalny i domyślnie pusty. Bez NEW_COMPETITION_SLUG nie wykonuje ani jednego polecenia
# w kontenerze – wdrożenie Olimpiady Kwantowej wygląda dokładnie tak, jak wyglądało.
remote env REMOTE_DIR="$REMOTE_DIR" \
  NEW_COMPETITION_SLUG="${NEW_COMPETITION_SLUG:-}" \
  NEW_COMPETITION_NAME="${NEW_COMPETITION_NAME:-}" \
  NEW_COMPETITION_DOMAIN="${NEW_COMPETITION_DOMAIN:-}" \
  NEW_COMPETITION_TEMPLATE="${NEW_COMPETITION_TEMPLATE:-pusty}" \
  NEW_COMPETITION_ORGANIZER="${NEW_COMPETITION_ORGANIZER:-}" \
  NEW_COMPETITION_EDITION_LABEL="${NEW_COMPETITION_EDITION_LABEL:-}" \
  NEW_COMPETITION_COORDINATOR_EMAIL="${NEW_COMPETITION_COORDINATOR_EMAIL:-}" bash -s <<'REMOTE'
set -euo pipefail
cd "$REMOTE_DIR"
if [ -z "$NEW_COMPETITION_SLUG" ]; then
  echo "NEW_COMPETITION_SLUG nieustawione – żaden konkurs nie jest zakładany."
  exit 0
fi
: "${NEW_COMPETITION_NAME:?NEW_COMPETITION_NAME wymagane razem z NEW_COMPETITION_SLUG}"
: "${NEW_COMPETITION_DOMAIN:?NEW_COMPETITION_DOMAIN wymagane razem z NEW_COMPETITION_SLUG}"
# --skip-existing: wdrożenie musi dać się powtórzyć. Bez tej flagi drugi przebieg z tymi samymi
# zmiennymi kończyłby się błędem „konkurs już istnieje”, czyli czerwonym wdrożeniem za to, że
# poprzednie się udało. Uruchomiona bez flagi (ręcznie) komenda nadal odmawia duplikatu.
ARGS=(--slug "$NEW_COMPETITION_SLUG" --name "$NEW_COMPETITION_NAME"
      --domain "$NEW_COMPETITION_DOMAIN" --from-template "$NEW_COMPETITION_TEMPLATE"
      --skip-existing)
[ -n "$NEW_COMPETITION_ORGANIZER" ] && ARGS+=(--organizer "$NEW_COMPETITION_ORGANIZER")
# Oznaczenie edycji puste = bieżący rocznik szkolny liczony przez komendę; adres koordynatora
# pusty = konkurs bez roli nadanej z wdrożenia. Konto musi już istnieć – komenda kont nie zakłada.
[ -n "$NEW_COMPETITION_EDITION_LABEL" ] && ARGS+=(--edition-label "$NEW_COMPETITION_EDITION_LABEL")
[ -n "$NEW_COMPETITION_COORDINATOR_EMAIL" ] && ARGS+=(--coordinator-email "$NEW_COMPETITION_COORDINATOR_EMAIL")
docker compose exec -T web python manage.py create_competition "${ARGS[@]}" </dev/null
REMOTE

log "7/8 DNS dla poczty (SPF / DKIM / DMARC / PTR)"
# Klucz DKIM powstaje przy pierwszym starcie usługi `mail` i leży na wolumenie `mail_dkim`,
# więc te rekordy są stałe – dopóki wolumen istnieje, kolejne wdrożenia ich nie zmieniają.
remote env REMOTE_DIR="$REMOTE_DIR" DMARC_RUA="${DMARC_RUA:-contact@qaif.org}" MAIL_PUBLIC_IP="${MAIL_PUBLIC_IP:-}" bash -s <<'REMOTE'
set -euo pipefail
cd "$REMOTE_DIR"
DOMAIN="$(grep -E '^SITE_DOMAIN=' .env | cut -d= -f2-)"
SELECTOR="$(grep -E '^DKIM_SELECTOR=' .env | cut -d= -f2- || true)"; SELECTOR="${SELECTOR:-olimpiada}"
# Adres wyjściowy: pierwszy globalny IPv4 hosta (Docker NAT-uje ruch z kontenera właśnie na niego).
IP="${MAIL_PUBLIC_IP:-$(hostname -I | tr ' ' '\n' | grep -E '^[0-9]+\.' | grep -vE '^(127|10|172\.(1[6-9]|2[0-9]|3[01])|192\.168)\.' | head -1)}"

# opendkim-genkey zapisuje rekord w formacie strefy BIND: wartość rozbita na kilka fragmentów
# w cudzysłowach. Panele DNS chcą jednego ciągu – sklejamy fragmenty.
DKIM_RAW="$(docker compose exec -T mail cat "/etc/opendkim/keys/${DOMAIN}.txt" </dev/null 2>/dev/null || true)"
DKIM_VALUE="$(printf '%s' "$DKIM_RAW" | tr -d '\r\n\t' | grep -oE '"[^"]*"' | tr -d '"' | tr -d '\n' || true)"

# MAIL-01: klucze leżą na wolumenie `mail_dkim`, którego wdrożenie nie dotyka – ale wolumen
# odtworzony od zera (nowa maszyna, `down -v`) dostaje przy starcie `mail` NOWY klucz, a stary rekord
# w DNS-ie przestaje pasować bez żadnego błędu. Porównanie z poprzednim mail-dns.txt (domena główna)
# i z mail-dns-<domena>.txt (domeny dodane scripts/mail_add_domain.sh) mówi o tym głośno.
dkim_p() { tr -d ' \r\n\t' | grep -oE 'p=[A-Za-z0-9+/=]+' | head -n 1 | cut -c3- || true; }
NEW_P="$(printf '%s' "$DKIM_VALUE" | dkim_p)"
OLD_P="$( { grep -A1 '^2) DKIM' mail-dns.txt 2>/dev/null || true; } | dkim_p)"
if [ -n "$OLD_P" ] && [ -n "$NEW_P" ] && [ "$OLD_P" != "$NEW_P" ]; then
  echo "!!! UWAGA: klucz DKIM domeny ${DOMAIN} jest INNY niż w poprzednim mail-dns.txt (wolumen mail_dkim"
  echo "!!! odtworzony?). Zaktualizuj rekord ${SELECTOR}._domainkey.${DOMAIN} w DNS-ie – do tego czasu DKIM nie przechodzi."
fi
EXTRA_DOMAINS_MAIL=""
set -f
for extra in $(sed -n 's/^ALLOWED_SENDER_DOMAINS=//p' .env | tail -n 1 | tr -d '"\047\r' | tr ',' ' '); do
  [ "$extra" = "$DOMAIN" ] || [ "$extra" = "*" ] && continue
  EXTRA_DOMAINS_MAIL="$EXTRA_DOMAINS_MAIL $extra"
  # `|| true`: pipefail + set -e zakończyłyby krok na brakującym pliku albo kluczu – a to jest
  # właśnie stan, o którym ten fragment ma powiedzieć.
  KEY_P="$( { docker compose exec -T mail cat "/etc/opendkim/keys/${extra}.txt" </dev/null 2>/dev/null || true; } \
    | tr -d '\r\n\t' | { grep -oE '"[^"]*"' || true; } | tr -d '"' | dkim_p)"
  SAVED_P="$( { sed -n 's/^DKIM_P=//p' "mail-dns-${extra}.txt" 2>/dev/null || true; } | tr -d '\r' | head -n 1)"
  if [ -z "$KEY_P" ]; then
    echo "!!! UWAGA: brak klucza DKIM domeny ${extra} w usłudze mail – scripts/mail_add_domain.sh ${extra}"
  elif [ -z "$SAVED_P" ]; then
    echo "Domena nadawcy ${extra}: brak mail-dns-${extra}.txt – rekordy: scripts/mail_add_domain.sh --print ${extra}"
  elif [ "$KEY_P" != "$SAVED_P" ]; then
    echo "!!! UWAGA: klucz DKIM domeny ${extra} jest INNY niż w mail-dns-${extra}.txt (wolumen mail_dkim odtworzony?)."
    echo "!!! Rekordy od nowa: scripts/mail_add_domain.sh --print ${extra}, potem wklej DKIM i --check (OPERACJE § 49)."
  else
    echo "Domena nadawcy ${extra}: klucz DKIM bez zmian (mail-dns-${extra}.txt)."
  fi
done
set +f

{
  echo "# Rekordy DNS dla poczty wychodzącej – ${DOMAIN}"
  echo "# Wygenerowane przez scripts/deploy.sh, $(date -Iseconds). Dodaj je u operatora strefy."
  echo
  echo "1) SPF   – TXT, nazwa: ${DOMAIN} (rekord w korzeniu strefy, znak @)"
  echo "   v=spf1 ip4:${IP} -all"
  echo
  echo "2) DKIM  – TXT, nazwa: ${SELECTOR}._domainkey.${DOMAIN}"
  if [ -n "$DKIM_VALUE" ]; then
    echo "   ${DKIM_VALUE}"
  else
    echo "   (BRAK – usługa 'mail' nie działa albo klucz nie został jeszcze wygenerowany;"
    echo "    odczyt: docker compose exec mail cat /etc/opendkim/keys/${DOMAIN}.txt)"
  fi
  echo
  echo "3) DMARC – TXT, nazwa: _dmarc.${DOMAIN}"
  echo "   v=DMARC1; p=quarantine; rua=mailto:${DMARC_RUA}; adkim=r; aspf=r; fo=1"
  echo
  echo "4) A     – nazwa: mail.${DOMAIN}  ->  ${IP}"
  echo "   (nazwa z HELO/EHLO musi się rozwiązywać; wymagana przez część odbiorców)"
  echo
  echo "5) PTR (rDNS) – NIE w strefie domeny: ustawia się w panelu dostawcy serwera"
  echo "   ${IP}  ->  mail.${DOMAIN}"
  echo "   Bez tego Gmail i Outlook odrzucają pocztę niezależnie od SPF i DKIM."
  if [ -n "$EXTRA_DOMAINS_MAIL" ]; then
    echo
    echo "Dodatkowe domeny nadawców (ALLOWED_SENDER_DOMAINS):${EXTRA_DOMAINS_MAIL}"
    echo "   rekordy każdej: mail-dns-<domena>.txt (scripts/mail_add_domain.sh, docs/OPERACJE.md § 49)"
  fi
} > mail-dns.txt
chmod 600 mail-dns.txt
cat mail-dns.txt
echo
echo "Zapisano: ${REMOTE_DIR}/mail-dns.txt"
REMOTE

log "8/8 Kopie zapasowe: hasło, katalog i cron"
# Krok jest idempotentny w całości: hasło powstaje tylko raz (potem .env nie jest ruszany), a wpis
# crona jest za każdym razem **nadpisywany** tą samą treścią. Nadpisanie, a nie dopisanie: wpis
# dopisywany co wdrożenie dałby po pół roku kilkadziesiąt kopii tej samej kopii zapasowej naraz.
#
# Dlaczego cron hosta, a nie zadanie w Celery beat: kopia ma powstać także wtedy, gdy aplikacja
# nie działa – a to jest najczęstszy dzień, w którym się jej szuka. Poza tym skrypt woła
# `docker compose exec` i `docker run`, czyli potrzebuje dostępu do demona Dockera, którego
# kontener aplikacji świadomie nie ma.
remote env REMOTE_DIR="$REMOTE_DIR" bash -s <<'REMOTE'
set -euo pipefail
cd "$REMOTE_DIR"
export DEBIAN_FRONTEND=noninteractive

# gnupg (szyfrowanie paczek) i cron. Obraz Ubuntu na serwerze wirtualnym bywa bez obu.
for pkg in gnupg cron; do
  dpkg -s "$pkg" >/dev/null 2>&1 || apt-get install -y -qq "$pkg" >/dev/null
done
systemctl enable --now cron >/dev/null 2>&1 || true

# Hasło do szyfrowania kopii. Tworzone raz; kolejne wdrożenia go NIE zmieniają – zmiana
# unieważniłaby wszystkie dotychczasowe paczki, bo są zaszyfrowane starym.
if ! grep -qE '^BACKUP_PASSPHRASE=' .env; then
  {
    echo
    echo "# Hasło do szyfrowania kopii zapasowych (gpg AES-256). Wygenerowane przez scripts/deploy.sh."
    echo "# JEGO UTRATA = UTRATA WSZYSTKICH KOPII. Zapisz je w menedżerze haseł organizatora."
    echo "BACKUP_PASSPHRASE=$(tr -dc 'A-Za-z0-9' </dev/urandom | head -c 48)"
    echo "# Kopia poza serwerem – bez niej scripts/backup.sh robi tylko kopię lokalną, która ginie"
    echo "# razem z maszyną (docs/OPERACJE.md § 1). Wariant S3: cztery wartości niżej. Wariant Dysk"
    echo "# Google: scripts/backup.sh --drive-token (token trafia do secrets/, nie do .env) – § 1.6."
    echo "# BACKUP_REMOTE_URL="
    echo "# BACKUP_ACCESS_KEY="
    echo "# BACKUP_SECRET_KEY="
    echo "# BACKUP_BUCKET="
  } >> .env
  chmod 600 .env
  NEW_PASSPHRASE=1
else
  NEW_PASSPHRASE=0
fi

mkdir -p /opt/olimpiada-backups
chmod 700 /opt/olimpiada-backups
# Katalog sekretów spoza .env (token Dysku Google dla kopii poza serwerem): tylko root.
mkdir -p secrets
chmod 700 secrets
chmod +x scripts/backup.sh scripts/restore.sh scripts/backup_verify.sh scripts/upgrade_postgres18.sh 2>/dev/null || true

# Godziny: kopia o 3:15 (najniższy ruch, po nocnych zadaniach beatu), test odtwarzania CODZIENNIE
# o 4:40 (OPS-01; do 4.10.2026 – w niedzielę) – po kopii, żeby sprawdzał paczkę z tej samej nocy.
# Oba pod jednym `flock`: kopia, która w sezonie trwa dłużej niż 85 minut, nie może zostać
# sprawdzona w połowie zapisu (test czekałby na jej koniec do 2 h, potem się poddaje i melduje
# w logu brak blokady – watchdog zgłosi brak testu po 36 h).
cat > /etc/cron.d/olimpiada-backup <<CRON
# Kopie zapasowe platformy Olimpiady. Plik zakłada scripts/deploy.sh (krok 8/8) – zmiany
# wprowadzaj tam, bo kolejne wdrożenie nadpisze ten plik.
SHELL=/bin/bash
PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
MAILTO=""
15 3 * * *   root  cd ${REMOTE_DIR} && flock -w 7200 /var/lock/olimpiada-backup.lock ./scripts/backup.sh        >> /var/log/olimpiada-backup.log 2>&1
40 4 * * *   root  cd ${REMOTE_DIR} && flock -w 7200 /var/lock/olimpiada-backup.lock ./scripts/backup_verify.sh >> /var/log/olimpiada-backup.log 2>&1
CRON
chmod 644 /etc/cron.d/olimpiada-backup

# Rotacja logu: bez niej /var/log/olimpiada-backup.log rośnie w nieskończoność i po roku jest
# jedynym plikiem, który zapełnił dysk – czyli sam wywołał awarię, o której miał donosić.
cat > /etc/logrotate.d/olimpiada-backup <<'ROTATE'
/var/log/olimpiada-backup.log {
    weekly
    rotate 8
    compress
    missingok
    notifempty
    copytruncate
}
ROTATE

echo "cron: $(grep -c '^[0-9]' /etc/cron.d/olimpiada-backup) zadania, katalog kopii: /opt/olimpiada-backups"
if [ "$NEW_PASSPHRASE" = "1" ]; then
  echo
  echo "!!! WYGENEROWANO NOWE BACKUP_PASSPHRASE !!!"
  echo "    Odczytaj je na serwerze i zapisz w menedżerze haseł organizatora:"
  echo "      grep BACKUP_PASSPHRASE ${REMOTE_DIR}/.env"
  echo "    (świadomie NIE wypisujemy go tutaj – ten log bywa logiem GitHub Actions)"
  echo "    Bez tego hasła żadnej kopii nie da się otworzyć. Nikt go nie odzyska."
fi
REMOTE

log "Porządki: stare obrazy"
# Każde udane wdrożenie zostawia na serwerze jeszcze jeden obraz `olimpiada/web:<wersja>` (budowany
# na miejscu – bez WEB_IMAGE, czyli droga domyślna dla Olimpiady Kwantowej) i bez sprzątania warstwy
# rosną bez końca: miesiąc cotygodniowych wydań to kilkanaście gigabajtów, których reszta serwisu
# (kopie bazy w kroku 4a, wolumeny danych) i tak potrzebuje. Zostają **dwa** tagi, nie jeden:
# bieżący i poprzedni (wycofanie i tak idzie po tagu :previous – scripts/rollback.sh, OPERACJE § 48)
# – poprzedni jest gotowym rollbackiem bez ponownego budowania (`docker compose
# up -d web worker beat` po przestawieniu `APP_VERSION` w .env na tamtą wersję i restarcie), a
# rollback z jednym zostawionym tagiem, czyli tym samym co bieżący, nie różniłby się niczym od
# braku rollbacku. Sortowanie po dacie utworzenia obrazu (nie po numerze wersji): `WEB_IMAGE`
# ustawiane i zdejmowane między wdrożeniami mogłoby dać tagi, które nie sortują się leksykograficznie
# w kolejności wydań. `|| true`: obraz w użyciu (np. kontener nie zdążył jeszcze zniknąć po `up -d`
# kroku 4b) nie ma być powodem czerwonego wdrożenia – posprząta się przy następnym przebiegu.
# Tag `olimpiada/web:previous` (migawka z kroku 2a/8, scripts/rollback.sh) nie wchodzi do rachunku i nie
# jest kasowany: to on, a nie tag wersji, trzyma obraz, do którego wraca `rollback.sh run` – także
# wtedy, gdy wdrożenie tej samej wersji przebudowało jej tag.
remote "docker images --filter=reference='olimpiada/web' --format '{{.CreatedAt}}|{{.Repository}}:{{.Tag}}' | grep -v '|olimpiada/web:previous\$' | sort -r | tail -n +3 | cut -d'|' -f2 | xargs -r docker rmi" || true
# Obraz webTEX dostaje tag wersji przy każdym wdrożeniu z profilem `latex` – te same dwa ostatnie
# zostają (bieżący i poprzedni). Warstwa TeX Live jest wspólna, kasowane są tylko warstwy edytora.
if [ "$LATEX_ON" = "1" ]; then
  remote "docker images --filter=reference='olimpiada/webtex' --format '{{.CreatedAt}}|{{.Repository}}:{{.Tag}}' | sort -r | tail -n +3 | cut -d'|' -f2 | xargs -r docker rmi" || true
fi
# Dangling (warstwy budowania bez tagu – etap `builder` obrazu wielostopniowego, buildy przerwane
# w połowie): bezpieczne do skasowania zawsze, bo z definicji nic ich nie referencuje.
remote "docker image prune -f"

log "Kontrola domen konkursów"
# Ostrzeżenie, a nie bramka: rozjazd między domenami konkursów a ALLOWED_HOSTS / CSRF /
# EXTRA_DOMAINS nie psuje konkursów, które już działają, więc nie ma powodu zatrzymywać wdrożenia
# — ale jest jedyny moment, w którym ktoś na to patrzy, i jest nim ten log. `|| true`, bo
# niedostępny kontener `web` (np. tuż po restarcie) nie może być powodem czerwonego wdrożenia.
remote "cd '$REMOTE_DIR' && docker compose exec -T web python manage.py check_domains --all </dev/null" || true

# Podpowiedź wyłącznie przy włączonym przełączniku – przy wyłączonym ten krok nie wypisuje ani
# jednej linijki, więc log wdrożenia Olimpiady Kwantowej wygląda tak, jak wyglądał. Jedyna rzecz,
# której subdomeny wymagają poza `.env`, jest w DNS-ie, a DNS jest jedynym elementem wdrożenia,
# do którego skrypt nie ma dostępu i którego nikt nie zauważy, dopóki nie zabraknie certyfikatu.
remote env REMOTE_DIR="$REMOTE_DIR" bash -s <<'REMOTE'
set -euo pipefail
cd "$REMOTE_DIR"
FLAG="$(sed -n 's/^PLATFORM_SUBDOMAINS=//p' .env | tail -n 1 | tr -d '\r\042\047' | tr '[:upper:]' '[:lower:]')"
case "$FLAG" in
  1|true|yes|on)
    # `sed`, a nie `grep | cut`: brak linijki SITE_DOMAIN daje pusty wynik, a nie kod 1 – a kod 1
    # pod `set -e` zamieniłby podpowiedź w czerwone wdrożenie.
    DOMAIN="$(sed -n 's/^SITE_DOMAIN=//p' .env | tail -n 1 | tr -d '\r\042\047')"
    echo
    echo "==> Subdomeny platformy: włączone — rekord DNS *.${DOMAIN:-<domena>} musi wskazywać na ten serwer"
    ;;
esac
REMOTE

if [ "$DJCMS_ON" = "1" ]; then
  # Na samym końcu, a nie w kroku 6 (jak w DJ-01 § 8.10): błąd wersji porównawczej – np. import
  # bez konta administratora – nie może zatrzymać kroków 6a–8/8 głównego serwisu (konkurs, DNS
  # poczty, cron kopii). Tu kończy się już tylko samo wdrożenie, kodem ≠ 0 i z komunikatem.
  log "dj. django CMS: grupa redaktorów, administrator, rejestr konkursów, pierwszy import, tryb serwisu"
  # Dane administratora przez STANDARDOWE WEJŚCIE (pierwsze linijki skryptu), a nie jak
  # COORDINATOR_* w argumentach `env` po ssh: argumenty procesu widzi `ps` każdego konta na
  # serwerze przez cały czas trwania kroku. Wartości zacytowane printf %q (wartość ze spacją albo
  # apostrofem nie rozpada się w powłoce zdalnej); do `docker compose exec` idą jako `-e NAZWA`
  # bez wartości – compose bierze ją ze środowiska, więc i tam nie ma jej w argumentach.
  {
    printf 'REMOTE_DIR=%q\n' "$REMOTE_DIR"
    printf 'DJCMS_ADMIN_EMAIL=%q\n' "${DJCMS_ADMIN_EMAIL:-}"
    printf 'DJCMS_ADMIN_PASSWORD=%q\n' "${DJCMS_ADMIN_PASSWORD:-}"
    printf 'DJCMS_SYNC_RETRY_DELAYS=%q\n' "${DJCMS_SYNC_RETRY_DELAYS:-5 10 20}"
    cat <<'REMOTE'
set -euo pipefail
export DJCMS_ADMIN_EMAIL DJCMS_ADMIN_PASSWORD
cd "$REMOTE_DIR"
# Do zmiennej, nie `| grep -q` (SIGPIPE pod pipefail – komentarz w kroku 4/8).
PS_OUT="$(docker compose ps --format '{{.Service}}={{.Health}}' || true)"
grep -qx 'djcms=healthy' <<<"$PS_OUT" \
  || { echo "BŁĄD: djcms nie jest healthy – docker compose logs djcms"; exit 1; }
# Konfiguracja proxy (trasy djcms, tryb DJCMS_PRIMARY) jest już załadowana – krok 4c/8.
# </dev/null: exec nie może czytać stdin, bo to strumień tego skryptu.
# Grupa „Redaktorzy” przy każdym wdrożeniu: jej uprawnienia wynikają z kodu (nowe wtyczki).
docker compose exec -T djcms python manage.py setup_djcms_groups </dev/null
if [ -n "$DJCMS_ADMIN_EMAIL" ] && [ -n "$DJCMS_ADMIN_PASSWORD" ]; then
  # Idempotentne: istniejące konto dostaje uprawnienia, hasła nie zmienia (--reset-password ręcznie).
  docker compose exec -T -e DJCMS_ADMIN_EMAIL -e DJCMS_ADMIN_PASSWORD djcms \
    python manage.py bootstrap_djcms_admin </dev/null
fi
# Rejestr konkursów djcms (DJ-02 D7): witryny nowych konkursów, hosty, wygaszenie nieaktywnych – przy
# każdym wdrożeniu, PRZED importem (import potrzebuje witryny konkursu). Idempotentne.
# `--import-missing` (DJ-02e): każda aktywna witryna BEZ ŻADNEJ strony dostaje treść z eksportu
# swojego konkursu (drzewo startowe nowego konkursu; bez limitu stron, który obowiązuje w żądaniu).
# Witryn ze stronami nie rusza – redakcji djcms żadne wdrożenie nie nadpisuje. Flaga tylko wtedy,
# gdy obraz djcms ją zna (`--help`): obraz sprzed DJ-02e odrzuciłby nieznany argument, a wdrożenie
# kodu i obrazu z rejestru (DJCMS_IMAGE) w różnych wersjach nie może przez to paść.
# Pomoc do zmiennej, a nie `| grep -q`: grep kończący czytanie po pierwszym trafieniu mógłby zabić
# docker SIGPIPE-em, a pipefail zamieniłby to w „flagi nie ma”.
SYNC_ARGS=""
SYNC_HELP="$(docker compose exec -T djcms python manage.py sync_competitions --help </dev/null 2>/dev/null || true)"
case "$SYNC_HELP" in *--import-missing*) SYNC_ARGS="--import-missing" ;; esac
# Ponawianie z przerwami (OPS-04 § 4): komenda pyta API `web`, który chwilę wcześniej wstał po
# restarcie. Obraz djcms sprzed OPS-04 ma na tę jedną listę limit odsłony strony (1 s na gniazdo)
# i kończył się „Lista konkursów z API niedostępna: timeout” przy prawie każdym wdrożeniu, choć
# minutę później przechodził. Ponawiamy WYŁĄCZNIE ten błąd – inny (np. importu `--import-missing`)
# kończy krok od razu: częściowy import przy drugiej próbie widziałby już strony i milczał.
case "$DJCMS_SYNC_RETRY_DELAYS" in *[!0-9\ ]*|'') DJCMS_SYNC_RETRY_DELAYS="5 10 20" ;; esac
sync_attempt=0
for sync_delay in $DJCMS_SYNC_RETRY_DELAYS last; do
  sync_attempt=$((sync_attempt + 1))
  SYNC_RC=0
  # shellcheck disable=SC2086 # SYNC_ARGS: zero albo jeden argument bez spacji
  SYNC_OUT="$(docker compose exec -T djcms python manage.py sync_competitions $SYNC_ARGS </dev/null 2>&1)" || SYNC_RC=$?
  printf '%s\n' "$SYNC_OUT"
  [ "$SYNC_RC" = 0 ] && break
  case "$SYNC_OUT" in *"Lista konkursów z API niedostępna"*) ;; *) exit "$SYNC_RC" ;; esac
  if [ "$sync_delay" = last ]; then
    echo "BŁĄD: lista konkursów z API niedostępna po $sync_attempt próbach – docker compose logs web djcms;"
    echo "      ponów ręcznie: docker compose exec -T djcms python manage.py sync_competitions $SYNC_ARGS"
    exit "$SYNC_RC"
  fi
  echo "dj.: lista konkursów z API niedostępna (próba $sync_attempt) – ponawiam za $sync_delay s"
  sleep "$sync_delay"
done
IMPORT="$(sed -n 's/^DJCMS_INITIAL_IMPORT=//p' .env | tail -n 1 | tr -d '\r\042\047')"
if [ "$IMPORT" = "pending" ]; then
  # Pierwszy import treści Wagtaila – raz, przy pierwszym włączeniu (znacznik z DJ-01h zostaje dla
  # konkursu domyślnego). Po `sync_competitions --import-missing` wyżej witryna domyślna ma już
  # strony, więc to jest no-op (kod 0), który tylko przestawia znacznik na `done`. `--if-empty`: gdyby w dj.
  # były już strony (np. import ręczny), komenda kończy się bez zmian; treści redakcji dj. żadne
  # wdrożenie nie nadpisuje. Pełny ponowny import (`--replace`) jest wyłącznie ręczny (§ 22.4).
  if docker compose exec -T djcms python manage.py import_cms_bundle --from-api --if-empty </dev/null; then
    sed -i 's/^DJCMS_INITIAL_IMPORT=.*/DJCMS_INITIAL_IMPORT=done/' .env
  else
    echo "BŁĄD: pierwszy import treści do dj. nie powiódł się (wpis DJCMS_INITIAL_IMPORT=pending zostaje –"
    echo "      kolejne wdrożenie spróbuje ponownie). Import potrzebuje konta superusera djcms: podaj"
    echo "      DJCMS_ADMIN_EMAIL i DJCMS_ADMIN_PASSWORD przy wdrożeniu (docs/OPERACJE.md § 22.2)."
    exit 1
  fi
else
  echo "dj.: pierwszy import treści już wykonany (DJCMS_INITIAL_IMPORT=${IMPORT:-brak}) – pomijam"
fi
DOMAIN="$(sed -n 's/^SITE_DOMAIN=//p' .env | tail -n 1 | tr -d '\r\042\047')"
# Tryb serwisu publicznego (DJ-02): przy DJCMS_PRIMARY=1 strony publiczne podaje djcms – kontrola
# dymna przez proxy, ta sama co po `djcms_switch.sh on`. Porażka = kod ≠ 0 z podpowiedzią; trybu
# wdrożenie samo nie zmienia (decyzja operatora: `djcms_switch.sh off`).
PRIMARY="$(sed -n 's/^DJCMS_PRIMARY=//p' .env | tail -n 1 | tr -d '\r\042\047[:space:]' | tr '[:upper:]' '[:lower:]')"
case "$PRIMARY" in
  1|true|yes|on)
    # Kontrakt tras na hoście (z niego generator robi Caddyfile – krok 4/8) = kontrakt z obrazu web.
    # Rozjazd (np. WEB_IMAGE z rejestru w innej wersji niż kod) = adres aplikacji, który proxy wysyła
    # do djcms – ta sama kontrola co w scripts/djcms_cutover.sh.
    WEB_ROUTES="$(docker compose exec -T web python manage.py djcms_routes --format env </dev/null 2>/dev/null | tr -d '\r' || true)"
    if [ -z "$WEB_ROUTES" ] || [ "$WEB_ROUTES" != "$(tr -d '\r' <backend/djcms_contract/app_routes.env)" ]; then
      echo "BŁĄD: backend/djcms_contract/app_routes.env (kod na serwerze) różni się od kontraktu tras obrazu web"
      echo "      (albo web nie odpowiada) – adresy aplikacji mogą trafiać do djcms. Wdróż kod i obraz tej samej"
      echo "      wersji; do tego czasu: cd $REMOTE_DIR && bash scripts/djcms_switch.sh off"
      exit 1
    fi
    bash scripts/djcms_switch.sh check </dev/null || {
      echo "BŁĄD: serwis publiczny na djcms (DJCMS_PRIMARY=1) nie przechodzi kontroli dymnej."
      echo "      Powrót do Wagtaila: cd $REMOTE_DIR && bash scripts/djcms_switch.sh off"
      exit 1
    }
    echo
    echo "==> Serwis publiczny: django CMS (DJCMS_PRIMARY=1). Wycofanie: bash scripts/djcms_switch.sh off"
    ;;
  *)
    echo
    echo "==> Serwis publiczny: Wagtail (DJCMS_PRIMARY=0). Podgląd djcms: https://dj.${DOMAIN:-<domena>}/"
    echo "    (przekierowanie na https://${DOMAIN:-<domena>}/djcms/preview/), redakcja: /djcms/admin/;"
    echo "    rekord DNS dj.${DOMAIN:-<domena>} (albo *.${DOMAIN:-<domena>}) musi wskazywać na ten serwer"
    ;;
esac
REMOTE
  } | remote bash -s
fi

log "Monitoring błędów i dostępności (OPS-02, docs/OPERACJE.md § 44)"
# Tylko ostrzeżenia – nic tu nie zatrzymuje wdrożenia. Profil `monitoring` jest opcjonalny, więc bez
# działających kontenerów GlitchTipa/uptime ten krok niczego nie robi.
# 1. ERRORS_PROXY=1, a GlitchTip nie ma ani jednego konta: pierwszy, kto wejdzie na errors.<domena>,
#    założy sobie konto (GlitchTip wyłącza samorejestrację dopiero po pierwszym użytkowniku).
# 2. `uptime` chodzi na obrazie aplikacji – krok 4b go nie dotyka, więc tu wstaje na nowym obrazie.
remote "cd '$REMOTE_DIR' && bash -s" <<'REMOTE' || true
errors_proxy="$(sed -n 's/^ERRORS_PROXY=//p' .env 2>/dev/null | tail -n 1 | tr -d '\r\042\047' | tr '[:upper:]' '[:lower:]')"
gt_running="$(docker compose --profile monitoring ps -q --status running glitchtip 2>/dev/null)"
case "$errors_proxy" in
  1|true|yes|on)
    if [ -z "$gt_running" ]; then
      echo "UWAGA: ERRORS_PROXY=1, a kontener glitchtip nie działa – errors.<domena> odpowiada 502."
    else
      users="$(docker compose --profile monitoring exec -T glitchtip ./manage.py shell -c \
        'from django.contrib.auth import get_user_model as U; print(U().objects.count())' </dev/null 2>/dev/null | tail -n 1 | tr -dc '0-9')"
      if [ "${users:-0}" = "0" ]; then
        echo "UWAGA: GlitchTip pod errors.<domena> NIE MA żadnego konta – samorejestracja jest otwarta!"
        echo "       Natychmiast: docker compose --profile monitoring exec glitchtip ./manage.py createsuperuser"
        echo "       albo ERRORS_PROXY=0 i bash scripts/proxy_config.sh update (docs/OPERACJE.md § 44.2)."
      else
        echo "GlitchTip: kont $users, errors.<domena> włączone."
      fi
    fi
    ;;
  *) [ -n "$gt_running" ] && echo "GlitchTip działa bez adresu publicznego (ERRORS_PROXY=0)." ;;
esac
if [ -n "$(docker compose --profile monitoring ps -q uptime 2>/dev/null)" ]; then
  docker compose --profile monitoring up -d uptime && echo "uptime: odtworzony na obrazie tego wdrożenia."
fi
REMOTE

log "Gotowe: https://${SITE_DOMAIN:-<domena z .env>}/  (panel: /coordinator/, CMS: /cms/, admin: /admin/)"
