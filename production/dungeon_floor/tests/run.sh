#!/bin/sh
# 跑全部测试（几段同时进行，约一分钟）：sh production/dungeon_floor/tests/run.sh
# 完整的一万张地图检查：sh production/dungeon_floor/tests/run.sh maps
cd "$(dirname "$0")/../../.." || exit 1
godot="${GODOT:-../Godot_v4.7.2-stable_win64_console.exe}"
logs=$(mktemp -d)
one() {
	name=$1; script=$2; shift 2
	timeout 170 "$godot" --headless --fixed-fps 60 --path turkon --script "../production/dungeon_floor/tests/$script.gd" -- "$@" > "$logs/$name.log" 2>&1
	echo $? > "$logs/$name.code"
}
report() {
	failed=0
	for f in "$logs"/*.code; do
		log="${f%.code}.log"
		grep -E "通过|失败|平均|：[0-9.]+%|检查 [0-9]+ 张|SCRIPT ERROR|Parse Error" "$log"
		[ "$(cat "$f")" = 0 ] && ! grep -qE "SCRIPT ERROR|Parse Error" "$log" || { failed=1; echo "!! $(basename "$log" .log) 未通过，完整输出：$log"; }
	done
	exit $failed
}
if [ "$1" = maps ]; then
	# 它自己会用满多个线程，不再拆开。
	one maps plan_test count=10000
	report
fi
one plan plan_test count=1500 &
for part in map passages exit; do one "rules-$part" rules_test "$part" & done
for part in order floors warm; do one "cross-$part" cross_test "$part" seed=3 & done
wait
one walk-solo-a walk_test crew=1 style=rush seeds=1,2,3,4,25 &
one walk-solo-b walk_test crew=1 style=tour seeds=8,9,23 &
one walk-solo-c walk_test crew=1 style=secret seeds=17,18,19 &
one walk-duo-a walk_test crew=2 style=rush seeds=5,6,7,24,26 &
one walk-duo-b walk_test crew=2 style=tour seeds=14,15,16 &
one walk-duo-c walk_test crew=2 style=secret seeds=10,11,12,13 &
one walk-four walk_test crew=4 style=rush seeds=20,21,22 &
wait
report
