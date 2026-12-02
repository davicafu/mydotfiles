#!/bin/sh
# Abre en el navegador una PR del space activo (prefix+shift+v, en un popup de herdr).
# Usa la lista que guarda space-prs.sh: con una PR la abre directamente; con varias, fzf para
# elegir. Sin lista (aún no ha pasado space-prs.sh), la PR de la rama del pane activo.
cache="$HOME/.cache/herdr-space-prs/${HERDR_ACTIVE_WORKSPACE_ID-}.tsv"
rows=$(cat "$cache" 2>/dev/null)
n=$(printf '%s' "$rows" | grep -c .)

if [ "$n" -eq 0 ]; then
  cd "${HERDR_ACTIVE_PANE_CWD:-.}" 2>/dev/null && gh pr view --web >/dev/null 2>&1 && exit 0
  echo "Este space no tiene PRs."; sleep 1.5; exit 0
elif [ "$n" -eq 1 ]; then
  url=$(printf '%s\n' "$rows" | cut -f2)
else
  url=$(printf '%s\n' "$rows" | awk -F'\t' '{printf "%-22s %-45s %s\t%s\n", $1, $3, $4, $2}' |
    fzf --reverse --delimiter "$(printf '\t')" --with-nth 1 --prompt "PR> " \
        --header "enter: abrir en el navegador · esc: salir" | cut -f2)
fi
[ -n "$url" ] && open "$url"
