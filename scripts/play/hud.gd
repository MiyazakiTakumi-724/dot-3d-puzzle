class_name PuzzleHud
extends CanvasLayer
## 遊んでいる間の画面の文字：ステージの名前・目標・ターン数・持ち物・操作、クリアとやられたときの窓。

signal next_pressed
signal retry_pressed
signal undo_pressed
signal menu_pressed

const PANEL_BG := Color(0.07, 0.08, 0.13, 0.92)
const PANEL_EDGE := Color(0.55, 0.6, 0.75)
const GOLD := Color("ffd23f")
const DIM := Color(0.75, 0.78, 0.85)

var _title: Label
var _goal: Label
var _turns: Label
var _best: Label
var _items: Label
var _hint: Label
var _hint_box: PanelContainer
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
	_hint_box = PanelContainer.new()
	var hb := StyleBoxFlat.new()
	hb.bg_color = Color(0.05, 0.06, 0.1, 0.8)
	hb.border_color = Color(0.9, 0.8, 0.45, 0.8)
	hb.set_border_width_all(1)
	hb.set_content_margin_all(3)
	_hint_box.add_theme_stylebox_override("panel", hb)
	_hint_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hint_box)
	_hint = UiText.label()
	_hint.custom_minimum_size = Vector2(296, 0)
	_hint.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.modulate = Color(1, 0.95, 0.8)
	_hint_box.add_child(_hint)
	_help = _label(root, Vector2(4, 154))
	_help.size = Vector2(312, 24)
	_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_help.modulate = DIM
	_help.text = "WASD 歩く  Shift+WASD 向きだけ  Space/クリック 鉄球\nQ/E 回す  C 全体  Tab 敵の動き  Z 戻す  R やり直し  H ヒント"
	_build_panel(root)

func _label(parent: Control, pos: Vector2, large := false) -> Label:
	var l := UiText.label(large)
	l.position = pos
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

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

func show_stage(number: int, s: StageData) -> void:
	_title.text = "ステージ %d　%s" % [number, s.name]
	_hint.text = "ヒント：" + s.hint
	show_hint(true)
	hide_panel()

## ヒントの窓（ステージのはじめに出し、歩くと消える。H でまた出す）。
func show_hint(on: bool) -> void:
	_hint_box.visible = on and _hint.text != ""
	_hint_box.reset_size()
	_hint_box.size = _hint_box.get_combined_minimum_size()
	_hint_box.position = Vector2((320 - _hint_box.size.x) * 0.5, 152 - _hint_box.size.y)

func hint_visible() -> bool:
	return _hint_box.visible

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
		_:
			_panel_title.text = "ターン切れ"
			_panel_text.text = "目標のターン数を使い切った"
	_set_buttons([["1手戻す（Z）", undo_pressed], ["やり直す（R）", retry_pressed], ["選ぶ画面（Esc）", menu_pressed]])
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
