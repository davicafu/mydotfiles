# Gentle Shell (workspace de agentes de IA sobre pi, de gentle-ai). Lo instala
# `gentle-ai shell install` en modo separate: su propio pi, gentle-ai fijado,
# Node y Engram en GENTLESHELL_TARGET, sin tocar ~/.pi ni el pi de la máquina,
# y los lanzadores gentle-shell y gs en ~/.local/bin.
#
# Requisitos del instalador: gentle-ai fuera del prefijo de Homebrew (módulo
# gentleai) y una carpeta padre privada (0700) para el destino; el home de
# macOS es 0750, por eso el destino va dentro de ~/.gentle-shell. Sin TUI:
# --inspect da la huella de la selección y --confirm la instala.
#
# La config del agente (PI_CODING_AGENT_DIR) queda en GENTLESHELL_TARGET/agent;
# ahí se enlaza AGENTS.md (agents_setup). Se actualiza desde el propio Gentle
# Shell (/gentle:status).

GENTLESHELL_TARGET="$HOME/.gentle-shell/shell"
GENTLESHELL_AGENT="$GENTLESHELL_TARGET/agent"

gentleshell_desc() { echo "Gentle Shell workspace de agentes sobre pi y gentle-ai"; }
gentleshell_supported() { [[ "$(os_kind)" == mac ]]; }
gentleshell_default() { return 0; }

gentleshell_ok() { [[ -x "$GENTLESHELL_TARGET/bin/gentle-shell" ]]; }

gentleshell_status() {
  if gentleshell_ok; then agents_setup_status gentleshell; else echo pending; fi
}

gentleshell_install() {
  local conf
  if gentleshell_ok; then
    log_skip "Gentle Shell ya instalado en $GENTLESHELL_TARGET"
  else
    gentleai_ok || gentleai_install
    run mkdir -p -m 700 "$(dirname "$GENTLESHELL_TARGET")"
    run chmod 700 "$(dirname "$GENTLESHELL_TARGET")"
    if [[ "$DRY_RUN" == 1 ]]; then
      log_info "[dry-run] gentle-ai shell install --target $GENTLESHELL_TARGET --mode separate"
    else
      conf="$("$GENTLEAI_BIN" shell install --target "$GENTLESHELL_TARGET" --mode separate --inspect |
        awk '/^Confirmation:/ {print $2}')"
      if [[ -z "$conf" ]]; then
        log_err "gentle-ai shell install --inspect no dio confirmación"
        return 1
      fi
      log_info "Instalando Gentle Shell en $GENTLESHELL_TARGET (tarda alrededor de un minuto)"
      run "$GENTLEAI_BIN" shell install --target "$GENTLESHELL_TARGET" --mode separate --confirm "$conf" </dev/null
      log_ok "Gentle Shell instalado: gentle-shell (o gs)"
    fi
  fi
  if gentleshell_ok; then
    agents_setup gentleshell
  fi
}
