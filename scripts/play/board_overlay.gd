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
## 仕掛けのチャンネルの色（a・b・c・d…）
const CHANNEL_COLORS := [Color("ffb03a"), Color("62d6ff"), Color("9cf05a"), Color("ff7ad0"), Color("c8a8ff")]
const ENEMY_COLORS := [Color("ffd23f"), Color("5ad8ff"), Color("b6f06a"), Color("d6a4ff"), Color("ffa24a"), Color("7affd0"), Color("ff9ad6"), Color("e8f0ff")]

var board: PuzzleBoard
var camera: StackCamera
var _shots: Array = []  # [{from, stop, hit, z, turns, t, dur}]
var _aim_cache_key := ""
var _aim_cache_pv := {}
var aim_tip := ""
var aim_urgent := false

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
	_draw_marks(st)
	_draw_hover(st)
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
			elif e["kind"] == "shadow":
				_draw_shadow_plan(st, i)
			else:
				walkers.append(i)
	if not walkers.is_empty():
		_draw_routes(st, walkers)
	var chs := st.channels()
	for k in chs.size():
		if board.show_all or board.selected_channels.has(chs[k]):
			_draw_links(st, chs[k], CHANNEL_COLORS[k % CHANNEL_COLORS.size()], k)
	for i in st.enemies.size():
		var e: Dictionary = st.enemies[i]
		if e["alive"] and e["kind"] == "archer" and not board.demo:
			_draw_archer_timer(st, i)
		if e["alive"] and e["kind"] == "beetle" and not board.demo:
			_draw_shell_timer(st, i)
		if e["alive"] and e.get("boss", false) and not board.demo:
			_draw_boss_marks(st, i)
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

## 作る画面で選んだ物のマスを、金色の枠で囲む。
func _draw_marks(st: PuzzleState) -> void:
	for c in board.marks:
		if not st.in_bounds(c):
			continue
		var poly := _cell_poly(c, st.height(c) + 0.02, 0.92)
		poly.append(poly[0])
		draw_polyline(poly, Color(0, 0, 0, 0.6), 2.0)
		draw_polyline(poly, Color("ffd23f"), 1.0)

## 作る画面でカーソルが指しているマス：上の面を薄く塗り、ふちを線で囲む。がけの横の線で高さも見せる。
func _draw_hover(st: PuzzleState) -> void:
	var c := board.hover_cell
	if not st.in_bounds(c):
		return
	var h := float(maxi(st.height(c), st.platform_height(c)))
	var col := board.hover_color
	var poly := _cell_poly(c, h + 0.02, 1.0)
	draw_colored_polygon(poly, Color(col.r, col.g, col.b, 0.22))
	# 下の地面までの縦の線（高い所を指しているのが分かるように）
	if h > 0.0:
		var low := _cell_poly(c, 0.0, 1.0)
		for k in poly.size():
			draw_line(low[k], poly[k], Color(col.r, col.g, col.b, 0.35), 1.0)
	var ring := poly.duplicate()
	ring.append(ring[0])
	draw_polyline(ring, Color(0, 0, 0, 0.7), 2.0)
	draw_polyline(ring, col, 1.0)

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

func _preview_cached(st: PuzzleState, action: String, dir: int) -> Dictionary:
	var k := "%d|%s|%d|%d|%d|%s|%d" % [st.turn, st.hero, st.hero_layer, st.balls_held, st.balls.size(), action, dir]
	if k != _aim_cache_key:
		_aim_cache_key = k
		_aim_cache_pv = st.preview_action(action, dir)
	return _aim_cache_pv

## カーソルの下のマス（クリックで何が起きるか）。鉄球は落ちる高さに、倒せる敵がいれば赤く。
## 坂・磁石・ジャンプ台・ワープ床・氷・箱押しの先と、歩けないマスの印も描く。
func _draw_aim(st: PuzzleState) -> void:
	aim_tip = ""
	aim_urgent = false
	if board.demo or st.result != PuzzleState.Result.PLAYING or board.busy():
		return
	var mouse := get_local_mouse_position()
	var c := board.aim_cell(mouse)
	var act := board.click_action(c)
	if act.is_empty():
		var under := board.cell_under(mouse, false)
		var pair := st.teleport_pair(under)
		if pair != PuzzleState.NO_CELL and st.in_bounds(under):
			aim_tip = "ワープ床（乗ると対のマスへ）"
			var p0 := _pt(under, st.height(under) + 0.15)
			var p1 := _pt(pair, st.height(pair) + 0.15)
			draw_line(p0, p1, Color(0.65, 0.9, 1.0, 0.55), 0.75)
			var poly_p := _cell_poly(pair, st.height(pair) + 0.02, 0.8)
			poly_p.append(poly_p[0])
			draw_polyline(poly_p, Color(0.65, 0.9, 1.0, 0.85), 0.75)
		return
	var col := AIM
	var h := float(st.height(c))
	match act[0]:
		"drop":
			var t := st.drop_target(act[1])
			h = st.floor_height(t["cell"], t["layer"])
			col = Color(0.6, 0.8, 1.0, 0.85)
			var pv := _preview_cached(st, "drop", act[1])
			var hit_enemy: bool = t["kill"] >= 0
			if pv.get("ok", false):
				var ball_col := Color(0.65, 0.85, 1.0, 0.9)
				for ev in pv["events"]:
					if ev["t"] == "boss_hit" or (ev["t"] == "enemy_die" and ev.get("by", "") == "ball"):
						hit_enemy = true
				for ev in pv["events"]:
					if ev["t"] == "ball_roll":
						var p0 := _pt(ev["from"], float(ev["z0"]) + 0.25)
						var p1 := _pt(ev["to"], float(ev["z1"]) + 0.25)
						var rc := Color(1.0, 0.5, 0.3, 0.95) if hit_enemy else ball_col
						_arrow(p0, p1, rc, 0.75)
						var rpoly := _cell_poly(ev["to"], float(ev["z1"]) + 0.03, 0.75)
						rpoly.append(rpoly[0])
						draw_polyline(rpoly, rc, 0.75)
					elif ev["t"] == "shell":
						var sp := _pt(ev["cell"], h + 0.3)
						draw_arc(sp, 3.5, 0.0, TAU, 12, Color(1.0, 0.85, 0.35, 0.9), 0.75)
			if hit_enemy:
				col = Color(1.0, 0.5, 0.3, 0.95)
			aim_tip = ("真下に鉄球を落とす" if act[1] == -1 else "鉄球を落とす") + ("（倒せる！）" if hit_enemy else "")
			aim_urgent = hit_enemy
		"ladder":
			col = Color(0.9, 0.75, 0.4, 0.85)
			var ldz := (st.height(c) - st.hero_z()) if st.in_bounds(c) and st.height(c) >= 0 else 0
			aim_tip = "はしごを掛ける（%+d段）" % ldz if ldz != 0 else "はしごを掛ける"
		"rope":
			col = Color(0.95, 0.82, 0.45, 0.9)
			var rdz := roundi(h) - st.hero_z()
			aim_tip = "縄で向こう側へ渡る（%+d段）" % rdz if rdz != 0 else "縄で向こう側へ渡る"
			_arrow(_pt(st.hero, st.hero_z() + 0.4), _pt(c, h + 0.4), col, 0.75)
		"move":
			if not st.can_move(act[1]):
				var why := st.block_reason(act[1])
				aim_tip = why if why != "" else "通れない"
				if st.in_bounds(c) and st.height(c) >= 0:
					var bdz := st.floor_height(c, 0) - st.hero_z()
					if bdz != 0 and not aim_tip.contains("段"):
						aim_tip += "（%+d段）" % bdz
					var bc := Color(1.0, 0.35, 0.3, 0.75)
					var bpoly := _cell_poly(c, float(st.height(c)) + 0.02, 0.8)
					bpoly.append(bpoly[0])
					draw_polyline(bpoly, bc, 0.5)
					var mid := _pt(c, float(st.height(c)) + 0.05)
					draw_line(mid + Vector2(-2.0, -2.0), mid + Vector2(2.0, 2.0), bc, 0.75)
					draw_line(mid + Vector2(-2.0, 2.0), mid + Vector2(2.0, -2.0), bc, 0.75)
				aim_urgent = true
				return
			var layer := st.floor_to(c, st.hero_z(), PuzzleState.CLIMB, PuzzleState.DROP)
			if layer >= 0:
				h = st.floor_height(c, layer)
			var pv := _preview_cached(st, "move", act[1])
			if pv.get("ok", false):
				for ev in pv["events"]:
					if ev["t"] == "crate":
						var crush: bool = ev.get("crush", -1) >= 0
						var ccol := Color(1.0, 0.5, 0.3, 0.9) if crush else Color(0.95, 0.8, 0.45, 0.85)
						_arrow(_pt(ev["from"], float(ev["z0"])), _pt(ev["to"], float(ev["z1"]) + 0.2), ccol, 0.75)
						aim_tip = "木の箱を押す" + ("（下の敵を倒す！）" if crush else "")
						aim_urgent = crush
					elif ev["t"] == "spring" or ev["t"] == "teleport" or (ev["t"] == "hero" and ev.get("kind", "") == "slide"):
						var scol := Color(0.65, 0.92, 1.0, 0.9) if ev["t"] == "teleport" else Color(1.0, 0.88, 0.45, 0.9)
						_arrow(_pt(ev["from"], float(ev["z0"]) + 0.25), _pt(ev["to"], float(ev["z1"]) + 0.25), scol, 0.75)
						if aim_tip == "":
							aim_tip = "ワープ床で移動" if ev["t"] == "teleport" else ("ジャンプ台で2マス先へ跳ぶ" if ev["t"] == "spring" else "氷の上をすべる")
				if pv["hero"] != c:
					var epoly := _cell_poly(pv["hero"], float(pv["hero_z"]) + 0.03, 0.8)
					epoly.append(epoly[0])
					draw_polyline(epoly, Color(0.75, 0.95, 1.0, 0.85), 0.75)
				if pv["result"] == PuzzleState.Result.DEAD and pv["dead_reason"] == "trapped":
					col = Color(1.0, 0.25, 0.2, 0.95)
					aim_tip = "注意：閉じる門に挟まれる！"
					aim_urgent = true
			var mdz := roundi(h) - st.hero_z()
			if mdz != 0 and not aim_urgent:
				if aim_tip == "":
					aim_tip = "登る（+%d段）" % mdz if mdz > 0 else "降りる（%d段）" % mdz
				elif not aim_tip.contains("段"):
					aim_tip += "（%+d段）" % mdz
	var poly := _cell_poly(c, h, 0.85)
	poly.append(poly[0])
	draw_polyline(poly, col, 0.75)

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

## 仕掛けのつながり（ダブルクリック・Tab）：押し板・水晶から、門・動く床へ、チャンネルの色の点線。
func _draw_links(st: PuzzleState, ch: String, col: Color, idx := 0) -> void:
	var m := st.channel_members(ch)
	var t := Time.get_ticks_msec() / 400.0
	for a: Vector2i in m["from"]:
		for b: Vector2i in m["to"]:
			var pa := _pt(a, st.height(a) + 0.2)
			var pb := _pt(b, st.height(b) + 0.2)
			var n := maxi(2, int(pa.distance_to(pb) / 3.0))
			for k in n:
				# 押し板から門へ流れる点線
				var q := (k + fmod(t, 1.0)) / n
				if q <= 1.0:
					draw_circle(pa.lerp(pb, q), 1.3, Color(0.05, 0.04, 0.08, 0.85))
					draw_circle(pa.lerp(pb, q), 0.9, col)
	var pips := 1 + (idx % 4)
	for c: Vector2i in m["from"] + m["to"]:
		var poly := _cell_poly(c, st.height(c) + 0.05, 0.9)
		poly.append(poly[0])
		draw_polyline(poly, col, 1.0)
		for p_i in pips:
			var mp := poly[0] + Vector2((p_i - (pips - 1) * 0.5) * 2.4, -1.5)
			draw_circle(mp, 1.3, Color(0.05, 0.04, 0.08, 0.9))
			draw_circle(mp, 0.85, col)

## 射手の頭の上の丸：period の数だけ黒丸を並べ、今のターンの所が赤い。赤が右の端に来た次のターンに撃つ。
func _draw_archer_timer(st: PuzzleState, i: int) -> void:
	var e: Dictionary = st.enemies[i]
	var n: int = e["period"]
	var r := posmod(st.turn + e["phase"], n)
	var h := float(st.floor_height(e["cell"], e["layer"]))
	var base := _pt(e["cell"], h + 4.2)
	for k in n:
		var p := base + Vector2((k - (n - 1) * 0.5) * DOT_GAP, 0)
		_timer_dot(p, Color(1.0, 0.2, 0.15) if k == r else Color(0.08, 0.07, 0.1), k == r)

## 頭の上の丸を1つ。今のターンの丸（now）は大きくして、色が分かりにくい人にも形で分かるように（#212。2026-11-29）
const DOT_GAP := 5.0
func _timer_dot(p: Vector2, col: Color, now: bool) -> void:
	draw_circle(p, 2.7 if now else 2.0, Color(0.95, 0.92, 0.85, 0.95))
	draw_circle(p, 2.0 if now else 1.4, col)

## 甲虫：頭の上の丸。金色の丸がいまのターンに来ると殻が開いている（そのときに当てると倒せる）。
## 射手と同じく、左から順にターンが進む。開いている間は全部の丸が光る。
func _draw_shell_timer(st: PuzzleState, i: int) -> void:
	var e: Dictionary = st.enemies[i]
	var n: int = e["period"]
	var r := posmod(st.turn + e["phase"], n)
	var h := float(st.floor_height(e["cell"], e["layer"]))
	var lift := (4.6 if e.get("boss", false) else 3.4)
	var base := _pt(e["cell"], h + lift)
	if e.get("boss", false):
		base.y -= 6.0  # ハートの上
	var open := st.beetle_open(i)
	for k in n:
		var p := base + Vector2((k - (n - 1) * 0.5) * DOT_GAP, 0)
		var col := Color(0.08, 0.07, 0.1)
		if open:
			col = Color(1.0, 0.82, 0.2)
		elif k == r:
			col = Color(0.55, 0.85, 1.0)
		elif k == 0:
			col = Color(0.45, 0.35, 0.12)  # 開く番
		_timer_dot(p, col, k == r)

## 影：主人公が東西南北のどれかへ歩いたら、影がどこへ行くか（行けない向きは×）。
func _draw_shadow_plan(st: PuzzleState, i: int) -> void:
	var e: Dictionary = st.enemies[i]
	var col := enemy_color(i)
	var from: Vector2i = e["cell"]
	var h := float(st.floor_height(from, e["layer"]))
	var c := PuzzleBoard.world(from)
	for d in 4:
		var to := st.shadow_step(i, d)
		if to == from:
			# 動けない向き：短い×
			var q := _wpt(c + Vector2(PuzzleState.DIRS[(d + 2) % 4 if e.get("mirror", false) else d]) * 6.0, h + 0.3)
			draw_line(q + Vector2(-1.5, -1.5), q + Vector2(1.5, 1.5), Color(0.9, 0.3, 0.3, 0.8), 1.0)
			draw_line(q + Vector2(-1.5, 1.5), q + Vector2(1.5, -1.5), Color(0.9, 0.3, 0.3, 0.8), 1.0)
			continue
		var th := float(st.floor_height(to, 0))
		var p0 := _wpt(c, h + 0.4)
		var p1 := _wpt(PuzzleBoard.world(to), th + 0.4)
		_arrow(p0.lerp(p1, 0.3), p1.lerp(p0, 0.15), Color(col.r, col.g, col.b, 0.9), 0.75)
		draw_colored_polygon(_cell_poly(to, th, 0.5), Color(col.r, col.g, col.b, 0.18))

## ボスの頭の上：残りの体力のハート。目を回している間は星が回る。
func _draw_boss_marks(st: PuzzleState, i: int) -> void:
	var e: Dictionary = st.enemies[i]
	var h := float(st.floor_height(e["cell"], e["layer"]))
	var lift := 5.6 if e["kind"] == "archer" else (4.6 if e["kind"] == "shadow" else 4.0)
	var base := _pt(e["cell"], h + lift)
	var n: int = e["max_hp"]
	for k in n:
		var p := base + Vector2((k - (n - 1) * 0.5) * 6.0, 0)
		var full: bool = k < e["hp"]
		var col := Color(0.95, 0.2, 0.25) if full else Color(0.25, 0.2, 0.25)
		draw_circle(p + Vector2(-1.1, -0.6), 1.6, Color(0.05, 0.03, 0.05))
		draw_circle(p + Vector2(1.1, -0.6), 1.6, Color(0.05, 0.03, 0.05))
		draw_colored_polygon(PackedVector2Array([p + Vector2(-2.6, -0.2), p + Vector2(2.6, -0.2), p + Vector2(0, 2.8)]), Color(0.05, 0.03, 0.05))
		draw_circle(p + Vector2(-1.1, -0.6), 1.1, col)
		draw_circle(p + Vector2(1.1, -0.6), 1.1, col)
		draw_colored_polygon(PackedVector2Array([p + Vector2(-2.1, -0.3), p + Vector2(2.1, -0.3), p + Vector2(0, 2.1)]), col)
	if e.get("stun", 0) > 0:
		var c := _pt(e["cell"], h + lift - 1.4)
		var t := Time.get_ticks_msec() / 1000.0
		for k in 3:
			var a := t * 3.0 + k * TAU / 3.0
			var p := c + Vector2(cos(a) * 7.0, sin(a) * 2.5)
			draw_circle(p, 1.5, Color(1.0, 0.9, 0.3))

## 射手：撃つ向きの線。回る見張りはこれからの向きも（撃つまでのターンは頭の上の丸 _draw_archer_timer）。
func _draw_archer_plan(st: PuzzleState, i: int) -> void:
	var e: Dictionary = st.enemies[i]
	var col := enemy_color(i)
	_draw_shot_line(st, i, Color(1, 0.6, 0.4, 0.8), false)
	var plan := st.preview(i, PREVIEW_TURNS)
	var h := float(st.floor_height(e["cell"], e["layer"]))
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
