extends GutTest
## やりこみ（2026-12-24、design.md 15章）：挑戦・試練の箱庭・勝ち抜き・鉄球の見た目・達成率

func _load(id: String) -> StageData:
	return StageData.load_file("res://stages/%s.json" % id)

func test_every_main_and_hidden_stage_has_a_challenge_that_can_be_met_within_par():
	assert_eq(Challenges.total(), 60)
	for id in Regions.all_ids():
		var c := Challenges.of(id)
		assert_false(c.is_empty(), id)
		assert_ne(Challenges.text(c), "", id)
		assert_lte(Challenges.text(c).length(), 20, id)
		var t := Challenges.tally(_load(id), c["solution"])
		assert_true(Challenges.met(c, t), "%s：%s は手順で達成できる" % [id, Challenges.text(c)])
		assert_eq(t["turns"], int(c["best"]), id)
		if c["kind"] in ["shard", "turns"]:
			assert_gte(int(c["n"]), int(c["best"]), id)

func test_shortest_solution_does_not_always_meet_the_challenge():
	var n := 0
	for id in Regions.all_ids():
		var s := _load(id)
		if not Challenges.met(Challenges.of(id), Challenges.tally(s, s.solution)):
			n += 1
	assert_gte(n, 45, "最短でクリアするだけでは達成できない面がほとんど")

func test_broken_and_met():
	var t := {"drops": 2, "push": 0, "tool": 0, "spring": 0, "teleport": 0, "kills": 1, "by": {"ball": 1}, "multi": 1, "turns": 9, "alive": 1, "shard": true, "cleared": true}
	assert_true(Challenges.broken({"kind": "drops", "n": 1}, t))
	assert_true(Challenges.met({"kind": "drops", "n": 2}, t))
	assert_true(Challenges.met({"kind": "shard", "n": 9}, t))
	assert_false(Challenges.met({"kind": "shard", "n": 8}, t))
	assert_false(Challenges.met({"kind": "all_kill"}, t))
	assert_false(Challenges.met({"kind": "by_shot"}, t))
	assert_true(Challenges.broken({"kind": "no_kill"}, t))
	assert_false(Challenges.met({}, t))
	t["cleared"] = false
	assert_false(Challenges.met({"kind": "drops", "n": 2}, t), "クリアしていなければ達成ではない")

func test_trials_open_one_by_one_with_challenges():
	var p := Progress.new()
	assert_false(Regions.unlocked(p, Regions.TRIALS[0]))
	for id in Regions.main_ids().slice(0, 4):
		p.challenges[id] = true
	assert_true(Regions.unlocked(p, Regions.TRIALS[1]))
	assert_false(Regions.unlocked(p, Regions.TRIALS[2]))
	assert_lte(Extras.trial_need(Regions.TRIALS[-1]), Challenges.total())

func test_trial_stages_are_solved_and_have_points():
	for id in Regions.TRIALS:
		var s := _load(id)
		assert_not_null(s, id)
		var p := PuzzleSolver.replay(s, s.solution)
		assert_eq(p.result, PuzzleState.Result.CLEARED, id)
		assert_eq(p.turn, s.best, id)
		assert_eq(s.par, PuzzleSolver.par_for(s.best), id)
		assert_ne(s.name, "", id)
		assert_ne(s.hint, "", id)
		assert_eq(s.size.x, s.size.y, id)

func test_marathon_counts_turns_and_misses():
	var m := Marathon.begin("boss")
	assert_eq(m.stages, ["10", "20", "30", "40", "50"])
	m.miss()
	assert_eq(m.lives(), 2)
	for i in 5:
		assert_false(m.done())
		m.clear(20)
	assert_true(m.done())
	var p := Progress.new()
	assert_true(m.record(p))
	assert_eq(p.runs["boss"], {"turns": 100, "miss": 1})
	assert_false(m.record(p), "同じ記録は新しくない")
	var worse := Marathon.begin("boss")
	worse.at = 5
	worse.turns = 90
	worse.misses = 2
	assert_false(worse.record(p), "失敗が多い方は、ターンが少なくても新しい記録ではない")
	var better := Marathon.begin("boss")
	better.at = 5
	better.turns = 120
	assert_true(better.record(p))
	m = Marathon.begin("r0")
	for i in 3:
		m.miss()
	assert_true(m.over())
	assert_false(m.record(p))

func test_marathon_opens_after_the_boss():
	var p := Progress.new()
	assert_false(Marathon.open(p, Marathon.course("r0")))
	p.best["10"] = 20
	assert_true(Marathon.open(p, Marathon.course("r0")))
	assert_false(Marathon.open(p, Marathon.course("boss")))

func test_balls_open_and_fall_back():
	var p := Progress.new()
	for b in Extras.BALLS:
		assert_eq(Extras.ball_open(p, b), b["id"] == "ball_1", b["id"])
		assert_not_null(HeroModel.ball_model(b["id"]))
	p.ball = "ball_rock"
	assert_eq(Extras.ball_in_use(p), "ball_1", "開いていない見た目は使えない")
	for id in Regions.main_ids().slice(0, 5):
		p.challenges[id] = true
	assert_eq(Extras.ball_in_use(p), "ball_rock")

func _everything() -> Progress:
	var p := Progress.new()
	for id in Regions.all_ids() + Regions.TRIALS:
		p.best[id] = _load(id).best
		if Challenges.of(id):
			p.challenges[id] = true
	for id in Regions.main_ids():
		p.shards[id] = true
	for c in Marathon.courses():
		p.runs[c["id"]] = {"turns": 100, "miss": 0}
	return p

func test_percent_reaches_100_only_with_everything():
	assert_eq(Extras.percent(Progress.new()), 0)
	var p := _everything()
	assert_eq(Extras.percent(p), 100)
	assert_eq(Extras.title(p), Extras.TITLES[-1][1])
	p.challenges.erase("01")
	assert_eq(Extras.percent(p), 99)
	for b in Extras.BALLS:
		assert_true(Extras.ball_open(_everything(), b), b["id"])

func test_progress_keeps_the_new_records():
	var path := "user://test_extras.json"
	var p := Progress.new()
	p.challenges["01"] = true
	p.runs["r0"] = {"turns": 180, "miss": 1}
	p.ball = "ball_rock"
	p.add_stat("turns", 12)
	p.save_file(path)
	var q := Progress.new()
	q.load_file(path)
	assert_eq(q.challenges, {"01": true})
	assert_eq(q.runs, {"r0": {"turns": 180, "miss": 1}})
	assert_eq(q.ball, "ball_rock")
	assert_eq(q.stats["turns"], 12.0)
	for f in [path, path + ".bak", Progress.settings_path(path), Progress.settings_path(path) + ".bak"]:
		DirAccess.remove_absolute(f)

## 実績「敵の力を借りて」は、本編の面で本当に取れる（前の「1手で2体」はどの面でもできなかった）
func test_borrowed_kill_is_possible_in_a_main_stage():
	var t := Challenges.tally(_load("47"), Challenges.of("47")["solution"])
	assert_true(t["by"].has("shot"))

func test_opened_lists_new_things():
	var p := Progress.new()
	var before := Extras.opened(p)
	for id in Regions.main_ids().slice(0, 5):
		p.challenges[id] = true
	var fresh := Extras.opened(p).filter(func(t): return not before.has(t))
	assert_eq(fresh, ["やりこみの試練1", "やりこみの試練2", "鉄球「岩の玉」"])
