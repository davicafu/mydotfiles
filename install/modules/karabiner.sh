# Karabiner-Elements (remapeo de teclado). Solo macOS.
# karabiner/karabiner.json, por teclado:
# - Redragon inalámbrico (vendor 13652), por receptor 2.4G (producto 64009) y por Bluetooth
#   (64007, "BT5.0 KB"): Option izquierda ↔ Cmd izquierda, para que Cmd quede junto al espacio
#   como en el Mac. Por Bluetooth se identifica también como dispositivo apuntador, y Karabiner
#   no modifica esos por defecto: lleva is_pointing_device y ignore=false ("Modify events").
# - Teclado del portátil: º ↔ <.
# Se enlaza la carpeta entera, no el fichero: Karabiner reescribe karabiner.json sustituyéndolo,
# y eso rompería un enlace al fichero.

karabiner_desc() { echo "Karabiner-Elements remapeo de teclados"; }
karabiner_supported() { [[ "$(os_kind)" == mac ]]; }
karabiner_default() { return 0; }

# Puede estar instalado desde el .dmg, sin brew
karabiner_app_ok() { [[ -d /Applications/Karabiner-Elements.app ]] || brew_satisfied karabiner; }

karabiner_status() {
  combine_status \
    "$(status_of karabiner_app_ok)" \
    "$(link_status "$DOTFILES/karabiner" "$CONFIG_DIR/karabiner")"
}

karabiner_install() {
  if karabiner_app_ok; then
    log_skip "Karabiner-Elements ya instalado"
  else
    brew_bundle karabiner
    log_info "Abre Karabiner-Elements y concede los permisos (extensión del driver y monitorización de entrada)"
  fi
  link "$DOTFILES/karabiner" "$CONFIG_DIR/karabiner"
}
