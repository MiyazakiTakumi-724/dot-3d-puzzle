class_name ToolIcons
extends RefCounted
## 作る画面の道具のアイコン（2026-11-27 の4回目の直し。ユーザーの指示）。
## 道具の模型を小さな画面（SubViewport）で1回だけ写し、使っている所だけ切り出して画像にする。作った画像は使い回す。

## アイコンの大きさ（本当の画面のpx。ゲームの座標では SIZE / 2）
const SIZE := 28
static var _cache := {}
static var _making := false

## 作ってあるアイコン（なければ null）。
static func icon(id: String) -> Texture2D:
	return _cache.get(id)

## 道具の模型（なければ null。消すは絵で描く）。
static func model_for(id: String) -> VoxelModel:
	match id:
		"ground":
			return PuzzleProps.tile("ground")
		"void":
			return PuzzleProps.tile("hole")
		"tree":
			return Terrain.tree_model(0)
		"rock":
			return Terrain.rock_model(1)
		"hero":
			return HeroModel.build("", "", "")
		"ball":
			return HeroModel.ball_model(PuzzleBoard.HERO_BALL)
	return PuzzleMenus.codex_model(id)

## 模型を大きく描くもの（敵は遊ぶ画面でも大きく描く）
static func _scale_for(id: String) -> float:
	return PuzzleBoard.model_scale(id)

## ids のアイコンをまとめて作る（数フレームかかる）。できたら done を呼ぶ。
static func make(host: Node, ids: Array, done: Callable) -> void:
	var todo: Array = []
	for id in ids:
		if not _cache.has(id) and not todo.has(id):
			todo.append(id)
	if todo.is_empty() or _making:
		if not _making:
			done.call()
		return
	_making = true
	var views := {}
	for id in todo:
		if id == "erase":
			_cache[id] = _erase_icon()
			continue
		var m := model_for(id)
		if m == null:
			continue
		views[id] = _view(host, m, _scale_for(id))
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	for id in views:
		var vp: SubViewport = views[id]
		_cache[id] = ImageTexture.create_from_image(_fit(vp.get_texture().get_image()))
		vp.queue_free()
	_making = false
	done.call()

## 模型を1つ写す小さな画面。
static func _view(host: Node, m: VoxelModel, scale: float) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = Vector2i(72, 72)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	host.add_child(vp)
	var cam := StackCamera.new()
	cam.key_turn = false
	cam.angle = -PI / 8
	vp.add_child(cam)
	var holder := Node2D.new()
	holder.scale = Vector2.ONE * StackCamera.PIXEL_SCALE
	# 模型の足元（ゲームの座標の 160, 90）を、小さな画面の (36, 56) に置く
	holder.position = Vector2(36, 56) - StackCamera.SCREEN_CENTER * StackCamera.PIXEL_SCALE
	vp.add_child(holder)
	var s := StackSprite.new()
	s.camera = cam
	s.voxel_scale = scale
	s.set_model(m)
	s.outline_color = PuzzleBoard.OUTLINE
	s.always_redraw = true
	holder.add_child(s)
	return vp

## 描いてある所だけ切り出し、SIZE×SIZE に収める（大きければ縮める）。
static func _fit(img: Image) -> Image:
	var used := img.get_used_rect()
	var out := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	out.fill(Color(0, 0, 0, 0))
	if used.size.x <= 0 or used.size.y <= 0:
		return out
	var part := img.get_region(used)
	var k := maxf(1.0, maxf(float(used.size.x), float(used.size.y)) / SIZE)
	if k > 1.0:
		part.resize(maxi(1, int(used.size.x / k)), maxi(1, int(used.size.y / k)), Image.INTERPOLATE_NEAREST)
	var at := Vector2i((SIZE - part.get_width()) / 2, SIZE - part.get_height() - maxi(0, (SIZE - part.get_height()) / 2 - 1))
	out.blit_rect(part, Rect2i(Vector2i.ZERO, part.get_size()), at)
	return out

## 消す：赤い ×（暗いふち）。
static func _erase_icon() -> Texture2D:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for pass_i in 2:
		var col := PuzzleBoard.OUTLINE if pass_i == 0 else Color("ff6a5a")
		var r := 3 if pass_i == 0 else 2
		for t in range(6, SIZE - 6):
			for dx in range(-r + 1, r):
				for p in [Vector2i(t + dx, t), Vector2i(SIZE - 1 - t + dx, t)]:
					if p.x >= 0 and p.x < SIZE:
						img.set_pixelv(p, col)
	return ImageTexture.create_from_image(img)
