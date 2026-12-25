#!/bin/sh
# 跑全部测试（几段同时进行）：sh production/morning_room/tests/run.sh
cd "$(dirname "$0")/../../.." || exit 1
godot="${GODOT:-../Godot_v4.7.2-stable_win64_console.exe}"
logs=$(mktemp -d)
one() {
	name=$1; shift
	timeout 150 "$godot" --headless --fixed-fps 60 --path turkon --script "../production/morning_room/tests/room_test.gd" -- "$@" > "$logs/$name.log" 2>&1
	echo $? > "$logs/$name.code"
}
one play-solo play crew=1 seed=3 &
one play-duo play crew=2 to=2 seed=4 &
one play-four play crew=4 seed=5 &
one flip flip &
one warm warm seed=6 &
one whole whole floor &
wait
failed=0
for f in "$logs"/*.code; do
	log="${f%.code}.log"
	grep -E "通过|失败|SCRIPT ERROR|Parse Error|SHADER ERROR" "$log"
	[ "$(cat "$f")" = 0 ] && ! grep -qE "SCRIPT ERROR|Parse Error|SHADER ERROR" "$log" || { failed=1; echo "!! $(basename "$log" .log) 未通过，完整输出：$log"; }
done
exit $failed
