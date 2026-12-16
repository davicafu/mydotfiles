# Ollama (modelos de IA en local). La fórmula trae el CLI y el servidor; en mac
# también vale la app de ollama.com, que deja el CLI en /usr/local/bin.
# Opcional: no viene marcado.

ollama_desc() { echo "Ollama modelos de IA en local"; }
ollama_supported() { return 0; }
ollama_default() { return 1; }

ollama_ok() { has ollama || [[ -d /Applications/Ollama.app ]] || brew_satisfied ollama; }

ollama_status() { status_of ollama_ok; }

ollama_install() {
  if ollama_ok; then
    log_skip "Ollama ya instalado"
    return 0
  fi
  brew_bundle ollama
  log_info "Para arrancar el servidor: brew services start ollama (o ollama serve)"
}
