#!/usr/bin/env bash
# Dos copias de la app (GM y jugador) conectadas por la red de este equipo, con carpetas de guardado temporales.
cd "$(dirname "$0")/.." || exit 1
work="$(mktemp -d)"
XDG_DATA_HOME="$work/dm" timeout 70 godot --headless --path . res://tests/link_test.tscn -- master > "$work/dm.log" 2>&1 &
first=$!
XDG_DATA_HOME="$work/jugador" timeout 70 godot --headless --path . res://tests/link_test.tscn -- guest > "$work/jugador.log" 2>&1
second=$?
wait "$first"; first=$?
grep -hE "bien|FALLA|fallos|SCRIPT ERROR|at: .*res://" "$work/dm.log" "$work/jugador.log"
exit $((first + second))
