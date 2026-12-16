#!/usr/bin/env bash
# Instalador idempotente de mydotfiles con TUI (gum).
# Se puede ejecutar tantas veces como se quiera: solo aplica lo que falta.

set -o pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export DOTFILES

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
Uso: ./install.sh [opciones] [módulo...]

Sin argumentos abre la TUI para elegir módulos.

Opciones:
  -a, --all       Instala todos los módulos por defecto sin TUI
  -o, --os SO     SO destino: mac | linux | wsl (por defecto, el detectado)
      --nvim V    Variante de nvim: repo (por defecto) | limpia (LazyVim starter)
      --opencode V
                  Variante de opencode: repo (por defecto) | limpia (sin config)
      --tools L   Herramientas CLI separadas por comas (p. ej. eza,bat,fzf)
  -s, --status    Muestra el estado de cada módulo y sale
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

print_status() {
  local m
  for m in $(supported_modules); do
    printf '  %s\n' "$(module_line "$m")"
  done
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

# Nombre, estado y descripción.
module_line() {
  printf '%-14s %s %s' "$1" "$(status_cell "$(module_status "$1")")" "$("${1}_desc")"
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

install_modules() {
  local m rc failed="" done_list=""
  log_init "$ORIGINAL_ARGS"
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
      "${m}_install"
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
    agents_post_install
  ) || log_warn "Skills de terceros con errores (detalles en el log)"

  echo
  log_file "RESULT ok:${done_list:- -} · errores:${failed:- -}"
  [[ -n "$done_list" ]] && gum style --foreground 2 "✓ Completado:$done_list"
  [[ -n "$failed" ]] && gum style --foreground 1 "✗ Con errores:$failed"
  [[ -n "$LOG_FILE" ]] && gum style --foreground 8 "Log: $LOG_FILE"
  [[ -n "$failed" ]] && return 1
  [[ "$DRY_RUN" == 1 ]] || log_info "Abre una nueva terminal para aplicar los cambios de shell"
}

# ── Main ─────────────────────────────────────────────────────────────────────

main() {
  ORIGINAL_ARGS="$*"
  local mode=tui requested="" m
  while [[ $# -gt 0 ]]; do
    case "$1" in
      -a | --all) mode=all ;;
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

  case "$mode" in
    status)
      header
      load_status
      print_status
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
