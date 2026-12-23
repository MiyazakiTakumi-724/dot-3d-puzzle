class_name HeroModel
extends RefCounted
## 主人公の姿（2026-12-23 に、骨組みのある形で作り直した。デザインはユーザーが決めた「羽根かぶとの勇者」のまま）。
## 前は箱を並べた体に、足と腕を1〜2pxずらすだけの歩きだった。今は敵や町の人と同じ骨組み（Figure）で、ひざ・ひじ・腰のひねりのある姿を作る。
## 頭の大きいちびキャラで、手に持つ物と防具が姿で分かる。ボクセル1つを本当の画面の1pxで描く（VOXEL_SCALE）。
## 前は +y、上は +z。体の真ん中が模型の真ん中（SIZE の半分）に来る。
## build(手に持つ品物の id, 防具の id, 姿勢) で作る。持つ物：鉄球・剣・弓・杖は品物の id、回復は "heal"、何も持たないときは ""。
## 姿勢（HeroAnim.pose）：""（立ち）・step_l → pass_l → step_r → pass_r（歩く。足が着く・ひざを引き上げる）・hurt（のけぞる）・dodge（踏み込む）・
## release（鉄球を放した、両手を広げた姿）。
## 持つ物ごとの姿（item_poses）：剣 slash_wind（引く）・slash（振る）・slash_follow（振り抜く）・thrust（突く）、
## 弓 draw（引く）・draw_full（引ききる）、杖 cast（ふるう）、回復 drink（飲む）。
## 何も持たない姿（ITEMLESS_POSES）：release・climb（よじ登る、奈落に落ちる）・push（門を押す）・down（倒れて横たわる。大きさが違う）。
## デザインは STYLES の中から style で選ぶ（2026-11-25 にユーザーへ見せた案）。

const SIZE := Vector3i(56, 56, 46)
const VOXEL_SCALE := 0.5  ## = 1 / StackCamera.PIXEL_SCALE
## 杖を立てて持ったときの、先の玉の真ん中
const STAFF_TIP := Vector3i(35, 32, 34)
## 両手で持った鉄球の真ん中と半径。地面の鉄球（ball_model）も同じ大きさ
const BALL_CENTER := Vector3(27.5, 36.5, 11.0)
const BALL_RADIUS := 5.2
const BALL_BOX := 12  ## 地面の鉄球の模型の大きさ（偶数）
## 杖をふるった姿の玉（光の位置に使う）
const CAST_ORB := Vector3(33.0, 47.0, 36.0)
const WALK := ["step_l", "pass_l", "step_r", "pass_r"]
## 持つ物をしまわずにできる姿
const ANY_POSES := ["", "step_l", "pass_l", "step_r", "pass_r", "hurt", "dodge"]
## 何も持たない姿で描く姿勢（手に持つ物はしまう）
const ITEMLESS_POSES := ["release", "climb", "push", "down"]

const SKIN := Color("f7d3b0")
const CHEEK := Color("f29a9a")
const MOUTH := Color("c4685c")
const EYE := Color("2b2140")
const BELT := Color("7b4a2b")
const GOLD := Color("f2c14e")
const SILVER := Color("c9d3df")
const ARMOR_COLOR := Color("aab6c6")
const STEEL := Color("dfe7f0")
const WOOD := Color("a26b3c")
const STRING := Color("f1e6c8")
const NONE_ORB := Color("c8b6ff")
const FIRE_ORB := Color("ff7a2e")
const POTION := Color("ff6fa8")
const GLASS_SHINE := Color("ffe6f1")
const BALL := Color("6b6f78")
const STRONG_BALL := Color("7a2230")
const NONE := Color(0, 0, 0, 0)

## デザインの案。hair_kind：soft（ふわっと）・spiky（ツンツン）。gear：頭の装備（circlet 額当て・wing_helm 羽根かぶと・hood フード）。
## cape・scarf・vest は NONE ならなし。
const STYLES := {
	"a": {"title": "王道の勇者", "hair": Color("6b3a22"), "hair_kind": "soft", "gear": "circlet", "gem": Color("3fa7ff"),
		"tunic": Color("2c4fb0"), "trim": Color("f2c14e"), "pants": Color("4a3b2f"), "boots": Color("6a3f2a"),
		"cape": Color("c8323c"), "scarf": NONE, "vest": NONE, "shoulder": true, "emblem": false, "iris": Color("3a6fd8")},
	"b": {"title": "若き勇者", "hair": Color("e8902a"), "hair_kind": "spiky", "gear": "", "gem": NONE,
		"tunic": Color("f2ead6"), "trim": Color("6b4426"), "pants": Color("3b4a6b"), "boots": Color("5a3a28"),
		"cape": NONE, "scarf": Color("e0413f"), "vest": Color("8a5a34"), "shoulder": false, "emblem": false, "iris": Color("3fa06a")},
	"c": {"title": "羽根かぶとの勇者", "hair": Color("ecc054"), "hair_shadow": Color("c48a2c"), "hair_kind": "soft",
		"gear": "wing_helm", "gem": Color("4fd8ff"),
		"tunic": Color("2e6bd4"), "tunic_dark": Color("2151ab"), "trim": Color("ffd257"), "trim_hi": Color("fff1a8"),
		"pants": Color("332c4d"), "boots": Color("5e687a"), "boot_cuff": Color("8b96a8"),
		"cape": Color("203382"), "cape_fold": Color("16245e"), "cape_in": Color("9c2944"),
		"helm": Color("d6e0ec"), "helm_hi": Color("f3f7fc"), "helm_rim": Color("9ba8ba"),
		"scarf": NONE, "vest": NONE, "shoulder": true, "emblem": true, "gauntlet": true, "iris": Color("2f66e8")},
	"d": {"title": "外套の旅の勇者", "hair": Color("2a2430"), "hair_kind": "soft", "gear": "hood", "gem": NONE,
		"tunic": Color("d9c9a3"), "trim": Color("7b4a2b"), "pants": Color("4a4038"), "boots": Color("5a3a28"),
		"cape": Color("2f6f6a"), "scarf": NONE, "vest": NONE, "shoulder": false, "emblem": false, "iris": Color("d08a2c")},
}

## 今のデザイン（STYLES のキー）。ユーザーが C 羽根かぶとの勇者に決めた（2026-11-25）。ほかの案は残してある
static var style := "c"
static var _cache := {}

## 姿を作る（同じ組み合わせは使い回す。1つ数ミリ秒）。
static func build(held: String, armor: String, pose := "") -> VoxelModel:
	var key := "%s|%s|%s|%s" % [style, held, armor, pose]
	if not _cache.has(key):
		_cache[key] = _compose("" if pose == "down" else held, armor, "" if pose == "down" else pose, pose == "down")
	return _cache[key]

## 持ちかえたときに止まらないよう、持つ物それぞれの立ち姿・歩く姿・動きの姿と、何も持たない姿を先に作っておく（輪切りの画像も）。
static func warm(helds: Array, armor: String) -> void:
	for h: String in helds:
		for pose in ANY_POSES + item_poses(h):
			build(h, armor, pose).atlas()
	for pose in ITEMLESS_POSES:
		build("", armor, pose).atlas()

## 持つ物ごとの動きの姿。
static func item_poses(held: String) -> Array:
	if held == "heal":
		return ["drink"]
	match _slot(held):
		Equipment.Slot.SWORD:
			return ["slash_wind", "slash", "slash_follow", "thrust"]
		Equipment.Slot.BOW:
			return ["draw", "draw_full"]
		Equipment.Slot.STAFF:
			return ["cast"]
	return []

static func _slot(held: String) -> int:
	return ItemCatalog.slot(held) if ItemCatalog.exists(held) else -1

## 地面に落ちている鉄球（手に持つ鉄球と同じ細かさ・同じ大きさ・同じ影の付け方）。
static func ball_model(id: String) -> VoxelModel:
	var key := "ball|%s" % id
	if not _cache.has(key):
		var g := VoxelGrid.new(Vector3i.ONE * BALL_BOX)
		_ball(g, Vector3.ONE * (BALL_BOX - 1) / 2.0, ball_color(id))
		_cache[key] = g.model()
	return _cache[key]

## 鉄球の色（品物ごと）。ランク1はいつもの灰色。
const BALL_COLORS := {
	"ball_heavy": STRONG_BALL, "ball_wide": Color("8a6a3a"), "ball_spike": Color("4f6b3a"), "ball_chain": Color("8f98a6"),
	"ball_ember": Color("b5482a"), "ball_rock": Color("76695c"), "ball_lava": Color("5a1a14"), "ball_quake": Color("a8843c"),
	"ball_star": Color("e8dca0"), "ball_meteor": Color("6a4a9a"),
}

static func ball_color(id: String) -> Color:
	return BALL_COLORS.get(id, BALL)

## 杖の先の玉の色（杖の種類で決まる）。
const ORB_COLORS := {
	"staff_fire": FIRE_ORB, "staff_lava": Color("d8341e"), "staff_ice": Color("9fe0ff"), "staff_frost": Color("cfefff"),
	"staff_heal": Color("8fe39a"), "staff_thunder": Color("ffe35a"), "staff_star": Color("fff4c8"), "staff_storm": Color("6fd8d0"),
}

static func orb_color(staff_id: String) -> Color:
	for k in ORB_COLORS:
		if staff_id.begins_with(k):
			return ORB_COLORS[k]
	return NONE_ORB

# ---------------------------------------------------------------- 形

static func _ball(g: VoxelGrid, center: Vector3, c: Color) -> void:
	g.ell(center, Vector3.ONE * BALL_RADIUS, c)
	g.paint(center + Vector3(-1.8, 1.2, 3.8), Vector3(1.5, 1.5, 1.3), VoxelGrid.glow(c.lightened(0.6)))

## 持つ物と姿勢から、手と足の行き先（Figure の over）。
static func _hands(held: String, pose: String) -> Dictionary:
	var walk := pose in WALK
	match pose:
		"slash_wind":
			return {"foot_l": Vector2(3.5, 0), "foot_r": Vector2(-3.5, 0), "hand_l": Vector3(2.0, 5.5, -3.0), "hand_r": Vector3(4.0, -4.0, 4.0), "twist": -0.6, "sink": 1.5, "lean": -1.5}
		"slash":
			return {"foot_l": Vector2(-4.5, 1.0), "foot_r": Vector2(5.0, 0), "hand_l": Vector3(4.0, -5.0, -3.0), "hand_r": Vector3(0.0, 9.5, -2.5), "twist": 0.35, "sink": 1.5, "lean": 3.0}
		"slash_follow":
			return {"foot_l": Vector2(-4.5, 0), "foot_r": Vector2(5.0, 0), "hand_l": Vector3(4.0, -4.0, -4.0), "hand_r": Vector3(-6.0, 7.0, -4.5), "twist": 0.7, "sink": 2.0, "lean": 2.5}
		"thrust":
			return {"foot_l": Vector2(-5.5, 1.0), "foot_r": Vector2(6.0, 0), "hand_l": Vector3(4.0, -5.5, -2.0), "hand_r": Vector3(-2.0, 10.5, -2.5), "twist": 0.5, "sink": 2.5, "lean": 4.0}
		"draw":
			return {"foot_l": Vector2(3.0, 0), "foot_r": Vector2(-3.0, 0), "hand_l": Vector3(-3.5, 9.5, -0.5), "hand_r": Vector3(-3.0, 4.5, -0.5), "twist": -0.3}
		"draw_full":
			return {"foot_l": Vector2(3.5, 0), "foot_r": Vector2(-3.5, 0), "hand_l": Vector3(-3.5, 10.0, 0.0), "hand_r": Vector3(-1.5, -1.0, 0.5), "twist": -0.45, "sink": 1.0, "lean": -1.0}
		"cast":
			return {"foot_l": Vector2(-3.0, 0), "foot_r": Vector2(3.5, 0), "hand_l": Vector3(5.5, 2.0, 1.0), "hand_r": Vector3(0.0, 8.0, 3.5), "lean": 2.0}
		"drink":
			return {"hand_r": Vector3(-4.0, 8.0, 2.0), "hand_l": Vector3(1.6, 1.0, -7.4), "lean": -1.5}
		"release":
			return {"hand_l": Vector3(4.5, 6.5, -3.0), "hand_r": Vector3(4.5, 6.5, -3.0), "lean": 1.0}
		"climb":
			return {"hand_l": Vector3(1.0, 3.0, 11.5), "hand_r": Vector3(1.0, 3.0, 11.5), "foot_l": Vector2(1.5, 3.0), "foot_r": Vector2(0.5, 0.0)}
		"push":
			return {"hand_l": Vector3(-1.0, 9.0, -1.5), "hand_r": Vector3(-1.0, 9.0, -1.5), "lean": 3.0, "foot_l": Vector2(4.0, 0), "foot_r": Vector2(-5.0, 0.5)}
	if pose in ["hurt", "dodge"]:
		return {"hand_l": Vector3(-3.0, 7.5, -4.5), "hand_r": Vector3(-3.0, 7.5, -4.5)} if _slot(held) == Equipment.Slot.BALL else {}
	match _slot(held):
		Equipment.Slot.BALL:
			return {"hand_l": Vector3(-0.6, 7.4, -5.6), "hand_r": Vector3(-0.6, 7.4, -5.6), "twist": 0.0}
		Equipment.Slot.SWORD:
			return {"hand_r": Vector3(1.6, 4.0 + (_sway(pose) if walk else 0.0), -5.8)}
		Equipment.Slot.BOW:
			return {"hand_l": Vector3(1.0, 6.0 - (_sway(pose) if walk else 0.0), -4.5), "twist": 0.0}
		Equipment.Slot.STAFF:
			return {"hand_r": Vector3(2.0, 4.5, -4.5)}
	if held == "heal":
		return {"hand_r": Vector3(1.2, 5.0, -4.5)}
	return {}

static func _sway(pose: String) -> float:
	return {"step_l": 1.6, "step_r": -1.6}.get(pose, 0.0)

static func _compose(held: String, armor: String, pose: String, lying := false) -> VoxelModel:
	var g: VoxelGrid = grid(held, armor, pose)[0]
	return (g.laid_down() if lying else g).model()

## 組んだ台と骨組み [VoxelGrid, Figure]（2026-12-24 パズル：影の敵が、同じ姿の色を替えて使う）。
static func grid(held: String, armor: String, pose: String) -> Array:
	var c: Dictionary = STYLES[style]
	var g := VoxelGrid.new(SIZE)
	var fg := Figure.new(g, {"pants": c["pants"], "boots": c["boots"], "leg": 7.4, "torso": 10.0, "width": 5.4, "depth": 4.4, "head_r": 7.8,
		"arm_r": 1.9, "leg_r": 2.3, "gap": 3.0}, pose, _hands(held, pose))
	var tunic: Color = c["tunic"]
	var trim: Color = c["trim"]
	fg.legs()
	fg.lower()
	for side in 2:  # ブーツの折り返し
		var f: Vector2 = fg.p["foot_l"] if side == 0 else fg.p["foot_r"]
		g.ell(Vector3(fg.cx + (-3.0 if side == 0 else 3.0), fg.cy + f.x * 0.9, 4.2 + f.y), Vector3(2.8, 2.8, 1.0), c.get("boot_cuff", (c["boots"] as Color).lightened(0.2)))
	var cape: Color = c["cape"]
	if cape.a > 0.0:
		fg.cape(cape, c.get("cape_fold", cape.darkened(0.25)), 2.5, 5.6, 8.2, c.get("cape_in", trim))
	fg.torso(tunic)
	fg.skirt(tunic, trim, fg.hip_z - 2.0, 7.0, 5.4, fg.hip_z + 3.0)
	fg.upper()
	if (c["vest"] as Color).a > 0.0:
		for side: int in [-1, 1]:
			g.paint(fg.chest + Vector3(side * 4.0, 0, 1), Vector3(3.0, 7.0, 6.0), c["vest"])
	fg.belt(BELT, trim)
	fg.upper()
	if c["emblem"]:  # 胸の金の紋章
		var z := roundi(fg.chest.z)
		var x := roundi(fg.cx)
		g.front_rect(x - 1, x, z - 1, z + 3, trim, int(fg.cy))
		g.front_rect(x - 3, x + 2, z + 1, z + 1, trim, int(fg.cy))
	if armor != "":
		g.ell(fg.chest + Vector3(0, 0.8, 1.0), Vector3(5.9, 4.7, 4.4), ARMOR_COLOR)
		g.paint(fg.chest + Vector3(0, 5.0, 1.5), Vector3(1.4, 1.6, 2.0), GOLD)
	var hold_back := _slot(held)
	fg.arms(tunic.lightened(0.05), SKIN, -1, c.get("helm", SILVER) if c.get("gauntlet", false) else BELT)
	if c["shoulder"] or armor != "":
		fg.pauldrons(ARMOR_COLOR if armor != "" else c.get("helm", SILVER), 2.7, trim)
	var scarf: Color = c["scarf"]
	if scarf.a > 0.0:
		g.ell(Vector3(fg.cx, fg.cy, fg.shoulder_l.z + 1.5), Vector3(5.8, 5.2, 2.2), scarf)
		g.limb(Vector3(fg.cx + 2, fg.cy - 4, fg.shoulder_l.z + 1), Vector3(fg.cx + 4, fg.cy - 12, fg.shoulder_l.z - 3), 1.8, 1.0, scarf)
	else:
		g.ell(Vector3(fg.cx, fg.cy, fg.shoulder_l.z + 1.2), Vector3(4.6, 4.3, 1.5), trim)
	_head(fg, c, pose)
	fg.upper()
	match hold_back:
		Equipment.Slot.BALL:
			if pose in ANY_POSES:
				_ball(g, Vector3(BALL_CENTER.x, fg.hand_l.y + 1.6, fg.hand_l.z + 1.0), ball_color(held))
				for h in [fg.hand_l, fg.hand_r]:
					g.ell(h, Vector3.ONE * 2.2, SKIN)
		Equipment.Slot.SWORD:
			_sword(fg, pose)
		Equipment.Slot.BOW:
			var nock := fg.hand_r + Vector3(0, 0.8, 0.4) if pose in ["draw", "draw_full"] else Vector3.INF
			fg.bow(fg.hand_l, WOOD, BELT, STRING, 10.0, nock)
			g.ell(fg.hand_l, Vector3.ONE * 2.1, SKIN)
		Equipment.Slot.STAFF:
			_staff(fg, orb_color(held), pose == "cast")
	if held == "heal":
		var at := fg.hand_r + Vector3(0, 0.8, 2.6)
		g.ell(at, Vector3(2.7, 2.7, 2.5), POTION)
		g.paint(at + Vector3(-1, 1.5, 1), Vector3(1, 1.4, 1), VoxelGrid.glow(GLASS_SHINE))
		g.limb(at + Vector3(0, 0, 2.4), at + Vector3(0, 0, 4.0), 1.1, 1.1, GLASS_SHINE)
		g.ell(at + Vector3(0, 0, 4.6), Vector3(1.3, 1.3, 0.8), BELT)
	return [g, fg]

static func _sword(fg: Figure, pose: String) -> void:
	var d := {"slash_wind": Vector3(0.75, -0.75, 0.55), "slash": Vector3(-0.05, 1.0, 0.05), "slash_follow": Vector3(-1.0, 0.35, -0.12), "thrust": Vector3(0, 1, 0),
		"hurt": Vector3(0.9, 0.3, 0.5), "dodge": Vector3(0.5, -0.9, 0.2)}.get(pose, Vector3(0.3, 1.0, 0.22)) as Vector3
	fg.blade(fg.hand_r, d, 12.0, 1.4, STEEL, GOLD, BELT)
	fg.g.ell(fg.hand_r, Vector3.ONE * 2.1, SKIN)

static func _staff(fg: Figure, orb: Color, casting: bool) -> void:
	var g := fg.g
	var h := fg.hand_r
	var d := Vector3(0, 0.35, 1.0).normalized() if casting else Vector3(0, 0, 1)
	var low := h - d * minf(12.0, h.z - 1.0)
	var top := h + d * (14.0 if casting else 30.0 - h.z)
	g.limb(low, top, 0.95, 1.05, WOOD)
	for i in 4:
		var a := i * TAU / 4.0 + 0.4
		g.limb(top, top + d * 3.4 + Vector3(cos(a) * 2.8, sin(a) * 2.8, 0), 0.9, 0.7, GOLD)
	g.ell(top + d * 4.0, Vector3.ONE * (3.4 if casting else 2.8), VoxelGrid.glow(orb))
	g.ell(top + d * 4.0 + Vector3(-0.8, 0.9, 1.1), Vector3.ONE * (1.9 if casting else 1.3), VoxelGrid.glow(orb.lightened(0.6)))
	g.ell(h, Vector3.ONE * 2.1, SKIN)

static func _head(fg: Figure, c: Dictionary, pose: String) -> void:
	var g := fg.g
	fg.upper()
	var hd := fg.head
	var r := fg.head_radius()
	var hair: Color = c["hair"]
	var hair_sh: Color = c.get("hair_shadow", hair.darkened(0.25))
	g.limb(hd + Vector3(0, -4.0, -1.0), hd + Vector3(0, -6.4, -7.5), 5.6, 3.4, hair_sh)  # 後ろ髪
	g.ell(hd, r, SKIN)
	var lim := int(hd.y)
	var z := roundi(hd.z)
	if pose == "hurt":  # 目をつぶる
		for side: int in [-1, 1]:
			for q in 3:
				var x := roundi(fg.cx + side * (2.6 + q) - 0.5)
				g.front_rect(x, x, z - 2 + absi(q - 1), z - 2 + absi(q - 1), VoxelGrid.glow(EYE), lim)
		fg.mouth(MOUTH, 2, -4.4)
	else:
		fg.eyes(EYE, c["iris"], 0.2, 0.44, 4)
		fg.mouth(MOUTH, 1, -4.6)
	fg.cheeks(CHEEK)
	fg.hair(hair, hair_sh, 3.6)
	match String(c["gear"]):
		"wing_helm":
			_wing_helm(fg, c)
		"circlet":
			fg.upper()
			g.lathe(Vector2(hd.x, hd.y), [[hd.z + 2.6, r.x + 1.0], [hd.z + 3.8, r.x + 0.9]], SILVER, 0.96)
			g.front_rect(roundi(fg.cx - 1), roundi(fg.cx), z + 2, z + 4, VoxelGrid.glow(c["gem"]), lim)
			g.ell(hd + Vector3(0, 0, 4.5), Vector3(r.x * 0.88, r.y * 0.9, 3.4), hair)
		"hood":
			var cloth: Color = c["cape"]
			fg.upper()
			g.ell(hd + Vector3(0, -0.8, 0.4), r + Vector3(1.6, 1.4, 1.4), cloth, Vector4(0, -1, 0.3, -(hd.y + 1.2) + 0.3 * hd.z))
			g.limb(hd + Vector3(0, -4, 4), hd + Vector3(0, -10, 3), 3.4, 0.8, cloth)
	if c["hair_kind"] == "spiky":
		fg.upper()
		for i in 9:
			var a := i * TAU / 8.0
			var o := Vector3(cos(a), sin(a) - 0.2, 0) if i < 8 else Vector3.ZERO
			g.limb(hd + o * 4.5 + Vector3(0, 0, 5), hd + o * 8.5 + Vector3(0, -1, 9.5), 2.4, 0.5, hair)

## 羽根かぶと：つばのない丸い兜。金のふち・額の青い石・頭頂の金のすじ、左右に3枚ずつの白い羽根が後ろの上へ広がる。
static func _wing_helm(fg: Figure, c: Dictionary) -> void:
	var g := fg.g
	fg.upper()
	var hd := fg.head
	var r := fg.head_radius()
	var helm: Color = c["helm"]
	var trim: Color = c["trim"]
	var shell := r + Vector3(1.3, 1.0, 1.5)
	g.ell(hd, shell, helm, Vector4(0, -0.25, 1, hd.z + 3.6 - 0.25 * hd.y))
	g.ell(hd, shell, helm, Vector4(0, -1, 0.5, -(hd.y - 2.5) + 0.5 * hd.z))
	for i in 44:  # 金のふち（額では高く、こめかみへ下がる。真ん中だけ少しとがって下がる）
		var a := lerpf(-0.25, PI + 0.25, i / 43.0)
		var up := 3.4 + 1.7 * maxf(0.0, sin(a)) - 1.2 * exp(-pow(cos(a) * shell.x, 2.0) / 4.0) * maxf(0.0, sin(a))
		var k := sqrt(1.0 - pow(up / shell.z, 2.0))
		g.ell(hd + Vector3(cos(a) * shell.x * k, sin(a) * shell.y * k, up), Vector3(0.95, 0.95, 0.95), trim)
	for i in 15:  # 頭頂のすじ
		var a := lerpf(0.75, PI * 0.92, i / 14.0)
		g.ell(hd + Vector3(0, cos(a) * (shell.y + 0.2), sin(a) * (shell.z + 0.3)), Vector3(1.0, 1.2, 1.0), trim)
	g.ell(hd + Vector3(0, shell.y * 0.86, 4.6), Vector3(1.7, 1.2, 1.7), trim)
	g.ell(hd + Vector3(0, shell.y * 0.86 + 0.7, 4.9), Vector3(1.1, 1.0, 1.2), VoxelGrid.glow(c["gem"]))
	for side: int in [-1, 1]:
		var root := hd + Vector3(side * (shell.x - 0.6), 0.0, 3.4)
		for i in 3:
			var col := Color("f2f5fc") if i != 1 else Color("c3d2ec")
			var from := root + Vector3(side * 0.6, -i * 1.3, i * -0.4)
			var mid := from + Vector3(side * (1.8 + i * 0.3), -2.0 - i * 1.0, 2.8 - i * 1.1)
			g.limb(from, mid, 1.4, 1.5, col)
			g.limb(mid, mid + Vector3(side * (0.2 + i * 0.5), -1.8 - i * 0.7, 2.8 - i * 1.0), 1.5, 0.5, col)
		g.ell(root, Vector3(1.4, 2.4, 2.0), trim)
