#!/bin/bash
# Четыре процесса: хост, двое гостей и опоздавший. tests/party.sh
G="${GODOT:-godot}"; OUT="${OUT:-/tmp}"
run() { timeout 100 "$G" --headless --path . res://tests/session.tscn -- port=19300 scenario=party "$@"; }
( run role=host players=3 name=Хост > "$OUT/p1.txt" 2>&1 ) &
( sleep 1.2; run role=client name=Второй > "$OUT/p2.txt" 2>&1 ) &
( sleep 2.0; run role=client name=Третий > "$OUT/p3.txt" 2>&1 ) &
( sleep ${LATE:-14}; run role=client name=Опоздавший > "$OUT/p4.txt" 2>&1 ) &
wait
for i in 1 2 3 4; do grep -vE "Godot Engine|^$|leaked|still in use|   at: c|_free_rids" "$OUT/p$i.txt" | head -50; done
