#!/bin/sh
# Mueve los spaces "status" al final de la lista. El CLI no tiene `workspace move`: va por el socket
# (workspace.move_block sin ancla los deja al final).
bin=${HERDR_BIN_PATH:-herdr}
ids=$("$bin" workspace list | jq -c '[.result.workspaces[] | select(.label == "status") | .workspace_id]') || exit 1
[ "$ids" = "[]" ] && exit 0
printf '{"id":"status-last","method":"workspace.move_block","params":{"workspace_ids":%s}}\n' "$ids" |
  nc -U -w 2 "$HERDR_SOCKET_PATH" >/dev/null
