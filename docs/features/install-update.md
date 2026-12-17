# Comando `mydotfiles` con modo de actualización

## Objetivo

Hoy, volver a ejecutar `install.sh` sobre una máquina ya instalada solo comprueba y salta lo que hay: no actualiza nada (brew va con `--no-upgrade`, `git_clone` no hace pull, las copias no se refrescan). Se quiere:

- Un comando `mydotfiles` con subcomandos `install`, `update` y `status`.
- Un modo `update` opcional que actualiza lo instalado. `install` sigue sin tocar lo que ya está.
- Que `mydotfiles status` avise en azul de que hay una actualización disponible, además del estado de instalación, sin volverse lento (hoy tarda menos de 2 s).

## Alcance

1. **Comando.** `install.sh` acepta un subcomando como primer argumento: `install` (por defecto, el comportamiento actual), `update` y `status`. Se enlaza en `~/.local/bin/mydotfiles` (ya está en el PATH), así que `mydotfiles update tmux` funciona desde cualquier sitio. `./install.sh`, `./install.sh --status` y el resto de opciones siguen funcionando igual.
2. **Estado de actualización.** Es aparte del de instalación: un módulo `ok` o `partial` puede tener además `↑ actualización`, en azul (34), al final de su línea (así no se descuadran las columnas), y `status` acaba con el número de módulos con actualización. Las comprobaciones se lanzan a la vez, en segundo plano, una sola vez por ejecución y cacheadas, como `brew_prime`:

   | Fuente | Comprobación | Coste medido |
   |---|---|---|
   | brew (Brewfiles de cada módulo, `TOOLS_CATALOG`, go) | `brew outdated --formula` y `--cask`, una llamada, con el índice local (sin `brew update`) | ~1,5 s |
   | Rust | `rustup check` | ~0,15 s |
   | Repos clonados (`git_clone`: plugins de tmux) | `git ls-remote` en paralelo contra el `HEAD` local, con tiempo límite | por medir |
   | Skills personales (`agents/skills`) | ficheros del repo que la copia no tiene o tiene distintos (lo que solo está en la copia no cuenta) | local, inmediato |
   | Config `repo` de opencode | huella (`cksum`) de la config del repo guardada en `.mydotfiles-repo` al copiar; sin huella, comparación de ficheros | local, inmediato |

   Cada módulo define opcionalmente `<módulo>_outdated` (código de salida 0 si hay algo que actualizar). Los módulos que no lo definen nunca muestran el aviso.
3. **`mydotfiles update [módulo...]`.**
   - Sin módulos, la TUI muestra solo los módulos con actualización disponible, preseleccionados.
   - Primero ejecuta `brew update` una vez y vuelve a calcular lo desactualizado; después hace `brew upgrade` solo de los paquetes desactualizados de los módulos elegidos.
   - Repos clonados: `git pull --ff-only` (y submódulos en los plugins de tmux).
   - **Rust y Go piden confirmación** y, si dices que sí, ejecutan el comando (`rustup update`; `brew upgrade go`). Con `-y` no preguntan.
   - Skills personales y opencode `repo`: no se sobrescriben sin más. Lista lo que difiere del repo y pregunta uno por uno. Si dices que sí, hace un backup en `~/.cache/mydotfiles/` y copia encima los ficheros del repo; lo que solo tiene la máquina se queda.
   - Skills de terceros: `npx skills update -g`, solo si `update` va sin módulos o con `agents`, `claude`, `opencode` o `gentleshell`.
   - Respeta `--dry-run` y deja log como `install`.
4. **Documentación.** README (uso y comandos) y CLAUDE.md al día.

## Fuera de alcance

- Avisar en `status` de actualizaciones de skills de terceros: el CLI de skills.sh no tiene comando de comprobación (solo `update`) y lanzarlo cuesta segundos. `update` las actualiza siempre.
- Herramientas que se actualizan solas (Claude Code, Zed): no se comprueban.
- Refrescar el índice de brew en `status`: usa el índice local; `update` sí lo refresca, así que puede encontrar más.
- Actualizar plugins de nvim (lazy.nvim) o de tmux por su propio gestor.

## Checklist

- [x] Subcomandos `install | update | status` en `install.sh`; los flags actuales siguen funcionando → `./install.sh --status` y `./install.sh status` dan lo mismo
- [x] Enlace `~/.local/bin/mydotfiles` → `mydotfiles status` funciona desde otro directorio
- [x] `load_outdated`: comprobaciones en paralelo y cacheadas; `<módulo>_outdated` en los módulos con brew, rust, tmux, agents y opencode → `status` muestra el aviso en azul en esta máquina (rustup tiene 1.29.3 disponible)
- [x] `status` sigue por debajo de ~2,5 s → medido con `time`
- [x] `update`: brew upgrade selectivo, git pull, confirmación de rust/go, diff y backup de las copias → probado con `--dry-run` y en un `HOME` desechable
- [x] TUI de `update` con solo lo desactualizado → probada en un tmux aislado
- [x] README y CLAUDE.md al día

## Criterios de aceptación

- `/bin/bash -n` sin errores en `install.sh`, `install/lib.sh` y los módulos (bash 3.2).
- `mydotfiles install` sobre lo instalado no actualiza nada, igual que hoy.
- `mydotfiles status` marca en azul solo los módulos con algo que actualizar y no tarda notablemente más que ahora.
- `mydotfiles update` no sobrescribe ninguna copia sin preguntar y siempre deja un backup; Rust y Go piden confirmación salvo con `-y`.

## Evidencia

Probado en esta máquina (macOS, 2026-12-17):

- `/bin/bash -n` sin errores en `install.sh`, `install/lib.sh` y todos los módulos. `shfmt -i 2 -ci`: no añade diferencias nuevas (las de `lib.sh` y `herdr.sh` ya estaban).
- `mydotfiles status` desde `/tmp` (por el enlace `~/.local/bin/mydotfiles`): resuelve el repo y tarda 1,8–2,6 s. Marca en azul 8 módulos: git (git, git-lfs), tools (10 herramientas), p10k, rust (rustup 1.29.1 → 1.29.3), nvim (neovim 0.13.0…), go (1.27.2 → 1.27.5), opencode (engram 3.5.1 → 3.8.0) y agents (`clickhouse-cloud-ops` distinta del repo).
- `mydotfiles update --dry-run -y`: muestra el `brew upgrade` de cada módulo solo con lo desactualizado, `rustup update`, la skill con backup y `npx skills update -g`.
- `mydotfiles update -y tmux` (real): trajo `vim-tmux-navigator` de `e41c431` a `fb21785`; el siguiente `status` ya no marca tmux.
- TUI de `update` en un tmux aislado: solo lista los módulos con actualización, todos marcados.
- Fallo encontrado y corregido: el helper `git_update` de `lib.sh` chocaba con el gancho del módulo `git` (se renombró a `git_pull_clone`). La primera prueba real con `tmux` también actualizó las skills de terceros (49, sin borrar ninguna ni dejar enlaces rotos); ahora solo se hace sin módulos o con `agents` o un agente.
