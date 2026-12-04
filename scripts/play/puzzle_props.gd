class_name PuzzleProps
extends RefCounted
## パズルだけで使う小物の模型（アクションゲームの Props と同じ細かさ：1マス32ボクセル、voxel_scale 0.5）。

static var _cache := {}

## 旗：木の柱と、風になびく赤い旗。旗の先に金の玉。
static func flag() -> VoxelModel:
	if not _cache.has("flag"):
		var m := VoxelModel.new()
		m.size = Vector3i(24, 24, 44)
		VoxelDraw.cylinder(m, Vector2(8, 12), 3.5, 0, 2, Color("7a7468"))
		VoxelDraw.fill(m, Vector3i(7, 11, 0), Vector3i(8, 12, 40), Color("8a5a32"))
		VoxelDraw.ellipsoid(m, Vector3(7.5, 11.5, 41.5), Vector3(2, 2, 2), Color("ffd23f"))
		for z in range(26, 39):
			var span := 13 - absi(z - 32) / 3
			for x in range(9, 9 + span):
				var wave := int(round(sin((x - 9) * 0.6) * 1.2))
				var c := Color("e8463a") if (z + x) % 7 != 0 else Color("ff7a6a")
				m.set_voxel(Vector3i(x, 12 + wave, z), c)
				m.set_voxel(Vector3i(x, 11 + wave, z), c.darkened(0.1))
		_cache["flag"] = VoxelShade.apply(m)
	return _cache["flag"]

## ワープ床：石の輪に、光る模様（影なし）。pair（0か1）で色を変える。
static func teleport(pair := 0) -> VoxelModel:
	var key := "teleport/%d" % pair
	if not _cache.has(key):
		var m := VoxelModel.new()
		m.size = Vector3i(28, 28, 3)
		var glow: Color = [Color("9be8ff"), Color("e2a8ff"), Color("a8ffb8")][pair % 3]
		for y in 28:
			for x in 28:
				var d := Vector2(x - 13.5, y - 13.5).length()
				if d <= 13.0 and d > 10.5:
					m.set_voxel(Vector3i(x, y, 0), Color("6a6478"))
					m.set_voxel(Vector3i(x, y, 1), Color("8a84a0"))
				elif d <= 10.5:
					var ring := int(d) % 4 == 0
					m.set_voxel(Vector3i(x, y, 0), glow.darkened(0.35))
					if ring or d < 2.5:
						m.set_voxel(Vector3i(x, y, 1), glow)
		_cache[key] = m
	return _cache[key]

## ジャンプ台：木の台にばね。上の板は黄色。
static func spring() -> VoxelModel:
	if not _cache.has("spring"):
		var m := VoxelModel.new()
		m.size = Vector3i(26, 26, 12)
		VoxelDraw.fill(m, Vector3i(2, 2, 0), Vector3i(23, 23, 1), Color("6e4526"))
		for z in range(2, 9):
			var r := 7.0 if z % 2 == 0 else 5.5
			for y in 26:
				for x in 26:
					var d := Vector2(x - 12.5, y - 12.5).length()
					if d <= r and d > r - 1.5:
						m.set_voxel(Vector3i(x, y, z), Color("c9d3df"))
		VoxelDraw.fill(m, Vector3i(4, 4, 9), Vector3i(21, 21, 10), Color("f2c14e"))
		for i in range(8, 18):
			m.set_voxel(Vector3i(i, 12, 11), Color("e8463a"))
			m.set_voxel(Vector3i(12, i, 11), Color("e8463a"))
		_cache["spring"] = VoxelShade.apply(m)
	return _cache["spring"]

## 拾う道具の姿（はしご・縄・予備の鉄球）。
static func item_model(kind: String) -> VoxelModel:
	match kind:
		"rope":
			return rope_item()
		"spare":
			return HeroModel.ball_model(PuzzleBoard.HERO_BALL)
		"shard":
			return shard()
	return ladder_item()

## 記憶のかけら：宙に浮く、青白く光る小さな結晶（影なし）。
static func shard() -> VoxelModel:
	if not _cache.has("shard"):
		var m := VoxelModel.new()
		m.size = Vector3i(16, 16, 26)
		for z in range(6, 26):
			var t := z - 6
			var r := (t * 0.55) if t < 8 else (19 - t) * 0.45
			for y in 16:
				for x in 16:
					var d := absf(x - 7.5) + absf(y - 7.5)
					if d <= r:
						var edge := d > r - 1.2
						var c := Color("e8f8ff") if edge else Color("7fd0ff")
						if (x + z) % 5 == 0 and not edge:
							c = Color("fff4c0")
						m.set_voxel(Vector3i(x, y, z), c)
		_cache["shard"] = m
	return _cache["shard"]

## 縄（拾う前）：巻いた縄の輪。
static func rope_item() -> VoxelModel:
	if not _cache.has("rope_item"):
		var m := VoxelModel.new()
		m.size = Vector3i(24, 24, 8)
		var rope := Color("c9a46a")
		for z in range(1, 7):
			var r := 8.0 - absf(z - 3.5) * 0.6
			for a in 64:
				var t := a / 64.0 * TAU
				var x := 12 + roundi(cos(t) * r)
				var y := 12 + roundi(sin(t) * r)
				m.set_voxel(Vector3i(x, y, z), rope if (a + z) % 6 != 0 else rope.darkened(0.25))
		_cache["rope_item"] = VoxelShade.apply(m)
	return _cache["rope_item"]

## はしご（拾う前）：地面に寝かせた木のはしご。
static func ladder_item() -> VoxelModel:
	if not _cache.has("ladder_item"):
		var m := VoxelModel.new()
		m.size = Vector3i(24, 24, 6)
		var wood := Color("b07a46")
		VoxelDraw.fill(m, Vector3i(6, 1, 1), Vector3i(7, 22, 2), wood)
		VoxelDraw.fill(m, Vector3i(16, 1, 1), Vector3i(17, 22, 2), wood)
		for y in [3, 8, 13, 18]:
			VoxelDraw.fill(m, Vector3i(8, y, 1), Vector3i(15, y + 1, 1), wood.darkened(0.15))
		# 光る輪（拾えるしるし）
		for y in 24:
			for x in 24:
				var d := Vector2(x - 11.5, y - 11.5).length()
				if d <= 11.5 and d > 10.5:
					m.set_voxel(Vector3i(x, y, 0), Color("ffe27a"))
		_cache["ladder_item"] = VoxelShade.apply(m)
	return _cache["ladder_item"]

## 掛けたはしご：levels 段の高さの崖に立てかける。模型の +y が崖の方。
static func ladder(levels: int) -> VoxelModel:
	var key := "ladder/%d" % levels
	if not _cache.has(key):
		var m := VoxelModel.new()
		var h := levels * 16 + 4
		m.size = Vector3i(24, 32, h)
		var wood := Color("b07a46")
		for z in h:
			var y := 20 + int(z * 10.0 / h)  # 少し傾ける
			VoxelDraw.fill(m, Vector3i(5, y, z), Vector3i(6, y + 1, z), wood)
			VoxelDraw.fill(m, Vector3i(17, y, z), Vector3i(18, y + 1, z), wood)
			if z % 7 == 3:
				VoxelDraw.fill(m, Vector3i(7, y, z), Vector3i(16, y, z), wood.darkened(0.2))
		_cache[key] = VoxelShade.apply(m)
	return _cache[key]

## 崩れる床のしるし：ひび（上の面に描く）。
static func cracks() -> VoxelModel:
	if not _cache.has("cracks"):
		var m := VoxelModel.new()
		m.size = Vector3i(30, 30, 1)
		var c := Color("3a2a20")
		var lines := [[Vector2(4, 6), Vector2(14, 13)], [Vector2(14, 13), Vector2(25, 8)], [Vector2(14, 13), Vector2(12, 26)],
			[Vector2(12, 26), Vector2(4, 22)], [Vector2(12, 20), Vector2(24, 24)]]
		for l in lines:
			var a: Vector2 = l[0]
			var b: Vector2 = l[1]
			var n := int(a.distance_to(b) * 2)
			for i in n + 1:
				var p := a.lerp(b, float(i) / n)
				m.set_voxel(Vector3i(int(p.x), int(p.y), 0), c)
		_cache["cracks"] = m
	return _cache["cracks"]

## 動く床のしるし：上の面の四隅の金具。
static func lift_mark(on: bool) -> VoxelModel:
	var key := "lift/%d" % int(on)
	if not _cache.has(key):
		var m := VoxelModel.new()
		m.size = Vector3i(32, 32, 1)
		var c := Color("ffd27a") if on else Color("8a909c")
		for k in [Vector2i(1, 1), Vector2i(26, 1), Vector2i(1, 26), Vector2i(26, 26)]:
			VoxelDraw.fill(m, Vector3i(k.x, k.y, 0), Vector3i(k.x + 4, k.y + 4, 0), c)
		for i in range(10, 22):
			m.set_voxel(Vector3i(i, 15, 0), c.darkened(0.3))
			m.set_voxel(Vector3i(i, 16, 0), c.darkened(0.3))
		_cache[key] = m
	return _cache[key]

## 鉄格子の門が開いているとき：地面に沈んだ格子の頭だけ。
static func gate_open() -> VoxelModel:
	if not _cache.has("gate_open"):
		var m := VoxelModel.new()
		m.size = Vector3i(28, 28, 2)
		for x in range(2, 26, 4):
			VoxelDraw.fill(m, Vector3i(x, 12, 0), Vector3i(x + 1, 15, 1), Color("5a5f6b"))
		VoxelDraw.fill(m, Vector3i(1, 13, 0), Vector3i(26, 14, 0), Color("3a3f4a"))
		_cache["gate_open"] = VoxelShade.apply(m)
	return _cache["gate_open"]

## 紙吹雪の1片（クリアのとき）
static func confetti(c: Color) -> VoxelModel:
	var key := "confetti/%s" % c.to_html()
	if not _cache.has(key):
		var m := VoxelModel.new()
		m.size = Vector3i(3, 3, 1)
		VoxelDraw.fill(m, Vector3i(0, 0, 0), Vector3i(2, 1, 0), c)
		_cache[key] = m
	return _cache[key]

## 浮き足場（2026-11-27）：マスいっぱいの、宙に浮いた石の板。上は苔、ふちに木の縁。厚さ PLATFORM_Z（ゲームの座標で半分のpx）。
## 上の面がちょうど段の高さに来るよう、lift を -PLATFORM_Z / 2 にして置く。
const PLATFORM_Z := 6
static func platform() -> VoxelModel:
	if not _cache.has("platform"):
		var m := VoxelModel.new()
		m.size = Vector3i(32, 32, PLATFORM_Z)
		var stone := Color("8c8478")
		var moss := Color("7fb35a")
		var wood := Color("9a6a3e")
		for x in 32:
			for y in 32:
				var edge := mini(mini(x, y), mini(31 - x, 31 - y))
				for z in PLATFORM_Z:
					if z <= 1 and edge < 2 - z:
						continue  # 下は少しすぼめる
					var c := stone.darkened(0.06 * (PLATFORM_Z - 1 - z))
					if VoxelDraw.hash3(x, y, z, 5) == 0:
						c = c.lightened(0.08)
					if z == PLATFORM_Z - 1:
						c = moss if VoxelDraw.hash3(x, y, 0, 9) != 0 else moss.lightened(0.15)
						if edge == 0:
							c = wood
					elif z == PLATFORM_Z - 2 and edge == 0:
						c = wood.darkened(0.15)
					m.set_voxel(Vector3i(x, y, z), c)
		_cache["platform"] = VoxelShade.apply(m)
	return _cache["platform"]

## 浮き足場の下の地面に落ちる影（modulate の a で薄くして置く）。
static func platform_shade() -> VoxelModel:
	if not _cache.has("platform_shade"):
		var m := VoxelModel.new()
		m.size = Vector3i(32, 32, 1)
		VoxelDraw.fill(m, Vector3i(1, 1, 0), Vector3i(30, 30, 0), Color(0.08, 0.08, 0.2))
		_cache["platform_shade"] = m
	return _cache["platform_shade"]

## 木の箱（2026-11-27）：1段の高さ（16輪切り）。押すと動き、低い所へ落ちる。板と角の金具。
static func crate() -> VoxelModel:
	if not _cache.has("crate"):
		var m := VoxelModel.new()
		m.size = Vector3i(30, 30, 16)
		var wood := Color("c08a4e")
		var dark := Color("7a5030")
		var metal := Color("6a6c78")
		for x in 30:
			for y in 30:
				for z in 16:
					var ex := x <= 1 or x >= 28
					var ey := y <= 1 or y >= 28
					var ez := z <= 1 or z >= 14
					var inside := not ex and not ey and not ez
					if inside:
						continue
					var c := wood
					if (ex and ey) or (ex and ez) or (ey and ez):
						c = dark  # 角の枠
						if (ex and ey and ez):
							c = metal
					elif ez:
						c = wood if (x / 6 + y / 30) % 2 == 0 else wood.darkened(0.08)  # 上の板
						if absi(x - y) <= 1 or absi(x + y - 29) <= 1:
							c = dark.lightened(0.1)  # ×の板
					else:
						var u := y if ex else x
						if absi(u - z * 30 / 16) <= 1:
							c = dark.lightened(0.1)  # 横の面の斜めの板
						elif (u / 7) % 2 == 1:
							c = wood.darkened(0.07)
					m.set_voxel(Vector3i(x, y, z), c)
		_cache["crate"] = VoxelShade.apply(m)
	return _cache["crate"]

## 水に沈めた箱の頭（水のマスが床になった）。
static func crate_sunk() -> VoxelModel:
	if not _cache.has("crate_sunk"):
		var m := VoxelModel.new()
		m.size = Vector3i(30, 30, 2)
		var wood := Color("9a7048")
		for x in 30:
			for y in 30:
				var edge := x <= 1 or y <= 1 or x >= 28 or y >= 28
				var c := wood.darkened(0.25) if edge else wood
				if not edge and (absi(x - y) <= 1 or absi(x + y - 29) <= 1):
					c = wood.darkened(0.3)
				m.set_voxel(Vector3i(x, y, 0), c.darkened(0.2))
				m.set_voxel(Vector3i(x, y, 1), c)
		_cache["crate_sunk"] = VoxelShade.apply(m)
	return _cache["crate_sunk"]

## 氷の床（2026-11-27）：上の面に張った、水色の氷と白い光の筋（光っているので影は付けない）。
static func ice() -> VoxelModel:
	if not _cache.has("ice"):
		var m := VoxelModel.new()
		m.size = Vector3i(32, 32, 2)
		var base := Color("a8dcf0")
		for x in 32:
			for y in 32:
				var c := base if (x + y) % 9 != 0 else base.lightened(0.1)
				if x == 0 or y == 0 or x == 31 or y == 31:
					c = base.darkened(0.15)
				m.set_voxel(Vector3i(x, y, 0), c.darkened(0.1))
				var streak := absi((x - y) - 6) <= 0 and x > 6 and x < 22 or absi((x - y) + 10) <= 0 and x > 2 and x < 12
				m.set_voxel(Vector3i(x, y, 1), Color("f4fcff") if streak else c)
		_cache["ice"] = m
	return _cache["ice"]

## 鏡（2026-11-27）：マスの対角に立てた板。"/" は地図の左下から右上へ、"\\" は左上から右下へ。射手の弾を直角に曲げる。
static func mirror(kind: String) -> VoxelModel:
	var key := "mirror/" + kind
	if not _cache.has(key):
		var m := VoxelModel.new()
		m.size = Vector3i(32, 32, 24)
		var wood := Color("8a5a32")
		var glass := Color("bfe4ff")
		for x in 32:
			for y in 32:
				var d := absf(float(x + y) - 31.0) if kind == "/" else absf(float(x - y))
				var along := (x - y) if kind == "/" else (x + y - 31)
				if absi(along) > 26:
					continue
				for z in 24:
					var c: Color
					if z <= 2:
						if d > 3.0:
							continue
						c = wood.darkened(0.1)
					elif d <= 1.0:
						var frame := absi(along) >= 23 or z >= 22
						c = wood if frame else glass
						if not frame and (along + z * 2) % 17 == 0:
							c = Color("ffffff")
						if not frame and d > 0.5:
							c = glass.darkened(0.2)
					else:
						continue
					m.set_voxel(Vector3i(x, y, z), c)
		_cache[key] = VoxelShade.apply(m)
	return _cache[key]

## 図鑑に出す、地形のギミックの小さな台（水・動く床・崩れる床）。
static func tile(kind: String) -> VoxelModel:
	var key := "tile/" + kind
	if not _cache.has(key):
		var m := VoxelModel.new()
		m.size = Vector3i(28, 28, 10)
		var side := Color("7a6a58")
		var top := Color("8fbf5a")
		match kind:
			"water":
				top = Color("4a9ad8")
			"lift":
				side = Color("6a707c")
				top = Color("9aa0ac")
			"crumble":
				top = Color("a08060")
		for x in 28:
			for y in 28:
				for z in 10:
					var c := side.darkened(0.04 * (9 - z))
					if z == 9:
						c = top
						if kind == "water" and (x + y * 2) % 9 == 0:
							c = top.lightened(0.3)
						if kind == "lift" and (mini(x, 27 - x) < 4 and mini(y, 27 - y) < 4):
							c = Color("ffd27a")
						if kind == "crumble" and (absi(x - y) == 2 or absi(x + y - 27) == 5 and x > 8):
							c = Color("3a2a20")
					# 穴（作る画面のアイコン）：真ん中をくりぬいて、底を暗く
					if kind == "hole" and x >= 5 and x <= 22 and y >= 5 and y <= 22:
						if z >= 3:
							continue
						c = Color("120e16")
					m.set_voxel(Vector3i(x, y, z), c)
		_cache[key] = VoxelShade.apply(m)
	return _cache[key]

## 坂：1段ぶんの石の坂。模型の +y が下りの向き（地形は1段低く描き、その上に置く）。
static func slope() -> VoxelModel:
	if not _cache.has("slope"):
		var m := VoxelModel.new()
		m.size = Vector3i(32, 32, 16)
		for y in 32:
			var top := int(round(15.0 - y * 15.0 / 31.0))
			for x in 32:
				for z in top + 1:
					var c := Color("b8a78a") if z < top else Color("cdbd9c")
					if z == top and (y + 2) % 8 < 2:
						c = Color("9a8a70")  # 段の筋（下りの向きが分かる）
					m.set_voxel(Vector3i(x, y, z), c)
		_cache["slope"] = VoxelShade.apply(m)
	return _cache["slope"]

## 磁石：赤いU字に銀の先。on のときは先が青く光る。
static func magnet(on: bool) -> VoxelModel:
	var key := "magnet/%d" % int(on)
	if not _cache.has(key):
		var m := VoxelModel.new()
		m.size = Vector3i(28, 28, 30)
		VoxelDraw.cylinder(m, Vector2(14, 14), 9.0, 0, 3, Color("5a5660"))
		var red := Color("d8402f") if on else Color("8a4a42")
		for x in 28:
			for z in range(4, 30):
				var d := Vector2(x - 13.5, z - 16.0).length()
				var arch := z >= 16 and d >= 5.0 and d <= 10.5
				var leg := z < 16 and ((x >= 3 and x <= 8) or (x >= 19 and x <= 24))
				if arch or leg:
					var c := red
					if z < 9:
						c = Color("8fe4ff") if on else Color("c8ccd4")
					for y in range(11, 17):
						m.set_voxel(Vector3i(x, y, z), c)
		_cache[key] = VoxelShade.apply(m)
	return _cache[key]

## 影（2026-11-27 地方5の敵）：主人公の姿を、濃い紫の暗い色にした写し。目だけ赤く光る。
## boss（闇の王の影）は頭に金の冠をのせる。
static func shadow_hero(boss := false) -> VoxelModel:
	var key := "shadow_hero/%s" % boss
	if not _cache.has(key):
		var src := HeroModel.build("", "", "")
		var m := VoxelModel.new()
		m.size = src.size + Vector3i(0, 0, 6 if boss else 0)
		var top := 0
		var vox := src.voxels()
		for p: Vector3i in vox:
			var c: Color = vox[p]
			var l := c.get_luminance()
			var dark := Color("1c1430").lerp(Color("5a3f86"), clampf(l * 1.3, 0.0, 1.0))
			m.set_voxel(p, dark)
			top = maxi(top, p.z)
		# 目：顔の前（y の大きい側）の、上から8段目あたりで一番前のボクセルを赤く
		var eye_z := top - 9
		var front := {}
		for p: Vector3i in vox:
			if p.z == eye_z or p.z == eye_z - 1:
				var k := Vector2i(p.x, p.z)
				if not front.has(k) or p.y > front[k].y:
					front[k] = p
		var cx := src.size.x / 2
		for k: Vector2i in front:
			if absi(k.x - cx) >= 2 and absi(k.x - cx) <= 4:
				m.set_voxel(front[k], Color("ff4a5a"))
		if boss:
			var cy := src.size.y / 2
			for y in range(cy - 6, cy + 6):
				for x in range(cx - 6, cx + 6):
					var d := Vector2(x - cx + 0.5, y - cy + 0.5).length()
					if d <= 5.5 and d > 3.5:
						m.set_voxel(Vector3i(x, y, top + 1), Color("c9962e"))
						m.set_voxel(Vector3i(x, y, top + 2), Color("f2c14e"))
						if (x + y) % 3 == 0:
							m.set_voxel(Vector3i(x, y, top + 3), Color("ffd23f"))
							m.set_voxel(Vector3i(x, y, top + 4), Color("fff0a0"))
		_cache[key] = m
	return _cache[key]

## 溶岩ガメ（2026-12-05 甲虫と入れかえ）：黒い岩の甲羅に、溶岩の光るひび。前（y の大きい側）に頭。
static func lava_turtle() -> VoxelModel:
	if not _cache.has("lava_turtle"):
		var m := VoxelModel.new()
		m.size = Vector3i(22, 26, 14)
		var rock := Color("3a3236")
		var skin := Color("7a4a32")
		var glow := Color("ff8a2a")
		# 4本の足
		for x in [3, 16]:
			for y in [6, 16]:
				VoxelDraw.fill(m, Vector3i(x, y, 0), Vector3i(x + 2, y + 2, 3), skin.darkened(0.2))
		# 頭と首
		VoxelDraw.ellipsoid(m, Vector3(10.5, 22.0, 5.0), Vector3(3.5, 3.5, 3.0), skin)
		_eyes_puzzle(m, 25, 6, [8, 12])
		# 甲羅：低いドーム
		VoxelDraw.ellipsoid(m, Vector3(10.5, 11.5, 4.0), Vector3(9.5, 10.5, 7.0), rock, func(p: Vector3i) -> bool: return p.z >= 2)
		# 甲羅のふち
		VoxelDraw.cylinder(m, Vector2(10.5, 11.5), 9.0, 2, 2, rock.darkened(0.35))
		# 溶岩のひび：てっぺん近くに六角の線
		var vox := m.voxels()
		for y in 26:
			for x in 22:
				var top := -1
				for z in range(13, -1, -1):
					if vox.has(Vector3i(x, y, z)):
						top = z
						break
				if top < 6:
					continue
				var dx := x - 10.5
				var dy := y - 11.5
				var ring := absf(Vector2(dx, dy * 0.9).length() - 5.0) < 0.7
				var spoke := (absf(dx) < 0.6 or absf(dy - dx * 0.6) < 0.6 or absf(dy + dx * 0.6) < 0.6) and Vector2(dx, dy).length() > 5.0
				if ring or spoke:
					m.set_voxel(Vector3i(x, y, top), glow)
		_cache["lava_turtle"] = VoxelShade.apply(m)
	return _cache["lava_turtle"]

static func _eyes_puzzle(m: VoxelModel, y: int, z: int, xs: Array) -> void:
	for x in xs:
		m.set_voxel(Vector3i(x, y - 1, z), Color("ffe080"))
		m.set_voxel(Vector3i(x, y - 1, z + 1), Color("201010"))
