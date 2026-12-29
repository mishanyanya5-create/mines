#!/bin/bash
# Сценарий на двоих: tests/duo.sh сценарий[:часть] порт [лишние параметры...]
# WIN=1 — с картинкой у хоста, WIN=2 — у гостя, WIN=12 — у обоих.
# LATE=8 — гость приходит через столько секунд.
G="${GODOT:-godot}"; OUT="${OUT:-/tmp}"; s=$1; port=$2; shift 2
name=${s/:/_}
mode() { if [[ "$WIN" == *"$1"* ]]; then echo "--windowed --position 6000,100 --audio-driver Dummy"; else echo "--headless"; fi; }
one() { timeout ${LIMIT:-110} "$G" $(mode $1) --path . res://tests/session.tscn -- port=$port scenario=${s%%:*} part=$(echo "$s:" | cut -d: -f2) "${@:2}" > "$OUT/${name}_$1.txt" 2>&1; }
( one 1 role=host players=2 name=Хост "$@" ) &
( sleep ${LATE:-1}; one 2 role=client name=Гость "$@" ) &
wait
for i in 1 2; do grep -vE "Godot Engine|^$|leaked|still in use|   at: c|_free_rids|Unreferenced|Thread object|Pages in use|Vulkan|^\s*$" "$OUT/${name}_$i.txt" | head -${LINES_MAX:-60}; done
