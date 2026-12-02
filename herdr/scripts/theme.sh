#!/bin/sh
# Cambia el tema de herdr a uno de herdr/themes/*.toml (los mismos que tmux) y recarga.
# Uso: theme.sh [nombre|random]. Sin argumento: fzf para elegir (popup prefix+t).
# Sustituye el bloque entre "# >>> theme" y "# <<< theme" de herdr/config.toml.
# Trabaja sobre ~/.config/herdr (config.toml y themes/ son enlaces al repo que pone el
# instalador): escribe a través del enlace, así el cambio queda en el repo.
dir="$HOME/.config/herdr"
cfg="$dir/config.toml"
bin=${HERDR_BIN_PATH:-herdr}
names=$(ls "$dir/themes" | sed 's/\.toml$//')

case "${1-}" in
  "") pick=$(printf '%s\n' $names | fzf --reverse --prompt "tema> ") || exit 0 ;;
  random) pick=$(printf '%s\n' $names | awk 'BEGIN{srand()} {a[NR]=$0} END{print a[int(rand()*NR)+1]}') ;;
  *) pick=$1 ;;
esac
theme="$dir/themes/$pick.toml"
[ -f "$theme" ] || { echo "No existe el tema: $pick ($names)" >&2; exit 1; }

tmp=$(mktemp "${TMPDIR:-/tmp}/herdr-theme.XXXXXX") || exit 1
awk -v f="$theme" '
  /^# >>> theme/ { print; while ((getline l < f) > 0) print l; skip = 1; next }
  /^# <<< theme/ { skip = 0 }
  !skip
' "$cfg" > "$tmp" && cat "$tmp" > "$cfg"
rm -f "$tmp"
"$bin" server reload-config >/dev/null && echo "Tema: $pick"
