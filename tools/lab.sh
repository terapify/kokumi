#!/bin/zsh
# Runs ./kokumi (from `blood build --dev`) in a made-up home, with made-up repos and stand-ins for
# `claude` and `gh`, so nothing reaches real files, GitHub or a Claude plan.
#
#   tools/lab.sh                      opens it to use by hand
#   tools/lab.sh "wait:500|click:60,404|shot:/tmp/a.png"
#                                     replays the steps in tools/drive.m and closes it
#   tools/lab.sh --new ["steps"]      starts again from a fresh home
#   tools/lab.sh --welcome ["steps"]  the same, as the first launch: with the introduction
#
# KOKUMI_LAB  the lab folder                  KOKUMI_BIN     another binary, not signed with the hardened runtime
# LAB_SECONDS stops a replay that hangs (25)  LAB_DELAY      seconds between words of the stand-in Claude
# LAB_WORK    seconds per batch file or PR    LAB_GH         seconds to create the repo of the globals
# LAB_GH_FAIL makes that step fail            LAB_DESCRIBE_FAIL  makes the text of a PR fail
#
# Do not press "Abrir en GitHub" or "Ver PR" here: they open the real browser.
set -eu
tools=${0:A:h}
tmp=${TMPDIR:-/tmp}
lab=${KOKUMI_LAB:-${tmp%/}/kokumi-lab}
# The temporary folder of macOS is behind a link, and the app names each repo by its real path.
lab=${lab:A}
bin=${KOKUMI_BIN:-${tools:h}/kokumi}

new_repo() {
    git init -q --bare "$lab/remotes/$1.git"
    git init -q "$HOME/Developer/$1"
    cd "$HOME/Developer/$1"
    git remote add origin "https://github.com/acme/$1.git"
}

publish_repo() {
    git add -A
    git commit -qm "Agrega instrucciones"
    git push -q -u origin main
    git remote set-head origin main
}

# The body is a subshell, so HOME and the folder only change in here.
make_lab() (
    if [[ -e $lab && ! -e $lab/.kokumi-lab ]]; then
        echo "$lab ya existe y no es un laboratorio de Kokumi." >&2
        exit 1
    fi
    rm -rf "${lab:?}"
    export HOME="$lab/home"
    support="$HOME/Library/Application Support/Kokumi"
    mkdir -p "$lab/bin" "$lab/remotes" "$HOME/.claude" "$HOME/.codex" "$HOME/.config/opencode" "$HOME/.grok" "$HOME/Developer" "$support"
    touch "$lab/.kokumi-lab"
    print -r -- '{"roots":["~/Developer"],"fetch":false}' > "$support/config.json"
    cat > "$HOME/.gitconfig" <<X
[user]
	name = Demo
	email = demo@example.com
[init]
	defaultBranch = main
[url "$lab/remotes/"]
	insteadOf = https://github.com/acme/
X
    print '# Mis reglas\n\n- Responde en español.\n- Antes de borrar algo, dime qué es.\n- No hagas commit sin que te lo pida.' > "$HOME/.claude/CLAUDE.md"
    print '# Mis reglas\n\n- Responde en español.\n- No hagas commit sin que te lo pida.' > "$HOME/.codex/AGENTS.md"
    print '# Mis reglas\n\n- Responde en español.\n- Usa ramas cortas.' > "$HOME/.config/opencode/AGENTS.md"

    # One file with things to fix.
    new_repo tienda
    cat > CLAUDE.md <<'X'
# Tienda

Tienda en línea con Next.js y Postgres.

## Comandos

- Usa pnpm.
- Corre `pnpm test` antes de cada commit.
- `pnpm dev` levanta la app en el puerto 3000.

## Estilo

- TypeScript estricto, sin `any`.
- Componentes en `src/components`, uno por archivo.
- Escribe código limpio y de buena calidad.

## Base de datos

- Las migraciones viven en `db/migrations`.
- Nunca edites una migración que ya salió a producción.
X
    print '{"name":"tienda","scripts":{"dev":"next dev","test:unit":"vitest run"}}' > package.json
    publish_repo

    # CLAUDE.md imports AGENTS.md: nothing to warn about.
    new_repo api-pagos
    print '# API de pagos\n\nServicio en Go.\n\n- Corre `make test` antes de abrir un PR.\n- Los montos van en centavos, nunca en decimales.' > AGENTS.md
    print '@AGENTS.md\n\n- Usa el modo plan para cambios en `internal/cobros`.' > CLAUDE.md
    publish_repo

    # The two files disagree.
    new_repo app-movil
    print '# App móvil\n\nReact Native con Expo.\n\n- Usa npm.\n- Prueba en iOS y Android antes de publicar.' > CLAUDE.md
    print '# App móvil\n\n- Usa pnpm.\n- Prueba en iOS y Android antes de publicar.' > AGENTS.md
    publish_repo

    # A change on disk without a commit.
    new_repo panel
    print '# Panel interno\n\n- Usa pnpm.\n- Los permisos se revisan en el servidor.' > CLAUDE.md
    publish_repo
    print -- '- Los reportes salen de la réplica, no de la base principal.' >> CLAUDE.md

    # No instruction files.
    new_repo sitio
    print '# Sitio' > README.md
    publish_repo

    cat > "$lab/bin/gh" <<'X'
#!/bin/sh
echo "$@" >> "$HOME/gh.log"
case "$*" in
  *".protected"*) echo true ;;
  *"--jq length"*) echo 0 ;;
  "pr create"*) sleep 1; echo https://github.com/acme/tienda/pull/42 ;;
  "repo create"*)
    sleep "${LAB_GH:-3}"
    [ -n "${LAB_GH_FAIL:-}" ] && { echo "HTTP 401: Bad credentials" >&2; exit 1; }
    cd "$HOME/Developer/agent-globals" || exit 1
    git init -q --bare "$HOME/../remotes/agent-globals.git"
    git remote add origin https://github.com/acme/agent-globals.git
    git push -q -u origin main
    echo https://github.com/acme/agent-globals ;;
  *) exit 2 ;;
esac
X
    cp "$tools/lab-claude.py" "$lab/bin/claude"
    chmod +x "$lab/bin/gh" "$lab/bin/claude"
)

[[ -x $bin ]] || { echo "Falta $bin. Créalo con: blood build --dev" >&2; exit 1; }
if [[ ${1:-} == --new ]]; then shift; make_lab
elif [[ ${1:-} == --welcome ]]; then
    shift; make_lab
    rm "$lab/home/Library/Application Support/Kokumi/config.json"
    mkdir "$lab/home/Projects" "$lab/home/Documents"
elif [[ ! -e $lab/.kokumi-lab ]]; then make_lab; fi

export KOKUMI_HOME="$lab/home" PATH="$lab/bin:$PATH"
unset ANTHROPIC_API_KEY ANTHROPIC_AUTH_TOKEN
steps=${1:-}
[[ -n $steps ]] || exec "$bin"

driver="$lab/drive.dylib"
[[ $driver -nt $tools/drive.m ]] || clang -dynamiclib -fobjc-arc -framework AppKit -o "$driver" "$tools/drive.m"
DYLD_INSERT_LIBRARIES="$driver" DRIVE="$steps|quit" "$bin" 2> "$lab/kokumi.log" &
app=$!
tries=$(( ${LAB_SECONDS:-25} * 5 ))
while kill -0 $app 2>/dev/null; do
    if (( tries-- <= 0 )); then
        kill $app
        echo "No terminó a tiempo. Lo que dijo está en $lab/kokumi.log" >&2
        exit 1
    fi
    sleep 0.2
done
wait $app || {
    code=$?
    grep '^drive:' "$lab/kokumi.log" >&2 || echo "Kokumi terminó con $code. Lo que dijo está en $lab/kokumi.log" >&2
    exit $code
}
