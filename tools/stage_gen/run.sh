#!/bin/sh
# 使い方: tools/stage_gen/run.sh r1 01 02（書いてから解く）
cd "$(dirname "$0")"
mod=$1; shift
python3 -c "
import sys; sys.path.insert(0,'.')
import $mod
from stagegen import write
ids = sys.argv[1:] or list($mod.STAGES)
for i in ids: write(i, $mod.STAGES[i])
" "$@" && sh ./solve.sh "$@"
