class_name StageEditor
extends CanvasLayer
## カスタムのステージを作る画面（2026-11-27）。左の道具を選んで、箱庭のマスをクリックする。
## 箱庭は main の PuzzleBoard に描かせる（demo にして入力は受けない）。ためしてクリアすると、そのターン数が最短になり、保存できる。
## 道具は図鑑で見たことのある物だけ（ボスはない）。

signal test_requested
signal saved
signal closed

const GOLD := Color("ffd23f")
const DIM := Color(0.8, 0.83, 0.9)
const DIR_LABEL := ["北", "東", "南", "西"]
const CHANNELS := ["a", "b", "c"]

var edit: StageEdit
var custom_id := ""
var board: PuzzleBoard
var progress: Progress
var tool := "up"
var dir := 2
var channel := 0
## ためしてクリアした後に変えていなければ true（保存できる）
var tested := false

var _root: Control
var _tool_box: VBoxContainer
var _tool_buttons := {}
var _size_label: Label
var _par_label: Label
var _goal_button: Button
var _defeat_button: Button
var _dir_button: Button
var _ch_button: Button
var _status: Label
var _name_edit: LineEdit
var _save_button: Button

func _ready() -> void:
	layer = 3
	_root = Control.new()
	_root.size = Vector2(320, 180)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build()

func _bar(pos: Vector2, size: Vector2) -> void:
	var r := ColorRect.new()
	r.color = Color(0.04, 0.05, 0.09, 0.82)
	r.position = pos
	r.size = size
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(r)

func _label(pos: Vector2, w: float, text := "", col := Color.WHITE) -> Label:
	var l := UiText.label()
	l.position = pos
	l.size = Vector2(w, 12)
	l.text = text
	l.modulate = col
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(l)
	return l

func _button(text: String, pos: Vector2, w: float, on_press: Callable, parent: Control = null) -> Button:
	var b := Button.new()
	b.text = text
	UiText.style_button(b)
	b.focus_mode = Control.FOCUS_NONE
	b.position = pos
	b.custom_minimum_size = Vector2(w, 0)
	b.pressed.connect(func(): Sfx.play("ui_click"); on_press.call())
	(parent if parent != null else _root).add_child(b)
	return b

func _build() -> void:
	_bar(Vector2(0, 0), Vector2(320, 31))
	_bar(Vector2(0, 31), Vector2(68, 131))
	_bar(Vector2(0, 160), Vector2(320, 20))
	# 上の1段目：広さ・目標ターン数
	_label(Vector2(4, 2), 24, "広さ", DIM)
	_button("−", Vector2(28, 1), 12, func(): _resize(-1))
	_size_label = _label(Vector2(46, 2), 30)
	_button("＋", Vector2(76, 1), 12, func(): _resize(1))
	_label(Vector2(104, 2), 60, "目標ターン", DIM)
	_button("−", Vector2(158, 1), 12, func(): _par(-1))
	_par_label = _label(Vector2(176, 2), 18)
	_par_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button("＋", Vector2(196, 1), 12, func(): _par(1))
	_status = _label(Vector2(220, 2), 98, "", DIM)
	_status.clip_text = true
	# 2段目：目標・向き・色
	_goal_button = _button("旗まで", Vector2(4, 16), 40, func(): _toggle_goal("goal"))
	_defeat_button = _button("敵を全員倒す", Vector2(48, 16), 70, func(): _toggle_goal("defeat"))
	_dir_button = _button("", Vector2(130, 16), 50, func(): dir = (dir + 1) % 4; _refresh())
	_ch_button = _button("", Vector2(184, 16), 40, func(): channel = (channel + 1) % CHANNELS.size(); _refresh())
	_label(Vector2(230, 17), 90, "右ドラッグで回す", DIM)
	# 左：道具
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(2, 33)
	scroll.size = Vector2(64, 127)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_root.add_child(scroll)
	_tool_box = VBoxContainer.new()
	_tool_box.add_theme_constant_override("separation", 1)
	scroll.add_child(_tool_box)
	# 下：名前・ためす・保存・もどる
	_label(Vector2(4, 165), 24, "名前", DIM)
	_name_edit = LineEdit.new()
	UiText.style(_name_edit)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.1, 0.11, 0.17)
	box.border_color = Color(0.45, 0.5, 0.62)
	box.set_border_width_all(1)
	box.set_content_margin_all(1)
	box.content_margin_left = 3
	box.content_margin_top = 0
	box.content_margin_bottom = 0
	_name_edit.add_theme_stylebox_override("normal", box)
	_name_edit.add_theme_stylebox_override("focus", box)
	_name_edit.position = Vector2(28, 161)
	_name_edit.size = Vector2(150, 16)
	# 木に入る前は字が 16px として測られて高くなるので、入ったら戻す（19px になる）
	_name_edit.ready.connect(func(): _name_edit.size = Vector2(150, 0))
	_name_edit.max_length = 16
	_name_edit.text_changed.connect(func(t): edit.d["name"] = t)
	_root.add_child(_name_edit)
	_button("ためす", Vector2(196, 163), 36, func(): _try())
	_save_button = _button("保存", Vector2(236, 163), 36, func(): _save())
	_button("もどる", Vector2(276, 163), 40, func(): closed.emit())

## 作り始める（d が空なら新しいステージ）。
func open_edit(e: StageEdit, id := "") -> void:
	edit = e
	custom_id = id
	tested = int(e.d.get("best", 0)) > 0
	visible = true
	_name_edit.text = e.d.get("name", "")
	for c in _tool_box.get_children():
		c.free()
	_tool_buttons.clear()
	for t in StageEdit.tools_for(func(k): return progress.has_seen(k)):
		var b := _button(StageEdit.TOOLS[t][0], Vector2.ZERO, 60, func(): tool = t; _refresh(), _tool_box)
		_tool_buttons[t] = b
	_apply_to_board()
	_refresh()

func _refresh() -> void:
	for t in _tool_buttons:
		_tool_buttons[t].modulate = GOLD if t == tool else Color.WHITE
	_size_label.text = "%d×%d" % [edit.size(), edit.size()]
	_par_label.text = str(int(edit.d["par"]))
	_goal_button.modulate = GOLD if edit.d["objectives"].has("goal") else Color(0.6, 0.6, 0.65)
	_defeat_button.modulate = GOLD if edit.d["objectives"].has("defeat") else Color(0.6, 0.6, 0.65)
	_dir_button.text = "向き：" + DIR_LABEL[dir]
	_ch_button.text = "色：" + ["橙", "水色", "緑"][channel]
	var prob := edit.problem()
	if prob != "":
		_status.text = prob
	elif tested:
		_status.text = "最短 %dターン" % int(edit.d["best"])
	else:
		_status.text = "ためすと保存できる"
	_save_button.disabled = not tested or prob != ""

func _changed() -> void:
	tested = false
	edit.d["best"] = 0
	_apply_to_board()
	_refresh()

func _apply_to_board() -> void:
	if edit.problem() == "" or edit.hero_cell().x >= 0:
		board.setup(board.camera, edit.stage())
		board.demo = true

func _resize(k: int) -> void:
	edit.resize(edit.size() + k)
	_changed()

func _toggle_goal(g: String) -> void:
	var o: Array = edit.d["objectives"]
	if o.has(g):
		if o.size() > 1:
			o.erase(g)
	else:
		o.append(g)
	_changed()

func _par(k: int) -> void:
	edit.d["par"] = clampi(int(edit.d["par"]) + k, maxi(1, int(edit.d.get("best", 0))), 99)
	_refresh()

## 箱庭のマスをクリックした（main から。right は消す）。
func click_cell(c: Vector2i, erase := false) -> void:
	if edit.apply("erase" if erase else tool, c, dir, CHANNELS[channel]):
		Sfx.play("push" if not erase else "crack")
		_changed()

## 道具の上や帯の上をクリックしたか（箱庭へのクリックにしない）。
func over_ui(p: Vector2) -> bool:
	return p.y < 31 or p.y >= 160 or p.x < 68

func _try() -> void:
	if edit.problem() != "":
		Sfx.play("miss")
		return
	test_requested.emit()

## ためしてクリアした（main から）。
func on_cleared(turns: int) -> void:
	edit.set_result(turns)
	tested = true
	_refresh()

func _save() -> void:
	custom_id = CustomStages.save(edit.d, custom_id)
	saved.emit()
