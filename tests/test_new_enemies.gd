extends GutTest
## 地方3〜5の敵（2026-11-27 の4回目）：狼（追ってくる）・甲虫（殻が開いた時だけ倒せる）・影（主人公の動きをまねる）と、そのぬし。
## 向き：0 北 1 東 2 南 3 西。

const N := 0
const E := 1
const S := 2
const W := 3

func _state(heights: Array, objects: Array, entities := [], extra := {}) -> PuzzleState:
	var d := {"heights": heights, "objects": objects, "entities": entities, "objectives": ["defeat"]}
	d.merge(extra, true)
	return PuzzleState.create(StageData.from_dict(d))

# ---- 狼 ----

func test_wolf_steps_toward_the_hero_along_the_longer_way():
	var p := _state(["00000", "00000", "00000"], ["@....", ".....", "....."], [{"type": "wolf", "cell": [4, 2]}])
	assert_true(p.move(S))  # 主人公 (0,1)。狼は横に4・縦に1離れているので、横へ
	assert_eq(p.enemies[0]["cell"], Vector2i(3, 2))
	assert_true(p.move(N))  # 主人公 (0,0)。横3・縦2 → 横へ
	assert_eq(p.enemies[0]["cell"], Vector2i(2, 2))

func test_wolf_tries_the_other_way_when_blocked():
	var p := _state(["0000", "0000"], ["@..T", "...."], [{"type": "wolf", "cell": [3, 1]}])
	# 主人公 (0,0)→(0,1)? いいえ、その場で向きを変えずに右の木のそばへ寄らせる：主人公が (1,0) へ
	assert_true(p.move(E))
	# 狼 (3,1)：横に2・縦に1。横 (2,1) へ
	assert_eq(p.enemies[0]["cell"], Vector2i(2, 1))
	var q := _state(["0000", "0000"], ["@.T.", "...."], [{"type": "wolf", "cell": [3, 0]}])
	assert_true(q.move(S))
	# 狼 (3,0)：主人公 (0,1)。横3 縦1 → 西 (2,0) は木でふさがる → 南 (3,1)
	assert_eq(q.enemies[0]["cell"], Vector2i(3, 1))

func test_wolf_cannot_climb_two_steps_and_waits_below():
	var p := _state(["2200", "2200"], ["@...", "...."], [{"type": "wolf", "cell": [3, 0]}])
	assert_true(p.move(E))  # 主人公 (1,0) 高さ2
	assert_eq(p.enemies[0]["cell"], Vector2i(2, 0))
	assert_true(p.move(S))  # 主人公 (1,1)。狼は (2,0) から南の (2,1) へ（縦1・横1、縦の方が同じなら横から）
	assert_eq(p.result, PuzzleState.Result.PLAYING)

func test_wolf_is_crushed_from_above():
	var p := _state(["2200", "2200"], ["@...", "...."], [{"type": "wolf", "cell": [3, 0]}])
	assert_true(p.move(E))
	assert_eq(p.enemies[0]["cell"], Vector2i(2, 0))
	assert_true(p.drop(E))
	assert_false(p.enemies[0]["alive"])
	assert_eq(p.result, PuzzleState.Result.CLEARED)

func test_wolf_catches_the_hero_on_the_same_height():
	var p := _state(["000"], ["@.."], [{"type": "wolf", "cell": [2, 0]}])
	assert_true(p.move(E))
	assert_eq(p.result, PuzzleState.Result.DEAD)

func test_wolf_boss_jumps_to_the_next_den_when_hit():
	var p := _state(["22000", "22000", "00000"], [".@...", ".....", "....."],
		[{"type": "wolf", "cell": [2, 0], "boss": true, "hp": 2, "dens": [[4, 2], [2, 0]]}])
	assert_true(p.drop(E))
	assert_eq(p.enemies[0]["hp"], 1)
	assert_true(p.enemies[0]["alive"])
	assert_eq(p.balls_held, 1, "鉄球は手元へ戻る")
	# 当てられたターンは次の巣 (4,2) へ跳び、そのあと追ってくる
	assert_eq(p.enemies[0]["cell"], Vector2i(4, 2))

# ---- 甲虫 ----

func test_beetle_walks_its_path_like_a_slime():
	var p := _state(["0000", "0000"], ["@...", "...."], [{"type": "beetle", "path": [[2, 1], [3, 1]], "period": 3}])
	assert_true(p.move(E))
	assert_eq(p.enemies[0]["cell"], Vector2i(3, 1))
	assert_true(p.move(E))
	assert_eq(p.enemies[0]["cell"], Vector2i(2, 1), "端で折り返す")

func test_beetle_shell_blocks_the_ball_until_it_opens():
	# 殻は (turn + phase) % period == 0 のターンに開いている（当てる時の turn で見る）
	var p := _state(["10"], ["@."], [{"type": "beetle", "path": [[1, 0]], "period": 2, "phase": 1}])
	assert_false(p.beetle_open(0))
	assert_true(p.drop(E))
	assert_true(p.enemies[0]["alive"], "殻を閉じているので効かない")
	assert_eq(p.balls_held, 1, "鉄球ははね返って手元へ")
	assert_eq(p.turn, 1)
	assert_true(p.beetle_open(0))
	assert_true(p.drop(E))
	assert_false(p.enemies[0]["alive"])

func test_closed_shell_stops_an_archer_shot():
	# 射手 (0,0) が東へ撃つ。甲虫 (2,0) は殻を閉じているので弾は止まり、倒れない。主人公 (4,0) にも当たらない
	var p := _state(["00000", "00000"], [".....", "....@"], [
		{"type": "archer", "cell": [0, 0], "dir": "E", "period": 1, "phase": 0},
		{"type": "beetle", "path": [[2, 0]], "period": 5, "phase": 3},
		{"type": "slime", "path": [[4, 0]]}], {"objectives": ["goal"]})
	var shot := p.shot_path(0)
	assert_eq(shot["hit"], "shell")
	assert_eq(shot["stop"], Vector2i(2, 0))
	# 殻が開くターンなら倒れる
	var q := _state(["00000", "00000"], [".....", "....@"], [
		{"type": "archer", "cell": [0, 0], "dir": "E", "period": 1, "phase": 0},
		{"type": "beetle", "path": [[2, 0]], "period": 1, "phase": 0}], {"objectives": ["goal"]})
	assert_eq(q.shot_path(0)["hit"], "enemy")

func test_beetle_boss_loses_hp_and_turns_back():
	var p := _state(["1000"], ["@..."], [{"type": "beetle", "path": [[1, 0], [2, 0], [3, 0]], "period": 1, "boss": true, "hp": 2}])
	assert_true(p.drop(E))
	assert_eq(p.enemies[0]["hp"], 1)
	assert_eq(p.balls_held, 1)

# ---- 影 ----

func test_shadow_copies_the_heros_steps():
	var p := _state(["00000", "00000", "00000"], ["@....", ".....", "....."], [{"type": "shadow", "cell": [3, 1]}])
	assert_true(p.move(E))
	assert_eq(p.enemies[0]["cell"], Vector2i(4, 1))
	assert_true(p.move(S))
	assert_eq(p.enemies[0]["cell"], Vector2i(4, 2))
	assert_true(p.move(E))  # 影は東へ行けない（島の外）のでそのまま
	assert_eq(p.enemies[0]["cell"], Vector2i(4, 2))

func test_mirror_shadow_moves_the_other_way():
	var p := _state(["00000"], ["@...."], [{"type": "shadow", "cell": [3, 0], "mirror": true}])
	assert_true(p.move(E))
	assert_eq(p.enemies[0]["cell"], Vector2i(2, 0), "主人公が東なら影は西")
	var q := _state(["00000"], [".@..."], [{"type": "shadow", "cell": [3, 0], "mirror": true}])
	assert_true(q.move(W))
	assert_eq(q.enemies[0]["cell"], Vector2i(4, 0), "主人公が西なら影は東")

func test_shadow_stands_still_when_the_hero_drops_the_ball():
	var p := _state(["000", "000"], ["@..", "..."], [{"type": "shadow", "cell": [2, 1]}])
	assert_true(p.drop(E))
	assert_eq(p.enemies[0]["cell"], Vector2i(2, 1))

func test_shadow_climbs_one_and_drops_three_like_the_hero():
	var p := _state(["0000", "0012"], ["@...", "...."], [{"type": "shadow", "cell": [1, 1]}])
	assert_true(p.move(E))
	assert_eq(p.enemies[0]["cell"], Vector2i(2, 1))
	assert_true(p.move(E))
	assert_eq(p.enemies[0]["cell"], Vector2i(3, 1))

func test_shadow_is_crushed_from_above_and_catches_on_contact():
	var r := _state(["10", "00"], ["@.", ".."], [{"type": "shadow", "cell": [1, 0]}])
	assert_true(r.drop(E))
	assert_false(r.enemies[0]["alive"])
	var t := _state(["000"], ["@.."], [{"type": "shadow", "cell": [2, 0], "mirror": true}])
	assert_true(t.move(E))
	assert_eq(t.result, PuzzleState.Result.DEAD, "逆へ動く影とぶつかる")

func test_shadow_boss_flips_how_it_copies_when_hit():
	var p := _state(["10", "00"], ["@.", ".."], [{"type": "shadow", "cell": [1, 0], "boss": true, "hp": 2, "dens": [[1, 1]]}])
	assert_true(p.drop(E))
	assert_eq(p.enemies[0]["hp"], 1)
	assert_true(p.enemies[0]["mirror"], "まねの仕方が逆になる")
	assert_eq(p.enemies[0]["cell"], Vector2i(1, 1))

# ---- 解く道具 ----

func test_key_includes_the_new_enemies():
	var a := _state(["00000"], ["@...."], [{"type": "shadow", "cell": [3, 0]}])
	var b := _state(["00000"], ["@...."], [{"type": "shadow", "cell": [3, 0], "mirror": true}])
	assert_ne(a.key(), b.key())
	var w1 := _state(["00000"], ["@...."], [{"type": "wolf", "cell": [3, 0]}])
	var w2 := _state(["00000"], ["@...."], [{"type": "wolf", "cell": [4, 0]}])
	assert_ne(w1.key(), w2.key())
	var b1 := _state(["00000"], ["@...."], [{"type": "beetle", "path": [[3, 0]], "period": 2, "phase": 0}])
	var b2 := _state(["00000"], ["@...."], [{"type": "beetle", "path": [[3, 0]], "period": 2, "phase": 1}])
	assert_ne(b1.key(), b2.key())

func test_solver_beats_a_small_wolf_stage():
	var s := StageData.from_dict({"heights": ["2200", "2200", "0000"], "objects": ["@...", "....", "...."],
		"entities": [{"type": "wolf", "cell": [3, 2]}], "objectives": ["defeat"]})
	var r := PuzzleSolver.solve(s)
	assert_gt(r["turns"], 0, "解ける")
	assert_lte(r["turns"], 4)
