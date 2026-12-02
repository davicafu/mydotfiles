#!/bin/sh
# Guarda el uso semanal de Fable en ~/.cache/claude-usage/fable.json para usage-line.sh.
# El JSON de la statusline no trae Fable; `claude -p "/usage"` sí, y es un comando local: no
# llama al modelo ni gasta cuota (~1,3 s). Lo lanza herdr cada 5 min como entrada `command` de
# ui.tab_bar_right; no imprime nada, así no ocupa sitio en la barra.
cache="$HOME/.cache/claude-usage"
line=$(cd /tmp && claude -p "/usage" --strict-mcp-config --mcp-config '{"mcpServers":{}}' \
  --setting-sources "" --no-session-persistence 2>/dev/null | grep '^Current week (Fable)')
pct=$(printf '%s' "$line" | sed -n 's/^[^:]*: \([0-9]*\)%.*/\1/p')
[ -n "$pct" ] || exit 0

# "resets Dec 7 at 12:59am" -> epoch. /usage ya da la hora local. Enero visto en diciembre: año siguiente.
# La hora llega como "12:59am" o "1am": se normaliza a "1:00am".
t=$(printf '%s' "$line" | sed -n 's/.*resets \([A-Z][a-z]* [0-9]*\) at \([0-9:]*[ap]m\).*/\1 \2/p' | sed 's/ \([0-9]*\)\([ap]m\)$/ \1:00\2/')
y=$(date +%Y); now=$(date +%s)
at=$(LC_ALL=C /bin/date -j -f "%b %d %I:%M%p %Y" "$t $y" +%s 2>/dev/null)
[ -n "$at" ] && [ "$at" -lt "$((now - 86400))" ] && at=$(LC_ALL=C /bin/date -j -f "%b %d %I:%M%p %Y" "$t $((y + 1))" +%s 2>/dev/null)

mkdir -p "$cache" && tmp=$(mktemp "$cache/.fable.XXXXXX") &&
  jq -nc --argjson p "$pct" --arg at "${at:-}" '{used_percentage: $p, resets_at: ($at | tonumber? // null)}' > "$tmp" &&
  mv -f "$tmp" "$cache/fable.json" || rm -f "${tmp-}"
