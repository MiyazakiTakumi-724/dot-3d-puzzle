extends GutTest
## 2026-11-27 の2回目の直しで足したもの：予備の鉄球・縄・坂・磁石・ボス（大イノシシ・塔の射手長）。向き：0 北 1 東 2 南 3 西。

const N := 0
const E := 1
const S := 2
const W := 3

func _state(heights: Array, objects: Array, entities := [], extra := {}) -> PuzzleState:
	var d := {"heights": heights, "objects": objects, "entities": entities, "objectives": ["goal"]}
	d.merge(extra, true)
	return PuzzleState.create(StageData.from_dict(d))

# ---- 予備の鉄球 ----

func test_spare_ball_lets_you_carry_two():
	var p := _state(["0000", "0000"], ["@...", "...G"], [{"type": "item", "cell": [1, 0], "kind": "spare"}])
	assert_eq(p.balls_held, 1)
	p.move(E)
	assert_eq(p.balls_held, 2, "拾うと2個")
	assert_true(p.drop(S))
	assert_true(p.has_ball, "まだ1個ある")
	assert_true(p.drop(E))
	assert_false(p.has_ball)
	assert_eq(p.balls.size(), 2, "地面に2個")
	p.move(S)
	assert_eq(p.balls_held, 1, "1個拾い直す")
	assert_eq(p.balls.size(), 1)

func test_two_balls_on_the_ground_both_block_and_press():
	var ents := [{"type": "item", "cell": [1, 0], "kind": "spare"},
		{"type": "plate", "cell": [2, 1], "channel": "a"}, {"type": "plate", "cell": [0, 1], "channel": "b"}]
	var p := _state(["000", "000"], ["@..", "..G"], ents)
	p.move(E)
	p.move(S)
	assert_true(p.drop(E))
	assert_true(p.drop(W))
	assert_true(p.channel_on("a"))
	assert_true(p.channel_on("b"))

# ---- 縄 ----

func test_rope_crosses_a_gap_to_the_same_height_once():
	var p := _state(["00.0.0"], ["@....G"], [{"type": "item", "cell": [1, 0], "kind": "rope"}])
	assert_false(p.can_rope(E), "まだ持っていない")
	p.move(E)
	assert_eq(p.ropes_held, 1)
	assert_true(p.rope(E))
	assert_eq(p.hero, Vector2i(3, 0), "2マス先へ渡る")
	assert_eq(p.turn, 2)
	assert_eq(p.ropes_held, 0)
	assert_false(p.can_rope(E), "1回だけ")

func test_rope_needs_the_same_height_and_no_wall_between():
	var p := _state(["00.1", "0020"], ["@...", "...G"], [{"type": "item", "cell": [1, 0], "kind": "rope"}])
	p.move(E)
	assert_false(p.can_rope(E), "向こうが1段高い")
	p.move(S)
	assert_false(p.can_rope(E), "間が高い壁")

# ---- 坂 ----

func test_ball_rolls_down_a_slope_and_hits_a_lower_enemy():
	var ents := [{"type": "slope", "cells": [[1, 0]], "dir": "E"}, {"type": "slime", "path": [[2, 0]]}]
	var p := _state(["2210"], ["@..G"], ents, {"objectives": ["defeat"]})
	assert_true(p.drop(E), "坂の上へ置ける")
	assert_false(p.enemies[0]["alive"], "転がって低いスライムに当たる")
	assert_eq(p.ball, Vector2i(2, 0))

func test_ball_keeps_rolling_over_several_slopes_and_stops_on_flat_ground():
	var ents := [{"type": "slope", "cells": [[1, 0], [2, 0]], "dir": "E"}]
	var p := _state(["33210"], ["@...G"], ents)
	p.drop(E)
	assert_eq(p.ball, Vector2i(3, 0))

func test_ball_on_slope_stops_at_a_tree():
	var ents := [{"type": "slope", "cells": [[1, 0]], "dir": "E"}]
	var p := _state(["2210"], ["@.TG"], ents)
	p.drop(E)
	assert_eq(p.ball, Vector2i(1, 0), "木の手前で止まる")

# ---- 磁石 ----

func test_magnet_pulls_a_ball_on_its_line():
	var p := _state(["00000", "00000"], ["@....", "....G"], [{"type": "magnet", "cell": [4, 0]}])
	assert_false(p.ground_ok(Vector2i(4, 0)), "磁石は歩いて通れない")
	p.drop(E)
	assert_eq(p.ball, Vector2i(3, 0), "磁石のとなりまで引き寄せる")

func test_magnet_pulls_a_ball_off_a_ledge_onto_an_enemy():
	var ents := [{"type": "magnet", "cell": [4, 0]}, {"type": "slime", "path": [[3, 0]]}]
	var p := _state(["11100", "00000"], ["@....", "....G"], ents, {"objectives": ["defeat"]})
	p.drop(E)
	assert_false(p.enemies[0]["alive"], "引かれて段から落ち、下のスライムに当たる")
	assert_eq(p.ball, Vector2i(3, 0))

func test_magnet_does_not_pull_up_or_through_walls_and_can_be_switched():
	var p := _state(["00010", "00000"], ["@....", "....G"], [{"type": "magnet", "cell": [4, 0]}])
	p.drop(E)
	assert_eq(p.ball, Vector2i(2, 0), "間の段の手前で止まる")
	var ents := [{"type": "magnet", "cell": [4, 0], "channel": "a"}, {"type": "plate", "cell": [0, 1], "channel": "a"}]
	var q := _state(["00000", "00000"], ["@....", "....G"], ents)
	q.drop(E)
	assert_eq(q.ball, Vector2i(1, 0), "チャンネルが切れている間は引かない")
	q.move(S)
	assert_eq(q.ball, Vector2i(3, 0), "押し板を踏むと引く")

# ---- ボス ----

func test_big_boar_crashes_into_a_wall_and_is_dizzy_for_two_turns():
	var ents := [{"type": "boar", "cell": [1, 1], "dir": "E", "boss": true, "hp": 3}]
	var p := _state(["0000", "0000", "0000"], ["@...", "...T", "...G"], ents)
	p.move(S)  # ボスは (2,1) へ
	assert_eq(p.enemies[0]["cell"], Vector2i(2, 1))
	p.move(N)  # 木にぶつかって目を回す
	assert_eq(p.enemies[0]["cell"], Vector2i(2, 1))
	assert_eq(p.enemies[0]["stun"], 2)
	p.move(S)
	p.move(N)
	assert_eq(p.enemies[0]["cell"], Vector2i(2, 1), "目を回している間は動かない")

func test_boss_needs_several_hits_from_above_and_the_ball_comes_back():
	# ボスは北を向いていて、崖にぶつかって目を回し続ける
	var q := _state(["222", "000"], [".@.", "..."], [{"type": "boar", "cell": [1, 1], "dir": "N", "boss": true, "hp": 2}], {"objectives": ["defeat"]})
	assert_true(q.drop(S), "下にいるボスへ落とせる")
	assert_true(q.enemies[0]["alive"], "1回では倒れない")
	assert_eq(q.enemies[0]["hp"], 1)
	assert_true(q.has_ball, "鉄球ははね返って手元に戻る")
	assert_true(q.drop(S))
	assert_false(q.enemies[0]["alive"], "2回目で倒れる")
	assert_eq(q.result, PuzzleState.Result.CLEARED)

func test_same_height_ball_never_hurts_a_boss():
	var q := _state(["000", "000"], [".@.", "..G"], [{"type": "boar", "cell": [1, 1], "dir": "N", "boss": true, "hp": 2}])
	assert_false(q.drop(S), "同じ高さのボスには落とせない")

func test_archer_chief_speeds_up_after_a_hit():
	var ents := [{"type": "archer", "cell": [1, 1], "dir": "S", "period": 3, "boss": true, "hp": 2}]
	var q := _state(["222", "000", "000"], [".@.", "...", "..G"], ents, {"objectives": ["defeat"]})
	assert_true(q.drop(S))
	assert_eq(q.enemies[0]["hp"], 1)
	assert_eq(q.enemies[0]["period"], 2, "当てると撃つ間が短くなる")

func test_stage_kinds_include_new_things():
	var s := StageData.from_dict({"heights": ["000"], "objects": ["@.G"], "entities": [
		{"type": "slope", "cells": [[1, 0]], "dir": "E"}, {"type": "magnet", "cell": [2, 0]},
		{"type": "item", "cell": [1, 0], "kind": "rope"}, {"type": "boar", "cell": [0, 0], "boss": true}]})
	var k := s.kinds()
	for id in ["slope", "magnet", "rope", "boss_boar"]:
		assert_has(k, id)
	assert_true(Codex.has_all(k))

# ---- 記憶のかけら ----

func test_shard_is_picked_up_and_kept_until_clear():
	var p := _state(["000", "000"], ["@.G", "..."], [{"type": "item", "cell": [1, 1], "kind": "shard"}])
	assert_false(p.shard_got)
	p.move(S)
	p.move(E)
	assert_true(p.shard_got)
	p.move(N)
	p.move(E)
	assert_eq(p.result, PuzzleState.Result.CLEARED)
	assert_true(p.shard_got)

func test_solver_can_require_the_shard():
	var s := StageData.from_dict({"heights": ["000", "000"], "objects": ["@.G", "..."], "entities": [{"type": "item", "cell": [1, 1], "kind": "shard"}], "objectives": ["goal"]})
	assert_eq(PuzzleSolver.solve(s)["turns"], 2)
	assert_eq(PuzzleSolver.solve(s, 100000, true)["turns"], 4)

func test_hero_cannot_walk_onto_a_slope():
	var p := _state(["2210"], ["@..G"], [{"type": "slope", "cells": [[1, 0]], "dir": "E"}])
	assert_false(p.can_move(E), "坂はすべって歩けない")

func test_archer_chief_jumps_to_the_next_tower_when_hit():
	var ents := [{"type": "archer", "cell": [1, 1], "dir": "S", "period": 3, "boss": true, "hp": 3, "towers": [[1, 1], [3, 1]]}]
	var q := _state(["22222", "01010", "00000"], [".@...", ".....", "....."], ents, {"objectives": ["defeat"]})
	assert_true(q.drop(S))
	assert_eq(q.enemies[0]["cell"], Vector2i(3, 1), "次の塔へ跳ぶ")
	assert_eq(q.enemies[0]["period"], 2)

func test_magnet_channel_membership():
	var p := _state(["0000"], ["@..G"], [
		{"type": "plate", "cell": [1, 0], "channel": "a"},
		{"type": "magnet", "cell": [2, 0], "channel": "a"},
	])
	assert_eq(p.channel_at(Vector2i(2, 0)), "a")
	var m := p.channel_members("a")
	assert_has(m["from"], Vector2i(1, 0))
	assert_has(m["to"], Vector2i(2, 0))
	assert_has(p.channels(), "a")

func test_spring_and_ice_do_not_land_on_ground_slope():
	var ps := _state(["1111"], ["@..G"], [
		{"type": "spring", "cell": [1, 0]},
		{"type": "slope", "cells": [[3, 0]], "dir": "E"},
	])
	assert_true(ps.move(E))
	assert_eq(ps.hero, Vector2i(1, 0), "ジャンプ台は坂の上に降りない")
	var pi := _state(["1111"], ["@..G"], [
		{"type": "ice", "cells": [[1, 0]]},
		{"type": "slope", "cells": [[2, 0]], "dir": "E"},
	])
	assert_true(pi.move(E))
	assert_eq(pi.hero, Vector2i(1, 0), "氷で滑っても地面の坂の上には乗らない")

func test_preview_action_predicts_without_mutating_state():
	var p := _state(["0000"], ["@..G"], [{"type": "ice", "cells": [[1, 0], [2, 0]]}])
	var pv := p.preview_action("move", E)
	assert_true(pv["ok"])
	assert_eq(pv["hero"], Vector2i(3, 0))
	assert_eq(p.hero, Vector2i(0, 0), "元の局面は変わらない")
	assert_eq(p.turn, 0)

func test_cannot_double_drop_ball_or_descend_upward_or_onto_slope():
	var p := _state(["000", "000"], ["@..", "..G"], [
		{"type": "item", "cell": [1, 0], "kind": "spare"},
		{"type": "platform", "cells": [[2, 0]], "h": 1},
		{"type": "slope", "cells": [[2, 0]], "dir": "S"},
	])
	p.move(E)
	p.move(E)  # 浮き足場 [2,0] (h=1)
	assert_true(p.can_drop(-1))
	assert_false(p.can_descend(), "真下の地面が坂なら降りられない")
	var ph := _state(["030"], ["@.G"], [{"type": "platform", "cells": [[1, 0]], "h": 1}])
	ph.move(E)
	assert_false(ph.can_descend(), "真下の地面が浮き足場より高いときは降りられない")
	var pb := _state(["100"], ["@.G"], [{"type": "item", "cell": [1, 0], "kind": "spare"}])
	pb.move(E)
	assert_true(pb.drop(E))
	assert_false(pb.can_drop(E), "すでに鉄球があるマスには2個目を落とせない")

func test_rope_ladder_crate_reject_slopes_and_magnet_blocks_shot():
	var pr := _state(["1111"], ["@..G"], [
		{"type": "slope", "cells": [[2, 0]], "dir": "S"},
		{"type": "crate", "cells": [[1, 0]]},
	], {"start_ropes": 1})
	assert_false(pr.can_rope(E), "縄は坂の上に着地できない")
	assert_true(pr.move(E))
	assert_eq(pr.hero, Vector2i(1, 0), "押せない箱の上には登るだけ")
	assert_true(pr.crates.has(Vector2i(1, 0)), "箱を坂へは押せない")
	assert_false(pr.crates.has(Vector2i(2, 0)), "坂の上に箱は入らない")
	var pl := _state(["03"], ["@G"], [{"type": "slope", "cells": [[1, 0]], "dir": "S"}], {"start_ladders": 1})
	assert_false(pl.can_ladder(E), "はしごは坂のマスには掛けられない")
	var ps := _state(["0000"], ["@..."], [
		{"type": "archer", "cell": [0, 0], "dir": "E", "period": 1},
		{"type": "magnet", "cell": [2, 0], "channel": ""},
	])
	assert_eq(ps.shot_path(0)["stop"], Vector2i(2, 0), "射手の弾は磁石で止まる")
	assert_eq(ps.shot_path(0)["hit"], "wall")
