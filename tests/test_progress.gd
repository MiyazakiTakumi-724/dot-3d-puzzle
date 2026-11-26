extends GutTest

func test_record_keeps_the_fewest_turns():
	var p := Progress.new()
	assert_true(p.record("01", 12))
	assert_false(p.record("01", 13))
	assert_true(p.record("01", 10))
	assert_eq(p.best["01"], 10)

func test_next_stage_unlocks_after_clear():
	var p := Progress.new()
	var ids := ["01", "02", "03"]
	assert_true(p.unlocked(ids, 0))
	assert_false(p.unlocked(ids, 1))
	p.record("01", 9)
	assert_true(p.unlocked(ids, 1))
	assert_false(p.unlocked(ids, 2))

func test_stars():
	assert_eq(Progress.stars(10, 10, 13), 3)
	assert_eq(Progress.stars(11, 10, 13), 2)
	assert_eq(Progress.stars(13, 10, 13), 1)

func test_save_and_load():
	var p := Progress.new()
	p.record("02", 7)
	p.save_file("user://test_progress.json")
	var q := Progress.new()
	q.load_file("user://test_progress.json")
	assert_eq(q.best, {"02": 7})
	DirAccess.remove_absolute("user://test_progress.json")
