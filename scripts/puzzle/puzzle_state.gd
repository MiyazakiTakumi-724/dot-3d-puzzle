class_name PuzzleState
extends RefCounted
## パズルの1つの局面と、1ターンを進めるルール（docs/design.md 2〜5章）。描画に依存しないので単体テストと解く道具（PuzzleSolver）で使う。
##
## 行動：move（1マス歩く・箱を押す）・drop（となりへ鉄球を落とす。dir が -1 なら浮き足場から真下へ）・ladder（はしごを掛ける）・
## descend（浮き足場から真下へ降りる、C キー）・rope（縄で2マス先へ渡る、G キー）。成功すると1ターン進み、敵が動く。
##
## 鉄球（2026-11-27）：持っている数 balls_held（予備の鉄球を拾うと2個）、地面の鉄球 balls（Vector3i(x, y, layer)）。
## 坂の上に置くと下へ転がり、磁石は直線の上の鉄球を引き寄せる。低い所の敵に当たると倒す（同じ高さでは倒せない）。
## ボス（boss: true）は hp があり、上から当てるたびに減る（鉄球ははね返って手元に戻る）。
##
## 地方3〜5の敵（2026-11-27 の4回目）：狼（wolf。毎ターン主人公へ1マス寄る。離れている向きの大きい方から）・
## 溶岩ガメ（turtle。2026-12-05 に甲虫と入れかえ。スライムと同じ道を歩き、離れたマスは冷えた岩になって1段高くなる。1マスに1回だけ）・
## 影（shadow。主人公が歩くと同じ向きへ1マス歩く。mirror なら逆の向き。主人公と同じく1段登り3段降りる）。
## ぬしは当てられると dens（巣）の次のマスへ移る（狼は1ターン休む。影はまねの仕方が逆になる）。溶岩の大ガメは paths の次の道のはじめへ移る。
##
## 床（layer）：0 は地面（高さは動く床・箱で変わる）、1 は浮き足場（宙に浮いた板。下を歩ける）。主人公・敵・鉄球はどちらかの床にいる。

const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const NO_CELL := Vector2i(-99, -99)
const CLIMB := 1  ## 主人公が登れる段数
const DROP := 3  ## 主人公が飛び降りられる段数
const ENEMY_STEP := 1  ## スライムが上り下りできる段数
const BOAR_FALL := 3  ## イノシシが落ちても平気な段数（これより高く落ちると倒れる）
const SPRING_DIST := 2  ## ジャンプ台で跳ぶマスの数
const SPRING_UP := 3  ## ジャンプ台で届く高さ（段）
const LADDER_MIN := 2  ## はしごを掛けられる段差
const LADDER_MAX := 4
const MAX_SLIDE := 32  ## 氷の上を滑るマスの数の上限（ループよけ）
const ROPE_DIST := 2  ## 縄で渡るマスの数
const BOSS_STUN := 2  ## 大イノシシが壁にぶつかって目を回すターン

enum Result { PLAYING, CLEARED, DEAD, OUT_OF_TURNS }

var stage: StageData
var hero := Vector2i.ZERO
var hero_layer := 0
var facing := 2
## 持っている鉄球の数
var balls_held := 1
## 地面に置いた鉄球：Vector3i(x, y, layer)
var balls: Array = []
var has_ball: bool:
	get:
		return balls_held > 0
## 地面の鉄球の1つ目（鉄球が1つのステージの描画とテスト用）
var ball: Vector2i:
	get:
		return Vector2i(balls[0].x, balls[0].y) if not balls.is_empty() else NO_CELL
var ball_layer: int:
	get:
		return balls[0].z if not balls.is_empty() else 0
var ladders_held := 0
var ropes_held := 0
## 記憶のかけら（道具の "shard"）を拾ったか。クリアしたときに持っていれば記録に残る
var shard_got := false
var ladders := {}  # "a|b"（マスの組、小さい方が先）-> true
var items := {}  # Vector2i -> 道具の種類（まだ拾っていないもの）
## 敵：kind（slime・archer・boar・wolf・turtle・shadow）・cell・layer・alive、slime と turtle は path・mode・idx・step、
## archer は facing・period・phase・rotate、boar は facing、shadow は mirror、ぬしの turtle は paths・pno
var enemies: Array = []
var toggles := {}  # 水晶で切りかえたチャンネル -> bool
var crumbled := {}  # 崩れて穴になったマス
var crates := {}  # Vector2i -> 積んだ箱の数
var filled := {}  # 箱を落として埋めた水のマス -> true
var cooled := {}  # 溶岩ガメが離れて冷えた岩になったマス -> true（地面が1段高い）
var turn := 0
## このターンに主人公が歩いた向き（影がまねる。歩かなかったら -1）
var _hero_step := -1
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
var _crumbles := {}  # Vector2i -> true
var _platforms := {}  # Vector2i -> 高さ（浮き足場）
var _ice := {}  # Vector2i -> true
var _mirrors := {}  # Vector2i -> "/" か "\\"
var _slopes := {}  # Vector2i -> 下る向き（0〜3）
var _magnets := {}  # Vector2i -> チャンネル（"" ならいつも引く）

static func create(s: StageData) -> PuzzleState:
	var p := PuzzleState.new()
	p.stage = s
	p.hero = s.start
	p.facing = s.start_dir
	p.balls_held = 1 if s.hero_ball else 0
	p.ladders_held = s.start_ladders
	p.ropes_held = s.start_ropes
	var later: Array = []
	for e in s.entities:
		match e["type"]:
			"slime":
				later.append(e)
			"archer", "boar", "wolf", "turtle", "shadow":
				later.append(e)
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
				# 2つで1組。作る途中の1つだけのものは、まだ働かない
				if e["cells"].size() == 2:
					var a: Vector2i = e["cells"][0]
					var b: Vector2i = e["cells"][1]
					p._teleports[a] = b
					p._teleports[b] = a
			"spring":
				p._springs[e["cell"]] = true
			"crumble":
				for c in e["cells"]:
					p._crumbles[c] = true
			"platform":
				for c in e["cells"]:
					p._platforms[c] = e.get("h", 2)
			"ice":
				for c in e["cells"]:
					p._ice[c] = true
			"mirror":
				p._mirrors[e["cell"]] = e.get("kind", "/")
			"slope":
				for c in e["cells"]:
					p._slopes[c] = e.get("dir", 2)
			"magnet":
				p._magnets[e["cell"]] = e.get("channel", "")
			"crate":
				for c in e["cells"]:
					p.crates[c] = p.crates.get(c, 0) + 1
			"item":
				p.items[e["cell"]] = e.get("kind", "ladder")
			"ball":
				p.balls.append(Vector3i(e["cell"].x, e["cell"].y, e.get("layer", 0)))
	p.hero_layer = s.start_layer
	for e in later:
		match e["type"]:
			"slime":
				var path: Array = e["path"]
				var idx: int = e.get("start", 0)
				p.enemies.append({"kind": "slime", "cell": path[idx], "layer": e.get("layer", 0), "alive": true, "path": path,
					"mode": e.get("mode", "pingpong"), "idx": idx, "step": 1})
			"archer":
				p.enemies.append({"kind": "archer", "cell": e["cell"], "layer": e.get("layer", 0), "alive": true,
					"facing": e.get("dir", 2), "period": e.get("period", 2), "phase": e.get("phase", 0), "rotate": e.get("rotate", 0)})
			"boar":
				p.enemies.append({"kind": "boar", "cell": e["cell"], "layer": e.get("layer", 0), "alive": true, "facing": e.get("dir", 1)})
			"wolf":
				p.enemies.append({"kind": "wolf", "cell": e["cell"], "layer": e.get("layer", 0), "alive": true})
			"turtle":
				var tpath: Array = e["path"]
				var tidx: int = e.get("start", 0)
				p.enemies.append({"kind": "turtle", "cell": tpath[tidx], "layer": e.get("layer", 0), "alive": true, "path": tpath,
					"mode": e.get("mode", "pingpong"), "idx": tidx, "step": 1})
			"shadow":
				p.enemies.append({"kind": "shadow", "cell": e["cell"], "layer": e.get("layer", 0), "alive": true,
					"mirror": e.get("mirror", false)})
		if e.get("boss", false):
			var b: Dictionary = p.enemies[-1]
			b["boss"] = true
			b["hp"] = e.get("hp", 3)
			b["max_hp"] = b["hp"]
			b["stun"] = 0
			if e.has("towers"):
				b["towers"] = e["towers"]  # 塔の射手長：当てられると次の塔へ跳び移る
				b["tower"] = 0
			if e.has("dens"):
				b["dens"] = e["dens"]  # 狼・影のぬし：当てられると次の巣へ移る
				b["den"] = 0
			if e.has("paths"):
				b["paths"] = e["paths"]  # 溶岩の大ガメ：当てられると次の道へ移る
				b["pno"] = 0
	return p

## 局面の写し（静かな表は共有する）。
func clone() -> PuzzleState:
	var p := PuzzleState.new()
	p.stage = stage
	p.hero = hero
	p.hero_layer = hero_layer
	p.facing = facing
	p.balls_held = balls_held
	p.balls = balls.duplicate()
	p.ladders_held = ladders_held
	p.ropes_held = ropes_held
	p.shard_got = shard_got
	p.ladders = ladders.duplicate()
	p.items = items.duplicate()
	p.enemies = []
	for e in enemies:
		p.enemies.append(e.duplicate())
	p.toggles = toggles.duplicate()
	p.crumbled = crumbled.duplicate()
	p.crates = crates.duplicate()
	p.filled = filled.duplicate()
	p.cooled = cooled.duplicate()
	p.turn = turn
	p.result = result
	p.dead_reason = dead_reason
	p._plates = _plates
	p._crystals = _crystals
	p._gates = _gates
	p._lifts = _lifts
	p._teleports = _teleports
	p._springs = _springs
	p._crumbles = _crumbles
	p._platforms = _platforms
	p._ice = _ice
	p._mirrors = _mirrors
	p._slopes = _slopes
	p._magnets = _magnets
	return p

## 同じ局面なら同じ値（解く道具が同じ局面を2回調べないように）。ターン数は入れないが、射手の撃つ間隔の中の位置は入れる。
func key() -> PackedInt32Array:
	var k := PackedInt32Array([hero.x, hero.y, hero_layer, balls_held, ladders_held, ropes_held])
	var bs := balls.map(func(b: Vector3i): return b.x * 4096 + b.y * 64 + b.z)
	bs.sort()
	for v in bs:
		k.append(v)
	k.append(-7)
	for c in ladders:
		k.append(hash(c))
	k.append(-1)
	k.append(int(shard_got))
	for c: Vector2i in items:
		if items[c] == "shard":
			continue  # かけらは解き方に関係しない（shard_got だけ見る）
		k.append(c.x * 64 + c.y)
	k.append(-2)
	for ch in toggles:
		if toggles[ch]:
			k.append(hash(ch))
	k.append(-3)
	for c: Vector2i in crumbled:
		k.append(c.x * 64 + c.y)
	k.append(-4)
	var cs := crates.keys()
	cs.sort()
	for c: Vector2i in cs:
		k.append(c.x * 4096 + c.y * 64 + crates[c])
	k.append(-5)
	for c: Vector2i in filled:
		k.append(c.x * 64 + c.y)
	k.append(-8)
	var co := cooled.keys().map(func(c: Vector2i): return c.x * 64 + c.y)
	co.sort()
	for v in co:
		k.append(v)
	k.append(-6)
	for e in enemies:
		if not e["alive"]:
			k.append(-9)
		elif e["kind"] == "slime":
			k.append(e["cell"].x * 64 + e["cell"].y)
			k.append(e["idx"] * 8 + (e["step"] + 1) * 2 + e["layer"])
		elif e["kind"] == "boar":
			k.append(e["cell"].x * 64 + e["cell"].y)
			k.append(e["facing"] + e["layer"] * 4 + e.get("stun", 0) * 8 + e.get("hp", 0) * 64)
		elif e["kind"] == "turtle":
			k.append(e["cell"].x * 64 + e["cell"].y)
			k.append(e["idx"] * 8 + (e["step"] + 1) * 2 + e["layer"])
			k.append(e.get("stun", 0) + e.get("hp", 0) * 16 + e.get("pno", 0) * 1024)
		elif e["kind"] == "wolf" or e["kind"] == "shadow":
			k.append(e["cell"].x * 64 + e["cell"].y)
			k.append(e["layer"] + int(e.get("mirror", false)) * 2 + e.get("stun", 0) * 4 + e.get("hp", 0) * 16 + e.get("den", 0) * 256)
		else:
			k.append(e["cell"].x * 64 + e["cell"].y)
			k.append(e["facing"] * 100 + (turn + e["phase"]) % e["period"] + e.get("hp", 0) * 1000)
	return k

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

## 押し板の上（地面の床）に何かあるか。
func _pressed(c: Vector2i) -> bool:
	if (c == hero and hero_layer == 0) or _ball_at(c, 0) or crates.has(c):
		return true
	return enemy_at(c, 0) >= 0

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

## マス c にある仕掛けのチャンネル（押し板・水晶・門・動く床・磁石）。なければ ""。
func channel_at(c: Vector2i) -> String:
	if _plates.has(c):
		return _plates[c]
	if _crystals.has(c):
		return _crystals[c]
	if _gates.has(c):
		return _gates[c]["channel"]
	if _lifts.has(c):
		return _lifts[c]["channel"]
	if _magnets.has(c):
		return _magnets[c]
	return ""

## チャンネルにつながる仕掛け：{"from": [押し板・水晶のマス], "to": [門・動く床・磁石のマス]}。
func channel_members(ch: String) -> Dictionary:
	var src: Array = []
	var dst: Array = []
	for c in _plates:
		if _plates[c] == ch:
			src.append(c)
	for c in _crystals:
		if _crystals[c] == ch:
			src.append(c)
	for c in _gates:
		if _gates[c]["channel"] == ch:
			dst.append(c)
	for c in _lifts:
		if _lifts[c]["channel"] == ch:
			dst.append(c)
	for c in _magnets:
		if _magnets[c] == ch:
			dst.append(c)
	return {"from": src, "to": dst}

## ステージにあるチャンネル（名前の順）。
func channels() -> Array:
	var out := {}
	for d in [_plates, _crystals]:
		for c in d:
			out[d[c]] = true
	for d in [_gates, _lifts]:
		for c in d:
			out[d[c]["channel"]] = true
	for c in _magnets:
		var ch: String = _magnets[c]
		if ch != "":
			out[ch] = true
	var keys := out.keys()
	keys.sort()
	return keys

func is_spring(c: Vector2i) -> bool:
	return _springs.has(c)

func is_crumble(c: Vector2i) -> bool:
	return _crumbles.has(c)

func is_crumbled(c: Vector2i) -> bool:
	return crumbled.has(c)

func is_platform(c: Vector2i) -> bool:
	return _platforms.has(c)

func platform_height(c: Vector2i) -> int:
	return _platforms.get(c, -1)

func is_ice(c: Vector2i) -> bool:
	return _ice.has(c)

func mirror_kind(c: Vector2i) -> String:
	return _mirrors.get(c, "")

func crate_count(c: Vector2i) -> int:
	return crates.get(c, 0)

## 溶岩ガメが離れて冷えた岩になったマスか。
func is_cooled(c: Vector2i) -> bool:
	return cooled.has(c)

## 溶岩ガメが離れたマスを冷えた岩にする（1マスに1回だけ。動く床・坂・島の外はそのまま）。
func _cool(c: Vector2i) -> void:
	if cooled.has(c) or _lifts.has(c) or _slopes.has(c) or crates.has(c) or height(c) < 0:
		return
	cooled[c] = true
	events.append({"t": "cool", "cell": c, "z": height(c)})

func is_water(c: Vector2i) -> bool:
	return stage.objects.get(c, "") == "~" and not filled.has(c)

## 地面の高さ。島の外・崩れた穴は -1。動く床はチャンネルで変わり、箱を積むと1つにつき1段高い。溶岩ガメの冷えた岩は1段高い。
func height(c: Vector2i) -> int:
	if not in_bounds(c) or crumbled.has(c):
		return -1
	var h: int
	if _lifts.has(c):
		var l: Dictionary = _lifts[c]
		h = l["high"] if channel_on(l["channel"]) else l["low"]
	else:
		h = stage.base_height(c)
	if h < 0:
		return -1
	if cooled.has(c):
		h += 1
	return h + crates.get(c, 0)

## 箱を数えない地面の高さ（描く地形）。
func terrain_height(c: Vector2i) -> int:
	var h := height(c)
	return h if h < 0 else h - crates.get(c, 0)

## その床の高さ（layer 0 は地面、1 は浮き足場）。
func floor_height(c: Vector2i, layer: int) -> int:
	return height(c) if layer == 0 else _platforms.get(c, -1)

func hero_z() -> int:
	return floor_height(hero, hero_layer)

## 歩けない物（木・岩・水・水晶・鏡・閉じた門）があるか（地面の床）。
func blocked_by_object(c: Vector2i) -> bool:
	var o: String = stage.objects.get(c, "")
	if o == "T" or o == "R":
		return true
	if o == "~" and not filled.has(c):
		return true
	if _crystals.has(c) or _mirrors.has(c) or _magnets.has(c):
		return true
	if _gates.has(c) and not gate_open(c):
		return true
	return false

## 地面に立てるか。
func ground_ok(c: Vector2i) -> bool:
	return height(c) >= 0 and not blocked_by_object(c)

## 床に立てるか（layer 1 は浮き足場があれば立てる）。
func floor_ok(c: Vector2i, layer: int) -> bool:
	if layer == 1:
		return _platforms.has(c)
	return ground_ok(c)

## z の高さから c へ行くときに乗る床。登れるのは up 段まで、降りられるのは down 段まで。
## 床が2つあるときは、届く中で高い方（浮き足場の下をくぐるのは、足場に届かないとき）。どこにも乗れなければ -1。
func floor_to(c: Vector2i, z: int, up: int, down: int) -> int:
	var best := -1
	var best_h := -999
	for layer in [0, 1]:
		if not floor_ok(c, layer):
			continue
		var f := floor_height(c, layer)
		if f - z <= up and z - f <= down and f > best_h:
			best = layer
			best_h = f
	return best

## 主人公や影が立てる床（地面の坂はすべるので除く）。
func _stand_floor_to(c: Vector2i, z: int, up: int, down: int) -> int:
	var best := -1
	var best_h := -999
	for layer in [0, 1]:
		if layer == 0 and _slopes.has(c):
			continue
		if not floor_ok(c, layer):
			continue
		var f := floor_height(c, layer)
		if f - z <= up and z - f <= down and f > best_h:
			best = layer
			best_h = f
	return best

func enemy_at(c: Vector2i, layer: int) -> int:
	for i in enemies.size():
		var e: Dictionary = enemies[i]
		if e["alive"] and e["cell"] == c and e["layer"] == layer:
			return i
	return -1

## 高さ z にいる敵（射手の弾と鉄球の判定）。
func enemy_at_z(c: Vector2i, z: int) -> int:
	for i in enemies.size():
		var e: Dictionary = enemies[i]
		if e["alive"] and e["cell"] == c and floor_height(c, e["layer"]) == z:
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

func _ball_at(c: Vector2i, layer: int) -> bool:
	return balls.has(Vector3i(c.x, c.y, layer))

## 高さ z にある鉄球（射手の弾を止める）。
func _ball_at_z(c: Vector2i, z: int) -> bool:
	for layer in [0, 1]:
		if _ball_at(c, layer) and floor_height(c, layer) == z:
			return true
	return false

func is_slope(c: Vector2i) -> bool:
	return _slopes.has(c)

func slope_dir(c: Vector2i) -> int:
	return _slopes.get(c, -1)

func is_magnet(c: Vector2i) -> bool:
	return _magnets.has(c)

func magnet_on(c: Vector2i) -> bool:
	var ch: String = _magnets.get(c, "")
	return ch == "" or channel_on(ch)

# ---- 主人公の行動 ----

## 向きだけ変える（ターンを使わない）。
func face(dir: int) -> void:
	facing = dir

## 歩いた先の床（-1 なら歩けない）。はしごがあれば段差を問わず地面へ。
func _move_layer(dir: int) -> int:
	var to: Vector2i = hero + DIRS[dir]
	if hero_layer == 0 and has_ladder(hero, to) and ground_ok(to) and not _slopes.has(to):
		return 0
	return _stand_floor_to(to, hero_z(), CLIMB, DROP)

## 押せる箱か（同じ高さの地面にある箱で、向こうへ動かせる）。動かせるなら箱が落ちる先の情報を返す。
func _crate_push(dir: int) -> Dictionary:
	var at: Vector2i = hero + DIRS[dir]
	if not crates.has(at) or hero_layer != 0:
		return {}
	var base := height(at) - 1  # 一番上の箱の下の高さ
	if base != hero_z() or _ball_at(at, 0):
		return {}
	var to: Vector2i = at + DIRS[dir]
	if not in_bounds(to) or crumbled.has(to) or stage.base_height(to) < 0:
		return {"to": to, "fall": "lost"}  # 島の外・穴へ落ちてなくなる
	if is_water(to) and height(to) <= base:
		return {"to": to, "fall": "water"}
	if blocked_by_object(to) or _slopes.has(to) or height(to) > base or _ball_at(to, 0):
		return {}
	var p: int = _platforms.get(to, -99)
	if p > height(to) and p <= base + 1:
		return {}  # 浮き足場の板にぶつかる
	if (to == hero and hero_layer == 0):
		return {}
	var e := enemy_at(to, 0)
	if e >= 0 and height(to) == base:
		return {}
	return {"to": to, "fall": "ground", "crush": e}

## dir へ歩けない理由（画面に出す短い言葉。2026-11-29、#104 ノーリアクションをなくす）。歩ければ ""。
func block_reason(dir: int) -> String:
	if can_move(dir) or result != Result.PLAYING:
		return ""
	var to: Vector2i = hero + DIRS[dir]
	if height(to) < 0:
		return "穴には入れない" if crumbled.has(to) else "島の外へは行けない"
	if _slopes.has(to) and platform_height(to) < 0:
		return "坂はすべって歩けない"
	var o: String = stage.objects.get(to, "")
	if o == "T":
		return "木があって通れない"
	if o == "R":
		return "岩があって通れない"
	if is_water(to):
		return "水には入れない"
	if _gates.has(to) and not gate_open(to):
		return "門が閉じている"
	if _crystals.has(to) or _mirrors.has(to) or _magnets.has(to):
		return "通れない"
	if crates.has(to):
		return "箱が動かない"
	var up := floor_height(to, 0) - hero_z()
	if up > CLIMB:
		return "%d段は登れない" % up
	if -up > DROP:
		return "%d段は高すぎて降りられない" % -up
	return ""

func can_move(dir: int, _view := -1) -> bool:
	if result != Result.PLAYING:
		return false
	if not _crate_push(dir).is_empty():
		return true
	return _move_layer(dir) >= 0

func move(dir: int, _view := -1) -> bool:
	facing = dir
	if result != Result.PLAYING:
		return false
	events = []
	_hero_step = dir
	var push := _crate_push(dir)
	if not push.is_empty():
		_push_crate(dir, push)
		var from := hero
		hero = hero + DIRS[dir]
		hero_layer = 0
		events.append({"t": "hero", "from": from, "to": hero, "kind": "push", "z0": height(from), "z1": hero_z()})
		_leave(from)
		_arrive(dir, true)
		_end_turn()
		return true
	var layer := _move_layer(dir)
	if layer < 0:
		_hero_step = -1
		return false
	_step_hero(dir, layer)
	_end_turn()
	return true

## 1マス歩く（氷なら滑り続ける）。
func _step_hero(dir: int, layer: int) -> void:
	var from := hero
	var from_layer := hero_layer
	var z0 := hero_z()
	var to: Vector2i = hero + DIRS[dir]
	hero = to
	hero_layer = layer
	var z1 := hero_z()
	var kind := "walk"
	if layer == 0 and has_ladder(from, to) and absi(z1 - z0) > 1:
		kind = "ladder"
	elif z1 > z0:
		kind = "climb"
	elif z1 < z0:
		kind = "drop"
	events.append({"t": "hero", "from": from, "to": to, "kind": kind, "z0": z0, "z1": z1})
	if from_layer == 0:
		_leave(from)  # 上の浮き足場から離れても、下の床は崩れない
	_arrive(dir, true)

func _push_crate(dir: int, push: Dictionary) -> void:
	var at: Vector2i = hero + DIRS[dir]
	var to: Vector2i = push["to"]
	var z0 := height(at)
	crates[at] -= 1
	if crates[at] <= 0:
		crates.erase(at)
	var ev := {"t": "crate", "from": at, "to": to, "z0": z0, "fall": push["fall"]}
	match push["fall"]:
		"lost":
			ev["z1"] = -4
		"water":
			filled[to] = true
			ev["z1"] = stage.base_height(to)
		_:
			crates[to] = crates.get(to, 0) + 1
			ev["z1"] = height(to)
			if push.get("crush", -1) >= 0:
				_kill(push["crush"], "crate")
	events.append(ev)

## 鉄球を落とせるか。dir が -1 なら浮き足場から真下の地面へ。
func can_drop(dir: int) -> bool:
	return not _drop_target(dir).is_empty()

## 鉄球が落ちる所：{"cell", "layer", "kill"（倒す敵の番号、なければ -1）}。落とせなければ空。
func drop_target(dir: int) -> Dictionary:
	return _drop_target(dir)

func _drop_target(dir: int) -> Dictionary:
	if result != Result.PLAYING or not has_ball:
		return {}
	var z := hero_z()
	if dir < 0:
		if hero_layer != 1 or not ground_ok(hero) or _ball_at(hero, 0):
			return {}
		var fd := height(hero)
		if fd > z:
			return {}
		var ed := enemy_at(hero, 0)
		if ed >= 0 and fd >= z:
			return {}
		return {"cell": hero, "layer": 0, "kill": ed}
	var to: Vector2i = hero + DIRS[dir]
	var layer := floor_to(to, z, 0, 99)
	if layer < 0 or _ball_at(to, layer):
		return {}
	var f := floor_height(to, layer)
	var e := enemy_at(to, layer)
	if e >= 0 and f >= z:
		return {}  # 同じ高さの敵の上には置けない
	return {"cell": to, "layer": layer, "kill": e}

func drop(dir: int, _view := -1) -> bool:
	if dir >= 0:
		facing = dir
	var t := _drop_target(dir)
	if t.is_empty():
		return false
	events = []
	var z0 := hero_z()
	balls_held -= 1
	var to: Vector2i = t["cell"]
	var b := Vector3i(to.x, to.y, t["layer"])
	balls.append(b)
	events.append({"t": "ball", "from": hero, "to": to, "z0": z0 + 1, "z1": floor_height(to, t["layer"]), "kill": t["kill"]})
	if t["kill"] >= 0:
		_ball_hits(t["kill"], b)
	else:
		_roll(b)
	_end_turn()
	return true

## ぬしが移る先：k 番から順に見て、主人公・鉄球・ほかの敵のいない所の番号（どこもふさがっていれば k 番）。
## 逃げた先に主人公が立っていて、いきなりやられるのをなくす（2026-12-24）。
func _free_spot(cells: Array, k: int, from: Vector2i) -> int:
	for n in cells.size():
		var j := (k + n) % cells.size()
		var c: Vector2i = cells[j]
		if c != from and not (c == hero and hero_layer == 0) and not _ball_at(c, 0) and enemy_at(c, 0) < 0:
			return j
	return k

## 鉄球 b が敵 i に当たった（上から）。ボスは hp が減って、鉄球は手元へはね返る。大イノシシは目を覚まして反対へ走る。
func _ball_hits(i: int, b: Vector3i) -> void:
	var e: Dictionary = enemies[i]
	var hit_cell: Vector2i = e["cell"]
	if e.get("boss", false) and e["hp"] > 1:
		e["hp"] -= 1
		e["stun"] = 0
		if e.has("dens"):
			var den_from: Vector2i = e["cell"]
			var dn := _free_spot(e["dens"], e["den"], den_from)
			var den_to: Vector2i = e["dens"][dn]
			e["den"] = (dn + 1) % e["dens"].size()
			e["cell"] = den_to
			e["layer"] = 0
			events.append({"t": "enemy", "i": i, "from": den_from, "to": den_to, "z0": floor_height(den_from, 0), "z1": floor_height(den_to, 0)})
		if e["kind"] == "wolf":
			e["stun"] = 1  # 巣へ跳んだターンは追ってこない
		elif e["kind"] == "shadow":
			e["mirror"] = not e["mirror"]
		if e.has("paths"):
			var p_from: Vector2i = e["cell"]
			var p_layer: int = e["layer"]
			var p_z0 := floor_height(p_from, p_layer)
			e["pno"] = _free_spot(e["paths"].map(func(pth): return pth[0]), (e["pno"] + 1) % e["paths"].size(), p_from)
			e["path"] = e["paths"][e["pno"]]
			e["idx"] = 0
			e["step"] = 1
			e["cell"] = e["path"][0]
			e["layer"] = 0
			events.append({"t": "enemy", "i": i, "from": p_from, "to": e["cell"], "z0": p_z0, "z1": floor_height(e["cell"], 0)})
			if p_layer == 0:
				_cool(p_from)
			e["stun"] = 1  # 移ったターンは歩かない
		if e["kind"] == "archer":
			e["period"] = maxi(1, e["period"] - 1)
			if e.has("towers"):
				var from: Vector2i = e["cell"]
				e["tower"] = _free_spot(e["towers"], (e["tower"] + 1) % e["towers"].size(), from)
				var to: Vector2i = e["towers"][e["tower"]]
				e["cell"] = to
				events.append({"t": "enemy", "i": i, "from": from, "to": to, "z0": floor_height(from, 0), "z1": floor_height(to, 0)})
			else:
				e["rotate"] = 1 if e["rotate"] == 0 else -e["rotate"]
		elif e["kind"] == "boar":
			e["facing"] = (e["facing"] + 2) % 4  # 目を覚まして反対へ走り出す
		balls.erase(b)
		balls_held += 1
		events.append({"t": "boss_hit", "i": i, "hp": e["hp"], "cell": hit_cell})
		return
	_kill(i, "ball")

## 鉄球を from から to（高さ）へ動かす。低い所の敵に当たれば倒して止まる。動けなければ false。
func _move_ball(b: Vector3i, to: Vector2i, kind: String) -> Variant:
	var from := Vector2i(b.x, b.y)
	var hb := floor_height(from, b.z)
	if not in_bounds(to) or not ground_ok(to) or crates.has(to) or _ball_at(to, 0) or (to == hero and hero_layer == 0):
		return null
	var hn := height(to)
	if hn > hb:
		return null
	var e := enemy_at(to, 0)
	if e >= 0 and hn >= hb:
		return null
	var nb := Vector3i(to.x, to.y, 0)
	balls[balls.find(b)] = nb
	events.append({"t": "ball_roll", "kind": kind, "from": from, "to": to, "z0": hb, "z1": hn})
	if e >= 0:
		_ball_hits(e, nb)
		if not balls.has(nb):
			return null
		return nb
	return nb

## 坂の上の鉄球は、坂でない所に着くまで下へ転がる。
func _roll(b: Vector3i) -> void:
	for k in MAX_SLIDE:
		var c := Vector2i(b.x, b.y)
		if b.z != 0 or not _slopes.has(c):
			return
		var nb = _move_ball(b, c + DIRS[_slopes[c]], "roll")
		if nb == null:
			return
		b = nb

## 磁石：4つの向きの直線の上で、いちばん近くにある地面の鉄球を、となりまで引き寄せる（間の物で止まる。登れない）。
func _magnets_pull() -> void:
	for m: Vector2i in _magnets:
		if not magnet_on(m):
			continue
		for d in 4:
			var c: Vector2i = m + DIRS[d]
			var found := false
			while in_bounds(c):
				if _ball_at(c, 0):
					found = true
					break
				if blocked_by_object(c) or crates.has(c) or (c == hero and hero_layer == 0):
					break
				c += DIRS[d]
			if not found:
				continue
			var b := Vector3i(c.x, c.y, 0)
			var back: Vector2i = -DIRS[d]
			while Vector2i(b.x, b.y) + back != m:
				var nb = _move_ball(b, Vector2i(b.x, b.y) + back, "magnet")
				if nb == null:
					break
				b = nb
			if balls.has(b):
				_roll(b)

## 縄で渡れるか（2マス先の同じ高さの地面へ。間は自分より高くない）。
func can_rope(dir: int) -> bool:
	if result != Result.PLAYING or ropes_held <= 0 or hero_layer != 0:
		return false
	var mid: Vector2i = hero + DIRS[dir]
	var to: Vector2i = hero + DIRS[dir] * ROPE_DIST
	if not ground_ok(to) or _slopes.has(to) or height(to) != hero_z() or crates.has(to) or enemy_at(to, 0) >= 0:
		return false
	if in_bounds(mid) and height(mid) > hero_z():
		return false
	return true

func rope(dir: int, _view := -1) -> bool:
	facing = dir
	if not can_rope(dir):
		return false
	events = []
	var from := hero
	var z0 := hero_z()
	ropes_held -= 1
	hero = hero + DIRS[dir] * ROPE_DIST
	hero_layer = 0
	events.append({"t": "hero", "from": from, "to": hero, "kind": "rope", "z0": z0, "z1": hero_z()})
	_leave(from)
	_arrive(dir, true)
	_end_turn()
	return true

## 浮き足場から真下へ降りられるか（C）。
func can_descend() -> bool:
	if result != Result.PLAYING or hero_layer != 1 or not ground_ok(hero) or _slopes.has(hero):
		return false
	var dh := hero_z() - height(hero)
	return dh >= 0 and dh <= DROP

func descend(_dir := -1, _view := -1) -> bool:
	if not can_descend():
		return false
	events = []
	var z0 := hero_z()
	hero_layer = 0
	events.append({"t": "hero", "from": hero, "to": hero, "kind": "drop", "z0": z0, "z1": hero_z()})
	_arrive(facing, true)
	_end_turn()
	return true

func can_ladder(dir: int) -> bool:
	if result != Result.PLAYING or ladders_held <= 0 or hero_layer != 0:
		return false
	var to: Vector2i = hero + DIRS[dir]
	if not ground_ok(to) or _slopes.has(to) or has_ladder(hero, to):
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
	_hero_step = -1
	match action:
		"move":
			return move(dir, view)
		"drop":
			return drop(dir, view)
		"ladder":
			return ladder(dir, view)
		"descend":
			return descend(dir, view)
		"rope":
			return rope(dir, view)
	return false

func _leave(from: Vector2i) -> void:
	if _crumbles.has(from) and not crumbled.has(from) and not (from == hero):
		crumbled[from] = true
		crates.erase(from)  # 上に積んだ箱もいっしょに落ちる
		events.append({"t": "crumble", "cell": from})

## 着いた所の効果。chain が true ならワープ・ジャンプ台・氷を使う（使った先ではもう使わない。氷は続けて滑る）。
func _arrive(dir: int, chain: bool) -> void:
	if enemy_at(hero, hero_layer) >= 0:
		return  # やられる（_end_turn で判定）
	if _ball_at(hero, hero_layer):
		balls.erase(Vector3i(hero.x, hero.y, hero_layer))
		balls_held += 1
		events.append({"t": "pickup", "cell": hero, "what": "ball"})
	if hero_layer == 0 and items.has(hero):
		var what: String = items[hero]
		items.erase(hero)
		match what:
			"ladder":
				ladders_held += 1
			"rope":
				ropes_held += 1
			"spare":
				balls_held += 1
			"shard":
				shard_got = true
		events.append({"t": "pickup", "cell": hero, "what": what})
	if not chain or hero_layer != 0:
		return
	if _ice.has(hero):
		_slide(dir)
	elif _teleports.has(hero):
		var other: Vector2i = _teleports[hero]
		if ground_ok(other) and not _slopes.has(other) and enemy_at(other, 0) < 0 and not _ball_at(other, 0) and not crates.has(other):
			events.append({"t": "teleport", "from": hero, "to": other, "z0": hero_z(), "z1": height(other)})
			hero = other
			_arrive(dir, false)
	elif _springs.has(hero):
		var land: Vector2i = hero + DIRS[dir] * SPRING_DIST
		var layer := _stand_floor_to(land, hero_z(), SPRING_UP, DROP) if in_bounds(land) else -1
		if layer >= 0:
			var from := hero
			var z0 := hero_z()
			hero = land
			hero_layer = layer
			events.append({"t": "spring", "from": from, "to": land, "z0": z0, "z1": hero_z()})
			_leave(from)
			_arrive(dir, false)

## 氷の上：止まるまで同じ向きへ滑る（登れない・敵や物にぶつかる所で止まる）。
func _slide(dir: int) -> void:
	for k in MAX_SLIDE:
		if not _ice.has(hero) or hero_layer != 0:
			return
		var to: Vector2i = hero + DIRS[dir]
		if crates.has(to) and height(to) - 1 == hero_z():
			return  # 箱にぶつかって止まる
		var layer := _stand_floor_to(to, hero_z(), 0, DROP)  # 滑っている間は登れない
		if layer < 0:
			return
		var from := hero
		var z0 := hero_z()
		hero = to
		hero_layer = layer
		events.append({"t": "hero", "from": from, "to": to, "kind": "slide", "z0": z0, "z1": hero_z()})
		_leave(from)
		if enemy_at(hero, hero_layer) >= 0:
			return
		var grab := _ball_at(hero, hero_layer)
		_arrive(dir, false)
		if grab:
			return  # 鉄球をつかんで止まる
		if _teleports.has(hero) or _springs.has(hero):
			_arrive(dir, true)
			return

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
	if enemy_at(hero, hero_layer) >= 0:
		_die("touch")
		return
	_magnets_pull()
	if result == Result.PLAYING and _cleared():
		result = Result.CLEARED
		events.append({"t": "clear"})
		return
	_enemies_walk()
	if result != Result.PLAYING:
		return
	_archers_fire()
	if result != Result.PLAYING:
		return
	_check_gates()
	if result != Result.PLAYING:
		return
	if _cleared():
		result = Result.CLEARED
		events.append({"t": "clear"})
	elif stage.par > 0 and turn >= stage.par:
		result = Result.OUT_OF_TURNS
		events.append({"t": "out_of_turns"})

## 閉じた門の中にいるものは挟まれる（主人公はやられ、敵は倒れる）。
func _check_gates() -> void:
	for i in enemies.size():
		var e: Dictionary = enemies[i]
		if e["alive"] and e["layer"] == 0 and _gates.has(e["cell"]) and not gate_open(e["cell"]):
			_kill(i, "gate")
	if hero_layer == 0 and _gates.has(hero) and not gate_open(hero):
		_die("trapped")

func _cleared() -> bool:
	for o in stage.objectives:
		if o == "goal" and (stage.objects.get(hero, "") != "G" or hero_layer != 0):
			return false
		if o == "defeat" and alive_count() > 0:
			return false
	return true

## スライムが to へ進んだときの床（-1 なら進めない）。鉄球とほかの敵と箱はふさぐ（箱には登れる）。
func _slime_layer(i: int, to: Vector2i) -> int:
	var e: Dictionary = enemies[i]
	var layer := floor_to(to, floor_height(e["cell"], e["layer"]), ENEMY_STEP, ENEMY_STEP)
	if layer < 0 or _ball_at(to, layer):
		return -1
	var other := enemy_at(to, layer)
	if other >= 0 and other != i:
		return -1
	return layer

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
		if not e["alive"]:
			continue
		if e["kind"] == "turtle" and e.get("stun", 0) > 0:
			e["stun"] -= 1
		elif e["kind"] == "slime" or e["kind"] == "turtle":
			_slime_walk(i)
		elif e["kind"] == "boar":
			_boar_walk(i)
		elif e["kind"] == "wolf":
			_wolf_walk(i)
		elif e["kind"] == "shadow":
			_shadow_walk(i)
		if result != Result.PLAYING:
			return

func _slime_walk(i: int) -> void:
	var e: Dictionary = enemies[i]
	var from: Vector2i = e["cell"]
	var step: int = e["step"]
	var j := _next_index(e, step)
	var layer := -1 if j < 0 else _slime_layer(i, e["path"][j])
	if layer < 0:
		step = -step
		j = _next_index(e, step)
		layer = -1 if j < 0 else _slime_layer(i, e["path"][j])
	e["step"] = step
	if layer < 0:
		return
	var prev_layer: int = e["layer"]
	var z0 := floor_height(from, prev_layer)
	e["idx"] = j
	e["cell"] = e["path"][j]
	e["layer"] = layer
	events.append({"t": "enemy", "i": i, "from": from, "to": e["cell"], "z0": z0, "z1": floor_height(e["cell"], layer)})
	if e["kind"] == "turtle" and prev_layer == 0:
		_cool(from)
	if e["cell"] == hero and layer == hero_layer:
		_die("touch")

## イノシシ：向いている方へまっすぐ1マス。ふさがれたら向きを変える（そのターンは動かない）。
## 低い所へはそのまま落ち、BOAR_FALL 段より高く落ちる・島の外や穴や水へ落ちると倒れる。
func _boar_walk(i: int) -> void:
	var e: Dictionary = enemies[i]
	if e.get("boss", false):
		_boss_boar_walk(i)
		return
	var from: Vector2i = e["cell"]
	var z0 := floor_height(from, e["layer"])
	var to: Vector2i = from + DIRS[e["facing"]]
	if not in_bounds(to) or height(to) < 0 and not _platforms.has(to):
		_boar_fall(i, from, to, z0, "void")
		return
	if is_water(to) and height(to) <= z0 and not (_platforms.has(to) and _platforms[to] <= z0 + 1):
		_boar_fall(i, from, to, z0, "water")
		return
	var layer := floor_to(to, z0, 1, 99)
	var blocked := layer < 0 or _ball_at(to, layer if layer >= 0 else 0)
	if not blocked:
		var other := enemy_at(to, layer)
		blocked = other >= 0
	if blocked:
		e["facing"] = (e["facing"] + 2) % 4
		events.append({"t": "enemy_turn", "i": i})
		return
	var z1 := floor_height(to, layer)
	e["cell"] = to
	e["layer"] = layer
	events.append({"t": "enemy", "i": i, "from": from, "to": to, "z0": z0, "z1": z1})
	if z0 - z1 > BOAR_FALL:
		_kill(i, "fall")
		return
	if to == hero and layer == hero_layer:
		_die("touch")

## 大イノシシ（ボス）：向いている方へ突進する（当てられるたびに1ターンに進むマスが1つ増える）。1段の上り下りはできる。
## ふさがる所（壁・木・2段以上の段差・鉄球・箱・ほかの敵）にぶつかると BOSS_STUN ターン目を回し、そのあと向きを反対に変える。
func _boss_boar_walk(i: int) -> void:
	var e: Dictionary = enemies[i]
	if e["stun"] > 0:
		e["stun"] -= 1
		if e["stun"] == 0:
			e["facing"] = (e["facing"] + 2) % 4
			events.append({"t": "enemy_turn", "i": i})
		return
	var hits: int = e.get("max_hp", e["hp"]) - e["hp"]
	var speed := 1 + hits
	for k in speed:
		var from: Vector2i = e["cell"]
		var z0 := floor_height(from, e["layer"])
		var to: Vector2i = from + DIRS[e["facing"]]
		var layer := floor_to(to, z0, 1, 1) if in_bounds(to) else -1
		var blocked := layer < 0 or _ball_at(to, layer) or crates.has(to)
		if not blocked:
			var other := enemy_at(to, layer)
			blocked = other >= 0 and other != i
		if blocked:
			e["stun"] = BOSS_STUN
			events.append({"t": "boss_stun", "i": i, "cell": from})
			return
		e["cell"] = to
		e["layer"] = layer
		events.append({"t": "enemy", "i": i, "from": from, "to": to, "z0": z0, "z1": floor_height(to, layer)})
		if to == hero and layer == hero_layer:
			_die("touch")
			return

## 狼：主人公へ1マス寄る。横と縦で離れている方から試し、ふさがれていればもう一方（1段まで上り下りできる）。
func _wolf_walk(i: int) -> void:
	var e: Dictionary = enemies[i]
	if e.get("stun", 0) > 0:
		e["stun"] -= 1
		return
	var from: Vector2i = e["cell"]
	var d := hero - from
	var dirs: Array = []
	var dx := Vector2i(signi(d.x), 0)
	var dy := Vector2i(0, signi(d.y))
	for v in ([dx, dy] if absi(d.x) >= absi(d.y) else [dy, dx]):
		if v != Vector2i.ZERO:
			dirs.append(DIRS.find(v))
	for dir in dirs:
		var to: Vector2i = from + DIRS[dir]
		var layer := _slime_layer(i, to)
		if layer < 0:
			continue
		var z0 := floor_height(from, e["layer"])
		e["cell"] = to
		e["layer"] = layer
		events.append({"t": "enemy", "i": i, "from": from, "to": to, "z0": z0, "z1": floor_height(to, layer)})
		if to == hero and layer == hero_layer:
			_die("touch")
		return

## 影：主人公が歩いたら、同じ向き（mirror なら逆）へ1マス。主人公と同じく1段登り、3段まで降りる。
func _shadow_walk(i: int) -> void:
	if _hero_step < 0:
		return
	var e: Dictionary = enemies[i]
	var r := _shadow_to(i, _hero_step)
	if r.is_empty():
		return
	var from: Vector2i = e["cell"]
	var z0 := floor_height(from, e["layer"])
	e["cell"] = r[0]
	e["layer"] = r[1]
	events.append({"t": "enemy", "i": i, "from": from, "to": r[0], "z0": z0, "z1": floor_height(r[0], r[1])})
	if r[0] == hero and r[1] == hero_layer:
		_die("touch")

## 主人公が hero_dir へ歩いたときに影が行くマス（動けなければ今のマス）。敵の動きを見せるのに使う。
func shadow_step(i: int, hero_dir: int) -> Vector2i:
	var r := _shadow_to(i, hero_dir)
	return enemies[i]["cell"] if r.is_empty() else r[0]

## 影の行き先 [マス, layer]。行けなければ []。
func _shadow_to(i: int, hero_dir: int) -> Array:
	var e: Dictionary = enemies[i]
	var dir := (hero_dir + 2) % 4 if e.get("mirror", false) else hero_dir
	var from: Vector2i = e["cell"]
	var to: Vector2i = from + DIRS[dir]
	if not in_bounds(to):
		return []
	var layer := _stand_floor_to(to, floor_height(from, e["layer"]), CLIMB, DROP)
	if layer < 0 or _ball_at(to, layer):
		return []
	var other := enemy_at(to, layer)
	if other >= 0 and other != i:
		return []
	return [to, layer]

func _boar_fall(i: int, from: Vector2i, to: Vector2i, z0: int, why: String) -> void:
	var e: Dictionary = enemies[i]
	e["cell"] = to
	events.append({"t": "enemy", "i": i, "from": from, "to": to, "z0": z0, "z1": z0 - 6})
	_kill(i, why)

## 次のターンに撃つか（撃つ前の赤い印に使う）。
func archer_fires_next(i: int) -> bool:
	var e: Dictionary = enemies[i]
	return e["alive"] and e["kind"] == "archer" and (turn + 1 + e["phase"]) % e["period"] == 0

## 弾の通り道（撃った所の次のマスから、止まったマスまで）と、止まった理由。
## 弾は射手と同じ高さのものにだけ当たり、低い所は越える。高い崖・木・岩・閉じた門・水晶・鉄球・箱で止まる。鏡で曲がる。
func shot_path(i: int) -> Dictionary:
	var e: Dictionary = enemies[i]
	var from: Vector2i = e["cell"]
	var h := floor_height(from, e["layer"])
	var dir: int = e["facing"]
	var cells: Array = []
	var turns: Array = []  # 曲がったマス
	var c: Vector2i = from + DIRS[dir]
	var steps := 0
	while in_bounds(c) and steps < 64:
		steps += 1
		var ch := height(c)
		var o: String = stage.objects.get(c, "")
		if ch > h or ((o == "T" or o == "R") and ch >= h - 1):
			return {"cells": cells, "stop": c, "hit": "wall", "turns": turns}
		if _gates.has(c) and not gate_open(c) and ch >= h - 1:
			return {"cells": cells, "stop": c, "hit": "wall", "turns": turns}
		if ch == h:
			if _crystals.has(c):
				return {"cells": cells, "stop": c, "hit": "crystal", "turns": turns}
			if _magnets.has(c):
				return {"cells": cells, "stop": c, "hit": "wall", "turns": turns}
			if _mirrors.has(c):
				cells.append(c)
				turns.append(c)
				var d: Vector2i = DIRS[dir]
				var nd := Vector2i(-d.y, -d.x) if _mirrors[c] == "/" else Vector2i(d.y, d.x)
				dir = DIRS.find(nd)
				c += nd
				continue
		if c == hero and hero_z() == h:
			cells.append(c)
			return {"cells": cells, "stop": c, "hit": "hero", "turns": turns}
		var k := enemy_at_z(c, h)
		if k >= 0:
			cells.append(c)
			return {"cells": cells, "stop": c, "hit": "enemy", "enemy": k, "turns": turns}
		if _ball_at_z(c, h):
			return {"cells": cells, "stop": c, "hit": "ball", "turns": turns}
		cells.append(c)
		c += DIRS[dir]
	return {"cells": cells, "stop": c, "hit": "none", "turns": turns}

func _archers_fire() -> void:
	for i in enemies.size():
		var e: Dictionary = enemies[i]
		if not e["alive"] or e["kind"] != "archer":
			continue
		if (turn + e["phase"]) % e["period"] == 0:
			var shot := shot_path(i)
			events.append({"t": "shot", "i": i, "from": e["cell"], "z": floor_height(e["cell"], e["layer"]),
				"dir": e["facing"], "cells": shot["cells"], "stop": shot["stop"], "hit": shot["hit"], "turns": shot["turns"]})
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
		p.events = []
		p._enemies_walk()
		var e: Dictionary = p.enemies[i]
		var eh := p.floor_height(e["cell"], e["layer"])
		if e["kind"] == "archer":
			out.append({"cell": e["cell"], "layer": e["layer"], "h": eh, "facing": e["facing"], "fires": (p.turn + e["phase"]) % e["period"] == 0, "alive": e["alive"]})
			if e["rotate"] != 0:
				e["facing"] = posmod(e["facing"] + e["rotate"], 4)
		else:
			out.append({"cell": e["cell"], "layer": e["layer"], "h": eh, "alive": e["alive"]})
		p.result = Result.PLAYING
	return out

## 行動を試した結果を写しで調べる（ホバー時の軌道プレビュー用）。
func preview_action(action: String, dir: int) -> Dictionary:
	var p := clone()
	if not p.act(action, dir, -1):
		return {"ok": false}
	return {"ok": true, "events": p.events, "hero": p.hero, "hero_layer": p.hero_layer, "hero_z": p.hero_z(),
		"result": p.result, "dead_reason": p.dead_reason}

## 確実に詰んでいる状態（動ける手が一切ない・倒す手段がすべて失われた）なら短い理由を返す。
func softlock_hint() -> String:
	if result != Result.PLAYING or turn <= 0:
		return ""
	var has_act := can_descend() or can_drop(-1)
	if not has_act:
		for d in 4:
			if can_move(d) or can_drop(d) or can_ladder(d) or can_rope(d):
				has_act = true
				break
	if not has_act:
		return "動ける手がなくなった"
	if stage.objectives.has("defeat") and alive_count() > 0:
		var hazards := enemies.any(func(e): return e["alive"] and e["kind"] in ["archer", "boar"])
		if not has_ball and balls.is_empty() and crates.is_empty() and not hazards:
			return "敵を倒す手段がなくなった"
	return ""
