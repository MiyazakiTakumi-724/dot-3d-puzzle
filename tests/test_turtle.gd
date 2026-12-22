extends GutTest
## 溶岩ガメ（turtle。2026-12-05、甲虫と入れかえ）：スライムと同じく決まった道を歩き、
## 歩いて離れたマスは溶岩が冷えて1段高い岩になる（1マスに1回だけ）。ぬしは当てられると次の道へ移る。
## 向き：0 北 1 東 2 南 3 西。

const N := 0
const E := 1
const S := 2
const W := 3

func _state(heights: Array, objects: Array, entities := [], extra := {}) -> PuzzleState:
	var d := {"heights": heights, "objects": objects, "entities": entities, "objectives": ["defeat"]}
	d.merge(extra, true)
	return PuzzleState.create(StageData.from_dict(d))

func test_turtle_walks_its_path_like_a_slime():
	var p := _state(["00000", "00000"], ["@....", "....."], [{"type": "turtle", "path": [[2, 1], [3, 1], [4, 1]]}])
	assert_true(p.move(E))
	assert_eq(p.enemies[0]["cell"], Vector2i(3, 1))

func test_cell_the_turtle_leaves_rises_one_step():
	var p := _state(["00000", "00000"], ["@....", "....."], [{"type": "turtle", "path": [[2, 1], [3, 1], [4, 1]]}])
	assert_eq(p.height(Vector2i(2, 1)), 0)
	assert_true(p.move(E))
	assert_eq(p.height(Vector2i(2, 1)), 1, "離れたマスは岩になって1段高い")
	assert_eq(p.height(Vector2i(3, 1)), 0, "今いるマスはまだ")
	assert_true(p.is_cooled(Vector2i(2, 1)))
	var ev := p.events.filter(func(e): return e["t"] == "cool")
	assert_eq(ev.size(), 1)
	assert_eq(ev[0]["cell"], Vector2i(2, 1))

func test_a_cell_cools_only_once_and_the_turtle_climbs_its_trail():
	var p := _state(["00000", "00000"], ["@....", "....."], [{"type": "turtle", "path": [[2, 1], [3, 1]]}])
	assert_true(p.move(E))  # カメ (3,1)。(2,1) が 1 段に
	assert_true(p.move(W))  # カメは折り返して (2,1) へ登る。(3,1) が 1 段に
	assert_eq(p.enemies[0]["cell"], Vector2i(2, 1))
	assert_eq(p.height(Vector2i(3, 1)), 1)
	assert_true(p.move(E))  # カメ (3,1) へ。(2,1) はもう岩なので 1 段のまま
	assert_eq(p.enemies[0]["cell"], Vector2i(3, 1))
	assert_eq(p.height(Vector2i(2, 1)), 1)

func test_turtle_cannot_climb_two_steps():
	var p := _state(["0020", "0000"], ["@...", "...."], [{"type": "turtle", "path": [[1, 0], [2, 0]]}])
	assert_true(p.move(S))
	assert_eq(p.enemies[0]["cell"], Vector2i(1, 0), "2段は登れないので動かない")
	assert_eq(p.height(Vector2i(1, 0)), 0, "動かなければ岩はできない")

func test_hero_can_climb_onto_the_new_rock():
	var q := _state(["1000", "1000"], ["@...", "...."], [{"type": "turtle", "path": [[1, 0], [2, 0], [3, 0]]}])
	assert_true(q.move(S))  # 主人公 (0,1) 高さ 1。カメ (2,0)、(1,0) は 1 段
	assert_true(q.move(N))  # 主人公 (0,0)。カメ (3,0)、(2,0) も 1 段
	assert_true(q.move(E))  # (1,0) の岩へ。高さ 1
	assert_eq(q.hero, Vector2i(1, 0))
	assert_eq(q.hero_z(), 1)

func test_ball_from_above_kills_the_turtle_on_its_rock():
	var p := _state(["2000", "2000"], ["@...", "...."], [{"type": "turtle", "path": [[1, 0], [2, 0]]}])
	assert_true(p.move(S))  # カメ (2,0)。(1,0) が岩（高さ1）
	assert_true(p.move(N))  # カメは折り返して (1,0) の岩へ登る
	assert_eq(p.enemies[0]["cell"], Vector2i(1, 0))
	assert_eq(p.height(Vector2i(1, 0)), 1)
	assert_true(p.drop(E))  # 高さ2から1へ
	assert_false(p.enemies[0]["alive"])

func test_turtle_touching_the_hero_kills():
	var p := _state(["000", "000"], ["@..", "..."], [{"type": "turtle", "path": [[2, 0], [1, 0], [0, 0]]}])
	assert_true(p.move(S))  # カメ (1,0)
	assert_true(p.move(N))  # 主人公 (0,0)、カメも (0,0) へ
	assert_eq(p.result, PuzzleState.Result.DEAD)

func test_key_includes_cooled_cells():
	var a := _state(["00000", "00000"], ["@....", "....."], [{"type": "turtle", "path": [[2, 1], [3, 1]]}])
	var b := a.clone()
	b.cooled[Vector2i(4, 1)] = true
	assert_ne(a.key(), b.key())
	var c := a.clone()
	assert_true(c.move(E))
	assert_true(c.cooled.has(Vector2i(2, 1)))
	assert_false(a.cooled.has(Vector2i(2, 1)), "写しは元を変えない")

func test_turtle_boss_moves_to_the_next_path_when_hit():
	var p := _state(["10000", "00000"], ["@....", "....."], [{"type": "turtle", "path": [[1, 0], [2, 0]], "boss": true, "hp": 2,
		"paths": [[[1, 0], [2, 0]], [[3, 1], [4, 1]]]}])
	assert_true(p.drop(E))
	assert_eq(p.enemies[0]["hp"], 1)
	assert_eq(p.balls_held, 1, "鉄球は手元へ戻る")
	assert_eq(p.enemies[0]["cell"], Vector2i(3, 1), "次の道のはじめへ移り、そのターンは歩かない")
	assert_eq(p.height(Vector2i(1, 0)), 1, "移る前にいたマスも岩になる")

func test_solver_beats_a_small_turtle_stage():
	# カメの作る岩に登らないと、2段の高台 (1,0) に上がれない
	var s := StageData.from_dict({"heights": ["0200", "0000", "0000"], "objects": ["....", "....", "...@"],
		"entities": [{"type": "turtle", "path": [[1, 1], [2, 1], [3, 1]], "mode": "pingpong"}], "objectives": ["defeat"]})
	var r := PuzzleSolver.solve(s)
	assert_gt(r["turns"], 0, "解ける")

func test_turtle_on_platform_or_crate_does_not_cool_ground():
	var p := _state(["0200", "0000"], ["@...", "...."], [
		{"type": "platform", "cells": [[1, 0], [2, 0]], "h": 2},
		{"type": "turtle", "path": [[1, 0], [2, 0]], "layer": 1},
		{"type": "turtle", "path": [[2, 1], [3, 1]]},
		{"type": "crate", "cells": [[2, 1]]},
	])
	assert_true(p.move(S))
	assert_false(p.is_cooled(Vector2i(1, 0)), "浮き足場上のカメは下の地面を冷やさない")
	assert_false(p.is_cooled(Vector2i(2, 1)), "木箱のあるマスは冷やさない")

func test_preview_includes_cooled_height():
	var p := _state(["0000", "0000"], ["@...", "...."], [{"type": "turtle", "path": [[2, 1], [3, 1]]}])
	var plan := p.preview(0, 3)
	assert_eq(plan[0]["cell"], Vector2i(3, 1))
	assert_eq(plan[0]["h"], 0)
	assert_eq(plan[1]["cell"], Vector2i(2, 1))
	assert_eq(plan[1]["h"], 1, "折り返したときは冷えた岩の高さ 1 になる")
