#!/bin/sh
# 截图（排队开窗口）：sh production/mall_room/tests/shot.sh 前缀 ride,fight [其余参数]
out=$1; shots=$2; shift 2
sh /c/Turkon/production/one_window.sh "${SIZE:-960x540}" --fixed-fps 60 --script ../production/mall_room/tests/film.gd -- "shots=$shots" "out=$out" "$@"
