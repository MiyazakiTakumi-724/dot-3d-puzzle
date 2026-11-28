class_name StageEditor
extends CanvasLayer
## カスタムのステージを作る画面（2026-11-27）。左の道具を選んで、箱庭のマスをクリックする。
## 箱庭は main の PuzzleBoard に描かせる（demo にして入力は受けない。カメラは回さない）。ためしてクリアすると、そのターン数が最短になり、保存できる。
## 道具は図鑑で見たことのある物だけ（ボスはない）。
## 2026-11-27 夜の直し（ユーザーの指示）：広さ・目標ターン・名前・目標は「設定」の窓でまとめて決める。
## 置いた物をダブルクリックすると選べて、スライムの道・射手の向きと撃つ間・押し板や水晶のつなぎ先などを決める（右の窓）。
## 決めていない所があるままためそうとすると注意の窓を出す。

signal test_requested
signal saved
signal closed

const GOLD := Color("ffd23f")
const DIM := Color(0.8, 0.83, 0.9)
const WARN := Color(1, 0.6, 0.5)
const BAR := Color(0.04, 0.05, 0.09, 0.86)

var edit: StageEdit
var custom_id := ""
var board: PuzzleBoard
var progress: Progress
var tool := "ground"
## ためしてクリアした後に変えていなければ true（保存できる）
var tested := false
## 選んでいる物（edit.d["entities"] の番号。-1 で選んでいない）
var selected := -1

var _root: Control
var _tool_box: VBoxContainer
var _tool_buttons := {}
## 左のタブ（StageEdit.GROUPS の番号）と、その名前・ボタン
var group := 0
var _group_label: Label
var _group_buttons: Array = []
var _erase_button: Button
## カーソルのそばに出す、いま使う道具のアイコン
var _cursor_icon: TextureRect
## いまカーソルが指しているマス（箱庭の上でなければ NO_CELL）
var hover := PuzzleState.NO_CELL
## 左の帯の幅
const LEFT_W := 80
var _status: Label
var _help: Label
var _try_button: Button
var _save_button: Button
# 設定の窓
var _settings: Control
var _size_label: Label
var _par_label: Label
var _goal_button: Button
var _defeat_button: Button
var _name_edit: LineEdit
# 選んだ物の窓
var _inspector: PanelContainer
var _insp_box: VBoxContainer
# 注意の窓
var _warning: Control
var _warning_text: Label
# ダブルクリックの1回目で変えた分を戻すため
var _before := {}
var _before_cell := Vector2i(-99, -99)

func _ready() -> void:
	layer = 3
	_root = Control.new()
	_root.size = Vector2(320, 180)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build()

func _bar(pos: Vector2, size: Vector2, parent: Control = null) -> ColorRect:
	var r := ColorRect.new()
	r.color = BAR
	r.position = pos
	r.size = size
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	(parent if parent != null else _root).add_child(r)
	return r

func _label(pos: Vector2, w: float, text := "", col := Color.WHITE, parent: Control = null) -> Label:
	var l := UiText.label()
	l.position = pos
	l.size = Vector2(w, 12)
	l.text = text
	l.modulate = col
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(parent if parent != null else _root).add_child(l)
	# 木に入る前は字が 16px として測られて広がるので、入ったら幅を戻す
	l.ready.connect(func(): l.size = Vector2(w, 0))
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

func _panel_style() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.06, 0.07, 0.12, 0.95)
	box.border_color = Color(0.95, 0.82, 0.45)
	box.set_border_width_all(1)
	box.set_content_margin_all(5)
	return box

func _build() -> void:
	_bar(Vector2(0, 0), Vector2(320, 16))
	_bar(Vector2(0, 16), Vector2(LEFT_W, 139))
	_bar(Vector2(0, 155), Vector2(320, 25))
	# 上：設定・いまの様子・ためす・保存・もどる
	_button("設定", Vector2(2, 1), 34, func(): open_settings())
	_status = _label(Vector2(40, 2), 152, "", DIM)
	_status.clip_text = true
	_try_button = _button("ためす", Vector2(196, 1), 36, func(): _try())
	_save_button = _button("保存", Vector2(236, 1), 36, func(): _save())
	_button("もどる", Vector2(276, 1), 40, func(): closed.emit())
	# 左：道具（上のタブで 地面・ギミック・敵・道具・主人公と旗 に分ける。2026-11-27 の4回目の直し）
	for i in StageEdit.GROUPS.size():
		var g: Array = StageEdit.GROUPS[i]
		var tb := _icon_button(g[1], Vector2(i * 16, 17), func(): _set_group(i))
		tb.tooltip_text = g[0]
		tb.mouse_entered.connect(func(): _group_label.text = g[0])
		tb.mouse_exited.connect(func(): _group_label.text = StageEdit.GROUPS[group][0])
		_group_buttons.append(tb)
	_group_label = _label(Vector2(4, 34), LEFT_W - 8, "", GOLD)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(2, 47)
	scroll.size = Vector2(LEFT_W - 4, 90)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_root.add_child(scroll)
	_tool_box = VBoxContainer.new()
	_tool_box.add_theme_constant_override("separation", 1)
	scroll.add_child(_tool_box)
	_erase_button = _tool_row("erase", _root)
	_erase_button.position = Vector2(2, 138)
	_cursor_icon = TextureRect.new()
	_cursor_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cursor_icon.stretch_mode = TextureRect.STRETCH_SCALE
	_cursor_icon.size = Vector2(14, 14)
	_cursor_icon.visible = false
	add_child(_cursor_icon)
	# 下：操作の案内（2行）
	_help = _label(Vector2(4, 156), 312, "", DIM)
	_build_inspector()
	_build_settings()
	_build_warning()

## アイコンだけのボタン（タブ）。
func _icon_button(id: String, pos: Vector2, on_press: Callable) -> Button:
	var b := Button.new()
	UiText.style_button(b)
	b.focus_mode = Control.FOCUS_NONE
	b.position = pos
	b.custom_minimum_size = Vector2(16, 16)
	b.size = Vector2(16, 16)
	b.pressed.connect(func(): Sfx.play("ui_click"); on_press.call())
	_root.add_child(b)
	_add_icon(b, id, Vector2(1, 1))
	return b

## 道具の行（アイコンと名前）。
func _tool_row(t: String, parent: Control) -> Button:
	var b := _button(StageEdit.TOOLS[t][0], Vector2.ZERO, LEFT_W - 12, func(): tool = t; _refresh(), parent)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = 16
	for st in ["normal", "hover", "pressed", "disabled"]:
		var box: StyleBoxFlat = b.get_theme_stylebox(st).duplicate()
		box.content_margin_left = 18
		b.add_theme_stylebox_override(st, box)
	_add_icon(b, t, Vector2(2, 1))
	_tool_buttons[t] = b
	return b

## ボタンの上に置くアイコン（ゲームの座標で14×14。本当の画面の1pxで描く）。
func _add_icon(b: Button, id: String, at: Vector2) -> void:
	var r := TextureRect.new()
	r.name = "Icon"
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.position = at
	r.size = Vector2(14, 14)
	r.set_meta("icon_id", id)
	r.texture = ToolIcons.icon(id)
	b.add_child(r)

## ボタンにアイコンを付ける（できていなければ、できたあとにもう一度呼ぶ）。
func _set_icons() -> void:
	for b in _group_buttons + _tool_buttons.values():
		if is_instance_valid(b) and b.has_node("Icon"):
			var r: TextureRect = b.get_node("Icon")
			r.texture = ToolIcons.icon(r.get_meta("icon_id"))

func _set_group(i: int) -> void:
	group = i
	_fill_tools()
	_refresh()

## いまのタブの道具を並べる。
func _fill_tools() -> void:
	_clear(_tool_box)
	for t in _tool_buttons.keys():
		if t != "erase":
			_tool_buttons.erase(t)
	var avail := StageEdit.tools_for(func(k): return progress.has_seen(k))
	for t in StageEdit.GROUPS[group][2]:
		if avail.has(t):
			_tool_row(t, _tool_box)
	_set_icons()

# ---- 選んだ物の窓（右） ----

func _build_inspector() -> void:
	_inspector = PanelContainer.new()
	_inspector.add_theme_stylebox_override("panel", _panel_style())
	_inspector.position = Vector2(214, 20)
	_inspector.custom_minimum_size = Vector2(104, 0)
	_inspector.mouse_filter = Control.MOUSE_FILTER_STOP
	_inspector.visible = false
	_root.add_child(_inspector)
	_insp_box = VBoxContainer.new()
	_insp_box.add_theme_constant_override("separation", 2)
	_inspector.add_child(_insp_box)

func _insp_label(text: String, col := Color.WHITE, large := false) -> Label:
	var l := UiText.label(large)
	l.text = text
	l.modulate = col
	l.custom_minimum_size = Vector2(94, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_insp_box.add_child(l)
	return l

func _insp_button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	UiText.style_button(b)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): Sfx.play("ui_click"); on_press.call())
	_insp_box.add_child(b)
	return b

## 数を −／＋ で変える行。
func _insp_stepper(title: String, value: int, on_step: Callable) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 2)
	var l := UiText.label()
	l.text = title
	l.custom_minimum_size = Vector2(46, 0)
	h.add_child(l)
	for k in [-1, 1]:
		var b := Button.new()
		b.text = "−" if k < 0 else "＋"
		UiText.style_button(b)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func(): Sfx.play("ui_click"); on_step.call(k))
		h.add_child(b)
		if k < 0:
			var v := UiText.label()
			v.text = str(value)
			v.custom_minimum_size = Vector2(14, 0)
			v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			h.add_child(v)
	_insp_box.add_child(h)

func _refresh_inspector() -> void:
	_clear(_insp_box)
	_inspector.visible = selected >= 0
	if selected < 0:
		return
	var e: Dictionary = edit.d["entities"][selected]
	var t: String = e["type"]
	_insp_label(StageEdit.NAMES.get(t, t), GOLD, true)
	match edit.select_kind(selected):
		"route":
			_insp_label("道：%dマス" % e["path"].size())
			_insp_button("動き：" + ("往復" if e.get("mode", "pingpong") == "pingpong" else "一周"),
				func(): edit.toggle_mode(selected); _changed())
			_insp_button("道を消す", func():
				if edit.route_clear(selected):
					_changed())
		"beetle":
			_insp_label("道：%dマス" % e["path"].size())
			_insp_button("動き：" + ("往復" if e.get("mode", "pingpong") == "pingpong" else "一周"),
				func(): edit.toggle_mode(selected); _changed())
			_insp_stepper("殻が開く間", int(e.get("period", 3)), func(k): edit.set_period(selected, k); _changed())
			_insp_button("道を消す", func():
				if edit.route_clear(selected):
					_changed())
		"shadow":
			_insp_button("まね：" + ("逆の向き" if e.get("mirror", false) else "同じ向き"), func(): edit.turn(selected); _changed())
		"link":
			var n := edit.links_of(selected).size()
			_insp_label("つないだ物：%d" % n if n > 0 else "まだ何ともつながっていない", Color.WHITE if n > 0 else WARN)
		"archer":
			_insp_button("向き：" + StageEdit.DIR_LABEL[e.get("dir", "S")], func(): edit.turn(selected); _changed())
			_insp_stepper("撃つ間", int(e.get("period", 2)), func(k): edit.set_period(selected, k); _changed())
		"dir":
			_insp_button("向き：" + StageEdit.DIR_LABEL[e.get("dir", "S")], func(): edit.turn(selected); _changed())
		"mirror":
			_insp_button("向きを変える（" + e.get("kind", "/") + "）", func(): edit.turn(selected); _changed())
		"lift":
			_insp_stepper("上の高さ", int(e.get("high", 1)), func(k): edit.lift_high(selected, k); _changed())
	_insp_button("決める（Enter）", func(): select(-1))

# ---- 設定の窓（広さ・目標ターン・名前・目標） ----

func _build_settings() -> void:
	_settings = _modal()
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _panel_style())
	p.position = Vector2(55, 28)
	p.custom_minimum_size = Vector2(210, 0)
	_settings.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var title := UiText.label(true)
	title.text = "ステージの設定"
	title.modulate = GOLD
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	var row := _row(v, "名前")
	_name_edit = LineEdit.new()
	UiText.style(_name_edit)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.1, 0.11, 0.17)
	box.border_color = Color(0.45, 0.5, 0.62)
	box.set_border_width_all(1)
	box.content_margin_left = 3
	_name_edit.add_theme_stylebox_override("normal", box)
	_name_edit.add_theme_stylebox_override("focus", box)
	_name_edit.custom_minimum_size = Vector2(140, 0)
	_name_edit.max_length = 16
	_name_edit.text_changed.connect(func(t): edit.d["name"] = t; _refresh())
	row.add_child(_name_edit)
	row = _row(v, "広さ")
	_size_label = _stepper(row, func(k): _resize(k))
	row = _row(v, "目標ターン")
	_par_label = _stepper(row, func(k): _par(k))
	row = _row(v, "目標")
	_goal_button = _row_button(row, "旗まで", func(): _toggle_goal("goal"))
	_defeat_button = _row_button(row, "敵を全員倒す", func(): _toggle_goal("defeat"))
	var close := Button.new()
	close.text = "閉じる（Esc）"
	UiText.style_button(close)
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func(): Sfx.play("ui_close"); close_settings())
	v.add_child(close)

## 画面をうすく暗くして、下の箱庭をクリックできなくする窓の土台。
func _modal() -> Control:
	var m := ColorRect.new()
	m.color = Color(0, 0, 0, 0.45)
	m.size = Vector2(320, 180)
	m.mouse_filter = Control.MOUSE_FILTER_STOP
	m.visible = false
	_root.add_child(m)
	return m

func _row(parent: Control, title: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 3)
	var l := UiText.label()
	l.text = title
	l.modulate = DIM
	l.custom_minimum_size = Vector2(56, 0)
	h.add_child(l)
	parent.add_child(h)
	return h

func _row_button(row: HBoxContainer, text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	UiText.style_button(b)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func(): Sfx.play("ui_click"); on_press.call())
	row.add_child(b)
	return b

func _stepper(row: HBoxContainer, on_step: Callable) -> Label:
	_row_button(row, "−", func(): on_step.call(-1))
	var l := UiText.label()
	l.custom_minimum_size = Vector2(36, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(l)
	_row_button(row, "＋", func(): on_step.call(1))
	return l

func open_settings() -> void:
	select(-1)
	_settings.visible = true
	_refresh()

func close_settings() -> void:
	_settings.visible = false
	_name_edit.release_focus()

# ---- 注意の窓 ----

func _build_warning() -> void:
	_warning = _modal()
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _panel_style())
	p.position = Vector2(50, 40)
	p.custom_minimum_size = Vector2(220, 0)
	_warning.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	var title := UiText.label(true)
	title.text = "まだ決めていない所がある"
	title.modulate = WARN
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	_warning_text = UiText.label()
	_warning_text.custom_minimum_size = Vector2(210, 0)
	_warning_text.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	v.add_child(_warning_text)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)
	_row_button(h, "直す（Esc）", func(): _warning.visible = false)
	_row_button(h, "このままためす", func(): _warning.visible = false; test_requested.emit())

# ---- 開く・描き直す ----

## 作り始める（d が空なら新しいステージ）。
func open_edit(e: StageEdit, id := "") -> void:
	edit = e
	custom_id = id
	tested = int(e.d.get("best", 0)) > 0
	visible = true
	selected = -1
	_settings.visible = false
	_warning.visible = false
	_name_edit.text = e.d.get("name", "")
	if tool != "erase" and StageEdit.group_of(tool) >= 0:
		group = StageEdit.group_of(tool)
	_fill_tools()
	if not _tool_buttons.has(tool):
		tool = "ground"
		group = 0
		_fill_tools()
	var ids: Array = ["erase"]
	for g in StageEdit.GROUPS:
		ids.append(g[1])
		ids.append_array(g[2])
	ToolIcons.make(self, ids, _set_icons)
	_apply_to_board()
	_refresh()

func _refresh() -> void:
	for t in _tool_buttons:
		_tool_buttons[t].modulate = GOLD if t == tool else Color.WHITE
	for i in _group_buttons.size():
		_group_buttons[i].modulate = GOLD if i == group else Color(0.75, 0.78, 0.85)
	_group_label.text = StageEdit.GROUPS[group][0]
	_size_label.text = "%d×%d" % [edit.size(), edit.size()]
	_par_label.text = str(int(edit.d["par"]))
	_goal_button.modulate = GOLD if edit.d["objectives"].has("goal") else Color(0.6, 0.6, 0.65)
	_defeat_button.modulate = GOLD if edit.d["objectives"].has("defeat") else Color(0.6, 0.6, 0.65)
	var prob := edit.problem()
	var warns := edit.warnings()
	if prob != "":
		_status.text = prob
		_status.modulate = WARN
	elif not warns.is_empty():
		_status.text = "まだ決めていない所：%dつ" % warns.size()
		_status.modulate = WARN
	elif tested:
		_status.text = "最短 %dターン・目標 %d" % [int(edit.d["best"]), int(edit.d["par"])]
		_status.modulate = DIM
	else:
		_status.text = "ためしてクリアすると保存できる"
		_status.modulate = DIM
	_try_button.disabled = prob != ""
	_save_button.disabled = not tested or prob != ""
	match edit.select_kind(selected) if selected >= 0 else "":
		"route", "beetle":
			_help.text = "となりのマスをクリックで道をのばす　右クリック 1つ戻す\nダブルクリック・Enter 決める"
		"link":
			_help.text = "門・動く床・磁石をクリックでつなぐ（もう一度で外す）\nダブルクリック・Enter 決める"
		_:
			_help.text = _hover_text() + "\nダブルクリック 敵の動き・つなぎ先を決める　右ドラッグ 回す"
	_refresh_inspector()
	_show_selection()

## 選んだ物を箱庭の上で見せる（枠・スライムの道・つなぎ先の点線）。
func _show_selection() -> void:
	if board == null or board.state == null:
		return
	board.marks = []
	board.selected = {}
	board.selected_channels = {}
	if selected < 0:
		return
	var e: Dictionary = edit.d["entities"][selected]
	board.marks = StageEdit._cells_of(e)
	var enemy := _enemy_index(selected)
	if enemy >= 0:
		board.selected[enemy] = true
	if e.has("channel"):
		board.selected_channels[e["channel"]] = true

## 物の番号から、局面の敵の番号へ（敵は entities の順に並ぶ）。敵でなければ -1。
func _enemy_index(i: int) -> int:
	var ents: Array = edit.d["entities"]
	if not ents[i]["type"] in StageEdit.ENEMIES:
		return -1
	var n := 0
	for k in i:
		if ents[k]["type"] in StageEdit.ENEMIES:
			n += 1
	return n

func _changed() -> void:
	tested = false
	edit.d["best"] = 0
	if selected >= edit.d["entities"].size():
		selected = -1
	_apply_to_board()
	_refresh()

func _apply_to_board() -> void:
	if edit.hero_cell().x >= 0:
		board.setup(board.camera, edit.stage())
		board.demo = true
		board.spin = false

func _resize(k: int) -> void:
	edit.resize(edit.size() + k)
	selected = -1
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

# ---- 箱庭のクリック（main から） ----

## 左クリック。double はダブルクリックの2回目。
func click_cell(c: Vector2i, double := false) -> void:
	if not edit.in_bounds(c):
		return
	if double:
		# 1回目のクリックで変えた分を戻してから、その物を選ぶ（選んでいる物の道やつなぎ先を決めている間は、決めて終わる）
		if selected >= 0 and edit.select_kind(selected) in ["route", "beetle", "link"]:
			select(-1)
			return
		# （何もないマスへ置いたのなら、そのまま置いた物を選ぶ）
		if c == _before_cell and not _before.is_empty() and StageEdit.from(_before).entity_at(c) >= 0:
			edit.d = _before
			_before = {}
			_changed()
		var i := edit.entity_at(c)
		if i >= 0 and edit.select_kind(i) != "":
			select(i)
		return
	_before = {}
	if selected >= 0:
		match edit.select_kind(selected):
			"route", "beetle":
				if edit.route_click(selected, c):
					Sfx.play("push")
					_changed()
				return
			"link":
				if edit.link_click(selected, c):
					Sfx.play("ui_click")
					_changed()
				return
		select(-1)
	var snapshot := edit.d.duplicate(true)
	if edit.apply(tool, c):
		_before = snapshot
		_before_cell = c
		Sfx.play("crack" if tool == "erase" else "push")
		_changed()

## 右クリック（ドラッグしないで離した）：消す。道を作っている間は1つ戻す。
func right_cell(c: Vector2i) -> void:
	if selected >= 0:
		match edit.select_kind(selected):
			"route", "beetle":
				if edit.route_back(selected):
					Sfx.play("crack")
					_changed()
				return
			"link":
				return
		select(-1)
	if edit.erase(c):
		Sfx.play("crack")
		_changed()

## 物を選ぶ（-1 でやめる）。
func select(i: int) -> void:
	if i == selected:
		return
	selected = i
	if i >= 0:
		Sfx.play("ui_open")
	_refresh()

## Esc：窓や選んだ物を閉じたら true（閉じる物がなければ false で、main が一覧へ戻る）。
func escape() -> bool:
	if _warning.visible:
		_warning.visible = false
		return true
	if _settings.visible:
		close_settings()
		return true
	if selected >= 0:
		select(-1)
		return true
	return false

## 下の帯の1行目：いま指しているマスと、クリックで何をするか。
func _hover_text() -> String:
	var tool_name: String = StageEdit.TOOLS[tool][0]
	if edit == null or not edit.in_bounds(hover):
		return "「%s」を選んでいる　クリック 置く　右クリック 消す" % tool_name
	var where := "（%d, %d）高さ %d" % [hover.x + 1, hover.y + 1, edit.height(hover)]
	if tool == "erase":
		return where + "　クリック ここを消す（何もなければ1段低く）"
	return where + "　クリック「%s」を置く　右クリック 消す" % tool_name

func _process(_delta: float) -> void:
	if not visible or board == null or board.state == null or edit == null:
		return
	var at := get_viewport().get_mouse_position() / StackCamera.PIXEL_SCALE
	var c := PuzzleState.NO_CELL
	if not over_ui(at):
		c = board.cell_under(board.get_local_mouse_position())
		if not edit.in_bounds(c):
			c = PuzzleState.NO_CELL
	board.hover_cell = c
	board.hover_color = Color("ff6a5a") if tool == "erase" and selected < 0 else (GOLD if selected >= 0 else Color.WHITE)
	var tex := ToolIcons.icon(tool)
	_cursor_icon.visible = c != PuzzleState.NO_CELL and selected < 0 and tex != null
	if _cursor_icon.visible:
		_cursor_icon.texture = tex
		_cursor_icon.position = at + Vector2(5, 4)
	if c != hover:
		hover = c
		if selected < 0:
			_help.text = _hover_text() + "\nダブルクリック 敵の動き・つなぎ先を決める　右ドラッグ 回す"

## 道具や帯や窓の上をクリックしたか（箱庭へのクリックにしない）。
func over_ui(p: Vector2) -> bool:
	if _settings.visible or _warning.visible:
		return true
	if _inspector.visible and _inspector.get_global_rect().has_point(p):
		return true
	return p.y < 16 or p.y >= 155 or p.x < LEFT_W

## 名前を打っている間は、キーを箱庭の操作にしない。
func typing() -> bool:
	return _name_edit.has_focus()

func _try() -> void:
	if edit.problem() != "":
		Sfx.play("miss")
		return
	select(-1)
	var warns := edit.warnings()
	if not warns.is_empty():
		_warning_text.text = "\n".join(warns.map(func(w): return "・" + w))
		_warning.visible = true
		Sfx.play("ui_open")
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

## 子をすべて外して消す。押されたボタンが自分の入れ物を作り直すことがあるので、すぐには消さない（queue_free）。
func _clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()
