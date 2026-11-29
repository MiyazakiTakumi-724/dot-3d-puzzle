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

func test_seen_things_and_settings_are_saved():
	var p := Progress.new()
	assert_eq(p.new_kinds(["flag", "slime"]), ["flag", "slime"])
	assert_true(p.mark_seen(["flag", "slime"]))
	assert_false(p.mark_seen(["slime"]), "もう見た")
	assert_eq(p.new_kinds(["slime", "boar"]), ["boar"])
	assert_true(p.has_seen("ironball"), "鉄球ははじめから図鑑にある")
	p.sfx = 1
	p.fullscreen = true
	p.save_file("user://test_progress2.json")
	var q := Progress.new()
	q.load_file("user://test_progress2.json")
	assert_true(q.has_seen("flag") and q.has_seen("slime"))
	assert_false(q.has_seen("boar"))
	assert_eq(q.sfx, 1)
	assert_true(q.fullscreen)
	DirAccess.remove_absolute("user://test_progress2.json")

## 目標を超えてクリアしたら星なし（2026-11-29、ターン切れのあと続けたとき）
func test_no_star_over_par():
	assert_eq(Progress.stars(14, 10, 13), 0)
	assert_eq(Progress.stars(14, 10, 0), 1, "目標のない面（カスタムのためし）は1つ")

## 次の星の線（2026-11-29、#023 目の前に吊るす）：今のターンから、まだ取れる一番多い星と、そのターン数
func test_star_goal():
	assert_eq(Progress.star_goal(0, 10, 15), Vector2i(3, 10))
	assert_eq(Progress.star_goal(9, 10, 15), Vector2i(3, 10))
	assert_eq(Progress.star_goal(10, 10, 15), Vector2i(2, 12), "10ターン使ってまだなら、次の一歩で11")
	assert_eq(Progress.star_goal(12, 10, 15), Vector2i(1, 15))
	assert_eq(Progress.star_goal(15, 10, 15), Vector2i(0, 0))

## キーの割り当ても記録と一緒に保存する
func test_keys_saved_with_progress():
	var p := Progress.new()
	p.keys.assign("undo", 0, KEY_U)
	p.save_file("user://test_progress_keys.json")
	var q := Progress.new()
	q.load_file("user://test_progress_keys.json")
	assert_eq(q.keys.key_at("undo", 0), KEY_U)
