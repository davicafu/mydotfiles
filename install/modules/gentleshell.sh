# Gentle Shell (workspace de agentes de IA sobre pi, de gentle-ai). Lo instala
# `gentle-ai shell install` en modo separate: su propio pi, gentle-ai fijado,
# Node y Engram en GENTLESHELL_TARGET, sin tocar ~/.pi ni el pi de la máquina,
# y los lanzadores gentle-shell y gs en ~/.local/bin.
#
# El instalador es `gentle-ai shell install`: se baja el binario de gentle-ai
# con su script oficial (modo binario, comprueba el SHA-256) a una carpeta
# temporal, se usa y se borra; Gentle Shell trae su propio gentle-ai. No vale
# el de brew: se niega a arrancar desde el prefijo de Homebrew. El destino
# necesita una carpeta padre privada (0700); el home de macOS es 0750, por eso
# va dentro de ~/.gentle-shell. Sin TUI: --inspect da la huella de la
# selección y --confirm la instala.
#
# Con Claude Code en la máquina, ofrece pi-claude-subscription: los modelos
# de Claude en Gentle Shell con la suscripción Pro/Max, a través del Agent SDK
# y el login de Claude Code (no carga ~/.claude/settings.json ni sus hooks).
# Es opcional y no cuenta en el estado: el uso queda sujeto a los términos del
# plan y Anthropic puede cambiar cómo lo factura.
#
# La config del agente (PI_CODING_AGENT_DIR) queda en GENTLESHELL_TARGET/agent;
# ahí se enlaza AGENTS.md (agents_setup). Se actualiza desde el propio Gentle
# Shell (/gentle:status).

# Carpeta base configurable (GENTLESHELL_DIR o --gentleshell-dir); el destino
# es su subcarpeta shell, porque el instalador exige que el padre del destino
# sea privado (0700) y el home de macOS es 0750. La base no puede ser el home.
gentleshell_set_dir() {
  GENTLESHELL_DIR="${1%/}"
  GENTLESHELL_TARGET="$GENTLESHELL_DIR/shell"
  GENTLESHELL_AGENT="$GENTLESHELL_TARGET/agent"
}
gentleshell_set_dir "${GENTLESHELL_DIR:-$HOME/.gentle-shell}"
GENTLEAI_SCRIPT="https://raw.githubusercontent.com/Gentleman-Programming/gentle-ai/main/scripts/install.sh"

gentleshell_desc() { echo "Gentle Shell workspace de agentes sobre pi"; }
gentleshell_supported() { [[ "$(os_kind)" == mac ]]; }
gentleshell_default() { return 0; }

GENTLESHELL_CLAUDE_PKG="pi-claude-subscription"

gentleshell_ok() { [[ -x "$GENTLESHELL_TARGET/bin/gentle-shell" ]]; }

# Finder deja .DS_Store en las carpetas que abres, y Gentle Shell se niega a
# arrancar si encuentra en su instalación algo que no puso él ("global
# provision refused: foreign or nonphysical object"). Sale como conflicto y la
# instalación los borra. Hasta 8 niveles, para que status siga siendo rápido.
gentleshell_dsstore() {
  [[ -n "$(find "$GENTLESHELL_DIR" -maxdepth 8 -name .DS_Store -print -quit 2>/dev/null)" ]]
}

gentleshell_status() {
  if ! gentleshell_ok; then
    echo pending
  elif gentleshell_dsstore; then
    echo conflict
  else
    agents_setup_status gentleshell
  fi
}

# Instala con un gentle-ai temporal en $1
gentleshell_run_installer() {
  local bin="$1/gentle-ai" conf
  curl -fsSL "$GENTLEAI_SCRIPT" | bash -s -- --method binary --dir "$1"
  conf="$("$bin" shell install --target "$GENTLESHELL_TARGET" --mode separate --inspect |
    awk '/^Confirmation:/ {print $2}')"
  if [[ -z "$conf" ]]; then
    log_err "gentle-ai shell install --inspect no dio confirmación"
    return 1
  fi
  log_info "Instalando Gentle Shell en $GENTLESHELL_TARGET (tarda alrededor de un minuto)"
  run "$bin" shell install --target "$GENTLESHELL_TARGET" --mode separate --confirm "$conf" </dev/null
}

gentleshell_install() {
  local tmp rc=0
  if gentleshell_ok; then
    log_skip "Gentle Shell ya instalado en $GENTLESHELL_TARGET"
    if gentleshell_dsstore; then
      log_warn "Hay .DS_Store de Finder en $GENTLESHELL_DIR: Gentle Shell no arranca con ellos"
      run find "$GENTLESHELL_DIR" -name .DS_Store -delete
      log_ok ".DS_Store borrados"
    fi
  else
    if [[ "$GENTLESHELL_DIR" == "$HOME" || -z "$GENTLESHELL_DIR" ]]; then
      log_err "La carpeta de Gentle Shell no puede ser el home (se pone en 0700): usa p. ej. ~/.gentleshell"
      return 1
    fi
    run mkdir -p -m 700 "$GENTLESHELL_DIR"
    run chmod 700 "$GENTLESHELL_DIR"
    if [[ "$DRY_RUN" == 1 ]]; then
      log_info "[dry-run] gentle-ai (temporal) shell install --target $GENTLESHELL_TARGET --mode separate"
    else
      tmp="$(mktemp -d "${TMPDIR:-/tmp}/mydotfiles-gentleai.XXXXXX")"
      gentleshell_run_installer "$tmp" || rc=$?
      rm -rf "$tmp"
      [[ "$rc" == 0 ]] || return "$rc"
      log_ok "Gentle Shell instalado: gentle-shell (o gs)"
    fi
  fi
  if gentleshell_ok; then
    agents_setup gentleshell
    gentleshell_claude
  fi
}

gentleshell_claude_ok() {
  command grep "$GENTLESHELL_CLAUDE_PKG" "$GENTLESHELL_AGENT/settings.json" >/dev/null 2>&1
}

gentleshell_claude() {
  if gentleshell_claude_ok; then
    log_skip "$GENTLESHELL_CLAUDE_PKG ya instalado en Gentle Shell"
    return 0
  fi
  claude_ok || return 0
  confirm "¿Instalar $GENTLESHELL_CLAUDE_PKG (Claude en Gentle Shell con tu suscripción Pro/Max)?" || return 0
  run "$GENTLESHELL_TARGET/bin/pi" install "npm:$GENTLESHELL_CLAUDE_PKG"
  log_ok "$GENTLESHELL_CLAUDE_PKG instalado: en Gentle Shell, /model claude-sdk/... (con claude ya logueado)"
}
