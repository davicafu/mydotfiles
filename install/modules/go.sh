# Go (toolchain)

go_desc() { echo "Go toolchain"; }
go_supported() { return 0; }
go_default() { return 1; }

go_status() { status_of brew_satisfied go; }

go_install() {
  brew_bundle go
  case ":$PATH:" in
    *":$HOME/go/bin:"*) ;;
    *) log_info "Los binarios de 'go install' van a ~/go/bin, que no está en el PATH" ;;
  esac
}

# Actualizar el toolchain se confirma aparte. Para cada proyecto manda su
# go.mod: con GOTOOLCHAIN=auto, Go descarga la versión que pida.
go_update() {
  if [[ -z "$(brewfile_outdated go)" ]]; then
    log_skip "Go al día"
    return 0
  fi
  if confirm "¿Actualizar Go ($(brew_outdated_line go))?"; then
    brew_upgrade_brewfiles go
  else
    log_skip "Go sin actualizar"
  fi
}
