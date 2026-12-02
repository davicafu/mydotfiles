#!/bin/sh
# Hook WorktreeRemove de Claude Code: borra un worktree que creó worktree-create.sh.
# Claude solo lo llama cuando ya ha decidido borrar (sin cambios, o tras preguntarte).
# Con space en herdr: `herdr worktree remove`, que cierra también el space. Si no: git.
# Las ramas se quedan (como al borrar desde herdr); `git branch -d` cuando estén mergeadas.
input=$(cat)
path=$(printf '%s' "$input" | jq -r '.worktree_path')
[ -d "$path" ] || exit 0

if command -v herdr >/dev/null 2>&1; then
  ws=$(herdr worktree list --cwd "$path" 2>/dev/null |
    jq -r --arg p "$path" '.result.worktrees[]? | select(.path == $p) | .open_workspace_id // empty')
  if [ -n "$ws" ]; then
    herdr worktree remove --workspace "$ws" --force >&2 && exit 0
  fi
fi
git -C "$path" worktree remove --force "$path" >&2
