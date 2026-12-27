#!/bin/sh
# 木叶外观和动作的无画面测试：sh production/characters/muye/tests/run.sh
cd "$(dirname "$0")/../../../.." || exit 1
godot="${GODOT:-../Godot_v4.7.2-stable_win64_console.exe}"
logs=$(mktemp -d)
for name in mantle moves wear; do
	(timeout 100 "$godot" --headless --fixed-fps 60 --path turkon --script "../production/characters/muye/tests/${name}_test.gd" > "$logs/$name.log" 2>&1; echo $? > "$logs/$name.code") &
done
wait
failed=0
for name in mantle moves wear; do
	log="$logs/$name.log"
	grep -E "通过|失败|对照|站、跑|SCRIPT ERROR|Parse Error" "$log"
	[ "$(cat "$logs/$name.code")" = 0 ] && ! grep -qE "SCRIPT ERROR|Parse Error" "$log" || { failed=1; echo "!! $name 未通过，完整输出：$log"; }
done
exit $failed
