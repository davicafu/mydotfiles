#!/bin/sh
# Navegación con Alt como en tmux (los atajos de herdr admiten una sola tecla por acción, así que
# los Alt van como comandos y prefix+h/j/k/l siguen igual):
#   nav.sh pane left|right|up|down   pane vecino del activo
#   nav.sh tab prev|next             pestaña anterior o siguiente del space activo (cíclico)
# Ghostty manda Option+h/j/k/l/f como Alt y deja pasar Option+flechas (ver ghostty/config).
bin=${HERDR_BIN_PATH:-herdr}
[ -f "$HOME/.cache/herdr-nav.debug" ] && echo "$(date +%T) $*" >> "$HOME/.cache/herdr-nav.debug"
case $1 in
  pane) "$bin" pane focus --direction "$2" ${HERDR_ACTIVE_PANE_ID:+--pane "$HERDR_ACTIVE_PANE_ID"} >/dev/null 2>&1 ;;
  tab)
    ws=${HERDR_ACTIVE_WORKSPACE_ID-}; cur=${HERDR_ACTIVE_TAB_ID-}
    [ -n "$ws" ] && [ -n "$cur" ] || exit 0
    id=$("$bin" tab list --workspace "$ws" 2>/dev/null | jq -r --arg cur "$cur" --arg dir "$2" '
      [.result.tabs[].tab_id] as $t | ($t | index($cur)) as $i
      | if $i == null then empty
        elif $dir == "next" then $t[($i + 1) % ($t | length)]
        else $t[($i - 1 + ($t | length)) % ($t | length)] end')
    [ -n "$id" ] && "$bin" tab focus "$id" >/dev/null 2>&1 ;;
esac
