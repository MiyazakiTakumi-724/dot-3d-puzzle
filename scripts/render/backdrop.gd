class_name Backdrop
extends CanvasLayer
## 箱庭の後ろの景色（2026-12-24、パズルで足した）。前は全部の面が同じ暗い空だったので、地方ごとに空の色・月・遠くの島・雲を変える。
## 箱庭と文字が見やすいよう、空は暗めのまま、箱庭のまわりだけほんのり明るくする。

const SHADER := preload("res://scripts/render/backdrop.gdshader")
## 地方ごとの色：top・mid・low（空の上・真ん中・下）、glow（箱庭の後ろの光）、cloud_col（下の雲）と、それぞれの強さ
const THEMES := {
	"grass": {"top": Color("16264a"), "mid": Color("2c5a78"), "low": Color("16324a"), "glow": Color("5f9fa8"), "cloud_col": Color("6fa6b4"),
		"glow_power": 0.42, "cloud_power": 0.7, "stars": 0.5, "moon": 0.0, "islands": 1.0, "place": 0.0},
	"hill": {"top": Color("2a2350"), "mid": Color("8a4a5c"), "low": Color("3a2540"), "glow": Color("d08a62"), "cloud_col": Color("b87a72"),
		"glow_power": 0.4, "cloud_power": 0.65, "stars": 0.35, "moon": 0.0, "islands": 1.0, "place": 20.0},
	"mountain": {"top": Color("1c2a5a"), "mid": Color("5578a8"), "low": Color("263a66"), "glow": Color("8fb0d0"), "cloud_col": Color("a8c0dc"),
		"glow_power": 0.35, "cloud_power": 0.8, "stars": 0.4, "moon": 0.0, "islands": 1.0, "place": 27.0},
	"castle": {"top": Color("16183a"), "mid": Color("40466e"), "low": Color("22243f"), "glow": Color("7a7fa8"), "cloud_col": Color("7076a0"),
		"glow_power": 0.4, "cloud_power": 0.6, "stars": 0.6, "moon": 1.0, "islands": 1.0, "place": 33.0},
	"mist": {"top": Color("1c2c3a"), "mid": Color("40606a"), "low": Color("22383f"), "glow": Color("7fa6a8"), "cloud_col": Color("8fb0b2"),
		"glow_power": 0.35, "cloud_power": 0.75, "stars": 0.0, "moon": 0.0, "islands": 0.8, "place": 40.0},
	"lava": {"top": Color("1a1020"), "mid": Color("4a1c26"), "low": Color("6a2418"), "glow": Color("9a4028"), "cloud_col": Color("d0602c"),
		"glow_power": 0.4, "cloud_power": 0.55, "stars": 0.0, "moon": 0.0, "islands": 1.0, "place": 60.0},
	"tower": {"top": Color("120e2c"), "mid": Color("3a2c66"), "low": Color("1a1538"), "glow": Color("6a5aa8"), "cloud_col": Color("5a4c92"),
		"glow_power": 0.4, "cloud_power": 0.6, "stars": 1.0, "moon": 1.0, "islands": 1.0, "place": 80.0},
}

var camera: StackCamera
var _mat: ShaderMaterial
var _time := 0.0

func _init() -> void:
	layer = -10
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE  # クリックやドラッグを横取りしない
	rect.size = Vector2(320, 180)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	rect.material = _mat
	add_child(rect)
	set_theme("grass")

static func config(t: String) -> Dictionary:
	return THEMES.get(t, THEMES["grass"])

func set_theme(t: String) -> void:
	var c := config(t)
	for k in c:
		_mat.set_shader_parameter(k, c[k])
	RenderingServer.set_default_clear_color(c["low"])

func _process(delta: float) -> void:
	_time += delta
	_mat.set_shader_parameter("time", _time)
	if camera != null:
		_mat.set_shader_parameter("angle", camera.angle)
