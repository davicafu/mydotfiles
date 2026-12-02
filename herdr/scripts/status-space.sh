#!/bin/sh
# Abre de nuevo el space "status" con status-agent.sh, sin cambiar el foco (prefix+shift+s).
# Cierra antes los spaces "status" que haya, así el panel vuelve a quedar el último de la lista
# de agentes y carga el script actual.
bin=${HERDR_BIN_PATH:-herdr}
here=$(cd "$(dirname "$0")" && pwd)
"$bin" workspace list 2>/dev/null | jq -r '.result.workspaces[] | select(.label == "status") | .workspace_id' |
  while read -r ws; do "$bin" workspace close "$ws" >/dev/null 2>&1; done
res=$("$bin" workspace create --label status --cwd "$HOME" --no-focus) || exit 1
pane=$(printf '%s' "$res" | jq -r '.result.root_pane.pane_id')
"$bin" pane run "$pane" "exec sh $here/status-agent.sh" >/dev/null && echo "Panel de estado en $pane"
