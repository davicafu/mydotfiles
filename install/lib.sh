#!/usr/bin/env bash
# Helpers compartidos por install.sh y los módulos.
# Compatible con bash 3.2 (el /bin/bash de macOS): nada de arrays asociativos,
# ${var,,}, mapfile ni [[ -v ]].

DOTFILES="${DOTFILES:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"
DRY_RUN="${DRY_RUN:-0}"
ASSUME_YES="${ASSUME_YES:-0}"
TIMESTAMP="$(date +%Y%m%d-%H%M%S)"

# ── Logging ──────────────────────────────────────────────────────────────────

# Cada ejecución deja un log en texto plano en ~/.cache/mydotfiles/. Se
# escribe desde los log_* y run(), no redirigiendo toda la salida: gum
# necesita la terminal para dibujar la TUI.
LOG_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/mydotfiles"
LOG_FILE="${LOG_FILE:-}"
LOG_KEEP=20

log_init() {
  mkdir -p "$LOG_DIR" 2>/dev/null || return 0
  LOG_FILE="$LOG_DIR/install-$TIMESTAMP.log"
  {
    echo "# mydotfiles install $(date '+%Y-%m-%d %H:%M:%S')"
    echo "# args: $*"
    echo "# so: $(os_kind) (detectado: $(detect_os)) · dry-run: $DRY_RUN · yes: $ASSUME_YES"
    echo "# repo: $DOTFILES @ $(git -C "$DOTFILES" rev-parse --short HEAD 2>/dev/null)$(
      [[ -n "$(git -C "$DOTFILES" status --porcelain 2>/dev/null)" ]] && echo ' (con cambios)'
    )"
  } >"$LOG_FILE"
  # Conserva solo los últimos LOG_KEEP
  ls -1t "$LOG_DIR"/install-*.log 2>/dev/null | tail -n +$((LOG_KEEP + 1)) | while read -r old; do
    rm -f "$old"
  done
}

log_file() {
  [[ -n "$LOG_FILE" ]] && printf '%s %s\n' "$(date +%H:%M:%S)" "$*" >>"$LOG_FILE"
  return 0
}

log_info() { printf '  \033[34m•\033[0m %s\n' "$*"; log_file "INFO  $*"; }
log_ok() { printf '  \033[32m✓\033[0m %s\n' "$*"; log_file "OK    $*"; }
log_skip() { printf '  \033[90m↷ %s\033[0m\n' "$*"; log_file "SKIP  $*"; }
log_warn() { printf '  \033[33m!\033[0m %s\n' "$*" >&2; log_file "WARN  $*"; }
log_err() { printf '  \033[31m✗\033[0m %s\n' "$*" >&2; log_file "ERROR $*"; }

# ── Plataforma ───────────────────────────────────────────────────────────────

# SO detectado de la máquina actual.
detect_os() {
  if [[ "${OSTYPE:-}" == darwin* ]]; then
    echo mac
  elif grep -qi microsoft /proc/version 2>/dev/null; then
    echo wsl
  else
    echo linux
  fi
}

# SO para el que se instala: el elegido en la TUI/--os o el detectado.
os_kind() { echo "${TARGET_OS:-$(detect_os)}"; }

has() { command -v "$1" >/dev/null 2>&1; }

# Rellena con espacios hasta N caracteres (printf %-Ns cuenta bytes, no
# caracteres, y descuadra con tildes).
pad() {
  local text="$1" width="$2"
  printf '%s%*s' "$text" $((width - ${#text})) ''
}

# ── Ejecución ────────────────────────────────────────────────────────────────

# Ejecuta un comando, o solo lo muestra en modo --dry-run. El comando y su
# stderr quedan también en el log.
run() {
  local rc
  if [[ "$DRY_RUN" == 1 ]]; then
    printf '  \033[90m[dry-run] %s\033[0m\n' "$*"
    log_file "DRY   $*"
    return 0
  fi
  log_file "RUN   $*"
  if [[ -n "$LOG_FILE" ]]; then
    "$@" 2> >(tee -a "$LOG_FILE" >&2)
  else
    "$@"
  fi
  rc=$?
  [[ $rc != 0 ]] && log_file "FAIL  ($rc) $*"
  return $rc
}

# Pregunta sí/no. Con --yes o --dry-run responde siempre que sí.
confirm() {
  [[ "$ASSUME_YES" == 1 || "$DRY_RUN" == 1 ]] && return 0
  gum confirm "$1"
}

# ── Symlinks ─────────────────────────────────────────────────────────────────

# Quita la barra final para comparar rutas ("dir/" == "dir").
_strip_slash() {
  local p="$1"
  while [[ "$p" == */ && "$p" != / ]]; do p="${p%/}"; done
  echo "$p"
}

# Estado de un enlace: ok | pending | conflict
link_status() {
  local src dst target
  src="$(_strip_slash "$1")"
  dst="$2"
  if [[ -L "$dst" ]]; then
    target="$(_strip_slash "$(readlink "$dst")")"
    [[ "$target" == "$src" ]] && echo ok || echo conflict
  elif [[ -e "$dst" ]]; then
    echo conflict
  else
    echo pending
  fi
}

# Mueve una ruta existente a <ruta>.backup-<timestamp>.
backup() {
  local path="$1" dest="$1.backup-$TIMESTAMP"
  run mv "$path" "$dest"
  log_warn "Backup: $path → $dest"
}

# Crea src ← dst de forma idempotente. Si dst ya existe y no apunta a src,
# lo respalda antes (nunca borra nada).
link() {
  local src="$1" dst="$2"
  case "$(link_status "$src" "$dst")" in
    ok)
      log_skip "$dst ya enlazado"
      return 0
      ;;
    conflict)
      if ! confirm "$dst ya existe y no apunta a $src. ¿Hacer backup y reemplazar?"; then
        log_warn "Omitido $dst"
        return 0
      fi
      backup "$dst"
      ;;
  esac
  run mkdir -p "$(dirname "$dst")"
  run ln -s "$src" "$dst"
  log_ok "$dst → $src"
}

# ── Ficheros ─────────────────────────────────────────────────────────────────

# Añade una línea a un fichero solo si no está ya (nunca sobrescribe).
ensure_line() {
  local file="$1" line="$2"
  if [[ -f "$file" ]] && grep -qxF "$line" "$file"; then
    log_skip "$file ya contiene: $line"
    return 0
  fi
  if [[ "$DRY_RUN" == 1 ]]; then
    run "echo '$line' >> $file"
  else
    # Si el fichero no acaba en salto de línea, la línea quedaría pegada.
    [[ -s "$file" && -n "$(tail -c 1 "$file")" ]] && printf '\n' >>"$file"
    printf '%s\n' "$line" >>"$file"
  fi
  log_ok "Añadido a $file: $line"
}

# Quita una línea exacta de un fichero, con backup previo del fichero.
remove_line() {
  local file="$1" line="$2" tmp
  if [[ -L "$file" ]]; then
    log_err "$file es un enlace: no se edita para no modificar su destino"
    return 1
  fi
  run cp -p "$file" "$file.backup-$TIMESTAMP"
  if [[ "$DRY_RUN" == 1 ]]; then
    run "quitar de $file: $line"
  else
    tmp="$(mktemp)"
    grep -vxF "$line" "$file" >"$tmp" || true
    cat "$tmp" >"$file"
    rm -f "$tmp"
  fi
  log_ok "Quitado de $file (backup en $file.backup-$TIMESTAMP): $line"
}

# Clona un repo si no existe ya. Argumentos extra se pasan a git clone.
git_clone() {
  local repo="$1" dst="$2"
  shift 2
  if [[ -d "$dst/.git" ]]; then
    log_skip "$(basename "$dst") ya clonado"
    return 0
  fi
  run git clone --depth 1 "$@" "$repo" "$dst"
  log_ok "Clonado $(basename "$dst")"
}

# Descarga y descomprime un zip en un directorio.
fetch_zip() {
  local url="$1" dst="$2" tmp
  tmp="$(mktemp -d)"
  run curl -fsSL -o "$tmp/pkg.zip" "$url"
  run mkdir -p "$dst"
  run unzip -oq "$tmp/pkg.zip" -d "$dst"
  rm -rf "$tmp"
}

# ── Homebrew ─────────────────────────────────────────────────────────────────

brewfile() { echo "$DOTFILES/install/brew/$1.Brewfile"; }

# Homebrew sin lo que no hace falta para instalar: sin actualizarse solo en
# cada `brew install` (se actualiza una vez por ejecución, brew_update_once),
# sin limpieza al terminar y sin revisar ni actualizar lo que depende de lo
# instalado.
export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1 \
  HOMEBREW_NO_INSTALLED_DEPENDENTS_CHECK=1 HOMEBREW_NO_ENV_HINTS=1

# Una vez por ejecución, antes de la primera instalación. Cada módulo va en
# una subshell, así que la marca es un fichero.
brew_update_once() {
  local mark="${TMPDIR:-/tmp}/mydotfiles-brew-update-$TIMESTAMP"
  [[ -e "$mark" ]] && return 0
  log_info "Actualizando el índice de Homebrew (una vez por ejecución)"
  run brew update --quiet || log_warn "brew update falló: se instala con el índice que hay"
  : >"$mark"
}

# Instala fórmulas (formula) o casks (cask) en una sola llamada, con la
# salida de brew a la vista (descargas y progreso). Los nombres tap/nombre
# añaden el tap solos.
brew_install() {
  local kind="$1"
  shift
  [[ $# -gt 0 ]] || return 0
  brew_update_once
  run brew install "--$kind" "$@"
}

# Fórmulas y casks instalados (nombre corto), en BREW_INSTALLED. `brew bundle
# check` tarda ~0,4 s por Brewfile y el chequeo inicial lo lanzaba una vez por
# módulo; `brew list` tarda centésimas. Se rellena en el shell actual (no
# dentro de $(...)) para que las subshells lo hereden; tras instalar con brew
# hay que vaciarlo (brew_cache_reset).
BREW_INSTALLED=""
brew_prime() {
  has brew || return 0
  BREW_INSTALLED=" $({ brew list --formula -1 && brew list --cask -1; } 2>/dev/null | tr '\n' ' ') "
}
brew_cache_reset() { BREW_INSTALLED=""; }

# true si la fórmula o cask (admite tap/nombre) está instalada.
brew_has() {
  [[ -n "$BREW_INSTALLED" ]] || brew_prime
  [[ "$BREW_INSTALLED" == *" ${1##*/} "* ]]
}

# Líneas brew y cask del Brewfile del módulo, como "brew nombre" o "cask
# nombre". Los tap no hacen falta: brew los añade al instalar tap/nombre.
brewfile_entries() {
  local kind name rest
  while read -r kind name rest; do
    case "$kind" in brew | cask) ;; *) continue ;; esac
    name="${name#\"}"
    echo "$kind ${name%%\"*}"
  done <"$(brewfile "$1")"
}

# true si todas las dependencias del Brewfile del módulo están instaladas
# (las desactualizadas cuentan como instaladas).
brew_satisfied() {
  local kind name
  has brew || return 1
  while read -r kind name; do
    brew_has "$name" || return 1
  done < <(brewfile_entries "$1")
}

# Instala lo que falte del Brewfile del módulo sin actualizar lo ya instalado.
# Con brew install directo y no brew bundle, que esconde la salida de brew.
brew_bundle() {
  local kind name formulas="" casks=""
  if brew_satisfied "$1"; then
    log_skip "Paquetes de $1 ya instalados"
    return 0
  fi
  while read -r kind name; do
    brew_has "$name" && continue
    if [[ "$kind" == cask ]]; then casks="$casks $name"; else formulas="$formulas $name"; fi
  done < <(brewfile_entries "$1")
  log_info "Instalando con brew:$formulas$casks"
  brew_install formula $formulas
  brew_install cask $casks
  brew_cache_reset
  log_ok "Paquetes de $1 instalados"
}

# ── Actualizaciones ──────────────────────────────────────────────────────────

# Las comprobaciones lentas (brew outdated, rustup check, git ls-remote) se
# lanzan a la vez en segundo plano con outdated_start y escriben en
# OUTDATED_DIR; outdated_wait espera y deja BREW_OUTDATED en el shell actual.
# brew usa el índice local: `mydotfiles update` hace antes brew update.
OUTDATED_DIR=""
BREW_OUTDATED=""

outdated_start() {
  OUTDATED_DIR="$(mktemp -d "${TMPDIR:-/tmp}/mydotfiles-outdated.XXXXXX")"
  if has brew; then
    { brew outdated --formula --verbose && brew outdated --cask --verbose; } \
      >"$OUTDATED_DIR/brew" 2>/dev/null &
  fi
}

outdated_wait() {
  wait
  BREW_OUTDATED=" $(awk '{ n = $1; sub(/.*\//, "", n); printf "%s ", n }' "$OUTDATED_DIR/brew" 2>/dev/null) "
}

outdated_cleanup() {
  [[ -n "$OUTDATED_DIR" ]] && rm -rf "$OUTDATED_DIR"
  OUTDATED_DIR=""
}

# true si la fórmula o cask (admite tap/nombre) tiene versión nueva.
brew_is_outdated() { [[ "$BREW_OUTDATED" == *" ${1##*/} "* ]]; }

# "nombre (instalada) < nueva" de brew outdated --verbose.
brew_outdated_line() {
  awk -v n="${1##*/}" '{ m = $1; sub(/.*\//, "", m) } m == n { print; exit }' "$OUTDATED_DIR/brew" 2>/dev/null
}

# Entradas desactualizadas de los Brewfiles dados, como "brew nombre".
brewfile_outdated() {
  local f kind name
  for f in "$@"; do
    [[ -f "$(brewfile "$f")" ]] || continue
    while read -r kind name; do
      brew_has "$name" && brew_is_outdated "$name" && echo "$kind $name"
    done < <(brewfile_entries "$f")
  done
  return 0
}

# Actualiza solo lo desactualizado de los Brewfiles dados.
brew_upgrade_brewfiles() {
  local kind name formulas="" casks="" line
  while read -r kind name; do
    [[ -n "$name" ]] || continue
    line="$(brew_outdated_line "$name")"
    log_info "${line:-$name}"
    if [[ "$kind" == cask ]]; then casks="$casks $name"; else formulas="$formulas $name"; fi
  done < <(brewfile_outdated "$@")
  if [[ -z "$formulas$casks" ]]; then
    log_skip "Paquetes de brew al día"
    return 0
  fi
  # shellcheck disable=SC2086
  [[ -z "$formulas" ]] || run brew upgrade --formula $formulas
  # shellcheck disable=SC2086
  [[ -z "$casks" ]] || run brew upgrade --cask $casks
  brew_cache_reset
  log_ok "Actualizado con brew:$formulas$casks"
}

# Ejecuta un comando con tiempo límite en segundos (timeout no existe en
# todos los macOS; perl sí).
with_timeout() {
  local secs="$1"
  shift
  if has timeout; then
    timeout "$secs" "$@"
  else
    perl -e 'alarm shift; exec @ARGV' "$secs" "$@"
  fi
}

# Escribe en el fichero dado el nombre del repo clonado si el remoto tiene
# commits nuevos. Para lanzar en segundo plano.
git_check_remote() {
  local dir="$1" out="$2" remote local_head
  [[ -d "$dir/.git" ]] || return 0
  remote="$(GIT_TERMINAL_PROMPT=0 with_timeout 8 git -C "$dir" ls-remote origin HEAD 2>/dev/null | cut -f1)"
  local_head="$(git -C "$dir" rev-parse HEAD 2>/dev/null)"
  [[ -n "$remote" && "$remote" != "$local_head" ]] && echo "$(basename "$dir")" >>"$out"
  return 0
}

# Lleva un repo clonado a la última versión del remoto. Son clones de solo
# lectura (plugins): si tienen cambios locales no se tocan.
git_pull_clone() {
  local dir="$1"
  if [[ -n "$(git -C "$dir" status --porcelain 2>/dev/null)" ]]; then
    log_warn "$(basename "$dir") tiene cambios locales: no se actualiza"
    return 0
  fi
  run git -C "$dir" fetch --depth 1 origin HEAD
  run git -C "$dir" reset --hard --quiet FETCH_HEAD
  if [[ -f "$dir/.gitmodules" ]]; then
    run git -C "$dir" submodule update --init --depth 1
  fi
  log_ok "$(basename "$dir") actualizado"
}

# ── WSL ──────────────────────────────────────────────────────────────────────

# win32yank para el portapapeles de tmux y nvim en WSL.
install_win32yank() {
  local bin="$HOME/.local/bin/win32yank.exe" tmp
  if [[ -x "$bin" ]]; then
    log_skip "win32yank ya instalado"
    return 0
  fi
  tmp="$(mktemp -d)"
  fetch_zip "https://github.com/equalsraf/win32yank/releases/latest/download/win32yank-x64.zip" "$tmp"
  run mkdir -p "$HOME/.local/bin"
  run mv "$tmp/win32yank.exe" "$bin"
  run chmod +x "$bin"
  rm -rf "$tmp"
  log_ok "win32yank instalado en $bin"
}

# Directorio home de Windows visto desde WSL (/mnt/c/Users/<user>).
windows_home() {
  local profile
  profile="$(cmd.exe /c 'echo %USERPROFILE%' 2>/dev/null | tr -d '\r')"
  [[ -n "$profile" ]] && wslpath "$profile"
}

# ── Estado ───────────────────────────────────────────────────────────────────

# Combina varios estados en uno: ok | pending | partial | conflict
combine_status() {
  local s any_ok=0 any_pending=0
  for s in "$@"; do
    case "$s" in
      conflict) echo conflict && return ;;
      ok) any_ok=1 ;;
      # Viene de otro combine_status: tiene algo hecho y algo pendiente
      partial) any_ok=1 any_pending=1 ;;
      *) any_pending=1 ;;
    esac
  done
  if [[ $any_pending == 0 ]]; then
    echo ok
  elif [[ $any_ok == 1 ]]; then
    echo partial
  else
    echo pending
  fi
}

# Convierte una condición (exit code) en ok | pending.
status_of() { "$@" >/dev/null 2>&1 && echo ok || echo pending; }

# ── Selección múltiple ───────────────────────────────────────────────────────

# Lista de selección múltiple que marca con espacio o x (gum choose solo usa x
# o tab y no deja cambiar las teclas). Lee de stdin líneas
# "valor<TAB>texto<TAB>1|0" (1 = preseleccionado) e imprime los valores
# elegidos, uno por línea. Una línea con valor "#" es la cabecera de una
# sección: se dibuja con su texto y el cursor la salta. Dibuja en /dev/tty
# para poder usarse dentro de $(...).
# Teclas: espacio/x marcar · ↑↓/k j mover · a todos · enter confirmar · esc salir
choose_many() {
  local header="$1" values=() labels=() marks=() n=0 cur=-1 i key rest saved line
  while IFS=$'\t' read -r line rest; do
    [[ -z "$line" ]] && continue
    values[n]="$line"
    labels[n]="${rest%$'\t'*}"
    marks[n]="${rest##*$'\t'}"
    [[ $cur == -1 && "$line" != "#" ]] && cur=$n
    n=$((n + 1))
  done
  [[ $cur == -1 ]] && return 0

  saved="$(stty -g </dev/tty)"
  _choose_many_restore() {
    stty "$saved" </dev/tty
    printf '\033[?25h' >/dev/tty
  }
  trap '_choose_many_restore; exit 130' INT TERM
  stty -echo -icanon </dev/tty
  printf '\033[?25l' >/dev/tty

  # Mueve el cursor un paso (-1 o 1) saltando cabeceras; no sale de la lista
  _choose_many_move() {
    local j=$((cur + $1))
    while ((j >= 0 && j < n)) && [[ "${values[j]}" == "#" ]]; do j=$((j + $1)); done
    ((j >= 0 && j < n)) && cur=$j
  }

  _choose_many_draw() {
    local j cursor box
    printf '\033[2K\033[1;38;5;212m%s\033[0m\n' "$header"
    for ((j = 0; j < n; j++)); do
      if [[ "${values[j]}" == "#" ]]; then
        printf '\033[2K  \033[1m%s\033[0m\n' "${labels[j]}"
        continue
      fi
      cursor="  "
      [[ $j == "$cur" ]] && cursor=$'\033[38;5;212m>\033[0m '
      if [[ "${marks[j]}" == 1 ]]; then box=$'\033[32m[✓]\033[0m'; else box=$'\033[90m[ ]\033[0m'; fi
      printf '\033[2K  %s%s %s\n' "$cursor" "$box" "${labels[j]}"
    done
    printf '\033[2K\033[90m%s\033[0m\n' "espacio/x marcar · ↑↓ mover · a todos · enter confirmar · esc salir"
  }

  _choose_many_draw >/dev/tty
  while :; do
    IFS= read -rsn1 key </dev/tty
    case "$key" in
      $'\033')
        rest=""
        IFS= read -rsn2 -t 1 rest </dev/tty
        case "$rest" in
          "[A" | "OA") _choose_many_move -1 ;;
          "[B" | "OB") _choose_many_move 1 ;;
          "")
            _choose_many_restore
            trap - INT TERM
            return 130
            ;;
        esac
        ;;
      k) _choose_many_move -1 ;;
      j) _choose_many_move 1 ;;
      " " | x | X)
        if [[ "${marks[cur]}" == 1 ]]; then marks[cur]=0; else marks[cur]=1; fi
        ;;
      a | $'\001')
        # Si todo está marcado desmarca todo; si no, marca todo
        rest=0
        for ((i = 0; i < n; i++)); do
          [[ "${values[i]}" == "#" || "${marks[i]}" == 1 ]] || rest=1
        done
        for ((i = 0; i < n; i++)); do marks[i]=$rest; done
        ;;
      "") break ;;
    esac
    printf '\033[%dA' $((n + 2)) >/dev/tty
    _choose_many_draw >/dev/tty
  done

  _choose_many_restore
  trap - INT TERM
  for ((i = 0; i < n; i++)); do
    [[ "${values[i]}" != "#" && "${marks[i]}" == 1 ]] && echo "${values[i]}"
  done
  return 0
}
