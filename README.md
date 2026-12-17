# mydotfiles

Dotfiles para macOS (Ghostty) y WSL (WezTerm): zsh, tmux, zellij y Neovim (LazyVim).

## Instalación

```bash
git clone <url-del-repo> ~/mydotfiles
cd ~/mydotfiles
./install.sh
```

Cualquier ejecución de `install.sh` (salvo `--dry-run`) enlaza el script como `~/.local/bin/mydotfiles`, también `status`. Para tener el comando sin instalar nada todavía:

```bash
git clone <url-del-repo> ~/mydotfiles && ~/mydotfiles/install.sh status
```

Desde ahí `mydotfiles` (`install`, `status`, `update`…) funciona desde cualquier carpeta en cuanto `~/.local/bin` esté en el PATH, que lo pone el módulo `zsh`. Hasta entonces, usa `~/.local/bin/mydotfiles` o `~/mydotfiles/install.sh`. Ver [Comando `mydotfiles` y actualizaciones](#comando-mydotfiles-y-actualizaciones).
`install.sh` instala Homebrew y [gum](https://github.com/charmbracelet/gum) si faltan y abre una TUI que va por pasos. Cada opción muestra su estado delante de la descripción (`● instalado`, `◐ parcial`, `○ pendiente`, `✗ conflicto`), y lo que ya está instalado no sale marcado aunque sea de las de por defecto (lo parcial sí, porque le falta algo):

1. **Sistema operativo:** mac, linux o wsl (por defecto, el detectado)
2. **Terminal y shell**, por secciones: terminal (ghostty, por defecto en mac; wezterm, por defecto en linux/wsl), intérprete (zsh), prompt (powerlevel10k) y multiplexor (tmux por defecto, zellij)
3. **Paquetes**, por secciones: sistema (font, git, karabiner, monitorcontrol), editores y lenguajes (nvim, zed, go, rust) e IA (claude, opencode, gentleai, gentleshell, agents, herdr, orca, ollama). Vienen marcados font, git, karabiner, nvim, claude, gentleai, gentleshell, agents y herdr; karabiner, monitorcontrol, orca y gentleshell solo aparecen en mac
4. **Herramientas CLI**, con una descripción de cada una: las de siempre vienen marcadas y las opcionales no (ver tabla abajo). Se instalan de una en una, con `[n/total]` y un spinner; la salida de brew va al log y, si alguna falla, se ven sus últimas líneas
5. **Neovim** (si está marcado): `repo` (por defecto) o `limpia`
6. **opencode** (si está marcado): `repo` (por defecto) o `limpia`

En las listas se marca con **espacio** o **x**, `a` marca o desmarca todo, enter confirma y esc sale. Todas las secciones admiten varias opciones (p. ej. tmux y zellij).

Se puede ejecutar tantas veces como quieras porque solo aplica lo que falta:

- Los paquetes de cada módulo (`install/brew/*.Brewfile`) se instalan con un solo `brew install` por módulo, y las herramientas todas en una llamada, con la salida de brew a la vista (descargas y progreso). Solo se instala lo que falta: no se actualiza lo que ya tienes (para eso está `mydotfiles update`, abajo). Homebrew se actualiza una vez por ejecución, antes de la primera instalación, y no en cada `brew install`; tampoco hace limpieza ni revisa lo que depende de lo instalado. Las dependencias desactualizadas de lo que se instala sí se actualizan: brew lo hace siempre. Para saber qué falta se compara cada Brewfile con `brew list`, una sola vez, en vez de un `brew bundle check` por módulo: el chequeo inicial tarda alrededor de un segundo.
- Las configs se enlazan con symlinks. Si ya existe algo en esa ruta, se mueve a `<ruta>.backup-<fecha>` tras confirmar; nunca se borra nada.
- `~/.zshrc` y `~/.gitconfig` no se sobrescriben: solo se añade lo que falta.
- Cada ejecución deja un log en `~/.cache/mydotfiles/install-<fecha>.log` (se guardan los 20 últimos) con los comandos ejecutados, sus errores y el resultado de cada módulo.
- Los plugins de tmux solo se clonan si no existen (sí se inicializan sus submódulos si faltan), y los de nvim se instalan en las versiones de `lazy-lock.json` sin modificarlo.

```bash
./install.sh                  # TUI
./install.sh --status         # estado de cada módulo
./install.sh --dry-run        # muestra lo que haría sin tocar nada
./install.sh --all            # opciones por defecto, sin TUI
./install.sh --os linux --all # forzar el SO destino
./install.sh zsh nvim         # solo esos módulos
./install.sh --nvim limpia nvim # LazyVim starter en vez de la config del repo
./install.sh --opencode limpia opencode # opencode sin la config del repo
./install.sh --tools eza,bat,croc tools  # herramientas CLI concretas
./install.sh -y ...           # sin confirmaciones
```

### Comando `mydotfiles` y actualizaciones

Cada ejecución de `install.sh` lo enlaza como `~/.local/bin/mydotfiles`, así que se puede usar desde cualquier carpeta. Tiene tres subcomandos; sin ninguno es `install` y las opciones de arriba siguen valiendo:

```bash
mydotfiles install [módulo...]   # lo de siempre: instala lo que falta, no actualiza
mydotfiles status                # estado y, en azul, «↑ actualización» si hay versión nueva
mydotfiles update                # TUI solo con lo que tiene actualización, ya marcado
mydotfiles update tmux go        # solo esos módulos
mydotfiles update -y             # todo lo desactualizado, sin TUI ni confirmaciones
mydotfiles update --dry-run      # muestra lo que haría
```

`status` lanza las comprobaciones a la vez y tarda unos 2,5 s. Comprueba:

- **brew**: los paquetes de cada Brewfile y las herramientas CLI, con `brew outdated` sobre el índice local. `update` hace antes `brew update`, así que puede encontrar alguna más.
- **Rust**: `rustup check`.
- **Plugins de tmux**: `git ls-remote` contra el commit local.
- **Skills personales** (`agents/skills`): ficheros del repo que la copia de `~/.agents/skills` no tiene o tiene distintos. Lo que solo está en la copia no cuenta.
- **Config de opencode `repo`**: si la config del repo ha cambiado desde que se copió (la marca `.mydotfiles-repo` guarda su huella).

`update` actualiza solo lo desactualizado:

- brew: `brew upgrade` de esos paquetes.
- Plugins de tmux: se traen a la última versión del remoto (si tienen cambios locales, no se tocan).
- **Rust y Go piden confirmación** y ejecutan `rustup update` o `brew upgrade go`. Go va con brew: con `GOTOOLCHAIN=auto`, cada proyecto descarga la versión que pida su `go.mod`.
- Skills personales y config de opencode: enseña los ficheros distintos, pregunta una por una, hace backup en `~/.cache/mydotfiles/` y copia encima la versión del repo (lo propio de la máquina se queda).
- Skills de terceros: `npx skills update -g` (skills.sh no tiene forma rápida de saber si hay versión nueva, así que se actualizan siempre que se ejecuta `update` sin módulos o con `agents`, `claude`, `opencode` o `gentleshell`).

No se comprueban Claude Code ni Zed (se actualizan solos) ni los plugins de nvim (`:Lazy`).

| Módulo | Plataforma | Por defecto | Qué hace |
|---|---|---|---|
| `font` | mac, linux | sí | Inconsolata Nerd Font |
| `git` | todas | sí | git + git-lfs, incluye `git/config` desde `~/.gitconfig`, pide nombre y email (`user.name`/`user.email` globales) |
| `tools` | todas | sí | herramientas CLI elegidas una a una (ver abajo) |
| `zsh` | todas | sí | zsh y plugins, `~/.zshrc` que carga el repo, migración del layout antiguo, import de atuin, shell por defecto |
| `p10k` | todas | sí | powerlevel10k (la config está en `zsh/.p10k.zsh`) |
| `tmux` | todas | sí | tmux, `~/.config/tmux` + `~/.tmux.conf`, TPM y plugins, win32yank en WSL |
| `zellij` | todas | no | zellij, `~/.config/zellij` |
| `nvim` | todas | sí | neovim + formatters, kdlfmt (cargo; si no hay, instala Rust como el módulo `rust`), `~/.config/nvim` (variante `repo` o `limpia`), plugins, win32yank en WSL |
| `go` | todas | no | Go toolchain |
| `rust` | todas | no | Rust con [rustup](https://rustup.rs) (script oficial, `~/.cargo/bin`, se actualiza con `rustup update`). rustup y no la fórmula de brew porque Tauri lo necesita para los targets de móvil; si también está la fórmula `rust`, avisa de que sobra |
| `ghostty` | mac | sí | Ghostty, `~/.config/ghostty` |
| `wezterm` | todas | linux, wsl | mac: cask + `~/.wezterm.lua`; linux: `~/.wezterm.lua`; wsl: copia al home de Windows y winget |
| `claude` | todas | sí | [Claude Code](https://code.claude.com) con el script oficial (`~/.local/bin`, se actualiza solo). Si `claude` ya está (cask, npm…) no se toca. Lo conecta a las skills e instrucciones globales (ver `agents`) y a la barra de estado de `claude/statusline.sh` (modelo y effort, contexto, uso de 5 h, semanal y semanal de Fable): enlaza `~/.claude/statusline.sh` y pone `statusLine` en `~/.claude/settings.json` con jq (backup antes; pregunta si ya había otra). También enlaza los hooks de `claude/hooks` en `~/.claude/hooks` y los añade como `WorktreeCreate`/`WorktreeRemove`: dentro de herdr, los worktrees de Claude se crean y borran con herdr y salen como spaces |
| `opencode` | todas | no | opencode, `~/.config/opencode` (variante `repo`, copia de `opencode/`, o `limpia`); con `repo` también engram (memoria de los agentes) |
| `gentleai` | todas | sí | binario de [gentle-ai](https://github.com/Gentleman-Programming/gentle-ai), configurador de agentes de IA. Se instala con su script oficial en modo binario en `~/.local/bin` (comprueba el SHA-256), no con brew: Gentle Shell no arranca su instalador desde el prefijo de Homebrew. Si estaba con brew, se desinstala de ahí. `status`/`update` comparan la versión con la última release de GitHub. Solo se instala, no se ejecuta: `gentle-ai install` reescribe la config de cada agente (en opencode, la copia de `~/.config/opencode`, no el repo) |
| `gentleshell` | mac | sí | [Gentle Shell](https://github.com/Gentleman-Programming/gentle-shell), workspace de agentes de IA sobre pi con gentle-ai y Engram. Se instala sin TUI con `gentle-ai shell install --mode separate` (primero `--inspect`, luego `--confirm`) en `~/.gentle-shell/shell`, con su propio pi y Node, sin tocar `~/.pi`; tarda alrededor de un minuto. `~/.gentle-shell` se crea con permisos `700`, porque el instalador exige que la carpeta padre sea privada y el home de macOS es `750`. Lanzadores `gentle-shell` y `gs` en `~/.local/bin`. Instala gentle-ai si falta y enlaza `AGENTS.md` en su agente (`~/.gentle-shell/shell/agent`). Se actualiza desde el propio Gentle Shell |
| `agents` | todas | sí | AI Agents: skills personales de `agents/skills` e instrucciones globales de `agents/AGENTS.md` para Claude Code, opencode, pi y Gentle Shell: los que encuentre en la máquina, también los instalados fuera del repo (ver nota), y cómo instalar los packs de skills de terceros (Matt Pocock, find-skills, Ponytail, Impeccable y diseño frontend siempre; React/web si hay Node, Go si hay Go y Tauri si hay Rust) |
| `zed` | mac, linux | no | editor Zed (mac: cask; linux: script oficial en `~/.local`) |
| `orca` | mac | no | Orca, orquestador de agentes de IA con app de escritorio y móvil (cask `stablyai/orca/orca`). Opcional: herdr hace lo mismo gastando mucha menos memoria |
| `herdr` | todas | sí | [herdr](https://herdr.dev), orquestador de agentes de IA en TUI (fórmula `herdr`). Sustituye a Orca: gasta ~100 MB frente a ~1,4 GB, pero no tiene app móvil. Enlaza `herdr/config.toml`, `herdr/scripts` y `herdr/themes` en `~/.config/herdr` (uso de Claude en la barra de pestañas, panel de estado, PRs por space, worktrees, temas, navegación con Option; los scripts necesitan jq, fzf y gh), el plugin local `claude-usage` (popup con el `/usage` en `prefix+u`) y la integración oficial de herdr con Claude Code |
| `ollama` | todas | no | [Ollama](https://ollama.com), modelos de IA en local (fórmula `ollama`; si ya está la app de ollama.com, no hace nada). El servidor se arranca con `brew services start ollama` |
| `karabiner` | mac | sí | Karabiner-Elements (cask `karabiner-elements`), enlaza la carpeta `karabiner/` como `~/.config/karabiner`: en el teclado Redragon (receptor 2.4G y Bluetooth) intercambia Option y Cmd izquierdos para que Cmd quede junto al espacio; en el del portátil, º ↔ <. Al instalarlo por primera vez hay que abrir la app y conceder los permisos |
| `monitorcontrol` | mac | no | MonitorControl, brillo y volumen de monitores externos (cask `monitorcontrol`) |

**Herramientas CLI** (`install/modules/tools.sh`):

| Herramienta | Por defecto | Para qué sirve |
|---|---|---|
| `eza` | sí | `ls` moderno con iconos y vista de árbol (`ls`, `ll`, `la`, `lt`) |
| `bat` | sí | `cat` con resaltado de sintaxis |
| `fzf` | sí | buscador difuso interactivo (`cdf`, `ff`, `fg`, `fkill`) |
| `fd` | sí | `find` rápido y simple |
| `ripgrep` | sí | `grep` muy rápido que respeta `.gitignore` |
| `zoxide` | sí | `cd` que recuerda tus carpetas (`z carpeta`) |
| `atuin` | sí | historial de comandos con búsqueda (`Ctrl-R`) |
| `btop` | sí | monitor de CPU, RAM, disco y procesos |
| `mole` | no (solo mac) | limpieza y optimización del Mac |
| `hazelnut` | no | organizador automático de ficheros |
| `croc` | no | envía ficheros entre equipos con un código |
| `toilet` | no | banners de texto grandes en la terminal |
| `asciinema` | no | graba sesiones de terminal |
| `pandoc` | no | conversor de documentos (md, docx, pdf, html) |
| `chafa` | no | muestra imágenes en la terminal |

Los aliases y funciones de zsh usan eza, bat, fzf, fd, ripgrep, zoxide y atuin, y si falta alguna caen a los comandos del sistema (`ls`, `cat`, `find`, `grep`…). Al terminar, el instalador avisa de cada una que no esté instalada (desmarcada o porque brew falló) y de qué deja de funcionar. Si brew no consigue instalar alguna, el resto sigue y el módulo `tools` acaba en «Con errores».

En Linux/WSL hace falta antes: `sudo apt install -y build-essential git curl unzip`.

### Notas

- **Fuente:** configura `Inconsolata Nerd Font` en el terminal. En WSL hay que instalarla en Windows, no dentro de WSL.
- **zsh:** `~/.zshrc` es un fichero de cada máquina, no un enlace. Su primera línea carga la config del repo (`zsh/zshrc`, que carga `zsh/conf.d/*.zsh` por orden). Lo que añadan otros instaladores (mise…) queda debajo y se ejecuta después, sin tocar el repo. Lo de una sola máquina (alias, `source ~/.zshrc.local`…) va también ahí. `zsh-autosuggestions` y `zsh-syntax-highlighting` se cargan en el primer prompt, así que siempre quedan los últimos aunque haya cosas debajo.
  - Si ya existía un `~/.zshrc` normal, su contenido se conserva debajo de la línea del repo (con backup previo).
  - **Migración del layout antiguo** (`ZDOTDIR` → `~/.config/zsh`): el instalador quita la línea de `ZDOTDIR` de `~/.zshenv`, convierte en ficheros normales los `~/.zshenv`/`~/.zprofile` que eran enlaces, añade el historial que vivía en el repo a `~/.zsh_history` y mueve los restos (oh-my-zsh, zcompdump…) a `~/.local/state/mydotfiles/zsh-legacy-<fecha>/`. Todo con backup.
  - Las terminales y el servidor de tmux que ya estuvieran abiertos conservan el `ZDOTDIR` antiguo hasta que los cierres.
- **kdlfmt:** se instala en `~/.cargo/bin`, que zsh pone en el `PATH` (`10-brew.zsh`) para que conform lo encuentre.
- **git:** pide nombre y email sin valores de ejemplo: hay que escribirlos (Esc cancela). Si ya hay unos configurados salen precargados para mantenerlos o cambiarlos. Los guarda como `user.name`/`user.email` globales de ese ordenador, en `~/.gitconfig`. Con `--yes` no pregunta. `~/.gitconfig` incluye `git/config` con `[include]`. El include se añade al final, de modo que sus valores tienen prioridad, y el instalador avisa de qué claves cambian. `credential.helper = store` guarda las credenciales en texto plano en `~/.git-credentials`.
- **wezterm:** `.wezterm.lua` fija `default_domain = "WSL:Ubuntu"`, un dominio que fuera de Windows no existe.
- **zellij:** los plugins no funcionan con rutas relativas y los layouts tienen `/home/david` escrito a mano. El instalador ofrece reescribirlos a tu `$HOME` (opt-in, porque modifica ficheros del repo).
- **nvim:** hay dos variantes y se puede cambiar de una a otra volviendo a ejecutar el instalador:
  - `repo` (por defecto): enlaza la config del repo e instala los plugins en las versiones de `lazy-lock.json`. Para volver a sincronizarlos: `:Lazy restore`.
  - `limpia`: el LazyVim starter, sin personalizar.

  Al cambiar de variante (o si había otra config) se mueven a `*.backup-<fecha>` tanto `~/.config/nvim` como los datos de nvim (`~/.local/share/nvim`, `~/.local/state/nvim`, `~/.cache/nvim`), para que la variante nueva arranque desde cero. La TUI siempre propone `repo`, así que quien haya probado la limpia vuelve a la del repo con solo reejecutar.
- **opencode:** también tiene dos variantes, `repo` (por defecto, **copia** `opencode/` a `~/.config/opencode`) y `limpia` (`~/.config/opencode` vacío: opencode usa sus valores por defecto). Con `repo` la config es una carpeta de la máquina, no un enlace: lo que escriben opencode, Orca, engram o gentle-ai (`cli.json`, `service.json`, plugins que se registran solos…) se queda ahí y no ensucia el repo, y funciona igual desde la terminal que desde Orca. A cambio, los cambios no se sincronizan solos: para guardar en el repo la config del momento, cópiala a mano a `opencode/`; para volver a copiar la del repo, mueve `~/.config/opencode` y ejecuta otra vez el módulo. Si `~/.config/opencode` es un enlace al repo (layout antiguo), el instalador lo pasa a una copia y se lleva `cli.json`/`service.json` fuera del repo. Al cambiar de variante se mueve la config a `*.backup-<fecha>`; los datos de opencode (login, sesiones) no se tocan. La variante `repo` usa [engram](https://github.com/Gentleman-Programming/engram) (plugin `plugins/engram.ts` + MCP), que se instala desde el tap `gentleman-programming/tap`; `plugins/engram.ts` es el que genera `engram setup opencode`, y conviene regenerarlo al actualizar engram.
- **agents:** las skills de `agents/skills` son personales, para todos los repos, y las instrucciones de `agents/AGENTS.md` valen para todos los agentes. La base común es la misma para todos: las skills se copian a `~/.agents/skills/<skill>` (layout de `npx skills add -g`) y `agents/AGENTS.md` se enlaza en `~/.agents/AGENTS.md`. Encima, cada agente se conecta a su manera: Claude Code enlaza cada skill en `~/.claude/skills` y recibe una línea `@<repo>/agents/AGENTS.md` en `~/.claude/CLAUDE.md` (no lee `AGENTS.md`, y ese fichero es de cada máquina, como `~/.zshrc`: lo propio de cada trabajo se queda ahí); opencode lee `~/.agents/skills` y carga `~/.agents/AGENTS.md` con `instructions` en `opencode.json` en la variante `repo` (sumado al `AGENTS.md` de gentle-ai), y en la `limpia` se le enlaza `~/.config/opencode/AGENTS.md`; pi y Gentle Shell leen `~/.agents/skills` y reciben el enlace en `~/.pi/agent/AGENTS.md` y `~/.gentle-shell/shell/agent/AGENTS.md`. Los módulos `claude`, `opencode` y `gentleshell` conectan su agente al instalarse, y su `--status` sale parcial si falta; `agents` lo hace con todos los que encuentre, también los instalados fuera del repo (pi con npm, por ejemplo). Las skills se copian una vez y no se refrescan, como la config de opencode: si cambias una en la máquina, pásala al repo a mano; `AGENTS.md` es un enlace y los cambios del repo llegan solos. Lo que ya existe no se toca: una skill que el agente ya encuentra se deja, y un `AGENTS.md` propio se avisa y `--status` lo marca como conflicto. El `AGENTS.md` de cada proyecto manda sobre estas instrucciones.

## Configuración actual

### Shell

- zsh con prompt `powerlevel10k` lean de 2 lineas con iconos nerd font
- `atuin` para historial y `zoxide` para navegación rápida
- `zsh-autosuggestions` y `zsh-syntax-highlighting`
- aliases: `ls`/`ll`/`la`/`lt` con `eza`, `cat` con `bat`, `find` con `fd`, `grep` con `rg`
- helpers con `fzf`: `cdf`, `ff`, `fg`, `fkill`, `glc`
- arranque automatico de `zellij` con layout aleatorio (theme everfores, sakura y kanagawa). Se puede modificar en: `zsh/conf.d/60-functions.zsh` (función `zj`)
- `~/.local/bin` y `~/.cargo/bin` (si existe) en el `PATH` en todas las plataformas, delante de brew (`10-brew.zsh`): en el primero instalan Claude Code, Gentle Shell, Zed (linux) y `win32yank` (WSL); en el segundo, rustup y `cargo install`

### Git

- config global en `git/config`: aliases (`st`, `ci`, `br`, `co`, `df`, `lol`, `lola`, `af`...), colores, `less -FXRS` como pager, `vim` como editor, git-lfs

### Tmux (Recomendado)

- barra superior de estado personalizada
- se inicia con theme random-theme, configurable en mydotfiles/tmux/theme/random-theme.sh
- alias creado con tdev, con dos pestañas shell y workspace, esta última dividida en panes
- plugins: tpm, tmux-sensible, tmux-yank, vim-tmux-navigator, tmux-resurrect, tmux-which-key
- en WSL usa win32yank (también se usara en NeoVim)

### Zellij (Opcional)

- tema base `kanagawa` con `simplified_ui` activo y sin `pane_frames` por defecto
- layouts custom con barra superior `zjstatus` y barra inferior nativa
- pestañas listas para `shell`, `workspace`
- plugin `zellij_forgot` disponible con atajos de búsqueda

Solo en caso de tener problemas con los plugins:

```bash
# descarga de nuevo si crees que están corruptos
curl -L -o ~/.config/zellij/plugins/zellij_forgot.wasm https://github.com/karimould/zellij-forgot/releases/latest/download/zellij_forgot.wasm
curl -L -o ~/.config/zellij/plugins/zjstatus.wasm https://github.com/dj95/zjstatus/releases/download/v0.23.0/zjstatus.wasm

# borra cache y pide permisos otra vez explicitos
rm -rf ~/.cache/zellij
zellij
zellij plugin -- "file:$HOME/.config/zellij/plugins/zjstatus.wasm"
```

### Nvim

- Base `LazyVim`.
- Tema aleatorio entre `kanagawa`, `tokyonight-night` y `everforest`, configurable en `~/.config/nvim/init.lua`. En `lua/plugins/colors.lua` para instalar nuevos themes.
- Clipboard del sistema activo con `unnamedplus` (configuración en `lua/config/options.lua`).
- Soporte WSL para clipboard usando `win32yank`.
- LSPs instalados/configurados para Python y Go: `pyright`, `ruff`, `gopls`.
- Formatters activos: `ruff_format`, `gofmt`, `prettier`, `kdlfmt`, `shfmt`.
- Autocompletado con `blink.cmp`.
- UI/status: `lualine`, `incline`, `noice`, `smear`, `snacks`, `zen`.
- Navegación/archivos: `oil`.
- Diagnóstico y problemas: `trouble`, `nvim-lint`.
- Ayuda de atajos: `which-key`.
- Comentarios TODO: `todo-comments`.
- Markdown: configuración/plugin específico en `markdown.lua`.
- Syntax/parsing: `treesitter`.
- AI plugins: `copilot` (extra de LazyVim), `codecompanion`.
- Disabled plugins (`lua/disabled-plugins/`): `avante`, `copilot-chat`, `copilot.lua`.

### Agentes de IA

`agents/AGENTS.md` son las instrucciones globales, sin nada de ninguna empresa: qué skill usar según la tarea, el protocolo de trabajo (entender, planificar, cambiar, depurar con pruebas, verificar, informar) y los límites (nada hacia fuera sin aprobación, commits solo cuando se piden, producción en solo lectura).

Skills personales de `agents/skills`:

| Skill | Para qué |
|---|---|
| `thermo-nuclear-code-quality-review` | revisión de PRs muy estricta, centrada en mantenibilidad |
| `council-review` | la misma revisión con tres revisores independientes y conciliación (los lanza con `pi`, o con `gentle-shell` si no hay `pi`) |
| `clickhouse-cloud-ops` | diagnóstico de problemas en producción de ClickHouse Cloud, en solo lectura. Los accesos de cada organización van en `references/access.md`, que no se incluye |
| `daily` | resumen diario para el standup a partir del historial de Claude Code y git |

Packs de skills de terceros, que no están en el repo (`AGENTS_PACKS` en `install/modules/agents.sh`):

| Pack | Cuándo | Para qué |
|---|---|---|
| [Matt Pocock](https://github.com/mattpocock/skills) | siempre | solo las que usa `AGENTS.md`: `tdd`, `diagnosing-bugs`, `codebase-design`, `pr`, `handoff`… |
| [find-skills](https://github.com/vercel-labs/skills/tree/main/skills/find-skills) | siempre | busca en skills.sh una skill para la tarea y propone el comando para instalarla |
| [Ponytail](https://github.com/DietrichGebert/ponytail) | siempre | "senior vago": el cambio más pequeño que resuelve la tarea, sin abstracciones ni dependencias de más (`ponytail`, `ponytail-review`…) (licencia MIT) |
| [Impeccable](https://github.com/pbakaus/impeccable) | siempre | criterio de diseño de interfaces: `/impeccable` con comandos como `polish`, `audit` o `critique`, y detecta el diseño genérico de IA (licencia Apache-2.0) |
| [Diseño frontend (Anthropic)](https://github.com/anthropics/skills/tree/main/skills/frontend-design) | siempre | `frontend-design`: fija una dirección visual antes de escribir la interfaz, para que no salga genérica |
| [React y web (Vercel)](https://github.com/vercel-labs/agent-skills) | si hay Node | `vercel-react-best-practices` (rendimiento en React/Next.js), `web-design-guidelines` (accesibilidad, UX), `vercel-composition-patterns` |
| [Go (samber)](https://github.com/samber/cc-skills-golang) | si Go está instalado | estilo, errores, testing, concurrencia, rendimiento, seguridad, librerías habituales… (licencia MIT) |
| [Tauri v2](https://github.com/nodnarbnitram/claude-code-extensions) | si hay Rust (`cargo`) | `tauri-v2`: apps de escritorio y móvil con Tauri v2 (IPC, capabilities, build) (licencia MIT) |

Todos se instalan igual para todos los agentes de la máquina, con el CLI de [skills.sh](https://skills.sh) (necesita Node): `npx skills@latest add <repo> --skill <skills> -g -a <agentes> -y`. La copia queda en `~/.agents/skills`, que leen opencode, pi y Gentle Shell, y skills.sh la enlaza en `~/.claude/skills` para Claude Code. El instalador los ofrece en una lista, con los que faltan marcados, una sola vez por ejecución y al final de todo (paso «skills de terceros»), cuando ya están instalados los agentes de esa ejecución, si iba `claude`, `opencode`, `gentleshell` o `agents`. Se instalan con `-a claude-code pi`: `pi` escribe en `~/.agents/skills`, que vale para opencode, pi y Gentle Shell. Los elegidos se instalan a la vez (cada uno tarda unos segundos, casi todo red) y después se comprueba cada uno: si alguno no quedó instalado o falta en `~/.agents/.skill-lock.json` (escriben todos en ese fichero), se repite solo. Con `--yes`, `--dry-run` o sin Node solo muestra los comandos. Cuando ya están todos instalados, en vez de la lista ejecuta `npx skills@latest update -g -y`, que actualiza todas las skills globales de skills.sh (también las que hayas añadido tú) para todos los agentes a la vez; se puede lanzar a mano igual.

Como último paso, tanto al instalar como al actualizar (una actualización pisa los cambios), el instalador limita lo instalado. Primero quita con `npx skills remove -g` las skills de un pack que no están en su lista de `AGENTS_PACKS`, mirando su `source` en `~/.agents/.skill-lock.json` (necesita `jq`). Antes el pack de Matt Pocock instalaba el repo entero, con skills que Snyk marca como de riesgo, como `ea` o `triage`. Después añade al final del `SKILL.md` de impeccable una regla: no iniciar sesión en su CLI ni activar la subida de informes. Según su [política de privacidad](https://impeccable.style/privacy), los informes de `audit` y `critique` solo se suben con la sesión iniciada.

skills.sh borra una carpeta con el mismo nombre que ya haya en `~/.claude/skills`; antes de llamarlo, el instalador la mueve a `~/.cache/mydotfiles/skills-backup-<fecha>/`. Si tenías estos packs como plugins de Claude Code, desinstálalos (`claude plugin uninstall <plugin>`): si no, cada skill saldría dos veces.

### Herramientas opcionales

- `mole`, `hazelnut`, `croc`, `toilet`, `asciinema`, `pandoc` y `chafa`: se eligen en el paso "Herramientas CLI" del instalador (ver la tabla de herramientas)
