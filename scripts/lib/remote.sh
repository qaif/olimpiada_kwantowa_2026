# shellcheck shell=bash
# Polecenia zdalne skryptów wdrożeniowych (scripts/deploy.sh, scripts/deploy_jitsi.sh) – jako root
# albo przez sudo (OPS-SUDO, docs/OPERACJE.md § 4.4). Plik jest DOŁĄCZANY (`.`), nie uruchamiany.
#
# Wymaga przed dołączeniem: tablicy SSH (`ssh -i … CEL`) i zmiennej TARGET (`użytkownik@host`).
# Po `remote_sudo_init` ustawione są:
#   REMOTE_SUDO  0 – cel to root (albo nie wiadomo, kto: TARGET bez `użytkownik@`), polecenia idą
#                    przez ssh **dokładnie** tak jak przed OPS-SUDO (te same argumenty, bajt w bajt);
#                1 – zwykły użytkownik z `sudo` bez hasła (NOPASSWD): każde polecenie zdalne idzie
#                    jako `sudo -n -H -- bash -c '<to samo polecenie>'`.
#   RSUDO        "" albo "sudo " – przedrostek do podpowiedzi „ssh … "cd … && ${RSUDO}bash …"”.
# Wybór: DEPLOY_SUDO=auto (domyślnie; sudo wtedy, gdy część celu przed `@` jest różna od `root`),
# DEPLOY_SUDO=1 (zawsze – np. cel jako alias z ~/.ssh/config, bez `użytkownik@`), DEPLOY_SUDO=0 (nigdy).
#
# Dlaczego `bash -c` z całym napisem, a nie `sudo` doklejone przed polecenie: ssh i tak skleja
# argumenty po celu w JEDEN napis (spacją) i oddaje go powłoce użytkownika. `remote` skleja je tak
# samo, cytuje całość apostrofami (POSIX – zrozumie je każda powłoka logowania) i daje powłoce roota
# do zinterpretowania ten sam tekst, który przy `root@` interpretowała powłoka roota. Dzięki temu
# działa bez zmian wszystko, co tamten napis zawiera: `cd … && …`, potoki, `env A=… bash -s`,
# `$(…)` i `\$` liczone dopiero na serwerze. Wejście (heredoc ze skryptem kroku, paczka `git archive`,
# hasła w pierwszych linijkach) sudo przekazuje bez zmian; `env A=…` stoi w napisie, więc działa już
# PO wyczyszczeniu środowiska przez sudo. `-H`: HOME=/root, jak przy logowaniu roota (np. ~/.docker).
# `-n`: brak uprawnień kończy się od razu błędem zamiast pytania o hasło (sesja bez terminala).

remote_sudo_init() {
  local user=""
  case "$TARGET" in *@*) user="${TARGET%%@*}" ;; esac
  case "${DEPLOY_SUDO:-auto}" in
    1) REMOTE_SUDO=1 ;;
    0) REMOTE_SUDO=0 ;;
    auto)
      if [ -n "$user" ] && [ "$user" != "root" ]; then REMOTE_SUDO=1; else REMOTE_SUDO=0; fi ;;
    *) echo "DEPLOY_SUDO=„${DEPLOY_SUDO}” – dozwolone auto (domyślnie), 1 albo 0" >&2; return 2 ;;
  esac
  RSUDO=""
  if [ "$REMOTE_SUDO" = "1" ]; then RSUDO="sudo "; fi
}

# Napis w apostrofach dla powłoki POSIX: ' -> '\''.
remote_quote() {
  local s="${1//\'/\'\\\'\'}"
  printf "'%s'" "$s"
}

# remote ARG… – jak `"${SSH[@]}" ARG…`, przy REMOTE_SUDO=1 owinięte w sudo (wyżej).
remote() {
  if [ "${REMOTE_SUDO:-0}" = "1" ]; then
    local IFS=' ' q
    q="$(remote_quote "$*")"
    "${SSH[@]}" "sudo -n -H -- bash -c $q"
  else
    "${SSH[@]}" "$@"
  fi
}

# Krok 0: przy sudo sprawdza, że konto może je wywołać bez hasła – zanim cokolwiek się zmieni.
remote_sudo_check() {
  [ "${REMOTE_SUDO:-0}" = "1" ] || return 0
  if ! "${SSH[@]}" "sudo -n true" </dev/null; then
    printf '%s: „sudo -n true” na %s się nie udało – konto potrzebuje sudo BEZ hasła dla wszystkich poleceń\n' "${0##*/}" "$TARGET" >&2
    printf '  (np. /etc/sudoers.d/90-olimpiada: „%s ALL=(ALL) NOPASSWD:ALL”, docs/OPERACJE.md § 4.4).\n' "${TARGET%%@*}" >&2
    printf '  Cel bez sudo (root@…) albo DEPLOY_SUDO=0, jeśli to konto jest rootem pod inną nazwą.\n' >&2
    return 1
  fi
  echo "sudo bez hasła na $TARGET: tak (polecenia zdalne jako root przez sudo -n)"
}
