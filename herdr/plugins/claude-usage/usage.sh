#!/bin/sh
# Muestra el /usage completo de Claude Code en un popup; cualquier tecla lo cierra.
# `claude -p "/usage"` es un comando local: no llama al modelo ni gasta cuota.
# Arranque limpio (sin MCP, ajustes ni sesión en disco), ~1,3 s.
orange=$(printf '\033[38;5;173m'); dim=$(printf '\033[2m'); off=$(printf '\033[0m')

printf '%s✻ Claude /usage%s\n\n' "$orange" "$off"
cd /tmp && claude -p "/usage" --strict-mcp-config --mcp-config '{"mcpServers":{}}' \
  --setting-sources "" --no-session-persistence 2>/dev/null | grep -v '^Warning:'
printf '\n%s(cualquier tecla para cerrar)%s' "$dim" "$off"
stty -echo -icanon 2>/dev/null; dd bs=1 count=1 >/dev/null 2>&1; stty sane 2>/dev/null
