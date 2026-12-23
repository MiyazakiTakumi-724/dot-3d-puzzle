extends SceneTree
## 模型の一覧を1枚の絵に並べる（確認用、2026-12-23）。ゲームと同じ描き方（輪切りを重ねて回す・ふち）で、行ごとに向きや姿を並べる。
## 使い方：xvfb-run -a godot --path . --rendering-driver opengl3 -s tools/model_sheet.gd -- --set=enemies --out=/tmp/a.png --zoom=3 --only=goblin
## set：enemies（パズルの敵とぬし）・hero・terrain・props。enemies と hero は姿を横に、ほかは一覧で並べる。

const CELL_PAD := 6

class Pic extends Node2D:
	var items: Array = []  # [模型, 位置（足元）, 向き, 大きさ, ふちの色, 輪切りの間（px）]
	func _slice(m: VoxelModel, i: int, mod := Color.WHITE) -> void:
		var sl := Vector2(m.size.x, m.size.y)
		var tex := m.atlas()
		if not m.rects().is_empty():
			draw_texture_rect_region(tex, Rect2(m.offs()[i] - sl * 0.5, m.rects()[i].size), m.rects()[i], mod)
		else:
			draw_texture_rect_region(tex, Rect2(-sl * 0.5, sl), Rect2(0, i * (sl.y + 1), sl.x, sl.y), mod)
	func _draw() -> void:
		for it in items:
			var m: VoxelModel = it[0]
			if m == null:
				continue
			var s: float = it[3]
			var offs: Array = [Vector2.ZERO]
			if it[4].a > 0.0:
				offs = [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2.ZERO]
			for k in offs.size():
				for i in m.non_empty():
					if offs[k] == Vector2.ZERO:
						continue
					draw_set_transform(it[1] + offs[k] + Vector2(0, -roundf(i * it[5])), it[2], Vector2.ONE * s)
					_slice(m, i, it[4])
			for i in m.non_empty():
				draw_set_transform(it[1] + Vector2(0, -roundf(i * it[5])), it[2], Vector2.ONE * s)
				_slice(m, i)

func _initialize() -> void:
	var opt := {"set": "enemies", "out": "/tmp/sheet.png", "zoom": "3", "only": "", "angles": "0.5,-0.9", "cols": "8", "tight": "1.6"}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2:
			opt[kv[0]] = kv[1]
	var rows: Array = load("res://tools/model_sheet_sets.gd").rows(opt["set"], opt["only"], opt)
	var pic := Pic.new()
	var y := 4.0
	var width := 0.0
	for row in rows:  # row = [[模型, 向き, 大きさ, ふち, 輪切りの間（なければ大きさと同じ）], ...]
		var h := 0.0
		var x := 4.0
		for it in row:
			var m: VoxelModel = it[0]
			var ne := m.non_empty()
			var r: float = Vector2(m.size.x, m.size.y).length() * 0.5 * it[2]
			var top: float = (ne[-1] if not ne.is_empty() else 0) * (it[4] if it.size() > 4 else it[2]) + r * 0.75
			h = maxf(h, top + r * 0.75)
			x += maxf(r * float(opt["tight"]), 12.0) + CELL_PAD
		var x2 := 4.0
		for it in row:
			var m: VoxelModel = it[0]
			var w := maxf(Vector2(m.size.x, m.size.y).length() * 0.5 * it[2] * float(opt["tight"]), 12.0) + CELL_PAD
			pic.items.append([m, Vector2(roundf(x2 + w * 0.5), roundf(y + h - Vector2(m.size.x, m.size.y).length() * 0.36 * it[2])), it[1], it[2], it[3], it[4] if it.size() > 4 else it[2]])
			x2 += w
		width = maxf(width, x)
		y += h + 2.0
	var vp := SubViewport.new()
	vp.size = Vector2i(ceili(width) + 4, ceili(y) + 4)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	var bg := ColorRect.new()
	bg.color = Color("4f8a3f")
	bg.size = vp.size
	vp.add_child(bg)
	vp.add_child(pic)
	root.add_child(vp)
	for i in 4:
		await process_frame
	var img := vp.get_texture().get_image()
	var z := int(opt["zoom"])
	img.resize(img.get_width() * z, img.get_height() * z, Image.INTERPOLATE_NEAREST)
	img.save_png(opt["out"])
	print("sheet ", img.get_size(), " ", opt["out"])
	quit()
