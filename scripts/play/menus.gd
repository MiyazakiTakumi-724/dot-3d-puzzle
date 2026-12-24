class_name PuzzleMenus
extends CanvasLayer
## はじめの画面（2026-11-27）：スタート（ステージを選ぶ）・カスタム（準備中）・図鑑・設定。後ろでは箱庭がゆっくり回る。
## main.gd が open() でページを開き、ステージを選ぶと stage_chosen が来る。
## 2026-11-29（桜井さんの原則でのレビュー）：はじめての「はじめる」はそのまま1面へ（#017・#233）、遊んだことがあれば「つづき」（#073）。
## ボタンは矢印と Enter・パッドでも選べる（_focus_page、#104・#238）。はじめの画面のボタンには下に1行の説明（#227）。
## 設定から「キーの割り当て」（keys のページ、#195）。

signal stage_chosen(index: int)
signal settings_changed
signal custom_play(id: String)
signal custom_edit(id: String)
signal run_chosen(course_id: String)
signal ball_chosen(id: String)

const GOLD := Color("ffd23f")
const DIM := Color(0.8, 0.83, 0.9)
const PAGES := ["title", "rules", "stages", "memories", "custom", "codex", "achievements", "extra", "settings", "keys", "ending"]
## 終わりの言葉の1行が出る間（秒）
const ENDING_STEP := 4.0
## 基本ルールの説明（初めてスタートを押したときと、ステージを選ぶ画面のボタンから）
const RULES := [
	"行動1つで1ターン。敵もターンごとに動く。",
	"Shift＋方向で向きだけ変える・カメラを回すのは、ターンを使わない。",
	"鉄球は、自分より低い所にいる敵に落とすと倒せる（同じ高さはだめ）。",
	"1段なら登れて、3段までなら飛び降りられる。",
	"目標ターン数以内にクリアすると次のステージが開く。最短の手数なら星3つ。",
	"X で1手戻す。R で何度でもやり直せる。",
	"どの面にも「記憶のかけら」が1つ。集めると瞳の記憶が戻る。",
]

var progress: Progress
var stage_ids: Array = []
var page := "title"
var _root: Control
## 後ろの箱庭を暗くする幕。はじめの画面では箱庭を見せたいので薄くする
var _shade: ColorRect
var _pages := {}
var _grid: GridContainer
## ステージを選ぶ画面で見ている地方
var region := 0
var _region_tabs: HBoxContainer
var _region_info: Label
var _hidden_row: HBoxContainer
var _info: Label
var _codex_grid: GridContainer
## 画面の確認：エディタの中で動いているときの注意を出す
var embedded_note := false
## 図鑑で見ている分類（Codex.GROUPS の番号）
var codex_group := 0
var _codex_tabs: HBoxContainer
var _memory_tabs: HBoxContainer
var _memory_text: Label
var memory_region := 0
var _codex_name: Label
var _codex_text: Label
var _codex_scroll: ScrollContainer
## 図鑑でクリックして選んだもの（ボタンから外れたら、これに戻す）
var _codex_pick := ""
var _codex_group: Label
var _codex_cam: StackCamera
var _codex_holder: Node2D
var _codex_sprite: StackSprite
var _codex_hint: Label
var _codex_drag := false
var _codex_spin_wait := 0.0
var _sfx_buttons: Array = []
var _bgm_buttons: Array = []
var _cam_sens_buttons: Array = []
var _speed_buttons: Array = []
var _gfx_buttons: Array = []
var _stages_crown: Label
var _custom_info: Label
var _custom_msg: Label
var _custom_del_id := ""
var _full_button: Button
var _full_note: Label
var _settings_note: Label
var _ending_text: Label
var _ending_done: Button
var _ending_more: Label
var _ending_t := 0.0
## はじめの画面：はじめる・つづき（遊んだことがあるかで出し分ける）と、カーソルを重ねたボタンの説明
var _start_button: Button
var _continue_button: Button
var _title_crown: Label
var _title_help: Label
## キーの割り当て：欄のボタン（動作 → [欄, 欄]）、キーを待っている欄、パッドの一覧を出しているか
var _key_buttons := {}
var _wait_action := ""
var _wait_slot := -1
var _key_note: Label
var _pad_list: Label
var _pad_shown := false
var _keys_reset_button: Button

func _ready() -> void:
	layer = 3
	_root = Control.new()
	_root.size = Vector2(320, 180)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_shade = ColorRect.new()
	var shade := _shade
	shade.color = Color(0.03, 0.04, 0.08, 0.45)
	shade.size = Vector2(320, 180)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(shade)
	_build_title()
	_build_rules()
	_build_stages()
	_build_memories()
	_build_custom()
	_build_codex()
	_build_achievements()
	_build_extra()
	_build_settings()
	_build_keys()
	_build_ending()

func _page(page_id: String) -> Control:
	var c := Control.new()
	c.size = Vector2(320, 180)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(c)
	_pages[page_id] = c
	return c

func _text(parent: Control, pos: Vector2, w: float, text: String, large := false, col := Color.WHITE) -> Label:
	var l := UiText.label(large)
	l.text = text
	l.position = pos
	l.size = Vector2(w, 12)
	l.custom_minimum_size = Vector2(w, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.modulate = col
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 木に入る前は字の大きさが 16px として測られて広がってしまうので、入ったら幅を戻す
	l.ready.connect(func(): l.size = Vector2(w, 0))
	parent.add_child(l)
	return l

func _button(parent: Control, text: String, pos: Vector2, w: float, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	UiText.style_button(b)
	b.focus_mode = Control.FOCUS_NONE
	b.position = pos
	b.custom_minimum_size = Vector2(w, 0)
	b.pressed.connect(func(): Sfx.play("ui_click"); on_press.call())
	parent.add_child(b)
	return b

func _back_button(parent: Control) -> void:
	_button(parent, "もどる（Esc）", Vector2(6, 162), 70, func(): open("title"))

# ---- はじめの画面 ----

## はじめの画面のメニューの位置と幅
const TITLE_X := 206.0
const TITLE_W := 100.0

func _build_title() -> void:
	var p := _page("title")
	# 左に箱庭、右に題とメニュー（2026-12-24。前は真ん中のメニューが箱庭を隠していた）
	var logo := _text(p, Vector2(TITLE_X - 20, 14), TITLE_W + 40, "灯りの瞳", true, GOLD)
	logo.add_theme_font_size_override("font_size", 24)
	logo.add_theme_constant_override("outline_size", 4)
	_text(p, Vector2(TITLE_X - 20, 39), TITLE_W + 40, "箱庭外伝", true, Color(1, 0.95, 0.8))
	_title_crown = _text(p, Vector2(4, 4), 200, "", false, DIM)
	_title_crown.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	# はじめて：そのまま1面へ（基本ルールはステージを選ぶ画面のボタンから）。遊んだことがあれば：つづきの面へ
	_start_button = _button(p, "はじめる", Vector2(TITLE_X, 59), TITLE_W, func(): stage_chosen.emit(stage_ids.find(Regions.continue_id(progress))))
	_continue_button = _button(p, "つづき", Vector2(TITLE_X, 59), TITLE_W, func(): stage_chosen.emit(stage_ids.find(Regions.continue_id(progress))))
	var pick := _button(p, "ステージを選ぶ", Vector2(TITLE_X, 74), TITLE_W, func(): open("stages"))
	var extra := _button(p, "やりこみ", Vector2(TITLE_X, 89), TITLE_W, func(): open("extra"))
	var custom := _button(p, "カスタム", Vector2(TITLE_X, 104), TITLE_W, func(): open("custom"))
	var codex := _button(p, "図鑑", Vector2(TITLE_X, 119), TITLE_W, func(): open("codex"))
	var settings := _button(p, "設定", Vector2(TITLE_X, 134), TITLE_W, func(): open("settings"))
	var quit_btn := _button(p, "ゲームを閉じる", Vector2(TITLE_X, 149), TITLE_W, func(): get_tree().quit())
	_title_help = _text(p, Vector2(0, 166), 320, "", false, DIM)
	_help_on(extra, "試練の箱庭・勝ち抜き・鉄球の見た目・遊んだ記録")
	_help_on(_start_button, "1面から遊ぶ")
	_help_on(_continue_button, "いちばん先の面から遊ぶ")
	_help_on(pick, "地方と面を選んで遊ぶ。星と記憶のかけらもここで見られる")
	_help_on(custom, "自分で箱庭を作って遊ぶ")
	_help_on(codex, "出会った敵・ギミック・地形・アイテムと、実績を見る")
	_help_on(settings, "音・カメラ感度・速さ・演出・全画面・キー割り当て")
	_help_on(quit_btn, "ゲームを終了する")

## ボタンにカーソルを重ねるか、キーで選ぶと、下に説明を出す（#227 メニューにヘルプを）。
func _help_on(b: Button, text: String) -> void:
	b.mouse_entered.connect(func(): _title_help.text = text)
	b.focus_entered.connect(func(): _title_help.text = text)

func _refresh_title() -> void:
	var played := not progress.best.is_empty()
	_start_button.visible = not played
	_continue_button.visible = played
	var id := Regions.continue_id(progress)
	_continue_button.text = "つづき（%s面）" % Regions.label(id)
	if played:
		var pc := Extras.percent(progress)
		var stars := Regions.total_stars(progress)
		var shards := Regions.total_shards(progress)
		var max_stars := Regions.LIST.size() * 30
		var max_shards := Regions.LIST.size() * 10
		if Regions.all_stars(progress):
			_title_crown.text = "★ 完全制覇！　★ %d/%d　◆ %d/%d" % [stars, max_stars, shards, max_shards]
			_title_crown.modulate = GOLD
		elif Regions.all_cleared(progress):
			_title_crown.text = "★ 全ステージクリア！　★ %d/%d　◆ %d/%d" % [stars, max_stars, shards, max_shards]
			_title_crown.modulate = GOLD
		else:
			_title_crown.text = "★ %d / %d　　記憶のかけら ◆ %d / %d" % [stars, max_stars, shards, max_shards]
			_title_crown.modulate = DIM
		_title_crown.text += "\n%s（達成率 %d％）" % [Extras.title(progress), pc]
		_title_crown.visible = true
	else:
		_title_crown.visible = false
	_title_help.text = ""

# ---- 終わりの言葉（最後のぬしを倒したあと。【提案】） ----

func _build_ending() -> void:
	var p := _page("ending")
	var dark := ColorRect.new()
	dark.color = Color(0.01, 0.01, 0.03, 0.82)
	dark.size = Vector2(320, 180)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(dark)
	_text(p, Vector2(0, 20), 320, "瞳の記憶　おわり", true, GOLD)
	_ending_text = UiText.label(true)
	_ending_text.position = Vector2(30, 64)
	_ending_text.size = Vector2(260, 60)
	_ending_text.custom_minimum_size = Vector2(260, 0)
	_ending_text.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_ending_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ending_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(_ending_text)
	_ending_more = _text(p, Vector2(0, 140), 320, "クリックで次へ", false, DIM)
	_ending_done = _button(p, "はじめの画面へ", Vector2(110, 150), 100, func(): open("title"))

## 終わりの言葉を、1つずつ出していく（ENDING_STEP 秒か、クリックで次へ）。
func _refresh_ending() -> void:
	_ending_t = 0.0
	_show_ending_lines(1)

func _show_ending_lines(n: int) -> void:
	var lines: Array = Memories.ENDING
	n = clampi(n, 1, lines.size())
	_ending_text.text = lines[n - 1]
	# 出たばかりの言葉は、少しずつ浮かび上がる
	_ending_text.modulate.a = clampf((_ending_t - (n - 1) * ENDING_STEP) / 0.8, 0.0, 1.0)
	var was_done := _ending_done.visible
	_ending_done.visible = n >= lines.size()
	_ending_more.visible = n < lines.size()
	if _ending_done.visible and not was_done:
		PuzzleHud.focusable(_ending_done)
		_ending_done.grab_focus()

func _ending_lines() -> int:
	return int(_ending_t / ENDING_STEP) + 1

func _input(event: InputEvent) -> void:
	# キーの割り当て：欄を選んだあと、次に押したキーを入れる
	if visible and page == "keys" and _wait_action != "" and event is InputEventKey and event.pressed and not event.echo:
		press_key(event.physical_keycode)
		get_viewport().set_input_as_handled()
		return
	if visible and page == "codex":
		if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			if event.pressed:
				var at: Vector2 = event.position / StackCamera.PIXEL_SCALE
				if Rect2(184, 22, 130, 68).has_point(at):
					_codex_drag = true
					_codex_spin_wait = 2.0
					get_viewport().set_input_as_handled()
			elif _codex_drag:
				_codex_drag = false
		elif event is InputEventMouseMotion and _codex_drag and _codex_cam != null:
			_codex_cam.angle = wrapf(_codex_cam.angle + event.relative.x / StackCamera.PIXEL_SCALE * StackCamera.MOUSE_SENSITIVITY * _codex_cam.sensitivity, -PI, PI)
			_codex_spin_wait = 2.0
			get_viewport().set_input_as_handled()
		elif _codex_cam != null and (KeyBinds.event_is(event, "cam_left") or KeyBinds.event_is(event, "cam_right")):
			var sign_ := 1.0 if KeyBinds.event_is(event, "cam_left") else -1.0
			_codex_cam.angle = wrapf(_codex_cam.angle + sign_ * PI / 4.0, -PI, PI)
			_codex_spin_wait = 2.0
			get_viewport().set_input_as_handled()
	if visible and page == "ending":
		var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
		var accept := event.is_action_pressed("ui_accept") and not event.is_echo()
		if (click or accept) and _ending_lines() < Memories.ENDING.size():
			_ending_t = _ending_lines() * ENDING_STEP
			_show_ending_lines(_ending_lines())
			get_viewport().set_input_as_handled()

# ---- 基本ルール ----

func _build_rules() -> void:
	var p := _page("rules")
	_text(p, Vector2(0, 8), 320, "基本ルール", true, GOLD)
	var l := UiText.label()
	l.position = Vector2(8, 26)
	l.size = Vector2(304, 128)
	l.custom_minimum_size = Vector2(304, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.text = "\n".join(RULES.map(func(t): return "・" + t))
	p.add_child(l)
	_button(p, "わかった", Vector2(120, 160), 80, func():
		progress.flags["rules"] = true
		settings_changed.emit()
		open("stages"))

# ---- ステージを選ぶ（地方ごと） ----

func _build_stages() -> void:
	var p := _page("stages")
	_text(p, Vector2(0, 4), 320, "ステージを選ぶ", true, GOLD)
	_stages_crown = _text(p, Vector2(214, 6), 100, "", false, GOLD)
	_stages_crown.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_region_tabs = HBoxContainer.new()
	_region_tabs.add_theme_constant_override("separation", 2)
	_region_tabs.position = Vector2(4, 20)
	_region_tabs.size = Vector2(312, 0)
	_region_tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(_region_tabs)
	_region_info = _text(p, Vector2(0, 35), 320, "", false, DIM)
	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 4)
	_grid.add_theme_constant_override("v_separation", 3)
	_grid.position = Vector2(29, 48)
	p.add_child(_grid)
	_hidden_row = HBoxContainer.new()
	_hidden_row.add_theme_constant_override("separation", 4)
	_hidden_row.position = Vector2(29, 108)
	p.add_child(_hidden_row)
	_info = _text(p, Vector2(30, 138), 260, "", false, DIM)
	_info.size = Vector2(260, 22)
	_back_button(p)
	_button(p, "瞳の記憶", Vector2(182, 162), 64, func(): open("memories"))
	_button(p, "基本ルール", Vector2(250, 162), 64, func(): open("rules"))

func _stage_button(id: String, w: float, s: StageData = null) -> Button:
	var i := stage_ids.find(id)
	var b := Button.new()
	UiText.style_button(b)
	b.custom_minimum_size = Vector2(w, 27)
	b.focus_mode = Control.FOCUS_NONE
	if s == null:
		s = StageData.load_file("res://stages/%s.json" % id)
	var label := Regions.label(id)
	var shard := ("◆" if progress.shards.has(id) else "") + ("◎" if progress.challenges.has(id) else "")
	var open_ := Regions.unlocked(progress, id)
	if not open_:
		b.text = "%s\n？" % label
		b.disabled = true
	elif progress.cleared(id):
		var st := Progress.stars(progress.best[id], s.best, s.par)
		b.text = "%s\n%s%s" % [label, "★".repeat(st) + "☆".repeat(3 - st), shard]
	else:
		b.text = "%s\nNEW" % label
	var boss := s.kinds().any(func(k): return k.begins_with("boss_"))
	if boss and not b.disabled:
		b.modulate = Color(1.0, 0.8, 0.75)
	var tell := func():
		if not open_:
			_info.text = "ステージ %s\n前のステージを進めると開く" % label if not Regions.is_hidden(id) else "ステージ %s\n記憶のかけらを集めると開く" % label
			return
		_info.text = "ステージ %s　%s（%d×%d）　目標 %dターン" % [label, s.name, s.size.x, s.size.y, s.par]
		# 挑戦は、一度クリアすると見える
		if progress.cleared(id):
			_info.text += "\n%s挑戦：%s" % ["◎ " if progress.challenges.has(id) else "", Challenges.text(Challenges.of(id))]
	b.mouse_entered.connect(tell)
	b.focus_entered.connect(tell)
	if id == Regions.continue_id(progress):
		b.set_meta("focus_first", true)
	b.pressed.connect(func(): Sfx.play("ui_click"); stage_chosen.emit(i))
	return b

func _refresh_stages() -> void:
	_clear(_region_tabs)
	var names: Array = Regions.LIST.map(func(r): return r["name"]) + Regions.LATER
	for r in names.size():
		var b := Button.new()
		UiText.style_button(b)
		b.custom_minimum_size = Vector2(46, 0)
		b.focus_mode = Control.FOCUS_NONE
		var open_ := Regions.region_open(progress, r)
		b.text = names[r] if open_ else "？？？"
		b.disabled = not open_
		if r == region:
			b.modulate = GOLD
		b.pressed.connect(func(): Sfx.play("ui_click"); region = r; _refresh_stages())
		_region_tabs.add_child(b)
	_clear(_grid)
	_clear(_hidden_row)
	var reg: Dictionary = Regions.LIST[region]
	var total := 0
	for id in reg["stages"]:
		var s := StageData.load_file("res://stages/%s.json" % id)
		_grid.add_child(_stage_button(id, 50, s))
		if progress.cleared(id):
			total += Progress.stars(progress.best[id], s.best, s.par)
	var shards := Regions.shard_count(progress, region)
	for k in reg["hidden"].size():
		var id: String = reg["hidden"][k]
		var b := _stage_button(id, 128)
		if b.disabled:
			b.text = "%s\n記憶のかけら %d個で開く" % [Regions.label(id), reg["need"][k]]
		_hidden_row.add_child(b)
	var dares: int = (reg["stages"] + reg["hidden"]).filter(func(id): return progress.challenges.has(id)).size()
	_region_info.text = "地方%d　★ %d / 30　　記憶のかけら ◆ %d / 10　　挑戦 ◎ %d / %d" % [region + 1, total, shards, dares, reg["stages"].size() + reg["hidden"].size()]
	if Regions.all_stars(progress):
		_stages_crown.text = "★ 完全制覇！"
		_stages_crown.modulate = GOLD
	elif Regions.all_cleared(progress):
		_stages_crown.text = "★ 全クリア！"
		_stages_crown.modulate = GOLD
	elif not progress.best.is_empty():
		_stages_crown.text = "計 ★%d ◆%d" % [Regions.total_stars(progress), Regions.total_shards(progress)]
		_stages_crown.modulate = DIM
	else:
		_stages_crown.text = ""
	_info.text = ""
	_focus_page.call_deferred()

# ---- 図鑑 ----

## 図鑑の説明の幅（右に送る棒の分をあける）
const CODEX_TEXT_W := 114.0

func _build_codex() -> void:
	var p := _page("codex")
	_text(p, Vector2(0, 6), 320, "図鑑", true, GOLD)
	_codex_tabs = HBoxContainer.new()
	_codex_tabs.add_theme_constant_override("separation", 1)
	_codex_tabs.position = Vector2(6, 20)
	p.add_child(_codex_tabs)
	_codex_grid = GridContainer.new()
	_codex_grid.columns = 3
	_codex_grid.add_theme_constant_override("h_separation", 3)
	_codex_grid.add_theme_constant_override("v_separation", 2)
	_codex_grid.position = Vector2(6, 36)
	p.add_child(_codex_grid)
	var panel := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.06, 0.07, 0.12, 0.9)
	box.border_color = Color(0.45, 0.5, 0.62)
	box.set_border_width_all(1)
	panel.add_theme_stylebox_override("panel", box)
	panel.position = Vector2(184, 22)
	panel.size = Vector2(130, 136)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(panel)
	_codex_group = _text(p, Vector2(186, 26), 126, "", false, DIM)
	_codex_name = _text(p, Vector2(186, 38), 126, "", true, GOLD)
	_codex_hint = _text(p, Vector2(186, 78), 126, "ドラッグで回す", false, DIM)
	# 説明が長いときは、ホイールで送れるようにする
	_codex_scroll = ScrollContainer.new()
	_codex_scroll.position = Vector2(188, 90)
	_codex_scroll.size = Vector2(124, 66)
	_codex_scroll.custom_minimum_size = Vector2(124, 66)
	_codex_scroll.clip_contents = true
	_codex_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(_codex_scroll)
	_codex_text = UiText.label()
	_codex_text.custom_minimum_size = Vector2(CODEX_TEXT_W, 0)
	_codex_text.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_codex_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_codex_scroll.add_child(_codex_text)
	_codex_cam = StackCamera.new()
	_codex_cam.key_turn = false
	add_child(_codex_cam)
	_codex_holder = Node2D.new()
	_codex_holder.position = Vector2(89, -14)  # 画面の (249, 76) あたりに描く
	p.add_child(_codex_holder)
	_back_button(p)
	_button(p, "実績", Vector2(80, 162), 50, func(): open("achievements"))

func _refresh_codex() -> void:
	_clear(_codex_tabs)
	for g in Codex.GROUPS.size():
		var t := Button.new()
		UiText.style_button(t)
		t.text = Codex.GROUPS[g]
		t.custom_minimum_size = Vector2(30, 0)
		t.focus_mode = Control.FOCUS_NONE
		if g == codex_group:
			t.modulate = GOLD
		t.pressed.connect(func(): Sfx.play("ui_click"); codex_group = g; _refresh_codex())
		_codex_tabs.add_child(t)
	_clear(_codex_grid)
	# 名前が長い分類（ぬしの名前など）は2列にして、右の説明の欄にかぶらないようにする
	var longest := 0
	for id in Codex.ENTRIES:
		if Codex.group(id) == codex_group:
			longest = maxi(longest, Codex.entry_name(id).length())
	_codex_grid.columns = 3 if longest <= 4 else 2
	var first := ""
	for id in Codex.ENTRIES:
		if Codex.group(id) != codex_group:
			continue
		var b := Button.new()
		UiText.style_button(b)
		b.custom_minimum_size = Vector2(54, 0)
		b.focus_mode = Control.FOCUS_NONE
		if progress.has_seen(id):
			b.text = Codex.entry_name(id)
			# 重ねると見られる。クリックで選ぶと、ボタンから外れてもそれを出したまま（説明を送りに行ける）
			b.mouse_entered.connect(func(): _show_entry(id))
			b.mouse_exited.connect(func(): _show_entry(_codex_pick))
			b.focus_entered.connect(func(): _show_entry(id))
			b.pressed.connect(func(): _codex_pick = id; _show_entry(id); _mark_codex_pick())
			if first == "":
				first = id
		else:
			b.text = "？？？"
			b.disabled = true
		b.set_meta("id", id)
		_codex_grid.add_child(b)
	_codex_pick = first
	_show_entry(first)
	_mark_codex_pick()
	_focus_page.call_deferred()

## 図鑑でクリックして選んだことにする（画面の確認とテスト）。
func pick_codex(id: String) -> void:
	_codex_pick = id
	_show_entry(id)
	_mark_codex_pick()

## 選んでいるものの名前を金色に。
func _mark_codex_pick() -> void:
	for b in _codex_grid.get_children():
		b.modulate = GOLD if b.get_meta("id", "") == _codex_pick and _codex_pick != "" else Color.WHITE

func _show_entry(id: String) -> void:
	_codex_scroll.scroll_vertical = 0
	if _codex_sprite != null:
		_codex_sprite.free()
		_codex_sprite = null
	if id == "":
		_codex_group.text = Codex.GROUPS[codex_group]
		_codex_name.text = ""
		_codex_hint.visible = false
		_codex_text.text = "まだ何も見ていない"
		return
	_codex_hint.visible = true
	# 大きいぬしは、名前にかからないように少し下へ
	var down := 13.0 if id.begins_with("boss_") else 0.0
	_codex_holder.position.y = -14.0 + down
	_codex_hint.position.y = 78.0 + down
	_codex_scroll.position.y = 90.0 + down
	_codex_scroll.custom_minimum_size.y = 66.0 - down
	_codex_scroll.size.y = 66.0 - down
	_codex_group.text = Codex.GROUPS[Codex.group(id)]
	_codex_name.text = Codex.entry_name(id)
	_codex_text.text = Codex.text(id)
	var s := StackSprite.new()
	s.camera = _codex_cam
	s.voxel_scale = 0.5
	var model := codex_model(id)
	if model == null:
		return
	s.set_model(model)
	s.outline_color = PuzzleBoard.OUTLINE
	s.always_redraw = true
	s.world_pos = Vector2.ZERO
	s.base_height = 0
	_codex_holder.add_child(s)
	_codex_sprite = s

static func codex_model(id: String) -> VoxelModel:
	match id:
		"flag":
			return PuzzleProps.flag()
		"water", "lift", "crumble":
			return PuzzleProps.tile(id)
		"plate":
			return Props.plate(false)
		"gate":
			return Props.bars()
		"crystal":
			return Props.crystal(true)
		"teleport":
			return PuzzleProps.teleport(0)
		"spring":
			return PuzzleProps.spring()
		"platform":
			return PuzzleProps.platform()
		"ice":
			return PuzzleProps.ice()
		"mirror":
			return PuzzleProps.mirror("/")
		"crate":
			return PuzzleProps.crate()
		"slime", "archer", "boar", "wolf", "turtle", "shadow":
			return PuzzleBoard.enemy_model(id)
		"boss_boar", "boss_archer", "boss_wolf", "boss_turtle", "boss_shadow":
			return PuzzleBoard.enemy_model(id.trim_prefix("boss_"), true)
		"slope":
			return PuzzleProps.slope()
		"magnet":
			return PuzzleProps.magnet(true)
		"rope", "spare", "shard":
			return PuzzleProps.item_model(id)
		"ironball":
			return HeroModel.ball_model("ball_1")
		"ladder":
			return PuzzleProps.ladder_item()
	return null

# ---- 実績（2026-12-24） ----

var _ach_list: GridContainer
var _ach_count: Label

func _build_achievements() -> void:
	var p := _page("achievements")
	_text(p, Vector2(0, 6), 320, "実績", true, GOLD)
	_ach_count = _text(p, Vector2(214, 8), 98, "", false, DIM)
	_ach_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(8, 24)
	scroll.size = Vector2(304, 134)
	scroll.custom_minimum_size = Vector2(304, 134)
	scroll.clip_contents = true
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(scroll)
	_ach_list = GridContainer.new()
	_ach_list.columns = 1
	_ach_list.add_theme_constant_override("v_separation", 2)
	scroll.add_child(_ach_list)
	_button(p, "もどる（Esc）", Vector2(6, 162), 70, func(): open("codex"))

func _refresh_achievements() -> void:
	_clear(_ach_list)
	var got := Achievements.earned(progress)
	_ach_count.text = "%d / %d" % [got.size(), Achievements.LIST.size()]
	for a in Achievements.LIST:
		var on: bool = got.has(a["id"])
		# 押しても何も起きないが、矢印とパッドで一覧を送れるようにボタンにする
		var b := Button.new()
		UiText.style_button(b)
		b.custom_minimum_size = Vector2(292, 0)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text = "%s %s　%s" % ["★" if on else "☆", a["name"], a["text"]]
		b.modulate = Color(1, 0.92, 0.6) if on else Color(0.72, 0.75, 0.82)
		_ach_list.add_child(b)

# ---- やりこみ（2026-12-24。試練の箱庭・勝ち抜き・鉄球の見た目・遊んだ記録） ----

const EXTRA_TABS := ["試練の箱庭", "勝ち抜き", "鉄球", "記録"]
## 見ているタブ（EXTRA_TABS の番号）
var extra_tab := 0
var _extra_tabs: HBoxContainer
var _extra_body: Control
var _extra_info: Label
var _extra_note: Label
## 鉄球のタブで回して見せる鉄球
var _extra_ball: StackSprite

func _build_extra() -> void:
	var p := _page("extra")
	_text(p, Vector2(0, 4), 320, "やりこみ", true, GOLD)
	_extra_note = _text(p, Vector2(214, 6), 100, "", false, DIM)
	_extra_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_extra_tabs = HBoxContainer.new()
	_extra_tabs.add_theme_constant_override("separation", 2)
	_extra_tabs.position = Vector2(4, 20)
	_extra_tabs.size = Vector2(312, 0)
	_extra_tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(_extra_tabs)
	_extra_body = Control.new()
	_extra_body.size = Vector2(320, 180)
	_extra_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(_extra_body)
	_extra_info = _text(p, Vector2(20, 136), 280, "", false, DIM)
	_extra_info.size = Vector2(280, 22)
	_back_button(p)

func _refresh_extra() -> void:
	_clear(_extra_tabs)
	for i in EXTRA_TABS.size():
		var b := _button(_extra_tabs, EXTRA_TABS[i], Vector2.ZERO, 58, func(): extra_tab = i; _refresh_extra())
		if i == extra_tab:
			b.modulate = GOLD
	_clear(_extra_body)
	_extra_ball = null
	_extra_info.text = ""
	_extra_note.text = "達成率 %d％" % Extras.percent(progress)
	match extra_tab:
		0:
			_extra_trials()
		1:
			_extra_runs()
		2:
			_extra_balls()
		_:
			_extra_records()
	_focus_page.call_deferred()

## b にカーソルを重ねるか、キーで選ぶと、下に説明を出す。
func _extra_tell(b: Button, text: String) -> void:
	var tell := func(): _extra_info.text = text
	b.mouse_entered.connect(tell)
	b.focus_entered.connect(tell)

func _extra_trials() -> void:
	var n := Challenges.count(progress)
	_text(_extra_body, Vector2(0, 38), 320, "達成した挑戦 ◎ %d / %d　　%d個ごとに1面開く" % [n, Challenges.total(), Extras.TRIAL_STEP], false, DIM)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 2)
	grid.position = Vector2(29, 52)
	_extra_body.add_child(grid)
	var fresh := false
	for id in Regions.TRIALS:
		var b := Button.new()
		UiText.style_button(b)
		b.custom_minimum_size = Vector2(50, 18)
		b.focus_mode = Control.FOCUS_NONE
		var num := str(Regions.TRIALS.find(id) + 1)
		if not Extras.trial_open(progress, id):
			b.text = "%s　？" % num
			b.disabled = true
			b.tooltip_text = "挑戦を%d個達成すると開く" % Extras.trial_need(id)
		else:
			var s := StageData.load_file("res://stages/%s.json" % id)
			var st := Progress.stars(progress.best[id], s.best, s.par) if progress.cleared(id) else 0
			b.text = "%s %s" % [num, "★".repeat(st) + "☆".repeat(3 - st) if st > 0 else "NEW"]
			_extra_tell(b, "試練%s　%s（%d×%d）\n目標 %dターン" % [num, s.name, s.size.x, s.size.y, s.par])
			if st == 0 and not fresh:
				fresh = true
				b.set_meta("focus_first", true)
			b.pressed.connect(func(): Sfx.play("ui_click"); stage_chosen.emit(stage_ids.find(id)))
		grid.add_child(b)
	if n < Extras.trial_need(Regions.TRIALS[-1]):
		_extra_info.text = "挑戦は、クリアした面に1つずつある条件。\nステージを選ぶ画面で確かめられる。"

func _extra_runs() -> void:
	_text(_extra_body, Vector2(0, 38), 320, "続けて挑む。戻す・やり直すは使えず、%d回失敗でおわり" % Marathon.LIVES, false, DIM)
	var y := 52.0
	for c in Marathon.courses():
		var open_ := Marathon.open(progress, c)
		var best := Marathon.best_total(c) if open_ else 0
		var rec: Dictionary = progress.runs.get(c["id"], {})
		var text: String = "%s（%d面）" % [c["name"], c["stages"].size()] if open_ else "？？？"
		if not rec.is_empty():
			text += "　%dターン・失敗 %d回%s" % [rec["turns"], rec["miss"], "　★無傷" if rec["miss"] == 0 else ""]
		elif open_:
			text += "　まだ勝ち抜いていない"
		var b := _button(_extra_body, text, Vector2(29, y), 262, func(): run_chosen.emit(c["id"]))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = not open_
		if open_:
			_extra_tell(b, "目標ターン数の中でクリアしていく。\n全部の面が最短なら、合わせて %dターン" % best)
		y += 14.0
	_extra_info.text = "地方のぬしを倒すと、その地方に挑める。\nぬし5連戦は、最後のぬしを倒すと開く。"

func _extra_balls() -> void:
	var use := Extras.ball_in_use(progress)
	_text(_extra_body, Vector2(0, 38), 320, "鉄球の見た目を選ぶ（強さは同じ）", false, DIM)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 2)
	grid.position = Vector2(20, 52)
	_extra_body.add_child(grid)
	_extra_ball = StackSprite.new()
	_extra_ball.camera = _codex_cam
	_extra_ball.voxel_scale = 0.5
	_extra_ball.always_redraw = true
	_extra_ball.outline_color = PuzzleBoard.OUTLINE
	_extra_ball.set_model(HeroModel.ball_model(use))
	var holder := Node2D.new()
	holder.position = Vector2(277, 84) - StackCamera.SCREEN_CENTER * 2.0
	holder.scale = Vector2(2, 2)
	_extra_body.add_child(holder)
	holder.add_child(_extra_ball)
	for ball in Extras.BALLS:
		var open_ := Extras.ball_open(progress, ball)
		var b := _button(grid, ball["name"] if open_ else Extras.ball_short(ball), Vector2.ZERO, 74, func(): ball_chosen.emit(ball["id"]); _refresh_extra())
		if ball["id"] == use:
			b.modulate = GOLD
			b.set_meta("focus_first", true)
		if not open_:
			# 押せないが、開く条件はボタンに短く、重ねると下に出す
			b.disabled = true
			_extra_tell(b, Extras.ball_text(ball) + "と使える")
			continue
		_extra_tell(b, Extras.ball_text(ball))
		var see := func(): if is_instance_valid(_extra_ball): _extra_ball.set_model(HeroModel.ball_model(ball["id"]))
		b.mouse_entered.connect(see)
		b.focus_entered.connect(see)

func _extra_records() -> void:
	_text(_extra_body, Vector2(0, 38), 320, "%s　　達成率 %d％" % [Extras.title(progress), Extras.percent(progress)], true, GOLD)
	var left := PackedStringArray()
	for v in Extras.parts(progress):
		left.append("%s　%d / %d" % v)
	var st := func(k: String) -> int: return int(progress.stats.get(k, 0.0))
	var right := PackedStringArray(["遊んだ時間　%s" % Extras.time_text(progress.stats.get("secs", 0.0)), "進めたターン　%d" % st.call("turns"),
		"鉄球を落とした　%d回" % st.call("drops"), "倒した敵　%d体" % st.call("kills"), "クリア　%d回" % st.call("clears"), "失敗　%d回" % st.call("fails")])
	for i in 2:
		var l := _text(_extra_body, Vector2(28 + i * 140, 58), 128, "\n".join([left, right][i]), false, Color(0.92, 0.94, 1.0))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.add_theme_constant_override("line_spacing", 2)
	var next := ""
	for t in Extras.TITLES:
		if t[0] > Extras.percent(progress):
			next = "次の称号は、達成率 %d％で" % t[0]
			break
	_extra_info.text = next

# ---- カスタム ----

var _custom_list: VBoxContainer

func _build_custom() -> void:
	var p := _page("custom")
	_text(p, Vector2(0, 4), 320, "カスタム", true, GOLD)
	_text(p, Vector2(0, 20), 320, "作ったステージ（新しい順）。クリップボードで共有できる。", false, DIM)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(10, 34)
	scroll.size = Vector2(300, 100)
	scroll.custom_minimum_size = Vector2(300, 100)
	scroll.clip_contents = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(scroll)
	_custom_list = VBoxContainer.new()
	_custom_list.add_theme_constant_override("separation", 2)
	scroll.add_child(_custom_list)
	_custom_info = _text(p, Vector2(10, 136), 300, "", false, DIM)
	_custom_msg = _text(p, Vector2(10, 149), 300, "", false, GOLD)
	_back_button(p)
	_button(p, "貼付で読込", Vector2(174, 162), 72, _import_custom)
	_button(p, "作る", Vector2(250, 162), 64, func(): custom_edit.emit(""))

func _custom_theme_name(t: String) -> String:
	for item in StageEdit.THEMES:
		if item[0] == t:
			return item[1]
	return StageEdit.THEMES[0][1]

func _refresh_custom() -> void:
	_clear(_custom_list)
	_custom_info.text = ""
	var list := CustomStages.list()
	if list.is_empty():
		var l := UiText.label()
		l.text = "まだない。「作る」か「貼付で読込」で始めよう。"
		l.modulate = DIM
		_custom_list.add_child(l)
	for item in list:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 2)
		var l := UiText.label()
		var mine: String = " 自分%d" % progress.best["custom/" + item["id"]] if progress.best.has("custom/" + item["id"]) else ""
		l.text = "%s(%d×%d) 最短%d%s" % [item["name"], item["size"], item["size"], item["best"], mine]
		l.custom_minimum_size = Vector2(132, 0)
		l.clip_text = true
		row.add_child(l)
		var id: String = item["id"]
		var sname: String = item["name"]
		var detail := "%s（%d×%d・%s）最短%d・目標%d%s" % [
			sname, item["size"], item["size"], _custom_theme_name(str(item.get("theme", "grass"))),
			item["best"], int(item.get("par", 20)), mine]
		var show_detail := func(): _custom_info.text = detail
		var b_play := _button(row, "遊ぶ", Vector2.ZERO, 28, func(): custom_play.emit(id))
		var b_edit := _button(row, "直す", Vector2.ZERO, 28, func(): custom_edit.emit(id))
		var b_share := _button(row, "共有", Vector2.ZERO, 28, func(): _export_custom(id))
		var del_btn := _button(row, "削除？" if _custom_del_id == id else "消す", Vector2.ZERO, 42, func(): _delete_custom(id, sname))
		for b: Button in [b_play, b_edit, b_share, del_btn]:
			b.mouse_entered.connect(show_detail)
			b.focus_entered.connect(show_detail)
		if _custom_del_id == id:
			del_btn.modulate = Color("ff7a7a")
			del_btn.set_meta("focus_first", true)
		_custom_list.add_child(row)
	_focus_page.call_deferred()

func _export_custom(id: String) -> void:
	var d := CustomStages.load_dict(id)
	if d.is_empty():
		Sfx.play("miss")
		return
	DisplayServer.clipboard_set(CustomStages.export_code(d))
	_custom_del_id = ""
	_custom_msg.modulate = GOLD
	_custom_msg.text = "「%s」をクリップボードにコピーした" % d.get("name", id)
	_refresh_custom()

func _import_custom() -> void:
	var d := CustomStages.import_code(DisplayServer.clipboard_get())
	if d.is_empty():
		Sfx.play("miss")
		_custom_msg.modulate = Color("ff9f7a")
		_custom_msg.text = "クリップボードに有効なステージデータがない"
		return
	CustomStages.save(d)
	_custom_del_id = ""
	_custom_msg.modulate = GOLD
	_custom_msg.text = "「%s」をクリップボードから読み込んだ" % d["name"]
	_refresh_custom()

func _delete_custom(id: String, stage_name: String) -> void:
	if _custom_del_id != id:
		_custom_del_id = id
		_custom_msg.modulate = Color("ff9f7a")
		_custom_msg.text = "もう一度押すと「%s」を消す" % stage_name
		_refresh_custom()
		return
	CustomStages.remove(id)
	_custom_del_id = ""
	_custom_msg.modulate = DIM
	_custom_msg.text = "「%s」を消した" % stage_name
	_refresh_custom()

# ---- 瞳の記憶 ----

func _build_memories() -> void:
	var p := _page("memories")
	_text(p, Vector2(0, 4), 320, "瞳の記憶", true, GOLD)
	_memory_tabs = HBoxContainer.new()
	_memory_tabs.add_theme_constant_override("separation", 2)
	_memory_tabs.position = Vector2(4, 20)
	_memory_tabs.size = Vector2(312, 0)
	_memory_tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(_memory_tabs)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(14, 38)
	scroll.size = Vector2(296, 120)
	scroll.custom_minimum_size = Vector2(296, 120)
	scroll.clip_contents = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(scroll)
	_memory_text = UiText.label()
	_memory_text.custom_minimum_size = Vector2(284, 0)
	_memory_text.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	scroll.add_child(_memory_text)
	_button(p, "もどる（Esc）", Vector2(6, 162), 70, func(): open("stages"))

func _refresh_memories() -> void:
	_clear(_memory_tabs)
	for r in Regions.LIST.size():
		var b := Button.new()
		UiText.style_button(b)
		b.custom_minimum_size = Vector2(46, 0)
		b.focus_mode = Control.FOCUS_NONE
		var open_ := Regions.region_open(progress, r)
		b.text = Regions.LIST[r]["name"] if open_ else "？？？"
		b.disabled = not open_
		if r == memory_region:
			b.modulate = GOLD
		b.pressed.connect(func(): Sfx.play("ui_click"); memory_region = r; _refresh_memories())
		_memory_tabs.add_child(b)
	var n := Regions.shard_count(progress, memory_region)
	var lines := [Memories.intro(memory_region), ""]
	for k in range(1, 11):
		lines.append(("%d. " % k) + (Memories.scene(memory_region, k) if k <= n else "？？？（記憶のかけらを集めると戻る）"))
	_memory_text.text = "\n".join(lines)
	_focus_page.call_deferred()

# ---- 設定 ----

func _build_settings() -> void:
	var p := _page("settings")
	_text(p, Vector2(0, 8), 320, "設定", true, GOLD)
	var names := ["なし", "小", "中", "大"]
	_text(p, Vector2(40, 23), 70, "BGM", false, DIM)
	for i in 4:
		var b := _button(p, names[i], Vector2(120 + i * 34, 21), 30, func(): progress.bgm = i; _apply_settings())
		_bgm_buttons.append(b)
	_text(p, Vector2(40, 39), 70, "効果音", false, DIM)
	for i in 4:
		var b := _button(p, names[i], Vector2(120 + i * 34, 37), 30, func(): progress.sfx = i; _apply_settings())
		_sfx_buttons.append(b)
	_text(p, Vector2(40, 55), 70, "カメラ感度", false, DIM)
	var sens_names := ["0.5倍", "1倍", "1.5倍", "2倍"]
	for i in 4:
		var b := _button(p, sens_names[i], Vector2(120 + i * 40, 53), 36, func(): progress.cam_sens = i; _apply_settings())
		_cam_sens_buttons.append(b)
	_text(p, Vector2(40, 71), 70, "動きの速さ", false, DIM)
	var sp_names := ["ふつう", "はやい"]
	for i in 2:
		var b := _button(p, sp_names[i], Vector2(120 + i * 48, 69), 44, func(): progress.anim_speed = i; _apply_settings())
		_speed_buttons.append(b)
	_text(p, Vector2(40, 87), 70, "演出", false, DIM)
	var gfx_names := ["ふつう", "リッチ"]
	for i in 2:
		var b := _button(p, gfx_names[i], Vector2(120 + i * 48, 85), 44, func(): progress.gfx_quality = i; _apply_settings())
		_gfx_buttons.append(b)
	_text(p, Vector2(40, 103), 70, "全画面", false, DIM)
	_full_button = _button(p, "", Vector2(120, 101), 54, func(): progress.fullscreen = not progress.fullscreen; _apply_settings())
	# Godot エディタの「ゲーム」タブの中で動いているときは、全画面にできない
	_full_note = _text(p, Vector2(180, 103), 130, "エディタ内は不可", false, Color("ff9f7a"))
	_full_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_text(p, Vector2(40, 119), 70, "操作", false, DIM)
	_button(p, "キーの割り当て", Vector2(120, 117), 90, func(): open("keys"))
	_settings_note = _text(p, Vector2(0, 136), 320, "カメラは右ドラッグ（パッドは LB・RB）で回す。\n操作の説明は、遊んでいる画面で %s を押すと出る。" % KeyBinds.label("controls"), false, DIM)
	_settings_note.size = Vector2(320, 24)
	_back_button(p)

# ---- キーの割り当て（2026-11-29、#195 ボタン設定） ----

const KEY_ROWS := 9
const KEY_Y := 20.0
const KEY_ROW_H := 13.0
const KEY_COL_W := 152.0
const KEY_NAME_W := 70.0
const KEY_SLOT_W := 38.0
const PAD_LINES := [
	"十字キー・左スティック　歩く（LT を押しながらで向きだけ）",
	"A　鉄球を落とす（LT＋A で真下に落とす）　B　1手戻す",
	"X　はしご・縄・浮き足場から降りる　Back　やり直す",
	"Y　敵・仕掛け表示　LB・RB　カメラを回す　RT　近く／全体",
	"右スティックを押す　ポイント　左スティックを押す　ヒント",
	"Start　ステージを選ぶ画面へ　メニューは十字キーと A・B",
]

func _build_keys() -> void:
	var p := _page("keys")
	_text(p, Vector2(0, 6), 320, "キーの割り当て", true, GOLD)
	var ids := KeyBinds.ids()
	for n in ids.size():
		var a: String = ids[n]
		var col := n / KEY_ROWS
		var row := n % KEY_ROWS
		var x := 8.0 + col * KEY_COL_W
		var y := KEY_Y + row * KEY_ROW_H
		var name_l := UiText.label()
		name_l.text = KeyBinds.title(a)
		name_l.position = Vector2(x, y + 1)
		name_l.size = Vector2(KEY_NAME_W, 12)
		name_l.clip_text = true
		name_l.modulate = DIM
		name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(name_l)
		var slots: Array = []
		for k in KeyBinds.SLOTS:
			var b := _button(p, "", Vector2(x + KEY_NAME_W + k * (KEY_SLOT_W + 2), y), KEY_SLOT_W, func(): wait_key(a, k))
			b.clip_text = true
			for st in ["normal", "hover", "pressed", "disabled"]:
				var sb: StyleBoxFlat = b.get_theme_stylebox(st).duplicate()
				sb.content_margin_top = 0
				sb.content_margin_bottom = 0
				b.add_theme_stylebox_override(st, sb)
			slots.append(b)
		_key_buttons[a] = slots
	_key_note = _text(p, Vector2(0, 138), 320, "", false, DIM)
	_pad_list = UiText.label()
	_pad_list.position = Vector2(14, 26)
	_pad_list.size = Vector2(292, 110)
	_pad_list.custom_minimum_size = Vector2(292, 0)
	_pad_list.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_pad_list.text = "\n".join(PAD_LINES)
	_pad_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pad_list.visible = false
	p.add_child(_pad_list)
	_button(p, "もどる（Esc）", Vector2(6, 162), 70, func(): open("settings"))
	_button(p, "パッド", Vector2(166, 162), 60, func(): _pad_shown = not _pad_shown; _refresh_keys(); _focus_page.call_deferred())
	_keys_reset_button = _button(p, "はじめに戻す", Vector2(230, 162), 84, func(): reset_keys())

func _refresh_keys() -> void:
	for a in _key_buttons:
		for k in KeyBinds.SLOTS:
			var b: Button = _key_buttons[a][k]
			b.visible = not _pad_shown
			var waiting: bool = a == _wait_action and k == _wait_slot
			b.text = "？" if waiting else KeyBinds.key_name(progress.keys.key_at(a, k))
			b.modulate = GOLD if waiting else Color.WHITE
	for c in _pages["keys"].get_children():
		if c is Label and c != _key_note and c != _pad_list and c.position.y >= KEY_Y and c.position.y < KEY_Y + KEY_ROWS * KEY_ROW_H:
			c.visible = not _pad_shown
	_pad_list.visible = _pad_shown
	_keys_reset_button.visible = not _pad_shown
	if _pad_shown:
		_key_note.text = "ゲームパッドのボタン（変えられない）"
	elif _wait_action != "":
		_key_note.text = "「%s」のキーを押す（Esc でやめる・Delete で外す）" % KeyBinds.title(_wait_action)
	else:
		_key_note.text = "欄を選んで（クリックか Enter）、新しいキーを押す。\nほかの動作と同じキーなら入れかわる。Esc・Enter・F11・Shift は変えられない"
	_key_note.size = Vector2(320, 24)

## action の slot 番目の欄で、次に押すキーを待つ。
func wait_key(action: String, slot: int) -> void:
	_wait_action = action
	_wait_slot = slot
	_refresh_keys()

func waiting_key() -> bool:
	return _wait_action != ""

## 待っている欄にキーを入れる（Esc やめる・Delete 外す）。入れられなければ音だけ。
func press_key(key: int) -> void:
	if _wait_action == "":
		return
	if key == KEY_ESCAPE:
		Sfx.play("ui_close")
	elif key == KEY_DELETE:
		if not progress.keys.clear(_wait_action, _wait_slot):
			Sfx.play("miss")
	elif progress.keys.assign(_wait_action, _wait_slot, key):
		Sfx.play("ui_click")
	else:
		Sfx.play("miss")
	_wait_action = ""
	_wait_slot = -1
	progress.keys.apply()
	settings_changed.emit()
	_refresh_keys()

func reset_keys() -> void:
	progress.keys.reset()
	progress.keys.apply()
	settings_changed.emit()
	_refresh_keys()

func _highlight_row(buttons: Array, selected: int) -> void:
	for i in buttons.size():
		var b: Button = buttons[i]
		b.modulate = GOLD if i == selected else Color.WHITE

func _refresh_settings() -> void:
	_highlight_row(_sfx_buttons, progress.sfx)
	_highlight_row(_bgm_buttons, progress.bgm)
	_highlight_row(_cam_sens_buttons, progress.cam_sens)
	_highlight_row(_speed_buttons, progress.anim_speed)
	_highlight_row(_gfx_buttons, progress.gfx_quality)
	_full_button.text = "オン" if progress.fullscreen else "オフ"
	_full_note.visible = Engine.is_embedded_in_editor() or embedded_note
	_settings_note.text = "カメラは右ドラッグ（パッドは LB・RB）で回す。\n操作の説明は、遊んでいる画面で %s を押すと出る。" % KeyBinds.label("controls")

func _apply_settings() -> void:
	Sfx.level = progress.sfx
	Bgm.level = progress.bgm
	_refresh_settings()
	settings_changed.emit()

# ---- 開く・閉じる ----

func open(page_id: String) -> void:
	page = page_id
	visible = true
	_shade.color.a = 0.08 if page_id == "title" else 0.55
	for k in _pages:
		_pages[k].visible = k == page_id
	match page_id:
		"stages":
			_refresh_stages()
		"memories":
			_refresh_memories()
		"custom":
			_custom_del_id = ""
			if _custom_msg:
				_custom_msg.text = ""
			_refresh_custom()
		"codex":
			_codex_drag = false
			if _codex_cam != null:
				_codex_cam.sensitivity = Progress.camera_sensitivity_scale(progress.cam_sens)
			_refresh_codex()
		"achievements":
			_refresh_achievements()
		"extra":
			_refresh_extra()
		"settings":
			_refresh_settings()
		"keys":
			_wait_action = ""
			_refresh_keys()
		"title":
			_refresh_title()
		"ending":
			_refresh_ending()
	_focus_page.call_deferred()

## 開いているページで、矢印と Enter（パッドの十字と A）で選べるようにする。押せないボタンは飛ばす。
## はじめに選ぶのは、印（focus_first）のあるボタンか、一番上のボタン（もどるのボタンは後回し）。
func _focus_page() -> void:
	if not visible or not _pages.has(page):
		return
	var list: Array = []
	_collect_buttons(_pages[page], list)
	var owner_ := get_viewport().gui_get_focus_owner()
	var first: Button = null
	var marked: Button = null
	for b: Button in list:
		if b.disabled or not b.is_visible_in_tree():
			b.focus_mode = Control.FOCUS_NONE
			continue
		PuzzleHud.focusable(b)
		if b.has_meta("focus_first"):
			marked = b
		if first == null and not b.text.begins_with("もどる"):
			first = b
	if owner_ != null and owner_ is Button and list.has(owner_) and owner_.is_visible_in_tree():
		return
	var pick := marked if marked != null else first
	if pick != null:
		pick.grab_focus()

func _collect_buttons(node: Node, out: Array) -> void:
	for c in node.get_children():
		if c is Button:
			out.append(c)
		_collect_buttons(c, out)

## 今のページを書き直す（設定が外から変わったとき）。
func refresh() -> void:
	if visible:
		open(page)

func close() -> void:
	visible = false

## Esc：はじめの画面へ戻る。はじめの画面なら false。
func back() -> bool:
	if page == "title":
		return false
	open({"memories": "stages", "keys": "settings", "achievements": "codex"}.get(page, "title"))
	return true

func _process(delta: float) -> void:
	if _codex_spin_wait > 0.0:
		_codex_spin_wait = maxf(0.0, _codex_spin_wait - delta)
	if visible and page == "extra" and _codex_cam != null:
		_codex_cam.angle = wrapf(_codex_cam.angle + delta * 0.8, -PI, PI)
	if visible and page == "codex" and _codex_cam != null and not _codex_drag and _codex_spin_wait <= 0.0:
		_codex_cam.angle = wrapf(_codex_cam.angle + delta * 0.8, -PI, PI)
	if visible and page == "ending":
		_ending_t += delta
		_show_ending_lines(_ending_lines())

## 子をすべて外して消す。押されたボタンが自分の入れ物を作り直すことがあるので、すぐには消さない（queue_free）。
func _clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()
