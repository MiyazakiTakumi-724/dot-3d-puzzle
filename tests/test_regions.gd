extends GutTest
## 地方・裏ステージ・瞳の記憶（2026-11-27）

func test_main_stages_open_one_by_one_and_hidden_ones_need_shards():
	var p := Progress.new()
	assert_true(Regions.unlocked(p, "01"))
	assert_false(Regions.unlocked(p, "02"))
	p.best["01"] = 10
	assert_true(Regions.unlocked(p, "02"))
	assert_false(Regions.unlocked(p, "hidden/1a"))
	for id in ["01", "02", "03", "04", "05"]:
		p.shards[id] = true
	assert_true(Regions.unlocked(p, "hidden/1a"), "かけら5つで裏1-1")
	assert_false(Regions.unlocked(p, "hidden/1b"))
	assert_eq(Regions.shard_count(p, 1), 0)

func test_next_and_labels():
	assert_eq(Regions.next_id("09"), "10")
	assert_eq(Regions.next_id("10"), "11")
	assert_eq(Regions.next_id("20"), "21")
	assert_eq(Regions.next_id("50"), "", "最後の面のあとは終わりの言葉")
	assert_eq(Regions.last_id(), "50")
	assert_eq(Regions.next_id("hidden/1a"), "")
	assert_eq(Regions.label("12"), "12")
	assert_eq(Regions.label("hidden/2b"), "裏2-2")

func test_every_stage_file_exists_and_has_a_shard():
	for id in Regions.all_ids():
		assert_true(FileAccess.file_exists("res://stages/%s.json" % id), id)
		var s := StageData.load_file("res://stages/%s.json" % id)
		if Regions.is_hidden(id):
			continue
		assert_true(s.kinds().has("shard"), "%s に記憶のかけらがある" % id)
		assert_false(s.shard_solution.is_empty(), "%s のかけらを取る手順がある" % id)
		var q := PuzzleSolver.replay(s, s.shard_solution)
		assert_true(q.shard_got and q.result == PuzzleState.Result.CLEARED, "%s のかけらは取ってクリアできる" % id)
		assert_lt(q.turn, s.par, "%s のかけらは目標ターン数の中で取れる" % id)
		assert_gte(q.turn - s.best, 2, "%s のかけらは寄り道が要る" % id)

func test_every_region_has_ten_memories_and_bosses_at_the_tenth():
	for r in Regions.LIST.size():
		for n in range(1, 11):
			assert_ne(Memories.scene(r, n), "")
		var boss := StageData.load_file("res://stages/%s.json" % Regions.LIST[r]["stages"][9])
		assert_true(boss.kinds().any(func(k): return k.begins_with("boss_")), "地方%dの10面はぬし" % (r + 1))

func test_five_regions_of_ten_and_an_ending():
	assert_eq(Regions.LIST.size(), 5)
	assert_eq(Regions.main_ids().size(), 50)
	assert_eq(Regions.LATER.size(), 0)
	assert_gt(Memories.ENDING.size(), 2)
	for r in 5:
		assert_ne(Memories.intro(r), "", "地方%dのはじめの言葉" % (r + 1))
	var last := StageData.load_file("res://stages/50.json")
	assert_true(last.kinds().has("boss_shadow"), "最後のぬしは闇の王の影")
	assert_eq(Bgm.track_for("50", last), "last")

## はじめの画面の「つづき」（2026-11-29、#073・#248）：まだクリアしていない一番先の本編の面
func test_continue_id():
	var p := Progress.new()
	assert_eq(Regions.continue_id(p), "01")
	p.best["01"] = 10
	p.best["02"] = 3
	assert_eq(Regions.continue_id(p), "03")
	for id in Regions.main_ids():
		p.best[id] = 10
	assert_eq(Regions.continue_id(p), Regions.last_id(), "全部クリアしたら最後の面")
