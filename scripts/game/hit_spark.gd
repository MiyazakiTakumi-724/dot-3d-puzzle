class_name HitSpark
extends Node2D
## 当たった所に一瞬出る火花（2026-11-29、桜井さんの原則 #130 ヒットマーク）。
## 白い光の筋と輪を、暗いふちを付けて描く（明るい地面でも暗い地面でも見える）。すぐ消えて、キャラを隠さない。
## ヒットストップの間も動くように、本当の時間で進む。画面の文字の層（CanvasLayer）に置く。
## 2026-11-29 アクションゲームから写した（パズルでは箱庭の上に置く）。

const LIFE := 0.18
const RAYS := 7
const DARK := Color(0.08, 0.06, 0.12, 0.85)

var camera: StackCamera
var world_pos := Vector2.ZERO
var height_px := 0.0
var size := 1.0
var color := Color.WHITE
var _t := 0.0
var _angles: Array[float] = []

## pos・h_px の所に、大きさ power（1 でふつう）の火花。倒した一撃は金色にする。
func setup(cam: StackCamera, pos: Vector2, h_px: float, power: float, col := Color.WHITE) -> void:
	camera = cam
	world_pos = pos
	height_px = h_px
	size = power
	color = col
	var seed_rng := RandomNumberGenerator.new()
	seed_rng.seed = hash(pos)
	var start := seed_rng.randf() * TAU
	for i in RAYS:
		_angles.append(start + i * TAU / RAYS + seed_rng.randf_range(-0.25, 0.25))
	_place()

func progress() -> float:
	return clampf(_t / LIFE, 0.0, 1.0)

func _process(delta: float) -> void:
	_t += delta / maxf(Engine.time_scale, 0.01)
	if _t >= LIFE:
		queue_free()
		return
	_place()
	queue_redraw()

func _place() -> void:
	if camera != null:
		position = camera.world_to_screen(world_pos, height_px).round()

func _draw() -> void:
	var k := progress()
	# 光の筋：はじめに一気に伸びて、短くなりながら消える
	var reach := (4.0 + 7.0 * sin(minf(1.0, k * 1.6) * PI * 0.5)) * size
	var inner := reach * (0.25 + 0.6 * k)
	var a := 1.0 - k * k
	for ang in _angles:
		var d := Vector2.from_angle(ang)
		draw_line(d * inner, d * reach, Color(DARK.r, DARK.g, DARK.b, DARK.a * a), 2.0)
	for ang in _angles:
		var d := Vector2.from_angle(ang)
		draw_line(d * inner, d * reach, Color(color.r, color.g, color.b, a), 1.0)
	# 衝撃の輪
	var r := (3.0 + 8.0 * k) * size
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 16, Color(DARK.r, DARK.g, DARK.b, 0.6 * a), 2.0)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 16, Color(color.r, color.g, color.b, 0.8 * a), 1.0)
	# まん中の白い光（はじめの一瞬だけ大きい）
	if k < 0.5:
		draw_circle(Vector2.ZERO, (2.5 - 4.0 * k) * size, Color(1, 1, 1, 1.0 - k * 2.0))
