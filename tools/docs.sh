#!/bin/zsh
# Makes the images of the README again, in the lab. Needs ffmpeg. Run it after a change that shows:
#
#   blood build --dev && tools/docs.sh [folder]     # docs/ by default
#
# The clicks are points on a window of 1180 x 760. If the layout moves, update them and look at
# every image before you commit it.
set -eu
tools=${0:A:h}
out=${1:-${tools:h}/docs}
mkdir -p "$out"
out=${out:A}
work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT

# gif FRAMES OUT: the last frame stays 3 seconds.
gif() {
    local size=$(sips -g pixelWidth -g pixelHeight "$1/0000.png" | tail -2) n=0 frame
    mkdir "$1/same"
    # A capture can catch the window at another size, and ffmpeg starts over when that happens.
    for frame in "$1"/*.png; do
        [[ $(sips -g pixelWidth -g pixelHeight "$frame" | tail -2) == $size ]] || continue
        mv "$frame" "$1/same/$(printf %04d $n).png"
        n=$((n + 1))
    done
    ffmpeg -v error -y -framerate 8 -i "$1/same/%04d.png" -filter_complex "[0:v]scale=1180:760:flags=lanczos[f];color=white:s=1180x760:r=8[w];[w][f]overlay=shortest=1,tpad=stop_mode=clone:stop_duration=3,split[a][b];[a]palettegen=max_colors=128:stats_mode=diff[p];[b][p]paletteuse=dither=none:diff_mode=rectangle" "$2"
}

export LAB_SECONDS=45
mkdir "$work/chat" "$work/globals"

# The chat of tienda / CLAUDE.md, from the question to the proposal.
chat() {
    KOKUMI_LAB="$work/lab1" LAB_DELAY=0.05 "$tools/lab.sh" --new "retina|wait:1800|click:60,434|wait:500|click:416,111|wait:500|click:400,680|wait:200|film:$work/chat|wait:700|slow:Revisa que los comandos existan y quita lo que sobra.|wait:300|key:ret|wait:9500|cut"
    gif "$work/chat" "$out/conversacion.gif"
}

# The globals move to a repo, and then the overview.
globals() {
    KOKUMI_LAB="$work/lab2" LAB_GH=2.5 "$tools/lab.sh" --new "retina|wait:1800|click:60,216|wait:500|film:$work/globals|wait:900|click:1071,165|wait:1300|click:721,463|wait:6500|cut|click:60,58|wait:700|shot:$out/resumen.png|click:60,88|wait:700|shot:$out/agentes.png"
    gif "$work/globals" "$out/globales.gif"
}

# A batch with its three files ready.
batch() {
    KOKUMI_LAB="$work/lab3" LAB_WORK=1.5 LAB_DELAY=0.01 "$tools/lab.sh" --new "retina|wait:1800|click:60,148|wait:600|click:400,680|type:Que todos pidan correr las pruebas antes de abrir un PR.|key:ret|wait:2500|click:1084,121|wait:4500|shot:$work/lote.png"
    sips -Z 1180 "$work/lote.png" --out "$out/lote.png" > /dev/null
}

# One at a time: with several windows the captures fall behind and the films skip.
chat
globals
batch
