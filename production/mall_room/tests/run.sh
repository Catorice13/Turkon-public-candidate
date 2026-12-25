#!/bin/sh
# 跑样板房的全部无画面测试（几段同时进行，约一分钟）：sh production/mall_room/tests/run.sh
cd "$(dirname "$0")/../../.." || exit 1
godot="${GODOT:-../Godot_v4.7.2-stable_win64_console.exe}"
logs=$(mktemp -d)
one() {
	name=$1; script=$2; shift 2
	timeout 170 "$godot" --headless --fixed-fps 60 --path turkon --script "../production/mall_room/tests/$script.gd" -- "$@" > "$logs/$name.log" 2>&1
	echo $? > "$logs/$name.code"
}
for part in plain odd storm home; do one "ride-$part" ride_test "$part" & done
for part in align see same; do one "lift-$part" lift_test "$part" & done
for part in floors=3,7,11 floors=19,23,42 warm again; do one "theme-$part" theme_test "$part" & done
wait
failed=0
for f in "$logs"/*.code; do
	log="${f%.code}.log"
	grep -E "通过|失败|伸进走道|^(SCRIPT |SHADER )?ERROR|Parse Error" "$log"
	[ "$(cat "$f")" = 0 ] && ! grep -qE "^(SCRIPT |SHADER )?ERROR|Parse Error" "$log" || { failed=1; echo "!! $(basename "$log" .log) 未通过，完整输出：$log"; }
done
exit $failed
