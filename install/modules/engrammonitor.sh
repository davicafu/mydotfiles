# engram-monitor (panel web para ver y editar la memoria de Engram: sesiones,
# observaciones, prompts y estadísticas). No tiene paquete ni releases: se
# clona en ENGRAMMONITOR_DIR y se ejecuta desde el código con pnpm. Habla con
# la API HTTP de Engram (127.0.0.1:7437) y, si no está arrancada, lanza
# `engram serve`; por eso instala engram con brew. Necesita Node >= 20 y pnpm.
# El comando engram-monitor (en ~/.local/bin) lo arranca en
# http://localhost:5173. Opcional: no viene marcado.

ENGRAMMONITOR_REPO="https://github.com/egdev6/engram-monitor.git"
ENGRAMMONITOR_DIR="$HOME/.local/share/engram-monitor"
ENGRAMMONITOR_BIN="$HOME/.local/bin/engram-monitor"

engrammonitor_desc() { echo "engram-monitor panel web de la memoria de Engram (opcional)"; }
engrammonitor_supported() { return 0; }
engrammonitor_default() { return 1; }

engrammonitor_ok() {
  [[ -d "$ENGRAMMONITOR_DIR/node_modules" && -x "$ENGRAMMONITOR_BIN" ]]
}

engrammonitor_status() {
  combine_status "$(status_of brew_satisfied engrammonitor)" "$(status_of engrammonitor_ok)"
}

engrammonitor_install() {
  if ! has pnpm || ! has node; then
    log_err "engram-monitor necesita Node >= 20 y pnpm (p. ej. con mise)"
    return 1
  fi
  brew_bundle engrammonitor
  git_clone "$ENGRAMMONITOR_REPO" "$ENGRAMMONITOR_DIR"
  if [[ -d "$ENGRAMMONITOR_DIR/node_modules" ]]; then
    log_skip "Dependencias de engram-monitor ya instaladas"
  else
    run pnpm --dir "$ENGRAMMONITOR_DIR" install
  fi
  if [[ -x "$ENGRAMMONITOR_BIN" ]]; then
    log_skip "$ENGRAMMONITOR_BIN ya existe"
  elif [[ "$DRY_RUN" == 1 ]]; then
    log_info "[dry-run] crear $ENGRAMMONITOR_BIN"
  else
    mkdir -p "$(dirname "$ENGRAMMONITOR_BIN")"
    printf '#!/bin/sh\n# Generado por mydotfiles (módulo engrammonitor)\nexec pnpm --dir "%s" dev "$@"\n' \
      "$ENGRAMMONITOR_DIR" >"$ENGRAMMONITOR_BIN"
    chmod +x "$ENGRAMMONITOR_BIN"
    log_ok "Comando engram-monitor (http://localhost:5173)"
  fi
}

# Además de engram (brew), trae lo último del repo y reinstala dependencias
engrammonitor_update() {
  brew_upgrade_brewfiles engrammonitor
  [[ -d "$ENGRAMMONITOR_DIR/.git" ]] || return 0
  run git -C "$ENGRAMMONITOR_DIR" pull --ff-only
  run pnpm --dir "$ENGRAMMONITOR_DIR" install
}
