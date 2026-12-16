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

# Instala una fórmula con un spinner y la salida de brew en el log (brew
# install añade el tap solo si la fórmula es tap/nombre). Si falla, enseña
# las últimas líneas.
tools_brew_install() {
  local title="$1" formula="$2" out="${LOG_FILE:-/dev/null}" rc
  log_file "RUN   brew install $formula"
  if [[ -t 1 ]]; then
    gum spin --spinner dot --title "$title" -- \
      bash -c 'brew install "$1" >>"$2" 2>&1' _ "$formula" "$out"
  else
    log_info "$title"
    brew install "$formula" >>"$out" 2>&1
  fi
  rc=$?
  if [[ $rc != 0 ]]; then
    # Solo la salida de brew, sin las líneas propias del log (hh:mm:ss ...)
    [[ "$out" != /dev/null ]] && grep -v '^[0-9][0-9]:[0-9][0-9]:[0-9][0-9] ' "$out" |
      tail -n 5 | sed 's/^/    /' >&2
    log_file "FAIL  ($rc) brew install $formula"
  fi
  return $rc
}

tools_install() {
  local selected="" id missing="" failed="" total i=0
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
      total="$(echo $missing | wc -w | tr -d ' ')"
      log_info "Instalando $total:$missing"
      # De una en una para ver el progreso. Si falla alguna se sigue: al
      # final se avisa de cuáles faltan.
      for id in $missing; do
        i=$((i + 1))
        if [[ "$DRY_RUN" == 1 ]]; then
          run brew install "$(tools_field "$id" 2)"
        elif tools_brew_install "[$i/$total] $id" "$(tools_field "$id" 2)"; then
          log_ok "[$i/$total] $id"
        else
          log_err "[$i/$total] No se pudo instalar $id (detalles en el log)"
          failed="$failed $id"
        fi
      done
      brew_cache_reset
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
