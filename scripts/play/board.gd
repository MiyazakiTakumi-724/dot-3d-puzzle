class_name PuzzleBoard
extends Node2D
## 箱庭のステージを描いて、操作を PuzzleState に渡す（ルールは PuzzleState、ここは描くだけの薄い層）。
## 地形はアクションゲームの Terrain・主人公は HeroModel・敵は EnemyModels を使う。

signal changed  ## ターンが進んだ・戻した・やり直した（画面の文字を書き直す）
signal finished(result: int)  ## クリア・やられた・ターン切れ（動きを見せ終わってから）
## 歩けなかった（理由の短い言葉。#104）。理由は同じものを BLOCK_SAY 回まで
signal blocked(reason: String)
## ほめ言葉（1手で2体以上倒した。#095）
signal praised(text: String)
## 1手進んだ（遊んだ記録を数える。起きたことは state.events）
signal acted(action: String)

const OFFSET := Vector2i(1, 1)  ## 地図のまわりに1マスの島の外を足す（ふちの柱が断面になるように）
const STEP_TIME := 0.17  ## 1歩の動きの時間（秒）
const SHOT_TIME := 0.3
const MAX_H := 9
const OUTLINE := Color(0.09, 0.07, 0.12)
## 鉄球の見た目（Extras.BALLS で選んだもの。main が入れる）
static var hero_ball := "ball_1"
## 当たった瞬間に動きを止める時間（秒。2026-11-29、桜井さんの原則 #003・#047。ターン制なので短く）
const HIT_STOP := 0.07
const HIT_STOP_BOSS := 0.12
## 歩けないときに押し返される動き（秒・px）
const BUMP_TIME := 0.16
const BUMP_PX := 3.0
## 同じ理由の言葉を出す回数（そのあとはコツンだけ）
const BLOCK_SAY := 3
static var _said := {}

var camera: StackCamera
var stage: StageData
var state: PuzzleState
var history: Array = []  ## 戻すための局面
var map: HeightMap
## 敵の動きを見せる（クリックした敵の番号 → true）。show_all は Tab
var selected := {}
var show_all := false
## 仕掛けのつながりを見せる（ダブルクリックしたチャンネル → true）
var selected_channels := {}
## true なら入力を受けない（ステージを選ぶ画面の後ろで回すとき）
var demo := false
## demo のときにカメラをゆっくり回すか（はじめの画面だけ。作る画面では回さない。2026-11-27）
var spin := true
## 枠で囲んで見せるマス（作る画面で選んだ物）
var marks: Array = []
## 作る画面でカーソルが指しているマス（なければ NO_CELL）と、その枠の色
var hover_cell := PuzzleState.NO_CELL
var hover_color := Color.WHITE

var _terrain_root: Node2D
var _props_root: Node2D
var _actors_root: Node2D
var _overlay: BoardOverlay
var _hero: StackSprite
## 地面の鉄球の絵（足りなければ増やす）
var _ball_sprites: Array = []
var _enemy_sprites: Array = []
## 浮き足場の下にあるものを板の上からふちの線で見せる（PlatformGhost）
var _ghosts: Array = []
var _terrain_sig := ""
## 動きを見せている間：{"t": 経過, "dur": 長さ}。actors の from/to を補間する
var _anim_t := 1.0
var _anim_dur := STEP_TIME
var _hero_segs: Array = []  # [{from, to, h0, h1, hop, t0, t1}]
var _enemy_moves := {}  # 番号 -> [from, to, h0, h1]
## このターンに動いた鉄球の道すじ：[{"segs": [{from, to, h0, h1, kind}], "end": 着いたマス（Vector3i）か null（手元へ戻った）}]
var _ball_paths: Array = []
var _crate_move := {}  # 押した箱：{sprite, from, to, h0, h1}
var _crates_root: Node2D
var _pick_map: HeightMap  # クリックの判定用（箱と浮き足場の高さも入れる）
## クリックした所に敵がいるときは、ダブルクリック（敵の動きを見る）かどうか分かるまで少し待つ
## 浮き足場の板の描く順番（下をくぐるものより後、上に乗るものより先）
const PLATFORM_BIAS := 4
## ボスはふつうの敵より大きく描く
const BOSS_SCALE := 1.45
## 動きの速さの倍率（設定「はやい」で 0.45）
static var speed_scale := 1.0
## グラフィック品質（1 リッチ演出・影 / 0 ふつう）
static var rich_graphics := true
## はじめからここまでの手（PuzzleSolver.encode の形）。戻すための局面（history）にも、その時までの手を付けておく（"log"）
var move_log: Array = []
var _occluder_tex: Texture2D
var _fx_t := 0.0
var _bob_props: Array = []
var _braziers: Array = []
var _queued := []  # アニメの間に押されたキー（1つだけ）
var _pending_finish := -1
var _dying := 0.0
var _confetti: Array = []
var _clear_t := -1.0
## ヒットストップの残り（この間は動きを進めない）
var _stop_t := 0.0
## 歩けなかったときに押し返される動き（残りの時間と向き）
var _bump_t := 0.0
var _bump_dir := Vector2.ZERO
var _ball_land_p := -1.0
var _ball_hit_p := -1.0
var _ball_land_cell := PuzzleState.NO_CELL
var _ball_fall_levels := 0
var _hero_turn_vis := 0.0
var _hero_land_t := 0.0
var _hero_throw_t := 0.0
var _hero_idle_t := 0.0
## 倒れてからの時間（のけぞってから横たわる）
var _down_t := 0.0
## 射手が矢を放った姿・ぬしが痛がる姿の残り（番号 → 秒）
const DOWN_DELAY := 0.16
const SHOOT_TIME := 0.36
const HURT_TIME := 0.3
var _shoot_t := {}
var _hurt_t := {}
## まだ作っていない敵の姿 [種類, ぬしか, 姿]
var _pose_queue: Array = []

func _ready() -> void:
	_terrain_root = Node2D.new()
	add_child(_terrain_root)
	_props_root = Node2D.new()
	add_child(_props_root)
	_crates_root = Node2D.new()
	add_child(_crates_root)
	_actors_root = Node2D.new()
	add_child(_actors_root)
	_overlay = BoardOverlay.new()
	_overlay.board = self
	_overlay.z_index = 4090
	add_child(_overlay)

func setup(cam: StackCamera, s: StageData) -> void:
	camera = cam
	_overlay.camera = cam
	stage = s
	hover_cell = PuzzleState.NO_CELL
	restart(false)

## はじめから。keep_history が true なら、やり直す前の盤面を 1手戻す履歴に残す。
func restart(keep_history := true) -> void:
	var prev_history: Array = []
	if keep_history and state != null and state.stage == stage and (state.turn > 0 or not history.is_empty()):
		prev_history = history.duplicate()
		if state.turn > 0:
			prev_history.append(_with_log(state.clone()))
	state = PuzzleState.create(stage)
	history = prev_history
	move_log = []
	_queued.clear()
	_stop_t = 0.0
	selected.clear()
	selected_channels.clear()
	_pending_finish = -1
	_clear_confetti()
	_rebuild_all()
	changed.emit()

func undo() -> bool:
	if history.is_empty():
		return false
	state = history.pop_back()
	move_log = state.get_meta("log", []).duplicate()
	_queued.clear()
	_stop_t = 0.0
	_pending_finish = -1
	_clear_confetti()
	_rebuild_all()
	Sfx.play("ui_close")
	changed.emit()
	return true

func _rebuild_all() -> void:
	_terrain_sig = ""
	_sync_terrain()
	_sync_props()
	_build_actors()
	_anim_t = 1.0
	_hero_segs.clear()
	_enemy_moves.clear()
	_ball_paths.clear()
	_crate_move.clear()
	_sync_crates()
	_dying = 0.0
	_hero_turn_vis = dir_turn(state.facing)
	_hero_land_t = 0.0
	_hero_throw_t = 0.0
	_hero_idle_t = 0.0
	_down_t = 0.0
	_shoot_t.clear()
	_hurt_t.clear()
	_queue_poses()
	_place_actors(1.0)

## 設定変更時に現在の盤面・地形を描き直す。
func refresh_graphics() -> void:
	if stage != null and state != null:
		_rebuild_all()

# ---- 座標 ----

static func world(c: Vector2i) -> Vector2:
	return HeightMap.cell_center(c + OFFSET)

func center() -> Vector2:
	return Vector2(stage.size + OFFSET * 2) * 8.0

## 陸（島の外でないマス）の真ん中（2026-11-29、ViewFit。広い面は陸に合わせて見る）。
func land_center() -> Vector2:
	var r := ViewFit.land_rect(stage)
	return (Vector2(r.position + OFFSET) + Vector2(r.size) * 0.5) * 16.0

## カメラが見ている向き（0 北 1 東 2 南 3 西）。
func view() -> int:
	return posmod(roundi(camera.angle / (PI / 2)), 4)

## 画面の向き（上キー＝Vector2.UP）を、いちばん近い地図の向きの番号に。
func screen_to_dir(screen_dir: Vector2) -> int:
	var w := camera.screen_dir_to_world(screen_dir)
	var best := 0
	var best_dot := -INF
	for i in 4:
		var d := Vector2(PuzzleState.DIRS[i]).dot(w)
		if d > best_dot:
			best_dot = d
			best = i
	return best

static func dir_turn(dir: int) -> float:
	var d := Vector2(PuzzleState.DIRS[dir])
	return atan2(-d.x, d.y)

# ---- 地形 ----

func _make_map() -> HeightMap:
	var m := HeightMap.new(stage.size + OFFSET * 2)
	for y in m.size.y:
		for x in m.size.x:
			m.set_void(Vector2i(x, y), true)
	for y in stage.size.y:
		for x in stage.size.x:
			var c := Vector2i(x, y)
			var mc := c + OFFSET
			var h := state.terrain_height(c)
			if state.is_crumbled(c):
				m.set_void(mc, false)
				m.set_height(mc, stage.base_height(c))
				m.set_pit(mc, true)
				continue
			if h < 0:
				continue
			m.set_void(mc, false)
			m.set_height(mc, h - 1 if state.is_slope(c) and h > 0 else h)
			var o: String = stage.objects.get(c, "")
			if o == "T" or o == "R":
				m.set_wall(mc, true)
			elif o == "~" and state.is_water(c):
				m.set_water(mc, true)
	return m

func _deco(include_dyn := false) -> Dictionary:
	var d := {"theme": stage.theme, "detail_level": 1.0 if rich_graphics else 0.0}
	var puddles := {}
	for c in stage.objects:
		match stage.objects[c]:
			"T":
				d[c + OFFSET] = _tree_look(c)
			"R":
				d[c + OFFSET] = "rock"
			"F":
				d[c + OFFSET] = "flower"
			"~":
				if stage.theme == "lava" and state.is_water(c):
					d[c + OFFSET] = "lava"  # 溶岩の谷の水は溶岩に見せる（ルールは水と同じ）
	for c: Vector2i in state.cooled:
		if not d.has(c + OFFSET) or d[c + OFFSET] == "flower":
			d[c + OFFSET] = "cooled"  # 溶岩ガメの冷えた岩は石の面に見せる（まわりの未冷却マスに石畳を広げない）
	if rich_graphics:
		if stage.theme in ["mist", "tower"]:
			for y in stage.size.y:
				for x in stage.size.x:
					var c := Vector2i(x, y)
					if state.height(c) >= 0 and not stage.objects.has(c) and not _has_floor_gimmick(c) and Terrain.variant(c, 9) == 0:
						puddles[c + OFFSET] = true
			if not puddles.is_empty():
				d["puddles"] = puddles
	if include_dyn:
		var occ := {}
		for c: Vector2i in state._gates:
			if not state.gate_open(c):
				occ[c + OFFSET] = 2.5
		for c: Vector2i in state.crates:
			occ[c + OFFSET] = float(state.crates[c])
		if not occ.is_empty():
			d["occluders"] = occ
	return d

func _has_floor_gimmick(c: Vector2i) -> bool:
	return state._plates.has(c) or state._ice.has(c) or state._crumbles.has(c) or state._slopes.has(c) \
		or state._lifts.has(c) or state._teleports.has(c) or state._springs.has(c) or state._gates.has(c) \
		or state._crystals.has(c) or state._magnets.has(c) or state._mirrors.has(c)

func _rebuild_occ_tex() -> void:
	if map == null:
		return
	_occluder_tex = ShadowMap.build_texture(map, _deco(true))

func occluder_texture() -> Texture2D:
	return _occluder_tex

func map_size_vec() -> Vector2:
	return Vector2(map.size) if map != null else Vector2.ONE

## 現在の盤面にある光源リスト（Atmosphere.set_lights 用）。
func lights(dark: bool) -> Array:
	var out: Array = []
	if state == null:
		return out
	var hz := float(state.hero_z())
	var hpos := _hero.world_pos if _hero != null else world(state.hero)
	var flick := 0.05 * sin(_fx_t * 6.5) + 0.03 * sin(_fx_t * 11.3)
	out.append([hpos, hz * StackSprite.LEVEL_PX + 10.0, 94.0 if dark else 60.0,
		(0.95 + flick) if dark else 0.25, 0.85 if dark else 0.12, hz + 1.2])
	for b in _braziers:
		var c: Vector2i = b["cell"]
		var bh := float(state.height(c)) + float(b["lift_lvl"])
		var bf := 0.06 * sin(_fx_t * 7.2 + float(c.x * 3 + c.y * 5))
		out.append([world(c), bh * StackSprite.LEVEL_PX + 5.0, 82.0, 0.92 + bf, 0.88, bh])
	for c: Vector2i in state.items:
		if state.items[c] == "shard":
			var sh := float(state.height(c))
			out.append([world(c), sh * StackSprite.LEVEL_PX + 8.0, 56.0, 0.86 + 0.08 * sin(_fx_t * 3.8), 0.9, sh + 1.0])
	for c: Vector2i in state._crystals:
		var ch := float(state.height(c))
		var on := state.channel_on(state._crystals[c])
		out.append([world(c), ch * StackSprite.LEVEL_PX + 8.0, 58.0 if on else 40.0, 0.88 if on else 0.48, 0.78 if on else 0.25, ch + 1.0])
	for c in stage.goal_cells():
		var gh := float(state.height(c))
		out.append([world(c), gh * StackSprite.LEVEL_PX + 12.0, 56.0, 0.72, 0.45 if dark else 0.2, gh + 1.4])
	if stage.theme == "lava":
		for c in stage.objects:
			if stage.objects[c] == "~" and state.is_water(c):
				var lh := float(state.terrain_height(c))
				out.append([world(c), lh * StackSprite.LEVEL_PX + 2.0, 52.0, 0.68, 0.65, lh + 0.4])
	return out

## 木の見た目は地方で変える：霧の森はとがった木と枯れ木、溶岩の谷は枯れ木、闇の塔は石の柱。
func _tree_look(c: Vector2i) -> String:
	var v := Terrain.variant(c + OFFSET, 3)
	match stage.theme:
		"mist":
			return "deadtree" if v == 0 else "pine"
		"lava":
			return "deadtree"
		"tower":
			return "column"
	return "tree" if v != 0 else "pine"

## 地形の形（高さ・穴）が変わったときだけ作り直す。
func _sync_terrain() -> void:
	var sig := PackedStringArray()
	for y in stage.size.y:
		for x in stage.size.x:
			var c := Vector2i(x, y)
			sig.append(str(state.terrain_height(c)) + ("x" if state.is_crumbled(c) else "") + ("f" if state.filled.has(c) else ""))
	var s := ",".join(sig) + ("|R" if rich_graphics else "|B")
	if s == _terrain_sig:
		return
	_terrain_sig = s
	for ch in _terrain_root.get_children():
		ch.queue_free()
	map = _make_map()
	Terrain.build(map, camera, _terrain_root, _deco())
	_rebuild_occ_tex()

## クリックで見る地面の地図：地形に、箱と浮き足場の高さを足したもの。
func _make_pick_map() -> void:
	if map == null:
		return
	_pick_map = HeightMap.new(map.size)
	for y in map.size.y:
		for x in map.size.x:
			var mc := Vector2i(x, y)
			_pick_map.set_void(mc, map.is_void(mc))
			_pick_map.set_height(mc, map.get_height(mc))
	for y in stage.size.y:
		for x in stage.size.x:
			var c := Vector2i(x, y)
			var h := maxi(state.height(c), state.platform_height(c))
			if h >= 0:
				_pick_map.set_void(c + OFFSET, false)
				_pick_map.set_height(c + OFFSET, h)

# ---- 小物（ギミック） ----

func _prop(model: VoxelModel, c: Vector2i, h: int, bias := 1, lift := 0.0) -> StackSprite:
	var s := StackSprite.new()
	s.camera = camera
	s.voxel_scale = 0.5
	s.set_model(model)
	s.world_pos = world(c)
	s.base_height = h
	s.lift_px = lift
	s.draw_bias = bias
	_props_root.add_child(s)
	return s

## 浮き足場の下（板より低い所）か。
func under_platform(pos: Vector2, h: float) -> bool:
	var ph := platform_height_at(pos)
	return ph >= 0 and h < ph - 0.05

func platform_height_at(pos: Vector2) -> int:
	return state.platform_height(HeightMap.world_to_cell(pos) - OFFSET)

## 小物の描く順番：浮き足場の下なら板より先（bias 1）。
func _bias_at(c: Vector2i, h: int, normal: int) -> int:
	var ph := state.platform_height(c)
	return 1 if ph >= 0 and h < ph else normal

## 板の下に入ったら、ふちの線で見せる。parent は元と同じ所（作り直すときにいっしょに消える）。
func _ghost(src: StackSprite, parent: Node) -> void:
	var g := PlatformGhost.new(src, self)
	parent.add_child(g)
	_ghosts.append(g)

## 毎ターン作り直す（数が少ないので軽い）。
func _sync_props() -> void:
	for ch in _props_root.get_children():
		ch.free()
	_bob_props.clear()
	_braziers.clear()
	_ghosts = _ghosts.filter(func(g): return is_instance_valid(g))
	var pairs := {}
	for e in stage.entities:
		match e["type"]:
			"teleport":
				var k := pairs.size()
				for c in e["cells"]:
					_prop(PuzzleProps.teleport(k), c, state.height(c), -1)
				pairs[k] = true
			"spring":
				_prop(PuzzleProps.spring(), e["cell"], state.height(e["cell"]), -1)
			"plate":
				_prop(Props.plate(state._pressed(e["cell"])), e["cell"], state.terrain_height(e["cell"]), -1)
			"crystal":
				var c: Vector2i = e["cell"]
				var s := _prop(Props.crystal(state.channel_on(e.get("channel", "a"))), c, state.height(c), 4)
				s.outline_color = OUTLINE
				_bob_props.append({"sprite": s, "base_lift": 0.0, "amp": 1.2, "phase": float(c.x + c.y)})
			"gate":
				var c: Vector2i = e["cell"]
				if state.gate_open(c):
					_prop(PuzzleProps.gate_open(), c, state.height(c), -1)
				else:
					var s := _prop(Props.bars(), c, state.height(c), 4)
					s.outline_color = OUTLINE
			"lift":
				for c in e["cells"]:
					_prop(PuzzleProps.lift_mark(state.channel_on(e.get("channel", "a"))), c, state.terrain_height(c), -1)
			"crumble":
				for c in e["cells"]:
					if not state.is_crumbled(c):
						_prop(PuzzleProps.cracks(), c, state.terrain_height(c), -1)
			"item":
				var c: Vector2i = e["cell"]
				if state.items.has(c):
					var kind: String = state.items[c]
					var s := _prop(PuzzleProps.item_model(kind), c, state.height(c), 1)
					s.outline_color = OUTLINE
					_ghost(s, _props_root)
					if kind == "shard":
						_bob_props.append({"sprite": s, "base_lift": 1.0, "amp": 1.8, "phase": float(c.x * 2 + c.y)})
			"platform":
				for c in e["cells"]:
					var s := _prop(PuzzleProps.platform(), c, state.platform_height(c), PLATFORM_BIAS, -PuzzleProps.PLATFORM_Z * 0.5)
					s.outline_color = OUTLINE
					if state.height(c) >= 0:
						var sh := _prop(PuzzleProps.platform_shade(), c, state.height(c), -1)
						sh.modulate.a = 0.3
			"ice":
				for c in e["cells"]:
					_prop(PuzzleProps.ice(), c, state.terrain_height(c), -1)
			"slope":
				for c in e["cells"]:
					var h := state.terrain_height(c)
					if h > 0:
						var s := _prop(PuzzleProps.slope(), c, h - 1, -1)
						s.turn = dir_turn(state.slope_dir(c))
			"magnet":
				var c: Vector2i = e["cell"]
				var s := _prop(PuzzleProps.magnet(state.magnet_on(c)), c, state.height(c), 4)
				s.outline_color = OUTLINE
			"mirror":
				var c: Vector2i = e["cell"]
				var s := _prop(PuzzleProps.mirror(e.get("kind", "/")), c, state.height(c), 4)
				s.outline_color = OUTLINE
	for c in stage.goal_cells():
		var s := _prop(PuzzleProps.flag(), c, state.height(c), _bias_at(c, state.height(c), 4))
		s.outline_color = OUTLINE
		_ghost(s, _props_root)
	for key in state.ladders:
		var parts: PackedStringArray = key.split("|")
		var a := _parse_cell(parts[0])
		var b := _parse_cell(parts[1])
		var lo := a if state.height(a) < state.height(b) else b
		var hi := b if lo == a else a
		var s := _prop(PuzzleProps.ladder(state.height(hi) - state.height(lo)), lo, state.height(lo), 3)
		s.turn = dir_turn(PuzzleState.DIRS.find(hi - lo))
		s.outline_color = OUTLINE
	for c in state.filled:
		_prop(PuzzleProps.crate_sunk(), c, stage.base_height(c), -1, -1.0)
	if stage.theme == "tower" and rich_graphics:
		for c in stage.objects:
			if stage.objects[c] == "T":
				var v := Terrain.variant(c + OFFSET, 3)
				if v != 2:
					var top_px := 35.0 if v == 0 else 31.0
					var bs := _prop(Props.brazier(0), c, state.height(c), Terrain.DECO_BIAS + 1, top_px * 0.5)
					bs.outline_color = OUTLINE
					_braziers.append({"sprite": bs, "cell": c, "lift_lvl": top_px / 16.0})
	_make_pick_map()
	_rebuild_occ_tex()

## 積んだ箱を置き直す（skip のマスの一番上の箱は、押して動いている所なので描かない）。
func _sync_crates(skip := PuzzleState.NO_CELL) -> void:
	for ch in _crates_root.get_children():
		ch.free()
	for c: Vector2i in state.crates:
		var n: int = state.crates[c]
		var bottom := state.terrain_height(c)
		for k in n:
			if c == skip and k == n - 1:
				continue
			_crate_sprite(c, bottom + k)

func _crate_sprite(c: Vector2i, h: int) -> StackSprite:
	var s := StackSprite.new()
	s.camera = camera
	s.voxel_scale = 0.5
	s.set_model(PuzzleProps.crate())
	s.world_pos = world(c)
	s.base_height = h
	s.draw_bias = 1
	s.outline_color = OUTLINE
	_crates_root.add_child(s)
	return s

static func _parse_cell(s: String) -> Vector2i:
	var p := s.split(",")
	return Vector2i(int(p[0]), int(p[1]))

# ---- 主人公・敵・鉄球 ----

func _build_actors() -> void:
	for ch in _actors_root.get_children():
		ch.free()
	_hero = _actor(_hero_model(""), 2)
	_hero.shadow_radius = 4.0
	_hero.sort_radius = 3.8
	_ball_sprites.clear()
	for k in 2:
		_add_ball_sprite()
	_enemy_sprites.clear()
	for e in state.enemies:
		var s := _actor(enemy_model(e["kind"], e.get("boss", false)), 2)
		s.shadow_radius = 5.0
		s.sort_radius = 3.8
		if e.has("facing"):
			s.turn = dir_turn(e["facing"])
		elif e["kind"] in ["slime", "turtle"] and e["path"].size() > 1:
			var next_idx: int = e["idx"] + e["step"]
			if e["mode"] == "loop":
				next_idx = posmod(next_idx, e["path"].size())
			elif next_idx < 0 or next_idx >= e["path"].size():
				next_idx = e["idx"] - e["step"]
			if next_idx >= 0 and next_idx < e["path"].size():
				var d: Vector2i = e["path"][next_idx] - e["cell"]
				if d != Vector2i.ZERO and PuzzleState.DIRS.has(d):
					s.turn = dir_turn(PuzzleState.DIRS.find(d))
		_enemy_sprites.append(s)
	_ghosts = _ghosts.filter(func(g): return is_instance_valid(g))
	if stage.has_platforms():
		for s in [_hero] + _enemy_sprites:
			_ghost(s, _actors_root)

func _add_ball_sprite() -> StackSprite:
	var b := _actor(HeroModel.ball_model(hero_ball), 3)
	b.shadow_radius = 3.0
	b.sort_radius = 3.8
	b.sort_map = map
	_ball_sprites.append(b)
	if stage.has_platforms():
		_ghost(b, _actors_root)
	return b

## パズルの敵の種類 → アクションゲームの敵の姿。
static func enemy_kind(kind: String) -> EnemyKind.Kind:
	match kind:
		"archer":
			return EnemyKind.Kind.SHOOTER
		"boar":
			return EnemyKind.Kind.CHARGER
		"wolf":
			return EnemyKind.Kind.WOLF
	return EnemyKind.Kind.WEAK

## 敵の姿（pose は EnemyModels.ALL_POSES：立つ・歩く4コマ・構え・当てる・余韻・痛い）。影は主人公を暗くした姿（ぬしは王のかんむり）。
## ぬしは引きのばさず、BOSS_SCALE 倍の細かさで組む（点の大きさがほかとそろう。2026-12-24）。
static func enemy_model(kind: String, boss := false, pose := "") -> VoxelModel:
	var zoom := BOSS_SCALE if boss else 1.0
	if kind == "shadow":
		var w := EnemyModels.WALK.find(pose)
		return PuzzleProps.shadow_hero(HeroModel.WALK[w] if w >= 0 else pose, zoom)
	if kind == "turtle":
		return PuzzleProps.lava_turtle(pose, zoom)
	if boss:
		return EnemyModels.zoomed(enemy_kind(kind), pose, zoom)
	return EnemyModels.model(enemy_kind(kind), true, pose)

func _actor(model: VoxelModel, bias: int) -> StackSprite:
	var s := StackSprite.new()
	s.camera = camera
	s.voxel_scale = 0.5
	s.set_model(model)
	s.draw_bias = bias
	s.sort_by_cell = true
	s.always_redraw = true
	s.outline_color = OUTLINE
	_actors_root.add_child(s)
	return s

func _hero_model(pose: String) -> VoxelModel:
	return HeroModel.build(hero_ball if state.has_ball else "", "", pose)

static func warm_models() -> void:
	for held in [hero_ball, ""]:
		for pose in HeroModel.ANY_POSES + ["release", "climb", "push"]:
			HeroModel.build(held, "", pose).atlas()
	HeroModel.build("", "", "down").atlas()

## この面の敵の、まだ作っていない姿（1つ 10〜40ms かかるので、面に入ってから1フレームに1つずつ作る。動いた瞬間に止まらないように）。
func _queue_poses() -> void:
	_pose_queue.clear()
	var seen := {}
	for e in state.enemies:
		var boss: bool = e.get("boss", false)
		var key := "%s/%s" % [e["kind"], boss]
		if seen.has(key):
			continue
		seen[key] = true
		for pose in EnemyModels.WALK + (["wind", "hit", "follow"] if e["kind"] == "archer" else ["hit"]) + (["hurt"] if boss else []):
			_pose_queue.append([e["kind"], boss, pose])

## 敵の、いまの姿の名前。moving は歩いている途中、q は1マスのうちどこまで進んだか（0〜1）。
## 射手は次に撃つ番のあいだ弓を引いて待ち、撃つと放つ。目を回しているぬしと、鉄球が当たったぬしは痛い姿。主人公に届いた敵はかみつく。
func enemy_pose(i: int, moving := false, q := 0.0) -> String:
	var e: Dictionary = state.enemies[i]
	if _hurt_t.get(i, 0.0) > 0.0:
		return "hurt"
	if not e["alive"]:
		return "hurt" if e.get("boss", false) else ""
	var caught: bool = state.result == PuzzleState.Result.DEAD and state.dead_reason == "touch" and e["cell"] == state.hero and e["layer"] == state.hero_layer
	if caught and (not moving or q > 0.6):
		return "hit"
	if moving:
		return EnemyModels.WALK[mini(3, int(q * 4.0))]
	if e.get("stun", 0) > 0:
		return "hurt"
	if _shoot_t.get(i, 0.0) > 0.0:
		return "hit" if _shoot_t[i] > SHOOT_TIME * 0.6 else "follow"
	if state.result == PuzzleState.Result.PLAYING and state.archer_fires_next(i):
		return "wind"
	return ""

## p（0〜1）の時点の位置に置く。
func _place_actors(p: float) -> void:
	if map != null:
		_hero.sort_map = map
		for b in _ball_sprites:
			b.sort_map = map
	# 主人公
	var hp := world(state.hero)
	var hh := float(state.hero_z())
	var hop := 0.0
	var cur_kind := ""
	var cur_q := 0.0
	for seg in _hero_segs:
		if p < seg["t0"]:
			hp = world(seg["from"])
			hh = seg["h0"]
			break
		if p <= seg["t1"]:
			var q: float = (p - seg["t0"]) / maxf(0.001, seg["t1"] - seg["t0"])
			var e := q * q * (3.0 - 2.0 * q)
			hp = world(seg["from"]).lerp(world(seg["to"]), e)
			hh = lerpf(seg["h0"], seg["h1"], _height_curve(q, seg["h0"], seg["h1"]))
			hop = sin(q * PI) * seg["hop"]
			cur_kind = String(seg.get("kind", ""))
			cur_q = q
			break
	if _bump_t > 0.0:
		hp += _bump_dir * BUMP_PX * sin(_bump_t / BUMP_TIME * PI)
	_set_actor(_hero, hp, hh, hop)
	_hero.draw_bias = _layer_bias(hp, hh, 2)
	var pose := ""
	var stride_twist := 0.0
	var fwd_px := 0.0
	if _dying > 0.0:
		pose = "hurt" if _down_t < DOWN_DELAY else "down"
	elif _hero_throw_t > 0.0:
		pose = "release"
		fwd_px = 1.4 * sin((_hero_throw_t / 0.25) * PI)
	elif p < 1.0 and not _hero_segs.is_empty():
		if cur_kind == "push":
			pose = "push"
			fwd_px = 1.2 * sin(cur_q * PI)
		elif cur_kind in ["climb", "ladder", "rope"] and cur_q < 0.75:
			pose = "climb"
		elif cur_kind == "slide":
			pose = "dodge"  # 氷の上：足を開いて低くすべる
		elif cur_kind == "spring":
			pose = "climb" if cur_q < 0.6 else "release"  # 両手を上げて跳び、開いて降りる
		elif cur_kind != "":
			pose = HeroModel.WALK[mini(3, int(cur_q * 4.0))]  # 1マスで、左足が着く → 通る → 右足が着く → 通る
			stride_twist = {"step_l": HeroAnim.STRIDE_TWIST, "step_r": -HeroAnim.STRIDE_TWIST}.get(pose, 0.0)
	elif _clear_t >= 0.0:
		pose = "release" if fmod(_clear_t, 0.9) < 0.55 else ""
	_hero.set_model(_hero_model(pose))
	var clear_twirl := 0.25 * sin(_clear_t * 6.0) if _clear_t >= 0.0 else 0.0
	_hero.turn = _hero_turn_vis + stride_twist + clear_twirl
	var screen_face := Vector2(PuzzleState.DIRS[state.facing]).rotated(-camera.angle)
	var bob_y := HeroAnim.BOB_PX if pose.begins_with("step") else 0.0
	if _clear_t >= 0.0:
		hop += absf(sin(_clear_t * 7.0)) * 5.0
		_hero.lift_px = hop
		_hero.stretch = 1.0 - 0.08 * maxf(0.0, 0.2 - fmod(_clear_t, 0.45)) * 5.0
		_hero.draw_offset = Vector2.ZERO
	elif p >= 1.0 and state.result == PuzzleState.Result.PLAYING and _dying <= 0.0:
		var breath := 0.45 * (0.5 - 0.5 * cos(maxf(0.0, _hero_idle_t - HeroAnim.BREATH_DELAY) * 2.8)) if _hero_idle_t > HeroAnim.BREATH_DELAY else 0.0
		_hero.lift_px = (hh - floori(hh)) * StackSprite.LEVEL_PX + breath
		_hero.stretch = lerpf(1.0, HeroAnim.LAND_SQUASH, sin((_hero_land_t / HeroAnim.LAND_TIME) * PI * 0.5)) if _hero_land_t > 0.0 else (1.0 - 0.02 * breath * 2.0)
		_hero.draw_offset = screen_face * fwd_px
	else:
		_hero.stretch = minf(1.08, 1.0 + maxf(0.0, hop - 2.0) * 0.006)
		_hero.draw_offset = Vector2(0, bob_y) + screen_face * fwd_px
	# 鉄球
	_place_balls(p)
	# 押した箱
	if not _crate_move.is_empty():
		var cs: StackSprite = _crate_move["sprite"]
		var q := clampf(p * 1.4, 0.0, 1.0)
		var fall := clampf((p - 0.55) / 0.45, 0.0, 1.0)
		cs.world_pos = world(_crate_move["from"]).lerp(world(_crate_move["to"]), q)
		var ch: float = lerpf(_crate_move["h0"], _crate_move["h1"], fall * fall)
		cs.base_height = floori(ch)
		cs.lift_px = (ch - floori(ch)) * StackSprite.LEVEL_PX
	# 敵
	for i in state.enemies.size():
		var e: Dictionary = state.enemies[i]
		var s: StackSprite = _enemy_sprites[i]
		s.sort_map = map
		var ep := world(e["cell"])
		var eh := float(state.floor_height(e["cell"], e["layer"]))
		var ehop := 0.0
		var moving := _enemy_moves.has(i) and p < 1.0
		if moving:
			var mv: Array = _enemy_moves[i]
			var q := clampf(p, 0.0, 1.0)
			ep = world(mv[0]).lerp(world(mv[1]), q)
			eh = lerpf(mv[2], mv[3], _height_curve(q, mv[2], mv[3]))
			ehop = sin(q * PI) * (4.0 if e["kind"] == "slime" else 1.0)  # スライムは跳ねて、足のあるものは歩く
			var cells: int = maxi(1, absi(mv[1].x - mv[0].x) + absi(mv[1].y - mv[0].y))
			s.set_model(enemy_model(e["kind"], e.get("boss", false), enemy_pose(i, true, fposmod(q * cells, 1.0))))
		else:
			s.set_model(enemy_model(e["kind"], e.get("boss", false), enemy_pose(i)))
		_set_actor(s, ep, eh, ehop)
		s.draw_bias = _layer_bias(ep, eh, 2)
		if e["kind"] == "archer" or e["kind"] == "boar":
			s.turn = dir_turn(e["facing"]) if not (_enemy_moves.has(i) and p < 1.0) else s.turn
		if _enemy_moves.has(i) and p < 1.0:
			var mv: Array = _enemy_moves[i]
			var d: Vector2i = mv[1] - mv[0]
			if d != Vector2i.ZERO and PuzzleState.DIRS.has(d):
				s.turn = dir_turn(PuzzleState.DIRS.find(d))
		s.force_hidden = not e["alive"] and not (e.has("_dying") and not e.has("_burst") and p < 1.0)

## 鉄球を置く。動いた鉄球は道すじをたどる（落とす・坂を転がる・磁石に引かれる・ボスにはね返る）。
func _place_balls(p: float) -> void:
	var spots: Array = []  # [位置, 高さ]
	var moving := p < 1.0 and not _ball_paths.is_empty()
	var ends := {}
	if moving:
		for path in _ball_paths:
			if path["end"] != null:
				ends[path["end"]] = true
			var segs: Array = path["segs"]
			var n := segs.size()
			var k := mini(n - 1, int(p * n))
			var q := clampf(p * n - k, 0.0, 1.0)
			var sg: Dictionary = segs[k]
			var pos: Vector2 = world(sg["from"]).lerp(world(sg["to"]), q if sg["kind"] != "fall" else minf(1.0, q * 1.6))
			var h: float
			match sg["kind"]:
				"fall":
					h = lerpf(sg["h0"], sg["h1"], q * q)
				"bounce":
					h = lerpf(sg["h0"], sg["h1"], q) + sin(q * PI) * 2.5
				_:
					h = lerpf(sg["h0"], sg["h1"], _height_curve(q, sg["h0"], sg["h1"]) if sg["h1"] < sg["h0"] else q)
			if not (sg["kind"] == "bounce" and q >= 0.98):
				spots.append([pos, h])
	for b: Vector3i in state.balls:
		if moving and ends.has(b):
			continue
		var c := Vector2i(b.x, b.y)
		spots.append([world(c), float(state.floor_height(c, b.z))])
	while _ball_sprites.size() < spots.size():
		_add_ball_sprite()
	for i in _ball_sprites.size():
		var s: StackSprite = _ball_sprites[i]
		s.force_hidden = i >= spots.size()
		if s.force_hidden:
			continue
		_set_actor(s, spots[i][0], spots[i][1], 0.0)
		s.draw_bias = _layer_bias(spots[i][0], spots[i][1], 3)

## 動きの合図から、鉄球の道すじを作る。
func _make_ball_paths() -> void:
	_ball_paths.clear()
	for ev in state.events:
		match ev["t"]:
			"ball":
				_ball_paths.append({"segs": [{"from": ev["from"], "to": ev["to"], "h0": float(ev["z0"]) + 0.2,
					"h1": float(ev["z1"]), "kind": "fall"}], "end": Vector3i(ev["to"].x, ev["to"].y, 0), "cell": ev["to"]})
			"ball_roll":
				var path = null
				for pth in _ball_paths:
					if pth["end"] != null and pth["cell"] == ev["from"]:
						path = pth
				if path == null:
					path = {"segs": [], "cell": ev["from"], "end": null}
					_ball_paths.append(path)
				path["segs"].append({"from": ev["from"], "to": ev["to"], "h0": float(ev["z0"]), "h1": float(ev["z1"]), "kind": ev["kind"]})
				path["cell"] = ev["to"]
				path["end"] = Vector3i(ev["to"].x, ev["to"].y, 0)
			"boss_hit":
				for pth in _ball_paths:
					if pth["end"] != null and pth["cell"] == ev["cell"]:
						var last: Dictionary = pth["segs"][-1]
						pth["segs"].append({"from": ev["cell"], "to": state.hero, "h0": last["h1"],
							"h1": float(state.hero_z() + 1), "kind": "bounce"})
						pth["end"] = null
	# 落とした所が浮き足場の上なら layer を合わせる
	for pth in _ball_paths:
		if pth["end"] == null:
			continue
		var c: Vector2i = pth["cell"]
		for b: Vector3i in state.balls:
			if b.x == c.x and b.y == c.y:
				pth["end"] = b
	_ball_land_p = -1.0
	_ball_hit_p = -1.0
	_ball_land_cell = PuzzleState.NO_CELL
	_ball_fall_levels = 0
	if not _ball_paths.is_empty():
		var first_segs: Array = _ball_paths[0]["segs"]
		if not first_segs.is_empty() and first_segs[0]["kind"] == "fall":
			_ball_land_p = 0.75 / first_segs.size()
			_ball_land_cell = first_segs[0]["to"]
			_ball_fall_levels = maxi(0, roundi(first_segs[0]["h0"] - first_segs[0]["h1"]))
		for ev in state.events:
			var is_hit: bool = ev["t"] == "boss_hit" or (ev["t"] == "enemy_die" and ev.get("by", "") == "ball")
			if not is_hit:
				continue
			for pth in _ball_paths:
				var segs: Array = pth["segs"]
				for si in segs.size():
					if segs[si]["kind"] != "bounce" and segs[si]["to"] == ev["cell"]:
						var p := (float(si) + (0.75 if segs[si]["kind"] == "fall" else 0.9)) / segs.size()
						_ball_hit_p = p if _ball_hit_p < 0.0 else minf(_ball_hit_p, p)
						break

## 浮き足場のあるマスでは、下をくぐるものは板より先に、上に乗るものは板より後に描く。
func _layer_bias(pos: Vector2, h: float, normal: int) -> int:
	var c := HeightMap.world_to_cell(pos) - OFFSET
	var ph := state.platform_height(c)
	if ph < 0:
		return normal
	return PLATFORM_BIAS + 2 if h >= ph - 0.05 else 1

## 登るときは前半で上がり、降りるときは後半で下がる（段差の角にめり込まない）。
static func _height_curve(q: float, h0: float, h1: float) -> float:
	if h1 > h0:
		return clampf(q * 1.8, 0.0, 1.0)
	if h1 < h0:
		return clampf((q - 0.35) / 0.65, 0.0, 1.0) ** 2
	return q

func _set_actor(s: StackSprite, pos: Vector2, h: float, hop: float) -> void:
	s.world_pos = pos
	s.base_height = floori(h)
	s.lift_px = (h - floori(h)) * StackSprite.LEVEL_PX + hop

# ---- 操作 ----

func busy() -> bool:
	return _anim_t < 1.0

func hover_tip() -> String:
	return _overlay.aim_tip if _overlay != null else ""

func hover_urgent() -> bool:
	return _overlay.aim_urgent if _overlay != null else false

func try_action(action: String, dir: int) -> bool:
	if demo or state.result != PuzzleState.Result.PLAYING:
		return false
	if busy():
		_queued = [action, dir]
		return false
	var before := state.clone()
	if not state.act(action, dir, -1):
		_hero.turn = dir_turn(state.facing)
		if action != "move":
			Sfx.play("miss")
		else:
			_bump(dir)
		return false
	history.append(_with_log(before))
	move_log.append(PuzzleSolver.encode(action, dir))
	_start_anim(before)
	acted.emit(action)
	changed.emit()
	return true

## 戻したときに手の記録も戻せるように、局面に今までの手を付ける。
func _with_log(s: PuzzleState) -> PuzzleState:
	s.set_meta("log", move_log.duplicate())
	return s

## 歩けない向きへ押した：コツンと押し返され、はじめの何回かは理由を出す（#104 ノーリアクションをなくす）。
func _bump(dir: int) -> void:
	_bump_t = BUMP_TIME
	_bump_dir = Vector2(PuzzleState.DIRS[dir])
	Sfx.play("block", null, -8.0)
	var why := state.block_reason(dir)
	if why != "" and int(_said.get(why, 0)) < BLOCK_SAY:
		_said[why] = int(_said.get(why, 0)) + 1
		blocked.emit(why)

## 主人公の頭の上の、画面の文字の層での位置（理由の言葉を出す所）。
func hero_hud_pos() -> Vector2:
	if _hero == null:
		return Vector2(160, 90)
	return position + scale * (_hero.position + Vector2(0, -28))

func face(dir: int) -> void:
	if demo or busy() or state.result != PuzzleState.Result.PLAYING:
		return
	state.face(dir)

## 押している向きのとなりへ鉄球（Space）。
func drop_front() -> bool:
	return try_action("drop", state.facing)

func ladder_front() -> bool:
	return try_action("ladder", state.facing)

## パッドの X：はしご・縄・浮き足場から降りる、のうちできるもの（2026-11-29）。
func special_front() -> bool:
	if state.can_descend():
		return descend()
	if state.ladders_held > 0 and state.can_ladder(state.facing):
		return ladder_front()
	if state.ropes_held > 0 and state.can_rope(state.facing):
		return try_action("rope", state.facing)
	Sfx.play("miss")
	return false

## 浮き足場から真下へ降りる（C）。
func descend() -> bool:
	return try_action("descend", -1)

## 左クリック：となりのマスなら鉄球を落とす（はしごを掛けられるならはしご、どちらもできなければ歩く）。
## 浮き足場の上で自分のマスなら、真下へ鉄球。ダブルクリックした敵は、これからの動きを出す・消す。
## 敵のいるマスへの1回目のクリックは、ダブルクリックかどうか分かるまで少し待ってから行う。
func click(screen: Vector2, double := false) -> void:
	if demo:
		return
	if double:
		# 2回目のクリック：敵や仕掛けなら動きを見せる（1回目の行動は、もうすんでいる）
		toggle_route(screen)
		return
	# すぐに動く（2026-11-27：ダブルクリックを待つと、敵の上に落とすときに遅れて感じた）
	var act := click_action(aim_cell(screen))
	if not act.is_empty():
		try_action(act[0], act[1])

## 画面の点の下の敵か仕掛けの動きを、見せる／隠す（ダブルクリック・右クリック）。何かあれば true。
func toggle_route(screen: Vector2) -> bool:
	var hit := enemy_under(screen)
	if hit >= 0:
		if selected.has(hit):
			selected.erase(hit)
		else:
			selected[hit] = true
		Sfx.play("ui_click")
		return true
	var ch := state.channel_at(cell_under(screen))
	if ch != "":
		if selected_channels.has(ch):
			selected_channels.erase(ch)
		else:
			selected_channels[ch] = true
		Sfx.play("ui_click")
		return true
	return false

## マス c をクリックしたときの行動 [行動, 向き]（なければ空）。
func click_action(c: Vector2i) -> Array:
	if c == state.hero:
		return ["drop", -1] if state.can_drop(-1) else []
	var dir := PuzzleState.DIRS.find(c - state.hero)
	if dir < 0:
		# 2マス先：縄で渡れるなら渡る
		for d in 4:
			if c == state.hero + PuzzleState.DIRS[d] * PuzzleState.ROPE_DIST and state.can_rope(d):
				return ["rope", d]
		return []
	if state.can_drop(dir):
		return ["drop", dir]
	if state.can_ladder(dir):
		return ["ladder", dir]
	return ["move", dir]

## クリックで行動するマス（2026-11-29 クリックの位置がずれていた）。見えている物のマス（主人公の体は数えない）で
## 何もできないときは、行動できるマス（自分・となり・縄の先）のうち、上の面にカーソルが入っているもの
## （AIM_SLACK px まで外れてよい）にする。遠くの木や敵の体、主人公の頭に隠れたとなりのマスも指せる。
const AIM_SLACK := 3.0

func aim_cell(screen: Vector2) -> Vector2i:
	var c := cell_under(screen, false)
	if not click_action(c).is_empty():
		return c
	var best := c
	var best_d := AIM_SLACK
	var targets: Array = [state.hero]
	for d in PuzzleState.DIRS:
		targets.append(state.hero + d)
		targets.append(state.hero + d * PuzzleState.ROPE_DIST)
	for t in targets:
		if click_action(t).is_empty():
			continue
		var dist := _top_face_distance(t, screen)
		if dist <= best_d:
			best_d = dist
			best = t
	return best

## 画面の点から、マス c の上の面（画面ではひし形）までの距離。中なら 0。
func _top_face_distance(c: Vector2i, screen: Vector2) -> float:
	var m := _pick_map if _pick_map != null else map
	var mc := c + OFFSET
	if m == null or not m.in_bounds(mc) or m.is_void(mc):
		return INF
	var z := float(m.get_height(mc) * StackSprite.LEVEL_PX)
	var o := Vector2(mc) * HeightMap.CELL_PX
	var poly := PackedVector2Array()
	for k in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
		poly.append(camera.world_to_screen(o + k * HeightMap.CELL_PX, z))
	if Geometry2D.is_point_in_polygon(screen, poly):
		return 0.0
	var best := INF
	for i in 4:
		var q := Geometry2D.get_closest_point_to_segment(screen, poly[i], poly[(i + 1) % 4])
		best = minf(best, q.distance_to(screen))
	return best

## 画面の点に見えているマス（2026-11-27 の4回目の直し）。手前から奥へ（高い所から低い所へ）1pxずつたどり、
## 地面の柱（上の面と、がけの横の面）・木や岩・主人公や敵の体のうち、はじめに当たった物のマスを返す。
## 前は上の面しか見なかったので、がけの横や木・敵の体を指すと、その奥のマスになっていた（カーソルとずれて見えた）。
## with_hero が false なら主人公の体は数えない（遊ぶときのクリック。作る画面では数える）。
func cell_under(screen: Vector2, with_hero := true) -> Vector2i:
	var m := _pick_map if _pick_map != null else map
	if m == null:
		return PuzzleState.NO_CELL
	var tall := _tall_things(with_hero)
	var z := float((MAX_H + 4) * StackSprite.LEVEL_PX)
	while z >= -PICK_BELOW:
		var w := camera.screen_to_world(screen, z)
		var mc := HeightMap.world_to_cell(w)
		if m.in_bounds(mc) and not m.is_void(mc):
			var top := float(m.get_height(mc) * StackSprite.LEVEL_PX)
			if z <= top:
				return mc - OFFSET
			var t = tall.get(mc - OFFSET)
			if t != null and z <= top + t.x and w.distance_to(HeightMap.cell_center(mc)) <= t.y:
				return mc - OFFSET
		z -= 1.0
	return HeightMap.world_to_cell(camera.screen_to_world(screen, 0)) - OFFSET

## 島のふちの柱は地面より下へ伸びて見えるので、そこまでたどる（px）
const PICK_BELOW := 20.0

## 地面より上に立つ物のマス → (高さ px, 半径 px)。木・岩と、主人公・敵の体。
func _tall_things(with_hero := true) -> Dictionary:
	var d := {}
	for c in stage.objects:
		match stage.objects[c]:
			"T":
				d[c] = Vector2(16, 9)
			"R":
				d[c] = Vector2(7, 7)
	if with_hero and is_instance_valid(_hero) and _hero.visible:
		d[state.hero] = _body(_hero)
	for i in state.enemies.size():
		if state.enemies[i]["alive"] and i < _enemy_sprites.size() and is_instance_valid(_enemy_sprites[i]):
			d[state.enemies[i]["cell"]] = _body(_enemy_sprites[i])
	return d

func _body(s: StackSprite) -> Vector2:
	var b := s.body_px()
	return Vector2(b.x * 0.9, clampf(b.y * 0.4, 5.0, 11.0))

## 画面の点の下にいる敵の番号（体の真ん中から10px以内で一番近いもの）。
func enemy_under(screen: Vector2) -> int:
	var best := -1
	var best_d := 10.0
	for i in state.enemies.size():
		if not state.enemies[i]["alive"]:
			continue
		var s: StackSprite = _enemy_sprites[i]
		var p := s.position + Vector2(0, -5)
		var d := p.distance_to(screen)
		if d < best_d:
			best_d = d
			best = i
	return best

# ---- 動きを見せる ----

func _start_anim(_before: PuzzleState) -> void:
	_hero_segs.clear()
	_enemy_moves.clear()
	_crate_move.clear()
	_shoot_t.clear()
	_hurt_t.clear()
	_sync_crates()
	_make_ball_paths()
	var hero_events: Array = []
	for ev in state.events:
		match ev["t"]:
			"hero", "spring", "teleport":
				hero_events.append(ev)
			"enemy":
				if _enemy_moves.has(ev["i"]):  # 1ターンに何マスも進む（大イノシシ）
					_enemy_moves[ev["i"]][1] = ev["to"]
					_enemy_moves[ev["i"]][3] = float(ev["z1"])
				else:
					_enemy_moves[ev["i"]] = [ev["from"], ev["to"], float(ev["z0"]), float(ev["z1"])]
			"crate":
				var to: Vector2i = ev["to"]
				var on_ground: bool = ev["fall"] == "ground"
				if on_ground:
					_sync_crates(to)
				var cs := _crate_sprite(ev["from"], ev["z0"] - 1)
				var bottom: float = ev["z1"] - 1
				if ev["fall"] == "lost":
					bottom = ev["z1"]
				_crate_move = {"sprite": cs, "from": ev["from"], "to": to, "h0": float(ev["z0"] - 1), "h1": bottom}
			"enemy_die":
				state.enemies[ev["i"]]["_dying"] = true
			"shot":
				_shoot_t[ev["i"]] = SHOOT_TIME
	# 主人公の動き：歩く・滑る・ワープ・ジャンプ台を順に
	var t := 0.0
	var n := hero_events.size()
	for k in n:
		var ev: Dictionary = hero_events[k]
		var span := 1.0 / n
		var seg := {"from": ev["from"], "to": ev["to"], "t0": t, "t1": t + span,
			"h0": float(ev["z0"]), "h1": float(ev["z1"]), "hop": 0.0, "kind": String(ev.get("kind", ""))}
		if ev["t"] == "spring":
			seg["hop"] = 18.0
			seg["kind"] = "spring"
		elif ev["t"] == "teleport":
			seg["t0"] = t + span * 0.99
		elif ev.get("kind", "") == "climb" or ev.get("kind", "") == "ladder":
			seg["climb"] = true
			seg["hop"] = 2.0
		elif ev.get("kind", "") == "rope":
			seg["hop"] = 10.0
		elif ev.get("kind", "") == "walk" or ev.get("kind", "") == "push":
			seg["hop"] = 1.0
		_hero_segs.append(seg)
		t += span
	_hero_land_t = 0.0
	_hero_idle_t = 0.0
	_hero_throw_t = 0.25 if (not _ball_paths.is_empty() and not state.has_ball) else 0.0
	var segs := n
	for pth in _ball_paths:
		segs = maxi(segs, pth["segs"].size())
	_anim_dur = STEP_TIME * speed_scale * (1.0 + 0.45 * maxi(0, segs - 1))
	_anim_t = 0.0
	_play_sounds()

func _play_sounds() -> void:
	for ev in state.events:
		match ev["t"]:
			"hero":
				match ev["kind"]:
					"climb", "ladder":
						Sfx.play("climb")
					"drop":
						Sfx.play("land")
					"slide":
						Sfx.play("step_stone", null, -9.0, 0.08, 1.45)
					"push":
						Sfx.play("push")
					"rope":
						Sfx.play("hook")
					_:
						var walk_sfx := "step_stone" if stage.theme == "tower" else ("step_gravel" if stage.theme in ["hill", "lava"] else "step_grass")
						Sfx.play(walk_sfx)
			"crate":
				if ev.get("fall", "") == "water":
					var wc: Vector2i = ev["to"]
					Sfx.play("splash", world(wc))
					_spawn_dust(wc, stage.base_height(wc), 1, Color("bfefff"))
			"spring":
				Sfx.play("enemy_jump")
			"teleport":
				Sfx.play("teleport")
			"pickup":
				Sfx.play("ball_pick" if ev["what"] == "ball" else ("skill" if ev["what"] == "shard" else "item"))
				if ev["what"] == "shard":
					_spark(_hero, 1.6, Color("7fe8ff"))
					praised.emit("記憶のかけらを手に入れた！")
			"ball":
				Sfx.play("ball_drop")
			"ball_roll":
				Sfx.play("roll")
			"boss_hit":
				pass  # 鉄球が当たった瞬間に（_burst）
			"cool":
				Sfx.play("stomp", world(ev["cell"]), -2.0)
				_spawn_dust(ev["cell"], ev["z"], 1, Color("ff8a2a"))
			"boss_stun":
				Sfx.play("stomp")
				camera.shake(2.0)
			"enemy_die":
				Sfx.play("enemy_die")
			"enemy_turn":
				Sfx.play("land")
			"shot":
				Sfx.play("enemy_shoot")
				_overlay.add_shot(ev, SHOT_TIME)
			"crystal":
				Sfx.play("switch")
			"crumble":
				Sfx.play("crack")
			"ladder":
				Sfx.play("push")
			"die":
				Sfx.play("die")
			"clear":
				Sfx.play("level_up")
			"out_of_turns":
				Sfx.play("warn")

func _process(delta: float) -> void:
	_fx_t += delta
	if camera == null or state == null:
		return
	for bp in _bob_props:
		var sp: StackSprite = bp["sprite"]
		if is_instance_valid(sp):
			sp.lift_px = float(bp["base_lift"]) + sin(_fx_t * 3.0 + float(bp["phase"])) * float(bp["amp"])
	if not _braziers.is_empty():
		var bf := int(_fx_t * 7.0) % 3
		for bz in _braziers:
			var bsp: StackSprite = bz["sprite"]
			if is_instance_valid(bsp):
				bsp.set_model(Props.brazier(bf))
	if _bump_t > 0.0:
		_bump_t = maxf(0.0, _bump_t - delta)
	_hero_turn_vis = lerp_angle(_hero_turn_vis, dir_turn(state.facing), minf(1.0, 22.0 * delta))
	_hero_land_t = maxf(0.0, _hero_land_t - delta)
	_hero_throw_t = maxf(0.0, _hero_throw_t - delta)
	if _anim_t >= 1.0 and _clear_t < 0.0 and _hero_throw_t <= 0.0:
		_hero_idle_t += delta
	else:
		_hero_idle_t = 0.0
	_down_t = _down_t + delta if _dying > 0.0 else 0.0
	for d: Dictionary in [_shoot_t, _hurt_t]:
		for i in d.keys():
			d[i] -= delta
			if d[i] <= 0.0:
				d.erase(i)
	if not _pose_queue.is_empty() and _anim_t >= 1.0:
		var next: Array = _pose_queue.pop_front()
		enemy_model(next[0], next[1], next[2]).atlas()
	if _stop_t > 0.0:
		_stop_t -= delta  # ヒットストップ：動きを止める（火花と倒れる敵は動く）
	elif _anim_t < 1.0:
		var before := _anim_t
		_anim_t = minf(1.0, _anim_t + delta / _anim_dur)
		if _ball_land_p >= 0.0 and before < _ball_land_p and _anim_t >= _ball_land_p:
			var wet: bool = state.in_bounds(_ball_land_cell) and str(stage.objects.get(_ball_land_cell, "")) == "~" and state.is_water(_ball_land_cell)
			if wet:
				Sfx.play("splash", world(_ball_land_cell))
				_spawn_dust(_ball_land_cell, stage.base_height(_ball_land_cell), _ball_fall_levels, Color("bfefff"))
			else:
				Sfx.play("ball_land")
				if state.in_bounds(_ball_land_cell):
					_spawn_dust(_ball_land_cell, state.height(_ball_land_cell), _ball_fall_levels, ImpactDust.COLOR)
				camera.shake(1.5)
		if _ball_hit_p >= 0.0 and before < _ball_hit_p and _anim_t >= _ball_hit_p:
			_burst(true)
		if _anim_t >= 1.0:
			_burst(false)
			_finish_anim()
	_place_actors(_anim_t)
	for g in _ghosts:
		if is_instance_valid(g):
			g.sync()
	if _clear_t >= 0.0:
		_clear_t += delta
		_step_confetti(delta)
	if demo and spin:
		camera.angle = wrapf(camera.angle + delta * 0.25, -PI, PI)

## 倒れた敵の最後（2026-11-29、#130 ヒットマーク・#095）：火花と、白く光って飛んで消える姿（DefeatFx）。
## 鉄球で倒したときは鉄球が着いた瞬間（hit）に止めて、ほかの倒れ方（弾・門・箱）は動きの終わりに。
## ボスに当てたときも、着いた瞬間に火花と止め。1手で2体以上倒したら「まとめて倒した！」。
func _burst(hit: bool) -> void:
	var kills := 0
	var boss := false
	var boss_killed := false
	for ev in state.events:
		if ev["t"] == "boss_hit" and hit:
			boss = true
	for i in state.enemies.size():
		var e: Dictionary = state.enemies[i]
		if not e.has("_dying") or e.has("_burst"):
			continue
		e["_burst"] = true
		kills += 1
		if e.get("boss", false):
			boss_killed = true
		var s: StackSprite = _enemy_sprites[i]
		_spark(s, 2.0 if e.get("boss", false) else 1.3, Color("ffd23f"))
		if e.get("boss", false):
			_spark(s, 2.4, Color.WHITE)
		var fx := DefeatFx.new()
		fx.setup_from(s, s.world_pos - world(state.hero), s.turn, hit)
		fx.sort_map = s.sort_map
		fx.sort_by_cell = true
		_actors_root.add_child(fx)
		s.force_hidden = true
	if boss_killed:
		Sfx.play("strike")
		camera.shake(3.5)
	if boss:
		for i in state.enemies.size():
			var e2: Dictionary = state.enemies[i]
			if e2.get("boss", false) and e2["alive"]:
				var bs: StackSprite = _enemy_sprites[i]
				_spark(bs, 1.8, Color.WHITE)
				_hurt_t[i] = HURT_TIME
				bs.hit_shake(HIT_STOP_BOSS, 1.5)
				bs.white_flash = 1.0
				get_tree().create_timer(0.12).timeout.connect(func(): if is_instance_valid(bs): bs.white_flash = 0.0)
		Sfx.play("strike")
		camera.shake(3.0)
	if hit and (kills > 0 or boss):
		var mul := 1.5 if boss_killed else 1.0
		_stop_t = (HIT_STOP_BOSS if boss or boss_killed or kills > 1 else HIT_STOP) * mul * speed_scale
	if kills >= 2:
		praised.emit("まとめて倒した！")

func _spawn_dust(c: Vector2i, h: int, levels: int, col: Color) -> void:
	var dust := ImpactDust.new()
	dust.setup(camera, world(c), h, levels, col)
	_actors_root.add_child(dust)

func _spark(s: StackSprite, power: float, col: Color) -> void:
	var sp := HitSpark.new()
	sp.setup(camera, s.world_pos, s.base_height * StackSprite.LEVEL_PX + s.lift_px + 6.0, power, col)
	sp.z_index = 4000
	_actors_root.add_child(sp)

func _finish_anim() -> void:
	_stop_t = 0.0
	for e in state.enemies:
		e.erase("_dying")
		e.erase("_burst")
	_sync_terrain()
	_sync_props()
	_sync_crates()
	if not _hero_segs.is_empty():
		var last_seg: Dictionary = _hero_segs.back()
		if float(last_seg["h1"]) < float(last_seg["h0"]) or float(last_seg["hop"]) >= 8.0:
			_hero_land_t = HeroAnim.LAND_TIME
	_hero_segs.clear()
	_enemy_moves.clear()
	_ball_paths.clear()
	_crate_move.clear()
	if state.result != PuzzleState.Result.PLAYING:
		_queued.clear()
		if state.result == PuzzleState.Result.DEAD:
			_dying = 1.0
			camera.shake(2.0)
		elif state.result == PuzzleState.Result.CLEARED:
			_start_confetti()
		finished.emit(state.result)
		return
	if not _queued.is_empty():
		var q: Array = _queued
		_queued = []
		try_action(q[0], q[1])

# ---- クリアの紙吹雪 ----

const CONFETTI_COLORS := [Color("ffd23f"), Color("e8463a"), Color("5ad0ff"), Color("8fdc5a"), Color("ff8fb3"), Color("fff6d0")]

func _start_confetti() -> void:
	_clear_t = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k in 60:
		var s := StackSprite.new()
		s.camera = camera
		s.voxel_scale = 0.5
		s.set_model(PuzzleProps.confetti(CONFETTI_COLORS[k % CONFETTI_COLORS.size()]))
		s.draw_bias = 7
		var p := world(state.hero) + Vector2(rng.randf_range(-6, 6), rng.randf_range(-6, 6))
		s.world_pos = p
		s.base_height = state.hero_z()
		s.set_meta("v", Vector3(rng.randf_range(-40, 40), rng.randf_range(-40, 40), rng.randf_range(60, 120)))
		s.set_meta("z", 8.0)
		s.always_redraw = true
		_actors_root.add_child(s)
		_confetti.append(s)

func _step_confetti(delta: float) -> void:
	for s: StackSprite in _confetti:
		var v: Vector3 = s.get_meta("v")
		v.z -= 140.0 * delta
		v.x *= 0.98
		v.y *= 0.98
		var z: float = s.get_meta("z") + v.z * delta
		if z < 0.0:
			z = 0.0
			v = Vector3.ZERO
		s.set_meta("v", v)
		s.set_meta("z", z)
		s.world_pos += Vector2(v.x, v.y) * delta
		s.lift_px = z
		s.turn += delta * 6.0

func _clear_confetti() -> void:
	for s in _confetti:
		if is_instance_valid(s):
			s.queue_free()
	_confetti.clear()
	_clear_t = -1.0
