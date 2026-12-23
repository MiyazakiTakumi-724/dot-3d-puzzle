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
	DirAccess.remove_absolute("user://test_progress_keys.json")

func test_anim_speed_is_saved_and_clamped():
	var p := Progress.new()
	assert_eq(p.anim_speed, 0)
	p.anim_speed = 1
	p.save_file("user://test_progress_speed.json")
	var q := Progress.new()
	q.load_file("user://test_progress_speed.json")
	assert_eq(q.anim_speed, 1)
	DirAccess.remove_absolute("user://test_progress_speed.json")

func test_cam_sensitivity_is_saved_and_scales():
	var p := Progress.new()
	assert_eq(p.cam_sens, 1)
	assert_almost_eq(Progress.camera_sensitivity_scale(0), 0.5, 0.001)
	assert_almost_eq(Progress.camera_sensitivity_scale(1), 1.0, 0.001)
	assert_almost_eq(Progress.camera_sensitivity_scale(3), 2.0, 0.001)
	p.cam_sens = 3
	p.save_file("user://test_progress_camsens.json")
	var q := Progress.new()
	q.load_file("user://test_progress_camsens.json")
	assert_eq(q.cam_sens, 3)
	DirAccess.remove_absolute("user://test_progress_camsens.json")

func test_gfx_quality_is_saved_and_clamped():
	var p := Progress.new()
	assert_eq(p.gfx_quality, 1)
	p.gfx_quality = 0
	p.save_file("user://test_progress_gfx.json")
	var q := Progress.new()
	q.load_file("user://test_progress_gfx.json")
	assert_eq(q.gfx_quality, 0)
	DirAccess.remove_absolute("user://test_progress_gfx.json")

# ---- 2026-12-24 Steam に出す準備：クラウドセーブに向いた保存 ----

const T := "user://test_save.json"

func _clean() -> void:
	for f in [T, T + ".bak", T + ".tmp", Progress.settings_path(T)]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)

## 設定（全画面・キーなど、その PC だけのもの）は別のファイルにして、クラウドで他の PC へ運ばない
func test_settings_go_to_another_file():
	_clean()
	var p := Progress.new()
	p.record("02", 7)
	p.achieved["FIRST_CLEAR"] = true
	p.fullscreen = false
	p.bgm = 0
	p.save_file(T)
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(T))
	assert_false(d.has("fullscreen"))
	assert_false(d.has("keys"))
	var q := Progress.new()
	q.load_file(T)
	assert_eq(q.best, {"02": 7})
	assert_true(q.achieved.has("FIRST_CLEAR"))
	assert_false(q.fullscreen)
	assert_eq(q.bgm, 0)
	_clean()

## 前の版の記録（1つのファイルに全部）も、そのまま読める
func test_old_single_file_is_read():
	_clean()
	var f := FileAccess.open(T, FileAccess.WRITE)
	f.store_string('{"best": {"01": 13}, "fullscreen": false, "sfx": 1, "shards": ["01"]}')
	f.close()
	var p := Progress.new()
	p.load_file(T)
	assert_eq(p.best, {"01": 13})
	assert_false(p.fullscreen)
	assert_eq(p.sfx, 1)
	assert_true(p.shards.has("01"))
	_clean()

## 書いている途中で止まってファイルが壊れても、1つ前の記録から戻せる
func test_broken_file_falls_back_to_the_backup():
	_clean()
	var p := Progress.new()
	p.record("01", 13)
	p.save_file(T)
	p.record("02", 17)
	p.save_file(T)
	var f := FileAccess.open(T, FileAccess.WRITE)
	f.store_string('{"best": {"01"')
	f.close()
	var q := Progress.new()
	q.load_file(T)
	assert_eq(q.best, {"01": 13})
	_clean()
