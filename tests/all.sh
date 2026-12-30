#!/usr/bin/env bash
# Todas las pruebas a la vez: bash tests/all.sh
cd "$(dirname "$0")/.." || exit 1
# Al cerrar, el motor siempre avisa de recursos suyos sin soltar: no es un fallo.
show() { grep -v "at exit" | grep -E "FALLA|fallos|SCRIPT ERROR|at: .*res://|^ERROR" | head -20; }
broken="$(XDG_DATA_HOME="$(mktemp -d)" timeout 40 godot --headless --path . --import 2>&1 | grep -A1 "SCRIPT ERROR" | head -12)"
if [ -n "$broken" ]; then echo "$broken"; exit 1; fi
XDG_DATA_HOME="$(mktemp -d)" timeout 60 godot --headless --path . res://tests/run_tests.tscn 2>&1 | show &
XDG_DATA_HOME="$(mktemp -d)" timeout 70 godot --headless --path . res://tests/flow_test.tscn 2>&1 | show &
bash tests/link_test.sh 2>&1 | show &
wait
