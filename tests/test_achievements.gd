extends GutTest
## 実績（2026-12-24、Steam に出す準備）

func _cleared(ids: Array, turns := 99) -> Progress:
	var p := Progress.new()
	for id in ids:
		p.best[id] = turns
	return p

## 本編を全部、最短の手数でクリアした記録
func _perfect(n: int) -> Progress:
	var p := Progress.new()
	for id in Regions.main_ids().slice(0, n):
		p.best[id] = StageData.load_file("res://stages/%s.json" % id).best
	return p

func test_ids_are_unique_and_fit_steam():
	var seen := {}
	var re := RegEx.create_from_string("^[A-Z0-9_]+$")
	for a in Achievements.LIST:
		assert_false(seen.has(a["id"]), a["id"])
		seen[a["id"]] = true
		assert_not_null(re.search(a["id"]), "Steam の API 名は英大文字・数字・_ だけにする")
		assert_ne(a["name"], "")
		assert_ne(a["text"], "")
		assert_lte(a["name"].length() + a["text"].length(), 27, "実績の画面の1行に収まる長さ")

func test_nothing_at_first():
	assert_eq(Achievements.earned(Progress.new()), [])

func test_first_clear_and_bosses():
	assert_eq(Achievements.earned(_cleared(["01"])), ["FIRST_CLEAR"])
	var e := Achievements.earned(_cleared(["10", "50"]))
	assert_has(e, "BOSS_1")
	assert_has(e, "BOSS_5")
	assert_does_not_have(e, "BOSS_2")

func test_custom_clear_is_not_a_stage_clear():
	assert_eq(Achievements.earned(_cleared(["custom/abc"])), [])

func test_shortest_clears():
	assert_does_not_have(Achievements.earned(_cleared(["01"])), "BEST_1")
	assert_has(Achievements.earned(_perfect(1)), "BEST_1")
	assert_does_not_have(Achievements.earned(_perfect(9)), "BEST_10")
	assert_has(Achievements.earned(_perfect(10)), "BEST_10")
	assert_has(Achievements.earned(_perfect(50)), "BEST_50")

func test_shards_and_hidden():
	var p := Progress.new()
	for id in Regions.main_ids().slice(0, 25):
		p.shards[id] = true
	var e := Achievements.earned(p)
	assert_has(e, "SHARD_10")
	assert_has(e, "SHARD_25")
	assert_does_not_have(e, "SHARD_50")
	p = _cleared(["hidden/1a"])
	assert_has(Achievements.earned(p), "HIDDEN_1")
	assert_does_not_have(Achievements.earned(p), "HIDDEN_10")

func test_flags():
	var p := Progress.new()
	p.flags["borrowed"] = true
	p.flags["made"] = true
	assert_eq(Achievements.earned(p), ["BORROWED", "MAKER"])

## 全部やれば、すべて取れる（取れない実績を作らない）
func test_all_can_be_earned():
	var p := _perfect(50)
	for id in Regions.all_ids():
		if not p.best.has(id):
			p.best[id] = 99
	for id in Regions.main_ids():
		p.shards[id] = true
	for id in Codex.ENTRIES:
		p.seen[id] = true
	for id in Regions.all_ids():
		p.challenges[id] = true
	for id in Regions.TRIALS:
		p.best[id] = 99
	for c in Marathon.courses():
		p.runs[c["id"]] = {"turns": 200, "miss": 0}
	p.flags["borrowed"] = true
	p.flags["made"] = true
	assert_eq(Achievements.earned(p).size(), Achievements.LIST.size())

## 図鑑の全部は、本編と裏の面で実際に出会える
func test_codex_can_be_completed_by_playing():
	var p := Progress.new()
	for id in Regions.all_ids():
		p.mark_seen(StageData.load_file("res://stages/%s.json" % id).kinds())
	for id in Codex.ENTRIES:
		assert_true(p.has_seen(id), id)

func test_update_tells_only_new_ones_once():
	var p := _cleared(["01"])
	assert_eq(Achievements.update(p), ["FIRST_CLEAR"])
	assert_eq(Achievements.update(p), [])
	p.best["10"] = 30
	assert_eq(Achievements.update(p), ["BOSS_1"])

class FakeSteam extends RefCounted:
	var status := 0
	var set_ids: Array = []
	var stored := 0
	func steamInitEx(_id: int, _cb: bool) -> Dictionary:
		return {"status": status, "verbal": ""}
	func setAchievement(id: String) -> bool:
		set_ids.append(id)
		return true
	func storeStats() -> bool:
		stored += 1
		return true

func test_steam_link_sends_each_once():
	var f := FakeSteam.new()
	var s := SteamLink.new()
	assert_true(s.start(f, 480))
	s.send(["FIRST_CLEAR"])
	s.send(["FIRST_CLEAR", "BOSS_1"])
	assert_eq(f.set_ids, ["FIRST_CLEAR", "BOSS_1"])
	assert_eq(f.stored, 2)
	s.send(["BOSS_1"])
	assert_eq(f.stored, 2, "新しいものがなければ送らない")

func test_steam_link_is_quiet_without_steam():
	var s := SteamLink.new()
	assert_false(s.start(null, 480))
	s.send(["FIRST_CLEAR"])
	var f := FakeSteam.new()
	assert_false(s.start(f, 0), "アプリの番号がまだない")
	f.status = 2
	assert_false(s.start(f, 480), "Steam が動いていない")
	s.send(["FIRST_CLEAR"])
	assert_eq(f.set_ids, [])
