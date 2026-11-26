class_name Progress
extends RefCounted
## クリアの記録（ステージの id → 一番少ないターン数）。user://progress.json に保存する。
## 目標ターン数以内にクリアすると次のステージが開く（docs/design.md 1章）。

const PATH := "user://progress.json"

var best := {}  # id -> int

func load_file(path := PATH) -> void:
	best = {}
	if not FileAccess.file_exists(path):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(d) == TYPE_DICTIONARY:
		for k in d.get("best", {}):
			best[k] = int(d["best"][k])

func save_file(path := PATH) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"best": best}, "  "))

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
