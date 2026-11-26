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
			var len := 13 - absi(z - 32) / 3
			for x in range(9, 9 + len):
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
