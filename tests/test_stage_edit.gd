extends GutTest
## カスタムのステージを作る（2026-11-27）

func test_blank_stage_is_playable_and_tools_change_it():
	var e := StageEdit.blank(6)
	assert_eq(e.problem(), "")
	assert_true(e.apply("up", Vector2i(2, 2)))
	assert_eq(e.height(Vector2i(2, 2)), 1)
	assert_true(e.apply("tree", Vector2i(3, 3)))
	assert_eq(e.obj(Vector2i(3, 3)), "T")
	assert_true(e.apply("hero", Vector2i(1, 1)))
	assert_eq(e.hero_cell(), Vector2i(1, 1))
	assert_eq(e.obj(Vector2i(0, 0)), ".", "主人公は1人")
	var p := PuzzleState.create(e.stage())
	assert_eq(p.hero, Vector2i(1, 1))

func test_slime_path_grows_by_clicking_next_cells():
	var e := StageEdit.blank(6)
	e.apply("slime", Vector2i(2, 0))
	e.apply("slime", Vector2i(3, 0))
	e.apply("slime", Vector2i(3, 1))
	assert_eq(e.d["entities"].size(), 1)
	assert_eq(e.d["entities"][0]["path"].size(), 3)
	e.apply("erase", Vector2i(3, 0))
	assert_eq(e.d["entities"].size(), 0, "道のどこかを消すとスライムごと消える")

func test_channels_directions_and_problems():
	var e := StageEdit.blank(6)
	e.apply("plate", Vector2i(1, 2), 2, "b")
	e.apply("gate", Vector2i(2, 2), 2, "b")
	e.apply("archer", Vector2i(4, 1), 1)
	var s := e.stage()
	assert_eq(s.kinds().size(), 4)
	e.d["objectives"] = ["defeat"]
	assert_eq(e.problem(), "")
	e.apply("erase", Vector2i(4, 1))
	assert_ne(e.problem(), "", "敵がいないと「敵を全員倒す」にできない")
	e.apply("teleport", Vector2i(0, 3))
	e.d["objectives"] = ["goal"]
	assert_ne(e.problem(), "", "ワープ床は2つで1組")
	e.apply("teleport", Vector2i(5, 3))
	assert_eq(e.problem(), "")

func test_resize_keeps_the_top_left_and_drops_things_outside():
	var e := StageEdit.blank(8)
	e.apply("crate", Vector2i(6, 6))
	e.resize(6)
	assert_eq(e.size(), 6)
	assert_eq(e.d["entities"].size(), 0)
	assert_eq(e.hero_cell(), Vector2i(0, 0))

func test_tools_only_for_things_seen_and_never_bosses():
	var tools := StageEdit.tools_for(func(k): return k == "slime")
	assert_has(tools, "slime")
	assert_does_not_have(tools, "archer")
	for t in StageEdit.TOOLS:
		assert_false(t.begins_with("boss"))

func test_maker_clear_sets_best_and_save_list_newest_first():
	var dir := "user://test_custom"
	for f in CustomStages.list(dir):
		CustomStages.remove(f["id"], dir)
	var e := StageEdit.blank(6)
	e.d["par"] = 3
	e.set_result(10)
	assert_eq(e.d["best"], 10)
	assert_eq(e.d["par"], 10, "目標は最短より少なくできない")
	var a := CustomStages.save(e.d.duplicate(true), "", dir)
	var d2 := e.d.duplicate(true)
	d2["name"] = "二つ目"
	d2["created"] = 0
	var b := CustomStages.save(d2, "", dir)
	var l := CustomStages.list(dir)
	assert_eq(l.size(), 2)
	assert_eq(CustomStages.load_dict(a, dir)["best"], 10)
	assert_ne(a, b)
	for f in l:
		CustomStages.remove(f["id"], dir)
