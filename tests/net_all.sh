#!/bin/bash
# Все сетевые и одиночные сценарии сразу.
D="$(dirname "$0")"; G="${GODOT:-godot}"; export OUT="${OUT:-/tmp}"
two() { # сценарий порт
  ( timeout 90 "$G" --headless --path . res://tests/session.tscn -- port=$2 scenario=$1 role=host players=2 name=Хост > "$OUT/$1_1.txt" 2>&1 ) &
  ( sleep 1; timeout 90 "$G" --headless --path . res://tests/session.tscn -- port=$2 scenario=$1 role=client name=Гость > "$OUT/$1_2.txt" 2>&1 ) &
  wait
}
( bash "$D/party.sh" > "$OUT/party.txt" 2>&1 ) &
( two voice 19310 ) &
( bash "$D/run_all.sh" solo mobs:mine mobs:yard cycle > "$OUT/single.txt" 2>&1 ) &
wait
if [ "$1" = "-v" ]; then cat "$OUT/party.txt" "$OUT/voice_1.txt" "$OUT/voice_2.txt" "$OUT/single.txt" | grep -vE "Godot Engine|^$|leaked|still in use|   at: c|_free_rids|^==="
else cat "$OUT/party.txt" "$OUT/voice_1.txt" "$OUT/voice_2.txt" "$OUT/single.txt" | grep -E "FAIL|ИТОГ|SCRIPT ERROR|ERROR|GDScript|^\s+\[[0-9]" | grep -vE "still in use"; fi
