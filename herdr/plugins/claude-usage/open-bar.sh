#!/bin/sh
# Abre (o enfoca, si ya existe) la barra inferior de uso y la deja a 2 filas.
bin=${HERDR_BIN_PATH:-herdr}
res=$("$bin" plugin pane open --plugin "$HERDR_PLUGIN_ID" --entrypoint bar \
  --placement split --direction down) || { printf '%s\n' "$res" >&2; exit 1; }
pane=$(printf '%s' "$res" | jq -r '.. | .pane_id? // empty' | head -1)
[ -n "$pane" ] && "$bin" pane resize --pane "$pane" --direction down --amount 0.95 >/dev/null 2>&1
printf '%s\n' "$res"
