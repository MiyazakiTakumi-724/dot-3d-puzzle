class_name PuzzleMenus
extends CanvasLayer
## はじめの画面（2026-11-27）：スタート（ステージを選ぶ）・カスタム（準備中）・図鑑・設定。後ろでは箱庭がゆっくり回る。
## main.gd が open() でページを開き、ステージを選ぶと stage_chosen が来る。

signal stage_chosen(index: int)
signal settings_changed

const GOLD := Color("ffd23f")
const DIM := Color(0.8, 0.83, 0.9)
const PAGES := ["title", "stages", "codex", "settings"]

var progress: Progress
var stage_ids: Array = []
var page := "title"
var _root: Control
var _pages := {}
var _grid: GridContainer
var _info: Label
var _codex_grid: GridContainer
var _codex_name: Label
var _codex_text: Label
var _codex_group: Label
var _codex_cam: StackCamera
var _codex_holder: Node2D
var _codex_sprite: StackSprite
var _sfx_buttons: Array = []
var _full_button: Button

func _ready() -> void:
	layer = 3
	_root = Control.new()
	_root.size = Vector2(320, 180)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.04, 0.08, 0.45)
	shade.size = Vector2(320, 180)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(shade)
	_build_title()
	_build_stages()
	_build_codex()
	_build_settings()

func _page(name: String) -> Control:
	var c := Control.new()
	c.size = Vector2(320, 180)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(c)
	_pages[name] = c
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

func _build_title() -> void:
	var p := _page("title")
	_text(p, Vector2(0, 26), 320, "箱庭の鉄球", true, GOLD)
	_text(p, Vector2(0, 42), 320, "高さと敵の動きを読む、ターン制の箱庭パズル（試作）", false, DIM)
	_button(p, "スタート", Vector2(120, 66), 80, func(): open("stages"))
	var custom := _button(p, "カスタム（準備中）", Vector2(120, 86), 80, func(): pass)
	custom.disabled = true
	custom.tooltip_text = "ステージを作って公開したり、ほかの人のステージを遊べるモード（まだ遊べません）"
	_button(p, "図鑑", Vector2(120, 106), 80, func(): open("codex"))
	_button(p, "設定", Vector2(120, 126), 80, func(): open("settings"))

# ---- ステージを選ぶ ----

func _build_stages() -> void:
	var p := _page("stages")
	_text(p, Vector2(0, 8), 320, "ステージを選ぶ", true, GOLD)
	_grid = GridContainer.new()
	_grid.columns = 5
	_grid.add_theme_constant_override("h_separation", 4)
	_grid.add_theme_constant_override("v_separation", 3)
	_grid.position = Vector2(26, 28)
	p.add_child(_grid)
	_info = _text(p, Vector2(80, 158), 234, "", false, DIM)
	_info.size = Vector2(234, 20)
	_back_button(p)

func _refresh_stages() -> void:
	for c in _grid.get_children():
		c.free()
	var total := 0
	for i in stage_ids.size():
		var id: String = stage_ids[i]
		var b := Button.new()
		UiText.style_button(b)
		b.custom_minimum_size = Vector2(50, 28)
		b.focus_mode = Control.FOCUS_NONE
		var open_ := progress.unlocked(stage_ids, i)
		var s := StageData.load_file("res://stages/%s.json" % id)
		if not open_:
			b.text = "%d\n？" % (i + 1)
			b.disabled = true
		elif progress.cleared(id):
			var st := Progress.stars(progress.best[id], s.best, s.par)
			total += st
			b.text = "%d\n%s" % [i + 1, "★".repeat(st) + "☆".repeat(3 - st)]
		else:
			b.text = "%d\nNEW" % (i + 1)
		b.mouse_entered.connect(func(): _info.text = "ステージ %d　%s（%d×%d）\n目標 %dターン" % [i + 1, s.name, s.size.x, s.size.y, s.par])
		b.pressed.connect(func(): Sfx.play("ui_click"); stage_chosen.emit(i))
		_grid.add_child(b)
	_info.text = "★ %d / %d" % [total, stage_ids.size() * 3]

# ---- 図鑑 ----

func _build_codex() -> void:
	var p := _page("codex")
	_text(p, Vector2(0, 6), 320, "図鑑", true, GOLD)
	_text(p, Vector2(4, 20), 168, "遊んだステージに出てきたもの", false, DIM)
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
	_codex_text = UiText.label()
	_codex_text.position = Vector2(189, 90)
	_codex_text.size = Vector2(122, 66)
	_codex_text.custom_minimum_size = Vector2(122, 0)
	_codex_text.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_codex_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(_codex_text)
	_codex_cam = StackCamera.new()
	_codex_cam.key_turn = false
	add_child(_codex_cam)
	_codex_holder = Node2D.new()
	_codex_holder.position = Vector2(89, -14)  # 画面の (249, 76) あたりに描く
	p.add_child(_codex_holder)
	_back_button(p)

func _refresh_codex() -> void:
	for c in _codex_grid.get_children():
		c.free()
	var first := ""
	for id in Codex.ENTRIES:
		var b := Button.new()
		UiText.style_button(b)
		b.custom_minimum_size = Vector2(54, 0)
		b.focus_mode = Control.FOCUS_NONE
		if progress.has_seen(id):
			b.text = Codex.entry_name(id)
			b.mouse_entered.connect(func(): _show_entry(id))
			b.pressed.connect(func(): _show_entry(id))
			if first == "":
				first = id
		else:
			b.text = "？？？"
			b.disabled = true
		_codex_grid.add_child(b)
	_show_entry(first)

func _show_entry(id: String) -> void:
	if _codex_sprite != null:
		_codex_sprite.free()
		_codex_sprite = null
	if id == "":
		_codex_name.text = ""
		_codex_text.text = "まだ何も見ていない"
		return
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
	if ["slime", "archer", "boar"].has(id):
		s.voxel_scale = EnemyModels.DRAW_SCALE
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
		"slime", "archer", "boar":
			return EnemyModels.model(PuzzleBoard.enemy_kind(id))
		"ironball":
			return HeroModel.ball_model(PuzzleBoard.HERO_BALL)
		"ladder":
			return PuzzleProps.ladder_item()
	return null

# ---- 設定 ----

func _build_settings() -> void:
	var p := _page("settings")
	_text(p, Vector2(0, 26), 320, "設定", true, GOLD)
	_text(p, Vector2(40, 58), 70, "効果音", false, DIM)
	var names := ["なし", "小", "中", "大"]
	for i in 4:
		var b := _button(p, names[i], Vector2(120 + i * 34, 56), 30, func(): progress.sfx = i; _apply_settings())
		_sfx_buttons.append(b)
	_text(p, Vector2(40, 82), 70, "全画面", false, DIM)
	_full_button = _button(p, "", Vector2(120, 80), 64, func(): progress.fullscreen = not progress.fullscreen; _apply_settings())
	var note := _text(p, Vector2(0, 110), 320, "カメラは右ドラッグで回す。\n操作の説明は、遊んでいる画面の下に出る。", false, DIM)
	note.size = Vector2(320, 26)
	_back_button(p)

func _refresh_settings() -> void:
	for i in _sfx_buttons.size():
		var b: Button = _sfx_buttons[i]
		b.modulate = GOLD if i == progress.sfx else Color.WHITE
	_full_button.text = "オン" if progress.fullscreen else "オフ"

func _apply_settings() -> void:
	Sfx.level = progress.sfx
	_refresh_settings()
	settings_changed.emit()

# ---- 開く・閉じる ----

func open(name: String) -> void:
	page = name
	visible = true
	for k in _pages:
		_pages[k].visible = k == name
	match name:
		"stages":
			_refresh_stages()
		"codex":
			_refresh_codex()
		"settings":
			_refresh_settings()

func close() -> void:
	visible = false

## Esc：はじめの画面へ戻る。はじめの画面なら false。
func back() -> bool:
	if page == "title":
		return false
	open("title")
	return true

func _process(delta: float) -> void:
	if visible and page == "codex" and _codex_cam != null:
		_codex_cam.angle = wrapf(_codex_cam.angle + delta * 0.8, -PI, PI)
