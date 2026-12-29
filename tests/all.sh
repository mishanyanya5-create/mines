#!/bin/bash
# Все игровые проверки тремя волнами, чтобы не перегружать компьютер. Около трёх минут.
#   GODOT=путь/к/godot OUT=папка bash tests/all.sh [номер волны]
D="$(dirname "$0")"; export GODOT="${GODOT:-godot}"; export OUT="${OUT:-/tmp}"
duo() { LIMIT=${LIMIT:-100} LINES_MAX=400 bash "$D/duo.sh" "$@" > "$OUT/all_${1/:/_}.txt" 2>&1; }
solo() { # сценарий:часть порт скорость
  timeout 100 "$GODOT" --headless --path . res://tests/session.tscn -- role=host scenario=${1%%:*} part=$(echo "$1:" | cut -d: -f2) port=$2 speed=$3 > "$OUT/all_${1/:/_}.txt" 2>&1; }
menu() {
  ( timeout 100 "$GODOT" --headless --path . res://tests/ui_play.tscn -- role=host port=19690 > "$OUT/all_ui_host.txt" 2>&1 ) &
  ( sleep 1; timeout 100 "$GODOT" --headless --path . res://tests/ui_play.tscn -- role=client port=19690 > "$OUT/all_ui_client.txt" 2>&1 ) &
  wait; }
wave1() {
  duo phantom 19601 & duo mimic 19602 & duo lamp 19603 & LATE=9 duo storm:late 19604 players=1 speed=2 &
  solo power 19605 1 & solo storm:climb 19606 1 & solo storm:news 19607 2 & solo storm:chance 19608 3 & wait; }
wave2() {
  duo storm:panels 19611 & duo storm:antenna 19612 speed=2 & duo storm:saw 19613 speed=2 &
  solo storm:days 19614 3 & solo storm:alone 19615 2 & solo storm:around 19616 1 & wait; }
wave3() {
  bash "$D/net_all.sh" > "$OUT/all_net.txt" 2>&1 & menu & duo storm:told 19692 speed=2 &
  timeout 60 "$GODOT" --headless --path . res://tests/look_mouse.tscn -- port=19691 > "$OUT/all_mouse.txt" 2>&1 &
  timeout 60 "$GODOT" --headless --audio-driver Dummy --path . res://tests/voice_level.tscn > "$OUT/all_level.txt" 2>&1 & wait; }
rm -f "$OUT"/all_*.txt
for w in ${1:-1 2 3}; do wave$w; done
for f in "$OUT"/all_*.txt; do
  echo "== $(basename "$f" .txt)"
  grep -E "FAIL|ИТОГ|Итог|SCRIPT ERROR|ERROR" "$f" | grep -v "still in use" | sort | uniq -c | sort -rn | head -12
done
