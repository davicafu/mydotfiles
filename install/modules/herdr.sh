# herdr (multiplexor de agentes de IA en la terminal). Formula de homebrew-core.
# Con la config de herdr/config.toml (tema, atajos prefix+u / prefix+shift+u) y el
# plugin local claude-usage: barra inferior y popup con el /usage de Claude Code.

herdr_desc() { echo "herdr orquestador de agentes de IA en TUI"; }
# Por defecto en todas las plataformas: gasta mucha menos memoria que Orca
herdr_supported() { return 0; }
herdr_default() { return 0; }

HERDR_PLUGIN_ID="local.claude-usage"
HERDR_PLUGIN_SRC="$DOTFILES/herdr/plugins/claude-usage"

# Puede estar instalado con su script en ~/.local/bin, sin brew
herdr_bin() { command -v herdr 2>/dev/null || { [[ -x "$HOME/.local/bin/herdr" ]] && echo "$HOME/.local/bin/herdr"; }; }
herdr_ok() { [[ -n "$(herdr_bin)" ]] || brew_satisfied herdr; }

# `herdr plugin list` imprime "- <id> (...) enabled [local:<ruta>]". Se guarda la
# salida en una variable: con pipefail, `grep -q` cerraría la tubería y fallaría.
herdr_plugin_linked() {
  local bin out; bin="$(herdr_bin)"
  [[ -n "$bin" ]] || return 1
  out="$("$bin" plugin list 2>/dev/null)" || return 1
  [[ "$out" == *"$HERDR_PLUGIN_ID"*"[local:$HERDR_PLUGIN_SRC]"* ]]
}

herdr_status() {
  combine_status \
    "$(status_of herdr_ok)" \
    "$(link_status "$DOTFILES/herdr/config.toml" "$CONFIG_DIR/herdr/config.toml")" \
    "$(status_of herdr_plugin_linked)"
}

herdr_install() {
  local bin
  if herdr_ok; then
    log_skip "herdr ya instalado"
  else
    brew_bundle herdr
  fi

  # El plugin va antes que la config: los atajos de la config lo referencian
  bin="$(herdr_bin)"
  if [[ -z "$bin" ]]; then
    log_warn "herdr no está en el PATH: enlaza el plugin con 'herdr plugin link $HERDR_PLUGIN_SRC'"
  elif herdr_plugin_linked; then
    log_skip "plugin $HERDR_PLUGIN_ID ya enlazado"
  else
    run "$bin" plugin link "$HERDR_PLUGIN_SRC" && log_ok "Plugin $HERDR_PLUGIN_ID enlazado"
  fi

  run mkdir -p "$CONFIG_DIR/herdr"
  link "$DOTFILES/herdr/config.toml" "$CONFIG_DIR/herdr/config.toml"
  # Si hay un servidor en marcha, recarga la config (atajos nuevos) sin reiniciarlo
  [[ -n "$bin" ]] && run "$bin" server reload-config >/dev/null 2>&1 || true
}
