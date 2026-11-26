extends GutTest
## すべてのステージが解けて、目標ターン数が最短の手数より少し緩いこと（docs/design.md 1章）。

func _names() -> Array:
	var names := Array(DirAccess.open("res://stages").get_files()).filter(func(n): return n.ends_with(".json"))
	names.sort()
	return names

func test_there_are_stages_growing_from_6x6():
	var names := _names()
	assert_gte(names.size(), 10)
	var first := StageData.load_file("res://stages/" + names[0])
	assert_eq(first.size, Vector2i(6, 6))
	var last := 0
	for n in names:
		var s := StageData.load_file("res://stages/" + n)
		assert_eq(s.size.x, s.size.y, "%s は正方形" % n)
		assert_gte(s.size.x, last, "%s は前より狭くない" % n)
		last = s.size.x

func test_every_stage_is_solvable_within_par():
	for n in _names():
		var s := StageData.load_file("res://stages/" + n)
		var r := PuzzleSolver.solve(s)
		assert_gt(r["turns"], 0, "%s が解ける" % n)
		assert_eq(r["turns"], s.best, "%s の最短の手数（best）が今のルールと合う" % n)
		assert_eq(s.par, PuzzleSolver.par_for(s.best), "%s の目標ターン数" % n)

func test_solution_replays_to_clear():
	var s := StageData.load_file("res://stages/02.json")
	var r := PuzzleSolver.solve(s)
	var p := PuzzleState.create(s)
	for m in r["moves"]:
		assert_true(p.act(m[0], m[1]))
	assert_eq(p.result, PuzzleState.Result.CLEARED)
