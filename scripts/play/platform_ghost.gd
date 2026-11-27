class_name PlatformGhost
extends CanvasGroup
## 浮き足場の板の下にあるもの（旗・道具・敵・主人公・鉄球）を、板の上からふちの線だけで見せる（2026-11-27）。
## 元の姿を CanvasGroup にまとめて描き、シェーダーで形のまわりの1pxだけ明るい線にする（中はうっすら）。

const SHADER := """
shader_type canvas_item;
uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform vec4 line_color : source_color = vec4(1.0, 0.95, 0.75, 0.95);
uniform float fill = 0.16;
void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	float a = textureLod(screen_texture, SCREEN_UV, 0.0).a;
	float n = max(max(textureLod(screen_texture, SCREEN_UV + vec2(px.x, 0.0), 0.0).a,
			textureLod(screen_texture, SCREEN_UV - vec2(px.x, 0.0), 0.0).a),
		max(textureLod(screen_texture, SCREEN_UV + vec2(0.0, px.y), 0.0).a,
			textureLod(screen_texture, SCREEN_UV - vec2(0.0, px.y), 0.0).a));
	if (a > 0.1) {
		COLOR = vec4(line_color.rgb, fill);
	} else if (n > 0.1) {
		COLOR = line_color;
	} else {
		COLOR = vec4(0.0);
	}
}
"""
static var _shader: Shader

var source: StackSprite
var board: PuzzleBoard
var _sprite: StackSprite

func _init(src: StackSprite, b: PuzzleBoard) -> void:
	source = src
	board = b
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var m := ShaderMaterial.new()
	m.shader = _shader
	material = m
	fit_margin = 4.0
	_sprite = StackSprite.new()
	_sprite.camera = src.camera
	_sprite.always_redraw = true
	add_child(_sprite)
	visible = false

func _ready() -> void:
	# 自分で refresh すると z_index（奥行き）が入って CanvasGroup の外で描かれてしまうので、sync だけで動かす。
	# _process を持つノードは木に入るときに動き出すので、入った後で止める。
	_sprite.set_process(false)

## 元の姿に合わせる。板の下にいなければ隠す。
func sync() -> void:
	if not is_instance_valid(source):
		visible = false
		return
	var h := source.base_height + source.lift_px / StackSprite.LEVEL_PX
	var on := source.visible and not source.force_hidden and board.under_platform(source.world_pos, h)
	visible = on
	if not on:
		return
	_sprite.world_pos = source.world_pos
	_sprite.base_height = source.base_height
	_sprite.lift_px = source.lift_px
	_sprite.turn = source.turn
	_sprite.voxel_scale = source.voxel_scale
	_sprite.layer_px = source.layer_px
	_sprite._layers = source._layers
	_sprite.refresh()
	# 板より後に描く（板の上に線が見えるように）
	var ph := board.platform_height_at(source.world_pos)
	z_index = clampi(int(board.camera.depth_key(source.world_pos)) * StackSprite.Z_PER_PX + StackSprite.Z_PER_PX - 1, -4000, 4000)
	_sprite.z_index = 0
	_sprite.queue_redraw()
