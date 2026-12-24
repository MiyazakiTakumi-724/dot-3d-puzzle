class_name PuzzleSolver
extends RefCounted
## ステージを幅優先で解いて、最短の手数と手順を返す。
## 目標ターン数はここで決めないので、par を外して（0にして）解く。

## 試す行動（行動の名前と向き。drop の -1 は浮き足場から真下へ、descend は真下へ降りる）。
const ACTIONS := [["move", 0], ["move", 1], ["move", 2], ["move", 3], ["drop", 0], ["drop", 1], ["drop", 2], ["drop", 3],
	["drop", -1], ["descend", -1], ["ladder", 0], ["ladder", 1], ["ladder", 2], ["ladder", 3],
	["rope", 0], ["rope", 1], ["rope", 2], ["rope", 3]]
const DIR_NAMES := ["N", "E", "S", "W"]

## 返り値：{"turns": 最短の手数（解けなければ -1）, "moves": [[行動, 向き], ...], "states": 調べた局面の数}
## stop：{"stop": true} にすると途中でやめる（SolverJob が別のスレッドから使う）。
## need_shard が true なら、記憶のかけらを拾ってからのクリアだけを数える。
static func solve(stage: StageData, max_states := 3000000, need_shard := false, stop := {}) -> Dictionary:
	var par := stage.par
	stage.par = 0
	var start := PuzzleState.create(stage)
	var acts := _useful_actions(stage)
	var seen := {start.key(): true}
	# 手順は親をたどって作る（局面ごとに配列を写さない）。nodes[i] = [親の番号, 行動の番号]
	var nodes: Array = [[-1, -1]]
	var frontier: Array = [[start, 0]]
	var count := 0
	var answer := {"turns": -1, "moves": [], "states": 0}
	while not frontier.is_empty() and count < max_states:
		var next: Array = []
		for item in frontier:
			if stop.get("stop", false):
				stage.par = par
				return answer
			var s: PuzzleState = item[0]
			for ai in acts.size():
				var a: Array = acts[ai]
				if not _possible(s, a):
					continue
				var t := s.clone()
				if not t.act(a[0], a[1], -1):
					continue
				count += 1
				if t.result == PuzzleState.Result.CLEARED and (t.shard_got or not need_shard):
					var moves: Array = [a]
					var n: int = item[1]
					while n > 0:
						moves.push_front(acts[nodes[n][1]])
						n = nodes[n][0]
					stage.par = par
					return {"turns": t.turn, "moves": moves, "states": count}
				if t.result != PuzzleState.Result.PLAYING:
					continue
				if not need_shard and t.shard_got:
					t.shard_got = false  # かけらはどうでもよいので、同じ局面にまとめる
				var k := t.key()
				if seen.has(k):
					continue
				seen[k] = true
				nodes.append([item[1], ai])
				next.append([t, nodes.size() - 1])
		frontier = next
	answer["states"] = count
	stage.par = par
	return answer

## ステージにない道具・足場の行動は試さない。
static func _useful_actions(stage: StageData) -> Array:
	var platform := false
	var ladder := stage.start_ladders > 0
	var rope := stage.start_ropes > 0
	for e in stage.entities:
		if e["type"] == "item" and e.get("kind", "") == "rope":
			rope = true
		if e["type"] == "platform":
			platform = true
		if e["type"] == "item" and e.get("kind", "") == "ladder":
			ladder = true
	var out: Array = []
	for a in ACTIONS:
		if (a[0] == "descend" or (a[0] == "drop" and a[1] < 0)) and not platform:
			continue
		if a[0] == "ladder" and not ladder:
			continue
		if a[0] == "rope" and not rope:
			continue
		out.append(a)
	return out

## 写す前に、できない行動をはぶく（速くするため）。
static func _possible(s: PuzzleState, a: Array) -> bool:
	match a[0]:
		"move":
			return s.can_move(a[1])
		"drop":
			return s.can_drop(a[1])
		"ladder":
			return s.can_ladder(a[1])
		"descend":
			return s.can_descend()
		"rope":
			return s.can_rope(a[1])
	return false

## 目標ターン数：最短 + 最短の25%（切り上げ）、少なくとも +2（docs/design.md 1章）。
## 記憶のかけらを拾う最短（shard_best）が目標を超えるときは、それより1ターン多くする（かけらも目標の中で取れるように）。
static func par_for(best: int, shard_best := 0) -> int:
	return maxi(best + maxi(2, ceili(best * 0.25)), shard_best + 1 if shard_best > 0 else 0)

## 行動を文字にする（"N"・"drop:E"・"drop:down"・"ladder:S"・"rope:E"・"descend"）。ステージの solution と画面の確認の --moves の形。
static func encode(action: String, dir: int) -> String:
	if action == "descend":
		return "descend"
	var d: String = "down" if dir < 0 else DIR_NAMES[dir]
	return d if action == "move" else action + ":" + d

static func decode(text: String) -> Array:
	if text == "descend":
		return ["descend", -1]
	var parts := text.split(":")
	var action := "move" if parts.size() == 1 else parts[0]
	var d: String = parts[-1]
	return [action, -1 if d == "down" else DIR_NAMES.find(d)]

## 手順をなぞる。返り値は最後の局面。
static func replay(stage: StageData, moves: Array) -> PuzzleState:
	var p := PuzzleState.create(stage)
	for m in moves:
		var a: Array = decode(m) if typeof(m) == TYPE_STRING else m
		if not p.act(a[0], a[1], -1):
			break
	return p
