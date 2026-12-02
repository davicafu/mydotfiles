#!/bin/sh
# Panel de estado con colores en el sidebar de herdr, debajo de los agentes.
# Se presenta a herdr como un agente llamado "status" (pane report-agent) y publica cada 5 s
# el uso de Claude y el sistema como metadatos del pane ($u5h, $cpu…). Las filas y colores
# están en config.toml, [ui.sidebar.agents] rows.
# Uso de Claude: "$cu5h" = "✻ 5h" (rojo Claude) y "$pu5h" = "55% ↻ 14:30" coloreado por nivel.
# El nivel va en un prefijo invisible (U+2060) que leen las reglas: nada normal, 1 ≥70 %, 2 ≥90 %.
# CPU y presión de memoria usan el mismo prefijo (memoria: nivel de presión del kernel).
# Lo arranca herdr/scripts/status-space.sh en un space propio; tras reiniciar el servidor, herdr
# lo relanza solo (comando de reanudación en report-agent).
[ "${HERDR_ENV-}" = 1 ] && [ -n "${HERDR_PANE_ID-}" ] || { echo "Solo dentro de herdr." >&2; exit 1; }
bin=${HERDR_BIN_PATH:-herdr}
self=$(cd "$(dirname "$0")" && pwd)/$(basename "$0")
c="$HOME/.cache/claude-usage"
t="$HOME/.config/tmux/scripts"
seq=$(($(date +%s) * 1000))

report() { seq=$((seq + 1)); "$bin" pane report-agent "$HERDR_PANE_ID" --source status-panel --agent status \
  --state idle --seq "$seq" "$@" -- sh "$self" >/dev/null 2>&1; }
trap '"$bin" pane release-agent "$HERDR_PANE_ID" --source status-panel --agent status >/dev/null 2>&1; exit 0' INT TERM HUP EXIT
report

wj=$(printf '\342\201\240')
mark() { if [ "$1" -ge 90 ] 2>/dev/null; then printf '%s%s' "$wj" "$wj"; elif [ "$1" -ge 70 ] 2>/dev/null; then printf '%s' "$wj"; fi; }

while :; do
  fable=$(cat "$c/fable.json" 2>/dev/null); fable=${fable:-null}
  # Una línea por ventana: "5h<TAB>40<TAB>14:30"
  wins=$(jq -r --argjson fable "$fable" '
    def win($n; $w; $fmt):
      if $w == null then empty
      elif ($w.resets_at // 0) > 0 and $w.resets_at < now then "\($n)\t-\t"
      else "\($n)\t\($w.used_percentage | floor)\t\(if $w.resets_at then ($w.resets_at | localtime | strftime($fmt)) else "" end)" end;
    win("5h"; .rate_limits.five_hour; "%H:%M"), win("sem"; .rate_limits.seven_day; "%a %H:%M"),
    win("Fable"; $fable; "%a")' "$c/status.json" 2>/dev/null)

  set --
  tab=$(printf '\t')
  while IFS="$tab" read -r name pct reset; do
    [ -n "$name" ] || continue
    case $name in 5h) key=u5h ;; sem) key=usem ;; *) key=ufable ;; esac
    if [ "$pct" = "-" ]; then v="--"; else v="$(mark "$pct")$pct%${reset:+ ↻ $reset}"; fi
    set -- "$@" --token "c$key=✻ $name" --token "p$key=$v"
  done <<EOF
$wins
EOF

  cpu=$("$t/cpu.sh" 2>/dev/null); ram=$("$t/ram.sh" 2>/dev/null); bat=$("$t/battery.sh" 2>/dev/null)
  mem=$("$t/pressure.sh" 2>/dev/null | sed 's/#\[[^]]*\]//g')
  case "$(sysctl -n kern.memorystatus_vm_pressure_level 2>/dev/null)" in 4) ml="$wj$wj" ;; 2) ml="$wj" ;; *) ml="" ;; esac
  set -- "$@" --token "cpu=$(mark "$cpu")󰍛 $cpu%" --token "ram=󰘚 $ram" --token "mem=${ml}󰓅 $mem%" \
    --token "bat=󰂄 $bat%" --token "date=$(LC_TIME=es_ES.UTF-8 date '+%a %d %b %H:%M')"
  report # en cada vuelta: herdr suelta a veces el agente reportado y desaparecía de la lista
  "$bin" pane report-metadata "$HERDR_PANE_ID" --source status-panel "$@" --ttl-ms 60000 >/dev/null 2>&1

  # El pane muestra lo mismo, por si lo abres
  printf '\033[H\033[2J✻ Claude\n%s\n\n%s  %s  %s  %s\n' "$(printf '%s\n' "$wins" | awk -F'\t' '{printf "  %-6s %4s%%  ↻ %s\n", $1, $2, $3}')" \
    "󰍛 $cpu%" "󰘚 $ram" "󰓅 $mem%" "󰂄 $bat%"
  sleep 5
done
