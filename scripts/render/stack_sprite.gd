class_name StackSprite
extends Node2D
## 輪切り画像を1枚ずつ上にずらして重ね、カメラの向きに合わせて回して描く。

const LEVEL_PX := 8  # 1段 = 輪切り8枚 = 画面で8px

var camera: StackCamera
var world_pos: Vector2 = Vector2.ZERO
var base_height: int = 0
var lift_px: float = 0.0  ## 段とは別に浮かせる量（落下中の鉄球など）
var draw_bias: int = 0  ## 同じ奥行きのとき、大きい方を後に描く
var turn := 0.0  ## 模型の向き（ワールドでの回転、ラジアン）。模型の前（+y）を向けたい方へ回すのに使う
var stretch := 1.0  ## 輪切りの間の詰め方（着地で縮む・飛び上がりで伸びる）
var draw_offset := Vector2.ZERO  ## 画面のずれ（歩きの揺れ・押し出しなど）
## true なら立っているマスの中心で奥行きを決める（動くもの用）。
## マスの奥側に立っても、足元の床より後に描かれるようにするため。
var sort_by_cell := false
## sort_by_cell のとき、これがあれば足元の円（半径 sort_radius）がかかるマスのうち、
## 同じ高さのマスの一番手前で奥行きを決める（sort_depth）。マスの手前のふちに立っても、
## 手前のマスの地面が上にかぶらないようにするため。
var sort_map: HeightMap
var sort_radius := 5.0
var _layers: Array[ImageTexture] = []
## 輪切りをまとめた1枚（VoxelModel.atlas）と、1枚の大きさ・枚数。あれば _layers の代わりに使う（描く回数が減る。2026-11-27 パズルで足した）
var _atlas: Texture2D
var _slice := Vector2.ZERO
var _count := 0
## 切り取って詰めた絵（VoxelGrid の模型）の、輪切りごとの場所とずれ（2026-12-24）。空なら _slice の大きさで縦に並んでいる
var _rects: Array[Rect2] = []
var _offs: Array[Vector2] = []
## 模型の、色のある所の高さと横の広さ（ゲームの座標のpx に直す前のボクセル）。クリックする所を決めるのに使う（body_px）
var _body := Vector2.ZERO
var _model: VoxelModel
## 輪切り1枚（ボクセル1つ）の大きさ（ゲームの座標のpx）。細かく描く物（主人公）は 1 / StackCamera.PIXEL_SCALE にして、
## ボクセル1つを本当の画面の1pxで描く。
var voxel_scale := 1.0
## a が0より大きければ、形のまわりにこの色のふち（本当の画面の1px）を描く
var outline_color := Color(0, 0, 0, 0)
## 輪切りの間の高さ（ゲームの座標のpx）。負なら voxel_scale と同じ（ボクセルが立方体）。
## 地形は横を細かく（voxel_scale 0.5）、輪切りの間はゲームの座標の1pxにして、描く枚数を増やさない
var layer_px := -1.0
## true の間は描かない。visible は画面外かどうかで毎フレーム書き換えるので、隠したいときはこちらを使う。
var force_hidden := false
## true なら毎フレーム描き直す（向きが変わるプレイヤーや敵など）。
## false のものは、カメラの角度が変わったときだけ描き直す（地形など。動かすだけなら描き直さなくてよい）。
var always_redraw := false
var _drawn_angle := NAN
## 0より大きければ、足元（lift_px の分だけ下の地面）に、この半径の影を描く
var shadow_radius := 0.0
## 地面の柱の上の面のふちに引く明るい線（隣が低い辺。1＝北、2＝東、4＝南、8＝西）と、上の面の輪切りの番号・色
var rim_sides := 0
var rim_layer := 0
var rim_color := Color.WHITE
## 地面の柱の上の面に落ちる影（2026-11-26）。shade_layer に、material（ShadowMap.material）で影を描く
var shade_on := false
var shade_cell := Vector2i.ZERO
var shade_height := 0
var shade_layer := 0
## 上の面に立てる草の葉（2026-11-26 の4回目の直し。Terrain.add_tufts が作る線の形）。
## 頂点はマスの中心からのワールドのずれ、UV は画面でのずれ。shadow.gdshader がカメラの角度で回して立て、先を風でゆらす
var tuft_mesh: ArrayMesh

## 画面（320×180）から、これだけ外にはみ出したものは描かない。広いエリアで描画を軽くするため。
## 輪切りを回すと、マスより少し大きく見えるので、その分の余裕。
const VISIBLE_MARGIN := 24.0

## 奥行き1pxあたりの z_index（-2〜7 の bias 幅10が隣の段に食み出さない間隔）。
const Z_PER_PX := 10

## 足元の円がかかるマスのうち、高さが h と同じで壁でないマス（と自分のマス）の、一番手前の中心の奥行き。
## 高いマスや壁は、手前にあればキャラを隠すのが正しいので数えない。低いマスは上の面がキャラにかからないので
## 数えなくてよく、数えると崖の上の鉄球が下に立つプレイヤーより後に描かれてしまう。
static func sort_depth(cam: StackCamera, map: HeightMap, pos: Vector2, h: int, radius: float) -> float:
	var own := HeightMap.world_to_cell(pos)
	var best := cam.depth_key(HeightMap.cell_center(own))
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var c := HeightMap.world_to_cell(pos + corner * radius)
		if c == own or not map.in_bounds(c) or map.is_wall(c) or map.get_height(c) != h:
			continue
		best = maxf(best, cam.depth_key(HeightMap.cell_center(c)))
	return best

## 奥行きを決めるのに使う地図。動くもの（プレイヤー・敵・鉄球）は自分の地図を返すよう上書きする。
func _sort_map() -> HeightMap:
	return sort_map

func set_model(m: VoxelModel) -> void:
	if m == _model:
		return  # 毎フレーム姿を決めなおすので、同じなら何もしない
	_model = m
	_atlas = m.atlas()
	_slice = Vector2(m.size.x, m.size.y)
	_count = m.size.z
	_rects = m.rects()
	_offs = m.offs()
	_body = m.body()
	_layers = []
	queue_redraw()

## 白く光らせる強さ（0〜1。当たったとき）。flash.gdshader で本当に白へ寄せる（2026-11-29、アクションゲームと同じものをパズルにも足した）。
const FLASH_SHADER := preload("res://scripts/render/flash.gdshader")
var white_flash := 0.0:
	set(v):
		if v == white_flash:
			return
		white_flash = v
		if v > 0.0 and material == null:
			var m := ShaderMaterial.new()
			m.shader = FLASH_SHADER
			material = m
		if material is ShaderMaterial and (material as ShaderMaterial).shader == FLASH_SHADER:
			(material as ShaderMaterial).set_shader_parameter("flash", v)

## 当たったときに、見た目だけ横に震える（2026-11-29、アクションゲームと同じ。#047）。seconds は本当の時間。
const JOLT_PX := 1.5
var _jolt_t := 0.0
var _jolt_len := 0.0
var _jolt_amp := 0.0

func hit_shake(seconds: float, power := 1.0) -> void:
	_jolt_len = seconds + 0.05
	_jolt_t = _jolt_len
	_jolt_amp = JOLT_PX * power

func jolt() -> Vector2:
	if _jolt_t <= 0.0 or _jolt_len <= 0.0:
		return Vector2.ZERO
	var side := 1.0 if int(_jolt_t * 50.0) % 2 == 0 else -1.0
	return Vector2(side * _jolt_amp * _jolt_t / _jolt_len, 0.0)

## 体の高さと横の広さ（ゲームの座標のpx）。
func body_px() -> Vector2:
	return Vector2(_body.x * layer_step(), _body.y * voxel_scale)

## 輪切りの枚数。
func layer_count() -> int:
	return _count if _atlas != null else _layers.size()

## 別の StackSprite と同じ輪切りを使う（浮き足場の下に線で見せるときなど）。
func copy_layers(other: StackSprite) -> void:
	_model = other._model
	_atlas = other._atlas
	_slice = other._slice
	_count = other._count
	_rects = other._rects
	_offs = other._offs
	_body = other._body
	_layers = other._layers

## i 枚目の輪切りを、いまの変形で真ん中に描く。
func _draw_slice(i: int, col := Color.WHITE) -> void:
	if not _rects.is_empty():
		if _rects[i].size.x > 0.0:
			draw_texture_rect_region(_atlas, Rect2(_offs[i] - _slice * 0.5, _rects[i].size), _rects[i], col)
	elif _atlas != null:
		draw_texture_rect_region(_atlas, Rect2(-_slice * 0.5, _slice), Rect2(0, i * (_slice.y + 1.0), _slice.x, _slice.y), col)
	else:
		var t := _layers[i]
		draw_texture(t, -t.get_size() * 0.5, col)

func _process(_delta: float) -> void:
	if _jolt_t > 0.0:
		_jolt_t = maxf(0.0, _jolt_t - _delta)
	refresh()

## 画面上の位置と描く順番を今の状態に合わせる。
func refresh() -> void:
	if camera == null:
		return
	position = camera.world_to_screen(world_pos, base_height * LEVEL_PX + lift_px) + jolt()
	var was_visible := visible
	visible = not force_hidden and _on_screen()
	if not visible:
		return
	var depth := camera.depth_key(world_pos)
	var bias := draw_bias
	if sort_by_cell:
		var own := HeightMap.world_to_cell(world_pos)
		var own_depth := camera.depth_key(HeightMap.cell_center(own))
		var m := _sort_map()
		# bias == 1 は浮き足場の下に入っている状態。足場の外の手前マスへ奥行きを飛ばすと足場の上に抜けてしまうので own_depth に保つ。
		if m != null and bias != 1:
			depth = sort_depth(camera, m, world_pos, base_height, sort_radius)
		else:
			depth = own_depth
		if depth > own_depth + 0.01 and bias <= 3:
			bias = 0
	z_index = clampi(roundi(depth) * Z_PER_PX + bias, -4000, 4000)
	if needs_redraw() or not was_visible:
		queue_redraw()

## 一番下の輪切り（position）から一番上（輪切りの枚数だけ上）までのどこかが、画面に入っているか。
## 描く範囲を広げる倍率（パズルの「全体を見る」で親を縮めたとき。2026-11-27 パズルで足した）
static var view_extent := 1.0

func _on_screen() -> bool:
	var m := VISIBLE_MARGIN
	if view_extent != 1.0:
		var e := view_extent
		return position.x > 160.0 - 160.0 * e - m and position.x < 160.0 + 160.0 * e + m \
			and position.y + m > 90.0 - 90.0 * e and position.y - layer_count() * layer_step() - m < 90.0 + 90.0 * e
	return position.x > -m and position.x < 320.0 + m \
		and position.y + m > 0.0 and position.y - layer_count() * layer_step() - m < 180.0

## 足元の影。横長の楕円（ドット絵らしく、少ない色の半透明の黒）。
## 2026-11-26：日の向き（ShadowMap.SUN）の逆へのびる、青みのある長い影も重ねる（地面の木や崖の影と同じ向き）。
func _draw_shadow() -> void:
	if shadow_radius <= 0.0:
		return
	var dir := (-ShadowMap.SUN).normalized().rotated(-camera.angle)
	var cast := ShadowMap.SHADE_COLOR
	draw_set_transform(Vector2(0, lift_px) + dir * shadow_radius * 0.8, dir.angle(), Vector2(1.6, 0.7))
	draw_circle(Vector2.ZERO, shadow_radius, Color(cast.r, cast.g, cast.b, 0.3), true, -1.0, false)
	draw_set_transform(Vector2(0, lift_px), 0.0, Vector2(1.0, 0.6))
	draw_circle(Vector2.ZERO, shadow_radius, Color(0, 0, 0, 0.3), true, -1.0, false)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func needs_redraw() -> bool:
	return always_redraw or camera == null or camera.angle != _drawn_angle

func _draw() -> void:
	if camera == null:
		return
	_drawn_angle = camera.angle
	_draw_shadow()
	if shade_on:
		# 地面の柱：上の面までの輪切り → 上の面の模様と影 → ふちの線 → 上の面の上に立つもの（花）→ 草の葉
		_draw_layers(turn - camera.angle, 0, mini(shade_layer + 1, layer_count()))
		_draw_shade()
		_draw_rim()
		_draw_layers(turn - camera.angle, shade_layer + 1, layer_count())
		_draw_tufts()
	else:
		_draw_stack(turn - camera.angle, 0, stretch, draw_offset)
		_draw_rim()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## from 枚目から to 枚目の手前までの輪切りを描く（ふちなし、詰めない）。
func _draw_layers(rot: float, from: int, to: int) -> void:
	var s := Vector2.ONE * (voxel_scale * (1.03 if shade_on else 1.0))
	for i in range(from, to):
		draw_set_transform(_layer_pos(i, 0, 1.0), rot, s)
		_draw_slice(i)

## 草の葉を線で描く（本当の画面の1pxの線）。根もとはワールドに付いて回り、葉は画面の上へ立つ（shadow.gdshader の頂点）。
func _draw_tufts() -> void:
	if tuft_mesh == null:
		return
	if material is ShaderMaterial:
		(material as ShaderMaterial).set_shader_parameter("cam_angle", camera.angle)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_mesh(tuft_mesh, null)

## 輪切りを下から重ねて描く。rot は画面の上での回転、skip は描かない下の輪切りの数（その分だけ下げて描く）。
## squash は輪切りの間の詰め方（1でそのまま。小さいと縦に縮む）、offset は全体をずらす量（歩くときの上下のゆれなど）。
## outline_color があれば、先に全部の輪切りを上下左右へ本当の画面の1pxずらして描き、ふちにする。
func _draw_stack(rot: float, skip := 0, squash := 1.0, offset := Vector2.ZERO) -> void:
	var s := Vector2.ONE * voxel_scale
	if outline_color.a > 0.0:
		var d := 1.0 / StackCamera.PIXEL_SCALE
		for i in range(skip, layer_count()):
			for off in [Vector2(-d, 0), Vector2(d, 0), Vector2(0, -d), Vector2(0, d)]:
				draw_set_transform(_layer_pos(i, skip, squash) + offset + off, rot, s)
				_draw_slice(i, outline_color)
	for i in range(skip, layer_count()):
		draw_set_transform(_layer_pos(i, skip, squash) + offset, rot, s)
		_draw_slice(i)

## 輪切り1枚ぶんの高さ（ゲームの座標のpx）。
func layer_step() -> float:
	return layer_px if layer_px > 0.0 else voxel_scale

## i 枚目の輪切りを描く位置（本当の画面のpxにそろえる。詰めたときに半端な位置でにじまないように）。
func _layer_pos(i: int, skip: int, squash: float) -> Vector2:
	var y := (skip - i) * layer_step() * squash
	return Vector2(0, roundf(y * StackCamera.PIXEL_SCALE) / StackCamera.PIXEL_SCALE)

## 上の面に落ちる影（地面の柱だけ）。色にマスと高さを入れて、材質のシェーダーが影を決める。
func _draw_shade() -> void:
	if not shade_on:
		return
	draw_set_transform(Vector2(0, -shade_layer), -camera.angle, Vector2.ONE)
	draw_texture_rect(ShadowMap.white(), Rect2(-8.24, -8.24, 16.48, 16.48), false, ShadowMap.cell_code(shade_cell, shade_height))

## 上の面のふちの明るい線（地面の柱だけ）。
func _draw_rim() -> void:
	if rim_sides == 0:
		return
	draw_set_transform(Vector2(0, -rim_layer), -camera.angle, Vector2.ONE)
	var w := 1.0 / StackCamera.PIXEL_SCALE  # 本当の画面の1px
	if rim_sides & 1:
		draw_rect(Rect2(-8.24, -8.24, 16.48, w), rim_color)
	if rim_sides & 2:
		draw_rect(Rect2(8.24 - w, -8.24, w, 16.48), rim_color)
	if rim_sides & 4:
		draw_rect(Rect2(-8.24, 8.24 - w, 16.48, w), rim_color)
	if rim_sides & 8:
		draw_rect(Rect2(-8.24, -8.24, w, 16.48), rim_color)
