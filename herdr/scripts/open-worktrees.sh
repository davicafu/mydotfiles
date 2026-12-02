#!/bin/sh
# Abre como spaces los worktrees del repo del space activo que aún no tienen uno.
# Popup de herdr (prefix+shift+o): fzf con selección múltiple (tab), enter abre.
# Herdr solo enseña como space un worktree abierto desde herdr; los de Claude Code, Orca o
# `git worktree add` existen en disco pero no aparecen hasta abrirlos aquí.
bin=${HERDR_BIN_PATH:-herdr}

list=$("$bin" worktree list ${HERDR_ACTIVE_WORKSPACE_ID:+--workspace "$HERDR_ACTIVE_WORKSPACE_ID"} 2>/dev/null) ||
  list=$("$bin" worktree list --cwd "$HOME/code/factorial" 2>/dev/null) ||
  { echo "El space activo no está en un repo git."; sleep 2; exit 1; }

rows=$(printf '%s' "$list" | jq -r '
  .result.worktrees[]
  | select(.open_workspace_id == null and .is_linked_worktree and (.is_prunable | not)
           and (.path | startswith("/private/tmp") | not))
  | "\(.branch // "(detached)")\t\(.path)"')
[ -n "$rows" ] || { echo "Todos los worktrees de este repo ya tienen space."; sleep 2; exit 0; }

picked=$(printf '%s\n' "$rows" | column -t -s "$(printf '\t')" |
  fzf --multi --reverse --prompt "worktree> " \
      --header "tab: marcar varios · enter: abrir como space · esc: salir") || exit 0

printf '%s\n' "$picked" | awk '{print $NF}' | while read -r path; do
  if "$bin" worktree open --path "$path" --no-focus >/dev/null 2>&1; then
    echo "abierto: $path"
  else
    echo "error:   $path"
  fi
done
sleep 1
