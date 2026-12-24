extends GutTest
## 遊ぶ画面（PuzzleBoard）を実際に動かす：最短の手順を1手ずつ入れて、動きを見せ終わるとクリアになる。

var board: PuzzleBoard
var camera: StackCamera
var results: Array = []

func before_each():
	camera = StackCamera.new()
	add_child_autofree(camera)
	board = PuzzleBoard.new()
	add_child_autofree(board)
	results = []
	board.finished.connect(func(r): results.append(r))

func _play(id: String) -> void:
	var s := StageData.load_file("res://stages/%s.json" % id)
	board.setup(camera, s)
	for text in s.solution:
		var m := PuzzleSolver.decode(text)
		while board.busy():
			await wait_physics_frames(1)
		assert_true(board.try_action(m[0], m[1]), "%s：%s" % [id, text])
	while board.busy():
		await wait_physics_frames(1)
	await wait_physics_frames(2)

## 新しいギミックが出るステージを、遊ぶ画面で最後まで進める（描く側がこわれていないか）。
func test_stages_clear_through_the_board():
	for id in ["02", "05", "08", "12", "16", "20"]:
		results = []
		await _play(id)
		assert_eq(results, [PuzzleState.Result.CLEARED], "%s がクリアになる" % id)

func test_click_on_own_cell_on_a_platform_drops_straight_down():
	var s := StageData.from_dict({"heights": ["303", "000"], "objects": ["@.G", "..."], "objectives": ["goal"],
		"entities": [{"type": "platform", "cells": [[1, 0]], "h": 3}]})
	board.setup(camera, s)
	assert_eq(board.click_action(Vector2i(0, 0)), [], "地面の上で自分のマスは何もしない")
	board.try_action("move", 1)
	while board.busy():
		await wait_physics_frames(1)
	assert_eq(board.click_action(Vector2i(1, 0)), ["drop", -1])
	assert_eq(board.click_action(Vector2i(2, 0)), ["drop", 1])

func test_undo_returns_to_previous_state():
	var s := StageData.load_file("res://stages/01.json")
	board.setup(camera, s)
	var start := board.state.hero
	var first: Array = PuzzleSolver.decode(s.solution[0])  # 地図を作り直しても歩ける向き（最短の手順の1手目）
	board.try_action(first[0], first[1])
	assert_ne(board.state.hero, start)
	assert_true(board.undo())
	assert_eq(board.state.hero, start)
	assert_eq(board.state.turn, 0)

func test_screen_direction_follows_camera():
	var s := StageData.load_file("res://stages/01.json")
	board.setup(camera, s)
	camera.angle = 0.0
	assert_eq(board.screen_to_dir(Vector2.UP), 0)
	camera.angle = PI / 2
	assert_eq(board.screen_to_dir(Vector2.UP), 1, "東を見ていれば上キーは東")
	assert_eq(board.view(), 1)

## 主人公の頭で隠れた奥のマスを指すと、その奥のマスになる（2026-11-29 クリックの位置がずれていた）。
func test_pointing_behind_the_hero_head_aims_at_the_cell_behind():
	var s := StageData.from_dict({"heights": ["000", "000", "000"], "objects": ["..G", ".@.", "..."], "objectives": ["goal"]})
	board.setup(camera, s)
	await wait_physics_frames(2)
	camera.angle = 0.0
	var at := camera.world_to_screen(PuzzleBoard.world(Vector2i(1, 1)), 0.0)
	assert_eq(board.aim_cell(at + Vector2(0, -12)), Vector2i(1, 0), "頭の後ろは北のマス")
	assert_eq(board.click_action(board.aim_cell(at + Vector2(0, -12))), ["drop", 0], "鉄球を持っているので北へ落とす")
	assert_eq(board.aim_cell(at + Vector2(16, 0)), Vector2i(2, 1), "右は東のマス")

## 遠くの木に隠れたとなりのマスを指しても、そのとなりのマスになる。
func test_pointing_at_a_neighbor_hidden_by_a_far_tree_aims_at_the_neighbor():
	var s := StageData.from_dict({"heights": ["000", "000", "000", "000"], "objects": ["...", ".@.", "...", ".T."], "objectives": ["goal"]})
	board.setup(camera, s)
	await wait_physics_frames(2)
	camera.angle = 0.0  # 北が画面の上：木（1,3）はとなりのマス（1,2）の手前にあり、その上の面を隠す
	var at := camera.world_to_screen(PuzzleBoard.world(Vector2i(1, 2)), 0.0)
	assert_eq(board.cell_under(at), Vector2i(1, 3), "見えているのは手前の木")
	var c: Vector2i = board.aim_cell(at)
	assert_eq(c, Vector2i(1, 2), "となりの南のマス")

func test_restart_is_undoable_and_reset_clears_history():
	var s := StageData.load_file("res://stages/01.json")
	board.setup(camera, s)
	var start := board.state.hero
	var first: Array = PuzzleSolver.decode(s.solution[0])  # 地図を作り直しても歩ける向き（最短の手順の1手目）
	board.try_action(first[0], first[1])
	var moved := board.state.hero
	assert_ne(moved, start)
	board.restart(true)
	assert_eq(board.state.turn, 0)
	assert_eq(board.state.hero, start)
	assert_true(board.undo(), "やり直しは1手戻すで戻せる")
	assert_eq(board.state.turn, 1)
	assert_eq(board.state.hero, moved)
	board.restart(false)
	assert_false(board.undo(), "最初からの初期化では履歴を残さない")

func test_camera_sensitivity_scales_mouse_drag():
	var ev := InputEventMouseMotion.new()
	ev.button_mask = MOUSE_BUTTON_MASK_RIGHT
	ev.relative = Vector2(50.0, 0.0)
	camera.angle = 0.0
	camera.sensitivity = 0.5
	camera._unhandled_input(ev)
	var a_slow := camera.angle
	camera.angle = 0.0
	camera.sensitivity = 2.0
	camera._unhandled_input(ev)
	var a_fast := camera.angle
	assert_almost_eq(a_fast, a_slow * 4.0, 0.001)

func test_move_log_lights_and_occluder_texture():
	var s := StageData.load_file("res://stages/45.json")
	board.setup(camera, s)
	assert_not_null(board.occluder_texture())
	var dark_lights := board.lights(true)
	assert_gt(dark_lights.size(), 1, "塔の面では光源リストが生成される")
	assert_eq(board.move_log, [])
	for d in 4:
		if board.state.can_move(d):
			board.try_action("move", d)
			break
	assert_eq(board.move_log.size(), 1)
	board.undo()
	assert_eq(board.move_log.size(), 0)

func _find_sprite(parent: Node, cell: Vector2i, bias: int) -> StackSprite:
	var pos := PuzzleBoard.world(cell)
	for ch in parent.get_children():
		if ch is StackSprite and ch.world_pos.distance_to(pos) < 0.5 and ch.draw_bias == bias:
			return ch
	return null

func _refresh_all_sprites() -> void:
	camera.focus = board.land_center()
	for root in [board._terrain_root, board._props_root, board._crates_root, board._actors_root]:
		for ch in root.get_children():
			if ch is StackSprite:
				ch.refresh()

func _replay_moves(moves: Array) -> void:
	for m in moves:
		var mv := PuzzleSolver.decode(m)
		board.state.act(mv[0], mv[1], -1)
	board._rebuild_all()

func test_depth_sorting_behind_platform_cliff_and_obstacles():
	# 画像1: 浮き足場の奥や下にいるスライムが足場の手前に出ない
	board.setup(camera, StageData.load_file("res://stages/05.json"))
	_replay_moves(["E", "E", "S"])  # Turn 3: スライムが (4, 3) 浮き足場の下
	camera.angle = -0.4
	_refresh_all_sprites()
	var slime: StackSprite = board._enemy_sprites[0]
	var plat_mid := _find_sprite(board._props_root, Vector2i(4, 3), PuzzleBoard.PLATFORM_BIAS)
	var plat_right := _find_sprite(board._props_root, Vector2i(5, 3), PuzzleBoard.PLATFORM_BIAS)
	assert_not_null(plat_mid)
	assert_not_null(plat_right)
	assert_eq(slime.draw_bias, 1, "足場の下のスライムは bias=1")
	assert_lt(slime.z_index, plat_mid.z_index, "足場の下にいるスライムは足場より後ろ")
	board.state.act("move", 1, -1)  # Turn 4: スライムが (4, 2) 浮き足場の奥へ移動
	board._rebuild_all()
	_refresh_all_sprites()
	slime = board._enemy_sprites[0]
	plat_mid = _find_sprite(board._props_root, Vector2i(4, 3), PuzzleBoard.PLATFORM_BIAS)
	plat_right = _find_sprite(board._props_root, Vector2i(5, 3), PuzzleBoard.PLATFORM_BIAS)
	assert_lt(slime.z_index, plat_mid.z_index, "足場の奥にいるスライムは中段足場より後ろ")
	assert_lt(slime.z_index, plat_right.z_index, "足場の奥にいるスライムは右端足場より後ろ")

	# 画像2: 高い崖 [4, 5] の奥にいる主人公が崖の手前に描かれない
	board.setup(camera, StageData.load_file("res://stages/08.json"))
	_replay_moves(["W", "N", "N", "N", "W", "W"])
	camera.angle = -0.65
	_refresh_all_sprites()
	var cliff := _find_sprite(board._terrain_root, Vector2i(4, 5), -2)
	assert_not_null(cliff)
	assert_lt(board._hero.z_index, cliff.z_index, "崖の奥にいる主人公は崖より後ろ")

	# 画像3: 岩 [0, 5] や木 [1, 6] の奥にいる大イノシシが障害物の手前に出ない
	board.setup(camera, StageData.load_file("res://stages/10.json"))
	_replay_moves(["E", "W", "E", "W", "E"])
	var boar: StackSprite = board._enemy_sprites[0]
	camera.angle = 0.25
	_refresh_all_sprites()
	var rock := _find_sprite(board._terrain_root, Vector2i(0, 5), Terrain.DECO_BIAS)
	assert_not_null(rock)
	assert_lt(boar.z_index, rock.z_index, "岩が手前に見える角度では岩がイノシシより手前")
	camera.angle = -0.25
	_refresh_all_sprites()
	var tree := _find_sprite(board._terrain_root, Vector2i(1, 6), Terrain.DECO_BIAS)
	assert_not_null(tree)
	assert_lt(boar.z_index, tree.z_index, "木が手前に見える角度では木がイノシシより手前")

func test_title_screen_has_quit_button():
	var menus := PuzzleMenus.new()
	menus.progress = Progress.new()
	menus.stage_ids = Regions.all_ids()
	add_child_autofree(menus)
	menus.open("title")
	var btns: Array = []
	menus._collect_buttons(menus._pages["title"], btns)
	var found := false
	for b: Button in btns:
		if b.text == "ゲームを閉じる" and b.visible:
			found = true
	assert_true(found, "タイトル画面に『ゲームを閉じる』ボタンがある")

# ---- 2026-12-24 のデバッグ：手の記録（作った面の手順・挑戦の判定に使う）は、戻す・やり直すでもずれない ----

func _do(action: String, dir: int) -> void:
	assert_true(board.try_action(action, dir))
	while board.busy():
		await wait_physics_frames(1)

func test_move_log_follows_restart_and_undo():
	board.setup(camera, StageData.from_dict({"heights": ["0000", "0000"], "objects": ["@...", "...G"], "objectives": ["goal"], "entities": []}))
	await _do("move", 1)
	await _do("move", 1)
	assert_eq(board.move_log, ["E", "E"])
	board.restart()
	assert_eq(board.move_log, [], "やり直したら空")
	await _do("move", 2)
	assert_eq(board.move_log, ["S"])
	board.undo()
	assert_eq(board.move_log, [])
	board.undo()
	assert_eq(board.move_log, ["E", "E"], "やり直す前に戻る")
	board.undo()
	assert_eq(board.move_log, ["E"])
