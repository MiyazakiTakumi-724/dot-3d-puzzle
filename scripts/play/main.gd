extends Node2D
## メインシーン：ステージを選ぶ画面と、遊ぶ画面（PuzzleBoard と PuzzleHud）を切りかえる。
##
## 画面の確認：`godot --path . res://scenes/main.tscn -- --screenshot=out.png --stage=03 --moves=N,E,drop:S --angle=0.6`
## （`--select=0` で0番の敵の動きを出す、`--routes` で全員、`--menu` で選ぶ画面、`--frames=30` で写すまでのフレーム、
##  `--solve` で最短の手順を全部進める、`--unlock` ですべて開ける。写すときは記録を読まず、保存もしない）

var camera: StackCamera
var board: PuzzleBoard
var hud: PuzzleHud
var progress := Progress.new()
var stage_ids: Array = []
var current := 0
var _menu: CanvasLayer
var _menu_grid: GridContainer
var _menu_info: Label
var _shot_path := ""
## 近くで見る（1倍）か、全体を見る（0.5倍）か。ホイールか C で切りかえる
var zoomed_in := true

## 8×8 より広いステージは、はじめは全体を見る。
static func near_default(s: StageData) -> bool:
	return s.size.x < 8

func set_zoom(near: bool) -> void:
	if near == zoomed_in:
		return
	zoomed_in = near
	var z := 1.0 if near else 0.5
	board.scale = Vector2.ONE * z
	board.position = StackCamera.SCREEN_CENTER * (1.0 - z)
	StackSprite.view_extent = 1.0 / z
	Sfx.play("ui_click")

func _ready() -> void:
	Sfx.attach(self)
	camera = StackCamera.new()
	add_child(camera)
	Terrain.add_background(self)
	var atmo := Atmosphere.new()
	add_child(atmo)
	atmo.setup(camera)
	board = PuzzleBoard.new()
	add_child(board)
	board.changed.connect(_on_changed)
	board.finished.connect(_on_finished)
	hud = PuzzleHud.new()
	add_child(hud)
	hud.next_pressed.connect(_next_stage)
	hud.retry_pressed.connect(_retry)
	hud.undo_pressed.connect(_undo)
	hud.menu_pressed.connect(show_menu)
	_build_menu()
	StackCamera.apply_pixel_scale(self)
	PuzzleBoard.warm_models()
	stage_ids = _find_stages()
	if not _screenshot_mode():
		progress.load_file()
	_load_stage(0)
	show_menu()
	_apply_args()

func _screenshot_mode() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--screenshot"):
			return true
	return false

static func _find_stages() -> Array:
	var names := Array(DirAccess.open("res://stages").get_files()).filter(func(n): return n.ends_with(".json"))
	names.sort()
	return names.map(func(n): return n.get_basename())

# ---- ステージ ----

func _load_stage(i: int) -> void:
	current = i
	var s := StageData.load_file("res://stages/%s.json" % stage_ids[i])
	board.setup(camera, s)
	camera.angle = 0.0
	camera.focus = board.center()
	camera.focus_height = 8.0
	hud.show_stage(i + 1, s)
	hud.update_state(board.state)

func start_stage(i: int) -> void:
	_load_stage(i)
	board.demo = false
	camera.angle = -PI / 8  # 少し斜めから（向きが分かりやすい）
	_menu.visible = false
	hud.visible = true
	zoomed_in = not near_default(board.stage)
	set_zoom(near_default(board.stage))
	Sfx.play("ui_open")

func show_menu() -> void:
	zoomed_in = false
	set_zoom(true)
	_load_stage(0)
	board.demo = true
	hud.visible = false
	_menu.visible = true
	_refresh_menu()

func _on_changed() -> void:
	hud.update_state(board.state)
	if board.state.turn > 0:
		hud.show_hint(false)
	if not board.state.result == PuzzleState.Result.PLAYING:
		return
	hud.hide_panel()

func _on_finished(result: int) -> void:
	var st := board.state
	if result == PuzzleState.Result.CLEARED:
		var record := progress.record(stage_ids[current], st.turn)
		if not _screenshot_mode():
			progress.save_file()
		var stars := Progress.stars(st.turn, st.stage.best, st.stage.par)
		hud.show_clear(st.turn, st.stage, stars, record, current + 1 < stage_ids.size())
	elif result == PuzzleState.Result.DEAD:
		# 倒れた姿を少し見せてから
		var at := st
		if not _screenshot_mode():
			await get_tree().create_timer(0.7).timeout
		if board.state == at:
			hud.show_fail(st.dead_reason)
	else:
		hud.show_fail("turns")

func _next_stage() -> void:
	if current + 1 < stage_ids.size():
		start_stage(current + 1)
	else:
		show_menu()

func _retry() -> void:
	board.restart()
	hud.hide_panel()
	Sfx.play("ui_click")

func _undo() -> void:
	if board.undo():
		hud.hide_panel()

# ---- 操作 ----

const MOVE_KEYS := {KEY_W: Vector2.UP, KEY_UP: Vector2.UP, KEY_S: Vector2.DOWN, KEY_DOWN: Vector2.DOWN,
	KEY_A: Vector2.LEFT, KEY_LEFT: Vector2.LEFT, KEY_D: Vector2.RIGHT, KEY_RIGHT: Vector2.RIGHT}

func _unhandled_input(event: InputEvent) -> void:
	if _menu.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode
		if MOVE_KEYS.has(k):
			if hud.panel_open():
				return
			var dir := board.screen_to_dir(MOVE_KEYS[k])
			if event.shift_pressed:
				board.face(dir)
			else:
				board.try_action("move", dir)
		elif k == KEY_SPACE:
			if not hud.panel_open():
				board.drop_front()
		elif k == KEY_F:
			if not hud.panel_open():
				board.ladder_front()
		elif k == KEY_Z:
			_undo()
		elif k == KEY_R:
			_retry()
		elif k == KEY_C:
			set_zoom(not zoomed_in)
		elif k == KEY_H:
			hud.show_hint(not hud.hint_visible())
		elif k == KEY_TAB:
			board.show_all = not board.show_all
			Sfx.play("ui_click")
		elif k == KEY_ESCAPE:
			Sfx.play("ui_close")
			show_menu()
		elif k == KEY_ENTER or k == KEY_KP_ENTER:
			if hud.panel_open() and board.state.result == PuzzleState.Result.CLEARED:
				_next_stage()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not hud.panel_open():
			board.click(board.get_local_mouse_position())
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		set_zoom(event.button_index == MOUSE_BUTTON_WHEEL_UP)

func _process(delta: float) -> void:
	if board.state == null:
		return
	# 広いステージは主人公の方へ少し寄せる（6×6は全体が見える）
	var c := board.center()
	var k := clampf((board.stage.size.x - 6) / 5.0, 0.0, 0.8)
	var target := c.lerp(PuzzleBoard.world(board.state.hero), k)
	if board.demo or not zoomed_in:
		target = c
		k = 0.0
	camera.focus = camera.focus.lerp(target, minf(1.0, delta * 4.0))
	var th := float(board.state.height(board.state.hero)) * StackSprite.LEVEL_PX * k - 2.0
	camera.focus_height = lerpf(camera.focus_height, th, minf(1.0, delta * 4.0))

# ---- ステージを選ぶ画面 ----

func _build_menu() -> void:
	_menu = CanvasLayer.new()
	_menu.layer = 3
	add_child(_menu)
	var root := Control.new()
	root.size = Vector2(320, 180)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu.add_child(root)
	var shade := ColorRect.new()
	shade.color = Color(0.03, 0.04, 0.08, 0.45)
	shade.size = Vector2(320, 180)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	var title := UiText.label(true)
	title.text = "箱庭の鉄球"
	title.position = Vector2(0, 14)
	title.size = Vector2(320, 14)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.modulate = Color("ffd23f")
	root.add_child(title)
	var sub := UiText.label()
	sub.text = "高さとカメラで解く、ターン制の箱庭パズル（試作）"
	sub.position = Vector2(0, 30)
	sub.size = Vector2(320, 12)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.modulate = Color(0.85, 0.88, 0.95)
	root.add_child(sub)
	for l in [title, sub]:
		l.anchor_left = 0.0
		l.anchor_right = 0.0
		l.custom_minimum_size = Vector2(320, 0)
	_menu_grid = GridContainer.new()
	_menu_grid.columns = 5
	_menu_grid.add_theme_constant_override("h_separation", 4)
	_menu_grid.add_theme_constant_override("v_separation", 4)
	_menu_grid.position = Vector2(42, 64)
	root.add_child(_menu_grid)
	_menu_info = UiText.label()
	_menu_info.position = Vector2(0, 150)
	_menu_info.size = Vector2(320, 24)
	_menu_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_info.modulate = Color(0.8, 0.83, 0.9)
	root.add_child(_menu_info)

func _refresh_menu() -> void:
	for c in _menu_grid.get_children():
		c.queue_free()
	var total := 0
	for i in stage_ids.size():
		var id: String = stage_ids[i]
		var b := Button.new()
		UiText.style_button(b)
		b.custom_minimum_size = Vector2(44, 30)
		b.focus_mode = Control.FOCUS_NONE
		var open := progress.unlocked(stage_ids, i)
		var s := StageData.load_file("res://stages/%s.json" % id)
		if not open:
			b.text = "%d\n？" % (i + 1)
			b.disabled = true
		elif progress.cleared(id):
			var st := Progress.stars(progress.best[id], s.best, s.par)
			total += st
			b.text = "%d\n%s" % [i + 1, "★".repeat(st) + "☆".repeat(3 - st)]
		else:
			b.text = "%d\nNEW" % (i + 1)
		b.tooltip_text = "%s（%d×%d）" % [s.name, s.size.x, s.size.y]
		b.mouse_entered.connect(func(): _menu_info.text = "ステージ %d　%s（%d×%d）\n目標 %dターン" % [i + 1, s.name, s.size.x, s.size.y, s.par])
		b.pressed.connect(func(): start_stage(i))
		_menu_grid.add_child(b)
	_menu_info.text = "ステージを選んでください　★ %d / %d" % [total, stage_ids.size() * 3]

# ---- 画面の確認 ----

func _apply_args() -> void:
	var frames := 12
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--screenshot="):
			_shot_path = a.trim_prefix("--screenshot=")
		elif a == "--unlock":
			for id in stage_ids:
				progress.best[id] = 99
			_refresh_menu()
		elif a.begins_with("--stage="):
			start_stage(stage_ids.find(a.trim_prefix("--stage=")))
		elif a.begins_with("--angle="):
			camera.angle = float(a.trim_prefix("--angle="))
		elif a.begins_with("--moves="):
			for m in a.trim_prefix("--moves=").split(","):
				var parts := m.split(":")
				var act := "move" if parts.size() == 1 else parts[0]
				var d := ["N", "E", "S", "W"].find(parts[-1])
				board.state.act(act, d, -1)
				board.history.append(board.state.clone())
			board._rebuild_all()
			_on_changed()
			if board.state.result != PuzzleState.Result.PLAYING:
				_on_finished(board.state.result)
		elif a == "--solve":
			var r := PuzzleSolver.solve(board.stage)
			var moves: Array = r["moves"]
			for m in moves.slice(0, moves.size() - 1):
				board.state.act(m[0], m[1], -1)
			board._rebuild_all()
			var last: Array = moves[-1]
			board.try_action(last[0], last[1])
		elif a.begins_with("--select="):
			board.selected[int(a.trim_prefix("--select="))] = true
		elif a == "--far":
			set_zoom(false)
		elif a == "--routes":
			board.show_all = true
		elif a.begins_with("--frames="):
			frames = int(a.trim_prefix("--frames="))
	if _shot_path != "":
		for i in frames:
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png(_shot_path)
		get_tree().quit()
