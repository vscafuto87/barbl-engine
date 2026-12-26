#!/bin/bash
# go.sh prima dopo [n]: formatta, analizza, scarica i 7680 piani giudicati in
# $BARBL_DUMP/<dopo>.jsonl (circa 80 s) e li confronta con <prima>.jsonl.
# Si lancia da engine/, dopo `cp ../docs/superpowers/ripresa/strumenti/dump.dart.txt tool/_dump.dart`
# (tool/_dump.dart non va nei commit).
H=$(cd "$(dirname "$0")" && pwd); D=${BARBL_DUMP:?cartella per i .jsonl}
dart format lib/src >/dev/null; dart analyze lib 2>&1 | tail -n +2
dart run tool/_dump.dart "$D/$2.jsonl"
python3 "$H/an.py" cmp "$D/$1.jsonl" "$D/$2.jsonl"
python3 "$H/worst.py" "$1" "$2" "${3:-8}"
