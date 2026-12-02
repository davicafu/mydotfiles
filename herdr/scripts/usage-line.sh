#!/bin/sh
# Una línea con el uso de Claude para la barra de pestañas de herdr (ui.tab_bar_right):
#   ✻ 5h 39% ↻ 14:29 · sem 30% ↻ Mon 00:59 · Fable 19% ↻ Mon
# 5h y semana: ~/.cache/claude-usage/status.json, que escribe claude/statusline.sh tras cada
# respuesta de cualquier sesión (sin red ni cuota). Fable: fable.json, de fable-usage.sh.
# Ventana ya reiniciada: "--".
c="$HOME/.cache/claude-usage"
[ -s "$c/status.json" ] || { echo "✻ usage: sin datos"; exit 0; }
fable=$(cat "$c/fable.json" 2>/dev/null); fable=${fable:-null}
jq -r --argjson fable "$fable" '
  def win($name; $w; $fmt):
    if $w == null then empty
    elif ($w.resets_at // 0) > 0 and $w.resets_at < now then "\($name) --"
    elif $w.resets_at == null then "\($name) \($w.used_percentage | floor)%"
    else "\($name) \($w.used_percentage | floor)% ↻ \($w.resets_at | localtime | strftime($fmt))" end;
  [ win("5h"; .rate_limits.five_hour; "%H:%M"),
    win("sem"; .rate_limits.seven_day; "%a %H:%M"),
    win("Fable"; $fable; "%a") ]
  | "✻ " + join(" · ")
' "$c/status.json"
