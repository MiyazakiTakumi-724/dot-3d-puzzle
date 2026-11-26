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
	var r := PuzzleSolver.solve(s)
	for m in r["moves"]:
		while board.busy():
			await wait_physics_frames(1)
		assert_true(board.try_action(m[0], m[1]), "%s：%s %d" % [id, m[0], m[1]])
	while board.busy():
		await wait_physics_frames(1)
	await wait_physics_frames(2)

func test_stage_02_clears_through_the_board():
	await _play("02")
	assert_eq(results, [PuzzleState.Result.CLEARED])

func test_stage_10_clears_through_the_board():
	await _play("10")
	assert_eq(results, [PuzzleState.Result.CLEARED])

func test_undo_returns_to_previous_state():
	var s := StageData.load_file("res://stages/01.json")
	board.setup(camera, s)
	var start := board.state.hero
	board.try_action("move", 0)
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
