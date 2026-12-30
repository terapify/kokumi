#!/usr/bin/env python3
"""Stands in for `claude -p` in the lab. It reads the same stream-json and answers with a script made
for the repos of tools/lab.sh: it calls no model and changes no file."""
import json
import os
import re
import sys
import time

HOME = os.environ["HOME"]
DELAY = float(os.environ.get("LAB_DELAY", "0.03"))
WORK = float(os.environ.get("LAB_WORK", "2"))
ARGS = sys.argv[1:]
MODELS = {"fable": "claude-fable-5-2", "opus": "claude-opus-5-6", "sonnet": "claude-sonnet-5-6", "haiku": "claude-haiku-5-5"}

FINDINGS = [
    {
        "severity": "high",
        "title": "`pnpm test` no existe",
        "detail": "package.json solo define `test:unit`, así que el comando falla en cada commit.",
        "quote": "Corre `pnpm test` antes de cada commit.",
        "edits": [{"before": "Corre `pnpm test` antes de cada commit.", "after": "Corre `pnpm test:unit` antes de cada commit."}],
    },
    {
        "severity": "medium",
        "title": "Una regla que no cambia nada",
        "detail": "«Código limpio y de buena calidad» no dice qué hacer distinto. Gasta contexto en cada sesión.",
        "quote": "Escribe código limpio y de buena calidad.",
        "edits": [{"before": "- Escribe código limpio y de buena calidad.", "after": ""}],
    },
    {
        "severity": "low",
        "title": "Falta cómo crear una migración",
        "detail": "Dice dónde viven, pero no cómo se crean. No encontré un script en el repo, así que no lo agregué.",
        "quote": "",
        "edits": [],
    },
]

PLAN = {
    "summary": "Agrego la regla donde se abren PR y falta. Dejé fuera api-pagos, que ya la tiene.",
    "title": "docs: pide correr las pruebas antes de abrir un PR",
    "files": [
        {"repo": f"{HOME}/Developer/tienda", "path": "CLAUDE.md", "why": "Pide probar en cada commit, pero no antes de un PR.", "ask": "Agrega la regla con `pnpm test:unit`, que es el comando que existe."},
        {"repo": f"{HOME}/Developer/panel", "path": "CLAUDE.md", "why": "No dice nada de pruebas.", "ask": "Agrega la regla al final."},
        {"repo": f"{HOME}/Developer/app-movil", "path": "AGENTS.md", "why": "Pide probar a mano, sin decir el comando.", "ask": "Agrega la regla y conserva la prueba en iOS y Android."},
    ],
}


def out(message):
    sys.stdout.write(json.dumps(message) + "\n")
    sys.stdout.flush()


def event(e):
    out({"type": "stream_event", "event": e})


def text_of(line):
    content = json.loads(line)["message"]["content"]
    return content if isinstance(content, str) else "".join(part.get("text", "") for part in content)


def say(text):
    event({"type": "content_block_start", "index": 0, "content_block": {"type": "text", "text": ""}})
    for word in text.split(" "):
        event({"type": "content_block_delta", "index": 0, "delta": {"type": "text_delta", "text": word + " "}})
        time.sleep(DELAY)
    event({"type": "content_block_stop", "index": 0})


def use(tool, args):
    out({"type": "assistant", "message": {"content": [{"type": "tool_use", "name": tool, "input": args}]}})
    time.sleep(DELAY * 12)


def finish(answer):
    out({"type": "result", "subtype": "success", "is_error": False, "result": "", "structured_output": answer})


def write_answer(summary, findings, proposed):
    answer = {"summary": summary, "findings": findings, "proposed": proposed + "\n"}
    text = json.dumps(answer, ensure_ascii=False)
    event({"type": "content_block_start", "index": 1, "content_block": {"type": "tool_use", "name": "StructuredOutput", "input": {}}})
    for i in range(0, len(text), 14):
        event({"type": "content_block_delta", "index": 1, "delta": {"type": "input_json_delta", "partial_json": text[i:i + 14]}})
        time.sleep(DELAY / 2)
    event({"type": "content_block_stop", "index": 1})
    finish(answer)


def describe():
    sys.stdin.read()
    time.sleep(WORK)
    if os.environ.get("LAB_DESCRIBE_FAIL"):
        sys.exit("Sin conexión")
    print(json.dumps({"type": "result", "is_error": False, "structured_output": {
        "language": "es",
        "pr_title": "Corrige el comando de pruebas",
        "pr_body": "El archivo pedía `pnpm test`, que no existe en package.json. Ahora pide `pnpm test:unit`."}}))


def main():
    if any('"pr_title"' in a for a in ARGS):
        return describe()
    model = ARGS[ARGS.index("--model") + 1] if "--model" in ARGS else "opus"
    online = any("WebSearch" in a for a in ARGS)
    plans = any('"files"' in a for a in ARGS)
    for turn, line in enumerate(sys.stdin):
        asked = text_of(line)
        out({"type": "system", "subtype": "init", "model": MODELS.get(model, model)})
        time.sleep(DELAY * 8)
        if plans:
            say("Leo tus archivos y busco dónde falta la regla.")
            finish(PLAN)
            continue
        found = re.search(r"<archivo[^>]*>\n(.*?)\n?</archivo>", asked, re.S)
        file = found.group(1).rstrip("\n") if found else "# X"
        if "agrega la regla" in asked.lower():
            time.sleep(WORK)
            write_answer("Agregué la regla al final.", [], file + "\n\n## Antes de un PR\n\n- Corre las pruebas y pega el resultado en la descripción.")
            continue
        fixed = file.replace("Corre `pnpm test` antes", "Corre `pnpm test:unit` antes").replace("\n- Escribe código limpio y de buena calidad.", "")
        if online:
            use("WebSearch", {"query": "buenas prácticas CLAUDE.md"})
            use("WebFetch", {"url": "https://code.claude.com/docs/en/memory"})
        if turn == 0:
            say("Reviso los comandos y las rutas que menciona el archivo.")
            use("Read", {"file_path": os.getcwd() + "/package.json"})
            use("Glob", {"pattern": "db/migrations/*"})
            use("Glob", {"pattern": "src/components/**"})
            write_answer("Está claro y es corto. Un comando no existe y una regla sobra.", FINDINGS, fixed)
        else:
            say("Lo ajusto con lo que pides.")
            write_answer("Listo, lo ajusté.", [], fixed)


main()
