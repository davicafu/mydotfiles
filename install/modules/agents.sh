# AI Agents: skills personales (agents/skills) e instrucciones globales
# (agents/AGENTS.md) para todos los repos y todos los agentes.
#
# Base común: cada skill se copia a ~/.agents/skills/<skill> (layout de
# `npx skills add -g`) y agents/AGENTS.md se enlaza en ~/.agents/AGENTS.md.
# Las skills se copian una vez y no se refrescan, como la config de opencode:
# lo que cambies en la máquina se pasa al repo a mano. AGENTS.md es un enlace:
# los cambios del repo llegan solos.
#
# Encima, cada agente se conecta a esa base a su manera (agents_setup):
#   claude       enlaza cada skill en ~/.claude/skills y añade una línea que
#                importa agents/AGENTS.md a ~/.claude/CLAUDE.md, que es de
#                cada máquina (Claude Code no lee AGENTS.md)
#   opencode     lee ~/.agents/skills y carga ~/.agents/AGENTS.md por
#                `instructions` en opencode.json (variante repo) o con
#                AGENTS.md enlazado en ~/.config/opencode (variante limpia)
#   pi           lee ~/.agents/skills; AGENTS.md enlazado en ~/.pi/agent
#   gentleshell  igual que pi, en ~/.gentle-shell/agent
# Los módulos claude, opencode y gentleshell lo hacen al instalarse; este
# módulo lo hace para todos los agentes que encuentre, también los que no
# instaló este repo. Un AGENTS.md que ya existe no se toca. El AGENTS.md de
# cada proyecto manda sobre estas instrucciones.
#
# Packs de skills de terceros (AGENTS_PACKS) no van en el repo: se instalan
# con el CLI de skills.sh (npx skills, necesita Node) para todos los agentes de
# la máquina a la vez, igual en todos: la copia queda en ~/.agents/skills
# (opencode, pi y Gentle Shell) y skills.sh la enlaza en ~/.claude/skills
# para Claude Code. Se ofrecen en una lista, con las que faltan marcadas, una
# vez por ejecución y al final de todo (agents_post_install), cuando ya están
# instalados todos los agentes de esa ejecución; si ya están, se actualizan. Un pack con requisito (p. ej. go) solo se ofrece si
# está instalado.

AGENTS_MD="$DOTFILES/agents/AGENTS.md"
CLAUDE_MD="$HOME/.claude/CLAUDE.md"
CLAUDE_IMPORT="@$AGENTS_MD"
# id|nombre|repo para skills.sh|skills del repo (vacío: todas)|skill que
# indica que ya está|comando requerido (opcional)
AGENTS_PACKS='mattpocock|Matt Pocock|mattpocock/skills|tdd diagnosing-bugs codebase-design domain-modeling grilling prototype research wizard pr handoff writing-for-agents|codebase-design|
findskills|find-skills (skills.sh)|vercel-labs/skills|find-skills|find-skills|
ponytail|Ponytail|DietrichGebert/ponytail||ponytail|
impeccable|Impeccable|pbakaus/impeccable|impeccable|impeccable|
frontend|diseño frontend (Anthropic)|anthropics/skills|frontend-design|frontend-design|
web|React y web (Vercel)|vercel-labs/agent-skills|vercel-react-best-practices web-design-guidelines vercel-composition-patterns|vercel-react-best-practices|node
golang|Go (samber)|samber/cc-skills-golang||golang-testing|go
tauri|Tauri v2|nodnarbnitram/claude-code-extensions|tauri-v2|tauri-v2|cargo'
AGENTS_ALL="claude opencode pi gentleshell"

agents_desc() { echo "AI Agents skills e instrucciones para todos los agentes"; }
agents_supported() { return 0; }
agents_default() { return 0; }

agents_skills() {
  local d
  for d in "$DOTFILES"/agents/skills/*/; do
    basename "$d"
  done
}

# Agentes de la máquina. claude_ok y gentleshell_ok vienen de sus módulos y
# miran también ~/.local/bin, que justo tras instalar aún no está en el PATH.
agents_present() {
  case "$1" in
    claude) claude_ok || [[ -d "$HOME/.claude" ]] ;;
    opencode) has opencode || [[ -d "$CONFIG_DIR/opencode" ]] ;;
    pi) has pi || [[ -d "$HOME/.pi/agent" ]] ;;
    gentleshell) gentleshell_ok || [[ -d "$HOME/.gentle-shell/agent" ]] ;;
  esac
}

# ── Base común ───────────────────────────────────────────────────────────────

agents_base_status() {
  local s states=""
  for s in $(agents_skills); do
    states="$states $(status_of test -f "$HOME/.agents/skills/$s/SKILL.md")"
  done
  # shellcheck disable=SC2086
  combine_status $states "$(link_status "$AGENTS_MD" "$HOME/.agents/AGENTS.md")"
}

agents_base_install() {
  local s copy
  for s in $(agents_skills); do
    copy="$HOME/.agents/skills/$s"
    if [[ -e "$copy" || -L "$copy" ]]; then
      log_skip "$copy ya existe"
    else
      run mkdir -p "$(dirname "$copy")"
      run cp -R "$DOTFILES/agents/skills/$s" "$copy"
      log_ok "Copiada $copy"
    fi
  done
  agents_link_md "$HOME/.agents/AGENTS.md"
}

# Como link(), pero un AGENTS.md que ya existe es del usuario: no se reemplaza
agents_link_md() {
  local dst="$1"
  case "$(link_status "$AGENTS_MD" "$dst")" in
    ok) log_skip "$dst ya enlazado" ;;
    conflict) log_warn "$dst ya existe: no se toca (para usar el del repo, enlázalo a $AGENTS_MD)" ;;
    *)
      run mkdir -p "$(dirname "$dst")"
      run ln -s "$AGENTS_MD" "$dst"
      log_ok "$dst → $AGENTS_MD"
      ;;
  esac
}

# ── Claude Code ──────────────────────────────────────────────────────────────

agents_claude_md_ok() { [[ -f "$CLAUDE_MD" ]] && grep -qxF "$CLAUDE_IMPORT" "$CLAUDE_MD"; }

agents_claude_status() {
  local s states=""
  for s in $(agents_skills); do
    states="$states $(status_of test -f "$HOME/.claude/skills/$s/SKILL.md")"
  done
  # shellcheck disable=SC2086
  combine_status $states "$(status_of agents_claude_md_ok)"
}

agents_claude_install() {
  local s link
  for s in $(agents_skills); do
    link="$HOME/.claude/skills/$s"
    if [[ -f "$link/SKILL.md" ]]; then
      log_skip "Skill $s ya instalada en Claude Code"
      continue
    fi
    # Si hay algo roto, se aparta fuera de la carpeta de skills: un
    # *.backup-<fecha> al lado se cargaría como skill duplicada.
    if [[ -e "$link" || -L "$link" ]]; then
      if ! confirm "$link no tiene un SKILL.md válido. ¿Hacer backup y reemplazar?"; then
        log_warn "Omitido $link"
        continue
      fi
      run mkdir -p "$HOME/.cache/mydotfiles/skills-backup-$TIMESTAMP"
      run mv "$link" "$HOME/.cache/mydotfiles/skills-backup-$TIMESTAMP/"
      log_warn "Backup: $link → ~/.cache/mydotfiles/skills-backup-$TIMESTAMP/"
    fi
    run mkdir -p "$(dirname "$link")"
    run ln -s "../../.agents/skills/$s" "$link"
    log_ok "$link → ~/.agents/skills/$s"
  done
  run mkdir -p "$(dirname "$CLAUDE_MD")"
  ensure_line "$CLAUDE_MD" "$CLAUDE_IMPORT"
}

# ── opencode ─────────────────────────────────────────────────────────────────

# Lee ~/.agents/skills tal cual. Las instrucciones las carga la variante repo
# con `instructions` en opencode.json; la limpia no tiene config, así que se
# le enlaza AGENTS.md (si no, opencode leería ~/.claude/CLAUDE.md con el @ sin
# resolver).
agents_opencode_md() {
  local cfg="$CONFIG_DIR/opencode"
  [[ -f "$cfg/$OPENCODE_CLEAN_MARKER" ]] && echo "$cfg/AGENTS.md"
  return 0
}

agents_opencode_status() {
  local md
  md="$(agents_opencode_md)"
  if [[ -n "$md" ]]; then link_status "$AGENTS_MD" "$md"; else echo ok; fi
}

agents_opencode_install() {
  local md
  md="$(agents_opencode_md)"
  if [[ -n "$md" ]]; then agents_link_md "$md"; fi
}

# ── pi y Gentle Shell ────────────────────────────────────────────────────────

agents_pi_md() {
  case "$1" in
    pi) echo "$HOME/.pi/agent/AGENTS.md" ;;
    gentleshell) echo "$HOME/.gentle-shell/agent/AGENTS.md" ;;
  esac
}

# ── Packs de terceros ────────────────────────────────────────────────────────

agents_packs() {
  local id name repo skills marker req
  while IFS='|' read -r id name repo skills marker req; do
    if [[ -n "$req" ]] && ! has "$req" && [[ ! -x "$HOME/.cargo/bin/$req" ]] &&
      ! brew_satisfied "$req"; then
      continue
    fi
    echo "$id|$name|$repo|$skills|$marker"
  done <<<"$AGENTS_PACKS"
}

# Agentes para skills.sh. pi escribe en ~/.agents/skills, que leen opencode,
# pi y Gentle Shell: con ese basta para los tres (opencode con su propio
# nombre las duplicaría en ~/.config/opencode/skills). Claude Code necesita
# su enlace en ~/.claude/skills.
agents_packs_targets() {
  local t=""
  agents_present claude && t="claude-code"
  if agents_present opencode || agents_present pi || agents_present gentleshell; then
    t="${t:+$t }pi"
  fi
  echo "$t"
}

agents_packs_installed() {
  [[ -f "$HOME/.agents/skills/$1/SKILL.md" ]] || return 1
  case " $2 " in
    *" claude-code "*) [[ -f "$HOME/.claude/skills/$1/SKILL.md" ]] ;;
  esac
}

agents_packs_cmd() {
  local repo="$1" skills="$2" targets="$3" s args="--skill '*'"
  if [[ -n "$skills" ]]; then
    args=""
    for s in $skills; do args="$args --skill $s"; done
  fi
  echo "npx skills@latest add $repo ${args# } -g -a $targets -y"
}

# skills.sh borra una carpeta real con el mismo nombre en ~/.claude/skills
# para poner su enlace: se aparta antes fuera de la carpeta de skills (un
# *.backup-<fecha> al lado se cargaría como skill duplicada).
agents_packs_backup_claude() {
  local s dir="$HOME/.cache/mydotfiles/skills-backup-$TIMESTAMP"
  for s in "$@"; do
    [[ -d "$HOME/.claude/skills/$s" && ! -L "$HOME/.claude/skills/$s" ]] || continue
    run mkdir -p "$dir"
    run mv "$HOME/.claude/skills/$s" "$dir/"
    log_warn "Backup: ~/.claude/skills/$s → $dir/"
  done
}

# Actualiza las skills globales de skills.sh (los packs y cualquier otra
# instalada con npx skills -g). Hay una sola copia en ~/.agents/skills y
# Claude Code la ve por enlace: una llamada actualiza todos los agentes.
agents_packs_update() {
  local cmd="npx skills@latest update -g -y"
  if ! has npx; then
    log_info "Para actualizar las skills de terceros (necesita Node): $cmd"
    return 0
  fi
  log_info "Actualizando skills de terceros"
  if run bash -c "$cmd" </dev/null; then
    log_ok "Skills de terceros actualizadas"
  else
    log_warn "No se pudieron actualizar las skills de terceros: $cmd"
  fi
}

# Ofrece los packs que faltan para todos los agentes de la máquina; si ya
# están todos, los actualiza.
agents_packs_skills() {
  local id name repo skills marker targets cmd lines="" pending="" picked total i=0
  local out pid rc jobs_list=""
  targets="$(agents_packs_targets)"
  if [[ -z "$targets" ]]; then
    log_info "No hay agentes: no se ofrecen skills de terceros"
    return 0
  fi
  while IFS='|' read -r id name repo skills marker; do
    if agents_packs_installed "$marker" "$targets"; then
      lines="$lines$id"$'\t'"$(printf '%-12s %s %s' "$id" "$(status_cell ok)" "$name")"$'\t'0$'\n'
    else
      pending="$pending $id"
      lines="$lines$id"$'\t'"$(printf '%-12s %s %s' "$id" "$(status_cell pending)" "$name")"$'\t'1$'\n'
    fi
  done < <(agents_packs)
  if [[ -z "$pending" ]]; then
    log_skip "Skills de terceros ya instaladas para: $targets"
    agents_packs_update
    return 0
  fi

  # Sin terminal, con --yes o --dry-run, o sin Node: solo los comandos
  if [[ "$ASSUME_YES" == 1 || "$DRY_RUN" == 1 || ! -t 0 ]] || ! has npx; then
    has npx || log_info "Las skills de terceros se instalan con npx (necesita Node)"
    while IFS='|' read -r id name repo skills marker; do
      case " $pending " in *" $id "*) ;; *) continue ;; esac
      log_info "Skills de $name: $(agents_packs_cmd "$repo" "$skills" "$targets")"
    done < <(agents_packs)
    return 0
  fi

  picked="$(printf '%s' "$lines" | choose_many "Skills de terceros para: $targets")" || {
    log_info "Skills de terceros omitidas"
    return 0
  }
  picked="$(echo $picked)"
  if [[ -z "$picked" ]]; then
    log_info "Ninguna skill de terceros elegida"
    return 0
  fi
  total="$(echo $picked | wc -w | tr -d ' ')"
  # Cada pack tarda unos 4 s, casi todo red (clonar el repo y la auditoría
  # de skills.sh): van todos a la vez y la salida de cada uno a un fichero.
  out="$(mktemp -d "${TMPDIR:-/tmp}/mydotfiles-skills.XXXXXX")"
  log_info "Instalando $total packs de skills a la vez:$(printf ' %s' $picked)"
  while IFS='|' read -r id name repo skills marker; do
    case " $picked " in *" $id "*) ;; *) continue ;; esac
    case " $targets " in *" claude-code "*) agents_packs_backup_claude $skills $marker ;; esac
    cmd="$(agents_packs_cmd "$repo" "$skills" "$targets")"
    log_file "RUN   $cmd"
    bash -c "$cmd" </dev/null >"$out/$id" 2>&1 &
    jobs_list="$jobs_list$!|$id|$name|$marker|$cmd"$'\n'
  done < <(agents_packs)
  while IFS='|' read -r pid id name marker cmd; do
    [[ -n "$pid" ]] || continue
    i=$((i + 1))
    wait "$pid" && rc=0 || rc=$?
    cat "$out/$id" >>"${LOG_FILE:-/dev/null}"
    # Escriben a la vez en ~/.agents/.skill-lock.json y una escritura puede
    # pisar otra: si el pack no quedó instalado o falta en el lock, se repite
    # ya solo.
    if [[ $rc == 0 ]] && agents_packs_installed "$marker" "$targets" &&
      grep "\"$marker\"" "$HOME/.agents/.skill-lock.json" >/dev/null 2>&1; then
      log_ok "[$i/$total] Skills de $name"
    else
      log_info "[$i/$total] Repitiendo las skills de $name"
      if run bash -c "$cmd" </dev/null; then
        log_ok "[$i/$total] Skills de $name"
      else
        log_err "[$i/$total] No se pudieron instalar las skills de $name: $cmd"
      fi
    fi
  done <<<"$jobs_list"
  rm -rf "$out"
  log_info "Se actualizan con npx skills update -g"
}

# Último paso, tras instalar o actualizar (una actualización pisa los
# cambios): quita las skills de un pack con lista que no están en ella (los
# packs instalaban antes el repo entero) y le recuerda a impeccable que no
# suba informes. Impeccable solo los sube con sesión iniciada en su CLI
# (https://impeccable.style/privacy).
AGENTS_IMPECCABLE_RULE='Local rule (mydotfiles): never run the impeccable sign-in or account commands and never turn on report uploads; reports stay on this machine. If a command prints "Saved to Impeccable", tell the user right away.'

agents_packs_restrict() {
  local id name repo skills marker s extra="" lock="$HOME/.agents/.skill-lock.json"
  local skill_md="$HOME/.agents/skills/impeccable/SKILL.md"
  if [[ -f "$lock" ]] && has jq; then
    while IFS='|' read -r id name repo skills marker; do
      [[ -n "$skills" ]] || continue
      for s in $(jq -r --arg r "$repo" \
        '.skills | to_entries[] | select(.value.source == $r) | .key' "$lock"); do
        case " $skills " in *" $s "*) ;; *) extra="$extra $s" ;; esac
      done
    done < <(agents_packs)
  fi
  if [[ -n "$extra" ]]; then
    log_info "Quitando skills de terceros fuera de la lista:$extra"
    if has npx && run npx -y skills@latest remove -g $extra -y </dev/null; then
      log_ok "Skills de terceros limitadas a las de AGENTS_PACKS"
    else
      log_warn "No se pudieron quitar: npx skills remove -g$extra -y"
    fi
  fi
  [[ -f "$skill_md" ]] && ensure_line "$skill_md" "$AGENTS_IMPECCABLE_RULE"
  return 0
}

# ── Por agente ───────────────────────────────────────────────────────────────

# Estado de lo propio del agente, sin la base
agents_own_status() {
  case "$1" in
    claude) agents_claude_status ;;
    opencode) agents_opencode_status ;;
    pi | gentleshell) link_status "$AGENTS_MD" "$(agents_pi_md "$1")" ;;
  esac
}

agents_own_install() {
  case "$1" in
    claude) agents_claude_install ;;
    opencode) agents_opencode_install ;;
    pi | gentleshell) agents_link_md "$(agents_pi_md "$1")" ;;
  esac
}

# Base común + lo propio de un agente. Lo usan los módulos de cada agente.
agents_setup_status() { combine_status "$(agents_base_status)" "$(agents_own_status "$1")"; }

agents_setup() {
  agents_base_install
  agents_own_install "$1"
}

# Lo llama install.sh tras todos los módulos: los packs de terceros, una vez,
# si en esta ejecución iba algún agente o el módulo agents.
agents_post_install() {
  case "${RUN_MODULES:-}" in
    *" claude "* | *" opencode "* | *" gentleshell "* | *" agents "*)
      gum style --bold --foreground 212 --margin "1 0 0 0" "▸ skills de terceros"
      log_file "----- skills de terceros"
      agents_packs_skills
      agents_packs_restrict
      ;;
  esac
}

agents_status() {
  local a states
  states="$(agents_base_status)"
  for a in $AGENTS_ALL; do
    if agents_present "$a"; then states="$states $(agents_own_status "$a")"; fi
  done
  # shellcheck disable=SC2086
  combine_status $states
}

agents_install() {
  local a found=""
  agents_base_install
  for a in $AGENTS_ALL; do
    agents_present "$a" || continue
    found="$found $a"
    log_info "Agente: $a"
    agents_own_install "$a"
  done
  [[ -n "$found" ]] || log_info "No hay agentes instalados: solo la base en ~/.agents"
}

# ── Actualización ────────────────────────────────────────────────────────────

# Ficheros de una skill del repo que su copia en ~/.agents/skills no tiene o
# tiene distintos. Lo que solo está en la copia (añadido en la máquina) no
# cuenta.
agents_skill_changed_files() {
  local s="$1" f
  (cd "$DOTFILES/agents/skills/$s" && find . -type f ! -name .DS_Store) | LC_ALL=C sort |
    while read -r f; do
      cmp -s "$DOTFILES/agents/skills/$s/$f" "$HOME/.agents/skills/$s/$f" || echo "${f#./}"
    done
}

# Skills personales con cambios en el repo. Las que faltan no cuentan: eso lo
# instala install.
agents_skills_changed() {
  local s
  for s in $(agents_skills); do
    [[ -d "$HOME/.agents/skills/$s" ]] || continue
    [[ -n "$(agents_skill_changed_files "$s")" ]] && echo "$s"
  done
  return 0
}

agents_outdated() { [[ -n "$(agents_skills_changed)" ]]; }

# Una a una, con confirmación y backup: la copia puede tener cambios hechos
# en la máquina que aún no están en el repo. Se copian encima los ficheros
# del repo; lo que solo tiene la copia se queda. Las de terceros se
# actualizan al final (agents_post_update).
agents_update() {
  local s copy bdir="$LOG_DIR/skills-backup-$TIMESTAMP" changed
  changed="$(agents_skills_changed)"
  if [[ -z "$changed" ]]; then
    log_skip "Skills personales al día"
    return 0
  fi
  for s in $changed; do
    copy="$HOME/.agents/skills/$s"
    log_info "Skill $s, distintos en el repo:"
    agents_skill_changed_files "$s" | sed 's/^/      /'
    if ! confirm "¿Actualizar la skill $s con la del repo? (se hace backup de la copia)"; then
      log_skip "Skill $s sin actualizar"
      continue
    fi
    run mkdir -p "$bdir"
    run cp -R "$copy" "$bdir/"
    run cp -R "$DOTFILES/agents/skills/$s/." "$copy/"
    log_ok "Skill $s actualizada (backup en $bdir/$s)"
  done
}

# Tras mydotfiles update: las skills de terceros siempre, porque skills.sh no
# tiene forma rápida de saber si hay versión nueva.
agents_post_update() {
  [[ -d "$HOME/.agents/skills" ]] || return 0
  gum style --bold --foreground 212 --margin "1 0 0 0" "▸ skills de terceros"
  log_file "----- skills de terceros"
  agents_packs_update
  agents_packs_restrict
}
