class_name BoardOverlay
extends Node2D
## 地形の上に重ねて描くもの：敵のこれからの動き（ダブルクリック・Tab）、射手が次に撃つ所の赤い印、飛んだ弾、カーソルの下のマス。
##
## 敵の動き（2026-11-27 の直し）：数字は出さず、敵ごとの色の矢印で、これからの PREVIEW_TURNS ターンを描く（先ほど薄い）。
## 2体以上の通り道が重なるマスは OVERLAP の色にし、同じ辺を通る矢印は横へずらして並べる（行きと帰りも別の列）。

const DANGER := Color(1.0, 0.25, 0.2, 0.5)
const AIM := Color(1.0, 1.0, 1.0, 0.7)
const OVERLAP := Color(1.0, 0.32, 0.4)
const PREVIEW_TURNS := 8
const LANE_PX := 3.0  ## 並べた矢印の間（ワールドのpx）
## 敵ごとの色（番号の順）。重なりの色（赤）とまぎれない色にする
const ENEMY_COLORS := [Color("ffd23f"), Color("5ad8ff"), Color("b6f06a"), Color("d6a4ff"), Color("ffa24a"), Color("7affd0"), Color("ff9ad6"), Color("e8f0ff")]

var board: PuzzleBoard
var camera: StackCamera
var _shots: Array = []  # [{from, stop, hit, z, turns, t, dur}]

static func enemy_color(i: int) -> Color:
	return ENEMY_COLORS[i % ENEMY_COLORS.size()]

func add_shot(ev: Dictionary, dur: float) -> void:
	_shots.append({"from": ev["from"], "stop": ev["stop"], "hit": ev["hit"], "z": ev["z"], "turns": ev.get("turns", []), "t": 0.0, "dur": dur})

func _process(delta: float) -> void:
	for s in _shots:
		s["t"] += delta
	_shots = _shots.filter(func(s): return s["t"] < s["dur"])
	queue_redraw()

func _pt(c: Vector2i, h: float) -> Vector2:
	return camera.world_to_screen(PuzzleBoard.world(c), h * StackSprite.LEVEL_PX)

func _wpt(w: Vector2, h: float) -> Vector2:
	return camera.world_to_screen(w, h * StackSprite.LEVEL_PX)

## マスの上の面のひし形（回ったカメラで見た四角）。
func _cell_poly(c: Vector2i, h: float, shrink := 1.0) -> PackedVector2Array:
	var w := PuzzleBoard.world(c)
	var out := PackedVector2Array()
	for k in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		out.append(camera.world_to_screen(w + k * 8.0 * shrink, h * StackSprite.LEVEL_PX))
	return out

func _draw() -> void:
	if board == null or board.state == null or camera == null:
		return
	var st := board.state
	_draw_aim(st)
	_draw_hero_mark(st)
	var walkers: Array = []
	for i in st.enemies.size():
		var e: Dictionary = st.enemies[i]
		if not e["alive"]:
			continue
		if e["kind"] == "archer" and st.archer_fires_next(i) and st.result == PuzzleState.Result.PLAYING:
			_draw_shot_line(st, i, DANGER, true)
		if board.show_all or board.selected.has(i):
			if e["kind"] == "archer":
				_draw_archer_plan(st, i)
			else:
				walkers.append(i)
	if not walkers.is_empty():
		_draw_routes(st, walkers)
	for s in _shots:
		var a: float = 1.0 - s["t"] / s["dur"]
		var h := float(s["z"]) + 0.9
		var pts := [_pt(s["from"], h)]
		for c in s["turns"]:
			pts.append(_pt(c, h))
		pts.append(_pt(s["stop"], h))
		for k in pts.size() - 1:
			draw_line(pts[k], pts[k + 1], Color(1, 0.9, 0.5, a), 1.0)
			draw_line(pts[k], pts[k + 1], Color(1, 1, 1, a), 0.5)
		draw_circle(pts[-1], 2.0 * a + 0.5, Color(1, 0.8, 0.4, a))

## 主人公の頭の上の小さな印（崖や木の裏にいても、どこにいるか分かるように）。
func _draw_hero_mark(_st: PuzzleState) -> void:
	if board.demo or board._hero == null:
		return
	var p := board._hero.position + Vector2(0, -24)
	var bob := sin(Time.get_ticks_msec() / 250.0) * 0.8
	var tip := p + Vector2(0, bob)
	var col := Color(1.0, 0.95, 0.6, 0.95)
	draw_colored_polygon(PackedVector2Array([tip + Vector2(0, 2.5), tip + Vector2(-2.5, -1), tip + Vector2(2.5, -1)]), Color(0.05, 0.04, 0.08, 0.9))
	draw_colored_polygon(PackedVector2Array([tip + Vector2(0, 1.5), tip + Vector2(-1.5, -0.5), tip + Vector2(1.5, -0.5)]), col)

## カーソルの下のマス（クリックで何が起きるか）。鉄球は落ちる高さに、倒せる敵がいれば赤く。
func _draw_aim(st: PuzzleState) -> void:
	if board.demo or st.result != PuzzleState.Result.PLAYING or board.busy():
		return
	var c := board.cell_under(get_local_mouse_position())
	var act := board.click_action(c)
	if act.is_empty():
		return
	var col := AIM
	var h := float(st.height(c))
	match act[0]:
		"drop":
			var t := st.drop_target(act[1])
			h = st.floor_height(t["cell"], t["layer"])
			col = Color(0.6, 0.8, 1.0, 0.8)
			if t["kill"] >= 0:
				col = Color(1.0, 0.5, 0.3, 0.9)
		"ladder":
			col = Color(0.9, 0.75, 0.4, 0.8)
		"move":
			if not st.can_move(act[1]):
				return
			var layer := st.floor_to(c, st.hero_z(), PuzzleState.CLIMB, PuzzleState.DROP)
			if layer >= 0:
				h = st.floor_height(c, layer)
	var poly := _cell_poly(c, h, 0.85)
	poly.append(poly[0])
	draw_polyline(poly, col, 0.5)

## 歩く敵（スライム・イノシシ）のこれからの動き。
func _draw_routes(st: PuzzleState, list: Array) -> void:
	var segs: Array = []  # {i, a, b, ha, hb, k}
	var stays: Array = []  # {i, c, h, k}
	var ends: Array = []  # 倒れる所 {i, c, h}
	var users := {}  # マス -> {敵の番号: true}
	var heights := {}  # マス -> 描く高さ
	for i in list:
		var e: Dictionary = st.enemies[i]
		var prev: Vector2i = e["cell"]
		var ph := float(st.floor_height(prev, e["layer"]))
		_use(users, heights, prev, i, ph)
		var plan := st.preview(i, PREVIEW_TURNS)
		for k in plan.size():
			var c: Vector2i = plan[k]["cell"]
			var alive: bool = plan[k]["alive"]
			var h := float(st.floor_height(c, plan[k]["layer"])) if st.in_bounds(c) else ph - 2.0
			if not alive:
				if c != prev:
					segs.append({"i": i, "a": prev, "b": c, "ha": ph, "hb": h, "k": k})
				ends.append({"i": i, "c": c, "h": maxf(h, ph - 2.0)})
				break
			if c != prev:
				segs.append({"i": i, "a": prev, "b": c, "ha": ph, "hb": h, "k": k})
			else:
				stays.append({"i": i, "c": c, "h": h, "k": k})
			_use(users, heights, c, i, h)
			prev = c
			ph = h
	# マス：1体だけならその敵の色、2体以上なら重なりの色
	for c in users:
		var who: Dictionary = users[c]
		var h: float = heights[c]
		if who.size() >= 2:
			draw_colored_polygon(_cell_poly(c, h, 0.8), Color(OVERLAP.r, OVERLAP.g, OVERLAP.b, 0.32))
			var poly := _cell_poly(c, h, 0.8)
			poly.append(poly[0])
			draw_polyline(poly, Color(OVERLAP.r, OVERLAP.g, OVERLAP.b, 0.95), 0.5)
		else:
			var col := enemy_color(who.keys()[0])
			draw_colored_polygon(_cell_poly(c, h, 0.55), Color(col.r, col.g, col.b, 0.16))
	# 矢印：同じ辺を通るもの（敵と向きの組ごと）を横に並べる
	var lanes := {}  # 辺 -> [敵:向き]
	for s in segs:
		var key := _edge_key(s["a"], s["b"])
		var lane := _lane_id(s)
		if not lanes.has(key):
			lanes[key] = []
		if not lanes[key].has(lane):
			lanes[key].append(lane)
	for s in segs:
		var list_l: Array = lanes[_edge_key(s["a"], s["b"])]
		var n := list_l.size()
		var off := (list_l.find(_lane_id(s)) - (n - 1) * 0.5) * LANE_PX
		var lo: Vector2i = s["a"] if _less(s["a"], s["b"]) else s["b"]
		var hi: Vector2i = s["b"] if lo == s["a"] else s["a"]
		var d := Vector2(hi - lo).normalized()
		var perp := Vector2(-d.y, d.x) * off
		var wa := PuzzleBoard.world(s["a"]) + perp
		var wb := PuzzleBoard.world(s["b"]) + perp
		var dir := (wb - wa).normalized()
		wa += dir * 3.0
		wb -= dir * 3.0
		var col := enemy_color(s["i"])
		var k: int = s["k"]
		col.a = 1.0 if k == 0 else maxf(0.35, 0.85 - k * 0.08)
		_arrow(_wpt(wa, s["ha"] + 0.1), _wpt(wb, s["hb"] + 0.1), col, 1.0 if k == 0 else 0.5)
	# とどまる（向きを変える）所は小さな輪
	for s in stays:
		var col := enemy_color(s["i"])
		col.a = 0.8
		var p := _pt(s["c"], s["h"] + 0.1)
		draw_arc(p, 2.5, 0.0, TAU * 0.8, 10, col, 0.5)
	for s in ends:
		var p := _pt(s["c"], s["h"] + 0.1)
		var col := enemy_color(s["i"])
		draw_line(p + Vector2(-2, -2), p + Vector2(2, 2), col, 1.0)
		draw_line(p + Vector2(-2, 2), p + Vector2(2, -2), col, 1.0)
	# どの色がどの敵か：足元の輪
	for i in list:
		var e: Dictionary = st.enemies[i]
		var poly := _cell_poly(e["cell"], st.floor_height(e["cell"], e["layer"]), 0.95)
		poly.append(poly[0])
		draw_polyline(poly, enemy_color(i), 1.0)

static func _use(users: Dictionary, heights: Dictionary, c: Vector2i, i: int, h: float) -> void:
	if not users.has(c):
		users[c] = {}
		heights[c] = h
	users[c][i] = true

static func _less(a: Vector2i, b: Vector2i) -> bool:
	return a.x < b.x or (a.x == b.x and a.y < b.y)

static func _edge_key(a: Vector2i, b: Vector2i) -> String:
	return "%s|%s" % [a, b] if _less(a, b) else "%s|%s" % [b, a]

static func _lane_id(s: Dictionary) -> String:
	return "%d:%d" % [s["i"], int(_less(s["a"], s["b"]))]

## 射手：撃つ向きの線と、撃つまでのターン（頭の上の点。光っている点が撃つターン）。回る見張りはこれからの向きも。
func _draw_archer_plan(st: PuzzleState, i: int) -> void:
	var e: Dictionary = st.enemies[i]
	var col := enemy_color(i)
	_draw_shot_line(st, i, Color(1, 0.6, 0.4, 0.8), false)
	var plan := st.preview(i, PREVIEW_TURNS)
	var h := float(st.floor_height(e["cell"], e["layer"]))
	var base := _pt(e["cell"], h + 3.2)
	var n := mini(6, plan.size())
	for k in n:
		var p := base + Vector2((k - (n - 1) * 0.5) * 3.5, 0)
		var fires: bool = plan[k]["fires"]
		draw_circle(p, 1.3, Color(0.05, 0.04, 0.08, 0.9))
		draw_circle(p, 0.9, Color(1.0, 0.35, 0.3) if fires else Color(col.r, col.g, col.b, 0.45))
	if e["rotate"] != 0:
		var c := PuzzleBoard.world(e["cell"])
		for k in mini(4, plan.size()):
			var f: int = plan[k]["facing"]
			var d := Vector2(PuzzleState.DIRS[f])
			var p0 := _wpt(c + d * 3.0, h + 0.5)
			var p1 := _wpt(c + d * 9.0, h + 0.5)
			var a := 1.0 if k == 0 else 0.45
			_arrow(p0, p1, Color(1, 0.3, 0.25, a) if plan[k]["fires"] else Color(col.r, col.g, col.b, a), 0.5)
	var poly := _cell_poly(e["cell"], h, 0.95)
	poly.append(poly[0])
	draw_polyline(poly, col, 1.0)

## 弾の通り道を赤いマスで（鏡で曲がる）。
func _draw_shot_line(st: PuzzleState, i: int, col: Color, pulse: bool) -> void:
	var shot := st.shot_path(i)
	var a := 1.0
	if pulse:
		a = 0.55 + 0.45 * sin(Time.get_ticks_msec() / 160.0)
	var e: Dictionary = st.enemies[i]
	var h := st.floor_height(e["cell"], e["layer"])
	for c in shot["cells"]:
		var poly := _cell_poly(c, h, 0.7)
		draw_colored_polygon(poly, Color(col.r, col.g, col.b, col.a * a * 0.6))
	if shot["hit"] != "none" and shot["hit"] != "wall":
		var poly := _cell_poly(shot["stop"], h, 0.9)
		poly.append(poly[0])
		draw_polyline(poly, Color(col.r, col.g, col.b, a), 0.5)

func _arrow(p0: Vector2, p1: Vector2, col: Color, width := 1.0) -> void:
	if p0.distance_to(p1) < 0.5:
		return
	var shadow := Color(0.05, 0.04, 0.08, col.a * 0.7)
	var d := (p1 - p0).normalized()
	var nrm := Vector2(-d.y, d.x)
	var tip := p1
	var head := PackedVector2Array([tip, tip - d * 2.5 + nrm * 1.8, tip - d * 2.5 - nrm * 1.8])
	draw_line(p0 + Vector2(0, 0.5), p1 - d * 1.5 + Vector2(0, 0.5), shadow, width + 0.5)
	draw_line(p0, p1 - d * 1.5, col, width)
	draw_colored_polygon(head, col)
