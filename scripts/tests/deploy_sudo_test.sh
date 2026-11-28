#!/usr/bin/env bash
# Test wdrożenia przez zwykłe konto z sudo bez hasła (OPS-SUDO, scripts/lib/remote.sh,
# docs/OPERACJE.md § 4.4).
#
# Uruchomienie (Git Bash / Linux, z dowolnego katalogu):
#   scripts/tests/deploy_sudo_test.sh            # części 1–3 (sekundy)
#   DEPLOY_SUDO_FULL=1 scripts/tests/deploy_sudo_test.sh
#       # + część 4: CAŁY scripts/tests/deploy_djcms_test.sh dwa razy – dla `root@` z porównaniem
#       #   z deploy.sh z DEPLOY_BASELINE_REF (domyślnie origin/main: polecenia ssh, docker, .env
#       #   i wyjście bez zmian) i dla `eouser@` (każde polecenie przez sudo, po odpakowaniu to samo,
#       #   co dla roota) – minuty.
#
# Najważniejsze są dwie rzeczy:
#   * `root@…` (produkcja, .github/workflows/deploy.yml): ssh dostaje DOKŁADNIE te argumenty, co
#     przed OPS-SUDO – `remote` przekazuje je bez jednej zmiany (część 2a porównuje argv bajt w bajt);
#   * `eouser@…`: KAŻDE wywołanie zdalne to jeden argument `sudo -n -H -- bash -c '…'`, a w środku
#     stoi to samo polecenie – po wykonaniu na atrapie sudo, która jak prawdziwe sudo CZYŚCI
#     środowisko, wynik, kod wyjścia i odczytane wejście (heredoc, potok) są takie jak bez sudo (2b).
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/deploy-sudo-test.XXXXXX")"
trap '[ -n "${KEEP_WORK:-}" ] || rm -rf "$WORK"' EXIT
BIN="$WORK/bin"
mkdir -p "$BIN"

failures=0
check() {
  if [ "$2" -eq 0 ]; then
    printf 'ok   %s\n' "$1"
  else
    printf 'FAIL %s\n' "$1"
    failures=$((failures + 1))
  fi
}

for f in scripts/lib/remote.sh scripts/deploy.sh scripts/deploy_jitsi.sh scripts/pull_prod_data.sh; do
  bash -n "$ROOT/$f"
  check "$f przechodzi bash -n" $?
done

# --- Atrapy ------------------------------------------------------------------------------------
# ssh: zapisuje rekord wywołania do ARGV_LOG (liczba argumentów po celu i same argumenty, każde
# pole zakończone bajtem zerowym), skleja argumenty spacją – jak prawdziwe ssh – i wykonuje napis
# przez `bash -c` w piaskownicy, z wejściem przekazanym dalej.
cat >"$BIN/ssh" <<'STUB'
#!/usr/bin/env bash
while [ $# -gt 0 ]; do
  case "$1" in
    -i|-o) shift 2 ;;
    *) shift; break ;;
  esac
done
printf '%s\0' "$#" "$@" >>"$ARGV_LOG"
cmd="$*"
cd "$FAKE_SRV" && exec bash -c "$cmd"
STUB
# sudo: tylko formy, których używa scripts/lib/remote.sh; środowisko CZYSZCZONE jak przez env_reset
# prawdziwego sudo (zostaje PATH, HOME=FAKE_ROOT_HOME) – zmienne kroków muszą dojść w treści
# polecenia (`env A=… bash -s`), a nie przez środowisko sesji.
cat >"$BIN/sudo" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" | head -n 1 >>"$SUDO_LOG"
[ "${STUB_SUDO_DENY:-0}" = 1 ] && { echo "sudo: a password is required" >&2; exit 1; }
[ "$1" = "-n" ] || { echo "atrapa sudo: brak -n" >&2; exit 90; }
shift
if [ "$1" = "true" ]; then exit 0; fi
[ "$1" = "-H" ] && [ "$2" = "--" ] || { echo "atrapa sudo: oczekiwane -n -H --" >&2; exit 91; }
shift 2
exec env -i PATH="$PATH" HOME="$FAKE_ROOT_HOME" SUDO_USER=eouser "$@"
STUB
chmod +x "$BIN/ssh" "$BIN/sudo"

export PATH="$BIN:$PATH" ARGV_LOG="$WORK/argv.log" SUDO_LOG="$WORK/sudo.log" \
  FAKE_SRV="$WORK/srv" FAKE_ROOT_HOME="$WORK/roothome"
mkdir -p "$FAKE_SRV" "$FAKE_ROOT_HOME"
reset_logs() { : >"$ARGV_LOG"; : >"$SUDO_LOG"; }

# --- 1. Wybór trybu ----------------------------------------------------------------------------
mode() {  # mode CEL [DEPLOY_SUDO] – wypisuje „REMOTE_SUDO|RSUDO” albo „rc=<kod błędu>”
  ( TARGET="$1"; if [ -n "${2:-}" ]; then DEPLOY_SUDO="$2"; else unset DEPLOY_SUDO; fi
    # shellcheck source=../lib/remote.sh
    . "$ROOT/scripts/lib/remote.sh"
    remote_sudo_init 2>/dev/null || { echo "rc=$?"; exit 0; }
    echo "$REMOTE_SUDO|$RSUDO" )
}
[ "$(mode root@169.58.242.197)" = "0|" ]; check "root@host: bez sudo" $?
[ "$(mode eouser@124.197.41.207)" = "1|sudo " ]; check "eouser@host: sudo" $?
[ "$(mode prod-alias)" = "0|" ]; check "cel bez użytkownik@ (alias ssh): bez sudo" $?
[ "$(mode prod-alias 1)" = "1|sudo " ]; check "DEPLOY_SUDO=1 wymusza sudo" $?
[ "$(mode eouser@h 0)" = "0|" ]; check "DEPLOY_SUDO=0 wyłącza sudo" $?
[ "$(mode root@h auto)" = "0|" ]; check "DEPLOY_SUDO=auto jak domyślnie" $?
[ "$(mode root@h tak)" = "rc=2" ]; check "DEPLOY_SUDO o innej wartości – błąd (kod 2)" $?

# --- 2. remote: root bez zmian, eouser przez sudo z tą samą treścią ------------------------------
SSH=(ssh -i /dev/null -o BatchMode=yes -o StrictHostKeyChecking=yes CEL)
# shellcheck source=../lib/remote.sh
. "$ROOT/scripts/lib/remote.sh"

# Przypadki z deploy.sh w miniaturze: jeden napis z `cd … &&`, `$(…)`/`\$` liczone na serwerze,
# apostrofy i cudzysłowy; `env A=…` jako osobne argumenty z heredokiem; napis z `printf %q`
# (spacja, apostrof, dolar, grawis, nowa linia); potok z lokalnego polecenia; kod wyjścia;
# odczyt przez `$(…)`; porażka bez wyjścia.
TRICKY="Aktualizacja serwisu. To jest 'test' \"x\" \$HOME \`id\`
druga linia"
printf -v ENVQ '%q ' "MSG=$TRICKY" "REMOTE_DIR=$FAKE_SRV"
C1="cd '$FAKE_SRV' && printf '%s|' \"a b\" 'c\"d' \$(echo e f) \\\$NIE_MA_TEJ_ZMIENNEJ; echo"
C4="cat > '$FAKE_SRV/plik' && od -c '$FAKE_SRV/plik' | head -n 1"
C6="sed -n 's/^X=//p' '$FAKE_SRV/env' | tail -n 1"
C7="test -f '$FAKE_SRV/nie-ma'"
run_cases() {  # run_cases KATALOG_WYNIKÓW – przez remote
  local out="$1" v; mkdir -p "$out"
  remote "$C1" >"$out/1" 2>&1; echo "rc=$?" >>"$out/1"
  remote env A="jeden" B=dwa bash -s >"$out/2" 2>&1 <<'REMOTE'
set -eu
printf 'A=%s B=%s\n' "$A" "$B"
cat   # reszta wejścia – heredoc idzie przez sudo bez zmian
linia po cat
REMOTE
  echo "rc=$?" >>"$out/2"
  remote "env $ENVQ bash -s" >"$out/3" 2>&1 <<'REMOTE'
printf '[%s]\n' "$MSG"
cd "$REMOTE_DIR" && echo "katalog ok"
REMOTE
  echo "rc=$?" >>"$out/3"
  printf 'dane\001binarne\n' | remote "$C4" >"$out/4" 2>&1; echo "rc=$?" >>"$out/4"
  remote "exit 7" >"$out/5" 2>&1; echo "rc=$?" >>"$out/5"
  v="$(remote "$C6")"; echo "v=$v rc=$?" >"$out/6"
  remote "$C7" >"$out/7" 2>&1; echo "rc=$?" >>"$out/7"
}
printf 'X=1\nX=wartość\n' >"$FAKE_SRV/env"

# 2a. root (REMOTE_SUDO=0): argv ssh identyczne z bezpośrednim "${SSH[@]}" (tak było przed OPS-SUDO).
TARGET=root@h; unset DEPLOY_SUDO; remote_sudo_init
reset_logs; run_cases "$WORK/root"; cp "$ARGV_LOG" "$WORK/root.argv"
reset_logs
{ "${SSH[@]}" "$C1"
  "${SSH[@]}" env A="jeden" B=dwa bash -s </dev/null
  "${SSH[@]}" "env $ENVQ bash -s" </dev/null
  "${SSH[@]}" "$C4" </dev/null
  "${SSH[@]}" "exit 7"
  "${SSH[@]}" "$C6"
  "${SSH[@]}" "$C7"; } >/dev/null 2>&1
cmp -s "$ARGV_LOG" "$WORK/root.argv"
check "root@: argumenty ssh bajt w bajt jak bez remote (\"\${SSH[@]}\")" $?
[ ! -s "$SUDO_LOG" ]; check "root@: ani jednego wywołania sudo" $?
reset_logs
remote_sudo_check >"$WORK/check.root" 2>&1 && [ ! -s "$WORK/check.root" ] && [ ! -s "$ARGV_LOG" ]
check "root@: krok 0 (remote_sudo_check) nie łączy się z serwerem i nic nie wypisuje" $?
grep -qx 'katalog ok' "$WORK/root/3" && grep -qx 'rc=7' "$WORK/root/5" && grep -qx 'v=wartość rc=0' "$WORK/root/6"
check "root@: przypadki wykonały się (punkt odniesienia dla sudo)" $?

# 2b. eouser (REMOTE_SUDO=1).
TARGET=eouser@h; remote_sudo_init
reset_logs; run_cases "$WORK/sudo"
sudo_records_ok() {  # rekordy ARGV_LOG: same pary (1, "sudo -n -H -- bash -c '…'"), razem $1
  local -a f; mapfile -d '' f <"$ARGV_LOG"
  local i=0 n=0
  while [ "$i" -lt "${#f[@]}" ]; do
    [ "${f[$i]}" = "1" ] || return 1
    case "${f[$((i + 1))]}" in "sudo -n -H -- bash -c '"*"'") ;; *) return 1 ;; esac
    i=$((i + 2)); n=$((n + 1))
  done
  [ "$n" = "$1" ]
}
sudo_records_ok 7
check "eouser@: 7 wywołań, każde to JEDEN argument ssh „sudo -n -H -- bash -c '…'”" $?
[ "$(grep -c '^-n -H -- bash -c ' "$SUDO_LOG")" = "7" ]
check "eouser@: sudo na serwerze uruchomione 7 razy z -n -H --" $?
for c in 1 2 3 4 5 6 7; do
  [ -s "$WORK/sudo/$c" ] && cmp -s "$WORK/root/$c" "$WORK/sudo/$c"; rc=$?
  check "eouser@: przypadek $c – wyjście, wejście i kod wyjścia jak przy root@ ($(head -n 1 "$WORK/root/$c" | cut -c1-36))" $rc
done
grep -qxF "[Aktualizacja serwisu. To jest 'test' \"x\" \$HOME \`id\`" "$WORK/sudo/3" \
  && grep -qx 'druga linia\]' "$WORK/sudo/3" && grep -qx 'linia po cat' "$WORK/sudo/2"
check "eouser@: wartość z printf %q (apostrof, \$, grawis, nowa linia) i reszta heredoca doszły przez sudo" $?

# Krok 0.
reset_logs
remote_sudo_check >"$WORK/check.ok" 2>&1
check "eouser@: krok 0 – sudo -n true przechodzi" $?
[ "$(tr -d '\0' <"$ARGV_LOG")" = "1sudo -n true" ] && grep -q '^sudo bez hasła na eouser@h: tak' "$WORK/check.ok"
check "eouser@: krok 0 woła dokładnie „sudo -n true” i mówi o tym" $?
STUB_SUDO_DENY=1 remote_sudo_check >"$WORK/check.deny" 2>&1
[ $? -ne 0 ] && grep -q 'NOPASSWD' "$WORK/check.deny"
check "eouser@ bez NOPASSWD: krok 0 kończy się błędem z czytelnym komunikatem" $?

# --- 3. Skrypty wdrożeniowe: żadne wywołanie nie omija remote ----------------------------------
for f in scripts/deploy.sh scripts/deploy_jitsi.sh scripts/pull_prod_data.sh; do
  ! grep -n '"\${SSH\[@\]}"' "$ROOT/$f" | grep -q .
  check "$f: wszystkie polecenia zdalne przez remote (zero \"\${SSH[@]}\")" $?
  grep -qxF '. "$(dirname "${BASH_SOURCE[0]}")/lib/remote.sh"' "$ROOT/$f" \
    && grep -q '^remote_sudo_init' "$ROOT/$f" && grep -q '^remote_sudo_check' "$ROOT/$f"
  check "$f: dołącza lib/remote.sh, wybiera tryb i sprawdza sudo" $?
  awk '/^remote_sudo_check/ { c = NR } /^(remote|tar|git archive|coproc)[ (]/ && !f { f = NR } END { exit !(c && f && c < f) }' "$ROOT/$f"
  check "$f: krok 0 (remote_sudo_check) przed pierwszym poleceniem zdalnym" $?
done

# --- 4. Pełny przebieg deploy.sh (opcjonalnie) -------------------------------------------------
if [ "${DEPLOY_SUDO_FULL:-0}" = "1" ]; then
  BASE="${DEPLOY_BASELINE_REF:-origin/main}"
  DEPLOY_BASELINE_REF="$BASE" bash "$ROOT/scripts/tests/deploy_djcms_test.sh" >"$WORK/full.root" 2>&1
  check "deploy_djcms_test.sh dla root@ (z porównaniem z $BASE)" $?
  grep '^FAIL' "$WORK/full.root" | sed 's/^/     /'
  DEPLOY_TEST_TARGET=eouser@test.invalid bash "$ROOT/scripts/tests/deploy_djcms_test.sh" >"$WORK/full.sudo" 2>&1
  check "deploy_djcms_test.sh dla eouser@ (każde polecenie przez sudo)" $?
  grep '^FAIL' "$WORK/full.sudo" | sed 's/^/     /'
fi

echo
if [ "$failures" -eq 0 ]; then
  echo "deploy_sudo_test: wszystko OK"
else
  echo "deploy_sudo_test: $failures niepowodzeń"
  exit 1
fi
