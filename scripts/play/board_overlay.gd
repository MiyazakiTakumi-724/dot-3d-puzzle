class_name BoardOverlay
extends Node2D
## 地形の上に重ねて描くもの：敵のこれからの動き（クリック・Tab）、射手が次に撃つ所の赤い印、飛んだ弾、カーソルの下のマス。

const ROUTE := Color(1.0, 0.95, 0.7, 0.55)
const NEXT := Color(1.0, 0.85, 0.3, 0.95)
const DANGER := Color(1.0, 0.25, 0.2, 0.5)
const AIM := Color(1.0, 1.0, 1.0, 0.7)
const PREVIEW_TURNS := 6

var board: PuzzleBoard
var camera: StackCamera
var _shots: Array = []  # [{cells, from, t, dur}]

func add_shot(ev: Dictionary, dur: float) -> void:
	_shots.append({"from": ev["from"], "stop": ev["stop"], "hit": ev["hit"], "t": 0.0, "dur": dur})

func _process(delta: float) -> void:
	for s in _shots:
		s["t"] += delta
	_shots = _shots.filter(func(s): return s["t"] < s["dur"])
	queue_redraw()

func _pt(c: Vector2i, h: float) -> Vector2:
	return camera.world_to_screen(PuzzleBoard.world(c), h * StackSprite.LEVEL_PX)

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
				_draw_route(st, i)
	for s in _shots:
		var a: float = 1.0 - s["t"] / s["dur"]
		var h := float(st.height(s["from"])) + 0.9
		var p0 := _pt(s["from"], h)
		var p1 := _pt(s["stop"], h)
		if s["hit"] == "none":
			p1 = p0 + (p1 - p0) * 1.0
		draw_line(p0, p1, Color(1, 0.9, 0.5, a), 1.0)
		draw_line(p0, p1, Color(1, 1, 1, a), 0.5)
		draw_circle(p1, 2.0 * a + 0.5, Color(1, 0.8, 0.4, a))

## 主人公の頭の上の小さな印（崖や木の裏にいても、どこにいるか分かるように）。
func _draw_hero_mark(st: PuzzleState) -> void:
	if board.demo or board._hero == null:
		return
	var p := board._hero.position + Vector2(0, -24 - board._hero.lift_px * 0.0)
	var bob := sin(Time.get_ticks_msec() / 250.0) * 0.8
	var tip := p + Vector2(0, bob)
	var col := Color(1.0, 0.95, 0.6, 0.95)
	draw_colored_polygon(PackedVector2Array([tip + Vector2(0, 2.5), tip + Vector2(-2.5, -1), tip + Vector2(2.5, -1)]), Color(0.05, 0.04, 0.08, 0.9))
	draw_colored_polygon(PackedVector2Array([tip + Vector2(0, 1.5), tip + Vector2(-1.5, -0.5), tip + Vector2(1.5, -0.5)]), col)

## カーソルの下のとなりのマス（クリックで何が起きるか）。
func _draw_aim(st: PuzzleState) -> void:
	if board.demo or st.result != PuzzleState.Result.PLAYING or board.busy():
		return
	var c := board.cell_under(get_local_mouse_position())
	var dir := PuzzleState.DIRS.find(c - st.hero)
	if dir < 0:
		return
	var col := AIM
	if st.can_drop(dir):
		col = Color(0.6, 0.8, 1.0, 0.8)  # 鉄球を落とせる
		if st.enemy_at(c) >= 0:
			col = Color(1.0, 0.5, 0.3, 0.9)  # 敵を倒せる
	elif st.can_ladder(dir):
		col = Color(0.9, 0.75, 0.4, 0.8)
	elif not st.can_move(dir, board.view()):
		return
	var poly := _cell_poly(c, st.height(c), 0.85)
	poly.append(poly[0])
	draw_polyline(poly, col, 0.5)

## スライムの通り道（うすい線）と、これからの場所（番号）。
func _draw_route(st: PuzzleState, i: int) -> void:
	var e: Dictionary = st.enemies[i]
	var path: Array = e["path"]
	for k in path.size():
		var c: Vector2i = path[k]
		var poly := _cell_poly(c, st.height(c), 0.35)
		draw_colored_polygon(poly, Color(ROUTE.r, ROUTE.g, ROUTE.b, 0.25))
		var nk := k + 1
		if nk >= path.size():
			if e["mode"] != "loop":
				continue
			nk = 0
		var c2: Vector2i = path[nk]
		draw_line(_pt(c, st.height(c)), _pt(c2, st.height(c2)), ROUTE, 0.5)
	var plan := st.preview(i, PREVIEW_TURNS)
	var prev: Vector2i = e["cell"]
	for k in plan.size():
		var c: Vector2i = plan[k]["cell"]
		if c != prev:
			_arrow(_pt(prev, st.height(prev)), _pt(c, st.height(c)), NEXT)
		prev = c
	# 番号は同じマスに重なったら横へずらす
	var seen := {}
	for k in plan.size():
		var c: Vector2i = plan[k]["cell"]
		var n: int = seen.get(c, 0)
		seen[c] = n + 1
		_number(_pt(c, st.height(c)) + Vector2(n * 4 - 2, -2), str(k + 1), NEXT)

## 射手：向き（回る見張りはこれからの向き）と、撃つターン。
func _draw_archer_plan(st: PuzzleState, i: int) -> void:
	var e: Dictionary = st.enemies[i]
	_draw_shot_line(st, i, Color(1, 0.6, 0.4, 0.8), false)
	var plan := st.preview(i, PREVIEW_TURNS)
	var base := _pt(e["cell"], st.height(e["cell"]) + 2.2)
	var txt := ""
	for k in plan.size():
		if plan[k]["fires"]:
			txt = "あと%d" % (k + 1)
			break
	_number(base + Vector2(-6, -4), txt, Color(1, 0.7, 0.5))
	if e["rotate"] != 0:
		for k in mini(4, plan.size()):
			var f: int = plan[k]["facing"]
			var d := Vector2(PuzzleState.DIRS[f]) * 6.0
			var c := PuzzleBoard.world(e["cell"])
			var p0 := camera.world_to_screen(c, (st.height(e["cell"]) + 0.5) * StackSprite.LEVEL_PX)
			var p1 := camera.world_to_screen(c + d, (st.height(e["cell"]) + 0.5) * StackSprite.LEVEL_PX)
			_arrow(p0, p1, Color(1, 0.7, 0.5, 1.0 if plan[k]["fires"] else 0.4))
			_number(p1 + Vector2(-1, -1), str(k + 1), Color(1, 0.8, 0.6))

## 弾の通り道を赤いマスで。
func _draw_shot_line(st: PuzzleState, i: int, col: Color, pulse: bool) -> void:
	var shot := st.shot_path(i)
	var a := 1.0
	if pulse:
		a = 0.55 + 0.45 * sin(Time.get_ticks_msec() / 160.0)
	var h := st.height(st.enemies[i]["cell"])
	for c in shot["cells"]:
		var poly := _cell_poly(c, h, 0.7)
		draw_colored_polygon(poly, Color(col.r, col.g, col.b, col.a * a * 0.6))
	if shot["hit"] != "none" and shot["hit"] != "wall":
		var poly := _cell_poly(shot["stop"], h, 0.9)
		poly.append(poly[0])
		draw_polyline(poly, Color(col.r, col.g, col.b, a), 0.5)

func _arrow(p0: Vector2, p1: Vector2, col: Color) -> void:
	draw_line(p0, p1, col, 1.0)
	var d := (p1 - p0).normalized()
	var n := Vector2(-d.y, d.x)
	var tip := p1 - d * 1.0
	draw_colored_polygon(PackedVector2Array([tip + d * 1.5, tip - d * 2.0 + n * 2.0, tip - d * 2.0 - n * 2.0]), col)

## 小さな数字（本当の画面の10pxの文字＝ゲームの座標の5px）。
func _number(p: Vector2, text: String, col: Color) -> void:
	if text == "":
		return
	draw_set_transform(p, 0.0, Vector2.ONE * 0.5)
	var f := UiText.SMALL_FONT
	for o in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
		draw_string(f, o, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.05, 0.04, 0.08, 0.9))
	draw_string(f, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
