extends GutTest
## カスタムのステージを作る（2026-11-27）

func test_blank_stage_is_playable_and_tools_change_it():
	var e := StageEdit.blank(6)
	assert_eq(e.problem(), "")
	assert_true(e.apply("ground", Vector2i(2, 2)))
	assert_eq(e.height(Vector2i(2, 2)), 1)
	assert_true(e.apply("tree", Vector2i(3, 3)))
	assert_eq(e.obj(Vector2i(3, 3)), "T")
	assert_true(e.apply("hero", Vector2i(1, 1)))
	assert_eq(e.hero_cell(), Vector2i(1, 1))
	assert_eq(e.obj(Vector2i(0, 0)), ".", "主人公は1人")
	var p := PuzzleState.create(e.stage())
	assert_eq(p.hero, Vector2i(1, 1))
	assert_false(StageEdit.TOOLS.has("down"), "「低く」はない（2026-11-27）")
	assert_eq(StageEdit.TOOLS["ground"][0], "地面")

func test_erase_removes_things_first_then_lowers_the_ground():
	var e := StageEdit.blank(6)
	e.apply("ground", Vector2i(2, 2))
	e.apply("ground", Vector2i(2, 2))
	e.apply("tree", Vector2i(2, 2))
	assert_true(e.erase(Vector2i(2, 2)))
	assert_eq(e.obj(Vector2i(2, 2)), ".", "まず上の物を消す")
	assert_eq(e.height(Vector2i(2, 2)), 2)
	assert_true(e.erase(Vector2i(2, 2)))
	assert_eq(e.height(Vector2i(2, 2)), 1, "何もなければ1段低く")
	e.erase(Vector2i(2, 2))
	assert_false(e.erase(Vector2i(2, 2)), "0より低くはしない")

func test_placing_the_same_thing_again_changes_nothing():
	# ダブルクリックの1回目で、置いた物が変わらないように
	var e := StageEdit.blank(6)
	assert_true(e.apply("archer", Vector2i(3, 1)))
	assert_false(e.apply("archer", Vector2i(3, 1)))
	assert_eq(e.d["entities"].size(), 1)
	assert_true(e.apply("slime", Vector2i(3, 1)), "ちがう物なら置きかえる")
	assert_eq(e.d["entities"][0]["type"], "slime")

func test_slime_route_is_drawn_after_selecting_it():
	var e := StageEdit.blank(6)
	e.apply("slime", Vector2i(2, 0))
	e.apply("slime", Vector2i(3, 0))
	assert_eq(e.d["entities"].size(), 2, "1回のクリックは1匹（道は選んでから作る）")
	e.erase(Vector2i(3, 0))
	var i := e.entity_at(Vector2i(2, 0))
	assert_eq(e.select_kind(i), "route")
	assert_true(e.route_click(i, Vector2i(3, 0)))
	assert_true(e.route_click(i, Vector2i(3, 1)))
	assert_false(e.route_click(i, Vector2i(5, 5)), "となりでないマスはだめ")
	assert_false(e.route_click(i, Vector2i(2, 0)), "道の上はだめ")
	assert_eq(e.d["entities"][i]["path"].size(), 3)
	assert_true(e.route_back(i))
	assert_eq(e.d["entities"][i]["path"].size(), 2)
	e.toggle_mode(i)
	assert_eq(e.d["entities"][i]["mode"], "loop")
	assert_has(e.warnings(), "スライムの一周の道が閉じていない")
	e.toggle_mode(i)
	assert_eq(e.warnings(), [])
	e.erase(Vector2i(3, 0))
	assert_eq(e.d["entities"].size(), 0, "道のどこかを消すとスライムごと消える")

func test_directions_periods_and_mirrors():
	var e := StageEdit.blank(6)
	e.apply("archer", Vector2i(4, 1))
	var i := e.entity_at(Vector2i(4, 1))
	assert_eq(e.select_kind(i), "archer")
	assert_eq(e.d["entities"][i]["dir"], "S")
	e.turn(i)
	assert_eq(e.d["entities"][i]["dir"], "W")
	e.set_period(i, 1)
	assert_eq(int(e.d["entities"][i]["period"]), 3)
	e.set_period(i, 5)
	assert_eq(int(e.d["entities"][i]["period"]), 4, "撃つ間は2〜4")
	e.apply("mirror", Vector2i(1, 4))
	var m := e.entity_at(Vector2i(1, 4))
	e.turn(m)
	assert_eq(e.d["entities"][m]["kind"], "\\")

func test_plates_link_to_gates_by_clicking_them():
	var e := StageEdit.blank(6)
	e.apply("plate", Vector2i(1, 2))
	e.apply("gate", Vector2i(3, 2))
	e.apply("gate", Vector2i(4, 2))
	assert_has(e.warnings(), "押し板が何ともつながっていない")
	assert_has(e.warnings(), "門が押し板や水晶とつながっていない")
	var p := e.entity_at(Vector2i(1, 2))
	assert_eq(e.select_kind(p), "link")
	assert_true(e.link_click(p, Vector2i(3, 2)))
	assert_eq(e.links_of(p).size(), 1)
	assert_true(e.link_click(p, Vector2i(4, 2)))
	assert_eq(e.links_of(p).size(), 2)
	assert_eq(e.warnings(), [])
	var st := PuzzleState.create(e.stage())
	assert_eq(st.channel_members(st.channel_at(Vector2i(1, 2)))["to"].size(), 2, "押し板で2つの門が動く")
	assert_true(e.link_click(p, Vector2i(4, 2)), "もう一度押すと外れる")
	assert_eq(e.links_of(p).size(), 1)
	assert_false(e.link_click(p, Vector2i(5, 5)), "つなげない所")
	# 2つ目の押し板を同じ門へ：門は両方の押し板で開く
	e.apply("plate", Vector2i(1, 4))
	var p2 := e.entity_at(Vector2i(1, 4))
	e.link_click(p2, Vector2i(3, 2))
	assert_eq(e.links_of(p).size(), 1)
	assert_eq(e.links_of(p2).size(), 1)
	assert_eq(e.d["entities"][p]["channel"], e.d["entities"][p2]["channel"])

func test_magnets_pull_always_until_linked():
	var e := StageEdit.blank(6)
	e.apply("magnet", Vector2i(5, 3))
	e.apply("crystal", Vector2i(2, 3))
	var m := e.entity_at(Vector2i(5, 3))
	assert_false(e.d["entities"][m].has("channel"), "つながっていない磁石はいつも引く")
	var c := e.entity_at(Vector2i(2, 3))
	assert_true(e.link_click(c, Vector2i(5, 3)))
	assert_eq(e.d["entities"][m]["channel"], e.d["entities"][c]["channel"])
	assert_true(e.link_click(c, Vector2i(5, 3)))
	assert_false(e.d["entities"][m].has("channel"))

func test_problems_block_testing():
	var e := StageEdit.blank(6)
	e.erase(Vector2i(5, 5))
	assert_eq(e.problem(), "旗を置こう（目標が「旗まで」）")
	e.apply("flag", Vector2i(5, 5))
	assert_eq(e.problem(), "")
	e.d["objectives"] = ["defeat"]
	assert_ne(e.problem(), "", "敵がいないと「敵をすべて倒す」にできない")
	e.apply("boar", Vector2i(4, 1))
	assert_eq(e.problem(), "")
	e.apply("teleport", Vector2i(0, 3))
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
	assert_eq(int(CustomStages.load_dict(a, dir)["best"]), 10)
	assert_ne(a, b)
	for f in l:
		CustomStages.remove(f["id"], dir)

func test_unfinished_teleport_does_not_break_the_board():
	# 作る途中のワープ床（1つだけ）でも、局面を作れる（作る画面が落ちていた。2026-11-27）
	var e := StageEdit.blank(6)
	e.apply("teleport", Vector2i(2, 2))
	var p := PuzzleState.create(e.stage())
	assert_not_null(p)
	assert_true(p.act("move", 1), "歩ける")

func test_tool_groups_cover_every_tool_once() -> void:
	# 作る画面の左のタブ（地面・ギミック・敵・道具・主人公と旗）。消す は下にいつも出す
	var seen := {}
	for g in StageEdit.GROUPS:
		assert_true(StageEdit.TOOLS.has(g[1]), "タブのアイコン %s" % g[1])
		for t in g[2]:
			assert_false(seen.has(t), "%s が2つのタブにある" % t)
			seen[t] = true
	for t in StageEdit.TOOLS:
		if t != "erase":
			assert_true(seen.has(t), "%s がどのタブにもない" % t)
	assert_eq(StageEdit.group_of("slime"), 2)
	assert_eq(StageEdit.group_of("erase"), -1)

func test_new_enemies_can_be_placed_and_set_up() -> void:
	# 2026-11-27 の4回目：狼・溶岩ガメ・影も作る画面で置ける（図鑑で見ていれば）
	var e := StageEdit.blank(6)
	e.apply("wolf", Vector2i(1, 1))
	var w := e.entity_at(Vector2i(1, 1))
	assert_eq(e.d["entities"][w]["type"], "wolf")
	assert_eq(e.select_kind(w), "")
	e.apply("turtle", Vector2i(3, 3))
	var b := e.entity_at(Vector2i(3, 3))
	assert_eq(e.select_kind(b), "route", "溶岩ガメはスライムと同じく道を決める")
	assert_true(e.route_click(b, Vector2i(4, 3)))
	assert_eq(e.d["entities"][b]["path"].size(), 2)
	e.erase(Vector2i(4, 3))
	assert_eq(e.entity_at(Vector2i(3, 3)), -1, "道のどこかを消すとカメごと消える")
	e.apply("shadow", Vector2i(5, 5))
	var s := e.entity_at(Vector2i(5, 5))
	assert_eq(e.select_kind(s), "shadow")
	assert_false(e.d["entities"][s]["mirror"])
	e.turn(s)
	assert_true(e.d["entities"][s]["mirror"], "影はまねの仕方（同じ向き・逆の向き）を切りかえる")
	assert_eq(StageEdit.group_of("wolf"), 2)
	var p := PuzzleState.create(StageData.from_dict(e.d))
	assert_eq(p.enemies.size(), 2)

func test_ball_coexistence_double_crates_and_slope_auto_raise() -> void:
	var e := StageEdit.blank(6)
	assert_true(e.apply("platform", Vector2i(2, 2)))
	assert_true(e.apply("crate", Vector2i(2, 2)), "浮き足場の下にも木の箱を置ける")
	assert_true(e.apply("crate", Vector2i(2, 2)), "木の箱は2段まで積める")
	assert_false(e.apply("crate", Vector2i(2, 2)), "3段目は積めない")
	assert_true(e.erase(Vector2i(2, 2)), "消すは上の浮き足場から先に消す")
	assert_eq(e.d["entities"][e.entity_at(Vector2i(2, 2))]["type"], "crate")
	assert_true(e.apply("slope", Vector2i(1, 2)))
	assert_eq(e.height(Vector2i(1, 2)), 1, "高さ0に坂を置くと自動で高さ1になる")
	assert_true(e.apply("ball", Vector2i(3, 2)))
	var p := PuzzleState.create(e.stage())
	assert_true(p.balls.has(Vector3i(3, 2, 0)))

func test_inspector_mutators_and_orphaned_magnet_warning() -> void:
	var e := StageEdit.blank(6)
	e.apply("archer", Vector2i(1, 1))
	var a := e.entity_at(Vector2i(1, 1))
	e.toggle_archer_rotate(a)
	assert_eq(e.d["entities"][a]["rotate"], 1)
	e.toggle_archer_rotate(a)
	assert_eq(e.d["entities"][a]["rotate"], -1)
	e.toggle_archer_rotate(a)
	assert_eq(e.d["entities"][a]["rotate"], 0)
	e.set_phase(a, 1)
	assert_eq(e.d["entities"][a]["phase"], 1)
	e.apply("gate", Vector2i(2, 1))
	var g := e.entity_at(Vector2i(2, 1))
	e.toggle_gate_invert(g)
	assert_true(e.d["entities"][g]["invert"])
	e.apply("magnet", Vector2i(4, 1))
	assert_true(e.warnings().has("門が押し板や水晶とつながっていない"))
	assert_false(e.warnings().any(func(w): return w.begins_with("磁石")))
	var m := e.entity_at(Vector2i(4, 1))
	e.d["entities"][m]["channel"] = "z"
	assert_has(e.warnings(), "磁石が押し板や水晶とつながっていない")

func test_resize_preserves_hero_safely() -> void:
	var e := StageEdit.blank(7)
	e.apply("flag", Vector2i(4, 4))
	e.apply("hero", Vector2i(6, 6))
	e.apply("tree", Vector2i(0, 0))
	e.resize(5)
	var h := e.hero_cell()
	assert_ne(h, Vector2i(-1, -1))
	assert_eq(e.obj(Vector2i(0, 0)), "T", "空きマスがあれば木を壊さず別の場所へ主人公を置く")
	assert_eq(e.problem(), "")

func test_export_and_import_code_roundtrip() -> void:
	var e := StageEdit.blank(6)
	e.d["name"] = "共有テスト"
	e.d["theme"] = "lava"
	e.d["hero_ball"] = false
	e.d["start_dir"] = "E"
	e.apply("ball", Vector2i(2, 2))
	var code := CustomStages.export_code(e.d)
	assert_true(code.begins_with(CustomStages.SHARE_PREFIX))
	var back := CustomStages.import_code(code)
	assert_false(back.is_empty())
	assert_eq(back["name"], "共有テスト")
	assert_eq(back["theme"], "lava")
	assert_false(back["hero_ball"])
	assert_eq(back["start_dir"], "E")
	assert_eq(back["entities"].size(), 1)
	assert_true(CustomStages.import_code("invalid-data").is_empty())

func test_set_result_records_solution_and_roundtrip_extra_fields() -> void:
	var e := StageEdit.blank(5)
	e.d["points"] = "テストのポイント"
	e.d["start_ladders"] = 2
	e.d["start_ropes"] = 1
	e.set_result(8, ["E", "E", "S", "S", "E", "S", "E", "S"])
	assert_eq(e.d["best"], 8)
	assert_eq(e.d.get("solution", []), ["E", "E", "S", "S", "E", "S", "E", "S"])
	e.set_result(10, ["E", "W", "E", "S", "E", "S", "E", "S", "E", "S"])
	assert_eq(e.d["best"], 8)
	assert_eq(e.d.get("solution", []).size(), 8, "遅い手順では上書きしない")
	var code := CustomStages.export_code(e.d)
	var back := CustomStages.import_code(code)
	assert_eq(back.get("points", ""), "テストのポイント")
	assert_eq(back.get("start_ladders", 0), 2)
	assert_eq(back.get("start_ropes", 0), 1)
	assert_eq(back.get("solution", []), ["E", "E", "S", "S", "E", "S", "E", "S"])

func test_route_click_allows_floor_gimmicks_and_blocks_obstacles() -> void:
	var e := StageEdit.blank(6)
	e.apply("plate", Vector2i(3, 2))
	e.apply("crystal", Vector2i(3, 3))
	e.apply("slime", Vector2i(2, 2))
	var s := e.entity_at(Vector2i(2, 2))
	assert_true(e.route_click(s, Vector2i(3, 2)), "押し板の上は道を通せる")
	assert_false(e.route_click(s, Vector2i(3, 3)), "水晶の上は道を通せない")

# ---- 2026-12-24 のデバッグ ----

func _shared(ents: Array, extra := {}) -> Dictionary:
	var e := StageEdit.blank(6)
	e.d["entities"] = ents
	e.d.merge(extra, true)
	return CustomStages.import_code(CustomStages.export_code(e.d))

func test_import_rejects_cells_outside_the_map() -> void:
	assert_true(_shared([{"type": "boar", "cell": [9, 1]}]).is_empty())
	assert_true(_shared([{"type": "slime", "path": [[1, 1], [-1, 1]]}]).is_empty())
	assert_true(_shared([{"type": "ice", "cells": [["a", 1]]}]).is_empty())
	assert_true(_shared([{"type": "item", "cell": [1, 1], "kind": "shard"}]).is_empty(), "かけらは作る画面にない")

func test_import_fixes_bad_numbers() -> void:
	var d := _shared([{"type": "archer", "cell": [2, 2], "period": 0, "phase": 9, "dir": "X"}, {"type": "slime", "path": [[1, 3]], "start": 5},
		{"type": "wolf", "cell": [5, 0], "boss": true, "hp": 0}])
	assert_eq(d["entities"][0]["period"], 1)
	assert_eq(d["entities"][0]["phase"], 0)
	assert_eq(d["entities"][0]["dir"], "S")
	assert_eq(d["entities"][1]["start"], 0)
	assert_false(d["entities"][2].has("boss"), "ぬしは作る画面にない")
	var p := PuzzleState.create(StageData.from_dict(d))
	assert_true(p.act("move", 1))

func test_import_drops_a_solution_that_does_not_clear() -> void:
	var good: Array = ["E", "E", "E", "E", "E", "S", "S", "S", "S", "S"]
	var ok := _shared([], {"best": 3, "par": 12, "solution": good})
	assert_eq(ok["best"], 10, "最短は手順の長さに合わせる")
	assert_eq(ok["solution"], good)
	var bad := _shared([], {"best": 3, "par": 12, "solution": ["N", "xyz", "drop:Q"]})
	assert_eq(bad["best"], 0)
	assert_false(bad.has("solution"))

func test_same_play_ignores_names_and_number_types() -> void:
	var e := StageEdit.blank(6)
	e.apply("slime", Vector2i(2, 2))
	var back: Dictionary = JSON.parse_string(JSON.stringify(e.d))
	back["name"] = "べつの名前"
	assert_true(CustomStages.same_play(back, e.d))
	e.apply("tree", Vector2i(3, 3))
	assert_false(CustomStages.same_play(back, e.d))

func test_solver_job_runs_in_the_background() -> void:
	var job := SolverJob.new()
	job.start(StageEdit.blank(6).stage(), 50000)
	assert_true(job.running())
	var r := {}
	for i in 300:
		r = job.poll()
		if not r.is_empty():
			break
		await wait_physics_frames(1)
	assert_eq(r.get("turns", -1), 10)
	assert_false(job.running())
	job.start(StageEdit.blank(15).stage(), 5000000)
	job.cancel()
	assert_false(job.running())
