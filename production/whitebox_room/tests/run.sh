#!/bin/sh
# 跑全部测试（几段同时进行）：sh production/whitebox_room/tests/run.sh
cd "$(dirname "$0")/../../.." || exit 1
godot="${GODOT:-../Godot_v4.7.2-stable_win64_console.exe}"
logs=$(mktemp -d)
one() {
	name=$1; script=$2; shift 2
	timeout 100 "$godot" --headless --fixed-fps 60 --path turkon --script "../production/whitebox_room/tests/$script.gd" -- "$@" > "$logs/$name.log" 2>&1
	echo $? > "$logs/$name.code"
}
one names class_names_test &
one combat combat_test &
one enemy enemy_test &
one egg egg_test &
one guokui guokui_test &
one douhua douhua_test &
one roujiamo roujiamo_test &
one chunjuan chunjuan_test &
one more-duel more_duel_test &
one tangsanjiao tangsanjiao_test &
one foe-sound-egg foe_sound_test egg &
one foe-sound-guokui foe_sound_test guokui &
one foe-sound-douhua foe_sound_test douhua &
one foe-sound-more foe_sound_test roujiamo chunjuan tangsanjiao &
one qingtuan qingtuan_test &
one goo goo_test &
one bowl bowl_test &
one bowl-moves bowl_moves_test &
one small small_qingtuan_test &
one bowl-views bowl_view_test &
one alive alive_test &
one warnings warning_test &
one effects fx_test &
one enemy-views enemy_view_test &
for part in hits room; do one "looks-$part" look_input_test "$part" & done
one triggers trigger_test &
for part in whole crowd "fill together last warm windows guard" "mango encore roe chase shades" "eel surge avocado duel ride juice room"; do one "sushi-${part%% *}" sushi_test $part & done
for part in "menu whole" crowd ults log; do one "sushi-looks-${part%% *}" sushi_view_test $part & done
one mall-items mall_item_test &
one core-items core_item_test &
for part in "time poison freeze immune" "kill crew slow pair stray ground boons" view sound rooms; do one "status-${part%% *}" status_test $part & done
one sauces sauce_test &
for part in gate leash arrive clear; do one "$part" party_test "$part" & done
for part in rules aim looks keys; do one "moves-$part" moves_test "$part" & done
wait
failed=0
for f in "$logs"/*.code; do
	log="${f%.code}.log"
	grep -E "通过|失败|SCRIPT ERROR|Parse Error" "$log"
	[ "$(cat "$f")" = 0 ] && ! grep -qE "SCRIPT ERROR|Parse Error" "$log" || { failed=1; echo "!! $(basename "$log" .log) 未通过，完整输出：$log"; }
done
exit $failed
