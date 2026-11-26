extends Node2D
## メインシーン：はじめの画面（PuzzleMenus）と、遊ぶ画面（PuzzleBoard と PuzzleHud）を切りかえる。
##
## 画面の確認：`godot --path . res://scenes/main.tscn -- --screenshot=out.png --stage=03 --moves=N,E,drop:S --angle=0.6`
## （`--select=0` で0番の敵の動きを出す、`--routes` で全員、`--far` で全体、`--points` でポイントの窓、`--hint` でヒントの窓、
##  `--menu`（`=stages`・`=codex`・`=settings`）ではじめの画面、`--frames=30` で写すまでのフレーム、
##  `--solve` で最短の手順を全部進める、`--unlock` ですべて開ける、`--seen` で図鑑をすべて見たことにする。
##  写すときは記録を読まず、保存もしない）

var camera: StackCamera
var board: PuzzleBoard
var hud: PuzzleHud
var menus: PuzzleMenus
var progress := Progress.new()
var stage_ids: Array = []
var current := 0
var _shot_path := ""
## 近くで見る（1倍）か、全体を見る（0.5倍）か。ホイールか V で切りかえる
var zoomed_in := true
## 同じステージで続けて失敗した数（2回でヒントを出せる）
var _fails := 0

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
	camera.key_turn = false  # パズルではカメラは右ドラッグだけで回す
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
	hud.menu_pressed.connect(show_menu.bind("stages"))
	hud.hint_pressed.connect(func(): hud.toggle_info("hint"))
	stage_ids = _find_stages()
	if not _screenshot_mode():
		progress.load_file()
	menus = PuzzleMenus.new()
	menus.progress = progress
	menus.stage_ids = stage_ids
	add_child(menus)
	menus.stage_chosen.connect(start_stage)
	menus.settings_changed.connect(_on_settings)
	StackCamera.apply_pixel_scale(self)
	PuzzleBoard.warm_models()
	_on_settings(false)
	_load_stage(0)
	show_menu("title")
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

func _on_settings(save := true) -> void:
	Sfx.level = progress.sfx
	if not _screenshot_mode() and DisplayServer.get_name() != "headless":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if progress.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want:
			DisplayServer.window_set_mode(want)
	if save and not _screenshot_mode():
		progress.save_file()

# ---- ステージ ----

func _load_stage(i: int, show_points := false) -> void:
	if i != current:
		_fails = 0
	current = i
	var s := StageData.load_file("res://stages/%s.json" % stage_ids[i])
	board.setup(camera, s)
	camera.angle = 0.0
	camera.focus = board.center()
	camera.focus_height = 8.0
	hud.show_stage(i + 1, s, show_points)
	hud.set_hint_ready(_fails >= 2)
	hud.update_state(board.state)

func start_stage(i: int) -> void:
	var s := StageData.load_file("res://stages/%s.json" % stage_ids[i])
	var fresh := progress.new_kinds(s.kinds())
	progress.mark_seen(s.kinds())
	if not _screenshot_mode() and not fresh.is_empty():
		progress.save_file()
	# ポイントを初めに出す：新しいものが出るステージと、まだクリアしていないはじめの5面
	var tutorial := i < 5 and not progress.cleared(stage_ids[i])
	_load_stage(i, (not fresh.is_empty() or tutorial) and not _screenshot_mode())
	board.demo = false
	camera.angle = -PI / 8  # 少し斜めから（向きが分かりやすい）
	menus.close()
	hud.visible = true
	zoomed_in = not near_default(board.stage)
	set_zoom(near_default(board.stage))
	Sfx.play("ui_open")

## はじめの画面（page：title・stages・codex・settings）。後ろで1面の箱庭を回す。
func show_menu(page := "title") -> void:
	zoomed_in = false
	set_zoom(true)
	_load_stage(0 if page == "title" else current)
	board.demo = true
	hud.visible = false
	menus.open(page)

func _on_changed() -> void:
	hud.update_state(board.state)
	if board.state.turn > 0:
		hud.hide_info()
	if not board.state.result == PuzzleState.Result.PLAYING:
		return
	hud.hide_panel()

func _on_finished(result: int) -> void:
	var st := board.state
	if result == PuzzleState.Result.CLEARED:
		_fails = 0
		var record := progress.record(stage_ids[current], st.turn)
		if not _screenshot_mode():
			progress.save_file()
		var stars := Progress.stars(st.turn, st.stage.best, st.stage.par)
		hud.show_clear(st.turn, st.stage, stars, record, current + 1 < stage_ids.size())
		return
	_fails += 1
	if _fails >= 2:
		hud.set_hint_ready(true)
	if result == PuzzleState.Result.DEAD:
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
		show_menu("stages")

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
	if menus.visible:
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
			if menus.back():
				Sfx.play("ui_close")
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = event.physical_keycode
		var playing := not hud.panel_open()
		if MOVE_KEYS.has(k):
			if playing:
				hud.hide_info()
				var dir := board.screen_to_dir(MOVE_KEYS[k])
				if event.shift_pressed:
					board.face(dir)
				else:
					board.try_action("move", dir)
		elif k == KEY_SPACE:
			if playing:
				hud.hide_info()
				board.drop_front()
		elif k == KEY_F:
			if playing:
				hud.hide_info()
				board.ladder_front()
		elif k == KEY_C:
			if playing:
				hud.hide_info()
				board.descend()
		elif k == KEY_Z:
			hud.toggle_info("points")
		elif k == KEY_H:
			hud.toggle_info("hint")
		elif k == KEY_X or k == KEY_BACKSPACE:
			_undo()
		elif k == KEY_R:
			_retry()
		elif k == KEY_V:
			set_zoom(not zoomed_in)
		elif k == KEY_TAB:
			board.show_all = not board.show_all
			Sfx.play("ui_click")
		elif k == KEY_ESCAPE:
			if hud.info_visible():
				hud.hide_info()
			else:
				Sfx.play("ui_close")
				show_menu("stages")
		elif k == KEY_ENTER or k == KEY_KP_ENTER:
			if hud.panel_open() and board.state.result == PuzzleState.Result.CLEARED:
				_next_stage()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if hud.info_visible():
			hud.hide_info()
		elif not hud.panel_open():
			board.click(board.get_local_mouse_position(), event.double_click)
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
	var th := float(board.state.hero_z()) * StackSprite.LEVEL_PX * k - 2.0
	camera.focus_height = lerpf(camera.focus_height, th, minf(1.0, delta * 4.0))

# ---- 画面の確認 ----

func _apply_args() -> void:
	var frames := 12
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--screenshot="):
			_shot_path = a.trim_prefix("--screenshot=")
		elif a == "--unlock":
			for id in stage_ids:
				progress.best[id] = 99
			if menus.visible:
				menus.open(menus.page)
		elif a == "--seen":
			for id in Codex.ENTRIES:
				progress.seen[id] = true
			if menus.visible:
				menus.open(menus.page)
		elif a.begins_with("--menu"):
			show_menu(a.trim_prefix("--menu=") if a.contains("=") else "title")
		elif a.begins_with("--stage="):
			start_stage(stage_ids.find(a.trim_prefix("--stage=")))
		elif a.begins_with("--angle="):
			camera.angle = float(a.trim_prefix("--angle="))
		elif a.begins_with("--moves="):
			for m in a.trim_prefix("--moves=").split(","):
				var mv := PuzzleSolver.decode(m)
				board.history.append(board.state.clone())
				board.state.act(mv[0], mv[1], -1)
			board._rebuild_all()
			_on_changed()
			if board.state.result != PuzzleState.Result.PLAYING:
				_on_finished(board.state.result)
		elif a == "--solve":
			var moves: Array = board.stage.solution
			for m in moves.slice(0, moves.size() - 1):
				var mv := PuzzleSolver.decode(m)
				board.state.act(mv[0], mv[1], -1)
			board._rebuild_all()
			var last := PuzzleSolver.decode(moves[-1])
			board.try_action(last[0], last[1])
		elif a.begins_with("--select="):
			board.selected[int(a.trim_prefix("--select="))] = true
		elif a == "--far":
			set_zoom(false)
		elif a == "--routes":
			board.show_all = true
		elif a == "--points":
			hud.show_info("points")
		elif a == "--hint":
			_fails = 2
			hud.set_hint_ready(true)
			hud.show_info("hint")
		elif a.begins_with("--frames="):
			frames = int(a.trim_prefix("--frames="))
	if _shot_path != "":
		for i in frames:
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png(_shot_path)
		get_tree().quit()
