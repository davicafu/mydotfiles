# Herramientas CLI, elegibles una a una (paso "Herramientas" de la TUI o --tools).
# Las marcadas con 1 son las de siempre y vienen preseleccionadas; las 0 son
# opcionales. Varias las usa zsh/conf.d (aliases y funciones).

# id|fórmula de brew|plataformas (all o mac)|por defecto|descripción (sin comas)
TOOLS_CATALOG='eza|eza|all|1|ls moderno con iconos y vista de árbol (ls · ll · la · lt)
bat|bat|all|1|cat con resaltado de sintaxis (alias cat)
fzf|fzf|all|1|buscador difuso interactivo (cdf · ff · fg · fkill)
fd|fd|all|1|find rápido y simple (alias find)
ripgrep|ripgrep|all|1|grep muy rápido que respeta .gitignore (alias grep)
zoxide|zoxide|all|1|cd que recuerda tus carpetas (z carpeta)
atuin|atuin|all|1|historial de comandos con búsqueda (Ctrl-R)
btop|btop|all|1|monitor de CPU · RAM · disco y procesos
mole|mole|mac|0|limpieza y optimización del Mac
hazelnut|ricardodantas/tap/hazelnut|all|0|organizador automático de ficheros
croc|croc|all|0|envía ficheros entre equipos con un código
toilet|toilet|all|0|banners de texto grandes en la terminal
asciinema|asciinema|all|0|graba sesiones de terminal
pandoc|pandoc|all|0|conversor de documentos (md · docx · pdf · html)
chafa|chafa|all|0|muestra imágenes en la terminal'

# Herramientas que usan los aliases y funciones de zsh/conf.d
TOOLS_USED_BY_ZSH="eza bat fzf fd ripgrep zoxide atuin"

tools_desc() { echo "Herramientas CLI (eza · bat · fzf · rg · zoxide · atuin...)"; }
tools_supported() { return 0; }
tools_default() { return 0; }

# Líneas del catálogo disponibles en el SO destino.
tools_catalog() {
  local id formula os def desc
  while IFS='|' read -r id formula os def desc; do
    [[ "$os" == all || "$os" == "$(os_kind)" ]] || continue
    echo "$id|$formula|$def|$desc"
  done <<<"$TOOLS_CATALOG"
}

tools_field() {
  tools_catalog | awk -F'|' -v id="$1" -v f="$2" '$1 == id {print $f}'
}

tools_defaults() { tools_catalog | awk -F'|' '$3 == 1 {print $1}'; }

# Elegidas en la TUI o con --tools; si no, las de por defecto.
tools_selected() {
  if [[ "${TOOLS_SET:-0}" == 1 ]]; then
    echo $TOOLS_SELECTED | tr ' ' '\n' | sed '/^$/d'
  else
    tools_defaults
  fi
}

tools_is_installed() { brew_has "$(tools_field "$1" 2)"; }

tools_status() {
  local id statuses=""
  for id in $(tools_selected); do
    statuses="$statuses $(status_of tools_is_installed "$id")"
  done
  [[ -z "$statuses" ]] && echo ok && return
  combine_status $statuses
}

tools_install() {
  local selected="" id missing="" failed="" formulas=""
  for id in $(tools_selected); do
    if [[ -z "$(tools_field "$id" 1)" ]]; then
      log_warn "Herramienta desconocida o no disponible en $(os_kind): $id"
    else
      selected="$selected $id"
    fi
  done
  if [[ -z "${selected// /}" ]]; then
    log_skip "Ninguna herramienta seleccionada"
  else
    for id in $selected; do
      tools_is_installed "$id" || missing="$missing $id"
    done
    if [[ -z "$missing" ]]; then
      log_skip "Ya instaladas:$(printf ' %s' $selected)"
    else
      log_info "Instalando $(echo $missing | wc -w | tr -d ' '):$missing"
      for id in $missing; do formulas="$formulas $(tools_field "$id" 2)"; done
      # Todas en una llamada (brew descarga en paralelo). Si falla, las que
      # falten van de una en una, para que una no deje sin las demás.
      if ! brew_install formula $formulas; then
        brew_cache_reset
        for id in $missing; do
          tools_is_installed "$id" && continue
          log_info "Reintentando $id"
          brew_install formula "$(tools_field "$id" 2)" || true
        done
      fi
      brew_cache_reset
      if [[ "$DRY_RUN" != 1 ]]; then
        for id in $missing; do
          if tools_is_installed "$id"; then
            log_ok "$id"
          else
            log_err "No se pudo instalar $id (detalles en el log)"
            failed="$failed $id"
          fi
        done
      fi
    fi
  fi

  # zsh usa estas si están; si no, cae a los comandos del sistema
  [[ "$DRY_RUN" == 1 ]] && return 0
  for id in $TOOLS_USED_BY_ZSH; do
    tools_is_installed "$id" ||
      log_warn "$id no está instalada: $(tools_fallback "$id")"
  done
  # Que el resumen final lo cuente como error
  [[ -z "$failed" ]]
}

# Qué hace zsh (zsh/conf.d) cuando falta una herramienta.
tools_fallback() {
  case "$1" in
    eza) echo "ls · ll y la usan ls del sistema; lt usa tree si está; sin vista previa en cdf" ;;
    bat) echo "cat es el del sistema; sin vista previa en ff · fg · gls" ;;
    fd) echo "find es el del sistema; cdf y ff no funcionan" ;;
    ripgrep) echo "grep es el del sistema; fg no funciona" ;;
    fzf) echo "cdf · ff · fg · fkill · glc y gls no funcionan" ;;
    zoxide) echo "no hay z; cd normal" ;;
    atuin) echo "Ctrl-R usa el historial normal de zsh" ;;
  esac
}

# Herramientas del catálogo instaladas y con versión nueva (fórmulas)
tools_outdated_list() {
  local id formula def desc
  while IFS='|' read -r id formula def desc; do
    brew_has "$formula" && brew_is_outdated "$formula" && echo "$formula"
  done < <(tools_catalog)
  return 0
}

tools_outdated() { [[ -n "$(tools_outdated_list)" ]]; }

tools_update() {
  local formulas f
  formulas="$(tools_outdated_list | tr '\n' ' ')"
  if [[ -z "${formulas// /}" ]]; then
    log_skip "Herramientas al día"
    return 0
  fi
  for f in $formulas; do log_info "$(brew_outdated_line "$f")"; done
  # shellcheck disable=SC2086
  run brew upgrade --formula $formulas
  brew_cache_reset
  log_ok "Herramientas actualizadas: $formulas"
}
