# Mejoras de la TUI del instalador

## Objetivo

Que la TUI de `install.sh` sea más clara y rápida: estado visible de un vistazo, menos pasos, progreso al instalar herramientas y Ollama como opción.

## Alcance

1. Lo que ya está instalado no sale marcado aunque sea por defecto (módulos con estado `ok` y herramientas instaladas). Lo parcial sí, porque le falta algo.
2. Cada línea va así: nombre, icono y estado, descripción (`● instalado`, `◐ parcial`, `○ pendiente`, `✗ conflicto`).
3. Las herramientas CLI se instalan de una en una con `[i/n]` y un spinner; la salida de brew va al log y, si falla, se muestran sus últimas líneas.
4. El chequeo inicial deja de lanzar un `brew bundle check` por módulo: `brew_satisfied` compara el Brewfile con `brew list` (una llamada, cacheada).
5. Módulo `ollama` (fórmula `ollama`), en la sección de IA, desmarcado por defecto.
6. Menos pantallas, con secciones: «Terminal y shell» (terminal · intérprete · prompt · multiplexor) y «Paquetes» (sistema · editores y lenguajes · IA). Las secciones son de selección múltiple, así que desaparecen las opciones `a+b` y «ninguno».

## Fuera de alcance

- Cambiar los packs de skills de terceros: se revisan y se informa (ver la respuesta del cambio), no se tocan.
- Paralelizar los `_status`: con la caché de brew ya no hace falta.
- Progreso en los demás `brew_bundle` (ya muestran la salida de brew).

## Checklist

- [x] `brew_satisfied` con caché de `brew list` → `--status` en menos de 2 s (antes ~11,6 s)
- [x] Iconos de estado delante de la descripción en todas las listas
- [x] Por defecto solo si no está instalado (módulos y herramientas)
- [x] `choose_many` con cabeceras de sección; pantallas «Terminal y shell» y «Paquetes»
- [x] Instalación de herramientas una a una con progreso
- [x] Módulo `ollama`
- [x] README y CLAUDE.md al día

## Criterios de aceptación

- `/bin/bash -n` sin errores en `install.sh`, `install/lib.sh` y los módulos.
- `./install.sh --status` da los mismos estados que antes, más rápido.
- La TUI, probada en un servidor tmux aislado con `--dry-run`, muestra las secciones, los iconos y no marca lo instalado.

## Evidencia

Ver la respuesta del cambio (tiempos de `--status` antes/después y capturas de la TUI).
