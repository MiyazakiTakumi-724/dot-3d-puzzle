extends GutTest
## すべてのステージが解けて、目標ターン数が最短の手数より少し緩いこと（docs/design.md 1章）。
## 最短の手数は tools/solve.gd が幅優先で出して JSON に書く（大きいステージは時間がかかるので、テストでは小さいものだけ解き直す）。

const SOLVE_UP_TO := 7  ## この広さまではテストでも解き直して、best が最短か確かめる

func _names() -> Array:
	var names := Array(DirAccess.open("res://stages").get_files()).filter(func(n): return n.ends_with(".json"))
	names.sort()
	return names

func _load(n: String) -> StageData:
	return StageData.load_file("res://stages/" + n)

func test_there_are_50_stages_growing_from_6x6():
	var names := _names()
	assert_eq(names.size(), 50)
	assert_eq(_load(names[0]).size, Vector2i(6, 6))
	assert_eq(_load(names[49]).size, Vector2i(15, 15))
	var region_last := 0
	for i in names.size():
		var n: String = names[i]
		var s := _load(n)
		assert_eq(s.size.x, s.size.y, "%s は正方形" % n)
		assert_between(s.size.x, 6, 15, "%s は 6〜15 の広さ" % n)
		if i > 0 and i % 10 == 0:
			assert_lt(s.size.x, region_last, "%s は章の始まりなので前章の終わりより少しコンパクト" % n)
		else:
			assert_gte(s.size.x, region_last, "%s は同じ章の中で前より狭くない" % n)
		region_last = s.size.x

func test_every_solution_clears_in_best_turns_and_par_is_a_bit_looser():
	for n in _names():
		var s := _load(n)
		assert_false(s.solution.is_empty(), "%s に手順がある" % n)
		var p := PuzzleSolver.replay(s, s.solution)
		assert_eq(p.result, PuzzleState.Result.CLEARED, "%s の手順でクリアできる" % n)
		assert_eq(p.turn, s.best, "%s の手順の長さが best" % n)
		assert_eq(s.par, PuzzleSolver.par_for(s.best, s.shard_solution.size()), "%s の目標ターン数" % n)

func test_small_stages_best_is_the_shortest():
	for n in _names():
		var s := _load(n)
		if s.size.x > SOLVE_UP_TO:
			continue
		var r := PuzzleSolver.solve(s)
		assert_eq(r["turns"], s.best, "%s の best が今のルールの最短" % n)

func test_new_things_come_with_points():
	var seen := {}
	for n in _names():
		var s := _load(n)
		var fresh := s.kinds().filter(func(k): return not seen.has(k))
		if not fresh.is_empty():
			assert_ne(s.points, "", "%s は新しいもの %s が出るのでポイントを書く" % [n, fresh])
		for k in s.kinds():
			seen[k] = true
		assert_true(Codex.has_all(s.kinds()), "%s に出るものが図鑑にある" % n)

func test_first_five_are_small_and_later_ones_use_natural_height():
	var names := _names()
	for i in 5:
		assert_lte(_load(names[i]).size.x, 7, "%s はやさしい広さ" % names[i])
	for i in range(5, names.size()):
		var s := _load(names[i])
		var hs := {}
		for row in s.heights:
			for h in row:
				hs[h] = true
		assert_gte(hs.size(), 3, "%s は高さが3種類以上（自然な地形）" % names[i])

func test_hidden_stages_clear_with_their_solution():
	for id in Regions.all_ids():
		if not Regions.is_hidden(id):
			continue
		var s := StageData.load_file("res://stages/%s.json" % id)
		var p := PuzzleSolver.replay(s, s.solution)
		assert_eq(p.result, PuzzleState.Result.CLEARED, "%s の手順でクリアできる" % id)
		assert_eq(p.turn, s.best, "%s の手順の長さが best" % id)
		assert_eq(s.par, PuzzleSolver.par_for(s.best), "%s の目標ターン数" % id)
		assert_ne(s.points, "", "%s にポイントがある" % id)

## 図鑑にあるものは、どれも本編で出会える（2026-12-22：動く床がどの面にもなく、図鑑が埋まらず、カスタムでも置けなかった）。
func test_everything_in_the_codex_appears_in_the_main_stages():
	var seen := {}
	for n in _names():
		for k in _load(n).kinds():
			seen[k] = true
	for id in Codex.ENTRIES:
		if not Codex.ALWAYS.has(id):
			assert_true(seen.has(id), "%s（%s）が本編のどこかに出る" % [id, Codex.entry_name(id)])

## 島の外に物を置かない。
func test_objects_and_start_stand_on_land():
	for id in Regions.all_ids():
		var s := StageData.load_file("res://stages/%s.json" % id)
		assert_gte(s.base_height(s.start), 0, "%s の主人公は陸の上" % id)
		for c in s.objects:
			assert_gte(s.base_height(c), 0, "%s の %s は陸の上" % [id, c])
