#!/bin/sh
# 使い方: tools/stage_gen/solve.sh 01 02 03 ...（2つずつ並べて解いて --write する。裏ステージは hidden/1a）
cd "$(dirname "$0")/../.."
for id in "$@"; do
  case "$id" in
    hidden/*) echo "$id"; godot --headless -s tools/solve.gd -- "${id#hidden/}" --dir=hidden --write --max=${MAX:-3000000} 2>&1 | grep -v "^Godot\|^$\|ALSA\|^WARNING" ;;
    *) godot --headless -s tools/solve.gd -- "$id" --write --max=${MAX:-3000000} 2>&1 | grep -v "^Godot\|^$\|ALSA\|^WARNING" ;;
  esac
done
