#!/bin/sh
# 使い方: tools/stage_gen/bg.sh r4 36 38 （書いて解いた結果を /tmp/claude-0/bg_<id>.txt に）
cd "$(dirname "$0")"
mod=$1; shift
python3 -c "
import sys; sys.path.insert(0,'.')
import $mod
from stagegen import write
for i in sys.argv[1:]: write(i, $mod.STAGES[i])
" "$@" || exit 1
for id in "$@"; do
  ./solve.sh "$id" > /tmp/claude-0/bg_$(echo $id | tr / _).txt 2>&1
done
