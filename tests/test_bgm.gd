extends GutTest
## BGM（2026-11-27）：曲はコードで作る。同じ名前なら同じ曲で、つなぎ目なく繰り返せる長さ。

func test_every_track_renders_a_loop_of_whole_bars():
	for track in BgmSynth.TRACKS:
		var t: Dictionary = BgmSynth.TRACKS[track]
		var s := BgmSynth.render(track, 2)
		var want := int(round(2 * 4 * 60.0 / float(t["bpm"]) * BgmSynth.RATE))
		assert_eq(s.size(), want, "%s は2小節ちょうど" % track)
		var peak := 0.0
		var energy := 0.0
		for v in s:
			peak = maxf(peak, absf(v))
			energy += v * v
		assert_true(peak <= 1.0, "%s は割れない" % track)
		assert_true(energy > 10.0, "%s は音が鳴っている" % track)

func test_same_name_same_music():
	var a := BgmSynth.render("grass", 1)
	var b := BgmSynth.render("grass", 1)
	assert_eq(a.size(), b.size())
	assert_eq(a[1234], b[1234])
	assert_eq(a[a.size() / 2], b[b.size() / 2])

func test_track_for_stage():
	assert_eq(Bgm.track_for("03", StageData.load_file("res://stages/03.json")), "grass")
	assert_eq(Bgm.track_for("14", StageData.load_file("res://stages/14.json")), "hill")
	assert_eq(Bgm.track_for("10", StageData.load_file("res://stages/10.json")), "boss", "ぬしの面")
	assert_eq(Bgm.track_for("hidden/2a", StageData.load_file("res://stages/hidden/2a.json")), "hill")

func test_volume_setting_is_saved():
	var p := Progress.new()
	p.bgm = 1
	var path := "user://test_progress_bgm.json"
	p.save_file(path)
	var q := Progress.new()
	q.load_file(path)
	assert_eq(q.bgm, 1)
	DirAccess.remove_absolute(path)

func test_every_track_is_baked_and_loops():
	# 遊んでいる間に作らないように、どの曲も前もって ogg にしてある（tools/bgm_render.gd）
	for n in BgmSynth.TRACKS:
		assert_true(ResourceLoader.exists(Bgm.baked_path(n)), "%s.ogg がある" % n)
		var s = load(Bgm.baked_path(n))
		assert_true(s != null and s.loop, "%s は繰り返す" % n)

func test_each_region_has_its_own_track():
	var seen := {}
	for r in 5:
		var t := Bgm.region_track(r)
		assert_true(BgmSynth.TRACKS.has(t), "地方%d の曲 %s" % [r + 1, t])
		assert_false(seen.has(t), "地方ごとに違う曲")
		seen[t] = true

func test_custom_stage_uses_configured_theme_track():
	for t in ["grass", "hill", "mist", "lava", "tower"]:
		var s := StageData.from_dict({"heights": ["00", "00"], "objects": ["@G", ".."], "theme": t})
		assert_eq(Bgm.track_for("custom", s), t)
