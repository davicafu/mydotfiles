#!/bin/sh
# Barra de estado de Claude Code: modelo, effort y contexto, en una sola línea.
# El uso (5 h, semanal) no sale aquí: se guarda en ~/.cache/claude-usage/status.json para la
# barra de pestañas de herdr (herdr/scripts/usage-line.sh).
# Dentro de herdr publica además modelo y contexto como metadatos del pane ($model, $ctx).
# Dentro de Orca reenvía además el JSON a su hook, para que Orca siga mostrando su panel de uso.
payload=$(cat)

orca_hook="$HOME/.orca/agent-hooks/claude-statusline.sh"
if [ -n "${ORCA_PANE_KEY-}${ORCA_AGENT_PANE-}" ] && [ -x "$orca_hook" ]; then
  printf '%s' "$payload" | /bin/sh "$orca_hook" >/dev/null 2>&1 &
fi

# Límites de la cuenta: los mismos en todas las sesiones, pero una sesión parada sigue pasando
# los de su última respuesta. Por ventana: gana el reinicio más tardío y, con el mismo reinicio,
# el porcentaje más alto.
cache="$HOME/.cache/claude-usage"
if printf '%s' "$payload" | grep -q '"rate_limits"'; then
  old=$(cat "$cache/status.json" 2>/dev/null); old=${old:-null}
  mkdir -p "$cache" && tmp=$(mktemp "$cache/.status.XXXXXX") &&
    printf '%s' "$payload" | jq -c --argjson old "$old" '
      def pick($a; $b):
        if $a == null then $b elif $b == null then $a
        elif ($a.resets_at // 0) != ($b.resets_at // 0) then
          (if ($a.resets_at // 0) > ($b.resets_at // 0) then $a else $b end)
        elif $a.used_percentage >= $b.used_percentage then $a else $b end;
      {at: now, rate_limits: {
        five_hour: pick(.rate_limits.five_hour; $old.rate_limits.five_hour),
        seven_day: pick(.rate_limits.seven_day; $old.rate_limits.seven_day)}}' > "$tmp" 2>/dev/null &&
    mv -f "$tmp" "$cache/status.json" || rm -f "${tmp-}"
fi

line=$(printf '%s' "$payload" | jq -r '
  [
    ([.model.display_name, .effort.level] | map(select(. != null)) | join(" ") | select(. != "")),
    (.context_window.used_percentage // null | if . == null then empty else "ctx \(. | floor)%" end)
  ] | join(" · ")
' 2>/dev/null)

if [ -n "${HERDR_PANE_ID-}" ] && command -v herdr >/dev/null 2>&1; then
  ctx=$(printf '%s' "$payload" | jq -r '.context_window.used_percentage // empty | floor' 2>/dev/null)
  # Prefijo invisible (U+2060) para el color en herdr: uno ≥70 %, dos ≥90 %.
  wj=$(printf '\342\201\240'); mark=""
  [ "${ctx:-0}" -ge 70 ] && mark=$wj; [ "${ctx:-0}" -ge 90 ] && mark=$wj$wj
  model=$(printf '%s' "$payload" | jq -r '[.model.display_name, .effort.level] | map(select(. != null)) | join(" ")' 2>/dev/null)
  ( herdr pane report-metadata "$HERDR_PANE_ID" --source claude-statusline \
      ${model:+--token "model=$model"} ${ctx:+--token "ctx=$mark""ctx $ctx%"} --ttl-ms 1800000 >/dev/null 2>&1 & )
fi

printf '%s\n' "$line"
