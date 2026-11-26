class_name PuzzleHud
extends CanvasLayer
## 遊んでいる間の画面の文字：ステージの名前・目標・ターン数・持ち物・操作、クリアとやられたときの窓。
## 画面の中央の窓（2026-11-27）：ポイント（Z でいつでも。新しいギミックが出たステージでは初めに出す）と、
## ヒント（同じステージで2回続けて失敗したときだけ、ヒントのボタンが出る）。

signal next_pressed
signal retry_pressed
signal undo_pressed
signal menu_pressed
signal hint_pressed

const PANEL_BG := Color(0.07, 0.08, 0.13, 0.92)
const PANEL_EDGE := Color(0.55, 0.6, 0.75)
const GOLD := Color("ffd23f")
const DIM := Color(0.75, 0.78, 0.85)

var _title: Label
var _goal: Label
var _turns: Label
var _best: Label
var _items: Label
var _info_box: PanelContainer
var _info_title: Label
var _info_text: Label
var _info_foot: Label
var _info_kind := ""  # "points" か "hint"
var _points := ""
var _hint_text := ""
var _hint_ready := false
var _hint_button: Button
var _help: Label
var _panel: PanelContainer
var _panel_title: Label
var _panel_stars: Label
var _panel_text: Label
var _panel_buttons: HBoxContainer
var _panel_t := 0.0

func _ready() -> void:
	layer = 2
	var root := Control.new()
	root.size = Vector2(320, 180)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_title = _label(root, Vector2(6, 4), true)
	_goal = _label(root, Vector2(6, 19))
	_items = _label(root, Vector2(214, 31))
	_items.size = Vector2(100, 12)
	_items.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_items.modulate = GOLD
	_turns = _label(root, Vector2(214, 4), true)
	_turns.size = Vector2(100, 14)
	_turns.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_best = _label(root, Vector2(214, 19))
	_best.size = Vector2(100, 12)
	_best.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_best.modulate = DIM
	_hint_button = Button.new()
	_hint_button.text = "ヒント（H）"
	UiText.style_button(_hint_button)
	_hint_button.focus_mode = Control.FOCUS_NONE
	_hint_button.position = Vector2(6, 33)
	_hint_button.visible = false
	_hint_button.pressed.connect(func(): Sfx.play("ui_click"); hint_pressed.emit())
	root.add_child(_hint_button)
	_help = _label(root, Vector2(4, 141))
	_help.size = Vector2(312, 38)
	_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_help.modulate = DIM
	_build_info(root)
	_build_panel(root)

func _label(parent: Control, pos: Vector2, large := false) -> Label:
	var l := UiText.label(large)
	l.position = pos
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

## 画面の中央の窓（ポイント・ヒント）。
func _build_info(root: Control) -> void:
	_info_box = PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.06, 0.07, 0.12, 0.93)
	box.border_color = Color(0.95, 0.82, 0.45)
	box.set_border_width_all(1)
	box.set_content_margin_all(7)
	_info_box.add_theme_stylebox_override("panel", box)
	_info_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_info_box.add_child(v)
	_info_title = UiText.label(true)
	_info_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info_title.modulate = GOLD
	v.add_child(_info_title)
	_info_text = UiText.label()
	_info_text.custom_minimum_size = Vector2(230, 0)
	_info_text.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_info_text.modulate = Color(1, 0.97, 0.9)
	v.add_child(_info_text)
	_info_foot = UiText.label()
	_info_foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info_foot.modulate = DIM
	v.add_child(_info_foot)
	_info_box.visible = false
	root.add_child(_info_box)

func _build_panel(root: Control) -> void:
	_panel = PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = PANEL_BG
	box.border_color = PANEL_EDGE
	box.set_border_width_all(1)
	box.set_content_margin_all(8)
	_panel.add_theme_stylebox_override("panel", box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_panel.add_child(v)
	_panel_title = UiText.label(true)
	_panel_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_panel_title)
	_panel_stars = UiText.label(true)
	_panel_stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel_stars.modulate = GOLD
	v.add_child(_panel_stars)
	_panel_text = UiText.label()
	_panel_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_panel_text)
	_panel_buttons = HBoxContainer.new()
	_panel_buttons.add_theme_constant_override("separation", 4)
	_panel_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(_panel_buttons)
	_panel.visible = false
	root.add_child(_panel)

## ステージのはじめ。show_points なら、ポイントの窓を出す（新しいものが出るステージ）。
func show_stage(number: int, s: StageData, show_points: bool) -> void:
	_title.text = "ステージ %d　%s" % [number, s.name]
	_points = s.points
	_hint_text = s.hint
	set_hint_ready(false)
	_help.text = help_text(s)
	hide_panel()
	hide_info()
	if show_points and _points != "":
		show_info("points")

## 操作の説明（3行）。そのステージで使う操作だけ足す。
static func help_text(s: StageData) -> String:
	var kinds := s.kinds()
	var line1 := "WASD 歩く  Shift 向きだけ  Space 鉄球"
	if kinds.has("platform"):
		line1 += "  C 降りる"
	if kinds.has("ladder"):
		line1 += "  F はしご"
	return line1 + "\nクリック 鉄球・歩く  ダブルクリック 敵の動き  Tab 全員\n右ドラッグ 回す  X 1手戻す  R やり直し  Z ポイント"

## ヒントを出せるようにする（2回続けて失敗したとき）。ヒントのないステージでは出さない。
func set_hint_ready(on: bool) -> void:
	_hint_ready = on and _hint_text != ""
	_hint_button.visible = _hint_ready

func hint_ready() -> bool:
	return _hint_ready

## 中央の窓：kind は "points"（ポイント）か "hint"（ヒント）。同じものをもう一度出すと閉じる。
func toggle_info(kind: String) -> void:
	if _info_box.visible and _info_kind == kind:
		hide_info()
	else:
		show_info(kind)

func show_info(kind: String) -> void:
	var text := _points if kind == "points" else _hint_text
	if text == "" or (kind == "hint" and not _hint_ready):
		return
	_info_kind = kind
	_info_title.text = "ポイント" if kind == "points" else "ヒント"
	_info_text.text = text
	_info_foot.text = "Z で閉じる" if kind == "points" else "H で閉じる"
	_info_box.visible = true
	_info_box.reset_size()
	_info_box.size = _info_box.get_combined_minimum_size()
	_info_box.position = ((Vector2(320, 180) - _info_box.size) * 0.5).round()
	Sfx.play("ui_open")

func hide_info() -> void:
	_info_box.visible = false

func info_visible() -> bool:
	return _info_box.visible

func update_state(st: PuzzleState) -> void:
	var goals := PackedStringArray()
	for o in st.stage.objectives:
		if o == "goal":
			goals.append("旗までたどり着く")
		elif o == "defeat":
			goals.append("敵を全員倒す（のこり%d）" % st.alive_count())
	_goal.text = "目標：" + "・".join(goals)
	var left := st.stage.par - st.turn
	_turns.text = "ターン %d / %d" % [st.turn, st.stage.par]
	_turns.modulate = Color(1, 0.45, 0.4) if left <= 2 else Color.WHITE
	_best.text = "のこり %d" % maxi(0, left)
	var items := PackedStringArray()
	if not st.has_ball:
		items.append("鉄球は地面")
	if st.ladders_held > 0:
		items.append("はしご ×%d（F で掛ける）" % st.ladders_held)
	_items.text = "　".join(items)

func show_clear(turns: int, s: StageData, stars: int, new_record: bool, has_next: bool) -> void:
	_panel_title.text = "クリア！"
	_panel_title.modulate = GOLD
	_panel_stars.text = "★".repeat(stars) + "☆".repeat(3 - stars)
	var lines := ["%dターン（目標 %d）" % [turns, s.par]]
	if turns <= s.best:
		lines.append("最短の手数でクリア！")
	else:
		lines.append("最短は %dターン" % s.best)
	if new_record:
		lines.append("記録を更新した")
	_panel_text.text = "\n".join(lines)
	_set_buttons([["次のステージへ（Enter）", next_pressed] if has_next else ["ステージを選ぶ（Enter）", menu_pressed],
		["もう一度（R）", retry_pressed]])
	_open_panel()

func show_fail(reason: String) -> void:
	_panel_title.modulate = Color(1, 0.55, 0.5)
	_panel_stars.text = ""
	match reason:
		"touch":
			_panel_title.text = "やられた…"
			_panel_text.text = "敵にぶつかった"
		"shot":
			_panel_title.text = "やられた…"
			_panel_text.text = "射手の弾に当たった"
		"trapped":
			_panel_title.text = "やられた…"
			_panel_text.text = "閉じた門に挟まれた"
		_:
			_panel_title.text = "ターン切れ"
			_panel_text.text = "目標のターン数を使い切った"
	var buttons := [["1手戻す（X）", undo_pressed], ["やり直す（R）", retry_pressed]]
	if _hint_ready:
		buttons.append(["ヒント（H）", hint_pressed])
	buttons.append(["選ぶ画面（Esc）", menu_pressed])
	_set_buttons(buttons)
	_open_panel()

func hide_panel() -> void:
	_panel.visible = false

func panel_open() -> bool:
	return _panel.visible

func _set_buttons(list: Array) -> void:
	for c in _panel_buttons.get_children():
		c.queue_free()
	for item in list:
		var b := Button.new()
		b.text = item[0]
		UiText.style_button(b)
		b.focus_mode = Control.FOCUS_NONE
		var sig: Signal = item[1]
		b.pressed.connect(func(): Sfx.play("ui_click"); sig.emit())
		_panel_buttons.add_child(b)

func _open_panel() -> void:
	_panel_stars.visible = _panel_stars.text != ""
	_panel.visible = true
	_panel.reset_size()
	_panel_t = 0.0
	_layout_panel()

func _layout_panel() -> void:
	var sz := _panel.get_combined_minimum_size()
	_panel.size = sz
	_panel.position = (Vector2(320, 180) - sz) * 0.5 + Vector2(0, -8)

func _process(delta: float) -> void:
	if _panel.visible:
		_panel_t += delta
		_layout_panel()
		# 出てくるときに少し弾む
		var k := minf(1.0, _panel_t / 0.25)
		_panel.scale = Vector2.ONE * (0.85 + 0.15 * (1.0 - pow(1.0 - k, 3.0)))
		_panel.pivot_offset = _panel.size * 0.5
