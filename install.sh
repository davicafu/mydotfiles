#!/usr/bin/env bash
# Instalador idempotente de mydotfiles con TUI (gum).
# Se puede ejecutar tantas veces como se quiera: install solo aplica lo que
# falta; update actualiza lo instalado. Se enlaza como ~/.local/bin/mydotfiles.

set -o pipefail

# El repo es donde está el script, también si se llama por el enlace
# mydotfiles (readlink -f no existe en todos los macOS).
_self="${BASH_SOURCE[0]}"
while [[ -L "$_self" ]]; do
  _link="$(readlink "$_self")"
  case "$_link" in
    /*) _self="$_link" ;;
    *) _self="$(dirname "$_self")/$_link" ;;
  esac
done
DOTFILES="$(cd "$(dirname "$_self")" && pwd)"
export DOTFILES
MYDOTFILES_BIN="$HOME/.local/bin/mydotfiles"

# shellcheck source=install/lib.sh
source "$DOTFILES/install/lib.sh"
for f in "$DOTFILES"/install/modules/*.sh; do
  # shellcheck source=/dev/null
  source "$f"
done

# Orden de instalación
MODULES="font git tools zsh p10k tmux zellij rust nvim go ghostty karabiner wezterm claude opencode gentleai gentleshell agents zed orca herdr ollama monitorcontrol"

# Pantallas de la TUI, por secciones ("Sección|módulos", una por línea). Todo
# es de selección múltiple; las secciones sin módulos del SO no se muestran.
SCREEN_SHELL='Terminal|ghostty wezterm
Intérprete|zsh
Prompt|p10k
Multiplexor|tmux zellij'
SCREEN_PACKAGES='Sistema|font git karabiner monitorcontrol
Editores y lenguajes|nvim zed go rust
IA|claude opencode gentleai gentleshell agents herdr orca ollama'

usage() {
  cat <<EOF
Uso: mydotfiles [install | update | status] [opciones] [módulo...]
     (o ./install.sh desde el repo)

Comandos:
  install         Instala lo que falta; lo ya instalado no se toca (por defecto)
  update          Actualiza lo instalado: paquetes de brew, plugins de tmux,
                  Rust y Go (con confirmación), skills y config copiadas del
                  repo (con confirmación y backup) y skills de terceros
  status          Muestra el estado de cada módulo y si hay actualización

Sin módulos, install y update abren la TUI (update solo con lo que tiene
actualización; con -y o --all lo actualiza todo sin preguntar cuál).

Opciones:
  -a, --all       Instala todos los módulos por defecto sin TUI
  -o, --os SO     SO destino: mac | linux | wsl (por defecto, el detectado)
      --nvim V    Variante de nvim: repo (por defecto) | limpia (LazyVim starter)
      --opencode V
                  Variante de opencode: repo (por defecto) | limpia (sin config)
      --tools L   Herramientas CLI separadas por comas (p. ej. eza,bat,fzf)
  -s, --status    Igual que status
  -n, --dry-run   Muestra lo que haría sin cambiar nada
  -y, --yes       Responde que sí a todas las confirmaciones
  -h, --help      Muestra esta ayuda

Módulos: $MODULES
EOF
}

# ── Bootstrap: Homebrew + gum ────────────────────────────────────────────────

bootstrap() {
  local tool brew_bin
  for tool in git curl unzip; do
    if ! has "$tool"; then
      log_err "Falta '$tool'. En Debian/Ubuntu: sudo apt install -y build-essential git curl unzip"
      exit 1
    fi
  done

  if ! has brew; then
    for brew_bin in /opt/homebrew/bin/brew /usr/local/bin/brew /home/linuxbrew/.linuxbrew/bin/brew; do
      [[ -x "$brew_bin" ]] && eval "$("$brew_bin" shellenv)" && break
    done
  fi
  if ! has brew; then
    printf 'Homebrew no está instalado. ¿Instalarlo ahora? [y/N] '
    read -r reply
    [[ "$reply" == [yYsS]* ]] || exit 1
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    for brew_bin in /opt/homebrew/bin/brew /usr/local/bin/brew /home/linuxbrew/.linuxbrew/bin/brew; do
      [[ -x "$brew_bin" ]] && eval "$("$brew_bin" shellenv)" && break
    done
  fi

  if ! has gum; then
    log_info "Instalando gum para la TUI..."
    brew bundle install --no-upgrade --file="$(brewfile bootstrap)" >/dev/null || exit 1
  fi
}

# ── Estado ───────────────────────────────────────────────────────────────────

supported_modules() {
  local m
  for m in $MODULES; do
    "${m}_supported" && echo "$m"
  done
}

status_label() {
  case "$1" in
    ok) echo "● instalado" ;;
    partial) echo "◐ parcial" ;;
    conflict) echo "✗ conflicto" ;;
    *) echo "○ pendiente" ;;
  esac
}

status_color() {
  case "$1" in
    ok) echo 32 ;;
    partial) echo 33 ;;
    conflict) echo 31 ;;
    *) echo 90 ;;
  esac
}

# Icono y estado en color, con ancho fijo para que las descripciones queden
# alineadas.
status_cell() {
  printf '\033[%sm%s\033[0m' "$(status_color "$1")" "$(pad "$(status_label "$1")" 12)"
}

# Rellena STATUS_<módulo> una sola vez (algunos checks son lentos).
load_status() {
  local m
  brew_prime
  for m in $(supported_modules); do
    eval "STATUS_$m=\"\$(${m}_status)\""
  done
}

module_status() { eval "echo \"\$STATUS_$1\""; }

# ── Actualizaciones ──────────────────────────────────────────────────────────
#
# Cada módulo puede definir:
#   <m>_brewfiles        Brewfiles que actualiza (por defecto el suyo, si hay)
#   <m>_outdated_start   lanza en segundo plano comprobaciones lentas, que
#                        escriben en el directorio que recibe (OUTDATED_DIR)
#   <m>_outdated         true si hay algo que actualizar (por defecto, algo
#                        de sus Brewfiles desactualizado)
#   <m>_update           actualiza (por defecto, brew upgrade de lo anterior)

has_fn() { declare -F "$1" >/dev/null; }

module_brewfiles() {
  if has_fn "${1}_brewfiles"; then
    "${1}_brewfiles"
  elif [[ -f "$(brewfile "$1")" ]]; then
    echo "$1"
  fi
}

module_outdated() {
  if has_fn "${1}_outdated"; then
    "${1}_outdated"
  else
    # shellcheck disable=SC2046
    [[ -n "$(brewfile_outdated $(module_brewfiles "$1"))" ]]
  fi
}

module_update() {
  if has_fn "${1}_update"; then
    "${1}_update"
  else
    # shellcheck disable=SC2046
    brew_upgrade_brewfiles $(module_brewfiles "$1")
  fi
}

# Estado y, a la vez, las comprobaciones de actualización en segundo plano.
# Rellena OUTDATED_<módulo> (1 = hay actualización) para lo instalado.
load_status_outdated() {
  local m
  outdated_start
  brew_prime
  for m in $(supported_modules); do
    has_fn "${m}_outdated_start" && "${m}_outdated_start" "$OUTDATED_DIR"
  done
  load_status
  outdated_wait
  OUTDATED_LOADED=1
  for m in $(supported_modules); do
    eval "OUTDATED_$m=0"
    [[ "$(module_status "$m")" == pending ]] && continue
    module_outdated "$m" && eval "OUTDATED_$m=1"
  done
  return 0
}

module_is_outdated() { [[ "$(eval "echo \"\${OUTDATED_$1:-0}\"")" == 1 ]]; }

outdated_modules() {
  local m
  for m in $(supported_modules); do
    module_is_outdated "$m" && echo "$m"
  done
  return 0
}

print_status() {
  local m n
  for m in $(supported_modules); do
    printf '  %s\n' "$(module_line "$m")"
  done
  if [[ "${OUTDATED_LOADED:-0}" == 1 ]]; then
    n="$(outdated_modules | wc -l | tr -d ' ')"
    echo
    if [[ "$n" == 0 ]]; then
      printf '  \033[90mTodo al día (brew con el índice local: update lo refresca antes)\033[0m\n'
    else
      printf '  \033[34m↑ %s con actualización: mydotfiles update\033[0m\n' "$n"
    fi
  fi
}

header() {
  gum style --border rounded --border-foreground 212 --padding "0 2" --margin "1 0" \
    "$(gum style --bold --foreground 212 'mydotfiles')" \
    "SO: ${TARGET_OS:-$(detect_os)}   ·   repo: $DOTFILES$([[ "$DRY_RUN" == 1 ]] && echo '   ·   DRY-RUN')"
}

# ── Selección ────────────────────────────────────────────────────────────────

# Sin grep -q: con pipefail, si grep sale antes de leerlo todo el productor
# recibe SIGPIPE y la tubería falla aunque haya coincidencia.
is_supported() { supported_modules | grep -xF "$1" >/dev/null; }

# Nombre, estado y descripción; en azul si hay actualización.
module_line() {
  printf '%-14s %s %s' "$1" "$(status_cell "$(module_status "$1")")" "$("${1}_desc")"
  module_is_outdated "$1" && printf '  \033[34m↑ actualización\033[0m'
  return 0
}

# Preseleccionado: por defecto y no instalado del todo (lo parcial sí, porque
# le falta algo).
module_preselected() {
  "${1}_default" && [[ "$(module_status "$1")" != ok ]]
}

# Elige el SO destino. Por defecto, el detectado.
choose_os() {
  local detected choice
  detected="$(detect_os)"
  choice="$(
    printf '%s\n' "mac          macOS" "linux        Linux" "wsl          Windows (WSL)" |
      gum choose --header "Sistema operativo (detectado: $detected)" \
        --selected="$(printf '%s\n' "mac          macOS" "linux        Linux" "wsl          Windows (WSL)" | grep "^$detected ")" |
      awk '{print $1}'
  )"
  [[ -z "$choice" ]] && exit 0
  if [[ "$choice" != "$detected" ]]; then
    log_warn "Has elegido $choice pero esta máquina es $detected: algunos pasos pueden fallar"
    confirm "¿Continuar instalando para $choice?" || exit 0
  fi
  TARGET_OS="$choice"
}

# Pantalla de selección múltiple por secciones (ver SCREEN_*). Imprime los
# módulos elegidos.
choose_screen() {
  local title="$1" section mods m lines def
  while IFS='|' read -r section mods; do
    lines=""
    for m in $mods; do
      is_supported "$m" || continue
      def=0
      module_preselected "$m" && def=1
      lines="$lines$m"$'\t'"$(module_line "$m")"$'\t'"$def"$'\n'
    done
    [[ -n "$lines" ]] && printf '#\t%s\t0\n%s' "$section" "$lines"
  done <<<"$2" | choose_many "$title"
}

# Herramientas CLI una a una, con las de siempre preseleccionadas. Deja la
# elección en TOOLS_SELECTED para el módulo tools.
choose_tools() {
  local id formula def desc state
  while IFS='|' read -r id formula def desc; do
    state=pending
    if tools_is_installed "$id"; then
      state=ok
      def=0
    fi
    printf '%s\t%s\t%s\n' "$id" "$(printf '%-12s %s %s' "$id" "$(status_cell "$state")" "$desc")" "$def"
  done < <(tools_catalog) | choose_many "Herramientas CLI"
}

# Variante de nvim. Siempre propone la del repo, así quien probó la limpia
# puede volver a ella con solo reejecutar.
choose_nvim_variant() {
  local repo limpia
  repo="$(printf '%-12s %s' repo "Config del repo (LazyVim personalizado)")"
  limpia="$(printf '%-12s %s' limpia "LazyVim starter sin personalizar")"
  printf '%s\n' "$repo" "$limpia" |
    gum choose --header "Neovim (actual: $(nvim_current_variant))" --selected="$repo" |
    awk '{print $1}'
}

# Variante de opencode, igual que la de nvim.
choose_opencode_variant() {
  local repo limpia
  repo="$(printf '%-12s %s' repo "Config del repo (agentes · skills · comandos)")"
  limpia="$(printf '%-12s %s' limpia "Sin config: valores por defecto de opencode")"
  printf '%s\n' "$repo" "$limpia" |
    gum choose --header "opencode (actual: $(opencode_current_variant))" --selected="$repo" |
    awk '{print $1}'
}

# Módulos por defecto del SO destino (lo que preselecciona la TUI).
default_modules() {
  local m
  for m in $(supported_modules); do
    "${m}_default" && echo "$m"
  done
}

# Ordena una lista de módulos según MODULES.
in_install_order() {
  local m
  for m in $MODULES; do
    case " $* " in *" $m "*) printf '%s ' "$m" ;; esac
  done
}

run_tui() {
  local picked
  header
  choose_os
  log_info "Comprobando qué está instalado..."
  load_status
  picked="$(choose_screen "Terminal y shell" "$SCREEN_SHELL")" || exit 0
  picked="$picked $(choose_screen "Paquetes" "$SCREEN_PACKAGES")" || exit 0
  TOOLS_SELECTED="$(choose_tools | tr '\n' ' ')" || exit 0
  TOOLS_SET=1
  [[ -n "${TOOLS_SELECTED// /}" ]] && picked="$picked tools"
  picked="$(in_install_order $picked)"
  if [[ -z "${picked// /}" ]]; then
    log_info "Nada seleccionado"
    exit 0
  fi
  if [[ " $picked " == *" nvim "* && -z "${NVIM_VARIANT:-}" ]]; then
    NVIM_VARIANT="$(choose_nvim_variant)"
    [[ -z "$NVIM_VARIANT" ]] && exit 0
  fi
  if [[ " $picked " == *" opencode "* && -z "${OPENCODE_VARIANT:-}" ]]; then
    OPENCODE_VARIANT="$(choose_opencode_variant)"
    [[ -z "$OPENCODE_VARIANT" ]] && exit 0
  fi

  gum style --border rounded --padding "0 2" --border-foreground 8 \
    "SO: $TARGET_OS" "Módulos: $picked" ${NVIM_VARIANT:+"Neovim: $NVIM_VARIANT"} \
    ${OPENCODE_VARIANT:+"opencode: $OPENCODE_VARIANT"} \
    ${TOOLS_SET:+"Herramientas: ${TOOLS_SELECTED:-ninguna}"}
  confirm "¿Instalar?" || exit 0
  install_modules $picked
}

# ── Instalación ──────────────────────────────────────────────────────────────

install_modules() { run_modules install "$@"; }

# Ejecuta <módulo>_install o module_update de cada módulo.
run_modules() {
  local action="$1" m rc failed="" done_list=""
  shift
  [[ -n "$LOG_FILE" ]] || log_init "$ORIGINAL_ARGS"
  # Para que los módulos sepan qué más se instala (agents_setup)
  RUN_MODULES=" $* "
  log_file "MODULES $* ${NVIM_VARIANT:+(nvim: $NVIM_VARIANT)} ${OPENCODE_VARIANT:+(opencode: $OPENCODE_VARIANT)}"
  for m in "$@"; do
    gum style --bold --foreground 212 --margin "1 0 0 0" "▸ $m"
    log_file "----- $m"
    # Cada módulo vuelve a leer lo que hay instalado con brew
    brew_cache_reset
    # Subshell con -e: un fallo para el módulo pero no el resto
    (
      set -e
      if [[ "$action" == update ]]; then module_update "$m"; else "${m}_install"; fi
    )
    rc=$?
    if [[ $rc == 0 ]]; then
      done_list="$done_list $m"
    else
      log_err "$m falló (código $rc)"
      failed="$failed $m"
    fi
  done

  # Pasos que necesitan todos los módulos ya instalados
  (
    set -e
    if [[ "$action" == install ]]; then
      agents_post_install
    elif [[ "${UPDATE_SKILLS:-0}" == 1 ]]; then
      agents_post_update
    fi
  ) || log_warn "Skills de terceros con errores (detalles en el log)"

  echo
  log_file "RESULT ok:${done_list:- -} · errores:${failed:- -}"
  [[ -n "$done_list" ]] && gum style --foreground 2 "✓ Completado:$done_list"
  [[ -n "$failed" ]] && gum style --foreground 1 "✗ Con errores:$failed"
  [[ -n "$LOG_FILE" ]] && gum style --foreground 8 "Log: $LOG_FILE"
  [[ -n "$failed" ]] && return 1
  [[ "$DRY_RUN" == 1 || "$action" == update ]] || log_info "Abre una nueva terminal para aplicar los cambios de shell"
}

# Comando mydotfiles en ~/.local/bin (en el PATH de zsh/conf.d). Se crea en
# cualquier ejecución (también status), salvo con --dry-run.
link_command() {
  [[ "$DRY_RUN" == 1 ]] && return 0
  [[ "$(link_status "$DOTFILES/install.sh" "$MYDOTFILES_BIN")" == ok ]] && return 0
  link "$DOTFILES/install.sh" "$MYDOTFILES_BIN"
  case ":$PATH:" in
    *":$HOME/.local/bin:"*) ;;
    *) log_info "~/.local/bin aún no está en el PATH (lo pone el módulo zsh): mientras, usa $MYDOTFILES_BIN" ;;
  esac
}

# mydotfiles update: refresca el índice de brew, comprueba y actualiza los
# módulos pedidos, o los que tienen actualización.
run_update() {
  local requested="$1" picked m lines
  header
  log_init "$ORIGINAL_ARGS"
  has brew && brew_update_once
  log_info "Comprobando actualizaciones..."
  load_status_outdated
  if [[ -n "${requested// /}" ]]; then
    picked="$(in_install_order $requested)"
  elif [[ "$ASSUME_YES" == 1 || "$UPDATE_ALL" == 1 || ! -t 0 || ! -t 1 ]]; then
    picked="$(in_install_order $(outdated_modules))"
  else
    lines=""
    for m in $(outdated_modules); do
      lines="$lines$m"$'\t'"$(module_line "$m")"$'\t'1$'\n'
    done
    if [[ -z "$lines" ]]; then
      picked=""
    else
      picked="$(printf '%s' "$lines" | choose_many "Actualizaciones disponibles")" || exit 0
      picked="$(in_install_order $picked)"
    fi
  fi
  if [[ -z "${picked// /}" ]]; then
    log_info "Ningún módulo que actualizar"
  else
    log_info "Actualizando: $picked"
  fi
  # Skills de terceros (agents_post_update): sin módulos pedidos, o si se
  # pide agents o un agente
  case " ${requested:- agents} " in
    *" agents "* | *" claude "* | *" opencode "* | *" gentleshell "*) UPDATE_SKILLS=1 ;;
  esac
  # shellcheck disable=SC2086
  run_modules update $picked
  outdated_cleanup
}

# ── Main ─────────────────────────────────────────────────────────────────────

main() {
  ORIGINAL_ARGS="$*"
  local mode=tui requested="" m command=install
  case "${1:-}" in
    install | update | status)
      command="$1"
      shift
      ;;
  esac
  [[ "$command" == status ]] && mode=status
  while [[ $# -gt 0 ]]; do
    case "$1" in
      -a | --all)
        mode=all
        UPDATE_ALL=1
        ;;
      -s | --status) mode=status ;;
      -n | --dry-run) DRY_RUN=1 ;;
      -y | --yes) ASSUME_YES=1 ;;
      --tools)
        shift
        TOOLS_SELECTED="$(echo "${1:-}" | tr ',' ' ')"
        TOOLS_SET=1
        ;;
      --nvim)
        shift
        case "${1:-}" in
          repo | limpia) NVIM_VARIANT="$1" ;;
          *)
            log_err "Variante de nvim no válida: ${1:-} (repo | limpia)"
            exit 1
            ;;
        esac
        ;;
      --opencode)
        shift
        case "${1:-}" in
          repo | limpia) OPENCODE_VARIANT="$1" ;;
          *)
            log_err "Variante de opencode no válida: ${1:-} (repo | limpia)"
            exit 1
            ;;
        esac
        ;;
      -o | --os)
        shift
        case "${1:-}" in
          mac | linux | wsl) TARGET_OS="$1" ;;
          *)
            log_err "SO no válido: ${1:-} (mac | linux | wsl)"
            exit 1
            ;;
        esac
        ;;
      -h | --help)
        usage
        exit 0
        ;;
      -*)
        log_err "Opción desconocida: $1"
        usage
        exit 1
        ;;
      *)
        requested="$requested $1"
        mode=list
        ;;
    esac
    shift
  done

  bootstrap
  link_command

  if [[ "$command" == update && "$mode" != status ]]; then
    for m in $requested; do
      if ! is_supported "$m"; then
        log_err "Módulo no disponible en $(os_kind): $m"
        exit 1
      fi
    done
    run_update "$requested"
    return
  fi

  case "$mode" in
    status)
      header
      load_status_outdated
      print_status
      outdated_cleanup
      ;;
    all)
      install_modules $(default_modules)
      ;;
    list)
      for m in $requested; do
        if ! is_supported "$m"; then
          log_err "Módulo no disponible en $(os_kind): $m"
          exit 1
        fi
      done
      install_modules $(in_install_order $requested)
      ;;
    tui)
      if [[ ! -t 0 || ! -t 1 ]]; then
        log_err "La TUI necesita una terminal interactiva. Usa --all o indica módulos."
        exit 1
      fi
      run_tui
      ;;
  esac
}

main "$@"
