extends GutTest
## パズルのルール（PuzzleState）のテスト。向き：0 北 1 東 2 南 3 西。

const N := 0
const E := 1
const S := 2
const W := 3

func _stage(heights: Array, objects: Array, entities := [], extra := {}) -> StageData:
	var d := {"heights": heights, "objects": objects, "entities": entities, "objectives": ["goal"]}
	d.merge(extra, true)
	return StageData.from_dict(d)

func _state(heights: Array, objects: Array, entities := [], extra := {}) -> PuzzleState:
	return PuzzleState.create(_stage(heights, objects, entities, extra))

func test_walk_one_cell_uses_a_turn():
	var p := _state(["000", "000"], ["@..", "..G"])
	assert_true(p.move(E))
	assert_eq(p.hero, Vector2i(1, 0))
	assert_eq(p.turn, 1)

func test_cannot_walk_off_the_island_and_no_turn_is_used():
	var p := _state(["000"], ["@.."])
	assert_false(p.move(N))
	assert_eq(p.turn, 0)
	assert_eq(p.facing, N, "向きは変わる")

func test_climb_one_but_not_two():
	var p := _state(["012"], ["@.."])
	assert_true(p.move(E))
	assert_true(p.move(E))
	var q := _state(["02"], ["@."])
	assert_false(q.move(E))

func test_drop_three_but_not_four():
	assert_true(_state(["30"], ["@."]).move(E))
	assert_false(_state(["40"], ["@."]).move(E))

func test_trees_rocks_and_water_block():
	var p := _state(["0000"], ["@T.."])
	assert_false(p.move(E))
	assert_false(_state(["00"], ["@~"]).move(E))
	assert_false(_state(["00"], ["@R"]).move(E))

func test_reaching_goal_clears():
	var p := _state(["00"], ["@G"])
	p.move(E)
	assert_eq(p.result, PuzzleState.Result.CLEARED)

func test_out_of_turns_when_par_is_used_up():
	var p := _state(["0000"], ["@..G"], [], {"par": 2})
	p.move(E)
	p.move(E)
	assert_eq(p.result, PuzzleState.Result.OUT_OF_TURNS)

func test_clearing_on_the_last_turn_counts():
	var p := _state(["000"], ["@.G"], [], {"par": 2})
	p.move(E)
	p.move(E)
	assert_eq(p.result, PuzzleState.Result.CLEARED)

func test_slime_pingpong_and_reverse_at_ends():
	var p := _state(["0000", "0000"], ["@...", "...G"], [{"type": "slime", "path": [[1, 1], [2, 1], [3, 1]]}])
	p.move(E)  # (1,0)
	assert_eq(p.enemies[0]["cell"], Vector2i(2, 1))
	p.move(W)
	assert_eq(p.enemies[0]["cell"], Vector2i(3, 1))
	p.move(E)
	assert_eq(p.enemies[0]["cell"], Vector2i(2, 1), "端で戻る")

func test_slime_loop():
	var path := [[0, 1], [1, 1], [1, 2], [0, 2]]
	var p := _state(["000", "000", "000"], ["..@", "...", "..G"], [{"type": "slime", "path": path, "mode": "loop", "start": 3}])
	p.move(S)
	assert_eq(p.enemies[0]["cell"], Vector2i(0, 1), "一周してはじめに戻る")

func test_walking_into_slime_kills_hero():
	var p := _state(["000"], ["@.G"], [{"type": "slime", "path": [[1, 0]]}])
	p.move(E)
	assert_eq(p.result, PuzzleState.Result.DEAD)

func test_slime_walking_into_hero_kills_hero():
	var p := _state(["0000", "0000"], ["...G", "@..."], [{"type": "slime", "path": [[2, 0], [1, 0], [0, 0]]}])
	p.move(E)  # 主人公 (1,1)、スライム (1,0)
	assert_eq(p.result, PuzzleState.Result.PLAYING)
	var q := _state(["000", "000"], ["..G", "..."], [{"type": "slime", "path": [[2, 1], [1, 1]]}], {})
	q.hero = Vector2i(0, 1)
	q.move(E)  # (1,1) へ入る。スライムもそこへ来る → 主人公が先に入って当たる
	assert_eq(q.result, PuzzleState.Result.DEAD)

func test_ball_kills_lower_enemy_only():
	var p := _state(["10", "00"], ["@.", "..G"], [{"type": "slime", "path": [[1, 0]]}], {"objectives": ["defeat"]})
	assert_true(p.drop(E))
	assert_false(p.enemies[0]["alive"])
	assert_eq(p.result, PuzzleState.Result.CLEARED)
	var q := _state(["00"], ["@."], [{"type": "slime", "path": [[1, 0]]}])
	assert_false(q.drop(E), "同じ高さの敵には置けない")

func test_ball_cannot_go_up_and_is_picked_up_again():
	var p := _state(["010"], ["@.G"])
	assert_false(p.drop(E))
	var q := _state(["000"], ["@.G"])
	assert_true(q.drop(E))
	assert_false(q.has_ball)
	q.move(E)
	assert_true(q.has_ball)

func test_ball_blocks_slime_which_turns_back():
	var p := _state(["00000", "00000"], ["@....", "....G"], [{"type": "slime", "path": [[2, 1], [3, 1], [4, 1]]}])
	p.hero = Vector2i(3, 0)
	p.drop(S)  # (3,1) に鉄球。スライムは進めず、向きを変えて…（端なので動けない）
	assert_eq(p.enemies[0]["cell"], Vector2i(2, 1))
	assert_eq(p.enemies[0]["step"], -1)

func test_plate_raises_lift_while_pressed():
	var ents := [{"type": "plate", "cell": [1, 0], "channel": "a"}, {"type": "lift", "cells": [[2, 1]], "channel": "a", "low": 0, "high": 2}]
	var p := _state(["000", "000"], ["@..", "..G"], ents)
	assert_eq(p.height(Vector2i(2, 1)), 0)
	p.drop(E)
	assert_eq(p.height(Vector2i(2, 1)), 2, "鉄球で押し板が押される")

func test_gate_opens_with_channel():
	var ents := [{"type": "plate", "cell": [0, 1], "channel": "g"}, {"type": "gate", "cell": [1, 0], "channel": "g"}]
	var p := _state(["000", "000"], ["@.G", "..."], ents)
	assert_false(p.move(E), "閉じた門")
	p.drop(S)
	assert_true(p.move(E))

func test_teleport_moves_hero_to_the_pair():
	var ents := [{"type": "teleport", "cells": [[1, 0], [3, 2]]}]
	var p := _state(["0000", "0000", "0000"], ["@...", "....", "...G"], ents)
	p.move(E)
	assert_eq(p.hero, Vector2i(3, 2))
	assert_eq(p.result, PuzzleState.Result.CLEARED)

func test_spring_jumps_two_cells_and_up_to_three():
	var ents := [{"type": "spring", "cell": [1, 0]}]
	var p := _state(["0003"], ["@..G"], ents)
	p.move(E)
	assert_eq(p.hero, Vector2i(3, 0))
	var q := _state(["0004"], ["@..G"], ents)
	q.move(E)
	assert_eq(q.hero, Vector2i(1, 0), "4段は届かないので台の上に残る")

func test_crumble_becomes_a_hole_after_leaving():
	var ents := [{"type": "crumble", "cells": [[1, 0]]}]
	var p := _state(["000"], ["@.G"], ents)
	p.move(E)
	p.move(W)
	assert_true(p.is_crumbled(Vector2i(1, 0)))
	assert_false(p.move(E), "穴になった")

func test_ladder_item_lets_hero_climb_three():
	var ents := [{"type": "item", "cell": [1, 0], "kind": "ladder"}]
	var p := _state(["003"], ["@.G"], ents)
	p.move(E)
	assert_eq(p.ladders_held, 1)
	assert_false(p.move(E))
	assert_true(p.ladder(E))
	assert_true(p.move(E))
	assert_eq(p.result, PuzzleState.Result.CLEARED)

func test_archer_shoots_hero_on_same_height():
	var ents := [{"type": "archer", "cell": [3, 0], "dir": "W", "period": 1}]
	var p := _state(["0000", "0000"], [".@..", "...G"], ents)
	p.move(W)
	assert_eq(p.result, PuzzleState.Result.DEAD)
	assert_eq(p.dead_reason, "shot")

func test_archer_shot_passes_over_lower_hero():
	var ents := [{"type": "archer", "cell": [3, 0], "dir": "W", "period": 1}]
	var p := _state(["0111", "0000"], [".@..", "G..."], ents)
	p.move(W)
	assert_eq(p.result, PuzzleState.Result.PLAYING)

func test_archer_shot_kills_slime_and_toggles_crystal():
	var ents := [{"type": "archer", "cell": [4, 0], "dir": "W", "period": 1},
		{"type": "slime", "path": [[2, 0]]}, {"type": "crystal", "cell": [0, 0], "channel": "c"},
		{"type": "gate", "cell": [1, 2], "channel": "c"}]
	var p := _state(["00000", "00000", "00000"], [".....", "....@", "....G"], ents)
	p.move(W)
	assert_false(p.enemies[1]["alive"], "弾がスライムを倒す")
	p.move(E)
	assert_true(p.gate_open(Vector2i(1, 2)), "次の弾が水晶に当たって門が開く")

func test_archer_period_and_preview():
	var ents := [{"type": "archer", "cell": [2, 0], "dir": "S", "period": 3}]
	var p := _state(["000", "000"], ["@..", "..G"], ents)
	assert_false(p.archer_fires_next(0))
	p.move(S)
	p.move(N)
	assert_true(p.archer_fires_next(0))
	var pv := p.preview(0, 3)
	assert_true(pv[0]["fires"])
	assert_false(pv[1]["fires"])

func test_rotating_archer_turns_each_turn():
	var ents := [{"type": "archer", "cell": [1, 1], "dir": "N", "period": 2, "rotate": 1}]
	var p := _state(["000", "000", "000"], ["@..", "...", "..G"], ents)
	p.move(S)
	assert_eq(p.enemies[0]["facing"], E)

func test_stage_round_trip():
	var s := _stage(["01", "2."], ["@T", "G."], [{"type": "slime", "path": [[0, 0], [1, 0]], "mode": "loop"},
		{"type": "platform", "cells": [[1, 1]], "h": 3}, {"type": "boar", "cell": [1, 0], "dir": "W"}],
		{"points": "p", "hint": "h", "start_layer": 1, "solution": ["N", "drop:down"]})
	var t := StageData.from_dict(s.to_dict())
	assert_eq(t.to_dict(), s.to_dict())
	assert_eq(t.entities[2]["dir"], W)
	assert_eq(t.start_layer, 1)
	assert_eq(t.points, "p")
	assert_eq(t.solution, ["N", "drop:down"])

func test_stage_kinds_lists_new_things():
	var s := _stage(["000"], ["@~G"], [{"type": "slime", "path": [[1, 0]]}, {"type": "item", "cell": [0, 0], "kind": "ladder"}])
	assert_eq(s.kinds(), ["flag", "water", "slime", "ladder"])

# ---- 浮き足場 ----

func test_platform_bridges_same_height_terrain_and_can_be_walked_under():
	var ents := [{"type": "platform", "cells": [[1, 0], [2, 0]], "h": 3}]
	var p := _state(["3003", "0000"], ["@..G", "...."], ents)
	assert_true(p.move(E))
	assert_eq(p.hero_layer, 1, "同じ高さの足場に乗る")
	assert_eq(p.hero_z(), 3)
	p.move(E)
	p.move(E)
	assert_eq(p.result, PuzzleState.Result.CLEARED)
	var q := _state(["3003", "0000"], ["...G", ".@.."], ents)
	q.move(N)
	assert_eq(q.hero_layer, 0, "下から入ると足場の下をくぐる")
	assert_eq(q.hero_z(), 0)
	assert_true(q.move(E), "足場の下を歩ける")
	assert_eq(q.hero_layer, 0)

func test_descend_from_platform_with_c():
	var ents := [{"type": "platform", "cells": [[1, 0]], "h": 3}]
	var p := _state(["303", "000"], ["@.G", "..."], ents)
	p.move(E)
	assert_true(p.can_descend())
	assert_true(p.descend())
	assert_eq(p.hero_layer, 0)
	assert_eq(p.hero_z(), 0)
	assert_eq(p.turn, 2, "降りると1ターン")
	assert_false(p.can_descend(), "地面ではもう降りられない")
	var q := _state(["404", "000"], ["@.G", "..."], [{"type": "platform", "cells": [[1, 0]], "h": 4}])
	q.move(E)
	assert_false(q.can_descend(), "4段は高すぎる")

func test_ball_drops_straight_down_from_platform_onto_enemy():
	var ents := [{"type": "platform", "cells": [[1, 0]], "h": 3}, {"type": "slime", "path": [[1, 0]]}]
	var p := _state(["303", "000"], ["@.G", "..."], ents, {"objectives": ["defeat"]})
	p.move(E)
	assert_eq(p.result, PuzzleState.Result.PLAYING, "足場の下のスライムには当たらない")
	assert_true(p.drop(-1))
	assert_false(p.enemies[0]["alive"], "真下に落とした鉄球が敵を倒す")
	assert_eq(p.ball, Vector2i(1, 0))
	assert_eq(p.ball_layer, 0)
	assert_eq(p.result, PuzzleState.Result.CLEARED)

func test_cannot_drop_straight_down_on_the_ground():
	var p := _state(["000"], ["@.G"])
	assert_false(p.can_drop(-1))

# ---- 押せる箱 ----

func test_push_crate_on_flat_ground():
	var ents := [{"type": "crate", "cells": [[1, 0]]}]
	var p := _state(["0000"], ["@..G"], ents)
	assert_true(p.move(E))
	assert_eq(p.hero, Vector2i(1, 0))
	assert_eq(p.crate_count(Vector2i(2, 0)), 1)
	assert_eq(p.crate_count(Vector2i(1, 0)), 0)
	p.move(E)
	assert_eq(p.crate_count(Vector2i(3, 0)), 1)
	p.move(E)
	assert_eq(p.crate_count(Vector2i(3, 0)), 0, "島のふちの外へ押すと落ちてなくなる")
	assert_eq(p.result, PuzzleState.Result.CLEARED)

func test_two_stacked_crates_are_a_wall():
	var ents := [{"type": "crate", "cells": [[1, 0], [1, 0]]}]
	var p := _state(["000"], ["@.G"], ents)
	assert_eq(p.height(Vector2i(1, 0)), 2)
	assert_false(p.move(E), "2つ積んだ箱は押せず、登れない")

func test_crate_falls_and_crushes_enemy_below():
	var ents := [{"type": "crate", "cells": [[1, 0]]}, {"type": "slime", "path": [[2, 0]]}]
	var p := _state(["110", "000"], ["@..", "..G"], ents, {"objectives": ["defeat"]})
	assert_true(p.move(E))
	assert_false(p.enemies[0]["alive"], "落ちた箱が下の敵を倒す")
	assert_eq(p.height(Vector2i(2, 0)), 1, "箱が1段になる")
	assert_eq(p.result, PuzzleState.Result.CLEARED)

func test_crate_fills_water_and_becomes_a_floor():
	var ents := [{"type": "crate", "cells": [[1, 0]]}]
	var p := _state(["0000"], ["@.~G"], ents)
	p.move(E)
	assert_false(p.is_water(Vector2i(2, 0)), "箱が水を埋める")
	assert_true(p.move(E))
	assert_true(p.move(E))
	assert_eq(p.result, PuzzleState.Result.CLEARED)

func test_crate_is_a_step_to_climb():
	var ents := [{"type": "crate", "cells": [[1, 0]]}]
	var p := _state(["002"], ["@.G"], ents)
	p.move(E)
	assert_eq(p.crate_count(Vector2i(2, 0)), 0, "高い所へは押せない")
	assert_eq(p.hero, Vector2i(1, 0), "押せないので箱に登る")
	assert_eq(p.hero_z(), 1)
	assert_true(p.move(E))
	assert_eq(p.result, PuzzleState.Result.CLEARED)

# ---- イノシシ ----

func test_boar_charges_and_turns_at_walls():
	var ents := [{"type": "boar", "cell": [1, 0], "dir": "E"}]
	var p := _state(["0000", "0000"], ["...T", "@..G"], ents)
	p.face(N)
	p.move(N)
	assert_eq(p.enemies[0]["cell"], Vector2i(2, 0))
	p.move(S)
	assert_eq(p.enemies[0]["cell"], Vector2i(2, 0), "木にぶつかって向きを変える")
	assert_eq(p.enemies[0]["facing"], W)
	p.move(N)
	assert_eq(p.enemies[0]["cell"], Vector2i(1, 0))

func test_boar_falls_off_the_island_and_from_high_places():
	var ents := [{"type": "boar", "cell": [1, 0], "dir": "E"}]
	var p := _state(["00", "00"], ["..", "@G"], ents, {"objectives": ["defeat"]})
	p.move(N)
	assert_false(p.enemies[0]["alive"], "島の外へ走って落ちる")
	var q := _state(["400", "000"], ["...", "@.G"], [{"type": "boar", "cell": [0, 0], "dir": "E"}])
	q.move(E)
	assert_false(q.enemies[0]["alive"], "4段落ちると倒れる")
	var r := _state(["300", "000"], ["...", "@.G"], [{"type": "boar", "cell": [0, 0], "dir": "E"}])
	r.move(E)
	assert_true(r.enemies[0]["alive"], "3段なら平気")

# ---- 氷 ----

func test_ice_slides_until_off_the_ice():
	var ents := [{"type": "ice", "cells": [[1, 0], [2, 0], [3, 0]]}]
	var p := _state(["000000"], ["@....G"], ents)
	p.move(E)
	assert_eq(p.hero, Vector2i(4, 0), "氷の先の地面まで滑る")
	assert_eq(p.turn, 1, "滑っても1ターン")
	var q := _state(["00000"], ["@...T"], ents)
	q.move(E)
	assert_eq(q.hero, Vector2i(3, 0), "木の手前で止まる")

func test_ice_slide_stops_where_the_ball_is_picked_up():
	var ents := [{"type": "ice", "cells": [[1, 0], [2, 0], [3, 0]]}, {"type": "ball", "cell": [2, 0]}]
	var p := _state(["00000"], ["@...G"], ents, {"hero_ball": false})
	p.move(E)
	assert_eq(p.hero, Vector2i(2, 0), "鉄球をつかんで止まる")
	assert_true(p.has_ball)

# ---- 鏡 ----

func test_mirror_turns_the_shot():
	var ents := [{"type": "archer", "cell": [0, 1], "dir": "E", "period": 1}, {"type": "mirror", "cell": [2, 1], "kind": "/"}]
	var p := _state(["000", "000", "000"], ["..@", "...", "G.."], ents)
	p.move(W)
	p.move(E)
	assert_eq(p.result, PuzzleState.Result.DEAD, "鏡で北へ曲がった弾に当たる")
	var shot := p.shot_path(0)
	assert_eq(shot["turns"], [Vector2i(2, 1)])
	var q := _state(["000", "000", "000"], ["...", "...", "G.@"], [{"type": "archer", "cell": [0, 1], "dir": "E", "period": 1},
		{"type": "mirror", "cell": [2, 1], "kind": "\\"}])
	q.move(W)
	assert_eq(q.result, PuzzleState.Result.PLAYING)
	assert_eq(q.shot_path(0)["stop"], Vector2i(2, 3), "\\ は南へ曲げる（島の外まで飛ぶ）")

# ---- 柵に閉じ込められる ----

func test_gate_closing_on_hero_kills():
	var ents := [{"type": "plate", "cell": [0, 0], "channel": "a"}, {"type": "gate", "cell": [2, 1], "channel": "a"},
		{"type": "slime", "path": [[0, 0], [1, 0]]}]
	var p := _state(["000", "000", "000"], ["..@", "...", "..G"], ents)
	assert_true(p.gate_open(Vector2i(2, 1)))
	p.move(S)
	assert_eq(p.result, PuzzleState.Result.DEAD, "閉じた門の中にいるとやられる")
	assert_eq(p.dead_reason, "trapped")

func test_gate_closing_on_enemy_kills_it():
	var ents := [{"type": "archer", "cell": [0, 0], "dir": "E", "period": 2, "phase": 1},
		{"type": "slime", "path": [[2, 2], [2, 1]]}, {"type": "crystal", "cell": [3, 0], "channel": "a"},
		{"type": "gate", "cell": [2, 1], "channel": "a", "invert": true}]
	var p := _state(["0000", "0000", "0000"], ["....", "....", "@..G"], ents)
	assert_true(p.gate_open(Vector2i(2, 1)))
	p.move(E)
	assert_false(p.gate_open(Vector2i(2, 1)), "弾が水晶に当たって門が閉じる")
	assert_false(p.enemies[1]["alive"], "門に入ったスライムが挟まれる")

## 進めないときの理由（2026-11-29、#104 ノーリアクションをなくす）
func test_block_reason():
	assert_eq(_state(["02"], ["@."]).block_reason(E), "2段は登れない")
	assert_eq(_state(["03"], ["@."]).block_reason(E), "3段は登れない")
	assert_eq(_state(["40"], ["@."]).block_reason(E), "4段は高すぎて降りられない")
	assert_eq(_state(["00"], ["@T"]).block_reason(E), "木があって通れない")
	assert_eq(_state(["00"], ["@R"]).block_reason(E), "岩があって通れない")
	assert_eq(_state(["00"], ["@~"]).block_reason(E), "水には入れない")
	assert_eq(_state(["0"], ["@"]).block_reason(E), "島の外へは行けない")
	assert_eq(_state(["00"], ["@."], [{"type": "slope", "cells": [[1, 0]], "dir": "E"}]).block_reason(E), "坂はすべって歩けない")
	assert_eq(_state(["00"], ["@."], [{"type": "gate", "cell": [1, 0], "channel": "a"}]).block_reason(E), "門が閉じている")
	assert_eq(_state(["01"], ["@."]).block_reason(E), "", "歩ければ空")

func test_start_ladders_and_ropes_from_stage_data():
	var p := _state(["033"], ["@.."], [], {"hero_ball": false, "start_ladders": 2, "start_ropes": 1})
	assert_eq(p.ladders_held, 2)
	assert_eq(p.ropes_held, 1)
	assert_true(p.can_ladder(E))
	assert_true(p.ladder(E))
	assert_eq(p.ladders_held, 1)

func test_softlock_hint_detects_no_moves_and_lost_attack_means():
	var trap := _state(["04"], ["@."], [{"type": "crumble", "cells": [[0, 0]]}], {"hero_ball": false})
	assert_eq(trap.softlock_hint(), "", "開始直後は警告を出さない")
	assert_false(trap.drop(E))
	var box_lost := StageData.from_dict({
		"heights": ["0000"],
		"objects": ["@.~."],
		"hero_ball": false,
		"objectives": ["defeat"],
		"entities": [
			{"type": "crate", "cells": [[1, 0]]},
			{"type": "slime", "path": [[3, 0]]}
		]
	})
	var p := PuzzleState.create(box_lost)
	assert_eq(p.softlock_hint(), "")
	assert_true(p.move(E))
	assert_eq(p.softlock_hint(), "敵を倒す手段がなくなった")
	var p3 := _state(["30"], ["@."], [], {"hero_ball": false})
	assert_true(p3.move(E))
	assert_eq(p3.softlock_hint(), "動ける手がなくなった")

# ---- 2026-12-24 のデバッグ ----

func test_key_tells_layer_and_step_apart():
	var p := _state(["000", "000"], ["@..", "..G"], [{"type": "slime", "path": [[1, 1], [2, 1]]}])
	var q := p.clone()
	p.enemies[0]["step"] = -1
	p.enemies[0]["layer"] = 1
	q.enemies[0]["step"] = 1
	q.enemies[0]["layer"] = 0
	assert_ne(p.key(), q.key())

func test_ground_under_a_platform_does_not_crumble_when_leaving_the_platform():
	var ents := [{"type": "platform", "cells": [[1, 0]], "h": 2}, {"type": "crumble", "cells": [[1, 0]]}]
	var p := _state(["202"], ["@.G"], ents)
	assert_true(p.move(E))
	assert_eq(p.hero_layer, 1)
	assert_true(p.move(E))
	assert_false(p.is_crumbled(Vector2i(1, 0)))

func test_crate_falls_with_a_crumbling_floor():
	var p := _state(["1010"], ["@..G"], [{"type": "crumble", "cells": [[1, 0]]}, {"type": "crate", "cells": [[1, 0]]}])
	assert_true(p.move(E))
	assert_eq(p.hero, Vector2i(1, 0), "箱の上")
	assert_true(p.move(E))
	assert_true(p.is_crumbled(Vector2i(1, 0)))
	assert_eq(p.crate_count(Vector2i(1, 0)), 0)

func test_boss_does_not_jump_onto_the_hero():
	var p := _state(["2222", "2000", "0000"], ["@...", "....", "...G"],
		[{"type": "wolf", "cell": [1, 1], "boss": true, "hp": 3, "dens": [[1, 0], [3, 2]]}], {"objectives": ["defeat"]})
	assert_true(p.move(E))  # 巣の1つ目に主人公がいる
	assert_eq(p.hero, Vector2i(1, 0))
	p.enemies[0]["cell"] = Vector2i(1, 1)
	p.enemies[0]["layer"] = 0
	assert_true(p.drop(S))
	assert_ne(p.result, PuzzleState.Result.DEAD, "主人公の上には移らない")
	assert_eq(p.enemies[0]["cell"], Vector2i(3, 2))
