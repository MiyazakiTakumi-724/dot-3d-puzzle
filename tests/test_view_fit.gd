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

## 6×6・7×7 は今と同じ1倍。12×12 の正方形いっぱいの陸は今と同じ半分ほど
func test_zoom_by_land_size():
	assert_eq(ViewFit.zoom_for(Vector2i(6, 6)), 1.0)
	assert_eq(ViewFit.zoom_for(Vector2i(7, 7)), 1.0)
	assert_almost_eq(ViewFit.zoom_for(Vector2i(12, 12)), 0.58, 0.02)
	assert_almost_eq(ViewFit.zoom_for(Vector2i(15, 15)), 0.467, 0.02)
	assert_almost_eq(ViewFit.zoom_for(Vector2i(18, 18)), 0.42, 0.001, "これより小さくはしない")
	assert_almost_eq(ViewFit.zoom_for(Vector2i(9, 5)), 0.78, 0.02, "長い方の辺で決める")

## 11×11 でも陸が小さければ大きく見る
func test_small_land_in_big_square():
	var rows: Array = []
	for y in 11:
		rows.append("...00000..." if y >= 3 and y < 9 else "...........")
	var s := _stage(rows)
	assert_eq(ViewFit.land_rect(s).size, Vector2i(5, 6))
	assert_almost_eq(ViewFit.far_zoom(s), ViewFit.zoom_for(Vector2i(5, 6)), 0.001)

## 高い所がある陸は、そのぶん少し小さく（画面の上へはみ出さないように）
func test_height_makes_it_a_bit_smaller():
	assert_eq(ViewFit.zoom_for(Vector2i(6, 6), 3), 1.0, "1面（6×6、高さ0〜3）は1倍のまま")
	assert_almost_eq(ViewFit.zoom_for(Vector2i(7, 8), 3), 0.8, 0.01)
	var s := _stage(["0123", "0000"])
	assert_eq(ViewFit.height_range(s), 3)
	assert_almost_eq(ViewFit.mid_height(s), 1.5, 0.001)
