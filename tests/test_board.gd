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
	board.try_action("move", 2)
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
