# Kokumi

App nativa de macOS para revisar, editar y publicar los `CLAUDE.md` y `AGENTS.md` de todos tus repos, y los globales que tus agentes leen en cada sesión.

![Resumen de Kokumi: los archivos globales y los de cada repo, qué agente lee cada uno y avisos de lo que conviene revisar](docs/resumen.png)

El kokumi es el sabor que casi no se nota solo, pero le da cuerpo a los demás.

## Qué hace

- **Muestra lo que de verdad leen tus agentes.** Parte de la rama principal de cada repo (`origin/main`, `master` o `prod`), no de cada copia en disco. Dice cuáles de tus agentes leen cada archivo, y avisa si leen cosas distintas, si un archivo es muy largo o si tu disco tiene otra versión.
- **Edita y publica por PR.** Escribes, revisas el diff y creas el PR sin tocar tu carpeta de trabajo, tu rama ni tu índice. Publicar directo solo aparece si la rama no está protegida.
- **Comparte un solo `AGENTS.md` global.** Cada agente lo busca en una carpeta distinta. Kokumi te dice qué lee cada uno y lo conecta con un clic.
- **Versiona los globales.** Mueve `~/.claude/CLAUDE.md` y `~/.codex/AGENTS.md` a un repo en tu Mac, que puede tener su copia privada en GitHub, y deja enlaces en su lugar. Si un programa rompe un enlace, lo detecta y te ofrece repararlo.
- **Audita con Claude.** Sigue una guía en Markdown que puedes editar y propone un texto nuevo como diff. Ves en vivo qué revisa y qué escribe, y le pides ajustes en el mismo chat. Propone; tú guardas.
- **Cambia muchos archivos a la vez.** Dices qué quieres, Claude te dice qué archivos tocaría y, cuando apruebas la lista, prepara cada uno en su propio chat. Crea un PR por repo.

## Instalar

1. Descarga `Kokumi-….zip` de la [última versión](https://github.com/terapify/kokumi/releases/latest).
2. Descomprímelo y pasa **Kokumi** a Aplicaciones.

Necesitas macOS 15 o posterior, un Mac con chip de Apple y `git`. Si no tienes `git`, instálalo con `xcode-select --install`. Son opcionales:

- `gh`: sin él, Kokumi sube la rama y abre GitHub en el navegador.
- `claude`: sin él, no hay chats, auditorías ni cambios en lote.

La primera vez, macOS puede pedir permiso para leer Documentos o el Escritorio si tienes repos ahí. Kokumi no se actualiza sola: para tener la versión nueva, descárgala otra vez.

## Cómo se usa

### La primera vez

Kokumi explica en dos pantallas qué hace y después te pregunta en qué carpetas buscar repos. Hasta que haces clic en **Buscar repos** no lee ninguno ni consulta GitHub. Documentos aparece apagada: si la enciendes, macOS puede pedirte permiso para leerla.

Si cierras Kokumi antes de terminar, estas pantallas vuelven a aparecer. Si ya lo usabas, no las ves.

### Editar y publicar

1. Elige un archivo y escribe en **Editar**. Lo que escribes queda como borrador hasta que lo guardas o lo descartas.
2. Revisa los cambios en **Diff**.
3. **Crear PR…** abre el título y la descripción, y Claude los propone a partir del diff. Cuando termina puedes cambiarlos; si no pudo, los escribes tú. Si la rama no está protegida, ahí mismo puedes publicar directo. En los globales y en los repos sin remoto el botón es **Guardar**.

Si tu disco tiene cambios que no están en la rama principal, Kokumi te ofrece pasarlos al borrador. Si un repo solo tiene `CLAUDE.md`, **Compartir con todos** en el resumen prepara un `AGENTS.md` con ese texto y deja que `CLAUDE.md` lo importe.

### Chat y auditorías

![Un chat: se pide un cambio, Claude revisa el repo y propone el texto como diff](docs/conversacion.gif)

En la pestaña **Chat** de cada archivo pides un cambio o preguntas algo, y Claude contesta con el texto propuesto al lado. **Auditar** le pide revisar el archivo completo con tu **Guía de auditoría**, que se edita desde la barra lateral.

Cuando salga un modelo nuevo, enciende **Internet** y audita tus archivos. Suele haber una guía nueva, y casi siempre algo que quitar. Si ya guardaste tu propia guía de auditoría, Kokumi no la cambia: las mejoras a la que trae no te llegan solas.

1. Pide algo o haz clic en **Auditar**. Puedes detener a Claude en cualquier momento.
2. Revisa la respuesta. A la izquierda están los motivos, que en un chat se llaman notas y en una auditoría, hallazgos; a la derecha, los cambios. Cada motivo se abre con un clic, dice qué cambio le toca y se puede marcar como atendido. Si ninguno explica un cambio, Kokumi lo señala.
3. Omite los cambios que no quieras. Si pides otro ajuste, Claude parte del texto que elegiste.
4. **Usar** (⌘↩) pasa lo elegido a tu borrador y te lleva a **Diff** para revisarlo y guardarlo. Se puede deshacer. **Usar y crear PR…** abre el PR en el mismo paso; en los globales y en los repos sin remoto el botón es **Usar y guardar**.

Al usar una propuesta, las notas o hallazgos que resuelve quedan marcados. La marca se conserva en la siguiente respuesta si vuelven con el mismo título, y los que aparecen por primera vez dicen "Nuevo". Si cambias el archivo después de preguntar, Kokumi te avisa antes de reemplazar lo que escribiste.

**Varios chats.** Haz clic en el nombre del chat, arriba, para ver los de ese archivo y seguir con cualquiera. **+** empieza uno nuevo; el anterior queda en la lista. Puedes cambiar de archivo mientras Claude trabaja: la barra lateral muestra un indicador que gira donde sigue trabajando y un globo donde ya contestó, o no pudo, y no lo has visto.

**Internet.** Empieza apagado en cada chat, también al reabrirlo. Enciéndelo con el globo, junto al modelo, si Claude necesita algo reciente, como las recomendaciones para un modelo nuevo. Vale desde el siguiente mensaje y también si haces clic en **Auditar** desde ese chat. La respuesta lista lo que buscó y las páginas que abrió. Los cambios en lote no lo usan. Más en [Internet](#internet).

**Modelo y esfuerzo.** Se eligen abajo de donde escribes y valen para todos los chats y los cambios en lote, desde el siguiente mensaje. **Predeterminado** es el modelo que Claude Code trae de fábrica: Kokumi lo corre sin leer tu `settings.json`, salvo con **Acceso completo**, que sí usa tu configuración. Cambiar de modelo abre otro proceso, así que se corta lo que Claude haya dejado corriendo. El título y la descripción de un PR los escribe siempre Haiku.

### Los globales

![Los globales pasan a un repo privado: el aviso muestra cada paso y al final ofrece abrirlo en GitHub](docs/globales.gif)

**Guardarlos en un repo…** aparece en el resumen y al abrir un global. Copia tus archivos, los mueve a un repo en tu Mac, deja un enlace en el lugar de cada uno y, si quieres, crea el repo privado en GitHub. Tus agentes los siguen leyendo igual, y cada cambio queda en git. La guía de auditoría se guarda en el mismo repo.

Si no tienes `~/.codex/AGENTS.md`, usa el `AGENTS.md` de otro agente o empieza con uno vacío.

### Agentes

![Agentes: qué global lee cada uno, cuáles están conectados y cuál tiene su propio archivo](docs/agentes.png)

No hay una ruta estándar para un `AGENTS.md` global. **Agentes** muestra los que encontró en tu Mac y qué lee cada uno:

| Agente | Global que lee |
|---|---|
| Claude | `~/.claude/CLAUDE.md` |
| Codex | `~/.codex/AGENTS.md` |
| OpenCode | `~/.config/opencode/AGENTS.md`; si no existe, `~/.claude/CLAUDE.md` |
| Grok | `~/.grok/AGENTS.md` y `~/.claude/CLAUDE.md` |
| Amp | `~/.config/amp/AGENTS.md` y `~/.config/AGENTS.md` |
| Antigravity | `~/.gemini/AGENTS.md`, `~/.gemini/GEMINI.md` y los mismos dos nombres en `~/.gemini/config/` |

- **Conectar** pone un enlace a tu `AGENTS.md` en la ruta de ese agente. Desde ahí lee cada cambio que guardes.
- **Comparar** aparece si el agente ya tiene su propio archivo. Ves las diferencias y eliges cuál texto se queda; Kokumi guarda una copia del otro.
- **Desconectar** quita el enlace y deja tu `AGENTS.md` en el repo. Si tu `CLAUDE.md` lo importa por esa ruta, primero te pide cambiar la línea.

Dentro de un repo, casi todos leen `AGENTS.md`. Cambia lo que hacen con `CLAUDE.md`:

| Agente | Qué lee en un repo |
|---|---|
| Claude | `CLAUDE.md` y `.claude/CLAUDE.md`; `AGENTS.md` solo si no hay ninguno de los dos, o si `CLAUDE.md` lo importa |
| Codex y Antigravity | Solo `AGENTS.md` |
| OpenCode y Amp | `AGENTS.md`; `CLAUDE.md` solo en las carpetas sin `AGENTS.md` |
| Grok | `AGENTS.md`, `CLAUDE.md` y `.claude/CLAUDE.md` |

Es lo que hacen de fábrica: Kokumi no revisa si lo cambiaste en sus ajustes. En los archivos de cada repo solo nombra a los agentes que encontró en tu Mac.

Si un enlace está roto o un agente lee algo distinto a tu `AGENTS.md`, **Agentes** muestra un triángulo de aviso en la barra lateral. No estar conectado no cuenta como aviso.

Kokumi reconoce a un agente por su carpeta de configuración, así que uno que desinstalaste puede seguir en la lista. Antigravity aparece si usas su CLI (`agy`), pero su app y su IDE leen el mismo `~/.gemini/AGENTS.md`. No revisa su sesión ni su cuenta.

En el chat de un global, Claude también puede leer tu otro global y los repos que ves en Kokumi. Si necesitas que haga más, está el [acceso completo](#acceso-completo).

### Cambios en lote

![Un cambio en lote listo: tres archivos preparados y un botón para crear los tres PR](docs/lote.png)

Para una regla nueva en varios repos, mover lo repetido al global o quitar algo que ya no se usa:

1. En **Cambios en lote**, di qué quieres cambiar. Claude lee todos tus `CLAUDE.md` y `AGENTS.md` y propone qué archivos tocar y qué hacer en cada uno. Puedes discutir la lista en el chat y desmarcar archivos.
2. **Preparar** abre un chat por archivo, tres a la vez. Todos cuentan contra los límites de tu plan.
3. Revisa cada cambio en la lista, o abre su chat para pedir ajustes. Los que no has abierto dicen "Sin revisar".
4. El botón de arriba dice cuántos PR va a crear: uno por repo, uno tras otro. Los globales y los repos sin remoto se guardan sin PR. Si uno falla, los demás siguen y el motivo queda en la lista.

Si abres otra auditoría en un archivo de la lista, ese archivo queda fuera del lote: lo publicas desde su pantalla o lo preparas otra vez.

Al cerrar Kokumi se detiene lo que estaba corriendo. El historial conserva la lista, los chats y qué archivos ya se publicaron o guardaron, pero los que estaban listos y sin publicar hay que prepararlos otra vez desde la lista.

### Historial

Kokumi guarda cada chat y cada auditoría: lo que hablaron, las notas o hallazgos, la propuesta y, si existe, el PR o el commit que salió de ahí. Desde **Historial** los abres para seguir, los archivas o los eliminas. Para ver solo los de un archivo, abre la lista de su pestaña **Chat** y elige **Ver el historial de este archivo**: ahí también está la gráfica de cuántos hallazgos tuvo cada auditoría.

Al reabrir un chat o una auditoría empieza otro proceso de Claude, que recibe tus preguntas, sus resúmenes y los títulos de las notas o hallazgos, no la sesión completa. Pasa lo mismo si sigues después de 10 minutos sin usarlo.

## Seguridad y privacidad

- **Tu sesión y tu plan.** Kokumi corre el programa oficial `claude -p` con tu propia sesión, y todo cuenta contra los límites de tu plan. No lee ni guarda credenciales.
- **Qué se envía.** El texto del archivo y lo que Claude lea se envían a Claude. Al abrir **Crear PR…** se envía solo el diff, también si editaste a mano, y Claude no puede leer nada más.
- **Qué puede hacer Claude.** Salvo con **Acceso completo**, solo leer, sin hooks y sin MCP: dentro del repo, o en tus repos y tus globales si el chat es de un global o de un lote. Si enciendes **Internet**, también busca en la web.
- **Secretos.** No abre archivos cuyo nombre indica secretos (`.env`, llaves, `*secret*`, `*credential*` y otros), pero ninguna lista de nombres es completa: si un secreto está en un archivo común, podría leerlo.
- **Qué queda guardado.** El historial vive solo en tu Mac, sin cifrar, y eliminar un chat o una auditoría lo borra del archivo. Claude Code no guarda copia de estas sesiones. Cada archivo tiene su proceso, que se cierra tras 10 minutos sin uso o al salir.
- **Al publicar.** Kokumi arma el commit con los comandos internos de git y sube solo ese commit. Si el archivo cambió en GitHub mientras editabas, se detiene; también si `origin` lee de un repo y sube a otro. Respeta los hooks `pre-push` y la protección de ramas, aunque seas admin.
- **Tus globales.** Antes de reemplazar algo, lo copia a `backups/`. Solo toca el archivo global de cada agente; credenciales, historial y ajustes no se tocan.

### Internet

Con **Internet** encendido, Claude puede buscar en toda la web, pero solo abre páginas de documentación: las de los agentes que Kokumi conoce y las que Claude Code ya trae permitidas. Sigue sin poder escribir ni ejecutar nada.

- **Lo que busca sale de tu Mac.** Kokumi le pide no poner nada de tus archivos en una búsqueda, pero no puede impedirlo: el texto de un repo podría pedirle lo contrario. Piénsalo antes de encenderlo en un repo ajeno o con datos delicados.
- **Una página puede traer instrucciones.** Revisa la propuesta antes de usarla, como siempre.

### Acceso completo

Un archivo global no es de un proyecto, así que en su chat Claude puede leer tu otro global y los repos que ves en Kokumi, sin archivos de secretos. No puede abrir el resto de `~/.claude` ni de `~/.codex`, donde están las transcripciones de tus sesiones.

Si necesitas más, activa **Acceso completo** con el candado, junto al modelo. En ese chat Claude corre como en tu terminal: ejecuta comandos, usa internet y tus MCP, puede leer secretos y escribe en disco **sin preguntarte**. La respuesta lista lo que ejecutó y escribió. Siempre empieza apagado, también al reabrir un chat, y **Detener** o apagarlo termina los comandos que dejó corriendo.

No existe en los chats de un repo: ahí, lo que alguien escribió en sus archivos podría pedirle a Claude que ejecute algo.

## Límites de esta versión

- Solo `CLAUDE.md` y `AGENTS.md`.
- **Agentes** no conoce carpetas cambiadas con `CODEX_HOME` o `GROK_HOME`, ni otros agentes.
- El Markdown se ve como texto, sin vista previa.
- Un repo sin remoto se guarda solo en disco.
- Los chats, las auditorías y los cambios en lote solo usan Claude.
- Si una propuesta es tan larga que no cabe en pantalla (1200 líneas de diff), los cambios que no se ven no se aplican.
- Si borras a mano un archivo dentro del repo de globales, Kokumi no ofrece restaurarlo: recupéralo con `git restore`.

## Configurar

Todo se cambia en **Ajustes** (⌘, o el engrane), salvo el modelo y el esfuerzo, que se eligen abajo de donde escribes. Se guarda en `~/Library/Application Support/Kokumi/config.json`, que también puedes editar a mano:

| Clave | Qué es |
|---|---|
| `roots` | Carpetas donde buscar repos, hasta tres niveles; también puede ser la carpeta de un repo. Las eliges la primera vez. Si la lista está vacía, son las que existan entre `Developer`, `Projects`, `Code`, `src` y `Documents`. |
| `globals` | Carpeta del repo de globales. Por defecto, `~/Developer/agent-globals`. |
| `hidden` | Repos que no quieres ver. |
| `fetch` | Si es `true` (así viene), consulta tus remotos al abrir y cada 15 minutos: `git ls-remote` y `git fetch` de la rama principal. Si la rama principal cambió de nombre, actualiza `origin/HEAD` en tu copia. No toca tus ramas ni tus archivos. |
| `model` | El modelo que contesta: `fable`, `opus`, `sonnet`, `haiku` o el nombre completo de uno. Vacío, el que Claude Code trae de fábrica. |
| `effort` | Cuánto piensa: `low`, `medium`, `high`, `xhigh` o `max`. Vacío, lo que Claude Code trae de fábrica. |
| `welcomed` | Si es `false`, al abrir aparecen las pantallas de la primera vez. |
| `audit_with_api_key` | Si es `true`, Claude puede usar tu `ANTHROPIC_API_KEY` y el consumo puede cobrarse a esa cuenta. Por defecto Kokumi la quita, para usar tu sesión de Claude Code. Vale para chats, auditorías, cambios en lote y el texto de los PR. |

En la misma carpeta quedan los borradores y el ancho de las columnas (`drafts.json`), el historial (`history.db`, SQLite) y los respaldos de los globales (`backups/`). Si el historial se daña, Kokumi lo aparta con la fecha en el nombre y empieza otro.

## Atajos

| Teclas | Qué hacen |
|---|---|
| ⌘B | Oculta o muestra la barra lateral. |
| ⌘S | Guarda o crea el PR. |
| ⌘R | Actualiza. |
| ⌘, | Abre los ajustes. |
| ↩ y ⇧↩ | En el chat, envía o agrega una línea. |
| ⌘↩ | Usa la propuesta. |
| ↑ y ↓ | Recorren las notas o los hallazgos. |

Las columnas cambian de ancho si arrastras su borde.

## Línea de comandos

El programa de la app, `build/Kokumi.app/Contents/MacOS/kokumi`, también responde en JSON: `kokumi scan`, `kokumi repo RUTA`, `kokumi protection DUEÑO/REPO RAMA`. `kokumi open RUTA ARCHIVO [--diff]` abre la ventana en un archivo.

## Desarrollar

```sh
blood check && blood test && blood lint
blood build --dev && ./kokumi
```

Necesitas las herramientas de Xcode y [Blood](https://blood-lang.org) 0.0.26. `macos/build-app.sh` crea `build/Kokumi.app` con una firma que solo sirve en tu Mac: macOS vuelve a pedir los permisos cada vez que recompilas. Para firmar con tu certificado: `KOKUMI_SIGN="Apple Development: …" macos/build-app.sh`.

Para una versión nueva, cambia `version` en `package.blood`, haz el commit y corre `macos/release.sh`. Firma la app como Terapify, la notariza con Apple y deja el `.zip` en `build/`; no publica nada.

`KOKUMI_HOME` cambia el home que usa la app; las pruebas lo usan para no tocar tus archivos. El editor de texto es un `NSTextView` (`native/editor.m`) porque Blood 0.0.26 todavía no edita texto de varias líneas. Blood es pre-alfa: fija la versión.

## Licencia

[MIT](LICENSE).
