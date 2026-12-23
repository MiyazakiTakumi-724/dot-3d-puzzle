extends GutTest
## 広い面を陸に合わせて大きく見せる（2026-11-29、#145 大事なものをより大きく）

func _stage(heights: Array) -> StageData:
	var objs: Array = []
	for r in heights:
		objs.append(".".repeat(r.length()))
	return StageData.from_dict({"heights": heights, "objects": objs, "entities": [], "objectives": ["goal"]})

func test_land_rect_skips_the_outside():
	var s := _stage(["......", ".00...", ".000..", "......"])
	assert_eq(ViewFit.land_rect(s), Rect2i(1, 1, 3, 2))

## 11×11 でも陸が小さければ大きく見る
func test_small_land_in_big_square():
	var rows: Array = []
	for y in 11:
		rows.append("...00000..." if y >= 3 and y < 9 else "...........")
	var s := _stage(rows)
	assert_eq(ViewFit.land_rect(s).size, Vector2i(5, 6))
	assert_gt(ViewFit.far_zoom(s), 0.95, "陸が小さければ、正方形が広くても大きく見せる")

func test_height_range():
	var s := _stage(["0123", "0000"])
	assert_eq(ViewFit.height_range(s), 3)
	assert_almost_eq(ViewFit.mid_height(s), 1.5, 0.001)

# ---- 2026-12-24 箱庭を画面いっぱいに見せる（回した形で測る） ----

## どの面も、はじめの向きと、そこから90°ずつ回した向きで、上下の文字のあいだに陸が収まる
func test_every_stage_fits_between_the_texts():
	for id in Regions.all_ids():
		var s := StageData.load_file("res://stages/%s.json" % id)
		var z := ViewFit.far_zoom(s)
		assert_between(z, ViewFit.MIN_ZOOM, ViewFit.MAX_ZOOM, id)
		if z <= ViewFit.MIN_ZOOM:
			continue
		for k in 4:
			var r := ViewFit.screen_rect(s, -PI / 8 + k * PI / 2)
			assert_lte(r.size.x * z, ViewFit.AREA.x + 0.01, id)
			assert_lte(r.size.y * z, ViewFit.AREA.y + 0.01, id)

func test_screen_rect_of_one_cell():
	var s := _stage(["0"])
	var r := ViewFit.screen_rect(s, 0.0)
	assert_almost_eq(r.size.x, 16.0, 0.01)
	assert_almost_eq(r.size.y, 16.0 + ViewFit.HEAD, 0.01)
	assert_almost_eq(r.get_center().x, 0.0, 0.01, "陸の真ん中から測る")
