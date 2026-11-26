class_name PuzzleState
extends RefCounted
## パズルの1つの局面と、1ターンを進めるルール（docs/design.md 2〜5章）。描画に依存しないので単体テストと解く道具（PuzzleSolver）で使う。
##
## 行動：move（1マス歩く）・drop（となりへ鉄球を落とす）・ladder（となりの崖にはしごを掛ける）。成功すると1ターン進み、敵が動く。
## view はカメラの向き（0 北 1 東 2 南 3 西を見ている。-1 は「どの向きでもよい」＝解く道具用）。幻の橋に使う。

const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const NO_CELL := Vector2i(-99, -99)
const CLIMB := 1  ## 主人公が登れる段数
const DROP := 3  ## 主人公が飛び降りられる段数
const ENEMY_STEP := 1  ## 敵が上り下りできる段数
const SPRING_DIST := 2  ## ジャンプ台で跳ぶマスの数
const SPRING_UP := 3  ## ジャンプ台で届く高さ（段）
const LADDER_MIN := 2  ## はしごを掛けられる段差
const LADDER_MAX := 4

enum Result { PLAYING, CLEARED, DEAD, OUT_OF_TURNS }

var stage: StageData
var hero := Vector2i.ZERO
var facing := 2
var has_ball := true
var ball := NO_CELL
var ladders_held := 0
var ladders := {}  # "a|b"（マスの組、小さい方が先）-> true
var items := {}  # Vector2i -> 道具の種類（まだ拾っていないもの）
var enemies: Array = []  # Dictionary：kind・cell・alive・(slime) path・mode・idx・step・(archer) facing・period・phase・rotate
var toggles := {}  # 水晶で切りかえたチャンネル -> bool
var crumbled := {}  # 崩れて穴になったマス
var turn := 0
var result := Result.PLAYING
var dead_reason := ""
## 直前のターンに起きたこと（描画と効果音に使う）
var events: Array = []

## ステージの静かなもの（毎ターン変わらない）を引きやすくした表
var _plates := {}  # Vector2i -> channel
var _crystals := {}  # Vector2i -> channel
var _gates := {}  # Vector2i -> {channel, invert}
var _lifts := {}  # Vector2i -> {channel, low, high}
var _teleports := {}  # Vector2i -> 相手のマス
var _springs := {}  # Vector2i -> true
var _phantoms := {}  # Vector2i -> {h, view}
var _crumbles := {}  # Vector2i -> true

static func create(s: StageData) -> PuzzleState:
	var p := PuzzleState.new()
	p.stage = s
	p.hero = s.start
	p.facing = s.start_dir
	p.has_ball = s.hero_ball
	for e in s.entities:
		match e["type"]:
			"slime":
				var path: Array = e["path"]
				var idx: int = e.get("start", 0)
				p.enemies.append({"kind": "slime", "cell": path[idx], "alive": true, "path": path,
					"mode": e.get("mode", "pingpong"), "idx": idx, "step": 1})
			"archer":
				p.enemies.append({"kind": "archer", "cell": e["cell"], "alive": true, "facing": e.get("dir", 2),
					"period": e.get("period", 2), "phase": e.get("phase", 0), "rotate": e.get("rotate", 0)})
			"plate":
				p._plates[e["cell"]] = e.get("channel", "a")
			"crystal":
				p._crystals[e["cell"]] = e.get("channel", "a")
			"gate":
				p._gates[e["cell"]] = {"channel": e.get("channel", "a"), "invert": e.get("invert", false)}
			"lift":
				for c in e["cells"]:
					p._lifts[c] = {"channel": e.get("channel", "a"), "low": e.get("low", 0), "high": e.get("high", 1)}
			"teleport":
				var a: Vector2i = e["cells"][0]
				var b: Vector2i = e["cells"][1]
				p._teleports[a] = b
				p._teleports[b] = a
			"spring":
				p._springs[e["cell"]] = true
			"phantom":
				for c in e["cells"]:
					p._phantoms[c] = {"h": e.get("h", 0), "view": e.get("view", 0)}
			"crumble":
				for c in e["cells"]:
					p._crumbles[c] = true
			"item":
				p.items[e["cell"]] = e.get("kind", "ladder")
			"ball":
				p.ball = e["cell"]
	return p

## 局面の写し（静かな表は共有する）。
func clone() -> PuzzleState:
	var p := PuzzleState.new()
	p.stage = stage
	p.hero = hero
	p.facing = facing
	p.has_ball = has_ball
	p.ball = ball
	p.ladders_held = ladders_held
	p.ladders = ladders.duplicate()
	p.items = items.duplicate()
	p.enemies = []
	for e in enemies:
		p.enemies.append(e.duplicate())
	p.toggles = toggles.duplicate()
	p.crumbled = crumbled.duplicate()
	p.turn = turn
	p.result = result
	p.dead_reason = dead_reason
	p._plates = _plates
	p._crystals = _crystals
	p._gates = _gates
	p._lifts = _lifts
	p._teleports = _teleports
	p._springs = _springs
	p._phantoms = _phantoms
	p._crumbles = _crumbles
	return p

## 同じ局面なら同じ文字列（解く道具が同じ局面を2回調べないように）。ターン数は入れない。
func key() -> String:
	var parts := PackedStringArray([str(hero), str(has_ball), str(ball), str(ladders_held), str(ladders.keys()),
		str(items.keys()), str(toggles), str(crumbled.keys())])
	for e in enemies:
		if not e["alive"]:
			parts.append("x")
		elif e["kind"] == "slime":
			parts.append("%s%d%d" % [e["cell"], e["idx"], e["step"]])
		else:
			# 射手は撃つ間隔の中のどこにいるかで動きが変わる
			parts.append("%d/%d" % [e["facing"], (turn + e["phase"]) % e["period"]])
	return "|".join(parts)

# ---- 地形を調べる ----

func in_bounds(c: Vector2i) -> bool:
	return stage.in_bounds(c)

## チャンネルが入っているか（押し板が押されている、と水晶の切りかえの、どちらか一方）。
func channel_on(ch: String) -> bool:
	var pressed := false
	for c in _plates:
		if _plates[c] == ch and _pressed(c):
			pressed = true
			break
	return pressed != toggles.get(ch, false)

func _pressed(c: Vector2i) -> bool:
	if c == hero or c == ball:
		return true
	return enemy_at(c) >= 0

func is_plate(c: Vector2i) -> bool:
	return _plates.has(c)

func plate_channel(c: Vector2i) -> String:
	return _plates.get(c, "")

func is_crystal(c: Vector2i) -> bool:
	return _crystals.has(c)

func crystal_channel(c: Vector2i) -> String:
	return _crystals.get(c, "")

func is_gate(c: Vector2i) -> bool:
	return _gates.has(c)

func gate_open(c: Vector2i) -> bool:
	var g: Dictionary = _gates[c]
	return channel_on(g["channel"]) != g["invert"]

func gate_channel(c: Vector2i) -> String:
	return _gates[c]["channel"] if _gates.has(c) else ""

func is_lift(c: Vector2i) -> bool:
	return _lifts.has(c)

func lift_info(c: Vector2i) -> Dictionary:
	return _lifts.get(c, {})

func teleport_pair(c: Vector2i) -> Vector2i:
	return _teleports.get(c, NO_CELL)

func is_spring(c: Vector2i) -> bool:
	return _springs.has(c)

func is_phantom(c: Vector2i) -> bool:
	return _phantoms.has(c)

func phantom_info(c: Vector2i) -> Dictionary:
	return _phantoms.get(c, {})

func phantom_solid(c: Vector2i, view: int) -> bool:
	return _phantoms.has(c) and (view < 0 or _phantoms[c]["view"] == view)

func is_crumble(c: Vector2i) -> bool:
	return _crumbles.has(c)

func is_crumbled(c: Vector2i) -> bool:
	return crumbled.has(c)

## 今の高さ。島の外・崩れた穴は -1。動く床はチャンネルで変わる。幻の橋はその高さ（見えているかは問わない）。
func height(c: Vector2i) -> int:
	if not in_bounds(c) or crumbled.has(c):
		return -1
	if _lifts.has(c):
		var l: Dictionary = _lifts[c]
		return l["high"] if channel_on(l["channel"]) else l["low"]
	if _phantoms.has(c):
		return _phantoms[c]["h"]
	return stage.base_height(c)

## 歩けない物（木・岩・水・水晶・閉じた門）があるか。
func blocked_by_object(c: Vector2i) -> bool:
	var o: String = stage.objects.get(c, "")
	if o == "T" or o == "R" or o == "~":
		return true
	if _crystals.has(c):
		return true
	if _gates.has(c) and not gate_open(c):
		return true
	return false

## 床として立てるか（主人公。幻の橋は view の向きのときだけ）。
func floor_ok(c: Vector2i, view: int, for_hero := true) -> bool:
	if not in_bounds(c) or crumbled.has(c):
		return false
	if _phantoms.has(c):
		return for_hero and phantom_solid(c, view)
	if stage.base_height(c) < 0:
		return false
	return not blocked_by_object(c)

func enemy_at(c: Vector2i) -> int:
	for i in enemies.size():
		if enemies[i]["alive"] and enemies[i]["cell"] == c:
			return i
	return -1

func alive_count() -> int:
	var n := 0
	for e in enemies:
		if e["alive"]:
			n += 1
	return n

static func ladder_key(a: Vector2i, b: Vector2i) -> String:
	if a.x > b.x or (a.x == b.x and a.y > b.y):
		var t := a
		a = b
		b = t
	return "%d,%d|%d,%d" % [a.x, a.y, b.x, b.y]

func has_ladder(a: Vector2i, b: Vector2i) -> bool:
	return ladders.has(ladder_key(a, b))

# ---- 主人公の行動 ----

## 向きだけ変える（ターンを使わない）。
func face(dir: int) -> void:
	facing = dir

## 歩けるか（敵のいるマスへも歩けるが、そこでやられる）。
func can_move(dir: int, view: int) -> bool:
	if result != Result.PLAYING:
		return false
	var to: Vector2i = hero + DIRS[dir]
	if not floor_ok(to, view):
		return false
	var dh := height(to) - height(hero)
	if has_ladder(hero, to):
		return true
	return dh <= CLIMB and dh >= -DROP

func move(dir: int, view := -1) -> bool:
	facing = dir
	if not can_move(dir, view):
		return false
	events = []
	var from := hero
	var to: Vector2i = hero + DIRS[dir]
	var kind := "walk"
	var dh := height(to) - height(from)
	if has_ladder(from, to) and absi(dh) > (CLIMB if dh > 0 else DROP):
		kind = "ladder"
	elif dh > 0:
		kind = "climb"
	elif dh < 0:
		kind = "drop"
	hero = to
	events.append({"t": "hero", "from": from, "to": to, "kind": kind})
	_leave(from)
	_arrive(dir, view, true)
	_end_turn()
	return true

## 鉄球を落とせるか。
func can_drop(dir: int) -> bool:
	if result != Result.PLAYING or not has_ball:
		return false
	var to: Vector2i = hero + DIRS[dir]
	if not in_bounds(to) or _phantoms.has(to) or not floor_ok(to, 0, false):
		return false
	if height(to) > height(hero):
		return false
	if enemy_at(to) >= 0 and height(to) >= height(hero):
		return false  # 同じ高さの敵の上には置けない
	return true

func drop(dir: int, _view := -1) -> bool:
	facing = dir
	if not can_drop(dir):
		return false
	events = []
	var to: Vector2i = hero + DIRS[dir]
	var kill := enemy_at(to)
	has_ball = false
	ball = to
	events.append({"t": "ball", "from": hero, "to": to, "kill": kill})
	if kill >= 0:
		_kill(kill, "ball")
	_end_turn()
	return true

func can_ladder(dir: int) -> bool:
	if result != Result.PLAYING or ladders_held <= 0:
		return false
	var to: Vector2i = hero + DIRS[dir]
	if not floor_ok(to, 0, false) or _phantoms.has(to) or has_ladder(hero, to):
		return false
	var dh := height(to) - height(hero)
	return dh >= LADDER_MIN and dh <= LADDER_MAX

func ladder(dir: int, _view := -1) -> bool:
	facing = dir
	if not can_ladder(dir):
		return false
	events = []
	var to: Vector2i = hero + DIRS[dir]
	ladders_held -= 1
	ladders[ladder_key(hero, to)] = true
	events.append({"t": "ladder", "from": hero, "to": to})
	_end_turn()
	return true

## 名前で行動する（解く道具と操作で使う）。
func act(action: String, dir: int, view := -1) -> bool:
	match action:
		"move":
			return move(dir, view)
		"drop":
			return drop(dir, view)
		"ladder":
			return ladder(dir, view)
	return false

func _leave(from: Vector2i) -> void:
	if _crumbles.has(from) and not crumbled.has(from):
		crumbled[from] = true
		events.append({"t": "crumble", "cell": from})

## 着いたマスの効果。chain が true ならワープ・ジャンプ台を使う（使った先ではもう使わない）。
func _arrive(dir: int, view: int, chain: bool) -> void:
	if enemy_at(hero) >= 0:
		return  # やられる（_end_turn で判定）
	if hero == ball:
		ball = NO_CELL
		has_ball = true
		events.append({"t": "pickup", "cell": hero, "what": "ball"})
	if items.has(hero):
		var what: String = items[hero]
		items.erase(hero)
		if what == "ladder":
			ladders_held += 1
		events.append({"t": "pickup", "cell": hero, "what": what})
	if not chain:
		return
	if _teleports.has(hero):
		var other: Vector2i = _teleports[hero]
		if floor_ok(other, view) and enemy_at(other) < 0 and other != ball:
			events.append({"t": "teleport", "from": hero, "to": other})
			hero = other
			_arrive(dir, view, false)
	elif _springs.has(hero):
		var land: Vector2i = hero + DIRS[dir] * SPRING_DIST
		if floor_ok(land, view) and height(land) - height(hero) <= SPRING_UP and height(land) >= 0:
			events.append({"t": "spring", "from": hero, "to": land})
			var from := hero
			hero = land
			_leave(from)
			_arrive(dir, view, false)

func _kill(i: int, by: String) -> void:
	enemies[i]["alive"] = false
	events.append({"t": "enemy_die", "i": i, "by": by, "cell": enemies[i]["cell"]})

func _die(reason: String) -> void:
	if result == Result.PLAYING:
		result = Result.DEAD
		dead_reason = reason
		events.append({"t": "die", "reason": reason, "cell": hero})

# ---- ターンの残り（敵・射手・判定） ----

func _end_turn() -> void:
	turn += 1
	if enemy_at(hero) >= 0:
		_die("touch")
		return
	_enemies_walk()
	if result != Result.PLAYING:
		return
	_archers_fire()
	if result != Result.PLAYING:
		return
	if _cleared():
		result = Result.CLEARED
		events.append({"t": "clear"})
	elif stage.par > 0 and turn >= stage.par:
		result = Result.OUT_OF_TURNS
		events.append({"t": "out_of_turns"})

func _cleared() -> bool:
	for o in stage.objectives:
		if o == "goal" and stage.objects.get(hero, "") != "G":
			return false
		if o == "defeat" and alive_count() > 0:
			return false
	return true

## スライムが1マス進めるか（敵の決まり：同じ床・段差は1段まで・鉄球とほかの敵はふさぐ）。
func _enemy_can_enter(i: int, from: Vector2i, to: Vector2i) -> bool:
	if not floor_ok(to, 0, false) or to == ball:
		return false
	var other := enemy_at(to)
	if other >= 0 and other != i:
		return false
	return absi(height(to) - height(from)) <= ENEMY_STEP

## スライムの次の通り道の番号（端と、ふさがれたときは向きを変える）。動けなければ -1。
func _next_index(e: Dictionary, step: int) -> int:
	var path: Array = e["path"]
	var n := path.size()
	if n <= 1:
		return -1
	var j: int = e["idx"] + step
	if e["mode"] == "loop":
		return posmod(j, n)
	if j < 0 or j >= n:
		return -1
	return j

func _enemies_walk() -> void:
	for i in enemies.size():
		var e: Dictionary = enemies[i]
		if not e["alive"] or e["kind"] != "slime":
			continue
		var from: Vector2i = e["cell"]
		var step: int = e["step"]
		var j := _next_index(e, step)
		if j < 0 or not _enemy_can_enter(i, from, e["path"][j]):
			step = -step
			j = _next_index(e, step)
			if j >= 0 and not _enemy_can_enter(i, from, e["path"][j]):
				j = -1
		e["step"] = step
		if j < 0:
			continue
		e["idx"] = j
		e["cell"] = e["path"][j]
		events.append({"t": "enemy", "i": i, "from": from, "to": e["cell"]})
		if e["cell"] == hero:
			_die("touch")
			return

## 次のターンに撃つか（撃つ前の赤い印に使う）。
func archer_fires_next(i: int) -> bool:
	var e: Dictionary = enemies[i]
	return e["alive"] and e["kind"] == "archer" and (turn + 1 + e["phase"]) % e["period"] == 0

## 弾の通り道（撃った所の次のマスから、止まったマスまで）と、止まった理由。
## 弾は射手と同じ高さのものにだけ当たり、低い所は越える。高い崖・木・岩・閉じた門・水晶・鉄球で止まる。
func shot_path(i: int) -> Dictionary:
	var e: Dictionary = enemies[i]
	var from: Vector2i = e["cell"]
	var h := height(from)
	var d: Vector2i = DIRS[e["facing"]]
	var cells: Array = []
	var c := from + d
	while in_bounds(c):
		var ch := height(c)
		var o: String = stage.objects.get(c, "")
		if ch > h or ((o == "T" or o == "R") and ch >= h - 1):
			return {"cells": cells, "stop": c, "hit": "wall"}
		if _gates.has(c) and not gate_open(c) and ch >= h - 1:
			return {"cells": cells, "stop": c, "hit": "wall"}
		if ch == h:
			if _crystals.has(c):
				return {"cells": cells, "stop": c, "hit": "crystal"}
			if c == ball:
				return {"cells": cells, "stop": c, "hit": "ball"}
			if c == hero:
				cells.append(c)
				return {"cells": cells, "stop": c, "hit": "hero"}
			var k := enemy_at(c)
			if k >= 0:
				cells.append(c)
				return {"cells": cells, "stop": c, "hit": "enemy", "enemy": k}
		cells.append(c)
		c += d
	return {"cells": cells, "stop": c, "hit": "none"}

func _archers_fire() -> void:
	for i in enemies.size():
		var e: Dictionary = enemies[i]
		if not e["alive"] or e["kind"] != "archer":
			continue
		if (turn + e["phase"]) % e["period"] == 0:
			var shot := shot_path(i)
			events.append({"t": "shot", "i": i, "from": e["cell"], "dir": e["facing"], "cells": shot["cells"],
				"stop": shot["stop"], "hit": shot["hit"]})
			match shot["hit"]:
				"hero":
					_die("shot")
				"enemy":
					_kill(shot["enemy"], "shot")
				"crystal":
					var ch: String = _crystals[shot["stop"]]
					toggles[ch] = not toggles.get(ch, false)
					events.append({"t": "crystal", "cell": shot["stop"], "on": channel_on(ch)})
		if e["rotate"] != 0:
			e["facing"] = posmod(e["facing"] + e["rotate"], 4)
		if result != Result.PLAYING:
			return

# ---- 敵の動きを見せる ----

## i 番の敵のこれからの n ターンの場所（主人公が今の所から動かないとして）。
func preview(i: int, n: int) -> Array:
	var p := clone()
	p.result = Result.PLAYING
	var out: Array = []
	for k in n:
		p.turn += 1
		p._enemies_walk()
		var e: Dictionary = p.enemies[i]
		if e["kind"] == "archer":
			out.append({"cell": e["cell"], "facing": e["facing"], "fires": (p.turn + e["phase"]) % e["period"] == 0})
			if e["rotate"] != 0:
				e["facing"] = posmod(e["facing"] + e["rotate"], 4)
		else:
			out.append({"cell": e["cell"]})
		p.result = Result.PLAYING
	return out
