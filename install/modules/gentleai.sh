# gentle-ai (configurador de agentes de IA: engram, SDD, skills). Solo se
# instala el binario, no se ejecuta: `gentle-ai install` reescribe la config
# de cada agente (en opencode, la copia de ~/.config/opencode, no el repo).
#
# Se instala con el script oficial en modo binario en ~/.local/bin, no con
# brew: `gentle-ai shell install` (Gentle Shell) se niega a arrancar desde el
# prefijo de Homebrew, cuyas carpetas son escribibles por el grupo. El script
# comprueba el SHA-256 de la release. Si quedaba la fórmula de brew, se quita
# (taparía o sería tapada por la de ~/.local/bin, que va antes en el PATH).

GENTLEAI_REPO="Gentleman-Programming/gentle-ai"
GENTLEAI_BIN="$HOME/.local/bin/gentle-ai"
GENTLEAI_SCRIPT="https://raw.githubusercontent.com/$GENTLEAI_REPO/main/scripts/install.sh"

gentleai_desc() { echo "gentle-ai configurador de agentes de IA"; }
gentleai_supported() { return 0; }
gentleai_default() { return 0; }

gentleai_ok() { [[ -x "$GENTLEAI_BIN" ]]; }

gentleai_status() { status_of gentleai_ok; }

# Instala o actualiza a la última release
gentleai_fetch() {
  run bash -c "curl -fsSL '$GENTLEAI_SCRIPT' | bash -s -- --method binary --dir '$HOME/.local/bin'"
}

gentleai_install() {
  if has brew && brew list --formula gentle-ai >/dev/null 2>&1; then
    log_warn "gentle-ai estaba instalado con brew: se pasa a ~/.local/bin"
    run brew uninstall gentle-ai
    brew_cache_reset
  fi
  if gentleai_ok; then
    log_skip "gentle-ai ya instalado en $GENTLEAI_BIN"
  else
    gentleai_fetch
    log_ok "gentle-ai instalado en $GENTLEAI_BIN"
  fi
  log_info "gentle-ai no se ejecuta solo: gentle-ai install configura tus agentes (lo que escriba en ~/.config/opencode no vuelve al repo)"
}

# ── Actualización ────────────────────────────────────────────────────────────

gentleai_version() { "$GENTLEAI_BIN" --version 2>/dev/null | awk '{print $NF}'; }

# Última release: la redirección de /releases/latest (sin la API de GitHub,
# que limita las peticiones sin token)
gentleai_outdated_start() {
  gentleai_ok || return 0
  with_timeout 8 curl -fsSI -o /dev/null -w '%{redirect_url}' \
    "https://github.com/$GENTLEAI_REPO/releases/latest" 2>/dev/null |
    sed 's#.*/tag/v\{0,1\}##' >"$1/gentleai" &
}

gentleai_latest() { cat "$OUTDATED_DIR/gentleai" 2>/dev/null; }

gentleai_outdated() {
  local latest
  latest="$(gentleai_latest)"
  [[ -n "$latest" && "$latest" != "$(gentleai_version)" ]]
}

gentleai_update() {
  if ! gentleai_outdated; then
    log_skip "gentle-ai al día"
    return 0
  fi
  log_info "gentle-ai ($(gentleai_version)) < $(gentleai_latest)"
  gentleai_fetch
  log_ok "gentle-ai actualizado"
}
