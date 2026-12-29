#!/bin/bash
# Запускает сценарии параллельно: tests/run_all.sh solo mobs:mine mobs:yard cycle
G="${GODOT:-godot}"
port=19200
for s in "$@"; do
  port=$((port+1))
  ( timeout 100 "$G" --headless --path . res://tests/session.tscn -- role=host scenario=${s%%:*} part=$(echo "$s:" | cut -d: -f2) speed=3 port=$port > "${OUT:-/tmp}/log_${s/:/_}.txt" 2>&1 ) &
done
wait
for s in "$@"; do echo "=== $s"; grep -vE "Godot Engine|^$" "${OUT:-/tmp}/log_${s/:/_}.txt" | head -${LINES_MAX:-70}; done
