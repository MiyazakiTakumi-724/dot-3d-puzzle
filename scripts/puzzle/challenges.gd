class_name Challenges
extends RefCounted
## 挑戦（2026-12-24、やりこみ。design.md 15章【提案】）：本編と裏の面に1つずつある、追加の条件。
## 条件を守ってクリアすると達成。クリアするたびに、はじめからの手（board.move_log）をなぞり直して自動で判定する。
## データは stages/meta/challenges.json（tools/stage_gen/challenge.py が、目標ターン数の中でできることを確かめて書く）。

const PATH := "res://stages/meta/challenges.json"

static var _table := {}

static func table() -> Dictionary:
	if _table.is_empty():
		_table = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _table

## 面 id の挑戦：{"kind", "n", "best"（条件を守る最短）, "solution"}。なければ {}。
static func of(id: String) -> Dictionary:
	return table().get(id, {})

## 画面に出す言葉。
static func text(c: Dictionary) -> String:
	var n := int(c.get("n", 0))
	match c.get("kind", ""):
		"drops":
			return "鉄球を落とすのは%d回まで" % n if n > 0 else "鉄球を1回も落とさない"
		"shard":
			return "かけらを取って%dターン以内" % n
		"turns":
			return "%dターン以内" % n
		"all_kill":
			return "敵をすべて倒してから旗へ"
		"no_kill":
			return "敵を1体も倒さない"
		"no_push":
			return "箱を押さない"
		"no_tool":
			return "はしごと縄を使わない"
		"no_spring":
			return "ジャンプ台を使わない"
		"no_teleport":
			return "ワープ床を使わない"
		"by_crate":
			return "箱を落として敵を倒す"
		"by_gate":
			return "門で挟んで敵を倒す"
		"by_shot":
			return "射手の弾で、ほかの敵を倒す"
		"by_fall":
			return "敵を崖や水に落として倒す"
		"multi":
			return "1手で敵を2体倒す"
	return ""

## はじめから手 moves（PuzzleSolver.encode の形）をなぞって、判定に使う数を数える。
static func tally(stage: StageData, moves: Array) -> Dictionary:
	var p := PuzzleState.create(stage)
	var t := {"drops": 0, "push": 0, "tool": 0, "spring": 0, "teleport": 0, "kills": 0, "by": {}, "multi": 0}
	for m in moves:
		var a := PuzzleSolver.decode(m)
		if not p.act(a[0], a[1], -1):
			break
		add(t, a[0], p.events)
	t["turns"] = p.turn
	t["alive"] = p.alive_count()
	t["shard"] = p.shard_got
	t["cleared"] = p.result == PuzzleState.Result.CLEARED
	return t

## 1手ぶんを足す。
static func add(t: Dictionary, action: String, events: Array) -> void:
	if action == "drop":
		t["drops"] += 1
	elif action in ["ladder", "rope"]:
		t["tool"] += 1
	var kills := 0
	for ev in events:
		match ev["t"]:
			"crate":
				t["push"] += 1
			"spring", "teleport":
				t[ev["t"]] += 1
			"enemy_die":
				kills += 1
				var by: String = ev["by"]
				if by in ["void", "water"]:
					by = "fall"
				t["by"][by] = int(t["by"].get(by, 0)) + 1
	t["kills"] += kills
	t["multi"] = maxi(t["multi"], kills)

## もう条件をやぶったか（遊んでいる途中の表示。クリアするまで分からない条件は false）。
static func broken(c: Dictionary, t: Dictionary) -> bool:
	var n := int(c.get("n", 0))
	match c.get("kind", ""):
		"drops":
			return t["drops"] > n
		"shard", "turns":
			return t["turns"] > n
		"no_kill":
			return t["kills"] > 0
		"no_push":
			return t["push"] > 0
		"no_tool":
			return t["tool"] > 0
		"no_spring":
			return t["spring"] > 0
		"no_teleport":
			return t["teleport"] > 0
	return false

## 条件を守ってクリアしたか。
static func met(c: Dictionary, t: Dictionary) -> bool:
	if c.is_empty() or not t["cleared"] or broken(c, t):
		return false
	match c["kind"]:
		"shard":
			return t["shard"]
		"all_kill":
			return t["alive"] == 0
		"by_crate", "by_gate", "by_shot", "by_fall":
			return t["by"].has(c["kind"].trim_prefix("by_"))
		"multi":
			return t["multi"] >= 2
	return true

## 達成した数。
static func count(p: Progress) -> int:
	return table().keys().filter(func(id): return p.challenges.has(id)).size()

static func total() -> int:
	return table().size()
