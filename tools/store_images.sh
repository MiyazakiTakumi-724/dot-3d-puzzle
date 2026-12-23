#!/bin/sh
# Steam のストアの画像（下書き）を作る。モデルや背景を変えたら、もう一度走らせる。
# 使い方：tools/store_images.sh <出す場所>   （Linux。godot・xvfb-run・python3 の Pillow が要る）
# スクリーンショットは、遊ぶ画面（640×360）を全画面のときと同じ3倍にしたもの（1920×1080）。
OUT=${1:-build/store}
RAW=$OUT/raw
mkdir -p "$RAW"
shot() {
	name=$1
	shift
	timeout 40 xvfb-run -a godot --path . --rendering-driver opengl3 res://scenes/main.tscn -- --screenshot="$RAW/$name.png" "$@" >/dev/null 2>&1
}
# 遊ぶ画面（ストアのスクリーンショット）
shot 01_mountain --stage=12 --frames=90 &
shot 02_grass --stage=09 --moves=N,W,W,S,W,drop:W,W,drop:W,W --routes --frames=90 &
shot 03_ice --stage=14 --frames=90 &
shot 04_boss_archer --stage=20 --routes --frames=90 &
wait
shot 05_mist --stage=29 --near --frames=90 &
shot 06_lava --stage=40 --routes --frames=90 &
shot 07_tower --stage=48 --frames=90 &
shot 08_editor --edit --frames=90 &
wait
# 文字のない箱庭（ロゴを重ねる絵とアイコンの素材）
shot art_tower --stage=48 --clean --frames=90 &
shot art_mountain --stage=12 --clean --near --frames=120 &
shot art_hill --stage=20 --clean --frames=90 &
wait
python3 -I tools/store_compose.py "$OUT" fonts/PixelMplus12-Regular.ttf
