# claude-usage (plugin local de herdr)

Muestra el `/usage` de Claude Code (sesión 5 h, semanal y Fable) en un solo sitio, en vez de repetirlo en cada sesión.

```
✻ 5h 52% ↻ 14:19 · sem 20% ↻ Mon 00:59 · Fable 9% ↻ Mon   12:51
```

La hora final es la de la última lectura. Las horas de reset salen en zona local.

## Uso

| Atajo | Qué hace |
|---|---|
| `prefix+shift+u` | Abre la barra inferior (split abajo, se refresca cada 90 s) |
| `prefix+u` | Popup con el `/usage` completo; cualquier tecla lo cierra |

Cerrar la barra: `prefix+x` con el pane enfocado, o `herdr pane close <id>` (`herdr pane list`).
Intervalo de la barra: variable `CLAUDE_USAGE_REFRESH` (segundos).

## Cómo funciona

- `claude -p "/usage"` es un comando local: no llama al modelo ni gasta cuota.
- Se lanza con arranque limpio (`--strict-mcp-config`, `--setting-sources ""`, `--no-session-persistence`): ~1,3 s.
- `/cost` en suscripción devuelve lo mismo que `/usage`.

## Instalación

`./install.sh herdr` enlaza el plugin (`herdr plugin link`) y `herdr/config.toml` a `~/.config/herdr/config.toml`, donde están los atajos.

## Límites

- La barra no baja de ~6 filas: herdr limita un split al 90 % de la altura. No hay forma de ponerla en la sidebar (sin pie ni UI de plugins en 0.9.5).
- Si caduca el sign-in de Claude (`claude auth login`), la barra muestra "sin datos de /usage".
- El modo automático no sale en el statusline de las sesiones: el JSON no trae el modo de permisos.
- Alternativa que sí mete cuota en la sidebar de agentes, por sesión: `levi-qiao/herdr-agent-usage` (no instalada).
