# Kokumi

App nativa de macOS, escrita en Blood, para revisar, editar, auditar y publicar los `CLAUDE.md` y `AGENTS.md` de varios repos y los globales. El [README](README.md) explica qué hace cada pantalla.

## Comandos

`blood` puede no estar en el `PATH`: `export PATH=~/.blood/bin:$PATH`.

```sh
blood check                    # tipos y ownership
blood test                     # todas las pruebas; -k TEXTO corre solo algunas
blood lint                     # hoy solo da avisos; no agregues errores
blood build --dev              # crea ./kokumi
macos/build-app.sh             # crea y firma build/Kokumi.app
macos/release.sh               # firma, notariza con Apple y crea el .zip; solo si te lo piden
```

Antes de dar algo por terminado, corre `check` y `test`.

## Probar sin tocar archivos reales

- Para ver la app, usa `tools/lab.sh` después de `blood build --dev`: la abre con repos inventados y con un `claude` y un `gh` falsos. Con `"wait:500|click:60,404|shot:/tmp/a.png"` repite esos pasos y se cierra; la lista de pasos está en `tools/drive.m`. Con `--welcome` empieza como la primera vez.
- Para la línea de comandos, usa siempre otro home: `KOKUMI_HOME=/ruta/temporal ./kokumi scan`. Sin eso lee los globales y el historial de la persona, y puede consultar sus repos.
- No uses `open -b app.kokumi.mac`: abre la app instalada con el home real.
- En el laboratorio no hagas clic en **Abrir en GitHub** ni en **Ver PR**: abren el navegador de la persona.
- No reemplaces `build/Kokumi.app` mientras esté abierta: `pgrep -fl 'Kokumi.app/Contents/MacOS'`.
- Si cambia algo que sale en las imágenes del README, hazlas otra vez con `tools/docs.sh` (necesita `ffmpeg`) y míralas antes del commit. Nunca uses capturas con datos reales.

## Cómo está armado

El código en Blood vive en `src/` y las pruebas en `tests/`; en la raíz solo queda `package.blood`.

- `app.blood` guarda el estado y dice qué cambia con cada clic. No toca el disco, procesos ni el editor nativo: deja trabajos en `jobs`.
- `window.blood` corre esos trabajos y todo lo que tiene efectos. Los lentos son otra copia del mismo programa (`cli.blood`), para no congelar la ventana.
- `view.blood` y `pages.blood` dibujan a partir del estado.
- `audit.blood` arma los mensajes y los permisos de `claude`; `chat.blood` lee sus respuestas en vivo; `lot.blood` coordina los cambios en lote.
- `globals.blood` sabe dónde lee su global cada agente (`agent_spots`). Antes de agregar uno, confirma su ruta en la documentación oficial.
- `publish.blood` crea commits sin tocar la carpeta de trabajo, la rama ni el índice.
- `native/editor.m` tiene lo que Blood todavía no ofrece, como editar texto de varias líneas.

## Decisiones que no se cambian sin preguntar

- La primera vez no se lee ningún repo ni se consulta un remoto hasta que la persona elige sus carpetas (`State.scan` no hace nada mientras `welcome.on`). Documentos empieza apagada: listarla abre el permiso de macOS; ver si existe, no.
- Se trabaja sobre la rama principal de cada repo. Se publica por PR; directo solo si la rama no está protegida.
- Los globales viven en un solo repo. `codex/AGENTS.md` es el `AGENTS.md` de todos los agentes, y cada uno lo lee con un enlace en su propia carpeta. Al guardarlos en un repo se enlazan los archivos que se movieron; después, ningún agente se conecta sin un clic.
- Claude propone y la persona guarda. Fuera de **Acceso completo**, Claude solo lee, sin hooks ni MCP, y no abre archivos con nombre de secretos.
- **Internet** es por chat, empieza apagado y nunca vale en los lotes. Busca en toda la web, pero solo abre documentación (`DOC_SITES` en `audit.blood`): una dirección libre podría sacar datos de un repo.
- **Acceso completo** es por chat, empieza apagado y solo existe en los globales: el texto de un repo podría pedirle a Claude que ejecute algo.
- Se usa el programa oficial `claude -p` con la sesión de la persona. Kokumi nunca lee ni guarda credenciales.
- Solo `CLAUDE.md` y `AGENTS.md`.

## Textos

La interfaz y el README van en español, con frases cortas y de tú; los comentarios del código, en inglés. Usa una palabra por concepto: chat (no "conversación"), auditoría, propuesta, borrador, lote. Lo que Claude señala es un hallazgo en una auditoría y una nota en un chat. Si cambias un texto o una función, revisa que el README siga siendo cierto.

## Blood

- La versión está fija en 0.0.26. Es pre-alfa: no la subas sin que te lo pidan.
- No adivines la sintaxis: `blood guide`, `blood guide std` y `blood guide list` traen la documentación de esta versión.
- Todos los archivos comparten el espacio de nombres `kokumi`: un nombre no se puede repetir entre archivos.
- Si cambias las tablas del historial, sube `VERSION` y el `PRAGMA user_version` de `history.blood`, y conserva los datos que ya existen.
