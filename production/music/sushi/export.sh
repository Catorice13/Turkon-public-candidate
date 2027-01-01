#!/bin/sh
# 把渲染好的 wav 压成游戏用的 ogg。用法：sh export.sh <wav 目录>
here=$(dirname "$0"); mkdir -p "$here/game"
for f in "$1"/*.wav; do n=$(basename "$f" .wav); case $n in fight) continue;; esac; echo "$n"; done |
  xargs -P 4 -I{} ffmpeg -v error -y -i "$1/{}.wav" -c:a libvorbis -q:a 6 "$here/game/{}.ogg"
