#!/bin/sh
# 乘扶梯录像：sh production/mall_room/tests/ride.sh 成品.mp4 [人数] [总秒数]
# 种子固定，各段的店铺才一样。分成几段排队开窗口（每段都从头走一遍、只画自己那几秒），最后用 ffmpeg 拼起来。
out=$1; crew=${2:-2}; long=${3:-9}; piece=3
here=$(cd "$(dirname "$0")" && pwd)
frames=$(cygpath -m "$(mktemp -d)")
from=0
while [ "$from" -lt "$long" ]; do
	to=$((from + piece)); [ "$to" -gt "$long" ] && to=$long
	sh /c/Turkon/production/one_window.sh "${SIZE:-960x540}" --fixed-fps 60 --script ../production/mall_room/tests/film.gd -- "ride=$from-$to" "out=$frames/" cold seed=7 "crew=$crew" || exit 1
	from=$to
done
count=$(ls "$frames" | wc -l)
[ "$count" -eq $((long * 30)) ] || { echo "应有 $((long * 30)) 张，实际 $count 张：$frames"; exit 1; }
ffmpeg -loglevel error -y -framerate 30 -i "$frames/%04d.png" -c:v libx264 -crf 16 -preset slow -pix_fmt yuv420p -movflags +faststart "$out" && echo "录像：$out"
