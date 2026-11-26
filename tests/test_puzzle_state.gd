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

func test_phantom_only_with_the_right_view():
	var ents := [{"type": "phantom", "cells": [[1, 0]], "h": 0, "view": "E"}]
	var p := _state(["0.0"], ["@.G"], ents)
	assert_false(p.move(E, 0), "北を見ているときは橋がない")
	assert_true(p.move(E, 1))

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
		{"type": "phantom", "cells": [[1, 1]], "h": 1, "view": "W"}])
	var t := StageData.from_dict(s.to_dict())
	assert_eq(t.to_dict(), s.to_dict())
	assert_eq(t.entities[1]["view"], W)

func test_solver_finds_shortest():
	var s := _stage(["0000", "0000"], ["@...", "...G"])
	var r := PuzzleSolver.solve(s)
	assert_eq(r["turns"], 4)
	assert_eq(PuzzleSolver.par_for(4), 6)
	assert_eq(PuzzleSolver.par_for(12), 15)
