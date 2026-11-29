class_name DefeatFx
extends StackSprite
## 倒した敵の最後の姿（2026-11-29、桜井さんの原則 #095 ほめてやれ・#056 閃光→爆発→残煙）。
## 敵の姿を写して、白く光りながら突き飛ばされる向きへ少し跳ね、薄れて、土けむりになって消える。
## 本当の敵はもう消えている（当たり判定はない）。ヒットストップの間も動くように、本当の時間で進む。
## 2026-11-29 アクションゲームから写した（パズルでは board.gd の _burst が置く。輪切りは copy_layers で受けとる）。

const LIFE := 0.42
const FLASH := 0.14  ## 白く光っている時間
const SPEED := 70.0  ## 飛ばされる速さ（px/秒。だんだん遅くなる）
const HOP := 7.0  ## 跳ねる高さ（px）

var dir := Vector2.ZERO
var big := false
var _t := 0.0
var _lift0 := 0.0
var _dust_done := false

## 敵 e の姿を写す。away はワールドで飛ばされる向き。big は大きくほめる倒し方（高い所からの一撃・崖落とし）。
func setup_from(e: StackSprite, away: Vector2, face_turn: float, strong := false) -> void:
	camera = e.camera
	copy_layers(e)  # パズルの StackSprite は輪切りを1枚の絵（atlas）で持つ
	voxel_scale = e.voxel_scale
	layer_px = e.layer_px
	outline_color = e.outline_color
	turn = face_turn
	world_pos = e.world_pos
	base_height = e.base_height
	lift_px = e.lift_px
	_lift0 = e.lift_px
	draw_bias = e.draw_bias
	always_redraw = true
	dir = away.normalized() if away.length() > 0.01 else Vector2.ZERO
	big = strong
	refresh()

func progress() -> float:
	return clampf(_t / LIFE, 0.0, 1.0)

func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.01)
	_t += real
	if _t >= LIFE:
		queue_free()
		return
	var k := progress()
	world_pos += dir * SPEED * (1.0 - k) * real * (1.5 if big else 1.0)
	lift_px = _lift0 + sin(k * PI) * HOP * (1.6 if big else 1.0)
	turn += real * (9.0 if big else 5.0)  # くるっと回りながら飛ぶ
	if _t < FLASH:
		white_flash = 1.0 if int(_t * 30.0) % 2 == 0 else 0.7  # 本当に白く（flash.gdshader）
		self_modulate = Color.WHITE
	else:
		white_flash = 0.0
		self_modulate = Color(1.2, 1.2, 1.2, clampf(1.0 - (_t - FLASH) / (LIFE - FLASH), 0.0, 1.0))
	if not _dust_done and k > 0.55:
		_dust_done = true
		var dust := ImpactDust.new()
		dust.setup(camera, world_pos, base_height, 3 if big else 1)
		get_parent().add_child(dust)
	super._process(delta)
