extends GutTest
## 主人公・敵・ぬしの模型と姿（2026-12-24 アクションゲームの新しい模型を入れた）。

const KINDS := ["slime", "archer", "boar", "wolf", "turtle", "shadow"]
const BOSSES := ["boar", "archer", "wolf", "turtle", "shadow"]

var board: PuzzleBoard
var camera: StackCamera

func before_each():
	camera = StackCamera.new()
	add_child_autofree(camera)
	board = PuzzleBoard.new()
	add_child_autofree(board)

func _setup(heights: Array, objects: Array, entities := []) -> void:
	board.setup(camera, StageData.from_dict({"heights": heights, "objects": objects, "entities": entities, "objectives": ["goal"]}))
	board.set_process(false)  # 時間はテストが進める

func test_every_enemy_has_every_pose():
	for k in KINDS:
		for pose in EnemyModels.ALL_POSES:
			assert_gt(PuzzleBoard.enemy_model(k, false, pose).count(), 300, "%s の %s" % [k, pose])
	for k in BOSSES:
		assert_ne(PuzzleBoard.enemy_model(k, true, "walk0"), PuzzleBoard.enemy_model(k, true, "walk2"), "ぬしの%s も足を出す" % k)

## ぬしは引きのばさず、同じ点の大きさのまま大きい模型にする。
func test_bosses_are_bigger_models_not_stretched():
	for k in BOSSES:
		var small := PuzzleBoard.enemy_model(k).body()
		var big := PuzzleBoard.enemy_model(k, true).body()
		assert_almost_eq(big.y / small.y, PuzzleBoard.BOSS_SCALE, 0.2, "%s の横の広さ" % k)
		assert_gt(big.x, small.x * 1.3, "%s の高さ" % k)

func test_zoomed_grid_scales_every_shape():
	var out: Array = []
	for z in [1.0, 2.0]:
		VoxelGrid.next_zoom = z
		var g := VoxelGrid.new(Vector3i(20, 20, 20))
		VoxelGrid.next_zoom = 1.0
		g.ell(Vector3(9.5, 9.5, 5), Vector3(4, 4, 4), Color.RED)
		g.box(Vector3(9.5, 9.5, 14), Vector3(3, 3, 3), Color.BLUE)
		out.append(g.model())
	assert_eq(out[1].size, Vector3i(40, 40, 40))
	assert_almost_eq(out[1].body().y / out[0].body().y, 2.0, 0.3)
	assert_almost_eq(out[1].body().x / out[0].body().x, 2.0, 0.2)

## 詰めた絵（rects・offs）から描いても、元の輪切りと同じ点になる。
func test_packed_atlas_keeps_every_voxel():
	var m := HeroModel.build("ball_1", "", "step_l")
	var img := m.atlas().get_image()
	var slices := m.slices()
	for z in m.non_empty():
		var r := m.rects()[z]
		assert_eq(img.get_region(Rect2i(r)).get_data(), slices[z].get_region(Rect2i(Vector2i(m.offs()[z]), Vector2i(r.size))).get_data(), "%d 枚目" % z)

func test_shadow_is_dark_and_has_red_eyes():
	var m := PuzzleBoard.enemy_model("shadow")
	var red := 0
	var bright := 0
	for img in m.slices():
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a > 0.0:
					if c.r > 0.9 and c.g < 0.6:
						red += 1
					elif c.get_luminance() > 0.62:
						bright += 1
	assert_gt(red, 3, "赤い目")
	assert_eq(bright, 0, "明るい所はない")

## 1マス歩く間に、左足・右足を1回ずつ出す4コマ。
func test_hero_walks_in_four_frames():
	_setup(["000"], ["@.G"])
	board.try_action("move", 1)
	var seen: Array = []
	for i in 4:
		board._place_actors(0.05 + i * 0.25)
		for pose in HeroModel.WALK:
			if board._hero._model == board._hero_model(pose):
				seen.append(pose)
	assert_eq(seen, HeroModel.WALK)

## 射手は、次のターンに撃つときだけ弓を引いて待つ（頭の上の丸と同じ合図を姿でも見せる）。
func test_archer_draws_the_bow_on_the_turn_before_it_fires():
	_setup(["0000", "0000"], ["@..G", "...."], [{"type": "archer", "cell": [3, 1], "dir": "N", "period": 3, "phase": 0}])
	var poses: Array = []
	for i in 6:
		assert_eq(board.enemy_pose(0) == "wind", board.state.archer_fires_next(0), "%d ターン目" % i)
		poses.append(board.enemy_pose(0))
		board.state.act("move", 1 if i % 2 == 0 else 3, -1)
	assert_has(poses, "wind")
	assert_has(poses, "")

func test_archer_shoots_and_follows_through():
	_setup(["0000", "0000"], ["@..G", "...."], [{"type": "archer", "cell": [3, 1], "dir": "S", "period": 1, "phase": 0}])
	board.try_action("move", 1)
	board._anim_t = 1.0
	assert_eq(board.enemy_pose(0), "hit")
	board._shoot_t[0] = 0.05
	assert_eq(board.enemy_pose(0), "follow")

func test_stunned_boss_shows_pain():
	_setup(["0000", "0000"], ["@..G", "...."], [{"type": "boar", "cell": [3, 1], "dir": "W", "boss": true, "hp": 3}])
	assert_eq(board.enemy_pose(0), "")
	board.state.enemies[0]["stun"] = 2
	assert_eq(board.enemy_pose(0), "hurt")

## 模型の台は動きのために広く空けてあるので、クリックする所は色のある所だけで決める。
func test_click_area_fits_the_body():
	_setup(["0000", "0000"], ["@..G", "...."], [{"type": "wolf", "cell": [3, 1]}])
	for s: StackSprite in [board._hero, board._enemy_sprites[0]]:
		var b := board._body(s)
		assert_between(b.x, 8.0, 24.0, "高さ")
		assert_between(b.y, 5.0, 11.0, "半径")
