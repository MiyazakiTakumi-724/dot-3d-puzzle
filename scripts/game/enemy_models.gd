class_name EnemyModels
extends RefCounted
## 敵の形（2026-12-23 に、姿つきで作り直した）。ボクセル1つを本当の画面の1px（VOXEL_SCALE 0.5）で描く。
## 前は1つの置物を1.5倍に引きのばして描き、体ごと回したりずらしたりするだけだったので、点の大きさが主人公とそろわず、足も手も動かなかった。
## 今は画面での大きさは同じまま、主人公と同じ細かさで作り、種類ごとに 立つ・歩く（4コマ）・構え・当てる・余韻・痛い の姿を持つ。
## 前は +y、上は +z。形は VoxelGrid、人の形は Figure。一度作った形は使い回し（1つ作るのに5ミリ秒ほど）、姿は field がエリアに入る前に少しずつ作っておく。

const VOXEL_SCALE := 0.5
## 画面に描く大きさ。模型そのものが大きいので、引きのばさない（点の大きさを主人公とそろえる）
const DRAW_SCALE := VOXEL_SCALE
## 体が大きい分、攻撃が当たる範囲を広げる量（px）
const BODY_EXTRA := 2.5

const GOLD := Color("e8b83a")
const LEATHER := Color("7a5634")
const IRON := Color("8f97a6")
const DARK_IRON := Color("4d5362")
const STEEL := Color("cfd8e4")
const WOOD := Color("8f6238")
const BONE := Color("efe8d2")
const NONE := Color(0, 0, 0, 0)

const WALK := ["walk0", "walk1", "walk2", "walk3"]
const ALL_POSES := ["", "walk0", "walk1", "walk2", "walk3", "wind", "hit", "follow", "hurt"]

static var _cache := {}

## 種類の形。擬態箱は awake で、宝箱のふりの形と、口を開けた形が替わる。
static func model(k: EnemyKind.Kind, awake := true, pose := "") -> VoxelModel:
	if k == EnemyKind.Kind.MIMIC and not awake:
		return Props.chest()
	var key := key_of(k, pose)
	if not _cache.has(key):
		_cache[key] = build(k, pose).model()
	return _cache[key]

## 大きいぬしの形（2026-12-24 パズル）。引きのばさず、同じ点の大きさのまま zoom 倍の細かさで組む。
static func zoomed(k: EnemyKind.Kind, pose: String, zoom: float) -> VoxelModel:
	var key := "%s/x%.2f" % [key_of(k, pose), zoom]
	if not _cache.has(key):
		VoxelGrid.next_zoom = zoom
		var g := build(k, pose)
		VoxelGrid.next_zoom = 1.0
		_cache[key] = g.model()
	return _cache[key]

static func key_of(k: EnemyKind.Kind, pose := "") -> String:
	return "%d/%s" % [k, pose]

static func is_cached(k: EnemyKind.Kind, pose := "") -> bool:
	return _cache.has(key_of(k, pose))

## 別のスレッドで組んだ形を入れる。
static func store(key: String, m: VoxelModel) -> void:
	if not _cache.has(key):
		_cache[key] = m

## 歩くとき、足を1回出すあいだに進む距離（px）。足の速い獣は大きく出す。
static func stride(k: EnemyKind.Kind) -> float:
	match k:
		EnemyKind.Kind.CHARGER, EnemyKind.Kind.WOLF:
			return 6.0
		EnemyKind.Kind.BEETLE, EnemyKind.Kind.WASP:
			return 2.5
		EnemyKind.Kind.WEAK:
			return 4.0
	return 3.5

## 歩いた距離でなく時間で羽ばたく・ゆらめく種類の、1秒のコマ数（0 なら歩いた距離で進める）。
static func beat(k: EnemyKind.Kind) -> float:
	match k:
		EnemyKind.Kind.FLYER:
			return 14.0
		EnemyKind.Kind.WASP:
			return 30.0
		EnemyKind.Kind.BOMBER:
			return 9.0
		EnemyKind.Kind.GHOST, EnemyKind.Kind.SHADOW:
			return 6.0
	return 0.0

static func build(k: EnemyKind.Kind, pose: String) -> VoxelGrid:
	match k:
		EnemyKind.Kind.WEAK:
			return _slime(pose)
		EnemyKind.Kind.MELEE:
			return _goblin(pose)
		EnemyKind.Kind.SHOOTER:
			return _archer(pose)
		EnemyKind.Kind.SHIELD:
			return _shield(pose)
		EnemyKind.Kind.SHADOW:
			return _shadow(pose)
		EnemyKind.Kind.FLYER:
			return _bat(pose)
		EnemyKind.Kind.CHARGER:
			return _boar(pose)
		EnemyKind.Kind.BOMBER:
			return _fireball(pose)
		EnemyKind.Kind.GHOST:
			return _ghost(pose)
		EnemyKind.Kind.SPEAR:
			return _spear(pose)
		EnemyKind.Kind.LOBBER:
			return _lobber(pose)
		EnemyKind.Kind.MAGE:
			return _mage(pose)
		EnemyKind.Kind.BEETLE:
			return _beetle(pose)
		EnemyKind.Kind.WASP:
			return _wasp(pose)
		EnemyKind.Kind.MIMIC:
			return _mimic(pose)
		EnemyKind.Kind.WOLF:
			return _wolf(pose)
	return _dark_knight(pose)

## 歩くコマの番号（0〜3）。歩いていなければ -1。
static func _step(pose: String) -> int:
	return WALK.find(pose)

## 前から見て左右に並んだ丸い目。
static func _eye_pair(g: VoxelGrid, cx: float, z: int, gap: int, w: int, h: int, white: Color, pupil: Color, lim: int) -> void:
	for side: int in [-1, 1]:
		var x0 := roundi(cx + 0.5 * side + side * gap * 0.5 - (w - 1) * 0.5)
		g.front_rect(x0, x0 + w - 1, z, z + h - 1, VoxelGrid.glow(white), lim)
		var px := x0 + (w - 1 if side < 0 else 0)
		g.front_rect(mini(px, px - side * 0), px, z, z + h - 2, VoxelGrid.glow(pupil), lim)

# ---------------------------------------------------------------- 形のない敵

## スライム：つやのある赤いゼリー。中に濃い芯、上に光。縮んで伸びて跳ねる。
static func _slime(pose: String) -> VoxelGrid:
	var g := VoxelGrid.new(Vector3i(40, 40, 24))
	var c := Color("e0483c")
	var wide := {"walk0": 1.10, "walk1": 0.98, "walk2": 0.90, "walk3": 0.98, "wind": 1.24, "hit": 0.86, "follow": 1.16, "hurt": 1.12}.get(pose, 1.0) as float
	var tall := {"walk0": 0.82, "walk1": 1.04, "walk2": 1.2, "walk3": 1.04, "wind": 0.62, "hit": 1.2, "follow": 0.72, "hurt": 0.86}.get(pose, 1.0) as float
	var fwd := {"walk1": 1.0, "walk2": 2.0, "walk3": 1.0, "wind": -2.0, "hit": 5.0, "follow": 2.5, "hurt": -3.0}.get(pose, 0.0) as float
	var mid := Vector2(19.5, 18.5)
	var r := 12.2 * wide
	var h := 10.5 * tall
	for i in 3:  # 下がふくらんだ、しずくの形
		var t := i / 2.0
		g.ell(Vector3(mid.x, mid.y + fwd * t * 0.6, 1.0 + h * (0.22 + 0.30 * t)), Vector3(r * (1.0 - 0.17 * t), r * (1.0 - 0.17 * t), h * (0.40 + 0.02 * t)), c)
	g.ell(Vector3(mid.x, mid.y - fwd * 0.2, 0.5), Vector3(r + 1.6, r + 1.2, 2.4), c)  # 床に広がるすそ
	var top := Vector3(mid.x, mid.y + fwd * 0.8, 1.0 + h * 0.62)
	g.paint(Vector3(mid.x, mid.y, 0.0), Vector3(r + 2, r + 2, 2.6), Color("b02c34"))  # すそは濃く
	g.paint(top + Vector3(-r * 0.36, -r * 0.05, h * 0.30), Vector3(r * 0.28, r * 0.24, h * 0.16), VoxelGrid.glow(Color("ffd9cf")))  # つや
	g.paint(top + Vector3(-r * 0.36, r * 0.42, h * 0.16), Vector3(1.4, 1.4, 1.4), VoxelGrid.glow(Color("ffd9cf")))
	# 顔：丸い面に沿って塗る（前から1段ずつ塗ると、斜めの面で目が切れ切れになる）
	var ez := 1.0 + h * 0.60
	var ey := mid.y + fwd * 0.6 + r * 0.72
	var dark := VoxelGrid.glow(Color("3a0c14"))
	for side: int in [-1, 1]:
		var ex := mid.x + side * r * 0.40
		if pose == "hurt":  # ＞＜
			for q: int in [-1, 0, 1]:
				g.paint(Vector3(ex + side * absf(q) * 1.6, ey, ez + q * 1.5), Vector3(0.9, 6.0, 0.8), dark)
		else:
			g.paint(Vector3(ex, ey, ez), Vector3(1.8, 3.6 if pose != "wind" else 2.2, 2.6 if pose != "wind" else 1.4), dark)
			g.paint(Vector3(ex - 0.7, ey - 1.0, ez + 1.3), Vector3(0.9, 1.6, 1.0), VoxelGrid.glow(Color("ffffff")))
	g.paint(Vector3(mid.x, ey + 2.5, ez - 2.6), Vector3(2.4 if pose != "hit" else 3.0, 3.0, 0.8 if pose != "hit" else 2.0), VoxelGrid.glow(Color("5a0f18")))
	return g

## 影：床からわき上がる黒い煙の人。長い爪と赤い目。足はなく、すそがゆらめく。
static func _shadow(pose: String) -> VoxelGrid:
	var g := VoxelGrid.new(Vector3i(40, 40, 38))
	var c := Color("262238")
	var f := maxi(_step(pose), 0)
	var lean := {"wind": -2.5, "hit": 5.0, "follow": 3.5, "hurt": -4.0}.get(pose, 1.0) as float
	var cx := 19.5
	var cy := 18.0
	var sway := sin(f * PI / 2.0) * 1.6
	g.limb(Vector3(cx, cy, 2.0), Vector3(cx + sway, cy + lean * 0.5, 10.0), 7.4, 5.4, c)
	g.limb(Vector3(cx + sway, cy + lean * 0.5, 10.0), Vector3(cx, cy + lean, 20.0), 5.4, 5.8, c)
	g.ell(Vector3(cx, cy, 0.5), Vector3(10.5, 8.5, 1.6), c.darkened(0.25))  # 床ににじむすそ
	for i in 4:
		var a := i * TAU / 4.0 + f * 0.5
		g.ell(Vector3(cx + cos(a) * 9.0, cy + sin(a) * 7.0, 0.5), Vector3(3.6, 3.0, 1.2), c.darkened(0.25))
	var head := Vector3(cx, cy + lean + 1.2, 24.5)
	g.ell(head, Vector3(6.4, 5.8, 5.4), c.lightened(0.05))
	for side: int in [-1, 1]:  # 後ろへ流れる角のような煙
		var root := head + Vector3(side * 4.2, -1.0, 3.0)
		var bend := root + Vector3(side * 2.4, -4.0, 2.6)
		g.limb(root, bend, 1.9, 1.3, c.lightened(0.05))
		g.limb(bend, bend + Vector3(side * 0.4 + sin(f * 1.6) * 0.8, -4.0, 3.4), 1.3, 0.4, c.lightened(0.1))
	var up := {"wind": 9.0, "hit": 1.0, "follow": -6.0, "hurt": 3.0}.get(pose, -2.0) as float
	var out := {"wind": 2.0, "hit": 10.0, "follow": 8.0, "hurt": 2.0}.get(pose, 5.0) as float
	for side: int in [-1, 1]:
		var sh := Vector3(cx + side * 5.5, cy + lean * 0.8, 18.5)
		var hand := sh + Vector3(side * (4.5 if pose != "hit" else 1.0), out, up)
		g.limb2(sh, hand, Vector3(side * 2.5, -1.0, 1.0), 1.9, 1.4, c.lightened(0.05))
		for q in 3:
			var d := Vector3(side * (q - 1) * 1.6, 3.4, -1.6 + (2.0 if pose == "wind" else 0.0))
			g.limb(hand + Vector3(side * (q - 1) * 1.1, 0.6, 0), hand + d, 0.7, 0.5, Color("8a7fb0"))
	var z := roundi(head.z)
	for side: int in [-1, 1]:
		var x0 := roundi(cx + side * 2.9 - (0.5 if side < 0 else 0.5))
		g.front_rect(x0 - 1, x0 + 1, z, z + 1, VoxelGrid.glow(Color("ff3b3b")), 18)
		g.front(x0 + side, z + 2, VoxelGrid.glow(Color("ff3b3b")), 18)
		g.front(x0, z, VoxelGrid.glow(Color("ffd2a0")), 18)
	return g

## 亡霊：頭からかぶった布。すそは波打って後ろへ流れ、短い両手を前へ垂らす。
static func _ghost(pose: String) -> VoxelGrid:
	var g := VoxelGrid.new(Vector3i(42, 44, 40))
	var c := Color("d3daf2")
	var f := maxi(_step(pose), 0)
	var cx := 20.5
	var cy := 22.0
	var lean := {"wind": -3.0, "hit": 5.0, "follow": 3.0, "hurt": -4.0}.get(pose, 0.0) as float
	g.lathe(Vector2(cx, cy - 1.5), [[6.0, 9.4], [23.0, 8.2]], c.darkened(0.12), 0.9)
	for i in 11:  # 布のひだ：すその長さがそろわず、波打って後ろへ流れる
		var a := i * TAU / 11.0
		var wave := sin(a * 3.0 + f * PI / 2.0)
		var from := Vector3(cx + cos(a) * 6.4, cy + lean * 0.6 + sin(a) * 5.6, 22.0)
		var to := Vector3(cx + cos(a) * (9.6 + wave * 0.7), cy - 3.0 + sin(a) * 8.6, 4.5 + wave * 1.8)
		g.limb(from, to, 2.4, 2.5, c)
		g.limb(to, to + Vector3(cos(a) * 0.6, -2.0, -3.0), 2.3, 0.6, c)
	g.ell(Vector3(cx, cy + lean * 0.7, 23.5), Vector3(8.4, 7.8, 8.6), c)
	g.limb(Vector3(cx, cy - 4 + lean * 0.7, 29.0), Vector3(cx + sin(f * PI / 2.0) * 1.5, cy - 9.0, 33.0), 2.6, 0.9, c)  # 頭の先の布
	var up := {"wind": 8.0, "hit": 3.0, "follow": -4.0, "hurt": 4.0}.get(pose, -1.0 + sin(f * PI / 2.0)) as float
	var out := {"wind": 3.0, "hit": 11.0, "follow": 9.0, "hurt": 1.0}.get(pose, 6.0) as float
	for side: int in [-1, 1]:
		var sh := Vector3(cx + side * 7.5, cy + lean * 0.5 + 2.0, 17.5)
		g.limb(sh, sh + Vector3(side * 2.0, out, up), 2.6, 1.7, c)
	var hz := 24
	var big := pose in ["wind", "hit"]
	for side: int in [-1, 1]:
		var x := cx + side * 3.4
		g.front_rect(floori(x) - (0 if side < 0 else 0), floori(x) + 1, hz - 2, hz + (1 if not big else 2), VoxelGrid.glow(Color("2c2a48")), 22)
		g.front(floori(x), hz + (1 if not big else 2), VoxelGrid.glow(Color("86d8ff")), 22)
	g.front_rect(19, 22, hz - (9 if big else 6), hz - 5, VoxelGrid.glow(Color("3d3a60")), 22)
	return g

## 火の玉：燃える玉。炎の房がゆらめき、怒った顔。構えるとふくらむ。
static func _fireball(pose: String) -> VoxelGrid:
	var g := VoxelGrid.new(Vector3i(38, 38, 40))
	var f := maxi(_step(pose), 0)
	var big := {"wind": 1.16, "hit": 1.1, "follow": 1.05, "hurt": 0.9}.get(pose, 1.0) as float
	var c := Vector3(18.5, 18.5, 12.0)
	var r := 9.2 * big
	for i in 9:  # 後ろと上へなびく炎（外は赤、中は黄）
		var a := i * TAU / 9.0 + 0.2
		var h := 4.5 + float(VoxelDraw.hash3(i, f, 3, 5)) + (2.0 if i % 3 == 0 else 0.0)
		var from := c + Vector3(cos(a) * r * 0.62, sin(a) * r * 0.55 - 1.0, r * 0.35)
		var to := from + Vector3(cos(a) * 1.5 + sin(f * 1.7 + i) * 1.6, -3.0 + sin(a) * 1.5, h)
		g.limb(from, to, 3.2, 0.5, VoxelGrid.glow(Color("e8421c")))
		g.limb(from + Vector3(0, 0, 0.5), from.lerp(to, 0.66), 2.2, 0.5, VoxelGrid.glow(Color("ff9a2a")))
	g.limb(c + Vector3(0, -2, 5), c + Vector3(sin(f * 1.6) * 2.0, -4, 15.0 * big), 5.0, 0.6, VoxelGrid.glow(Color("ff7a1e")))
	g.limb(c + Vector3(0, -1, 5), c + Vector3(sin(f * 1.6) * 1.2, -3, 11.0 * big), 3.4, 0.5, VoxelGrid.glow(Color("ffc23c")))
	g.ell(c, Vector3(r, r, r * 0.92), Color("f2561f"))
	g.ell(c + Vector3(0, 1.6, 0.8), Vector3(r * 0.86, r * 0.86, r * 0.76), Color("ff8a26"))
	g.paint(c + Vector3(0, r * 0.8, -1.0), Vector3(r * 0.75, r * 0.6, r * 0.6), VoxelGrid.glow(Color("ffc84a")))
	g.speckle(Color("f2561f"), Color("8a2414"), 6, 3)
	for side: int in [-1, 1]:
		for q in 4:  # つり上がった目
			var x := roundi(18.5 + side * (1.6 + q))
			g.front_rect(x, x, 11 + (q + 1) / 2, 12 + (q + 1) / 2 + (1 if q > 0 else 0), VoxelGrid.glow(Color("3a0d08")), 18)
	var m := 3 if pose in ["wind", "hit"] else 1
	g.front_rect(16, 21, 9 - m, 8, VoxelGrid.glow(Color("4a1008")), 18)
	if m > 1:
		g.front_rect(17, 20, 9 - m, 9 - m, VoxelGrid.glow(Color("ffe27a")), 18)
	return g

# ---------------------------------------------------------------- 人の形の敵

## ゴブリン：大きな頭ととがった長い耳、前かがみの小さな体、革の胸当て、とげのこん棒。
static func _goblin(pose: String) -> VoxelGrid:
	var g := VoxelGrid.new(Vector3i(48, 48, 44))
	var skin := Color("6fae48")
	var over := {"hand_r": Vector3(2.0, 3.5, -4.5)} if pose == "" else {}
	if pose == "wind":
		over = {"hand_r": Vector3(2.0, -4.0, 9.0)}
	var fg := Figure.new(g, {"skin": skin, "bare": true, "pants": Color("5a3d28"), "leg": 7.0, "torso": 9.0, "width": 5.6, "depth": 4.4, "belly": 1.12,
		"head_r": 6.8, "hunch": 2.5, "leg_r": 2.1, "arm_r": 1.8, "arm": 1.05}, pose, over)
	fg.legs()
	fg.torso(LEATHER)
	fg.skirt(Color("5a3d28"), Color("452d1e"), fg.hip_z - 3.0, 6.0, 5.2, fg.hip_z + 1.0)
	fg.belt(Color("3e2a1c"), GOLD)
	fg.upper()
	g.limb(fg.shoulder_l + Vector3(0, 2.6, 0.5), fg.chest + Vector3(4.0, 3.6, -2.0), 1.0, 1.0, Color("3e2a1c"))  # たすき
	fg.arms(skin, skin, -1, Color("4a3322"))
	# こん棒
	var d := {"": Vector3(0.25, 0.55, 1.0), "wind": Vector3(0.2, -0.9, 0.7), "hit": Vector3(-0.2, 1.0, 0.05), "follow": Vector3(-0.9, 0.7, -0.35), "hurt": Vector3(0.7, 0.2, 0.9)}.get(pose, Vector3(0.2, 0.7, 1.0)) as Vector3
	d = d.normalized()
	var h := fg.hand_r
	g.limb(h - d * 2.0, h + d * 6.0, 0.9, 1.3, WOOD.darkened(0.15))
	g.limb(h + d * 6.0, h + d * 11.0, 2.0, 2.9, WOOD)
	for i in 5:
		var a := i * TAU / 5.0
		var side := d.cross(Vector3(0.3, 0.2, 1)).normalized().rotated(d, a)
		g.limb(h + d * (7.5 + (i % 2) * 2.5) + side * 2.0, h + d * (7.5 + (i % 2) * 2.5) + side * 3.8, 0.8, 0.4, BONE)
	g.ell(fg.hand_r, Vector3.ONE * 2.0, skin)
	# 頭：横に広い顔、長い耳、大きな鼻、黄色い目、下のきば
	var hd := fg.head
	var r := fg.head_radius()
	for side: int in [-1, 1]:
		var root := hd + Vector3(side * r.x * 0.8, -0.5, 0.5)
		var tip := hd + Vector3(side * (r.x + 7.0), -3.0, 3.0 if pose != "hurt" else -2.0)
		g.limb(root, tip, 2.6, 0.6, skin)
		g.limb(root + Vector3(side * 1.0, 1.4, 0), root.lerp(tip, 0.6) + Vector3(0, 1.0, 0), 1.2, 0.5, Color("c98a6a"))
	g.ell(hd, Vector3(r.x * 1.06, r.y, r.z * 0.96), skin)
	g.ell(hd + Vector3(0, 1.4, -2.4), Vector3(r.x * 0.82, r.y * 0.86, r.z * 0.6), skin)
	g.ell(hd + Vector3(0, r.y + 0.6, -1.2), Vector3(1.5, 2.0, 1.4), skin.darkened(0.12))
	var z := roundi(hd.z)
	for side: int in [-1, 1]:
		var x0 := roundi(fg.cx + side * 3.0 - 1.0)
		g.front_rect(x0 - (1 if side < 0 else 0), x0 + (1 if side < 0 else 2), z, z + 1, VoxelGrid.glow(Color("ffe14a")), int(hd.y))
		g.front_rect(x0 + (1 if side < 0 else 0), x0 + (1 if side < 0 else 0), z, z + 1, VoxelGrid.glow(Color("2a1a10")), int(hd.y))
		g.front_rect(x0 - 1, x0 + 2, z + 2, z + 2, skin.darkened(0.4), int(hd.y))
	g.front_rect(20, 27, z - 4, z - 4, Color("3a1a18"), int(hd.y))
	for x in [21, 26]:
		g.front_rect(x, x, z - 4, z - 3, VoxelGrid.glow(BONE), int(hd.y))
	return g

## 射手：深いフードの盗賊。左手の弓を前に、構えると弦を引く。
static func _archer(pose: String) -> VoxelGrid:
	var g := VoxelGrid.new(Vector3i(48, 50, 46))
	var cloak := Color("c07c1c")
	var over := {}
	if pose in ["", "walk0", "walk1", "walk2", "walk3"]:
		over = {"hand_l": Vector3(0.0, 9.0, -3.5), "twist": 0.0}  # パズルでは弓を少し前に（向いている方が分かるように）
	elif pose == "wind":
		over = {"hand_l": Vector3(-3.5, 10.0, -0.5), "hand_r": Vector3(-2.5, 1.0, 0.0), "twist": -0.35, "lean": -1.0}
	elif pose in ["hit", "follow"]:
		over = {"hand_l": Vector3(-3.5, 10.0, -0.5), "hand_r": Vector3(2.0, -4.0, 0.5), "twist": -0.45, "lean": -1.5, "sink": 1.0}
	var fg := Figure.new(g, {"pants": Color("4a3a2c"), "boots": Color("33261c"), "leg": 8.0, "torso": 10.0, "width": 5.4, "head_r": 6.6, "arm": 1.0}, pose, over)
	fg.legs()
	fg.cape(cloak.darkened(0.15), cloak.darkened(0.35), 6.0, 5.0, 7.5)
	fg.torso(Color("6b4a2c"))
	fg.skirt(cloak, cloak.darkened(0.35), fg.hip_z - 3.0, 6.4, 5.4, fg.hip_z + 4.0)
	fg.belt(Color("3a281a"), GOLD)
	fg.upper()
	g.limb(fg.shoulder_r + Vector3(1.0, -4.5, 3.0), fg.chest + Vector3(-1.0, -5.0, -4.0), 1.9, 1.7, Color("5a3a22"))  # 矢筒
	for i in 3:
		g.limb(fg.shoulder_r + Vector3(0.0 + i * 1.0, -4.5, 3.5), fg.shoulder_r + Vector3(0.6 + i * 1.2, -4.8, 7.0), 0.55, 0.8, BONE)
	g.limb(fg.shoulder_l + Vector3(-0.5, 0, 0.5), fg.shoulder_r + Vector3(0.5, 0, 0.5), 3.0, 3.0, cloak)  # 肩のケープ
	fg.arms(cloak.darkened(0.12), Color("5a3a22"), -1, Color("4a3322"))
	# 弓（横に寝かせて、上から形が見えるように）
	var h := fg.hand_l
	var drawn := pose == "wind"
	var pull := 0.0 if not drawn else 1.0
	var tips := []
	for i in 25:
		var t := (i - 12) / 12.0
		var at := h + Vector3(t * 9.5, 1.5 - (3.6 + pull * 1.6) * t * t, t * 3.5)
		g.limb(at, at, 0.9 if absf(t) < 0.8 else 0.7, 0.7, WOOD if absf(t) > 0.18 else Color("4a3322"))
		if i == 0 or i == 24:
			tips.append(at)
	var nock: Vector3 = fg.hand_r + Vector3(0.0, 0.8, 0.2) if drawn else (tips[0] + tips[1]) * 0.5
	g.limb(tips[0], nock, 0.5, 0.5, VoxelGrid.glow(Color("f1e6c8")))
	g.limb(tips[1], nock, 0.5, 0.5, VoxelGrid.glow(Color("f1e6c8")))
	if drawn:
		var tip := h + Vector3(0.5, 5.0, 0.8)
		g.limb(nock + Vector3(0, 0, 0.8), tip, 0.6, 0.6, Color("c08a50"))
		g.limb(tip, tip + Vector3(0, 2.0, 0), 1.1, 0.5, STEEL)
	# フード：顔は影の中、目だけ光る
	var hd := fg.head
	var r := fg.head_radius()
	g.ell(hd + Vector3(0, 0.5, -0.5), r * 0.96, Color("2a1c1c"))
	g.ell(hd + Vector3(0, -0.6, 0.4), r + Vector3(1.0, 1.0, 1.0), cloak, Vector4(0, -1, 0.35, -(hd.y + 1.8) + 0.35 * hd.z))
	g.ell(hd + Vector3(0, 0.2, 0.6), r + Vector3(1.0, 1.0, 1.0), cloak, Vector4(0, 0, 1, hd.z + 2.6))
	g.limb(hd + Vector3(0, -4.0, 4.0), hd + Vector3(0, -8.5, 3.0), 3.2, 0.8, cloak)
	g.ell(hd + Vector3(0, 1.0, -4.6), Vector3(5.4, 5.0, 2.0), Color("8a2f2a"))  # 口もとの布
	fg.eyes(Color("ffcf5a"), NONE, -0.2, 0.4, 2)
	return g

## 盾持ち：重い鎧とかぶと。体を隠す大盾を前に、片手剣。
static func _shield(pose: String) -> VoxelGrid:
	var g := VoxelGrid.new(Vector3i(50, 52, 48))
	var over := {"hand_l": Vector3(-4.5, 7.5, -4.0), "twist": 0.0}
	match pose:
		"wind":
			over = {"hand_l": Vector3(-2.0, 5.0, -4.0), "hand_r": Vector3(3.0, -5.0, 6.0), "twist": -0.45}
		"hit":
			over = {"hand_l": Vector3(-1.0, 6.0, -4.0), "hand_r": Vector3(-1.0, 10.0, -1.0), "twist": 0.45}
		"follow":
			over = {"hand_l": Vector3(0.0, 4.0, -4.5), "hand_r": Vector3(-5.0, 8.0, -6.0), "twist": 0.6}
		"hurt":
			over = {"hand_l": Vector3(2.0, 5.0, -2.0)}
	var fg := Figure.new(g, {"pants": DARK_IRON, "boots": DARK_IRON.darkened(0.15), "leg": 7.5, "torso": 11.0, "width": 6.6, "depth": 5.0, "head_r": 6.4,
		"leg_r": 2.5, "arm_r": 2.2}, pose, over)
	fg.legs()
	fg.torso(IRON)
	fg.skirt(Color("9a3540"), Color("6a2230"), fg.hip_z - 3.5, 7.0, 6.0, fg.hip_z + 1.0)
	fg.belt(Color("3a3038"), GOLD)
	fg.arms(DARK_IRON, IRON.darkened(0.1), -1, IRON)
	fg.pauldrons(IRON, 3.3, GOLD.darkened(0.15))
	var sd := {"": Vector3(0.25, 0.5, 1.0), "wind": Vector3(0.3, -0.8, 1.0), "hit": Vector3(-0.1, 1.0, 0.1), "follow": Vector3(-1.0, 0.5, -0.2), "hurt": Vector3(0.8, 0.2, 0.8)}.get(pose, Vector3(0.3, 0.5, 1.0)) as Vector3
	fg.blade(fg.hand_r, sd, 9.0, 1.4, STEEL, GOLD.darkened(0.1))
	# かぶと：目のすき間と赤い房
	var hd := fg.head
	var r := fg.head_radius()
	g.ell(hd, r + Vector3(0.6, 0.6, 0.8), IRON)
	g.ell(hd + Vector3(0, 0, -2.6), Vector3(r.x + 1.0, r.y + 1.0, 2.0), IRON.darkened(0.12))
	var z := roundi(hd.z)
	g.front_rect(roundi(fg.cx - 5), roundi(fg.cx + 5), z - 1, z + 1, VoxelGrid.glow(Color("1c1a26")), int(hd.y))
	g.front_rect(roundi(fg.cx - 0.6), roundi(fg.cx + 0.6), z - 4, z + 4, GOLD, int(hd.y))
	for side: int in [-1, 1]:
		var x := roundi(fg.cx + side * 3.0)
		g.front_rect(x, x + (1 if side > 0 else 0), z, z, VoxelGrid.glow(Color("ffb84a")), int(hd.y))
	for i in 9:
		var t := i / 8.0
		g.ell(hd + Vector3(0, 4.0 - t * 11.0, r.z + 2.2 - t * t * 6.0), Vector3(1.3, 1.6, 2.0), Color("c23a44"))
	# 大盾：木の板に鉄の枠、真ん中に金の丸
	var turn := {"wind": 0.35, "follow": 0.5, "hurt": 0.6}.get(pose, 0.0) as float
	var b := Basis(Vector3(0, 0, 1), turn) * Basis(Vector3(1, 0, 0), -0.10)
	var at := fg.hand_l + Vector3(3.0 if pose in ["", "walk0", "walk1", "walk2", "walk3", "hit"] else 0.0, 2.5, 0.5)
	at.z = maxf(at.z, 12.5)
	g.box(at, Vector3(10.0, 1.1, 11.0), IRON, b, 3.5)
	g.box(at + b * Vector3(0, 0.7, 0), Vector3(8.4, 1.0, 9.4), Color("a8743e"), b, 3.0)
	for i in [-1, 1]:
		g.box(at + b * Vector3(i * 2.9, 1.4, 0), Vector3(0.45, 0.6, 9.0), Color("7a5028"), b)
	g.box(at + b * Vector3(0, 1.5, 0), Vector3(8.6, 0.7, 1.2), IRON, b)
	g.ell(at + b * Vector3(0, 1.8, 0), Vector3(3.2, 1.8, 3.2), GOLD)
	return g

## 槍兵：青い服の兵。つばのある鉄かぶと、両手で長い槍。構えると引き、まっすぐ突く。
static func _spear(pose: String) -> VoxelGrid:
	var g := VoxelGrid.new(Vector3i(46, 72, 46))
	var cloth := Color("3f66a4")
	var slide := 0.0
	var over := {"hand_l": Vector3(-6.5, 7.0, -4.0), "hand_r": Vector3(-0.5, 1.0, -5.0), "twist": -0.25}
	match pose:
		"wind":
			over = {"hand_l": Vector3(-6.0, 5.0, -3.0), "hand_r": Vector3(0.0, -5.0, -2.5), "twist": -0.55, "lean": -2.0}
			slide = -5.0
		"hit":
			over = {"hand_l": Vector3(-6.0, 10.0, -3.0), "hand_r": Vector3(-0.5, 7.0, -3.5), "twist": 0.2}
			slide = 5.0
		"follow":
			over = {"hand_l": Vector3(-6.0, 9.0, -4.0), "hand_r": Vector3(-0.5, 5.5, -4.5), "twist": 0.1}
			slide = 3.0
		"hurt":
			over = {}
	var fg := Figure.new(g, {"pants": Color("3a3f55"), "boots": Color("4a3020"), "leg": 8.0, "torso": 10.0, "width": 5.6, "head_r": 6.4}, pose, over)
	fg.legs()
	fg.torso(cloth)
	fg.skirt(cloth, GOLD.darkened(0.1), fg.hip_z - 3.5, 6.8, 5.4, fg.hip_z + 2.0)
	fg.belt(Color("4a3020"), GOLD)
	fg.upper()
	g.paint(fg.chest + Vector3(0, 4, 0.5), Vector3(4.0, 3.0, 4.5), IRON)
	fg.arms(cloth.lightened(0.08), Color("e8b890"), -1, IRON)
	fg.pauldrons(IRON, 2.6)
	var hd := fg.head
	var r := fg.head_radius()
	fg.face(Color("eebc94"))
	fg.eyes(Color("2b2140"), NONE, -0.8)
	fg.mouth(Color("7a3a30"), 1, -4.6)
	fg.upper()
	g.ell(hd + Vector3(0, 0, 1.2), r + Vector3(0.9, 0.9, 0.9), IRON, Vector4(0, 0, 1, hd.z + 2.2))
	g.ell(hd + Vector3(0, 0, 0.6), r + Vector3(0.9, 0.9, 0.9), IRON, Vector4(0, -1, 0, -(hd.y - 1.0)))
	g.lathe(Vector2(hd.x, hd.y - 1.0), [[hd.z + 2.2, r.x + 1.6], [hd.z + 3.2, r.x + 1.1]], IRON.lightened(0.1), 0.95)
	g.limb(hd + Vector3(0, 0, r.z + 1.6), hd + Vector3(0, 0, r.z + 4.0), 1.0, 0.6, GOLD)
	# 槍
	var h := fg.hand_r
	var d := (fg.hand_l + Vector3(0, 0, 0.4) - h).normalized() if pose != "hurt" else Vector3(0.4, 0.6, 0.7).normalized()
	d = Vector3(d.x * 0.25, d.y, d.z * 0.5).normalized()
	var base := h + d * (slide * 0.3)
	g.limb(base - d * 9.0, base + d * 19.0, 0.9, 0.9, WOOD)
	g.limb(base + d * 18.0, base + d * 20.0, 1.7, 1.7, Color("c23a44"))
	var bs := Basis(Vector3(1, 0, 0), d, Vector3(1, 0, 0).cross(d).normalized())
	for i in 7:
		var t := i / 6.0
		g.box(base + d * (20.5 + t * 6.0), Vector3(2.4 * (1.0 - t) + 0.4, 0.8, 0.8), STEEL, bs)
	g.ell(fg.hand_l, Vector3.ONE * 2.0, Color("e8b890"))
	g.ell(fg.hand_r, Vector3.ONE * 2.0, Color("e8b890"))
	return g

## 投石兵：太い腕と大きな腹の大男。毛皮をまとい、岩を抱える。構えると頭の上へ、投げると両手が前へ。
static func _lobber(pose: String) -> VoxelGrid:
	var g := VoxelGrid.new(Vector3i(52, 56, 56))
	var skin := Color("c08a62")
	var fur := Color("77573c")
	var over := {"hand_l": Vector3(-3.0, 7.5, -4.5), "hand_r": Vector3(-3.0, 7.5, -4.5), "lean": -1.0, "twist": 0.0}
	match pose:
		"wind":
			over = {"hand_l": Vector3(-1.0, -1.5, 11.0), "hand_r": Vector3(-1.0, -1.5, 11.0), "twist": 0.0, "lean": -3.0}
		"hit":
			over = {"hand_l": Vector3(-2.0, 10.0, 1.0), "hand_r": Vector3(-2.0, 10.0, 1.0), "twist": 0.0, "lean": 5.0}
		"follow":
			over = {"hand_l": Vector3(0.0, 8.0, -7.0), "hand_r": Vector3(0.0, 8.0, -7.0), "twist": 0.0, "lean": 5.0, "sink": 3.0}
	var fg := Figure.new(g, {"skin": skin, "bare": true, "pants": Color("4a3626"), "leg": 7.5, "torso": 13.0, "width": 8.2, "depth": 6.2, "belly": 1.12,
		"head_r": 6.0, "leg_r": 3.0, "arm_r": 2.7, "arm": 1.15, "gap": 4.2, "hunch": 1.0}, pose, over)
	fg.legs()
	fg.torso(skin)
	fg.skirt(fur, fur.darkened(0.3), fg.hip_z - 3.5, 9.4, 8.6, fg.hip_z + 2.0)
	fg.belt(Color("33241a"), BONE)
	fg.upper()
	g.ell(fg.chest + Vector3(0, -1.0, 6.0), Vector3(10.2, 6.8, 4.0), fur)  # 肩の毛皮
	g.speckle(fur, fur.darkened(0.28), 4, 2)
	fg.arms(skin, skin, -1, Color("4a3322"))
	var hd := fg.head
	var r := fg.head_radius()
	g.ell(hd, r, skin)
	g.ell(hd + Vector3(0, 2.0, -3.0), Vector3(r.x * 0.9, r.y * 0.8, 2.8), skin)  # 大きなあご
	g.ell(hd + Vector3(0, -1.0, 2.0), r + Vector3(0.7, 0.7, 0.2), Color("4a2f20"), Vector4(0, 0, 1, hd.z + 2.6))
	g.limb(hd + Vector3(0, -2, r.z + 1.5), hd + Vector3(0, -6, r.z + 4.0), 1.9, 0.9, Color("4a2f20"))  # まげ
	var z := roundi(hd.z)
	for side: int in [-1, 1]:
		var x := roundi(fg.cx + side * 2.6 - 0.5)
		g.front_rect(x, x + 1, z - 1, z, VoxelGrid.glow(Color("fff2c8")), int(hd.y))
		g.front(x + (1 if side < 0 else 0), z - 1, VoxelGrid.glow(Color("2a1a10")), int(hd.y))
		g.front_rect(x - 1, x + 2, z + 1, z + 1, Color("3a2418"), int(hd.y))
		g.front_rect(roundi(fg.cx + side * 2.6), roundi(fg.cx + side * 2.6), z - 5, z - 3, VoxelGrid.glow(BONE), int(hd.y))
	g.front_rect(roundi(fg.cx - 3), roundi(fg.cx + 3), z - 5, z - 5, Color("5a2a20"), int(hd.y))
	if not pose in ["hit", "follow", "hurt"]:
		var at := (fg.hand_l + fg.hand_r) * 0.5 + (Vector3(0, 0, 4.0) if pose == "wind" else Vector3(0, 2.5, 1.5))
		var rock := Color("8d9099")
		g.ell(at, Vector3(7.4, 6.4, 5.6) if pose == "wind" else Vector3(6.6, 5.4, 5.2), rock)
		g.ell(at + Vector3(2.5, 1.0, 1.5), Vector3(4.6, 4.6, 4.4), rock)
		g.speckle(rock, rock.darkened(0.2), 5, 2)
		g.ell(fg.hand_l, Vector3.ONE * 2.7, skin)
		g.ell(fg.hand_r, Vector3.ONE * 2.7, skin)
	return g

## 魔術師：つばの広いとんがり帽子、長い白ひげ、星のふちの衣、玉の光る杖。
static func _mage(pose: String) -> VoxelGrid:
	var g := VoxelGrid.new(Vector3i(48, 48, 58))
	var robe := Color("6440a0")
	var over := {"hand_r": Vector3(2.0, 4.5, -3.0)}
	match pose:
		"wind":
			over = {"hand_l": Vector3(2.0, 5.0, 3.0), "hand_r": Vector3(1.5, 0.0, 6.0), "twist": -0.2, "lean": -1.5}
		"hit":
			over = {"hand_l": Vector3(3.0, 7.0, 0.0), "hand_r": Vector3(-0.5, 9.0, 1.0), "twist": 0.3, "lean": 2.5}
		"follow":
			over = {"hand_l": Vector3(3.0, 4.0, -3.0), "hand_r": Vector3(0.0, 8.0, -2.0), "twist": 0.2, "lean": 1.5}
	var fg := Figure.new(g, {"pants": robe, "boots": Color("3a2a4a"), "leg": 8.0, "torso": 10.0, "width": 5.0, "head_r": 5.8, "hunch": 0.8}, pose, over)
	fg.legs()
	fg.skirt(robe, GOLD, 1.0, 8.4, 5.4, fg.hip_z + 5.0)
	fg.torso(robe)
	fg.belt(GOLD.darkened(0.1))
	fg.arms(robe.lightened(0.05), Color("e2c4ac"))
	fg.upper()
	for side in 2:  # 広いそで口
		var a := fg.shoulder_l if side == 0 else fg.shoulder_r
		var b := fg.hand_l if side == 0 else fg.hand_r
		g.limb(b.lerp(a, 0.5), b.lerp(a, 0.16), 2.0, 2.9, robe.lightened(0.05))
		g.limb(b.lerp(a, 0.16), b.lerp(a, 0.14), 2.7, 2.7, GOLD.darkened(0.15))
		g.ell(b, Vector3.ONE * 1.9, Color("e2c4ac"))
	var hd := fg.head
	var r := fg.head_radius()
	fg.face(Color("e2c4ac"), Color("9fe8ff"))
	# 白ひげ
	fg.upper()
	var beard := Color("ece8f0")
	g.limb(hd + Vector3(0, r.y * 0.7, -3.0), hd + Vector3(0, r.y * 0.9, -9.0), 3.4, 1.0, beard)
	g.ell(hd + Vector3(0, r.y * 0.6, -2.6), Vector3(r.x * 0.86, 2.6, 1.9), beard)
	# 帽子：つば・帯・折れた先
	var hz := hd.z + 2.4
	g.lathe(Vector2(hd.x, hd.y), [[hz, 10.6], [hz + 1.2, 9.6]], robe.darkened(0.1), 0.95)
	g.lathe(Vector2(hd.x, hd.y), [[hz + 1.2, 6.6], [hz + 3.0, 6.0]], GOLD, 0.95)
	g.lathe(Vector2(hd.x, hd.y), [[hz + 3.0, 6.0], [hz + 10.0, 2.9]], robe, 0.95)
	var bend := {"hit": -6.0, "wind": 1.0, "hurt": 4.0}.get(pose, -3.5) as float
	g.limb(Vector3(hd.x, hd.y, hz + 9.5), Vector3(hd.x + 1.5, hd.y + bend, hz + 14.0), 2.8, 0.8, robe)
	# 杖
	var h := fg.hand_r
	var d := {"wind": Vector3(0.15, -0.35, 1.0), "hit": Vector3(0.0, 0.85, 0.6), "follow": Vector3(0.0, 0.7, 0.8), "hurt": Vector3(0.5, 0.1, 1.0)}.get(pose, Vector3(0.05, 0.12, 1.0)) as Vector3
	d = d.normalized()
	var low := h - d * minf(12.0, (h.z - 0.5) / maxf(d.z, 0.3))
	var top := h + d * 14.0
	g.limb(low, top, 0.95, 1.1, WOOD.darkened(0.15))
	for i in 3:
		var a := i * TAU / 3.0
		g.limb(top, top + d * 4.5 + Vector3(cos(a) * 2.6, sin(a) * 2.6, 0), 1.0, 0.6, WOOD.darkened(0.15))
	var lit := pose in ["wind", "hit"]
	g.ell(top + d * 4.0, Vector3.ONE * (3.6 if lit else 2.7), VoxelGrid.glow(Color("7fd4ff")))
	g.ell(top + d * 4.0 + Vector3(-0.8, 0.8, 1.0), Vector3.ONE * (1.9 if lit else 1.2), VoxelGrid.glow(Color("f0fcff")))
	g.ell(h, Vector3.ONE * 1.9, Color("e2c4ac"))
	return g

## 黒騎士：黒い鎧、角のあるかぶと、破れたマント、両手の大剣。
static func _dark_knight(pose: String) -> VoxelGrid:
	var g := VoxelGrid.new(Vector3i(60, 60, 58))
	return knight(g, pose, {"armor": Color("454258"), "trim": Color("8d86ac"), "cloth": Color("5a2440"), "cloth_dark": Color("38162a"),
		"glow": Color("c98aff"), "s": 1.12, "blade": 17.0, "blade_w": 1.9, "steel": Color("a9adc6")})

## 鎧の騎士（黒騎士と、ボスの廃城の主・闇の王）。
static func knight(g: VoxelGrid, pose: String, c: Dictionary) -> VoxelGrid:
	var armor: Color = c["armor"]
	var trim: Color = c["trim"]
	var s: float = c["s"]
	var over := {"hand_r": Vector3(1.0, 5.5, -5.0), "hand_l": Vector3(1.5, 1.0, -7.4)}
	var d := Vector3(0.35, 0.55, 1.0) if s < 1.5 else Vector3(0.95, 0.5, 0.42)
	match pose:
		"walk0", "walk1", "walk2", "walk3":
			over = {"hand_r": Vector3(1.0, 4.5 + (1.0 if pose == "walk0" else (-1.0 if pose == "walk2" else 0.0)), -5.4)}
		"wind":
			over = {"hand_r": Vector3(1.0, -4.0, 9.0), "hand_l": Vector3(-7.5, -1.0, 8.0)}
			d = Vector3(0.25, -1.0, 0.75)
		"hit":
			over = {"hand_r": Vector3(-2.0, 9.5, -1.0), "hand_l": Vector3(-7.0, 7.5, -1.0)}
			d = Vector3(-0.15, 1.0, 0.0)
		"follow":
			over = {"hand_r": Vector3(-7.0, 7.0, -7.0), "hand_l": Vector3(-1.0, 6.0, -6.0)}
			d = Vector3(-1.0, 0.55, -0.12)
		"thrust":
			over = Figure.POSES["hit"].duplicate()
			over["hand_r"] = Vector3(-3.0, 11.0, -3.0)
			d = Vector3(0, 1, 0)
		"cast":
			over = {"hand_l": Vector3(1.0, 8.0, 5.0), "hand_r": Vector3(2.0, -2.0, -5.0)}
			d = Vector3(0.6, -0.3, -0.35)
		"hurt":
			d = Vector3(0.9, 0.2, 0.6)
		"kneel":
			over = {"hand_r": Vector3(-3.0, 7.0, -3.0), "hand_l": Vector3(0.0, 4.0, -7.0), "lean": 4.0, "head": Vector2(1.5, -1.0)}
			d = Vector3(0, 0.05, -1.0)
	var fg := Figure.new(g, {"pants": armor.darkened(0.2), "boots": armor, "leg": 9.0, "torso": 12.0, "width": 6.6, "depth": 4.8, "head_r": 6.0,
		"leg_r": 2.5, "arm_r": 2.2, "s": s, "back": -1.0}, pose, over)
	fg.legs()
	fg.lower()
	for side in 2:  # ひざ当て
		var f: Vector2 = fg.p["foot_l"] if side == 0 else fg.p["foot_r"]
		g.ell(Vector3(fg.cx + (-3.1 if side == 0 else 3.1) * s, fg.cy + (f.x * 0.5 + 2.2) * s, 5.5 * s), Vector3(2.4, 1.8, 2.4) * s, trim)
	fg.cape(c["cloth"], c["cloth_dark"], 2.0 * s, 6.5, 9.5)
	fg.torso(armor)
	fg.skirt(armor.darkened(0.1), trim, fg.hip_z - 3.5 * s, 8.0 * s, 6.4 * s, fg.hip_z + 1.5 * s)
	fg.belt(c["cloth"], c["glow"])
	fg.upper()
	g.ell(fg.chest + Vector3(0, 1.4 * s, 2.0 * s), Vector3(5.6, 4.2, 4.2) * s, armor.lightened(0.08))  # 胸当て
	var gem := fg.chest + Vector3(0, 5.4 * s, 2.2 * s)
	g.paint(gem, Vector3(1.8, 2.5, 2.6) * s, VoxelGrid.glow(c["glow"]))
	fg.arms(armor.darkened(0.15), trim.darkened(0.1), -1, armor.lightened(0.05))
	fg.pauldrons(armor.lightened(0.06), 3.7, trim)
	for side in 2:  # 肩のとげ
		var a := fg.shoulder_l if side == 0 else fg.shoulder_r
		var o := -1.0 if side == 0 else 1.0
		g.limb(a + Vector3(o * 2.5, 0, 2.5) * s, a + Vector3(o * 5.0, -1.0, 7.0) * s, 1.3 * s, 0.5, trim)
	# かぶと：目のすき間が光る。後ろへ反る角
	var hd := fg.head
	var r := fg.head_radius()
	for side: int in ([-1, 1] if not c.has("plume") else []):
		var root := hd + Vector3(side * r.x * 0.8, -1.0 * s, r.z * 0.4)
		var mid := root + Vector3(side * 4.0, -1.5, 3.0) * s
		g.limb(root, mid, 1.8 * s, 1.4 * s, trim)
		g.limb(mid, mid + Vector3(side * 0.6, -1.0, 6.0) * s, 1.4 * s, 0.5, trim)
	g.ell(hd, r + Vector3(0.7, 0.7, 1.0), armor.lightened(0.03))
	g.limb(hd + Vector3(0, r.y * 0.4, r.z + 0.6), hd + Vector3(0, -r.y, r.z * 0.4), 1.2 * s, 1.2 * s, trim)
	g.ell(hd + Vector3(0, 1.4 * s, -3.4 * s), Vector3(r.x * 0.85, r.y * 0.85, 2.4 * s), armor.lightened(0.1))  # あご当て
	if c.has("plume"):  # 後ろへ流れる房
		for i in 14:
			var t := i / 13.0
			g.ell(hd + Vector3(0, (3.0 - t * 14.0) * s, r.z + (2.6 - t * t * 10.0) * s), Vector3(1.4, 2.0, 2.6) * s, c["plume"])
	if c.has("crown"):  # とがった冠
		for i in 26:
			var a := i * TAU / 26.0
			var h := (1.6 + (4.6 if i % 5 == 0 else 0.0)) * s
			g.box(hd + Vector3(cos(a) * (r.x + 0.8), sin(a) * (r.y + 0.8), r.z * 0.45 + h * 0.5), Vector3(1.0, 1.0, h * 0.5), GOLD.lerp(trim, 0.35))
	var z := roundi(hd.z)
	var lim := int(hd.y)
	g.front_rect(roundi(hd.x - 4.6 * s), roundi(hd.x + 4.6 * s), z - 1, z + (1 if s < 1.4 else 2), VoxelGrid.glow(Color("120e1a")), lim)
	for side: int in [-1, 1]:
		var x := roundi(hd.x + side * 2.7 * s)
		g.front_rect(x - 1, x + 1, z, z, VoxelGrid.glow(c["glow"]), lim)
		g.front(x + side, z + 1, VoxelGrid.glow(c["glow"]), lim)
		g.front(x, z, VoxelGrid.glow(Color("fff4ff")), lim)
	fg.blade(fg.hand_r, d, c["blade"], c["blade_w"], c["steel"], trim, Color("3a2430"))
	fg.upper()
	g.ell(fg.hand_r, Vector3.ONE * 2.4 * s, trim.darkened(0.1))
	return g

# ---------------------------------------------------------------- 獣と虫

## 4本足の足。hips は [x, y, z] の付け根（左前・右前・左後・右後）。歩くときは対角の足をそろえて出す。
static func beast_legs(g: VoxelGrid, hips: Array, pose: String, r: float, c: Color, hoof: Color, reach := 4.0, crouch := 0.0) -> void:
	var k := _step(pose)
	for i in 4:
		var hip: Vector3 = hips[i] - Vector3(0, 0, crouch)
		var diag := i == 0 or i == 3
		var y := 0.0
		var up := 0.0
		if k >= 0:
			var phase := k if diag else (k + 2) % 4
			y = [reach, 0.0, -reach, 0.0][phase]
			up = [0.0, 0.0, 0.8, 2.6][phase]
		elif pose == "wind":
			y = 2.0 if i < 2 else 1.0
		elif pose == "hit":
			y = reach + 2.5 if i < 2 else -reach - 1.5
			up = 3.0 if i < 2 else 0.6
		elif pose == "follow":
			y = reach if i < 2 else -reach * 0.5
		elif pose == "hurt":
			y = 2.5 if i < 2 else 1.5
		var foot := Vector3(hip.x, hip.y + y, up + r * 0.7)
		var bend := Vector3(0, -1.6 if i >= 2 else 0.9, 0.0)
		g.limb2(hip, foot + Vector3(0, 0, 0.6), bend, r * 1.35, r * 0.85, c)
		g.ell(foot + Vector3(0, 0.6, -0.1), Vector3(r, r * 1.35, r * 0.8), hoof)

## イノシシ：盛り上がった肩、たてがみ、曲がった大きなきば。構えると頭を下げ、地面をける。
static func _boar(pose: String) -> VoxelGrid:
	var g := VoxelGrid.new(Vector3i(40, 60, 36))
	var fur := Color("7d5636")
	var dark := Color("4a3022")
	var k := _step(pose)
	var bob := 1.2 if k in [1, 3] else 0.0
	var cx := 19.5
	var drop := {"wind": 3.0, "hit": 2.0, "follow": 1.0}.get(pose, 0.0) as float
	var hz := 11.5 + bob
	beast_legs(g, [Vector3(cx - 5.5, 34, hz - 2), Vector3(cx + 5.5, 34, hz - 2), Vector3(cx - 5.0, 17, hz - 2), Vector3(cx + 5.0, 17, hz - 2)], pose, 2.0, dark, Color("2a1c16"), 4.5)
	g.ell(Vector3(cx, 17.5, hz + 0.5), Vector3(8.0, 9.0, 7.2), fur)  # 尻
	g.ell(Vector3(cx, 25.0, hz + 0.5), Vector3(8.4, 10.0, 7.4), fur)
	g.ell(Vector3(cx, 32.0, hz + 2.6 - drop * 0.3), Vector3(9.4, 8.6, 8.6), fur)  # 盛り上がった肩
	g.paint(Vector3(cx, 25, 3.0), Vector3(8, 18, 5), Color("a27a54"))
	for i in 12:  # たてがみ
		var t := i / 11.0
		var y := lerpf(36.0, 14.0, t)
		var z := hz + lerpf(11.0, 7.0, t) - drop * (1.0 - t) * 0.4
		g.limb(Vector3(cx, y, z - 1.5), Vector3(cx, y - 2.5, z + (3.4 if pose != "wind" else 5.0) * (1.0 - t * 0.5)), 1.5, 0.6, dark)
	g.limb(Vector3(cx, 9.5, hz + 2), Vector3(cx + 2.0, 6.0, hz + (5 if k in [0, 2] else 2)), 0.9, 0.6, dark)  # しっぽ
	g.ell(Vector3(cx + 2.0, 5.5, hz + (5 if k in [0, 2] else 2)), Vector3(1.5, 1.5, 1.8), dark)
	# 頭
	var hd := Vector3(cx, 41.0 + (2.0 if pose == "hit" else 0.0), hz + 1.0 - drop * 1.3 + (2.5 if pose == "follow" else 0.0))
	g.ell(hd, Vector3(6.6, 6.6, 6.2), fur)
	g.limb(hd + Vector3(0, 3, -1.0), hd + Vector3(0, 9.0, -2.4), 4.6, 3.2, fur.darkened(0.08))
	g.ell(hd + Vector3(0, 11.2, -2.2), Vector3(3.6, 1.8, 3.0), Color("d29a86"))
	for side: int in [-1, 1]:
		g.front_rect(roundi(cx + side * 1.6), roundi(cx + side * 1.6), roundi(hd.z - 3), roundi(hd.z - 2), VoxelGrid.glow(Color("5a2a28")), 40)
		var root := hd + Vector3(side * 3.4, 7.0, -3.4)
		var mid := root + Vector3(side * 2.8, 2.4, 0.4)
		g.limb(root, mid, 1.4, 1.2, BONE)
		g.limb(mid, mid + Vector3(side * 0.2, 1.4, 4.4), 1.2, 0.4, BONE)
		g.limb(hd + Vector3(side * 4.6, -2.0, 4.0), hd + Vector3(side * 7.4, -3.4, 7.0), 2.0, 0.6, dark)  # 耳
		for q in 3:  # 怒った目
			g.dot(hd + Vector3(side * (3.0 + q * 0.9), 5.4 - q * 0.6, 2.6 + q * 0.5), VoxelGrid.glow(Color("ffd24a")))
			g.dot(hd + Vector3(side * (3.0 + q * 0.9), 5.6 - q * 0.6, 1.8 + q * 0.4), VoxelGrid.glow(Color("c02a1a")))
	return g

## 狼：細い足と深い胸、ふさふさの首まわりと尾。走ると体が伸び縮みし、かむと口が開く。
static func _wolf(pose: String) -> VoxelGrid:
	var g := VoxelGrid.new(Vector3i(38, 68, 40))
	var fur := Color("757c8c")
	var pale := Color("b9c0ca")
	var dark := Color("454a5a")
	var k := _step(pose)
	var cx := 18.5
	var bob: float = [0.0, 1.5, 0.0, 1.5][k] if k >= 0 else 0.0
	var arch: float = [0.0, 1.8, 0.0, 1.8][k] if k >= 0 else (2.5 if pose == "wind" else 0.0)
	var low := {"wind": 3.5, "hit": -1.0}.get(pose, 0.0) as float
	var hz := 14.5 + bob - low * 0.6
	beast_legs(g, [Vector3(cx - 4.0, 39, hz - 1.5), Vector3(cx + 4.0, 39, hz - 1.5), Vector3(cx - 5.2, 21, hz - 1.0), Vector3(cx + 5.2, 21, hz - 1.0)], pose, 1.6, fur.darkened(0.12), dark, 6.0)
	g.ell(Vector3(cx, 21.5, hz + 0.6 + (1.5 if pose == "wind" else 0.0)), Vector3(7.2, 6.0, 5.8), fur)
	g.ell(Vector3(cx, 29.0, hz + 0.8 + arch), Vector3(4.6, 9.0, 4.8), fur)
	g.ell(Vector3(cx, 38.0, hz + 1.0), Vector3(7.4, 7.0, 6.8), fur)
	g.paint(Vector3(cx, 30, hz - 5), Vector3(6, 18, 4.4), pale)
	g.paint(Vector3(cx, 27, hz + 6.5 + arch), Vector3(2.2, 13, 4.0), dark)
	g.ell(Vector3(cx, 43.0, hz + 3.4 - low * 0.4), Vector3(6.4, 4.6, 6.2), pale)  # 首の毛
	for i in 7:
		var a := i * PI / 6.0
		g.limb(Vector3(cx + cos(a) * 4.5, 42.0, hz + 3.4 + sin(a) * 4.0), Vector3(cx + cos(a) * 7.0, 39.0, hz + 3.4 + sin(a) * 6.6), 1.8, 0.5, fur)
	# 尾
	var wag := [2.5, 0.0, -2.5, 0.0][k] as float if k >= 0 else 0.0
	var tail_z := {"wind": -5.0, "hit": 3.0, "hurt": -6.0}.get(pose, 5.0) as float  # ふだんは上げている（後ろから見て狼と分かるように）
	var t0 := Vector3(cx, 15.5, hz + 2.0)
	var t1 := Vector3(cx + wag * 0.5, 9.0, hz + 2.5 + tail_z * 0.5)
	var t2 := Vector3(cx + wag, 3.0, hz + 2.0 + tail_z)
	g.limb(t0, t1, 1.6, 2.8, fur)
	g.limb(t1, t2, 2.8, 0.7, fur)
	g.limb(t1.lerp(t2, 0.45), t2, 2.3, 0.8, pale)
	# 頭
	var hd := Vector3(cx, 48.0 + (2.5 if pose == "hit" else 0.0), hz + 6.0 - low + (2.0 if pose == "hurt" else 0.0))
	g.ell(hd, Vector3(5.6, 5.2, 4.9), fur)
	for side: int in [-1, 1]:
		g.ell(hd + Vector3(side * 3.6, 0.6, -1.8), Vector3(2.6, 3.0, 2.6), pale)  # ほおの毛
		var back := -3.0 if pose in ["wind", "hit", "hurt"] else 0.0
		g.limb(hd + Vector3(side * 3.4, -1.0, 3.2), hd + Vector3(side * 4.6, -2.0 + back, 9.0 + back * 0.6), 2.1, 0.5, fur.darkened(0.1))
		g.limb(hd + Vector3(side * 3.5, 0.3, 3.8), hd + Vector3(side * 4.4, -0.8 + back, 7.4 + back * 0.6), 1.0, 0.4, Color("c99a94"))
	var open := {"hit": 3.4, "wind": 1.4, "hurt": 1.6}.get(pose, 0.0) as float
	if open > 0.0:
		g.limb(hd + Vector3(0, 3, -3.0), hd + Vector3(0, 8.6, -3.0 - open), 2.2, 1.3, pale)
		g.limb(hd + Vector3(0, 3, -2.0), hd + Vector3(0, 8.0, -2.2 - open * 0.5), 1.8, 1.0, VoxelGrid.glow(Color("a02c38")))
	g.limb(hd + Vector3(0, 3, -0.8), hd + Vector3(0, 9.4, -1.2), 2.9, 1.8, pale)
	g.limb(hd + Vector3(0, 2, 1.4), hd + Vector3(0, 8.6, 0.2), 1.8, 1.0, fur)
	g.ell(hd + Vector3(0, 10.4, -0.4), Vector3(1.4, 1.2, 1.2), Color("1c1820"))
	for side: int in [-1, 1]:
		if open > 0.0:
			for q in 2:
				g.limb(hd + Vector3(side * 1.5, 8.4 - q * 2.6, -1.8), hd + Vector3(side * 1.5, 8.4 - q * 2.6, -3.6), 0.7, 0.4, VoxelGrid.glow(Color("ffffff")))
		for q in 3:
			g.dot(hd + Vector3(side * (2.0 + q), 4.6 - q * 0.7, 0.9 + q * 0.6), VoxelGrid.glow(Color("ffd84a")))
	return g

## コウモリ：丸い毛の体に大きな耳。骨の間に膜のある翼を、上下に大きくはばたく。
static func _bat(pose: String) -> VoxelGrid:
	var g := VoxelGrid.new(Vector3i(64, 36, 44))
	var c := Vector3(31.5, 17.0, 20.0)
	var fur := Color("5f4a7c")
	var k := _step(pose)
	var a: float = [0.75, 0.05, -0.65, 0.1][k] if k >= 0 else ({"wind": 1.0, "hit": -0.2, "follow": -0.5, "hurt": 0.9}.get(pose, 0.3) as float)
	var sweep := {"hit": -0.55, "follow": -0.3}.get(pose, 0.0) as float
	if k >= 0:
		c.z -= a * 2.4  # 打ち下ろすと体が浮く
	var skin := Color("8f4a74")
	for side: int in [-1, 1]:
		var span := 24.0
		for i in 49:  # 膜：先へ行くほど垂れ、後ろのふちは波形
			var u := i / 48.0
			var ang := a * (1.0 - 0.55 * u) - 0.5 * u * u
			var x := span * u
			var pos := c + Vector3(side * (3.0 + x * cos(ang * 0.8)), sweep * x, 1.0 + sin(ang) * x)
			var chord := 11.0 * (1.0 - 0.45 * u * u) * (0.72 + 0.28 * absf(cos(u * PI * 3.0)))
			var front_y := 4.0 - 3.0 * u * u
			for q in ceili(chord) + 1:
				var yy := front_y - q
				g.box(pos + Vector3(0, yy, 0.0), Vector3(0.7, 0.6, 0.6), VoxelGrid.glow((skin if q < chord * 0.66 else skin.darkened(0.28)).lerp(Color("2b1d47"), (0.35 if side > 0 else 0.12) * (1.0 - u) + 0.08)))
		for finger in 4:  # 骨
			var prev := Vector3.ZERO
			for i in 9:
				var u := float(finger) / 3.0 * 0.98 * (i / 8.0) if finger > 0 else 0.0
				var ang := a * (1.0 - 0.55 * u) - 0.5 * u * u
				var x := span * u
				var back := (i / 8.0) * (8.0 if finger < 3 else 0.0) * (1.0 - finger * 0.12)
				var pos := c + Vector3(side * (3.0 + x * cos(ang * 0.8)), sweep * x + 4.0 - 3.0 * u * u - back, 1.8 + sin(ang) * x)
				if i > 0 and finger > 0:
					g.limb(prev, pos, 0.8, 0.7, fur.darkened(0.25))
				prev = pos
	g.ell(c, Vector3(6.2, 5.8, 6.4), fur)
	g.ell(c + Vector3(0, 2.4, 2.6), Vector3(5.6, 5.0, 4.8), fur.lightened(0.05))
	g.paint(c + Vector3(0, 6.0, -3.0), Vector3(4.0, 4.0, 3.6), Color("9a86b8"))
	for side: int in [-1, 1]:
		g.limb(c + Vector3(side * 3.0, 0.5, 6.0), c + Vector3(side * 5.0, -0.5, 13.0), 2.3, 0.5, fur)
		g.limb(c + Vector3(side * 3.1, 1.6, 6.8), c + Vector3(side * 4.6, 0.8, 11.0), 1.2, 0.4, Color("d08aa8"))
		g.limb(c + Vector3(side * 2.0, 1.0, -5.0), c + Vector3(side * 2.4, 2.0, -8.0), 0.9, 0.6, fur.darkened(0.3))
		g.front_rect(roundi(c.x + side * 2.5 - 0.5) - (1 if side < 0 else 0), roundi(c.x + side * 2.5 - 0.5) + (1 if side > 0 else 0) + (0 if side > 0 else 0), roundi(c.z + 2), roundi(c.z + 3), VoxelGrid.glow(Color("ff5a4a")), 17)
	g.front_rect(30, 33, roundi(c.z - 1), roundi(c.z - (0 if pose != "hit" else -0)), VoxelGrid.glow(Color("3a1420")), 17)
	g.front(30, roundi(c.z - 2), VoxelGrid.glow(Color("ffffff")), 17)
	g.front(33, roundi(c.z - 2), VoxelGrid.glow(Color("ffffff")), 17)
	return g

## 甲虫：金属のようにつやのある殻、大きな一本角、3本ずつ動く足。
static func _beetle(pose: String) -> VoxelGrid:
	var g := VoxelGrid.new(Vector3i(48, 60, 34))
	var shell := Color("2f7284")
	var body := Color("22303c")
	var k := _step(pose)
	var cx := 23.5
	var tilt := {"wind": -2.0, "hit": 3.0, "follow": 1.5, "hurt": 2.5}.get(pose, 0.0) as float
	for i in 6:
		var side := -1 if i % 2 == 0 else 1
		var row := i / 2
		var tri := (row + (0 if side < 0 else 1)) % 2 == 0
		var y := 0.0
		var up := 0.0
		if k >= 0:
			var ph := k if tri else (k + 2) % 4
			y = [3.0, 0.0, -3.0, 0.0][ph]
			up = [0.0, 0.0, 0.0, 2.0][ph]
		var hip := Vector3(cx + side * 8.0, 34.0 - row * 8.0, 7.0)
		var foot := Vector3(cx + side * (17.5 - absf(row - 1) * 1.0), 36.0 - row * 10.5 + y, 0.8 + up)
		var knee := (hip + foot) * 0.5 + Vector3(side * 1.0, 0, 5.0)
		g.limb(hip, knee, 1.6, 1.3, body)
		g.limb(knee, foot, 1.3, 0.8, body.lightened(0.1))
	g.ell(Vector3(cx, 26.0, 8.0), Vector3(10.5, 14.0, 5.5), body)
	# 前胸と頭
	g.ell(Vector3(cx, 38.0, 9.0 + tilt * 0.3), Vector3(9.4, 6.4, 6.6), shell.darkened(0.15))
	var hd := Vector3(cx, 44.5, 7.0 + tilt)
	g.ell(hd, Vector3(5.8, 5.0, 4.6), body.lightened(0.08))
	g.limb(hd + Vector3(0, 1.0, 3.0), hd + Vector3(0, 7.0, 8.0), 2.0, 1.4, Color("d8a24a"))
	g.limb(hd + Vector3(0, 7.0, 8.0), hd + Vector3(0, 9.0, 13.5), 1.4, 0.6, Color("f0c878"))
	for side: int in [-1, 1]:
		g.limb(hd + Vector3(side * 2.5, 3.5, -1.0), hd + Vector3(side * (4.2 if pose != "hit" else 1.6), 8.0, -1.4), 1.3, 0.6, Color("c08a3a"))  # あご
		g.ell(hd + Vector3(side * 4.4, 2.2, 1.2), Vector3(1.5, 1.6, 1.5), VoxelGrid.glow(Color("ffdc6a")))
		g.limb(hd + Vector3(side * 3.0, 3.0, 2.0), hd + Vector3(side * 8.0, 7.0, 5.0), 0.6, 0.6, body.lightened(0.15))
	# 羽の殻：左右に分かれ、合わせ目は暗い。痛いときは開いて中の羽が見える
	var gape := 3.0 if pose == "hurt" else 0.0
	for side: int in [-1, 1]:
		var cut := Vector4(side, 0, 0, side * cx + 0.4)
		g.ell(Vector3(cx + side * gape, 24.5, 9.0 + gape), Vector3(12.4, 15.6, 11.4), shell, cut)
	for y in range(9, 40):
		for z in range(8, 24):
			if g.has(23, y, z) and not g.has(23, y, z + 1):
				g.dot(Vector3(23, y, z), shell.darkened(0.55))
				g.dot(Vector3(24, y, z), shell.darkened(0.55))
	for side: int in [-1, 1]:  # 金の筋とつや
		g.paint(Vector3(cx + side * 6.5, 20.0, 17.5), Vector3(1.4, 7.0, 4.0), Color("49a0a8"))
		g.paint(Vector3(cx + side * 10.5, 24.0, 12.0), Vector3(1.8, 9.0, 3.0), Color("d8a24a"))
	g.paint(Vector3(cx - 5.0, 30.0, 18.5), Vector3(2.6, 3.6, 2.6), VoxelGrid.glow(Color("d6f6f4")))
	return g

## 蜂：しまの腹をぐっと曲げ、針を前へ向けて刺す。羽はぶれて見える。
static func _wasp(pose: String) -> VoxelGrid:
	var g := VoxelGrid.new(Vector3i(48, 40, 34))
	var c := Vector3(23.5, 21.0, 17.0)
	var k := _step(pose)
	var gold := Color("f4bf2c")
	var black := Color("2c2230")
	var curl := {"wind": 0.5, "hit": 1.5, "follow": 1.1, "hurt": -0.3}.get(pose, 0.25) as float
	# 腹：節ごとに色が替わる
	var at := c + Vector3(0, -3.5, -0.5)
	var ang := PI + 0.15
	for i in 7:
		var r: float = [2.4, 3.7, 4.3, 4.1, 3.4, 2.4, 1.3][i]
		g.ell(at, Vector3(r, 1.9, r) if curl < 1.0 else Vector3(r, r * 0.8, r * 0.8), gold if i % 2 == 0 else black)
		ang += curl * 0.32
		at += Vector3(0, cos(ang) * 2.3, -sin(ang) * -2.3 if false else sin(ang) * 2.3)
	var dir := Vector3(0, cos(ang), sin(ang))
	g.limb(at - dir * 1.0, at + dir * 4.5, 0.9, 0.4, Color("f4f0ff"))
	g.ell(c, Vector3(4.4, 4.4, 4.2), Color("8a5a24"))
	g.paint(c + Vector3(0, 0, 3.6), Vector3(3, 3, 2), gold)
	var hd := c + Vector3(0, 6.2, 0.8)
	g.ell(hd, Vector3(4.2, 3.6, 3.8), gold)
	for side: int in [-1, 1]:
		g.ell(hd + Vector3(side * 2.9, 1.4, 0.8), Vector3(1.9, 2.0, 2.4), VoxelGrid.glow(Color("c8283a")))
		g.dot(hd + Vector3(side * 3.4, 2.8, 2.2), VoxelGrid.glow(Color("ffd8d0")))
		g.limb(hd + Vector3(side * 1.4, 2.4, 2.8), hd + Vector3(side * 4.4, 6.0, 6.4), 0.6, 0.6, black)
		for q in 3:  # ぶら下がる足
			g.limb(c + Vector3(side * 2.4, 2.0 - q * 2.0, -3.0), c + Vector3(side * 4.6, 2.6 - q * 3.0, -8.0), 0.7, 0.5, black)
		var up: float = [0.75, 0.25, -0.2, 0.25][k] if k >= 0 else 0.4
		for w in 2:  # 羽2枚：先が広い
			var length := 15.0 - w * 4.0
			var back := -0.25 - w * 0.55
			for i in 34:
				var u := i / 33.0
				var width := (1.4 + 3.4 * sin(u * PI * 0.85)) * (1.0 - w * 0.2)
				var mid := c + Vector3(side * (2.0 + length * u), back * length * u, 3.8 + up * length * u)
				for q in range(-ceili(width), ceili(width) + 1):
					if absf(q) <= width:
						var edge := absf(q) > width - 1.0 or i >= 32
						g.dot(mid + Vector3(0, q, 0), VoxelGrid.glow(Color("a8cfe8") if edge else Color("e8f6ff")))
	g.front_rect(23, 24, roundi(hd.z - 2), roundi(hd.z - 2), VoxelGrid.glow(black), 22)
	return g

## 擬態箱：宝箱のふたが上あご。目が光り、長い舌を出し、短い足で跳ねる。
static func _mimic(pose: String) -> VoxelGrid:
	var g := VoxelGrid.new(Vector3i(44, 52, 48))
	chest_beast(g, pose, Color("a06c3a"), Color("8a929e"), 1.0, false)
	return g

## 口のある宝箱（擬態箱と、ボスの宝箱の王）。
static func chest_beast(g: VoxelGrid, pose: String, wood: Color, metal: Color, s: float, crown: bool) -> void:
	var k := _step(pose)
	var cx := (g.size.x - 1) * 0.5
	var cy := (g.size.y - 1) * 0.5 - 4.0 * s
	var open := {"walk0": 0.35, "walk1": 0.7, "walk2": 0.35, "walk3": 0.7, "wind": 1.25, "hit": 0.15, "follow": 0.5, "hurt": 0.95, "closed": 0.0}.get(pose, 0.55) as float
	var hop := 3.0 * s if k in [1, 3] else (2.0 * s if pose == "hit" else 0.0)
	var fwd := {"wind": -2.0, "hit": 4.0, "follow": 2.0, "hurt": -2.5}.get(pose, 0.0) as float * s
	cy += fwd
	var half := Vector3(14.0, 10.0, 6.5) * s
	var z0 := 3.0 * s + hop
	if pose != "closed":
		for i in 4:  # 短い足
			var side := -1.0 if i % 2 == 0 else 1.0
			var y := cy + (6.5 if i < 2 else -6.5) * s
			var step := 0.0
			if k >= 0:
				step = 2.5 * s * (1.0 if (k < 2) == (i in [0, 3]) else -1.0)
			g.limb(Vector3(cx + side * 9.5 * s, y, z0 + 2 * s), Vector3(cx + side * 10.5 * s, y + step, 1.5 * s), 2.6 * s, 2.0 * s, wood.darkened(0.4))
			g.ell(Vector3(cx + side * 10.5 * s, y + step + 1.4 * s, 1.2 * s), Vector3(2.3, 3.0, 1.4) * s, Color("d8d0b8"))
	else:
		z0 = 0.0
	# 箱
	var bc := Vector3(cx, cy, z0 + half.z)
	g.box(bc, half, wood, Basis.IDENTITY, 1.5)
	for i in 2:
		g.box(bc + Vector3(0, 0, (-2.2 + i * 4.4) * s), Vector3(half.x + 0.2, half.y + 0.2, 0.5), wood.darkened(0.35))
	for side: int in [-1, 1]:
		g.box(bc + Vector3(side * 8.5 * s, 0, 0), Vector3(1.7 * s, half.y + 0.8, half.z + 0.3), metal)
	var rim := bc.z + half.z
	if open > 0.02:
		g.box(Vector3(cx, cy, rim - 1.0), Vector3(half.x - 2.0 * s, half.y - 2.0 * s, 1.6), VoxelGrid.glow(Color("3c0c1c")))
	# ふた：後ろのちょうつがいを軸に開く
	var hinge := Vector3(cx, cy - half.y, rim)
	var rot := Basis(Vector3(1, 0, 0), open)
	var n := ceili(half.y * 2.0 * 1.3)
	for i in n + 1:  # かまぼこ形のふた
		var t := float(i) / n
		var h := sqrt(maxf(0.0, 1.0 - pow(t * 2.0 - 1.0, 2.0))) * 6.5 * s + 1.5 * s
		for side_part in 3:
			var x: float = [0.0, -8.5, 8.5][side_part] * s
			var hx: float = half.x if side_part == 0 else 1.7 * s
			var extra := 0.0 if side_part == 0 else 0.9
			var col := (wood.lightened(0.04) if int(t * 5.0) % 2 == 0 else wood.darkened(0.08)) if side_part == 0 else metal
			g.box(hinge + rot * Vector3(x, t * half.y * 2.0, h * 0.5 + extra * 0.5), Vector3(hx, 0.7, h * 0.5 + extra * 0.5), col, rot)
	if open > 0.02:
		g.box(hinge + rot * Vector3(0, half.y, 0.4), Vector3(half.x - 2.0 * s, half.y - 2.0 * s, 0.9), VoxelGrid.glow(Color("6a1830")), rot)
		var teeth := 7
		for i in teeth:  # 上下の歯
			var x := lerpf(-half.x + 2.5 * s, half.x - 2.5 * s, float(i) / (teeth - 1))
			var up := hinge + rot * Vector3(x, half.y * 2.0 - 1.0 * s, 0)
			g.limb(up, up + rot * Vector3(0, 0.4, -4.4 * s), 1.6 * s, 0.4, BONE)
			g.limb(Vector3(cx + x + (2.0 * s if i < teeth - 1 else 0.0), cy + half.y - 1.2 * s, rim), Vector3(cx + x + (2.0 * s if i < teeth - 1 else 0.0), cy + half.y - 0.6 * s, rim + 3.6 * s), 1.5 * s, 0.4, BONE)
		# 目：ふたの裏の暗がりに光る
		for side: int in [-1, 1]:
			var e := hinge + rot * Vector3(side * 5.5 * s, half.y * 1.0, -1.6 * s)
			g.ell(e, Vector3(2.8, 2.6, 2.4) * s, VoxelGrid.glow(Color("ffe14a")))
			g.ell(e + rot * Vector3(0, 1.0 * s, -1.4 * s), Vector3(1.2, 1.8, 1.8) * s, VoxelGrid.glow(Color("8a1414")))
		# 舌
		var reach := {"hit": 13.0, "follow": 9.0, "wind": 2.0, "hurt": 9.0}.get(pose, 6.0 + (1.5 if k in [0, 2] else 0.0)) as float * s
		var t0 := Vector3(cx, cy - 2.0 * s, rim + 0.6)
		var t1 := Vector3(cx + 1.0 * s, cy + half.y + 1.0 * s, rim + 1.6 * s)
		var t2 := Vector3(cx - 1.5 * s, cy + half.y + reach, rim - (1.0 if pose == "hit" else 6.0) * s)
		g.limb(t0, t1, 3.0 * s, 3.0 * s, Color("e8607e"))
		g.limb(t1, t2, 3.0 * s, 1.8 * s, Color("e8607e"))
		g.limb(t0 + Vector3(0, 0, 2.4 * s), t1 + Vector3(0, 0, 2.4 * s), 0.6, 0.6, Color("b03a5c"))
	else:
		g.box(Vector3(cx, cy + half.y + 0.8, rim), Vector3(2.6 * s, 1.0, 2.6 * s), GOLD)
	if crown:
		var top := hinge + rot * Vector3(0, half.y, 8.4 * s)
		for i in 28:
			var a := i * TAU / 28.0
			var h := (2.0 + (3.6 if i % 4 == 0 else (1.2 if i % 2 == 0 else 0.0))) * s
			g.box(top + rot * Vector3(cos(a) * 6.0 * s, sin(a) * 5.0 * s, h * 0.5), Vector3(0.9, 0.9, h * 0.5), GOLD, rot)
		for i in 4:
			var a := i * TAU / 4.0 + PI / 2
			g.ell(top + rot * Vector3(cos(a) * 6.2 * s, sin(a) * 5.2 * s, 1.4 * s), Vector3.ONE * 1.3 * s, VoxelGrid.glow(Color("ff4a6a") if i % 2 == 0 else Color("5ac8ff")))
