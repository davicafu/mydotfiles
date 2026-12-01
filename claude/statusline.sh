#!/bin/sh
# Barra de estado de Claude Code: modelo, effort y contexto, en una sola línea.
# El uso (5 h, semanal y Fable) ya no sale aquí: lo muestra la barra global de herdr
# (herdr/plugins/claude-usage), que lo lee de `claude -p "/usage"`.
# Dentro de Orca reenvía además el JSON a su hook, para que Orca siga mostrando su panel de uso.
payload=$(cat)

orca_hook="$HOME/.orca/agent-hooks/claude-statusline.sh"
if [ -n "${ORCA_PANE_KEY-}${ORCA_AGENT_PANE-}" ] && [ -x "$orca_hook" ]; then
  printf '%s' "$payload" | /bin/sh "$orca_hook" >/dev/null 2>&1 &
fi

printf '%s' "$payload" | jq -r '
  [
    ([.model.display_name, .effort.level] | map(select(. != null)) | join(" ") | select(. != "")),
    (.context_window.used_percentage // null | if . == null then empty else "ctx \(. | floor)%" end)
  ] | join(" · ")
' 2>/dev/null
