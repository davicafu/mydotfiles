#!/bin/sh
# Hook WorktreeCreate de Claude Code (claude --worktree, EnterWorktree, sesiones en segundo plano,
# subagentes con isolation: "worktree"). Sustituye el `git worktree add` de Claude:
# - Sesión principal dentro de herdr: `herdr worktree create`, así el worktree sale como space
#   (en worktrees.directory de herdr/config.toml) y my-tasks lo ve por `herdr worktree list`.
# - Subagentes (traen agent_id) o fuera de herdr: git, en <repo>/.claude/worktrees/<name>, como
#   hace Claude por defecto, para no llenar el sidebar de spaces de subagentes.
# Rama: <name> en herdr, worktree-<name> en .claude/worktrees (el nombre por defecto de Claude).
# Base: la rama por defecto del remoto (origin/HEAD) si existe, si no HEAD.
# Claude lee la última línea de stdout como ruta; todo lo demás va a stderr.
set -e
input=$(cat)
name=$(printf '%s' "$input" | jq -r '.name')
cwd=$(printf '%s' "$input" | jq -r '.cwd')
agent=$(printf '%s' "$input" | jq -r '.agent_id // empty')

# Raíz del repo principal aunque la sesión ya esté dentro de otro worktree
common=$(git -C "$cwd" rev-parse --path-format=absolute --git-common-dir)
root=$(dirname "$common")
base=$(git -C "$root" symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null || echo HEAD)

if [ "${HERDR_ENV-}" = 1 ] && [ -z "$agent" ] && command -v herdr >/dev/null 2>&1; then
  res=$(herdr worktree create --cwd "$root" --branch "$name" --base "$base" --label "$name" --no-focus)
  path=$(printf '%s' "$res" | jq -r '.result.workspace.worktree.checkout_path // empty')
  [ -n "$path" ] || { printf '%s\n' "$res" >&2; exit 1; }
else
  path="$root/.claude/worktrees/$name"
  git -C "$root" worktree add -b "worktree-$name" "$path" "$base" >&2
fi

# .worktreeinclude: Claude no lo procesa cuando hay hook, así que se copian aquí los ficheros
# ignorados por git que encajen (p. ej. .env).
if [ -f "$root/.worktreeinclude" ]; then
  git -C "$root" ls-files --others --ignored --exclude-from=.worktreeinclude | while read -r f; do
    mkdir -p "$path/$(dirname "$f")" && cp -p "$root/$f" "$path/$f"
  done >&2
fi

printf '%s\n' "$path"
