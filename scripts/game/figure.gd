class_name Figure
extends RefCounted
## 人の形（2026-12-23）。敵の人型・町の人・ストーリーの人・騎士のボスを、同じ骨組みと同じ等身（主人公と同じ、頭の大きいちびキャラ）で作る。
## 骨組み：腰・肩・頭・両手・両足。姿（pose）は手と足の行き先と、体の傾き・ひねり・しゃがみだけで決まるので、
## どの服の人にも同じ動きがつく。前は +y、上は +z。x の小さい側が左手（l）、大きい側が右手（r、武器を持つ手）。

## 姿：foot_l・foot_r（足の前後と上げ）、hand_l・hand_r（肩からの手の位置。x は外が正）、lean 上体の前後の傾き（px）、
## twist 上体のひねり（ラジアン、右手が前に出る向きが正）、sink 腰を落とす量、head 頭のずれ（y, z）、bend ひじの曲げ
const POSES := {
	"": {},
	# 歩く（4コマ：左足が着く → 右足を引き上げる → 右足が着く → 左足を引き上げる）
	"walk0": {"foot_l": Vector2(4.0, 0.0), "foot_r": Vector2(-4.0, 1.2), "hand_l": Vector3(1.0, -3.6, -7.2), "hand_r": Vector3(1.0, 4.4, -6.4), "twist": 0.16, "sink": 1.0, "lean": 0.8},
	"walk1": {"foot_l": Vector2(-0.5, 0.0), "foot_r": Vector2(0.8, 3.0), "hand_l": Vector3(1.4, 0.0, -7.8), "hand_r": Vector3(1.4, 0.6, -7.8), "lean": 0.8},
	"walk2": {"foot_l": Vector2(-4.0, 1.2), "foot_r": Vector2(4.0, 0.0), "hand_l": Vector3(1.0, 4.4, -6.4), "hand_r": Vector3(1.0, -3.6, -7.2), "twist": -0.16, "sink": 1.0, "lean": 0.8},
	"walk3": {"foot_l": Vector2(0.8, 3.0), "foot_r": Vector2(-0.5, 0.0), "hand_l": Vector3(1.4, 0.6, -7.8), "hand_r": Vector3(1.4, 0.0, -7.8), "lean": 0.8},
	# 構え：大きく引く（右手を後ろの上へ、体をひねって反る）
	"wind": {"foot_l": Vector2(4.0, 0.0), "foot_r": Vector2(-4.0, 0.0), "hand_l": Vector3(2.0, 6.0, -3.0), "hand_r": Vector3(3.0, -5.0, 6.0), "twist": -0.75, "sink": 2.0, "lean": -2.0},
	# 当てる：一気に前へ振り抜く
	"hit": {"foot_l": Vector2(-5.0, 1.0), "foot_r": Vector2(5.5, 0.0), "hand_l": Vector3(3.0, -5.0, -3.0), "hand_r": Vector3(-1.0, 9.0, -2.0), "twist": 0.7, "sink": 2.0, "lean": 4.0},
	# 余韻：振り抜いたまま止まる
	"follow": {"foot_l": Vector2(-4.0, 0.0), "foot_r": Vector2(4.5, 0.0), "hand_l": Vector3(2.5, -3.0, -5.0), "hand_r": Vector3(-6.0, 6.5, -7.0), "twist": 0.95, "sink": 2.6, "lean": 3.0},
	# 痛い：のけぞって両手が開く
	"hurt": {"foot_l": Vector2(3.0, 0.0), "foot_r": Vector2(-1.0, 1.0), "hand_l": Vector3(5.0, 3.0, 0.0), "hand_r": Vector3(5.0, 3.0, 1.0), "twist": 0.3, "lean": -4.0, "head": Vector2(-1.5, -0.8)},
	# イベントシーンの姿
	"raise": {"hand_l": Vector3(1.5, 2.0, 12.0), "hand_r": Vector3(1.5, 2.0, 12.0), "lean": -0.8},
	"reach": {"hand_l": Vector3(-1.5, 8.5, -1.0), "hand_r": Vector3(-1.5, 8.5, -1.0), "lean": 1.8, "foot_l": Vector2(2.0, 0.0), "foot_r": Vector2(-1.5, 0.0)},
	"sword": {"hand_l": Vector3(1.0, -2.0, -6.0), "hand_r": Vector3(-0.5, 7.5, -3.0), "twist": 0.2, "foot_l": Vector2(-2.5, 0.0), "foot_r": Vector2(3.0, 0.0), "sink": 1.0},
	"kneel": {"foot_l": Vector2(4.5, 0.0), "foot_r": Vector2(-5.0, 0.0), "hand_l": Vector3(-0.5, 5.5, -6.0), "hand_r": Vector3(0.5, 3.0, -7.5), "sink": 4.2, "lean": 1.6, "head": Vector2(0.6, -0.8)},
	"cast": {"hand_l": Vector3(3.0, 6.0, 1.0), "hand_r": Vector3(1.0, 6.0, 7.0), "lean": 1.5, "foot_l": Vector2(-2.0, 0.0), "foot_r": Vector2(2.0, 0.0)},
	"dodge": {"foot_l": Vector2(-5.5, 1.5), "foot_r": Vector2(5.0, 0.0), "hand_l": Vector3(2.0, -5.0, -4.0), "hand_r": Vector3(2.5, -4.0, -5.0), "twist": 0.2, "sink": 3.0, "lean": 2.5, "head": Vector2(-0.5, 0.0)},
	"chat": {"hand_l": Vector3(1.0, 0.5, -7.5), "hand_r": Vector3(1.5, 5.5, 0.5), "twist": 0.08},
}
const ALIAS := {"step_l": "walk0", "pass_l": "walk1", "step_r": "walk2", "pass_r": "walk3"}

var g: VoxelGrid
var cx := 0.0
var cy := 0.0
var s := 1.0
## 今の姿での位置（武器を持たせる所）
var hand_l := Vector3.ZERO
var hand_r := Vector3.ZERO
var shoulder_l := Vector3.ZERO
var shoulder_r := Vector3.ZERO
var head := Vector3.ZERO
var hip_z := 0.0
var chest := Vector3.ZERO
var p := {}
var o := {}
var base_xf := Transform3D.IDENTITY
var body_xf := Transform3D.IDENTITY

## opt：skin・cloth・cloth2（そで）・pants・boots・glove、leg（足の長さ）・torso（胴の長さ）・width（肩はば）・belly（胴の太さ）・
## head_r（頭の半径）・arm_r・leg_r（太さ）・s（全体の大きさ）・hunch（いつもの前かがみ）・skirt（長い服）
func _init(grid: VoxelGrid, opt: Dictionary, pose: String, over := {}) -> void:
	g = grid
	o = opt
	s = opt.get("s", 1.0)
	cx = (g.size.x - 1) * 0.5
	cy = (g.size.y - 1) * 0.5 + float(opt.get("back", 0.0))
	p = {"foot_l": Vector2.ZERO, "foot_r": Vector2.ZERO, "hand_l": Vector3(1.6, 1.0, -7.6), "hand_r": Vector3(1.6, 1.0, -7.6),
		"lean": 0.0, "twist": 0.0, "sink": 0.0, "head": Vector2.ZERO}
	p.merge(POSES.get(ALIAS.get(pose, pose), {}), true)
	p.merge(over, true)
	var leg: float = opt.get("leg", 8.0) * s
	var torso: float = opt.get("torso", 10.0) * s
	hip_z = leg - float(p["sink"]) * s
	var lean: float = (float(p["lean"]) + float(opt.get("hunch", 0.0))) * s
	# 上体：腰を中心に、前後へ傾けて（ずらして）ひねる
	var pivot := Vector3(cx, cy, hip_z)
	var shear := Basis(Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, lean / torso, 1.0))
	var turn := Basis(Vector3(0, 0, 1), -float(p["twist"]))
	body_xf = Transform3D(shear * turn, pivot - (shear * turn) * pivot)
	var w: float = opt.get("width", 6.0) * s
	shoulder_l = Vector3(cx - w, cy, hip_z + torso - 1.5 * s)
	shoulder_r = Vector3(cx + w, cy, hip_z + torso - 1.5 * s)
	chest = Vector3(cx, cy, hip_z + torso * 0.55)
	var hl: Vector3 = p["hand_l"]
	var hr: Vector3 = p["hand_r"]
	var reach: float = opt.get("arm", 1.0) * s
	hand_l = shoulder_l + Vector3(-hl.x, hl.y, hl.z) * reach
	hand_r = shoulder_r + Vector3(hr.x, hr.y, hr.z) * reach
	var hd: Vector2 = p["head"]
	var hr0: Vector3 = head_radius()
	head = Vector3(cx, cy + 0.6 * s + hd.x * s, hip_z + torso + hr0.z * 0.78 + hd.y * s)

func head_radius() -> Vector3:
	var r: float = o.get("head_r", 6.6) * s
	return Vector3(r, r * 0.94, r * 0.86)

func upper() -> void:
	g.xf = body_xf

func lower() -> void:
	g.xf = Transform3D.IDENTITY

func legs() -> void:
	lower()
	var pants: Color = o.get("pants", Color("4a3a30"))
	var boots: Color = o.get("boots", Color("3a2a20"))
	var gap: float = o.get("gap", 3.1) * s
	var r: float = o.get("leg_r", 2.2) * s
	for side in 2:
		var f: Vector2 = p["foot_l"] if side == 0 else p["foot_r"]
		var x := cx + (-gap if side == 0 else gap)
		var foot := Vector3(x, cy + f.x * s, f.y * s + r * 0.75)
		var hip := Vector3(x, cy, hip_z + 0.5)
		g.limb2(hip, foot + Vector3(0, -0.4, r * 0.6), Vector3(0, 0.8 * s + maxf(0.0, f.y) * 0.5, 0), r, r * 0.95, pants)
		if o.get("bare", false):
			g.ell(foot + Vector3(0, 1.2 * s, -0.2), Vector3(r * 1.1, r * 1.7, r * 0.85), o.get("skin"))
		else:
			g.limb(foot + Vector3(0, -0.2, r * 1.1), foot, r * 1.12, r * 1.05, boots)
			g.ell(foot + Vector3(0, 1.3 * s, -0.2), Vector3(r * 1.15, r * 1.75, r * 0.95), boots)

## 胴：肩と腰の太さの違う、丸い胴。
func torso(cloth: Color) -> void:
	upper()
	var w: float = o.get("width", 6.0) * s
	var t: float = o.get("torso", 10.0) * s
	var belly: float = o.get("belly", 1.0)
	var d: float = o.get("depth", 4.3) * s
	g.ell(Vector3(cx, cy, hip_z + t * 0.30), Vector3(w * 0.86 * belly, d * belly, t * 0.48), cloth)
	g.ell(Vector3(cx, cy, hip_z + t * 0.66), Vector3(w * 0.95, d, t * 0.42), cloth)

## すそ（長い服・上着のすそ）。下へ行くほど広がり、歩くと足の出た方へふくらむ。
func skirt(cloth: Color, hem: Color, z_bottom: float, r_bottom: float, r_top: float, z_top := -1.0) -> void:
	lower()
	var top := z_top if z_top > 0.0 else hip_z + 4.0 * s
	var swing := (float((p["foot_l"] as Vector2).x) + float((p["foot_r"] as Vector2).x)) * 0.1
	g.lathe(Vector2(cx, cy + swing), [[z_bottom, r_bottom], [top, r_top]], cloth, 0.84)
	g.lathe(Vector2(cx, cy + swing), [[z_bottom, r_bottom + 0.4], [z_bottom + 1.0, r_bottom + 0.3]], hem, 0.84)

func belt(c: Color, buckle := Color(0, 0, 0, 0)) -> void:
	upper()
	var w: float = o.get("width", 6.0) * s
	var z := roundf(hip_z + 2.0 * s)
	var belly: float = o.get("belly", 1.0)
	g.lathe(Vector2(cx, cy), [[z, w * 0.88 * belly + 0.5], [z + 1.6 * s, w * 0.9 * belly + 0.5]], c, float(o.get("depth", 4.3)) / float(o.get("width", 6.0)) * 1.08)
	if buckle.a > 0.0:
		g.front_rect(roundi(cx - 1), roundi(cx + 1), int(z), int(z) + 1, buckle, int(cy))

## 腕：肩から手へ。ひじは外の後ろへ曲がる。
func arms(sleeve: Color, glove: Color, only := -1, cuff := Color(0, 0, 0, 0)) -> void:
	upper()
	var r: float = o.get("arm_r", 1.9) * s
	for side in 2:
		if only >= 0 and side != only:
			continue
		var a := shoulder_l if side == 0 else shoulder_r
		var b := hand_l if side == 0 else hand_r
		var out := -1.0 if side == 0 else 1.0
		var slack := maxf(0.0, 9.0 * s * float(o.get("arm", 1.0)) - a.distance_to(b)) * 0.35
		g.limb2(a, b, Vector3(out * (0.8 + slack), -0.6 - slack * 0.7, 0.0), r * 1.1, r * 0.9, sleeve)
		if cuff.a > 0.0:
			g.limb(b.lerp(a, 0.34), b.lerp(a, 0.12), r * 1.12, r * 1.12, cuff)
		g.ell(b, Vector3.ONE * r * 1.12, glove)

## 頭と顔。eyes："" は人の目、ほかは色の目。
func face(skin: Color, eye := Color("2b2140"), iris := Color(0, 0, 0, 0)) -> void:
	upper()
	g.ell(head, head_radius(), skin)
	eyes(eye, iris)

## 目：縦に長い2つの目と、左上の光。
func eyes(eye := Color("2b2140"), iris := Color(0, 0, 0, 0), dz := -0.5, gap := 0.42, tall := 3) -> void:
	upper()
	var r := head_radius()
	var z := roundi(head.z + dz * s)
	var lim := int(head.y)
	for side: int in [-1, 1]:
		var x := cx + side * r.x * gap
		var x0 := floori(x) if side < 0 else ceili(x) - 1
		g.front_rect(x0, x0 + 1, z - tall + 1, z, VoxelGrid.glow(eye), lim)
		if iris.a > 0.0:
			g.front_rect(x0, x0 + 1, z - tall + 1, z - tall + 1, VoxelGrid.glow(iris), lim)
		if s >= 0.75:
			g.front(x0, z, VoxelGrid.glow(Color("ffffff")), lim)

func mouth(c := Color("b45a4c"), w := 1, dz := -4.0) -> void:
	upper()
	g.front_rect(roundi(cx - w + 0.5), roundi(cx + w - 0.5), roundi(head.z + dz * s), roundi(head.z + dz * s), c, int(head.y))

func cheeks(c := Color("f0968c")) -> void:
	upper()
	var r := head_radius()
	var z := roundi(head.z - 3.0 * s)
	for side: int in [-1, 1]:
		var x := roundi(cx + side * r.x * 0.62)
		g.front_rect(x, x, z, z, c, int(head.y) - 1)

## 髪：てっぺん・後ろ・横。前髪は額に少しかかる。fringe はおでこを出す量（大きいほど出る）。
func hair(c: Color, dark := Color(0, 0, 0, 0), fringe := 3.4, long_z := 0.0) -> void:
	upper()
	var r := head_radius()
	var shell := r + Vector3(1.0, 1.0, 0.9) * s
	var d := dark if dark.a > 0.0 else c.darkened(0.25)
	if long_z > 0.0:
		g.limb(head + Vector3(0, -r.y * 0.62, 0), Vector3(cx, cy - r.y * 0.75, head.z - long_z), r.x * 0.72, r.x * 0.5, c)
	g.ell(head, shell, c, Vector4(0, -1, 0.0, -(head.y + 0.5)))
	g.ell(head, shell, c, Vector4(0, 0, 1, head.z + fringe * s))
	# 毛の流れ：つむじから前と後ろへの細い筋
	for k: int in [-2, -1, 1, 2]:
		g.paint(head + Vector3(k * r.x * 0.3, r.y * (0.45 if k % 2 == 0 else 0.7), r.z), Vector3(0.55, r.y * 0.55, r.z), d)
		g.paint(head + Vector3(k * r.x * 0.34, -r.y * 0.8, r.z * 0.3), Vector3(0.55, r.y * 0.6, r.z * 0.9), d)
	# もみあげと、前髪の段
	for side: int in [-1, 1]:
		g.limb(head + Vector3(side * r.x * 0.95, r.y * 0.15, 1.0), head + Vector3(side * r.x * 0.92, r.y * 0.3, -r.z * 0.55), 1.3 * s, 0.9 * s, c)
	for k in 5:
		var x := roundi(cx + (k - 2) * r.x * 0.4)
		var drop := 1 if k % 2 == 0 else 2
		g.front_rect(x - 1, x, roundi(head.z + fringe * s) - drop, roundi(head.z + fringe * s), d if k % 2 == 1 else c, int(head.y))

## マント：肩から後ろへ。歩き・攻撃でなびく（lift はすその後ろへの広がり）。
func cape(c: Color, dark: Color, z_bottom := 3.0, w0 := 6.0, w1 := 8.5, hem := Color(0, 0, 0, 0)) -> void:
	upper()
	var top := shoulder_l.z + 1.5 * s
	var trail := 2.0 + absf(float((p["foot_l"] as Vector2).x)) * 0.5 + maxf(0.0, float(p["lean"])) * 0.6
	var n := ceili((top - z_bottom) * 1.4)
	for i in n + 1:
		var t := float(i) / n
		var z := lerpf(top, z_bottom, t)
		var w := lerpf(w0, w1, t) * s
		var y := cy - (3.8 + trail * t * t) * s
		for k in range(-int(w), int(w) + 1):
			var fold := sin(k * 1.15) * 0.8 * t
			var edge := absf(k) / w
			var yy := y + fold + edge * edge * 2.2 * s
			var col := dark if fold < -0.3 else c
			if t > 0.94:
				col = hem if hem.a > 0.0 else dark
			g.box(Vector3(cx + k, yy, z), Vector3(0.6, 0.9, 0.6), col)

## 肩当て。
func pauldrons(c: Color, r := 3.0, rim := Color(0, 0, 0, 0)) -> void:
	upper()
	for side in 2:
		var a := (shoulder_l if side == 0 else shoulder_r) + Vector3((-0.8 if side == 0 else 0.8) * s, 0, 0.6 * s)
		if rim.a > 0.0:
			g.ell(a - Vector3(0, 0, 0.9 * s), Vector3(r + 0.5, r + 0.5, r * 0.6) * s, rim)
		g.ell(a, Vector3(r, r, r * 0.8) * s, c)

## 手 h に持った、向き dir の剣。len は刃の長さ。
func blade(h: Vector3, dir: Vector3, length: float, w: float, steel: Color, guard: Color, grip := Color("5a3a28")) -> void:
	upper()
	dir = dir.normalized()
	var flat := dir.cross(Vector3(0, 0, 1))
	if flat.length() < 0.2:
		flat = Vector3(1, 0, 0)
	flat = flat.normalized()
	var thick := flat.cross(dir).normalized()
	var b := Basis(flat, dir, thick)
	g.limb(h - dir * 2.4 * s, h + dir * 1.2 * s, 0.85, 0.85, grip)
	g.box(h + dir * 1.8 * s, Vector3(w + 1.6, 0.7, 1.0), guard, b)
	var mid := h + dir * (2.4 * s + length * 0.5)
	g.box(mid, Vector3(w, length * 0.5, maxf(0.65, 0.5 * s)), steel, b)
	g.box(mid + dir * (length * 0.5 + 0.8), Vector3(w * 0.5, 1.2, maxf(0.6, 0.5 * s)), steel, b)
	g.box(mid, Vector3(maxf(0.45, w * 0.3), length * 0.46, maxf(0.8, 0.5 * s + 0.4)), steel.lightened(0.5), b)

## 横に寝かせて持つ弓（上から弧が見えるように）。nock があれば、弦をそこまで引いて矢を番える。
func bow(h: Vector3, wood: Color, grip: Color, string: Color, half := 9.5, nock := Vector3.INF) -> void:
	upper()
	var drawn := nock != Vector3.INF
	var tips: Array[Vector3] = []
	for i in 25:
		var t := (i - 12) / 12.0
		var at := h + Vector3(t * half, 1.5 - (5.2 if drawn else 3.6) * t * t, t * 2.5)
		g.ell(at, Vector3.ONE * (1.05 if absf(t) < 0.8 else 0.8), wood if absf(t) > 0.18 else grip)
		if i == 0 or i == 24:
			tips.append(at)
	var mid := nock if drawn else (tips[0] + tips[1]) * 0.5
	for tip in tips:
		g.limb(tip, mid, 0.5, 0.5, VoxelGrid.glow(string))
	if drawn:
		var d := (h + Vector3(0, 1.5, 0.8) - nock).normalized()
		var tip := h + d * 6.0 + Vector3(0, 0, 0.8)
		g.limb(nock, tip, 0.65, 0.65, Color("c08a50"))
		g.limb(nock, nock + d * 2.0, 1.3, 1.0, VoxelGrid.glow(Color("f4f1ea")))
		g.limb(tip, tip + d * 2.4, 1.2, 0.5, Color("dfe7f0"))
