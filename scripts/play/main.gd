extends Node2D
## メインシーン：はじめの画面（PuzzleMenus）と、遊ぶ画面（PuzzleBoard と PuzzleHud）を切りかえる。
##
## 画面の確認：`godot --path . res://scenes/main.tscn -- --screenshot=out.png --stage=03 --moves=N,E,drop:S --angle=0.6`
## （`--select=0` で0番の敵の動きを出す、`--routes` で全員、`--far` で全体、`--points` でポイントの窓、`--hint` でヒントの窓、
##  `--menu`（`=stages`・`=codex`・`=settings`）ではじめの画面、`--codex=beetle` で図鑑のその項目（`:20` で説明を送る）、`--frames=30` で写すまでのフレーム、
##  `--solve` で最短の手順を全部進める（`--solve=shard` は記憶のかけらを取る手順）、`--unlock` ですべて開ける、`--seen` で図鑑をすべて見たことにする。
##  写すときは記録を読まず、保存もしない）

var camera: StackCamera
var board: PuzzleBoard
var hud: PuzzleHud
var menus: PuzzleMenus
var editor: StageEditor
## BGM（画面の確認と headless では作らない）
var bgm: Bgm
## 遊び方："" は本編、"edit" は作る画面、"test" は作ったステージをためす、"custom" はカスタムのステージを遊ぶ
var mode := ""
var custom_id := ""
var progress := Progress.new()
var stage_ids: Array = []
var current := 0
var _shot_path := ""
## 近くで見る（1倍）か、全体を見る（0.5倍）か。ホイールか V で切りかえる
var zoomed_in := true
## 同じステージで続けて失敗した数（2回でヒントを出せる）
var _fails := 0
## ホイールを押している間は自由に見る（ドラッグで動かす・回す）。離すと元のカメラに戻る
var _free_look := false
## 右ボタンを押した所（動かさずに離したら、敵や仕掛けの動きを見せる。動かせばカメラを回す）
var _right_from := Vector2(-1, -1)
var _free_angle := 0.0
var _free_pan := Vector2.ZERO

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
	if not _screenshot_mode() and DisplayServer.get_name() != "headless":
		bgm = Bgm.new()
		add_child(bgm)
		bgm.warm(["title", "grass", "hill", "boss"])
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
	hud.menu_pressed.connect(_to_menu)
	hud.hint_pressed.connect(func(): hud.toggle_info("hint"))
	stage_ids = Regions.all_ids()
	if not _screenshot_mode():
		progress.load_file()
	menus = PuzzleMenus.new()
	menus.progress = progress
	menus.stage_ids = stage_ids
	add_child(menus)
	menus.stage_chosen.connect(start_stage)
	menus.custom_play.connect(play_custom)
	menus.custom_edit.connect(open_editor)
	editor = StageEditor.new()
	editor.progress = progress
	editor.board = board
	editor.visible = false
	add_child(editor)
	editor.test_requested.connect(_test_custom)
	editor.saved.connect(func(): show_menu("custom"))
	editor.closed.connect(func(): show_menu("custom"))
	menus.settings_changed.connect(_on_settings)
	StackCamera.apply_pixel_scale(self)
	PuzzleBoard.warm_models()
	_on_settings(false)
	if not progress.fullscreen:
		_fit_window.call_deferred()
	_load_stage(0)
	show_menu("title")
	_apply_args()

func _screenshot_mode() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--screenshot"):
			return true
	return false

## 鳴らす曲を替える（BGM がないときは何もしない）。
func _music(track: String) -> void:
	if bgm:
		bgm.play(track)

func _on_settings(save := true) -> void:
	Sfx.level = progress.sfx
	Bgm.level = progress.bgm
	if can_change_window():
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if progress.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want:
			DisplayServer.window_set_mode(want)
			if want == DisplayServer.WINDOW_MODE_WINDOWED:
				_fit_window.call_deferred()
	if save and not _screenshot_mode():
		progress.save_file()

## 全画面とウィンドウを切りかえられるか。Godot エディタの「ゲーム」タブの中で動いているとき（F5 の初めの設定）は、
## ウィンドウのままでしか動けないので変えない（変えようとするとエラーが出る）。画面の確認と headless でも変えない。
static func can_change_window() -> bool:
	return not Engine.is_embedded_in_editor() and DisplayServer.get_name() != "headless" and not _screenshot_args()

static func _screenshot_args() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--screenshot"):
			return true
	return false

## ウィンドウを、画面に収まる一番大きい整数倍の大きさにして真ん中に置く（WindowFit）。
func _fit_window() -> void:
	if not can_change_window() or DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		return
	var usable := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	var size := WindowFit.size_for(usable.size)
	DisplayServer.window_set_size(size)
	DisplayServer.window_set_position(WindowFit.centered(usable, size))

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
	hud.show_stage(Regions.label(stage_ids[i]), s, show_points)
	hud.menu_label = "ステージを選ぶ"
	hud.set_back("")
	hud.set_hint_ready(_fails >= 2)
	hud.update_state(board.state)

func start_stage(i: int) -> void:
	mode = ""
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
	_music(Bgm.track_for(stage_ids[i], board.stage))
	Sfx.play("ui_open")

## はじめの画面（page：title・stages・codex・settings）。後ろで1面の箱庭を回す。
func show_menu(page := "title") -> void:
	mode = ""
	editor.visible = false
	zoomed_in = false
	set_zoom(true)
	_load_stage(0 if page == "title" else current)
	board.demo = true
	board.spin = true
	board.marks = []
	hud.visible = false
	menus.region = maxi(0, Regions.region_of(stage_ids[current]))
	menus.open(page)
	_music("ending" if page == "ending" else "title")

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
		if mode == "test":
			editor.on_cleared(st.turn)
			# ためすときは目標ターン数を 99 にしているので、作る画面の目標と、いま決まった最短で見せる
			hud.show_clear(st.turn, editor.edit.stage(), 3, false, false, "作った人の最短として記録した")
			return
		if mode == "custom":
			var rec := progress.record("custom/" + custom_id, st.turn)
			if not _screenshot_mode():
				progress.save_file()
			hud.show_clear(st.turn, st.stage, Progress.stars(st.turn, st.stage.best, st.stage.par), rec, false)
			return
		var id: String = stage_ids[current]
		var record := progress.record(id, st.turn)
		var memory := ""
		if st.shard_got and not progress.shards.has(id) and not Regions.is_hidden(id):
			progress.shards[id] = true
			var r := Regions.region_of(id)
			memory = "― 記憶のかけら ―\n" + Memories.scene(r, Regions.shard_count(progress, r))
		if not _screenshot_mode():
			progress.save_file()
		var stars := Progress.stars(st.turn, st.stage.best, st.stage.par)
		if id == Regions.last_id():
			# 最後のぬしを倒したら、終わりの言葉へ（2026-11-27 【提案】）
			hud.show_clear(st.turn, st.stage, stars, record, true, memory, "つづき")
		else:
			hud.show_clear(st.turn, st.stage, stars, record, Regions.next_id(id) != "", memory)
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
	# カスタムとためしには「次の面」がない（Enter で本編の次の面へ飛んでいた。2026-11-27）
	if mode == "test" or mode == "custom":
		_to_menu()
		return
	var nxt := Regions.next_id(stage_ids[current])
	if nxt != "":
		start_stage(stage_ids.find(nxt))
	elif stage_ids[current] == Regions.last_id():
		progress.flags["ending"] = true
		if not _screenshot_mode():
			progress.save_file()
		show_menu("ending")
	else:
		show_menu("stages")

## クリアや失敗の窓の「選ぶ画面」と Esc：本編はステージを選ぶ画面、カスタムは一覧、ためしているときは作る画面へ。
func _to_menu() -> void:
	match mode:
		"test":
			_back_to_editor()
		"custom":
			show_menu("custom")
		_:
			show_menu("stages")

# ---- カスタム ----

func open_editor(id: String) -> void:
	var e := StageEdit.blank()
	if id != "":
		var d := CustomStages.load_dict(id)
		if not d.is_empty():
			e = StageEdit.from(d)
	menus.close()
	hud.visible = false
	mode = "edit"
	editor.open_edit(e, id)
	board.demo = true
	camera.angle = -PI / 8
	zoomed_in = true
	set_zoom(false)
	_music("title")
	Sfx.play("ui_open")

func _back_to_editor() -> void:
	mode = "edit"
	hud.visible = false
	hud.hide_panel()
	editor.visible = true
	editor.open_edit(editor.edit, editor.custom_id)
	board.demo = true

func _test_custom() -> void:
	var s := editor.edit.stage()
	s.par = 99  # ためすときは、目標ターン数で止めない
	_play_stage_data(s, "ためし")
	_music("grass")
	hud.menu_label = "作る画面へ"
	hud.set_back("作る画面へ（Esc）")
	mode = "test"
	editor.visible = false

func play_custom(id: String) -> void:
	var d := CustomStages.load_dict(id)
	if d.is_empty():
		return
	custom_id = id
	_play_stage_data(StageData.from_dict(d), "カスタム")
	_music(Bgm.track_for("custom", board.stage))
	hud.menu_label = "一覧へ"
	hud.set_back("")
	mode = "custom"

func _play_stage_data(s: StageData, label: String) -> void:
	_fails = 0
	progress.mark_seen(s.kinds())
	board.setup(camera, s)
	board.demo = false
	board.marks = []
	camera.angle = -PI / 8
	camera.focus = board.center()
	hud.show_stage(label, s, false)
	hud.set_hint_ready(false)
	hud.update_state(board.state)
	menus.close()
	hud.visible = true
	zoomed_in = not near_default(s)
	set_zoom(near_default(s))
	Sfx.play("ui_open")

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
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F11:
		progress.fullscreen = not progress.fullscreen
		_on_settings()
		menus.refresh()
		get_viewport().set_input_as_handled()
		return
	if mode == "edit":
		if event is InputEventKey and event.pressed and not event.echo:
			if event.physical_keycode == KEY_ESCAPE:
				if not editor.escape():
					Sfx.play("ui_close")
					show_menu("custom")
				get_viewport().set_input_as_handled()
			elif event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER] and not editor.typing():
				editor.select(-1)
				get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var at := get_viewport().get_mouse_position() / StackCamera.PIXEL_SCALE
			if not editor.over_ui(at):
				editor.click_cell(board.cell_under(board.get_local_mouse_position()), event.double_click)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
			# 右クリック（動かさずに離す）で消す。動かせばカメラを回す
			if event.pressed:
				_right_from = event.position
			elif _right_from.x >= 0.0 and event.position.distance_to(_right_from) < 4.0:
				var at3 := get_viewport().get_mouse_position() / StackCamera.PIXEL_SCALE
				if not editor.over_ui(at3):
					editor.right_cell(board.cell_under(board.get_local_mouse_position()))
		elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var at2 := get_viewport().get_mouse_position() / StackCamera.PIXEL_SCALE
			if not editor.over_ui(at2):
				set_zoom(event.button_index == MOUSE_BUTTON_WHEEL_UP)
		return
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
		elif k == KEY_G:
			if playing:
				hud.hide_info()
				board.try_action("rope", board.state.facing)
		elif k == KEY_Z:
			hud.toggle_info("points")
		elif k == KEY_E:
			hud.toggle_info("controls")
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
				_to_menu()
		elif k == KEY_ENTER or k == KEY_KP_ENTER:
			if hud.panel_open() and board.state.result == PuzzleState.Result.CLEARED:
				_next_stage()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if hud.info_visible():
			hud.hide_info()
		elif not hud.panel_open():
			board.click(board.get_local_mouse_position(), event.double_click)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			_right_from = event.position
		elif _right_from.x >= 0.0 and event.position.distance_to(_right_from) < 4.0 and not hud.panel_open():
			board.toggle_route(board.get_local_mouse_position())
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		set_zoom(event.button_index == MOUSE_BUTTON_WHEEL_UP)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE:
		set_free_look(event.pressed)
	elif event is InputEventMouseMotion and _free_look:
		# 左右で回し、上下で奥と手前へ動かす
		camera.angle = wrapf(camera.angle + event.relative.x / StackCamera.PIXEL_SCALE * 0.012, -PI, PI)
		_free_pan += Vector2(0, -event.relative.y / StackCamera.PIXEL_SCALE / board.scale.x).rotated(camera.angle)

## ホイールを押している間：自由に見る。離すと押す前の向きと場所へ戻る。
func set_free_look(on: bool) -> void:
	if on == _free_look:
		return
	_free_look = on
	if on:
		_free_angle = camera.angle
		_free_pan = Vector2.ZERO
	else:
		camera.angle = _free_angle
		_free_pan = Vector2.ZERO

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
	target += _free_pan
	camera.focus = camera.focus.lerp(target, minf(1.0, delta * 4.0))
	var th := float(board.state.hero_z()) * StackSprite.LEVEL_PX * k - 2.0
	camera.focus_height = lerpf(camera.focus_height, th, minf(1.0, delta * 4.0))

# ---- 画面の確認 ----

func _apply_args() -> void:
	var frames := 12
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--screenshot="):
			_shot_path = a.trim_prefix("--screenshot=")
		elif a.begins_with("--mouse="):
			# マウスをゲームの座標のその点へ動かす（作る画面で指しているマスを写す）
			var xy := a.trim_prefix("--mouse=").split(",")
			get_viewport().warp_mouse(Vector2(float(xy[0]), float(xy[1])) * StackCamera.PIXEL_SCALE)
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
		elif a.begins_with("--edit"):
			# 作る画面（=settings 設定の窓、=link 押し板のつなぎ先、=warn 注意の窓、=hover 指しているマス、=enemies 敵のタブ。ないときはスライムの道を作っている所）
			var what := a.trim_prefix("--edit").trim_prefix("=")
			for id in Codex.ENTRIES:
				progress.seen[id] = true
			open_editor("")
			for c in [Vector2i(2, 2), Vector2i(3, 2), Vector2i(2, 3)]:
				editor.click_cell(c)
			match what:
				"settings":
					editor.open_settings()
				"link", "warn":
					editor.tool = "plate"
					editor.click_cell(Vector2i(1, 5))
					editor.tool = "gate"
					editor.click_cell(Vector2i(4, 5))
					editor.click_cell(Vector2i(4, 1))
					if what == "warn":
						editor._try()
					else:
						editor.click_cell(Vector2i(1, 5), true)
						editor.click_cell(Vector2i(4, 5))
						editor.click_cell(Vector2i(4, 1))
				"hover":
					# 指しているマスを見せる（--mouse と使う）。ギミックのタブで水晶を選んでいる
					editor.tool = "tree"
					editor.click_cell(Vector2i(4, 2))
					editor._set_group(1)
					editor.tool = "crystal"
					editor._refresh()
				"enemies":
					# 敵のタブ。狼と影を置き、甲虫の道を決めている所
					editor.tool = "wolf"
					editor.click_cell(Vector2i(1, 1))
					editor.tool = "shadow"
					editor.click_cell(Vector2i(1, 4))
					editor.tool = "beetle"
					editor.click_cell(Vector2i(4, 4))
					editor.click_cell(Vector2i(4, 4))
					editor.click_cell(Vector2i(4, 4), true)
					for c in [Vector2i(5, 4), Vector2i(5, 5), Vector2i(4, 5)]:
						editor.click_cell(c)
					editor._set_group(2)
					editor._refresh()
				_:
					editor.tool = "slime"
					editor.click_cell(Vector2i(4, 4))
					editor.click_cell(Vector2i(4, 4))
					editor.click_cell(Vector2i(4, 4), true)
					for c in [Vector2i(5, 4), Vector2i(5, 5), Vector2i(4, 5)]:
						editor.click_cell(c)
		elif a.begins_with("--region="):
			# ステージを選ぶ画面と瞳の記憶で見る地方（0 から）
			menus.region = int(a.trim_prefix("--region="))
			menus.memory_region = menus.region
			if menus.visible:
				menus.open(menus.page)
		elif a.begins_with("--menu"):
			show_menu(a.trim_prefix("--menu=") if a.contains("=") else "title")
		elif a == "--embedded":
			# エディタの「ゲーム」タブの中で動いているときの、設定の注意を出す
			menus.embedded_note = true
			menus.refresh()
		elif a.begins_with("--codex="):
			# 図鑑でその id を選んだところ（`--codex=beetle:20` で説明を 20px 送る）
			var parts := a.trim_prefix("--codex=").split(":")
			menus.codex_group = Codex.group(parts[0])
			show_menu("codex")
			menus.pick_codex(parts[0])
			if parts.size() > 1:
				await get_tree().process_frame
				menus._codex_scroll.scroll_vertical = int(parts[1])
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
		elif a == "--solve" or a == "--solve=shard":
			var moves: Array = board.stage.shard_solution if a == "--solve=shard" else board.stage.solution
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
		elif a == "--controls":
			hud.show_info("controls")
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
