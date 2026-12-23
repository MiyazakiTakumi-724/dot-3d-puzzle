class_name Terrain
extends RefCounted
## 文字の地図から高さマップを作り、地形を輪切りの絵で並べる。ステージ同士で共有する。
##
## 1層の地図（parse、試作1）：数字＝高さ、# ＝レンガの壁、R ＝岩、T ＝木、~ ＝水、= ＝橋、_ ＝奈落、
## C ＝チェックポイント、D ＝扉（門）、G ＝ゴール（R・T・=・C・D・G は高さ0）。
## 2層の地図（parse_layers、箱庭）：高さの層は . ＝島の外、数字＝高さ。物の層は . ＝なし、T ＝丸い木、
## P ＝とがった木、B ＝茂み、R ＝岩、F ＝花、~ ＝水、= ＝橋、_ ＝奈落、C/D/G。物はそのマスの高さに置く。
## 木・茂み・岩は壁と同じく移動も弾も止める。水は入れないが弾は通る。花は飾りで歩ける。
## 全体の地図（2026-11-25）で足したもの：g ＝背の高い草（歩ける。キャラの足元が隠れる）、s ＝石畳（歩ける）、
## L ＝溶岩（水と同じく入れない）、W ＝崩れた石の壁、I ＝石の柱、H ＝家（つながったマスで1軒）、O ＝井戸、
## M ＝商人、K ＝ボスの像、Q ＝弓の的、X ＝ひびの入った岩、Y ＝茨、V ＝つた（商人から下はステージ側が小物を置く。
## X・Y・V は Gimmick が通れなくする）。2026-11-26：E ＝鉄格子、N ＝もろい壁、U ＝押し板（歩ける）、J ＝レバー、Z ＝魔法の水晶。
## 2026-11-26（4回目の直し、霧の谷）：k ＝枯れ木（通れない）。
## 地面の色は、deco["theme"]（エリアの地方：grass・mountain・lava・castle・tower・town・mist）と高さで決まる。
##
## 描き方：各マスを「柱」として描く。柱の上は地面の面、下は隣の一番低い床まで（column_bottom）。
## 隣が低くないマスは上の面だけになるので、描く枚数が少なくて済む。島のふちの柱は0より下へ伸びて、
## 浮いた島の断面（土と岩）になる。水の柱の側面は滝として描く。

const WALL_COLOR := Color("8a8f99")
## 草の上面の色（高さ0〜5）。高い所ほど少し明るい。
const GRASS_COLORS := [Color("6fb944"), Color("7cc24c"), Color("88ca55"), Color("95d161"), Color("a3d86c"), Color("b0de78")]
const DIRT_COLORS := [Color("a0703f"), Color("8f6136")]
const DEEP_COLORS := [Color("7a5236"), Color("6a4630"), Color("5a3c2c")]
const STONE_COLOR := Color("85807a")
const WATER_COLOR := Color("4fc3c9")
const FALL_COLORS := [Color("5fcbd6"), Color("8fe0ea"), Color("4ab4cf"), Color("d4f4f6"), Color("6fd2dc")]
const FOAM_COLOR := Color("dff7f7")
const LAVA_COLOR := Color("e2541f")
const LAVA_GLOW := Color("ffc24a")
const LAVA_FALL_COLORS := [Color("d9471c"), Color("ff7a2e"), Color("b8381a"), Color("ffb347")]
## 背景（島の外）のグラデーション
const SKY_TOP := Color("1f2438")
const SKY_BOTTOM := Color("0b0d16")
const SEA_COLOR := SKY_BOTTOM  ## 互換用（背景の色）

## 島のふちの断面の深さ（段）。マスごとに FOUNDATION_MIN〜+2 の間で変える。
const FOUNDATION_MIN := 3
## 島のふちから落ちる滝は、断面よりさらにこの段数だけ下まで描く
const FALL_EXTRA_LEVELS := 3
## 水面は地面より少し低い（px）
const WATER_DROP_PX := 2

## 1層の地図を map に書き込み、チェックポイント・ゴール・扉の場所を返す。見つからないものは入れない（doors は常に入る）。
static func parse(layout: Array, map: HeightMap) -> Dictionary:
	var info := {"doors": [], "deco": {}}
	for y in layout.size():
		for x in layout[y].length():
			var cell := Vector2i(x, y)
			var ch: String = layout[y][x]
			if ch == "#":
				map.set_wall(cell, true)
			elif ch.is_valid_int():
				map.set_height(cell, int(ch))
			else:
				_put_object(ch, cell, map, info)
	return info

## 2層の地図（高さの層と物の層）を map に書き込む。返すものは parse と同じ。
static func parse_layers(heights: Array, objects: Array, map: HeightMap) -> Dictionary:
	var info := {"doors": [], "deco": {}}
	for y in heights.size():
		for x in heights[y].length():
			var cell := Vector2i(x, y)
			var hc: String = heights[y][x]
			if hc == ".":
				map.set_void(cell, true)
				continue
			if not hc.is_valid_int():
				push_error("高さの層に知らない記号 '%s' がある：%s" % [hc, cell])
			map.set_height(cell, int(hc))
			var oc: String = objects[y][x] if y < objects.size() and x < objects[y].length() else "."
			_put_object(oc, cell, map, info)
	return info

static func _put_object(ch: String, cell: Vector2i, map: HeightMap, info: Dictionary) -> void:
	match ch:
		"R":
			map.set_wall(cell, true)
			info["deco"][cell] = "rock"
		"T":
			map.set_wall(cell, true)
			info["deco"][cell] = "tree"
		"P":
			map.set_wall(cell, true)
			info["deco"][cell] = "pine"
		"B":
			map.set_wall(cell, true)
			info["deco"][cell] = "bush"
		"k":
			map.set_wall(cell, true)
			info["deco"][cell] = "deadtree"
		"F":
			info["deco"][cell] = "flower"
		"~":
			map.set_water(cell, true)
		"=":
			info["deco"][cell] = "bridge"
		"_":
			map.set_pit(cell, true)
		"C":
			info["checkpoint"] = cell
		"G":
			info["goal"] = cell
		"D":
			map.set_blocker(cell, HeightMap.Blocker.DOOR)
			info["doors"].append(cell)
		"g":
			info["deco"][cell] = "tallgrass"
		"s":
			info["deco"][cell] = "paving"
		"L":
			map.set_water(cell, true)
			info["deco"][cell] = "lava"
		"W":
			map.set_wall(cell, true)
			info["deco"][cell] = "stonewall"
		"I":
			map.set_wall(cell, true)
			info["deco"][cell] = "column"
		"H":
			map.set_wall(cell, true)
			info["deco"][cell] = "house"
		"O":
			map.set_wall(cell, true)
			info["deco"][cell] = "well"
		"M", "K", "Q":
			# 商人・ボスの像・的は、ステージ側が小物として置く。下は地面だけ描く
			map.set_wall(cell, true)
			info["deco"][cell] = "npc"
			var list: String = {"M": "merchants", "K": "statues", "Q": "targets"}[ch]
			if not info.has(list):
				info[list] = []
			info[list].append(cell)
		"X", "Y", "V", "E", "N", "U":
			pass  # 仕掛け（Gimmick）。下は地面で、ふさぐのはステージ側（E 鉄格子・N もろい壁・U 押し板は 2026-11-26）
		"J", "Z":
			# レバー・魔法の水晶（2026-11-26）。ステージ側が小物として置く。下は地面だけ描く
			map.set_wall(cell, true)
			info["deco"][cell] = "npc"

## 島のふちの断面の深さ（段）。マスごとに決まっている。
static func foundation_levels(cell: Vector2i) -> int:
	return FOUNDATION_MIN + variant(cell + Vector2i(7, 3), 3)

## 柱の下の端（段）。隣（斜めも）の床の一番低い所まで描く。隣が島の外なら断面として0より下へ伸ばす。
## 水と橋のマスは水面が低いので、その隣は1段下まで描く（岸が見える）。奈落の隣は裂け目の底まで。
static func column_bottom(map: HeightMap, cell: Vector2i, deco: Dictionary = {}) -> int:
	var h := map.get_height(cell)
	var wet := _is_wet(map, cell, deco)
	var bottom := h - 1 if wet else h
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if dx == 0 and dy == 0:
				continue
			var n: Vector2i = cell + Vector2i(dx, dy)
			var f: int
			if map.is_void(n):
				f = -foundation_levels(cell) - (FALL_EXTRA_LEVELS if wet else 0)
			elif map.is_pit(n):
				f = -foundation_levels(n)
			elif _is_wet(map, n, deco):
				f = map.get_height(n) - 1
			else:
				f = map.get_height(n)
			bottom = mini(bottom, f)
	return bottom

static func _is_wet(map: HeightMap, cell: Vector2i, deco: Dictionary) -> bool:
	return map.is_water(cell) or deco.get(cell, "") == "bridge"

## 地形を並べる。deco は parse が返す info["deco"]（木・岩・花・橋などの場所）。
## 墓石や扉のマスには、その下の地面を置く（墓石・扉の絵はステージ側で上に置く）。
## 作ったモデルはステージをまたいで使い回す（輪切りの画像を作るのが重いため）
static var _models := {}

## 木・岩・茂み（歩けないマスの上の物）の draw_bias。同じ奥行きなら、キャラや鉄球より後に描く。
const DECO_BIAS := 5

static func build(map: HeightMap, camera: StackCamera, parent: Node2D, deco: Dictionary = {}) -> void:
	# 地面に落ちる木や崖の影（2026-11-26）。エリアの地面の柱で1つの材質を使う
	var shade := ShadowMap.material(map, deco)
	shade.set_shader_parameter("detail_level", float(deco.get("detail_level", 1.0)))
	for y in map.size.y:
		for x in map.size.x:
			var cell := Vector2i(x, y)
			var keys := _cell_keys(map, cell, deco)
			if keys.is_empty():
				continue
			var h := map.get_height(cell)
			var bottom := 0 if keys[0] == "wall" else column_bottom(map, cell, deco)
			var is_column := keys[0].begins_with("ground/") or keys[0].begins_with("water/") or keys[0].begins_with("lava/")
			var s := _place(parent, camera, cell, bottom, -2 if is_column else 0, _cached(keys[0]))
			var ground := keys[0].begins_with("ground/")
			if is_column:
				# 上の面の模様と影（ShadowMap・shadow.gdshader）。水と溶岩の面は WATER_DROP_PX 低い
				s.material = shade
				s.shade_on = true
				s.shade_cell = cell
				s.shade_height = h
				s.shade_layer = (h - bottom) * StackSprite.LEVEL_PX - (0 if ground else WATER_DROP_PX)
			if ground:
				# 段のふちの明るい線は、モデルを増やさずにスプライトが上の面に描く
				s.rim_sides = lower_sides(map, cell)
				s.rim_layer = (h - bottom) * StackSprite.LEVEL_PX
				s.rim_color = top_color(h, surface_at(map, deco, cell)).lightened(0.38)
				add_tufts(s, map, deco, cell)
			if keys.size() > 1:
				_place(parent, camera, cell, h, DECO_BIAS, _cached(keys[1]))

## 草の葉の線の色の目印（shadow.gdshader）：根もと（ゆれない）と先（風でゆれる）
const TUFT_BASE_A := 0.70
const TUFT_TIP_A := 0.75
const REED_BASE := Color("3f5a22")
const REED_TIP := Color("93a04a")
const CATTAIL := Color("6b3a22")
const WILD_PETALS := [Color("fbf6ea"), Color("ffd84a"), Color("ff8fb3"), Color("e8473c"), Color("b9a6ff")]

## 草の葉・水辺の葦・野の花を、地面の柱の上の面に立てる（2026-11-26 の4回目の直し。添付の映像の草むらのように）。
## 線で描き、shadow.gdshader が先を風でゆらす。物のあるマス・道・草でない地面には立てない。マスごとに毎回同じ。
static func add_tufts(s: StackSprite, map: HeightMap, deco: Dictionary, cell: Vector2i) -> void:
	var kind: String = deco.get(cell, "")
	if (kind != "" and kind != "flower") or map.is_wall(cell):
		return
	var surf := surface_at(map, deco, cell)
	if surf != "grass" and surf != "alpine" and surf != "moss":
		return
	var paths: Dictionary = deco.get("paths", {})
	if paths.has(cell):
		return
	var h := map.get_height(cell)
	var g := top_color(h, surf)
	var rng := RandomNumberGenerator.new()
	rng.seed = absi((cell.x * 73856093) ^ (cell.y * 19349663)) + 11
	var t := _Tufts.new()
	t.top = Vector2(0, -s.shade_layer)
	for d in [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]:
		var n: Vector2i = cell + d
		if not map.is_water(n) or map.get_height(n) > h:
			continue
		for k in 3:
			var side := Vector2(-d.y, d.x) * rng.randf_range(-6.0, 6.0)
			var base := Vector2(d) * rng.randf_range(4.0, 6.5) + side
			t.clump(base, 4, rng.randf_range(3.2, 5.4), REED_BASE, REED_TIP, rng, 0.45)
	var clumps := rng.randi_range(2, 4) if surf == "grass" else (rng.randi_range(1, 3) if surf == "moss" else rng.randi_range(1, 2))
	for k in clumps:
		t.clump(Vector2(rng.randf_range(-6.0, 6.0), rng.randf_range(-6.0, 6.0)), 3, rng.randf_range(1.6, 2.8),
			g.darkened(0.4), g.lightened(0.18), rng, 0.0)
	if surf == "grass" and rng.randf() < 0.26:
		for k in rng.randi_range(1, 2):
			var base := Vector2(rng.randf_range(-6.0, 6.0), rng.randf_range(-6.0, 6.0))
			var l := rng.randf_range(1.5, 2.6)
			var lean := rng.randf_range(-0.4, 0.4)
			var petal: Color = WILD_PETALS[rng.randi() % WILD_PETALS.size()]
			t.blade(base, Vector2.ZERO, Vector2(lean, -l), g.darkened(0.45), g.darkened(0.2))
			t.blade(base, Vector2(lean, -l), Vector2(lean, -l - 0.6), petal, petal, true)
	s.tuft_mesh = t.mesh()

## 草の葉の線を集めて、1つの線の形（ArrayMesh）にする。
class _Tufts:
	var top := Vector2.ZERO
	var verts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()

	## 根もと base から立つ blades 本の草の葉。cattail の割合で、真ん中の葉の先に穂（がま）を付ける。
	func clump(base: Vector2, blades: int, length: float, cb: Color, ct: Color, rng: RandomNumberGenerator, cattail: float) -> void:
		for b in blades:
			var x := (b - (blades - 1) * 0.5) * 0.5
			var l := length * rng.randf_range(0.7, 1.1)
			var lean := rng.randf_range(-0.6, 0.6) + x * 0.6
			blade(base + Vector2(x, 0), Vector2.ZERO, Vector2(lean, -l), cb, ct)
			if b == blades / 2 and rng.randf() < cattail:
				blade(base + Vector2(x, 0), Vector2(lean, -l + 0.6), Vector2(lean, -l - 1.2), CATTAIL, CATTAIL, true)

	## 線を1本足す（from・to は根もとからの画面のずれ）。both_tip なら両方の点を風でゆらす（花びら・穂）。
	func blade(base: Vector2, from: Vector2, to: Vector2, cb: Color, ct: Color, both_tip := false) -> void:
		verts.append(base)
		verts.append(base)
		uvs.append(from + top)
		uvs.append(to + top)
		cols.append(Color(cb.r, cb.g, cb.b, TUFT_TIP_A if both_tip else TUFT_BASE_A))
		cols.append(Color(ct.r, ct.g, ct.b, TUFT_TIP_A))

	func mesh() -> ArrayMesh:
		if verts.is_empty():
			return null
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_COLOR] = cols
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
		return m

## そのマスに置くモデルの名前（地面と、木などの物）。描かないマスは空。
static func _cell_keys(map: HeightMap, cell: Vector2i, deco: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if map.is_void(cell) or map.is_pit(cell):
		return out  # 島の外と奈落は描かない（奈落は、隣の柱の断面が裂け目の壁になる）
	var kind: String = deco.get(cell, "")
	var h := map.get_height(cell)
	var v := variant(cell, 3)
	var bottom := column_bottom(map, cell, deco)
	if map.is_wall(cell) and map.get_blocker(cell) == HeightMap.Blocker.NONE and kind == "":
		out.append("wall")
	elif kind == "lava":
		out.append("lava/%d/%d/%d/%d" % [h, h - bottom, v, int(_next_to_void(map, cell))])
	elif map.is_water(cell):
		out.append("water/%d/%d/%d/%d/%d" % [h, h - bottom, v, int(_has_higher_water(map, cell)), int(_next_to_void(map, cell))])
	elif kind == "bridge":
		var across_ns: bool = map.is_water(cell + Vector2i.UP) or map.is_water(cell + Vector2i.DOWN) \
			or deco.get(cell + Vector2i.UP, "") == "bridge" or deco.get(cell + Vector2i.DOWN, "") == "bridge"
		if map.is_water(cell + Vector2i.LEFT) or map.is_water(cell + Vector2i.RIGHT):
			across_ns = false
		out.append("bridge/%d/%d/%d" % [h, h - bottom, int(across_ns)])
	else:
		var surf := surface_at(map, deco, cell)
		out.append("ground/%d/%d/%d/%d/%d/%s" % [h, h - bottom, v, int(kind == "flower"), bottom, surf])
	if kind in ["rock", "tree", "pine", "bush", "tallgrass", "stonewall", "column", "well", "deadtree"]:
		out.append("%s/%d" % [kind, v])
	elif kind == "house":
		out.append("house/%s" % _house_shape(deco, cell))
	return out

## 地面の上の面の種類。地方（theme）と高さと、石畳の印（paving）で決まる。
## grass 草、alpine 山の草（黄色がかる）、snow 雪、ash 溶岩の地方の黒い土、stone 石畳、moss 霧の谷の暗い苔。
static func surface(theme: String, h: int, kind: String = "") -> String:
	if kind == "paving" or kind == "cooled" or theme == "tower":
		return "stone"
	match theme:
		"hill":
			return "alpine" if h >= 3 else "grass"
		"mountain":
			return "snow" if h >= 6 else "alpine"
		"lava":
			return "ash"
		"mist":
			return "moss"
	return "grass"

## そのマスの上の面の模様の名前（ShadowMap.SURFACE_IDS）。水 water・溶岩 lava。描かないマス・壁・橋は ""。
static func surface_at(map: HeightMap, deco: Dictionary, cell: Vector2i) -> String:
	if map.is_void(cell) or map.is_pit(cell):
		return ""
	var kind: String = deco.get(cell, "")
	if kind == "lava":
		return "lava"
	if map.is_water(cell):
		return "water"
	if kind == "bridge":
		return ""
	if map.is_wall(cell) and map.get_blocker(cell) == HeightMap.Blocker.NONE and kind == "":
		return ""
	var surf := surface(deco.get("theme", "grass"), map.get_height(cell), kind)
	if kind in ["", "npc"] and surf != "stone" and _paved_around(deco, cell):
		surf = "stone"  # 石畳の広場の中のたき火・商人の下も石畳
	return surf

static func _paved_around(deco: Dictionary, cell: Vector2i) -> bool:
	var n := 0
	for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if deco.get(cell + d, "") == "paving":
			n += 1
	return n >= 3

## 家のマスの形。"東西のふち/北のふちまでのマス/南のふちまでのマス"（屋根は東西に棟が通る切妻）。
static func _house_shape(deco: Dictionary, cell: Vector2i) -> String:
	var ew := 0
	if deco.get(cell + Vector2i.LEFT, "") != "house":
		ew |= 1
	if deco.get(cell + Vector2i.RIGHT, "") != "house":
		ew |= 2
	if ew == 0:  # 真ん中の列だけが戸（HomeArea の door と同じ）。ほかは窓（4）
		var left := 1
		while deco.get(cell + Vector2i(-left - 1, 0), "") == "house":
			left += 1
		var right := 1
		while deco.get(cell + Vector2i(right + 1, 0), "") == "house":
			right += 1
		if left != (left + right + 1) / 2:
			ew = 4
	var dn := 0
	while deco.get(cell + Vector2i(0, -dn - 1), "") == "house":
		dn += 1
	var ds := 0
	while deco.get(cell + Vector2i(0, ds + 1), "") == "house":
		ds += 1
	return "%d/%d/%d" % [ew, dn, ds]

## その地図を描くのに要るモデルの名前（重なりなし）。
static func model_keys(map: HeightMap, deco: Dictionary) -> Array[String]:
	var seen := {}
	for y in map.size.y:
		for x in map.size.x:
			for k in _cell_keys(map, Vector2i(x, y), deco):
				seen[k] = true
	var out: Array[String] = []
	out.assign(seen.keys())
	return out

static func is_cached(key: String) -> bool:
	return _models.has(key)

## keys のモデルを、budget_ms ミリ秒まで前もって作っておく。作り終えた名前は keys から取り除く。
## エリアに初めて入るときに待たせないよう、遊んでいる間に少しずつ呼ぶ。
static func warm(keys: Array[String], budget_ms: float) -> void:
	var start := Time.get_ticks_usec()
	while not keys.is_empty() and (Time.get_ticks_usec() - start) < budget_ms * 1000.0:
		_cached(keys.pop_back()).atlas()

## 暗いグラデーションの背景を一番奥に置く（島が浮いて見えるように）。
static func add_background(parent: Node) -> void:
	var layer := CanvasLayer.new()
	layer.layer = -10
	var rect := TextureRect.new()
	var tex := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, SKY_TOP)
	g.set_color(1, SKY_BOTTOM)
	tex.gradient = g
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	tex.width = 4
	tex.height = 64
	rect.texture = tex
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE  # クリックやドラッグを横取りしない
	rect.position = Vector2.ZERO
	rect.size = Vector2(320, 180)
	layer.add_child(rect)
	parent.add_child(layer)
	RenderingServer.set_default_clear_color(SKY_BOTTOM)

## マスごとに決まった 0〜n-1 の値。見た目にばらつきを出すのに使う（毎回同じになる）。
static func variant(cell: Vector2i, n: int) -> int:
	return absi((cell.x * 73856093) ^ (cell.y * 19349663)) % n

static func _has_higher_water(map: HeightMap, cell: Vector2i) -> bool:
	for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if map.is_water(cell + d) and map.get_height(cell + d) > map.get_height(cell):
			return true
	return false

static func _next_to_void(map: HeightMap, cell: Vector2i) -> bool:
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if map.is_void(cell + Vector2i(dx, dy)):
				return true
	return false

static func _place(parent: Node2D, camera: StackCamera, cell: Vector2i, h: int, bias: int, m: VoxelModel) -> StackSprite:
	var s := StackSprite.new()
	s.camera = camera
	s.world_pos = HeightMap.cell_center(cell)
	s.base_height = h
	s.draw_bias = bias
	s.voxel_scale = 1.0 / FINE
	s.layer_px = 1.0
	s.set_model(m)
	parent.add_child(s)
	return s

static func _cached(key: String) -> VoxelModel:
	if not _models.has(key):
		_models[key] = _make(key)
	return _models[key]

static func _make(key: String) -> VoxelModel:
	var p := key.split("/")
	match p[0]:
		"wall":
			return wall_model()
		"water":
			return water_model(int(p[1]), int(p[2]), int(p[3]), p[4] == "1", p[5] == "1")
		"bridge":
			return bridge_model(int(p[1]), int(p[2]), p[3] == "1")
		"ground":
			return ground_model(int(p[1]), int(p[2]), int(p[3]), p[4] == "1", int(p[5]), p[6] if p.size() > 6 else "grass")
		"lava":
			return water_model(int(p[1]), int(p[2]), int(p[3]), false, p[4] == "1", true)
		"tallgrass":
			return tallgrass_model(int(p[1]))
		"stonewall":
			return stonewall_model(int(p[1]))
		"column":
			return column_model(int(p[1]))
		"well":
			return well_model()
		"house":
			return house_model(int(p[1]), int(p[2]), int(p[3]))
		"rock":
			return rock_model(int(p[1]))
		"tree":
			return tree_model(int(p[1]))
		"deadtree":
			return deadtree_model(int(p[1]))
		"pine":
			return pine_model(int(p[1]))
		"bush":
			return bush_model(int(p[1]))
	push_error("unknown terrain model: " + key)
	return VoxelModel.new()

## 位置から決まる、ばらつき用の値（0〜n-1）
static func _hash3(x: int, y: int, z: int, n: int) -> int:
	return absi((x * 92837111) ^ (y * 689287499) ^ (z * 283923481)) % n

## 上の面の色。高い所ほど少し明るくする（0〜8段）。
static func top_color(h: int, surf: String = "grass") -> Color:
	var t := clampf(h / 8.0, 0.0, 1.0)
	match surf:
		"alpine":
			return Color("7d9a4a").lerp(Color("c9d08e"), t)
		"snow":
			return Color("dfe8f0").lerp(Color("f6f9fc"), t)
		"ash":
			return Color("4a3f3c").lerp(Color("807068"), t)
		"stone":
			return Color("9a958c").lerp(Color("cfc9bd"), t)
		"moss":
			return Color("3f5f4a").lerp(Color("8aa48a"), t)  # 霧の谷：青みのある暗い苔
	return Color("5aa23a").lerp(Color("c4e48a"), t)

## 隣が低い辺のビット（1＝北、2＝東、4＝南、8＝西）。マップの外・島の外・奈落も低いとみなす。
static func lower_sides(map: HeightMap, cell: Vector2i) -> int:
	var h := map.get_height(cell)
	var bits := 0
	var dirs := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]
	for i in 4:
		var n: Vector2i = cell + dirs[i]
		if not map.in_bounds(n) or map.is_void(n) or map.is_pit(n) or map.get_height(n) < h:
			bits |= 1 << i
	return bits

## 地形の細かさ。1マスを 32×32 の輪切りで描き、ボクセル1つを本当の画面の1pxにする（主人公や小物と同じ細かさ）。
## 輪切りの間はゲームの座標の1pxのまま（描く枚数を増やさない）。側面は外側の2つの輪が見えるので、
## 外側（d=0）を下半分、内側（d=1）を上半分として塗ると、正面から見た崖も本当の画面の1pxで描ける。
const FINE := 2
const TEX := 16 * FINE
## 側面の向き（0 北・1 東・2 南・3 西）ごとの影の濃さ（VoxelShade.SHADOW へ寄せる割合）。
## 光は南西の上から来る（主人公や小物の影と同じ向き）
const SIDE_SHADE := [0.36, 0.28, 0.1, 0.18]
## 上の面に、ほんの少し光の色を足す
const TOP_LIGHT := 0.06

## 外側の2つの輪の上の点（x, y, 輪の深さ d, 向き face, 辺に沿った位置 along）。正方形 [lo, hi) のふち。
static func _ring(lo: int, hi: int) -> Array:
	var out := []
	for d in 2:
		var a := lo + d
		var b := hi - 1 - d
		for t in range(a, b + 1):
			out.append([t, b, d, 2, t])  # 南
			out.append([t, a, d, 0, t])  # 北
		for t in range(a + 1, b):
			out.append([a, t, d, 3, t])  # 西
			out.append([b, t, d, 1, t])  # 東
	return out

static var _rings := {}

static func _ring_cached(lo: int, hi: int) -> Array:
	var k := lo * 1000 + hi
	if not _rings.has(k):
		_rings[k] = _ring(lo, hi)
	return _rings[k]

## 側面の色に向きの影を付ける。
static func _side(c: Color, face: int) -> Color:
	return c.lerp(VoxelShade.SHADOW, SIDE_SHADE[face])

## 地面の柱。depth は柱の高さ（段）、bottom は柱の下の端の段（土の縞を隣とそろえるのに使う）。
## 上の面は草（マスごとに色を少しずらし、草の葉と草むらか花を足す）。側面は上から草のふち→土の縞→
## 0より下は暗い土と岩。島のふちの柱は、下の端が少しすぼまってでこぼこになる。
## 側面は1段ごとに暗い線を入れて、何段ぶんの崖かを数えられるようにする。
## 段のふちの明るい線はモデルには入れず、StackSprite.rim_sides で描く。
static func ground_model(h: int, depth: int, v: int = 0, flowers: bool = false, bottom: int = 0, surf: String = "grass") -> VoxelModel:
	var layers := depth * StackSprite.LEVEL_PX + 1
	var grass: Color = top_color(h, surf)
	grass = [grass, grass.lightened(0.012), grass.darkened(0.012)][v] as Color  # 模様は shadow.gdshader がワールドに続けて描く
	var base_px := bottom * StackSprite.LEVEL_PX
	var images: Array[Image] = []
	for z in layers:
		var abs_px := base_px + z  # 0 が高さ0の地面
		var from_top := layers - 1 - z
		var img := Image.create(TEX, TEX, false, Image.FORMAT_RGBA8)
		if from_top == 0:
			if surf == "stone":
				_stone_top(img, grass, v, h)
			elif surf == "snow" or surf == "ash":
				_plain_top(img, grass, v, h, surf)
			else:
				_grass_top(img, grass, v, h)
		else:
			# 島の下の端は、すぼめてでこぼこにする
			var inset := 0
			if bottom < 0 and z < 10:
				inset = ((10 - z) / 3 + (1 if (v + z) % 4 == 0 else 0)) * FINE
			img.fill_rect(Rect2i(inset, inset, TEX - 2 * inset, TEX - 2 * inset), _side(_cliff_color(grass, abs_px * FINE + 1, from_top * FINE - 1, 0, 2, v, surf), 2))
			for r in _ring_cached(inset, TEX - inset):
				var vf: int = abs_px * FINE + r[2]
				var c := _cliff_color(grass, vf, from_top * FINE - r[2], r[4] + r[3] * 37, r[3], v, surf)
				img.set_pixel(r[0], r[1], _side(c, r[3]))
		images.append(img)
	# 花のマスは、上の面の上に花を立てる（2枚）。草むらは線で描く（add_tufts、風でゆれる）
	if flowers and surf != "snow" and surf != "ash" and surf != "stone":
		var tuft_a := Image.create(TEX, TEX, false, Image.FORMAT_RGBA8)
		var tuft_b := Image.create(TEX, TEX, false, Image.FORMAT_RGBA8)
		var petals := [Color("f6f1e4"), Color("ffd84a"), Color("ff8fb3"), Color("b9a6ff")]
		for i in 7:
			var px := (3 + i * 9 + v * 7) % 27 + 2
			var py := (5 + i * 13 + v * 5) % 27 + 2
			var pc: Color = petals[(i + v) % petals.size()]
			tuft_a.set_pixel(px, py, grass.darkened(0.25))
			for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				tuft_b.set_pixel(px + d.x, py + d.y, pc if d != Vector2i.ZERO else Color("ffe27a"))
		images.append(tuft_a)
		images.append(tuft_b)
	return VoxelModel.from_images(images)

## 上の面の草。模様（まだら・草の葉）は shadow.gdshader がワールドに続けて描くので、ここは色と小さな石だけ。
static func _grass_top(img: Image, grass: Color, v: int, _h: int) -> void:
	img.fill(grass)
	if v == 1:
		img.set_pixel(9, 21, STONE_COLOR.lightened(0.2))
		img.set_pixel(10, 21, STONE_COLOR)

## 崖の側面の1点の色。vf は高さ（本当の画面のpx、0 が高さ0の地面）、from_top は上の面からの深さ（同じ単位）、
## along は辺に沿った位置（ばらつき用）。
static func _cliff_color(grass: Color, vf: int, from_top: int, along: int, face: int, v: int, surf: String = "grass") -> Color:
	var c: Color
	if from_top <= 3 or (from_top <= 6 and _hash3(along, v, face, 3) != 0 and surf != "stone"):
		c = grass.darkened(0.05 * from_top)  # 崖のふちに草（雪）が少し垂れる
	elif vf >= 0 and surf != "grass" and surf != "moss":
		c = _rock_side(surf, vf, from_top, along, face)
	elif vf >= 0:
		c = DIRT_COLORS[(vf / 6) % 2]
		c = c.darkened(clampf(from_top * 0.003, 0.0, 0.2))  # 下ほど少し暗く
		if _hash3(along / 2, vf / 2, face, 19) == 0:
			c = STONE_COLOR
		elif _hash3(along, vf / 9, face, 29) == 0:
			c = Color("6e4a2c")  # 根や割れ目
	elif surf == "stone":
		c = _rock_side("stone", vf + 4096, from_top, along, face).darkened(clampf(-vf / 96.0, 0.0, 0.35))
	else:
		var deep := clampi(-vf / 24, 0, DEEP_COLORS.size() - 1)
		c = DEEP_COLORS[deep]
		if _hash3(along / 2, vf / 3, face, 7) == 0:
			c = STONE_COLOR.darkened(0.1 * deep)
	if from_top > 6 and vf > 0 and vf % (StackSprite.LEVEL_PX * FINE) == 0:
		c = c.darkened(0.2)  # 1段ごとの線
	return c

## 草地でない地面の崖の側面（山は灰色の岩、溶岩の地方は黒い岩、石畳は積んだ石）。
static func _rock_side(surf: String, vf: int, from_top: int, along: int, face: int) -> Color:
	var c: Color
	match surf:
		"ash":
			c = Color("3a3236") if (vf / 5) % 2 == 0 else Color("443a3c")
			if _hash3(along / 2, vf / 2, face, 23) == 0:
				c = Color("c2492b")  # 赤く光る割れ目
		"moss":
			c = Color("4a4e52") if (vf / 6) % 2 == 0 else Color("43474c")
			if _hash3(along / 2, vf / 3, face, 11) == 0:
				c = Color("4f6a52")  # 岩に生えた苔
		"stone":
			var row := vf / 8
			var brick := (along + (row % 2) * 8) % 16 == 0 or vf % 8 == 0
			c = Color("8f8a80").darkened(0.18) if brick else Color("8f8a80")
		_:
			c = Color("8d8f94") if (vf / 6) % 2 == 0 else Color("7f828a")
			if _hash3(along / 2, vf / 3, face, 13) == 0:
				c = Color("6a6c73")
	return c.darkened(clampf(from_top * 0.003, 0.0, 0.2))

## 雪や黒い土の上の面。模様は shadow.gdshader が描く。
static func _plain_top(img: Image, base: Color, _v: int, _h: int, _surf: String) -> void:
	img.fill(base)

## 石畳の上の面。石の形とふちの光は shadow.gdshader がマスごとに描く（大きさの違う石）。
static func _stone_top(img: Image, base: Color, _v: int, _h: int) -> void:
	img.fill(base)

## 水の柱。上の面は水面（地面より WATER_DROP_PX 低い）、側面は滝（縦の筋）。
## foam：上の段から滝が落ちてくる所なので、水面に白い泡を出す。
## falls_off：島のふちから落ちる滝なので、下の方ほど薄くする。
static func water_model(_h: int, depth: int, v: int, foam: bool = false, falls_off: bool = false, lava: bool = false) -> VoxelModel:
	var layers := depth * StackSprite.LEVEL_PX - WATER_DROP_PX + 1
	var images: Array[Image] = []
	var surface_c := LAVA_COLOR if lava else WATER_COLOR
	var falls: Array = LAVA_FALL_COLORS if lava else FALL_COLORS
	for z in layers:
		var img := Image.create(TEX, TEX, false, Image.FORMAT_RGBA8)
		if lava and z == layers - 1:
			img.fill(surface_c)
			for y in TEX:
				for x in TEX:
					var k := _hash3(x / 3 + v * 5, y / 2, 2, 9)
					if k == 0:
						img.set_pixel(x, y, LAVA_GLOW)  # 明るい流れ
					elif k == 1:
						img.set_pixel(x, y, Color("8a2416"))  # 冷えて固まりかけた所
			images.append(img)
			continue
		if lava:
			var c0: Color = falls[0]
			if falls_off and z < 24:
				c0.a = 0.25 + 0.75 * float(z) / 24.0
			img.fill(c0)
			for r in _ring_cached(0, TEX):
				var c: Color = falls[_hash3(r[4] + r[3] * 37, v + z / 4, 0, falls.size())]
				c.a = c0.a
				img.set_pixel(r[0], r[1], c)
			images.append(img)
			continue
		if z == layers - 1:
			img.fill(WATER_COLOR)
			for y in TEX:
				for x in TEX:
					var k := _hash3(x / 3 + v * 5, y, 0, 37)
					if k == 0:
						# 水面のきらめき（横に短い光）
						img.set_pixel(x, y, WATER_COLOR.lightened(0.35))
						img.set_pixel(mini(x + 1, TEX - 1), y, WATER_COLOR.lightened(0.2))
					elif k == 1:
						img.set_pixel(x, y, WATER_COLOR.darkened(0.08))
					if foam and _hash3(x / 2, y / 2 + v, 1, 3) == 0:
						img.set_pixel(x, y, FOAM_COLOR)
		else:
			var fade := 1.0
			if falls_off and z < 24:
				fade = 0.25 + 0.75 * float(z) / 24.0
			var base := Color(FALL_COLORS[0], fade)
			if z < 3 and not falls_off:
				base = FOAM_COLOR  # 滝の下のしぶき
			img.fill(base)
			if not (z < 3 and not falls_off):
				for r in _ring_cached(0, TEX):
					var c: Color = FALL_COLORS[_hash3(r[4] + r[3] * 37, v, 0, FALL_COLORS.size())]
					if _hash3(r[4], z * FINE + r[2], r[3], 9) == 0:
						c = FOAM_COLOR  # 落ちる水のしぶき
					c.a = fade
					img.set_pixel(r[0], r[1], c)
		images.append(img)
	return VoxelModel.from_images(images)

## 橋：水の柱の上に板を渡す。across_ns なら北と南が水（東西に渡る）なので、手すりを北と南に付ける。
static func bridge_model(h: int, depth: int, across_ns: bool) -> VoxelModel:
	var water := water_model(h, depth, 0)
	var plank_z := depth * StackSprite.LEVEL_PX
	var images: Array[Image] = []
	for img in water.slices():
		images.append(img)
	while images.size() < plank_z + 3:
		images.append(Image.create(TEX, TEX, false, Image.FORMAT_RGBA8))
	var plank_img := images[plank_z]
	var rail := images[plank_z + 1]
	var post := images[plank_z + 2]
	for yy in TEX:
		for xx in TEX:
			var along := xx if across_ns else yy  # 板の継ぎ目は渡る向きと直角（板は渡る向きに並ぶ）
			var across := yy if across_ns else xx
			var plank := Color("a06a3a") if (along / 8) % 2 == 0 else Color("94603a")
			if along % 8 == 7:
				plank = Color("6e4526")
			elif (along % 8 == 1) and (across == 4 or across == 27):
				plank = Color("4a3020")  # くぎ
			elif _hash3(along / 8, across / 3, 5, 7) == 0:
				plank = plank.darkened(0.08)  # 木目
			plank_img.set_pixel(xx, yy, plank.lerp(VoxelShade.LIGHT, TOP_LIGHT))
			var edge := (across <= 1 or across >= TEX - 2)
			if edge:
				rail.set_pixel(xx, yy, Color("6e4526"))
				if along % 10 < 2:
					post.set_pixel(xx, yy, Color("5b3a22"))
	return VoxelModel.from_images(images)

## 岩：面取りした大小の岩を寄せた岩山。並べるとつながるように、真ん中の大きい岩はマスより少し大きい。
## v で形と高さを変える。根元に苔、ひびの筋。
static func rock_model(v: int) -> VoxelModel:
	var top_h: int = [16, 18, 21][v]  # パズルでは低い岩に（1つだけ立つので、高いと卵に見え、後ろの旗も隠れる。2026-12-24）
	var n := TEX + 6
	var g := VoxelGrid.new(Vector3i(n, n, top_h + 2))
	var c := Vector3(n / 2.0 - 0.5, n / 2.0 - 0.5, 0)
	var stone := Color("90949c")
	# 大きな角ばったかたまりを3つ、高さと向きを変えて寄せる（1つの玉だと卵に見える）
	var turn := v * 2.1 + 0.5
	for i in 3:
		var a := turn + i * TAU / 3.0
		var tall: float = [0.92, 0.66, 0.48][i]
		var at := Vector2.from_angle(a) * (5.5 + i * 1.5)
		g.box(c + Vector3(at.x, at.y, top_h * tall * 0.5 - 1.0), Vector3(9.5 - i * 0.6, 8.0 + i, top_h * tall * 0.5), stone.lightened([0.08, 0.0, 0.04][i]),
			Basis(Vector3(0, 0, 1), a * 1.7 + i) * Basis(Vector3(1, 0, 0), [0.10, -0.12, 0.09][i]), 3.0)
	for i in 6:  # まわりの岩（低い）
		var a := turn + 0.5 + i * TAU / 6.0
		var r := 5.6 + (i * 7 + v * 3) % 4
		g.rock(c + Vector3(cos(a) * 13.0, sin(a) * 13.0, 1.0 + (i % 3)), Vector3(r, r, 3.0 + (i % 2) * 1.6), stone.lightened(0.05 * (i % 3)).darkened(0.06), v * 7 + i)
	var side := Vector2.from_angle(turn + TAU / 3.0) * 7.0
	g.speckle(stone, stone.darkened(0.12), 9, 2, v)
	for i in 5:  # 根元と段の上の苔
		var a := turn + 0.9 + i * TAU / 5.0
		g.paint(c + Vector3(cos(a) * 16.0, sin(a) * 16.0, 0), Vector3(5.0, 5.0, 3.2), Color("5f8f45"))
	g.paint(c + Vector3(side.x, side.y, top_h * 0.66), Vector3(5.0, 4.0, 2.0), Color("6f9a4e"))
	return g.model()

## 葉の影：面の向き n と光から4段階。明るい所と暗い所に、ときどき1つだけ違う色を混ぜて葉の細かさを出す。
static func _leaf_shade(c: Color, n: Vector3, speck: int) -> Color:
	var k := n.normalized().dot(VoxelShade.LIGHT_DIR.normalized()) if n != Vector3.ZERO else 1.0
	if k > 0.6:
		return c.lerp(VoxelShade.LIGHT, 0.42 if speck == 0 else 0.26)
	elif k > 0.15:
		return c.lerp(VoxelShade.LIGHT, 0.14) if speck == 0 else c
	elif k > -0.3:
		return c.lerp(VoxelShade.SHADOW, 0.22)
	return c.lerp(VoxelShade.SHADOW, 0.42 if speck != 0 else 0.3)

## 玉（葉のかたまり）をいくつか重ねた葉を置く。clumps は [中心（ゲームの座標のpx。z は輪切りの番号）, 半径] の列。
## 見える面の向きは、その点がふちに一番近い玉から出す（玉ごとに光が当たり、葉のかたまりに見える）。
## berry があれば、明るい側にときどき実を付ける。
static func _clumps(m: VoxelModel, clumps: Array, leaf: Color, z0: int, berry := Color(0, 0, 0, 0)) -> void:
	# 全部の玉を囲む球の外は調べない（速くするため）
	var center: Vector3 = clumps[0][0]
	var reach := 0.0
	for cl in clumps:
		reach = maxf(reach, center.distance_to(cl[0]) + cl[1])
	for z in range(z0, m.size.z):
		for yy in m.size.y:
			for xx in m.size.x:
				var p := Vector3((xx + 0.5) / FINE, (yy + 0.5) / FINE, z + 0.5)
				if p.distance_to(center) > reach:
					continue
				var lim := 1.0 - 0.07 * _hash3(xx / 3, yy / 3, z / 2, 3)
				var best := -1.0
				var n := Vector3.ZERO
				for cl in clumps:
					var d: Vector3 = p - cl[0]
					var q: float = d.length() / cl[1]
					if q <= lim and q > best:
						best = q
						n = d
				if best < 0.0:
					continue
				var c := leaf.darkened(0.1) if z < z0 + 2 else leaf
				c = _leaf_shade(c, n, _hash3(xx, yy, z, 11))
				if berry.a > 0.0 and best > 0.75 and _hash3(xx / 2, yy / 2, z, 19) == 0:
					c = berry
				m.set_voxel(Vector3i(xx, yy, z), c)

## 幹（立てた円柱）。光の側は明るく、反対は暗い。
static func _trunk(m: VoxelModel, center: Vector2, r: float, z1: int, bark: Color) -> void:
	for z in z1:
		for yy in m.size.y:
			for xx in m.size.x:
				var d := Vector2((xx + 0.5) / FINE, (yy + 0.5) / FINE) - center
				if d.length() > r:
					continue
				var c := bark if (xx + z * 3) % 7 != 0 else bark.darkened(0.18)  # 木の皮のすじ
				m.set_voxel(Vector3i(xx, yy, z), VoxelShade.band(c, Vector3(d.x, d.y, 0.0), VoxelShade.LIGHT_DIR.normalized()))

## 丸い木：マスより少し大きい、こんもりした葉。大きなかたまりのまわりに小さなかたまりを重ね、すき間が暗く落ちる。
## v で色・高さ・かたまりの付き方を変える。根もとは地面に広がる。
static func tree_model(v: int) -> VoxelModel:
	var m := VoxelModel.new()
	m.size = Vector3i(40, 40, 34)
	var bark := Color("7a4a2a")
	_trunk(m, Vector2(10, 10), 2.0, 13, bark)
	for i in 4:  # 根
		var a := TAU * i / 4.0 + 0.5 + v
		VoxelDraw.rod(m, Vector3(20, 20, 3), Vector3(20 + cos(a) * 7.5, 20 + sin(a) * 7.5, 0), bark.darkened(0.12), 2)
	var leaf: Color = [Color("3f9a3a"), Color("56ab40"), Color("2f8a4a")][v]
	var c := Vector3(10, 10, 17.0 + [0.5, -0.5, 1.5][v])
	var clumps := [[c, 6.6], [c + Vector3(0.6, -0.8, 6.6), 4.4 + v * 0.2]]
	for i in 7:  # 下の輪
		var off := Vector2.from_angle(TAU * i / 7.0 + v * 0.7) * 5.6
		clumps.append([c + Vector3(off.x, off.y, -2.0 + (i * 3 + v) % 3), 3.2 + 0.4 * ((i + v) % 3)])
	for i in 4:  # 上の輪
		var off := Vector2.from_angle(TAU * i / 4.0 + v * 1.1 + 0.4) * 3.9
		clumps.append([c + Vector3(off.x, off.y, 3.6 + (i % 2) * 1.2), 3.2])
	_clumps(m, clumps, leaf, 8)
	return m

## 枯れ木（霧の谷、2026-11-26）：葉のない灰色の幹と、ねじれた枝。v で枝の向きと高さを変える。
static func deadtree_model(v: int) -> VoxelModel:
	var m := VoxelModel.new()
	m.size = Vector3i(TEX + 8, TEX + 8, 36)
	var bark := Color("5e544c")
	var o := 4.0  # 枝がマスの外へ少しはみ出せるように、まわりに余白
	_trunk(m, Vector2(8 + o / FINE, 8 + o / FINE), 1.5, 24 + v * 2, bark)
	var c := Vector3(16 + o, 16 + o, 0)
	for i in 4:
		var a := TAU * i / 4.0 + v * 0.9 + 0.35 * (i % 2)
		var dir := Vector2.from_angle(a)
		var z0 := 11.0 + i * 4.0 + v
		var from := c + Vector3(0, 0, z0)
		var to := from + Vector3(dir.x * 10.0, dir.y * 10.0, 6.0 + (i % 2) * 3.0)
		VoxelDraw.rod(m, from, to, bark.darkened(0.05), 2)
		var twig := dir.rotated(0.8 if i % 2 == 0 else -0.8)
		VoxelDraw.rod(m, to, to + Vector3(twig.x * 5.0, twig.y * 5.0, 4.0), bark.lightened(0.08), 1)
	VoxelDraw.rod(m, c + Vector3(0, 0, 24 + v * 2), c + Vector3(2, -1, 33), bark.lightened(0.05), 1)  # てっぺん
	for p in m.voxels().keys():
		if p.z < 4 and _hash3(p.x / 2, p.y / 2, p.z, 3) == 0:
			m.set_voxel(p, Color("4f6a52"))  # 根元の苔
	return VoxelShade.apply(m)

## とがった木：段々に細くなる葉の傘を4つ重ねる。傘ごとに上が明るく、下が暗い。
static func pine_model(v: int) -> VoxelModel:
	var m := VoxelModel.new()
	m.size = Vector3i(TEX, TEX, 32)
	_trunk(m, Vector2(8, 8), 1.5, 8, Color("6b4026"))
	var leaf: Color = [Color("2f7a45"), Color("357f3c"), Color("2b6e4a")][v]
	for z in range(5, 32):
		var tier := (z - 5) % 7
		var level := (z - 5) / 7
		var radius := maxf(0.8, 7.5 - level * 1.6 - tier * 0.55)
		for yy in TEX:
			for xx in TEX:
				var d := Vector2((xx + 0.5) / FINE - 8.0, (yy + 0.5) / FINE - 8.0)
				var lim := radius - 0.3 * _hash3(xx / 2, yy / 2, z, 3)
				if d.length() > lim:
					continue
				# 傘の面：外向きで、上を向いている（下の2枚は傘の裏で暗い）
				var n := Vector3(d.x, d.y, 0.0).normalized() + Vector3(0, 0, 1.1 if tier >= 2 else -0.4)
				var c := _leaf_shade(leaf, n, _hash3(xx, yy, z, 11))
				m.set_voxel(Vector3i(xx, yy, z), c)
	return m

## 茂み：低くて丸い葉のかたまり。v=1 は赤い実が付く。
static func bush_model(v: int) -> VoxelModel:
	var m := VoxelModel.new()
	m.size = Vector3i(TEX, TEX, 11)
	var leaf := Color("4fae45") if v != 2 else Color("5bb84d")
	var c := Vector3(8, 8, 2.5)
	var clumps := [[c, 6.0]]
	for i in 5:
		var a := TAU * i / 5.0 + v * 1.1
		var off := Vector2.from_angle(a) * 3.6
		clumps.append([c + Vector3(off.x, off.y, 1.0 + (i % 2) * 1.5), 3.8])
	_clumps(m, clumps, leaf, 0, Color("d9463b") if v == 1 else Color(0, 0, 0, 0))
	return m

## 石の壁（試作1）：大きさのちがう石を積んだ柱。石ごとに色を少し変え、上のふちは明るい。
static func wall_model() -> VoxelModel:
	var n := 14 * FINE
	var images: Array[Image] = []
	for z in 20:
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		if z == 19:
			for y in n:
				for x in n:
					var shift := 5 if (y / 9) % 2 == 1 else 0
					var seam := y % 9 == 0 or (x + shift) % 10 == 0
					var c := WALL_COLOR.lerp(VoxelShade.LIGHT, 0.14 + 0.05 * _hash3((x + shift) / 10, y / 9, 1, 3))
					if x == 0 or y == 0 or x == n - 1 or y == n - 1:
						c = WALL_COLOR.lerp(VoxelShade.LIGHT, 0.4)
					img.set_pixel(x, y, c.darkened(0.2) if seam else c)
		else:
			img.fill(WALL_COLOR)
			for r in _ring_cached(0, n):
				img.set_pixel(r[0], r[1], _side(_masonry(WALL_COLOR, r[4], z, r[3], 5, 9), r[3]))
		images.append(img)
	return VoxelModel.from_images(images)

## 積んだ石の色：1段の高さ row_h・石の幅 w。石ごとに明るさを変え、上のふちは明るく、目地は暗い。
static func _masonry(base: Color, along: int, z: int, face: int, row_h: int, w: int) -> Color:
	var row := z / row_h
	var a := along + (row % 2) * (w / 2) + _hash3(row, face, 5, 3)
	if z % row_h == 0 or a % w == 0:
		return base.darkened(0.3)
	var c := base.lightened(0.09 * _hash3(a / w, row, face, 3)) if _hash3(a / w, row, face + 9, 4) != 0 else base.darkened(0.1)
	return c.lightened(0.14) if z % row_h == row_h - 1 else c

## 背の高い草：歩けるが、キャラの足元から腰までが隠れる（草原のボスの「草むら」）。
## 葉は細い縦の筋で、根もとが暗く、先が明るい。v で生え方を変える。
static func tallgrass_model(v: int) -> VoxelModel:
	var m := VoxelModel.new()
	m.size = Vector3i(TEX, TEX, 14)
	var base := [Color("4f9a34"), Color("5aa83a"), Color("478f32")][v] as Color
	for i in 46:
		var x := (i * 7 + v * 5 + (i / 6) * 3) % (TEX - 2) + 1
		var y := (i * 11 + v * 9 + (i / 5) * 5) % (TEX - 2) + 1
		var tall := 8 + _hash3(i, v, 1, 6)
		var lean := Vector2((_hash3(i, v, 2, 3) - 1) * 0.25, (_hash3(i, v, 3, 3) - 1) * 0.25)
		for z in tall:
			var p := Vector2(x, y) + lean * z
			var c := base.darkened(0.25 - 0.3 * float(z) / tall)
			if z == tall - 1:
				c = base.lightened(0.25).lerp(Color("d8e27a"), 0.25 if v == 1 else 0.0)
			m.set_voxel(Vector3i(roundi(p.x), roundi(p.y), z), c)
	return m

## 崩れた石の壁：石を積んだ壁。上は角ごとに違う高さで階段のように崩れ、欠けた石が乗り、つたと苔が垂れる。v で高さを変える。
static func stonewall_model(v: int) -> VoxelModel:
	var top_h: int = [20, 25, 15][v]
	var base := Color("9a968e")
	var moss := Color("5f8f45")
	var images: Array[Image] = []
	# 8×8 の塊ごとの高さ（石の段 5 の倍数で崩れる）
	var tops := []
	for i in 16:
		tops.append(top_h - 5 * [0, 0, 1, 0, 1, 2, 0, 1][_hash3(i % 4, i / 4, v + 2, 8)] - (1 if _hash3(i, v, 3, 3) == 0 else 0))
	var at := func(x: int, y: int) -> int:
		return -1 if x < 0 or y < 0 or x >= TEX or y >= TEX else int(tops[(y / 8) * 4 + x / 8])
	for z in top_h:
		var img := Image.create(TEX, TEX, false, Image.FORMAT_RGBA8)
		for y in TEX:
			for x in TEX:
				var hh: int = at.call(x, y)
				if z >= hh:
					continue
				var c := base
				if z == hh - 1:
					c = base.lerp(VoxelShade.LIGHT, 0.2 + 0.08 * _hash3(x / 8, y / 8, v, 3))
					if x % 8 == 0 or y % 8 == 0:
						c = base.darkened(0.12)
					if _hash3(x / 4, y / 4, v, 7) == 0:
						c = moss.lightened(0.08 * _hash3(x, y, 1, 3))
				else:
					var face := -1
					if at.call(x, y + 1) <= z or at.call(x, y + 2) <= z:
						face = 2
					elif at.call(x + 1, y) <= z or at.call(x + 2, y) <= z:
						face = 1
					elif at.call(x - 1, y) <= z or at.call(x - 2, y) <= z:
						face = 3
					elif at.call(x, y - 1) <= z or at.call(x, y - 2) <= z:
						face = 0
					if face < 0:
						if z < hh - 3:
							continue  # 中は見えない
					else:
						var along := x if face % 2 == 0 else y
						c = _masonry(base, along, z, face, 5, 11)
						var hang := _hash3(along / 2, face, v, 9)  # 垂れるつた
						if hang < 2 and hh - z < 3 + hang * 4 or z < 2 and _hash3(along / 2, z, face, 3) == 0:
							c = moss.darkened(0.12 * ((z + along) % 2))
						c = _side(c, face)
				img.set_pixel(x, y, c)
		images.append(img)
	return VoxelModel.from_images(images)

## 石の柱：丸い柱に、上下の台。v=2 は途中で折れている。
static func column_model(v: int) -> VoxelModel:
	var m := VoxelModel.new()
	var top: int = [34, 30, 16][v]
	m.size = Vector3i(TEX, TEX, top + 2)
	var c := Vector2(15.5, 15.5)
	VoxelDraw.fill(m, Vector3i(5, 5, 0), Vector3i(26, 26, 3), Color("a8a49a"))
	for z in range(4, top):
		var r := 7.0 if (z % 6) != 0 else 6.5
		for yy in TEX:
			for xx in TEX:
				var d := Vector2(xx, yy) - c
				if d.length() <= r:
					var flute := int(round(d.angle() / TAU * 16.0)) % 2 == 0
					m.set_voxel(Vector3i(xx, yy, z), Color("c9c3b6") if flute else Color("b8b2a4"))
	if v != 2:
		VoxelDraw.fill(m, Vector3i(6, 6, top), Vector3i(25, 25, top + 1), Color("bdb7aa"))
	else:
		for i in 8:
			m.set_voxel(Vector3i(10 + i * 2 % 12, 12 + i % 5, top - 1), Color(0, 0, 0, 0))
	return VoxelShade.apply(m)

## 井戸：石を丸く積んだ縁と、中の水、上の小さな屋根。
static func well_model() -> VoxelModel:
	var m := VoxelModel.new()
	m.size = Vector3i(TEX, TEX, 30)
	var c := Vector2(15.5, 15.5)
	for z in 9:
		for yy in TEX:
			for xx in TEX:
				var d := Vector2(xx, yy).distance_to(c)
				if d <= 12.0 and d >= 8.0:
					m.set_voxel(Vector3i(xx, yy, z), Color("8d8f94") if (z / 3 + xx / 4) % 2 == 0 else Color("7f828a"))
				elif d < 8.0 and z == 5:
					m.set_voxel(Vector3i(xx, yy, z), WATER_COLOR.darkened(0.2))
	for x in [5, 26]:
		VoxelDraw.fill(m, Vector3i(x, 15, 9), Vector3i(x, 16, 22), Color("6e4526"))
	for z in range(22, 28):
		var w := 28 - z
		VoxelDraw.fill(m, Vector3i(2, 15 - w * 2, z), Vector3i(29, 16 + w * 2, z), Color("a8452e") if z % 2 == 0 else Color("8f3a28"))
	VoxelDraw.fill(m, Vector3i(14, 15, 12), Vector3i(17, 16, 21), Color("5a3a22"))  # 釣瓶の縄
	return VoxelShade.apply(m)

## 家の1マス分。ew は東（2）・西（1）が外のふちか、どちらでもなく窓のマス（4）か（0 は戸のマス）、dn・ds は北・南のふちまでのマス数。
## 石の土台と、白い漆喰に木の柱と筋交いの壁。屋根は1枚ずつ色の違う赤い瓦の切妻（棟は東西に通る）で、軒の下は影、
## 妻側は三角の壁。南のふちの真ん中のマスに戸、ほかの南北の壁に窓（花の箱つき）、東のふちの棟に煙突。
static func house_model(ew: int, dn: int, ds: int) -> VoxelModel:
	var wall_top := 18  # 壁の高さ（輪切り）
	var depth := dn + ds + 1  # 家の南北のマス数
	var images: Array[Image] = []
	var plaster := Color("eee3cc")
	var timber := Color("7a4a2a")
	var tiles := [Color("b5523a"), Color("a84a36"), Color("bf5c40"), Color("9c4230")]
	# 屋根の高さ：南北のふちから棟へ、1px（ゲームの座標）進むごとに 0.6 上がる
	var half := depth * 16.0 / 2.0
	var ridge_z := wall_top + int((half - 0.25) * 0.6)
	var chimney := (ew & 2) != 0 and int(half) / 16 == dn
	var max_z := ridge_z + (7 if chimney else 2)
	var south := (dn * 16.0 + 8.0) > half  # このマスは棟より南か
	for z in max_z:
		var img := Image.create(TEX, TEX, false, Image.FORMAT_RGBA8)
		for yy in TEX:
			var gy := dn * 16.0 + (yy + 0.5) / FINE  # 家の北のふちからの距離（px）
			var from_edge := minf(gy, depth * 16.0 - gy)
			var roof_z := wall_top + int(from_edge * 0.6)
			var on_n := dn == 0 and yy < 2
			var on_s := ds == 0 and yy >= TEX - 2
			for xx in TEX:
				var outside_w := (ew & 1) != 0 and xx < 2
				var outside_e := (ew & 2) != 0 and xx >= TEX - 2
				var face := 2 if on_s else 0 if on_n else 3 if outside_w else 1 if outside_e else -1
				if chimney and xx >= 18 and xx <= 25 and absf(gy - half) < 4.0 and z >= wall_top:
					var brick := (z % 3 == 0 or (xx + yy + (z / 3) % 2 * 3) % 6 == 0) and z < max_z - 2
					var cc := Color("8a5a4a").darkened(0.18) if brick else Color("9a6a58")
					if z >= max_z - 2:
						cc = Color("6d6a70") if xx <= 19 or xx >= 24 or absf(gy - half) > 3.0 else Color("2a2430")
					img.set_pixel(xx, yy, cc)
				elif z < wall_top or (z <= roof_z - 2 and (outside_w or outside_e)):
					if face < 0:
						continue
					var along := xx if face % 2 == 0 else yy
					var c := plaster if _hash3(along / 3, z / 2, face, 9) != 0 else plaster.darkened(0.05)
					var corner := (outside_w or outside_e) and (on_n or on_s)
					if corner or z == wall_top - 1 or z == wall_top - 2 or (face % 2 == 1 and along % 16 < 2 and z < wall_top) or (z > wall_top and along % 16 < 2):
						c = timber.lightened(0.08 * ((z + along) % 2))
					elif z == wall_top - 3 or z == wall_top - 4 or z >= roof_z - 3:
						c = plaster.darkened(0.2)  # 軒の影
					if z < 3:
						c = _masonry(Color("8d8a86"), along, z + 1, face, 4, 7)
					if on_s and ew == 0 and xx >= 9 and xx <= 22 and z < 15:  # 戸と、その枠
						if xx <= 10 or xx >= 21 or z >= 13:
							c = timber.darkened(0.15)
						elif z < 1:
							c = Color("a5a19a")
						else:
							c = Color("6e4526") if xx % 4 != 0 else Color("523219")
							if xx == 18 and (z == 6 or z == 7):
								c = Color("ffd23f")
							elif z == 11 or z == 3:
								c = Color("4a4a55")
					elif (on_s or on_n) and ew != 0 and xx >= 9 and xx <= 22 and z >= 5 and z <= 14:  # 窓と花の箱
						if z <= 6:
							c = timber if z == 5 else [Color("e0584f"), Color("5fa845"), Color("ffd257"), Color("5fa845")][(xx + 1) / 2 % 4]
						elif xx <= 10 or xx >= 21:
							c = Color("4f7f6a")  # よろい戸
						elif xx <= 12 or xx >= 19 or z == 7 or z == 14 or xx == 15 or xx == 16:
							c = timber
						else:
							c = Color("9fd0e0") if (xx + z) % 7 < 2 else Color("4a6a8a")
					if not corner or z < 3:
						c = _side(c, face)
					img.set_pixel(xx, yy, c)
				elif z <= roof_z and z >= mini(roof_z - 1, wall_top + (0 if face < 0 else -1)):
					var row := int(from_edge / 2.5)
					var col := (xx + (row % 2) * 4) / 8
					var c2: Color = tiles[_hash3(col + ew * 5, row, dn, 4)]
					if fposmod(from_edge, 2.5) < 0.6:
						c2 = c2.darkened(0.28)  # 瓦の段の影
					elif (xx + (row % 2) * 4) % 8 == 0:
						c2 = c2.darkened(0.14)
					elif fposmod(from_edge, 2.5) > 1.9:
						c2 = c2.lerp(VoxelShade.LIGHT, 0.14)
					if from_edge > half - 1.1:
						c2 = Color("c97a58") if xx % 6 != 0 else Color("8f4433")  # 棟の瓦
					elif outside_w or outside_e or from_edge < 0.6:
						c2 = Color("6e3024")  # 屋根の端
					elif not south:
						c2 = c2.lerp(VoxelShade.SHADOW, 0.12)
					img.set_pixel(xx, yy, c2)
		images.append(img)
	return VoxelModel.from_images(images)
