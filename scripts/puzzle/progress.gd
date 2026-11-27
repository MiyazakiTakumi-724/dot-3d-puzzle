class_name Progress
extends RefCounted
## クリアの記録（ステージの id → 一番少ないターン数）。user://progress.json に保存する。
## 目標ターン数以内にクリアすると次のステージが開く（docs/design.md 1章）。

const PATH := "user://progress.json"

var best := {}  # id -> int
## 図鑑：遊んだステージに出てきたもの（Codex の id -> true）
var seen := {}
## 設定：効果音の大きさ（0 なし〜3 大、Sfx.level）・全画面
var sfx := 2
## BGM の大きさ（0 なし〜3 大、Bgm.level。2026-11-27）
var bgm := 2
var fullscreen := true
## 見たもの・したこと（"rules"：基本ルールの説明を見た、"scene_N"：話の場面を見た など）
var flags := {}
## 記憶のかけらを取ったステージ（id -> true）
var shards := {}

func load_file(path := PATH) -> void:
	best = {}
	seen = {}
	flags = {}
	shards = {}
	if not FileAccess.file_exists(path):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(d) == TYPE_DICTIONARY:
		for k in d.get("best", {}):
			best[k] = int(d["best"][k])
		for k in d.get("seen", []):
			seen[k] = true
		sfx = int(d.get("sfx", 2))
		bgm = int(d.get("bgm", 2))
		fullscreen = bool(d.get("fullscreen", true))
		for k in d.get("flags", []):
			flags[k] = true
		for k in d.get("shards", []):
			shards[k] = true

func save_file(path := PATH) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"best": best, "seen": seen.keys(), "sfx": sfx, "bgm": bgm, "fullscreen": fullscreen,
			"flags": flags.keys(), "shards": shards.keys()}, "  "))

## ステージに出てくるもののうち、まだ図鑑にないもの。
func new_kinds(kinds: Array) -> Array:
	return kinds.filter(func(k): return not seen.has(k))

## 図鑑に入れる。新しく入ったものがあれば true。
func mark_seen(kinds: Array) -> bool:
	var fresh := false
	for k in kinds:
		if not seen.has(k):
			seen[k] = true
			fresh = true
	return fresh

func has_seen(id: String) -> bool:
	return seen.has(id) or Codex.ALWAYS.has(id)

## クリアした。前より少なければ記録を書き換えて true。
func record(id: String, turns: int) -> bool:
	if best.has(id) and best[id] <= turns:
		return false
	best[id] = turns
	return true

func cleared(id: String) -> bool:
	return best.has(id)

## ids（ステージの順）の i 番が遊べるか。はじめのステージと、前をクリアしたステージ。
func unlocked(ids: Array, i: int) -> bool:
	return i == 0 or cleared(ids[i - 1])

## 星の数（3：最短の手数、2：最短と目標の真ん中まで、1：目標ターン数以内）。
static func stars(turns: int, best_turns: int, par: int) -> int:
	if turns <= best_turns:
		return 3
	if turns <= best_turns + (par - best_turns) / 2:
		return 2
	return 1
