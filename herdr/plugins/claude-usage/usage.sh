#!/bin/sh
# Muestra /usage de Claude Code. `claude -p "/usage"` es un comando local: no llama al modelo
# ni gasta cuota. Arranque limpio (sin MCP, ajustes ni sesión en disco), ~1,3 s.
# Uso: usage.sh bar | popup
mode=${1:-bar}
refresh=${CLAUDE_USAGE_REFRESH:-90}
orange=$(printf '\033[38;5;173m'); dim=$(printf '\033[2m'); off=$(printf '\033[0m')

fetch() {
  cd /tmp && claude -p "/usage" --strict-mcp-config --mcp-config '{"mcpServers":{}}' \
    --setting-sources "" --no-session-persistence 2>/dev/null | grep -v '^Warning:'
}

# "... resets Dec 7 at 12:59am (Europe/Madrid)" -> formato strftime ($2). /usage imprime
# la hora ya en zona local aunque la etiqueta diga otra cosa, así que no se convierte.
reset_at() {
  t=$(printf '%s' "$1" | sed -n 's/.*resets \([A-Z][a-z]* [0-9]*\) at \([0-9:]*[ap]m\).*/\1 \2/p')
  [ -n "$t" ] || return 0
  y=$(date +%Y); now=$(date +%s)
  s=$(LC_ALL=C date -j -f "%b %d %I:%M%p %Y" "$t $y" +%s 2>/dev/null) || return 0
  # Reset de enero visto en diciembre: el año es el siguiente
  [ "$s" -lt "$((now - 86400))" ] && s=$(LC_ALL=C date -j -f "%b %d %I:%M%p %Y" "$t $((y + 1))" +%s 2>/dev/null)
  LC_ALL=C date -r "$s" +"$2"
}

pct() { printf '%s' "$1" | sed -n "s/^$2: \([0-9]*\)%.*/\1/p"; }

# Mismo formato que la barra de estado de las sesiones:
# 5h 50% ↻ 13:20 · sem 19% ↻ Mon 00:00 · Fable 9% ↻ Mon
window() { # etiqueta, línea de /usage, formato de la hora
  p=$(printf '%s' "$2" | sed -n 's/^[^:]*: \([0-9]*\)%.*/\1/p')
  [ -n "$p" ] || return 0
  r=$(reset_at "$2" "$3")
  printf '%s %s%%%s' "$1" "$p" "${r:+ ↻ $r}"
}

bar() {
  out=$(fetch)
  l5=$(printf '%s\n' "$out" | grep '^Current session')
  lw=$(printf '%s\n' "$out" | grep '^Current week (all models)')
  lf=$(printf '%s\n' "$out" | grep '^Current week (Fable)')
  if [ -z "$l5" ]; then printf '%s✻%s sin datos de /usage (¿claude auth login?)\n' "$orange" "$off"; return; fi
  printf '%s✻%s %s · %s · %s   %s%s%s\n' "$orange" "$off" \
    "$(window 5h "$l5" %H:%M)" "$(window sem "$lw" '%a %H:%M')" "$(window Fable "$lf" %a)" \
    "$dim" "$(date +%H:%M)" "$off"
}

case $mode in
  popup)
    printf '%s✻ Claude /usage%s\n\n' "$orange" "$off"
    fetch
    printf '\n%s(cualquier tecla para cerrar)%s' "$dim" "$off"
    stty -echo -icanon 2>/dev/null; dd bs=1 count=1 >/dev/null 2>&1; stty sane 2>/dev/null
    ;;
  *)
    printf '\033[?25l'; trap 'printf "\033[?25h"' EXIT
    while :; do
      line=$(bar); printf '\r\033[2K%s' "$line"
      sleep "$refresh"
    done
    ;;
esac
