# Claude Code (agente de programación de Anthropic). Script oficial en todas
# las plataformas: instala en ~/.local y se actualiza solo. Al instalarlo se
# conecta a las skills e instrucciones globales (agents_setup, módulo agents)
# a la barra de estado de claude/statusline.sh (modelo, effort, contexto y uso) y a los
# hooks de worktrees de claude/hooks (worktrees como spaces de herdr).

claude_desc() { echo "Claude Code agente de programación de IA"; }
claude_supported() { return 0; }
claude_default() { return 0; }

CLAUDE_STATUSLINE_SRC="$DOTFILES/claude/statusline.sh"
CLAUDE_STATUSLINE="$HOME/.claude/statusline.sh"
CLAUDE_STATUSLINE_CMD="~/.claude/statusline.sh"
CLAUDE_SETTINGS="$HOME/.claude/settings.json"

# Puede estar instalado con brew (cask claude-code), npm o el script
claude_ok() { has claude || [[ -x "$HOME/.local/bin/claude" ]]; }

# settings.json es de la máquina (lo escriben Claude Code, Orca...): no se
# enlaza, solo se le pone statusLine con jq sin tocar el resto.
claude_statusline_cmd() { jq -r '.statusLine.command // empty' "$CLAUDE_SETTINGS" 2>/dev/null; }
claude_statusline_set() { has jq && [[ "$(claude_statusline_cmd)" == "$CLAUDE_STATUSLINE_CMD" ]]; }

claude_statusline_status() {
  combine_status \
    "$(status_of brew_satisfied claude)" \
    "$(link_status "$CLAUDE_STATUSLINE_SRC" "$CLAUDE_STATUSLINE")" \
    "$(status_of claude_statusline_set)"
}

claude_statusline_install() {
  local current tmp
  brew_bundle claude
  link "$CLAUDE_STATUSLINE_SRC" "$CLAUDE_STATUSLINE"
  if claude_statusline_set; then
    log_skip "statusLine de Claude Code ya configurada"
    return 0
  fi
  if ! has jq && [[ "$DRY_RUN" != 1 ]]; then
    log_warn "Falta jq: no se configura la statusLine de Claude Code"
    return 0
  fi
  current="$(claude_statusline_cmd)"
  if [[ -n "$current" ]] && ! confirm "~/.claude/settings.json ya tiene otra statusLine. ¿Reemplazarla por la del repo?"; then
    log_warn "statusLine de Claude Code sin cambiar"
    return 0
  fi
  run mkdir -p "$(dirname "$CLAUDE_SETTINGS")"
  [[ -f "$CLAUDE_SETTINGS" ]] || run sh -c "echo '{}' > \"$CLAUDE_SETTINGS\""
  [[ -f "$CLAUDE_SETTINGS" ]] && run cp "$CLAUDE_SETTINGS" "$CLAUDE_SETTINGS.backup-$TIMESTAMP"
  tmp="$CLAUDE_SETTINGS.tmp-$TIMESTAMP"
  run sh -c "jq --arg c '$CLAUDE_STATUSLINE_CMD' '.statusLine = {type: \"command\", command: \$c}' \"$CLAUDE_SETTINGS\" > \"$tmp\" && mv \"$tmp\" \"$CLAUDE_SETTINGS\""
  log_ok "statusLine de Claude Code → $CLAUDE_STATUSLINE_CMD (backup en settings.json.backup-$TIMESTAMP)"
}

# Hooks WorktreeCreate/WorktreeRemove (claude/hooks): en una sesión dentro de herdr, los
# worktrees de Claude se crean y borran con herdr (salen como spaces); fuera de herdr y en
# subagentes, con git como hace Claude. Se enlazan a ~/.claude/hooks y se añaden a
# settings.json con jq sin tocar el resto de hooks.
CLAUDE_HOOKS_SRC="$DOTFILES/claude/hooks"
CLAUDE_HOOKS="$HOME/.claude/hooks"
CLAUDE_WT_CREATE_CMD='sh ~/.claude/hooks/worktree-create.sh'
CLAUDE_WT_REMOVE_CMD='sh ~/.claude/hooks/worktree-remove.sh'

claude_hooks_set() {
  has jq && jq -e --arg c "$CLAUDE_WT_CREATE_CMD" --arg r "$CLAUDE_WT_REMOVE_CMD" '
    ([.hooks.WorktreeCreate[]?.hooks[]?.command] | index($c)) != null and
    ([.hooks.WorktreeRemove[]?.hooks[]?.command] | index($r)) != null' "$CLAUDE_SETTINGS" >/dev/null 2>&1
}

claude_hooks_status() {
  combine_status \
    "$(link_status "$CLAUDE_HOOKS_SRC/worktree-create.sh" "$CLAUDE_HOOKS/worktree-create.sh")" \
    "$(link_status "$CLAUDE_HOOKS_SRC/worktree-remove.sh" "$CLAUDE_HOOKS/worktree-remove.sh")" \
    "$(status_of claude_hooks_set)"
}

claude_hooks_install() {
  local tmp other
  run mkdir -p "$CLAUDE_HOOKS"
  link "$CLAUDE_HOOKS_SRC/worktree-create.sh" "$CLAUDE_HOOKS/worktree-create.sh"
  link "$CLAUDE_HOOKS_SRC/worktree-remove.sh" "$CLAUDE_HOOKS/worktree-remove.sh"
  if claude_hooks_set; then
    log_skip "Hooks de worktrees de Claude Code ya configurados"
    return 0
  fi
  if ! has jq && [[ "$DRY_RUN" != 1 ]]; then
    log_warn "Falta jq: no se configuran los hooks de worktrees de Claude Code"
    return 0
  fi
  # Solo puede haber un WorktreeCreate útil (devuelve la ruta): si hay otro, se pregunta
  other="$(jq -r --arg c "$CLAUDE_WT_CREATE_CMD" '[.hooks.WorktreeCreate[]?.hooks[]?.command | select(. != $c)] | first // empty' "$CLAUDE_SETTINGS" 2>/dev/null)"
  if [[ -n "$other" ]] && ! confirm "settings.json ya tiene un hook WorktreeCreate ($other). ¿Reemplazarlo por el del repo?"; then
    log_warn "Hooks de worktrees de Claude Code sin cambiar"
    return 0
  fi
  run mkdir -p "$(dirname "$CLAUDE_SETTINGS")"
  [[ -f "$CLAUDE_SETTINGS" ]] || run sh -c "echo '{}' > \"$CLAUDE_SETTINGS\""
  [[ -f "$CLAUDE_SETTINGS" ]] && run cp "$CLAUDE_SETTINGS" "$CLAUDE_SETTINGS.backup-$TIMESTAMP"
  tmp="$CLAUDE_SETTINGS.tmp-$TIMESTAMP"
  run sh -c "jq --arg c '$CLAUDE_WT_CREATE_CMD' --arg r '$CLAUDE_WT_REMOVE_CMD' '
    .hooks.WorktreeCreate = [{hooks: [{type: \"command\", command: \$c, timeout: 120}]}]
    | .hooks.WorktreeRemove = [{hooks: [{type: \"command\", command: \$r, timeout: 120}]}]' \"$CLAUDE_SETTINGS\" > \"$tmp\" && mv \"$tmp\" \"$CLAUDE_SETTINGS\""
  log_ok "Hooks de worktrees de Claude Code (herdr) en settings.json (backup en settings.json.backup-$TIMESTAMP)"
}

# Instalado pero sin conectar a las skills, instrucciones, barra de estado o hooks: parcial
claude_status() {
  if claude_ok; then
    combine_status "$(agents_setup_status claude)" "$(claude_statusline_status)" "$(claude_hooks_status)"
  else
    echo pending
  fi
}

claude_install() {
  if claude_ok; then
    log_skip "Claude Code ya instalado"
  else
    run bash -c 'curl -fsSL https://claude.ai/install.sh | bash'
    log_ok "Claude Code instalado en ~/.local/bin (inicia sesión con: claude)"
  fi
  agents_setup claude
  claude_statusline_install
  claude_hooks_install
}
