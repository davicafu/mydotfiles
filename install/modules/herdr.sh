# herdr (multiplexor de agentes de IA en la terminal). Formula de homebrew-core.
# Con la config de herdr/config.toml (atajos, barra de pestañas, filas del sidebar, temas de
# herdr/themes), los scripts de herdr/scripts (uso de Claude, PRs por space, panel de estado,
# worktrees, navegación; necesitan jq, fzf y gh), los plugins locales claude-usage (popup con el
# /usage de Claude Code, prefix+u) y status-last (deja el space status el último), y la integración oficial de herdr con Claude Code (hook
# SessionStart que informa a herdr del estado del agente).

herdr_desc() { echo "herdr orquestador de agentes de IA en TUI"; }
# Por defecto en todas las plataformas: gasta mucha menos memoria que Orca
herdr_supported() { return 0; }
herdr_default() { return 0; }

# Cada plugin de herdr/plugins/<nombre> tiene el id local.<nombre>
HERDR_PLUGINS="claude-usage status-last"

# Puede estar instalado con su script en ~/.local/bin, sin brew
herdr_bin() { command -v herdr 2>/dev/null || { [[ -x "$HOME/.local/bin/herdr" ]] && echo "$HOME/.local/bin/herdr"; }; }
herdr_ok() { [[ -n "$(herdr_bin)" ]] || brew_satisfied herdr; }

# `herdr plugin list` imprime "- <id> (...) enabled [local:<ruta>]". Se guarda la
# salida en una variable: con pipefail, `grep -q` cerraría la tubería y fallaría.
herdr_plugin_linked() {
  local bin out; bin="$(herdr_bin)"
  [[ -n "$bin" ]] || return 1
  out="$("$bin" plugin list 2>/dev/null)" || return 1
  [[ "$out" == *"local.$1"*"[local:$DOTFILES/herdr/plugins/$1]"* ]]
}

herdr_plugins_linked() {
  local p
  for p in $HERDR_PLUGINS; do herdr_plugin_linked "$p" || return 1; done
}

# `herdr integration status` imprime "claude: current (vN) (...)" cuando está al día
herdr_claude_integration_ok() {
  local bin out; bin="$(herdr_bin)"
  [[ -n "$bin" ]] || return 1
  out="$("$bin" integration status 2>/dev/null)" || return 1
  [[ "$out" == *"claude: current"* ]]
}

herdr_status() {
  combine_status \
    "$(status_of herdr_ok)" \
    "$(link_status "$DOTFILES/herdr/config.toml" "$CONFIG_DIR/herdr/config.toml")" \
    "$(link_status "$DOTFILES/herdr/scripts" "$CONFIG_DIR/herdr/scripts")" \
    "$(link_status "$DOTFILES/herdr/themes" "$CONFIG_DIR/herdr/themes")" \
    "$(status_of herdr_plugins_linked)"
}

herdr_install() {
  local bin
  if herdr_ok; then
    log_skip "herdr ya instalado"
  else
    brew_bundle herdr
  fi

  # Los plugins van antes que la config: los atajos de la config los referencian
  bin="$(herdr_bin)"
  local p
  for p in $HERDR_PLUGINS; do
    if [[ -z "$bin" ]]; then
      log_warn "herdr no está en el PATH: enlaza el plugin con 'herdr plugin link $DOTFILES/herdr/plugins/$p'"
    elif herdr_plugin_linked "$p"; then
      log_skip "plugin local.$p ya enlazado"
    else
      run "$bin" plugin link "$DOTFILES/herdr/plugins/$p" && log_ok "Plugin local.$p enlazado"
    fi
  done

  # Integración oficial con Claude Code: solo si Claude está instalado. La de los worktrees
  # (claude/hooks) la pone el módulo claude.
  if [[ -n "$bin" ]] && { has claude || [[ -x "$HOME/.local/bin/claude" ]]; }; then
    if herdr_claude_integration_ok; then
      log_skip "Integración de herdr con Claude Code ya al día"
    else
      run "$bin" integration install claude && log_ok "Integración de herdr con Claude Code instalada"
    fi
  fi

  local tool missing=""
  for tool in jq fzf gh; do has "$tool" || missing="$missing $tool"; done
  [[ -z "$missing" ]] || log_warn "Faltan para los scripts de herdr/scripts:$missing"

  # scripts/ y themes/ antes que la config: config.toml los llama por ~/.config/herdr/...,
  # así no depende de dónde esté clonado el repo
  run mkdir -p "$CONFIG_DIR/herdr"
  link "$DOTFILES/herdr/scripts" "$CONFIG_DIR/herdr/scripts"
  link "$DOTFILES/herdr/themes" "$CONFIG_DIR/herdr/themes"
  link "$DOTFILES/herdr/config.toml" "$CONFIG_DIR/herdr/config.toml"
  # Si hay un servidor en marcha, recarga la config (atajos nuevos) sin reiniciarlo
  [[ -n "$bin" ]] && run "$bin" server reload-config >/dev/null 2>&1 || true
}
