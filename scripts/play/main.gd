extends Node2D
## メインシーン：はじめの画面（PuzzleMenus）と、遊ぶ画面（PuzzleBoard と PuzzleHud）を切りかえる。
##
## 画面の確認：`godot --path . res://scenes/main.tscn -- --screenshot=out.png --stage=03 --moves=N,E,drop:S --angle=0.6`
## （`--select=0` で0番の敵の動きを出す、`--routes` で全員、`--far` で全体、`--points` でポイントの窓、`--hint` でヒントの窓、
##  `--menu`（`=stages`・`=codex`・`=settings`）ではじめの画面、`--codex=turtle` で図鑑のその項目（`:20` で説明を送る）、`--frames=30` で写すまでのフレーム、
##  `--solve` で最短の手順を全部進める（`--solve=shard` は記憶のかけらを取る手順）、`--unlock` ですべて開ける、`--seen` で図鑑をすべて見たことにする。
##  写すときは記録を読まず、保存もしない）
## 2026-11-29（桜井さんの原則でのレビュー）：詰まったときのヒントとお手本（StuckHelp・start_demo）、
## 広い面は陸に合わせた大きさ（ViewFit）、キーは割り当て（KeyBinds）で読み、ゲームパッドでも遊べる（_pad_input）。

var camera: StackCamera
var atmo: Atmosphere
var board: PuzzleBoard
var hud: PuzzleHud
var menus: PuzzleMenus
var editor: StageEditor
## BGM（画面の確認と headless では作らない）
var bgm: Bgm
## 勝ち抜き（mode が "run" の間）と、挑戦の途中の数え（Challenges.tally）
var run: Marathon
## 「もう一度 R で失敗にしてやり直す」と出したか
var _run_give_up := false
## 遊び方："" は本編（試練の箱庭も）、"run" は勝ち抜き、"edit" は作る画面、"test" は作ったステージをためす、"custom" はカスタムのステージを遊ぶ
var mode := ""
var custom_id := ""
var progress := Progress.new()
var stage_ids: Array = []
var current := 0
var _shot_path := ""
## 近くで見る（1倍）か、全体を見る（0.5倍）か。ホイールか V で切りかえる
var zoomed_in := true
## 詰まったときの助け（2回続けて失敗・何度もやり直す・長く考える → ヒントとお手本のボタン）
var help := StuckHelp.new()
## お手本：最短の手順を1手ずつ動かして見せている間（_demo_moves の _demo_i 番目まで済んだ）
var demo_on := false
var _demo_moves: Array = []
var _demo_i := 0
var _demo_wait := 0.0
const DEMO_STEP := 0.45
## ためしてクリアしたあと、もっと短い道がないかを調べる計算（別のスレッド）と、窓に出している言葉・ターン数
var _job := SolverJob.new()
var _job_note := ""
var _job_turns := 0
## パッド：左スティックを倒したか（1回倒すと1歩）・LT を押しているか（向きだけ）・RT を押したか（近く／全体）
var _stick_dir := Vector2.ZERO
var _pad_face := false
var _rt_down := false
## ホイールを押している間は自由に見る（ドラッグで動かす・回す）。離すと元のカメラに戻る
var _free_look := false
## 右ボタンを押した所（動かさずに離したら、敵や仕掛けの動きを見せる。動かせばカメラを回す）
var _right_from := Vector2(-1, -1)
var _free_angle := 0.0
var _free_pan := Vector2.ZERO
var _cam_tween: Tween
var _cam_target := 0.0
var _last_occ_tex: Texture2D
var backdrop: Backdrop
## Steam（入っていて動いているときだけ。SteamLink）
var steam := SteamLink.new()
## 今の面の「全体」の倍率（ViewFit.far_zoom。面を読んだときに1回だけ計算する）
var _fit := 1.0
## はじめの画面の後ろで回す面（つづきの面がある地方の1つ）。メニューを右に寄せて、箱庭を左に見せる
const TITLE_STAGES := ["12", "19", "24", "35", "48"]
const TITLE_SHIFT := 62.0

## 全体を見るとき、箱庭を下へずらす量（画面の上は文字が2行、下は1行なので）
const HUD_SHIFT := 7.0

## 「全体」の倍率：陸にちょうど収まる大きさ（ViewFit）。作る画面は正方形全体を半分で。
func _far_zoom() -> float:
	return minf(0.5, _fit) if mode == "edit" else _fit

## 「近く」の倍率。全体がもう大きく見えている面では、もっと寄る。
func _near_zoom() -> float:
	return 1.0 if _far_zoom() < 0.8 else 1.5

func set_zoom(near: bool, silent := false) -> void:
	if near == zoomed_in:
		return
	zoomed_in = near
	var z := _near_zoom() if near else _far_zoom()
	board.scale = Vector2.ONE * z
	board.position = StackCamera.SCREEN_CENTER * (1.0 - z)
	StackSprite.view_extent = 1.0 / z
	if not silent:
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
	backdrop = Backdrop.new()
	backdrop.camera = camera
	add_child(backdrop)
	atmo = Atmosphere.new()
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
	hud.run_again_pressed.connect(func(): start_run(run.id))
	hud.hint_pressed.connect(func(): hud.toggle_info("hint"))
	hud.demo_pressed.connect(start_demo)
	hud.controls_pressed.connect(func(): hud.toggle_info("controls"))
	hud.points_pressed.connect(func(): hud.toggle_info("points"))
	hud.cam_left_pressed.connect(func(): _turn_camera(1.0))
	hud.cam_right_pressed.connect(func(): _turn_camera(-1.0))
	board.blocked.connect(func(why: String): hud.say(why, board.hero_hud_pos()))
	board.acted.connect(_count_action)
	board.praised.connect(func(t: String): hud.praise(t); Sfx.play("skill"))
	stage_ids = Regions.all_ids() + Regions.TRIALS
	if not _screenshot_mode():
		progress.load_file()
		steam.start(SteamLink.singleton(), SteamLink.app_id())
		_check_achievements(true)
	progress.keys.apply()
	menus = PuzzleMenus.new()
	menus.progress = progress
	menus.stage_ids = stage_ids
	add_child(menus)
	menus.stage_chosen.connect(start_stage)
	menus.custom_play.connect(play_custom)
	menus.run_chosen.connect(start_run)
	menus.ball_chosen.connect(_on_ball)
	menus.custom_edit.connect(open_editor)
	editor = StageEditor.new()
	editor.progress = progress
	editor.board = board
	editor.visible = false
	add_child(editor)
	editor.test_requested.connect(_test_custom)
	editor.saved.connect(func(): show_menu("custom"))
	editor.closed.connect(func(): show_menu("custom"))
	editor.cam_turn.connect(_turn_camera)
	menus.settings_changed.connect(_on_settings)
	StackCamera.apply_pixel_scale(self)
	PuzzleBoard.hero_ball = Extras.ball_in_use(progress)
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
	progress.keys.apply()
	Sfx.level = progress.sfx
	Bgm.level = progress.bgm
	PuzzleBoard.speed_scale = 0.45 if progress.anim_speed == 1 else 1.0
	var rich := progress.gfx_quality == 1
	var gfx_changed := PuzzleBoard.rich_graphics != rich
	PuzzleBoard.rich_graphics = rich
	if atmo:
		atmo.set_quality(rich)
	if gfx_changed and board and board.state != null:
		board.refresh_graphics()
		_sync_atmo()
	camera.sensitivity = Progress.camera_sensitivity_scale(progress.cam_sens)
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
		help.reset()
	_stop_demo(false)
	current = i
	var s := StageData.load_file("res://stages/%s.json" % stage_ids[i])
	board.setup(camera, s)
	if _cam_tween != null and _cam_tween.is_valid():
		_cam_tween.kill()
	camera.angle = 0.0
	_cam_target = 0.0
	camera.focus = board.center()
	camera.focus_height = 8.0
	_fit = ViewFit.far_zoom(s)
	var id: String = stage_ids[i]
	var shard_status := ""
	if s.kinds().has("shard") and not Regions.is_hidden(id):
		shard_status = "got" if progress.shards.has(id) else "need"
	hud.show_stage(Regions.label(id), s, show_points, shard_status)
	hud.menu_label = "ステージを選ぶ"
	hud.set_back("")
	hud.set_hint_ready(help.ready(), _has_demo())
	hud.update_state(board.state)
	_sync_atmo()

func _sync_atmo() -> void:
	if atmo == null or board == null or board.stage == null:
		return
	var t := board.stage.theme if board.stage.theme in Atmosphere.THEMES else "grass"
	atmo.set_theme(t)
	backdrop.set_theme(t)
	var tex := board.occluder_texture()
	_last_occ_tex = tex
	if tex != null:
		atmo.set_occluder_map(tex, board.map_size_vec(), ShadowMap.HEIGHT_RANGE)

## お手本を見せられるか（最短の手順が入っている本編の面）。
func _has_demo() -> bool:
	return mode in ["", "custom"] and not board.stage.solution.is_empty()

func start_stage(i: int, in_run := false) -> void:
	mode = "run" if in_run else ""
	if not in_run:
		run = null
	var id: String = stage_ids[i]
	var s := StageData.load_file("res://stages/%s.json" % id)
	var fresh := progress.new_kinds(s.kinds())
	progress.mark_seen(s.kinds())
	var r := Regions.region_of(id)
	var intro_new := r >= 0 and not progress.flags.has("intro_%d" % r) and not _screenshot_mode()
	if intro_new:
		progress.flags["intro_%d" % r] = true
	if not _screenshot_mode() and (not fresh.is_empty() or intro_new):
		progress.save_file()
	# ポイントを初めに出す：新しいものが出るステージと、まだクリアしていないはじめの5面
	var tutorial := i < 5 and not progress.cleared(id)
	var show_pts := (not fresh.is_empty() or tutorial) and not _screenshot_mode() and not in_run
	_load_stage(i, show_pts and not intro_new)
	if intro_new:
		var msg := Memories.intro(r)
		if show_pts and s.points != "":
			msg += "\n\n【ポイント】" + s.points
		hud.show_intro(Regions.LIST[r]["name"], msg)
	if in_run:
		hud.menu_label = "一覧へ"
	_run_give_up = false
	_show_challenge()
	board.demo = false
	camera.angle = -PI / 8  # 少し斜めから（向きが分かりやすい）
	_cam_target = camera.angle
	menus.close()
	hud.visible = true
	zoomed_in = true
	set_zoom(false, true)
	_music(Bgm.track_for(id, board.stage))
	Sfx.play("ui_open")

## 挑戦の1行：一度クリアした面で出す（はじめて遊ぶ間は、まず目標に集中してもらう）。
func _show_challenge() -> void:
	if mode == "run":
		hud.set_run("のこり %s　%d/%d面" % ["♥".repeat(run.lives()) + "♡".repeat(run.misses), run.at + 1, run.stages.size()])
		hud.update_state(board.state)
		return
	var c := Challenges.of(stage_ids[current]) if mode == "" else {}
	if c.is_empty() or demo_on or not (progress.cleared(stage_ids[current]) or progress.challenges.has(stage_ids[current])):
		hud.set_challenge("")
		return
	hud.set_challenge(Challenges.text(c), Challenges.broken(c, Challenges.tally(board.stage, board.move_log)), progress.challenges.has(stage_ids[current]))

## 遊んだ記録（ターン・鉄球・倒した敵）と、実績の「敵の力を借りて」。お手本は数えない。
func _count_action(action: String) -> void:
	if demo_on or not mode in ["", "run", "custom"]:
		return
	progress.add_stat("turns")
	if action == "drop":
		progress.add_stat("drops")
	for ev in board.state.events:
		if ev["t"] == "enemy_die":
			progress.add_stat("kills")
			if ev["by"] == "shot" and mode != "custom":
				progress.flags["borrowed"] = true

## 勝ち抜きをはじめる。
func start_run(course_id: String) -> void:
	if Marathon.course(course_id).is_empty() or not Marathon.open(progress, Marathon.course(course_id)):
		return
	run = Marathon.begin(course_id)
	start_stage(stage_ids.find(run.stage_id()), true)

## 勝ち抜きで失敗した（やられた・ターン切れ・あきらめた）。
func _run_miss(reason: String) -> void:
	run.miss()
	_show_challenge()
	if run.over():
		hud.show_run_end("勝ち抜き　おわり", "%s　%d面まで進んだ" % [Marathon.course(run.id)["name"], run.at], false)
	else:
		hud.show_fail(reason, run.lives())

## 勝ち抜きで1面クリアした。最後の面なら記録する。
func _run_clear(turns: int) -> void:
	run.clear(turns)
	if not run.done():
		return
	var old: Dictionary = progress.runs.get(run.id, {})
	var fresh := run.record(progress)
	var text := "%s　合計 %dターン・失敗 %d回" % [Marathon.course(run.id)["name"], run.turns, run.misses]
	if fresh:
		text += "\n記録を更新した！" if not old.is_empty() else "\nはじめて勝ち抜いた！"
	elif not old.is_empty():
		text += "\nこれまでの記録 %dターン・失敗 %d回" % [old["turns"], old["miss"]]
	hud.show_run_end("勝ち抜いた！", text, true)

func _on_ball(id: String) -> void:
	progress.ball = id
	PuzzleBoard.hero_ball = Extras.ball_in_use(progress)
	board.refresh_graphics()
	if not _screenshot_mode():
		progress.save_file()

## はじめの画面（page：title・stages・codex・settings）。後ろで1面の箱庭を回す。
func show_menu(page := "title") -> void:
	mode = ""
	editor.visible = false
	var last := current
	_load_stage(_title_stage() if page == "title" else current)
	current = last
	zoomed_in = true
	set_zoom(false, true)
	board.demo = true
	board.spin = true
	board.marks = []
	hud.visible = false
	_stop_demo(false)
	run = null
	if not _screenshot_mode() and not progress.stats.is_empty():
		progress.save_file()
	menus.region = maxi(0, Regions.region_of(stage_ids[current]))
	menus.open(page)
	_sync_atmo()
	_music("ending" if page == "ending" else "title")

func _title_stage() -> int:
	return stage_ids.find(TITLE_STAGES[maxi(0, Regions.region_of(Regions.continue_id(progress)))])

## 新しく取れた実績を記録に入れ、Steam へ送る。Steam につながっていなければ、画面の上に知らせを出す（Steam は自分で出す）。
func _check_achievements(quiet := false) -> void:
	var fresh := Achievements.update(progress)
	steam.send(progress.achieved.keys())
	if not quiet and not steam.active():
		for id in fresh:
			hud.achieved(Achievements.find(id)["name"])

func _on_changed() -> void:
	_show_challenge()
	hud.update_state(board.state)
	hud.set_can_undo(not board.history.is_empty() and mode != "run")
	_run_give_up = false
	var sl_hint := ""
	if not demo_on and mode != "edit" and board.state.result == PuzzleState.Result.PLAYING:
		sl_hint = board.state.softlock_hint()
	hud.set_softlock_tip(sl_hint)
	_sync_atmo()
	if board.state.turn > 0:
		hud.hide_info()
	if not board.state.result == PuzzleState.Result.PLAYING:
		return
	hud.hide_panel()

func _on_finished(result: int) -> void:
	var st := board.state
	if demo_on:
		# お手本が終わった：記録はしない。やってみるか、もう一度見るか
		_stop_demo(false)
		hud.show_demo_end()
		return
	if result == PuzzleState.Result.CLEARED:
		help.reset()
		if mode == "test":
			editor.on_cleared(st.turn, board.move_log)
			progress.flags["made"] = true
			_check_achievements()
			if not _screenshot_mode():
				progress.save_file()
			var note := "作った人の最短として記録した"
			# もっと短い道があるかは、窓を出したまま別のスレッドで調べる（_step_job）
			_job.start(editor.edit.stage(), 50000)
			_job_note = note
			_job_turns = st.turn
			# ためすときは目標ターン数を 99 にしているので、作る画面の目標と、いま決まった最短で見せる
			hud.show_clear(st.turn, editor.edit.stage(), 0, false, false, note, "次のステージへ", false, false)
			return
		if mode == "custom":
			var rec := progress.record("custom/" + custom_id, st.turn)
			_check_achievements()
			if not _screenshot_mode():
				progress.save_file()
			hud.show_clear(st.turn, st.stage, Progress.stars(st.turn, st.stage.best, st.stage.par), rec, false)
			return
		var id: String = stage_ids[current]
		var opened := Extras.opened(progress)
		var record := progress.record(id, st.turn)
		progress.add_stat("clears")
		var challenge := Challenges.of(id)
		var had := progress.challenges.has(id)
		var got := Challenges.met(challenge, Challenges.tally(st.stage, board.move_log))
		if got:
			progress.challenges[id] = true
		var memory := ""
		if st.shard_got and not progress.shards.has(id) and not Regions.is_hidden(id):
			progress.shards[id] = true
			var r := Regions.region_of(id)
			memory = "― 記憶のかけら ―\n" + Memories.scene(r, Regions.shard_count(progress, r))
		if mode == "run":
			_run_clear(st.turn)
		for t in Extras.opened(progress):
			if not opened.has(t):
				hud.notice("%sが開いた" % t)
		_check_achievements()
		if not _screenshot_mode():
			progress.save_file()
		if mode == "run" and run.done():
			return
		var stars := Progress.stars(st.turn, st.stage.best, st.stage.par)
		var shard_clear := st.shard_got
		if mode == "run":
			hud.show_clear(st.turn, st.stage, stars, record, true, memory, "次へ", shard_clear, true, false)
		elif id == Regions.last_id():
			# 最後のぬしを倒したら、終わりの言葉へ（2026-11-27 【提案】）
			hud.show_clear(st.turn, st.stage, stars, record, true, memory, "つづき", shard_clear)
		else:
			var nxt := Regions.next_id(id)
			hud.show_clear(st.turn, st.stage, stars, record, nxt != "" and Regions.unlocked(progress, nxt), memory, "次のステージへ", shard_clear)
		if not challenge.is_empty() and mode == "":
			hud.show_clear_challenge(Challenges.text(challenge), got, had)
		return
	if mode in ["", "run", "custom"]:
		progress.add_stat("fails")
	if mode == "run":
		var was := st
		if result == PuzzleState.Result.DEAD and not _screenshot_mode():
			await get_tree().create_timer(0.7).timeout
		if board.state == was and mode == "run":
			_run_miss(st.dead_reason if result == PuzzleState.Result.DEAD else "turns")
		return
	help.fail()
	hud.set_hint_ready(help.ready(), _has_demo())
	if result == PuzzleState.Result.DEAD:
		# 倒れた姿を少し見せてから
		var at := st
		if not _screenshot_mode():
			await get_tree().create_timer(0.7).timeout
		if board.state == at:
			hud.show_fail(st.dead_reason)
	else:
		hud.show_fail("turns")

func _step_job() -> void:
	if not _job.running():
		return
	var r := _job.poll()
	if not r.is_empty() and mode == "test" and hud.panel_open() and r["turns"] > 0 and r["turns"] < _job_turns:
		hud.set_clear_note(_job_note + "\n（もっと短い %d手 の道がある）" % int(r["turns"]))

func _exit_tree() -> void:
	_job.cancel()

func _next_stage() -> void:
	# カスタムとためしには「次の面」がない（Enter で本編の次の面へ飛んでいた。2026-11-27）
	if mode == "test" or mode == "custom":
		_to_menu()
		return
	if mode == "run":
		if run != null and not run.done() and not run.over():
			start_stage(stage_ids.find(run.stage_id()), true)
		else:
			_to_menu()
		return
	var nxt := Regions.next_id(stage_ids[current])
	if nxt != "" and Regions.unlocked(progress, nxt):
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
		"run":
			menus.extra_tab = 1
			show_menu("extra")
		_:
			if Regions.is_trial(stage_ids[current]):
				menus.extra_tab = 0
				show_menu("extra")
			else:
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
	_cam_target = camera.angle
	zoomed_in = true
	set_zoom(false, true)
	_sync_atmo()
	_music("title")
	Sfx.play("ui_open")

func _back_to_editor() -> void:
	mode = "edit"
	hud.visible = false
	hud.hide_panel()
	editor.visible = true
	editor.open_edit(editor.edit, editor.custom_id)
	board.demo = true
	zoomed_in = true
	set_zoom(false, true)
	_sync_atmo()

func _test_custom() -> void:
	var s := editor.edit.stage()
	s.par = 99  # ためすときは、目標ターン数で止めない
	_play_stage_data(s, "ためし")
	_music(Bgm.track_for("custom", board.stage))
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
	help.reset()
	progress.mark_seen(s.kinds())
	board.setup(camera, s)
	_fit = ViewFit.far_zoom(s)
	board.demo = false
	board.marks = []
	camera.angle = -PI / 8
	_cam_target = camera.angle
	camera.focus = board.center()
	hud.show_stage(label, s, false)
	hud.set_hint_ready(false)
	hud.update_state(board.state)
	menus.close()
	hud.visible = true
	zoomed_in = true
	set_zoom(false, true)
	_sync_atmo()
	Sfx.play("ui_open")

func _retry() -> void:
	if mode == "run":
		if run == null or run.over() or run.done() or board.state.result == PuzzleState.Result.CLEARED:
			return
		if board.state.result == PuzzleState.Result.PLAYING:
			# やり直すと1回の失敗。まちがえて押さないように、2回押してから
			if board.busy() or board.state.turn == 0:
				return
			if not _run_give_up:
				_run_give_up = true
				hud.say("もう一度押すと、失敗1回にしてやり直す", board.hero_hud_pos())
				Sfx.play("miss")
				return
			progress.add_stat("fails")
			board.state.result = PuzzleState.Result.OUT_OF_TURNS
			_run_miss("give_up")
			return
		board.restart(false)
		hud.hide_panel()
		Sfx.play("ui_click")
		return
	var from_demo_end := hud.demo_end_open()
	if not from_demo_end and board.state.result != PuzzleState.Result.CLEARED:
		help.restart()
		hud.set_hint_ready(help.ready(), _has_demo())
	board.restart(not from_demo_end)
	hud.hide_panel()
	Sfx.play("ui_click")

# ---- お手本（2026-11-29、#211）：はじめから最短の手順を1手ずつ動かして見せる。何か押すと止めて、はじめに戻す ----

func start_demo() -> void:
	if not _has_demo():
		return
	hud.hide_panel()
	hud.hide_info()
	board.restart(false)
	demo_on = true
	_demo_moves = board.stage.solution
	_demo_i = 0
	_demo_wait = 0.6 * PuzzleBoard.speed_scale
	hud.show_demo(0, _demo_moves.size())

## お手本をやめる。back なら、はじめの局面に戻す。
func _stop_demo(back := true) -> void:
	if not demo_on:
		return
	demo_on = false
	hud.show_demo(0, 0)
	if back:
		board.restart(false)

func _step_demo(delta: float) -> void:
	if not demo_on or board.busy() or board.state.result != PuzzleState.Result.PLAYING:
		return
	_demo_wait -= delta
	if _demo_wait > 0.0:
		return
	var mv: Array = PuzzleSolver.decode(_demo_moves[_demo_i]) if _demo_i < _demo_moves.size() else ["", -1]
	_demo_i += 1
	if mv[0] == "" or not board.try_action(mv[0], mv[1]):
		# 手順が合わない（ふつうは起きない）。止まったままにしないで終わりの窓へ
		_stop_demo(false)
		hud.show_demo_end()
		return
	hud.show_demo(_demo_i, _demo_moves.size())
	_demo_wait = DEMO_STEP * PuzzleBoard.speed_scale

func _undo() -> void:
	if mode == "run":
		hud.say("勝ち抜きでは戻せない", board.hero_hud_pos())
		Sfx.play("miss")
		return
	if board.undo():
		hud.hide_panel()

# ---- 操作 ----

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.35):
		hud.set_pad_mode(true)
	elif event is InputEventKey or event is InputEventMouseButton:
		hud.set_pad_mode(false)
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F11:
		progress.fullscreen = not progress.fullscreen
		_on_settings()
		menus.refresh()
		get_viewport().set_input_as_handled()
		return
	if mode == "edit":
		if not editor.typing() and (KeyBinds.event_is(event, "cam_left") or KeyBinds.event_is(event, "cam_right")):
			_turn_camera(1.0 if KeyBinds.event_is(event, "cam_left") else -1.0)
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.pressed and not event.echo:
			if event.physical_keycode == KEY_ESCAPE:
				if not editor.escape():
					Sfx.play("ui_close")
					show_menu("custom")
				get_viewport().set_input_as_handled()
			elif not editor.typing():
				if event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
					editor.select(-1)
					get_viewport().set_input_as_handled()
				elif event.physical_keycode == KEY_X or (event.physical_keycode == KEY_Z and event.is_command_or_control_pressed()):
					editor.undo()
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
		if event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START):
			if menus.back():
				Sfx.play("ui_close")
			get_viewport().set_input_as_handled()
		return
	# お手本を見ている間は、何か押すと止めてはじめに戻す
	if demo_on and ((event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed)
			or (event is InputEventJoypadButton and event.pressed)):
		_stop_demo()
		Sfx.play("ui_close")
		get_viewport().set_input_as_handled()
		return
	var key_pressed: bool = event is InputEventKey and event.pressed
	var key_down: bool = key_pressed and not event.echo
	var pad_down: bool = event is InputEventJoypadButton and event.pressed
	if event is InputEventJoypadMotion:
		_pad_motion(event)
		return
	if key_pressed or pad_down:
		var playing := not hud.panel_open()
		var mv := KeyBinds.move_dir(event, true)
		if mv != Vector2.ZERO:
			if playing:
				var face_only: bool = (key_pressed and event.shift_pressed) or _pad_face
				if not (event is InputEventKey and event.echo and face_only):
					_walk(mv, face_only)
		elif KeyBinds.event_is(event, "drop"):
			if playing:
				hud.hide_info()
				if (key_down and event.shift_pressed) or (pad_down and _pad_face):
					board.try_action("drop", -1)
				else:
					board.drop_front()
		elif KeyBinds.event_is(event, "drop_down"):
			if playing:
				hud.hide_info()
				board.try_action("drop", -1)
		elif KeyBinds.event_is(event, "ladder"):
			if playing:
				hud.hide_info()
				board.ladder_front()
		elif KeyBinds.event_is(event, "descend"):
			if playing:
				hud.hide_info()
				board.descend()
		elif KeyBinds.event_is(event, "rope"):
			if playing:
				hud.hide_info()
				board.try_action("rope", board.state.facing)
		elif KeyBinds.event_is(event, "points"):
			hud.toggle_info("points")
		elif KeyBinds.event_is(event, "controls"):
			hud.toggle_info("controls")
		elif KeyBinds.event_is(event, "hint"):
			hud.toggle_info("hint")
		elif KeyBinds.event_is(event, "undo", playing):
			if playing or (board.state.result != PuzzleState.Result.CLEARED and not hud.demo_end_open()):
				_undo()
		elif KeyBinds.event_is(event, "retry"):
			if not hud.demo_end_open():
				_retry()
		elif KeyBinds.event_is(event, "view"):
			set_zoom(not zoomed_in)
		elif KeyBinds.event_is(event, "cam_left"):
			_turn_camera(1.0)
		elif KeyBinds.event_is(event, "cam_right"):
			_turn_camera(-1.0)
		elif KeyBinds.event_is(event, "routes"):
			board.show_all = not board.show_all
			Sfx.play("ui_click")
		elif pad_down and event.button_index == JOY_BUTTON_X:
			if playing:
				hud.hide_info()
				board.special_front()
		elif (key_down and event.physical_keycode == KEY_ESCAPE) or (pad_down and event.button_index == JOY_BUTTON_START):
			if hud.info_visible():
				hud.hide_info()
			else:
				Sfx.play("ui_close")
				_to_menu()
		elif key_down and event.physical_keycode in [KEY_ENTER, KEY_KP_ENTER]:
			if hud.panel_open() and board.state.result == PuzzleState.Result.CLEARED:
				_next_stage()
			elif hud.info_visible():
				hud.hide_info()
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
		camera.angle = wrapf(camera.angle + event.relative.x / StackCamera.PIXEL_SCALE * StackCamera.MOUSE_SENSITIVITY * camera.sensitivity, -PI, PI)
		_free_pan += Vector2(0, -event.relative.y / StackCamera.PIXEL_SCALE / board.scale.x).rotated(camera.angle)

## 画面の向き mv へ歩く（face なら向きだけ変える）。
func _walk(mv: Vector2, face: bool) -> void:
	hud.hide_info()
	var dir := board.screen_to_dir(mv)
	if face:
		board.face(dir)
	else:
		board.try_action("move", dir)

## パッドのスティックと引き金：左スティックは1回倒すと1歩、LT は押している間「向きだけ」、RT で近く／全体。
func _pad_motion(event: InputEventJoypadMotion) -> void:
	match event.axis:
		JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y:
			var v := Vector2(Input.get_joy_axis(event.device, JOY_AXIS_LEFT_X), Input.get_joy_axis(event.device, JOY_AXIS_LEFT_Y))
			if v.length() < 0.3:
				_stick_dir = Vector2.ZERO
				return
			if v.length() < 0.65 or _stick_dir != Vector2.ZERO:
				return
			_stick_dir = Vector2(signf(v.x), 0) if absf(v.x) > absf(v.y) else Vector2(0, signf(v.y))
			if menus.visible or mode == "edit" or hud.panel_open():
				return
			_walk(_stick_dir, _pad_face)
		JOY_AXIS_TRIGGER_LEFT:
			_pad_face = event.axis_value > 0.5
		JOY_AXIS_TRIGGER_RIGHT:
			var down := event.axis_value > 0.6
			if down and not _rt_down and not menus.visible and mode != "edit":
				set_zoom(not zoomed_in)
			_rt_down = down if down or event.axis_value < 0.3 else _rt_down

## パッドの LB・RB：カメラを90°ずつ回す（ターンは使わない）。
func _turn_camera(sign_: float) -> void:
	if _cam_tween == null or not _cam_tween.is_valid():
		_cam_target = camera.angle
	else:
		_cam_tween.kill()
	_cam_target += sign_ * PI / 2.0
	_cam_tween = create_tween()
	_cam_tween.tween_property(camera, "angle", _cam_target, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	Sfx.play("ui_click")

## ホイールを押している間：自由に見る。離すと押す前の向きと場所へ戻る。
func set_free_look(on: bool) -> void:
	if on == _free_look:
		return
	if _cam_tween != null and _cam_tween.is_valid():
		_cam_tween.kill()
	_free_look = on
	if on:
		_free_angle = camera.angle
		_free_pan = Vector2.ZERO
	else:
		camera.angle = _free_angle
		_cam_target = _free_angle
		_free_pan = Vector2.ZERO

func _process(delta: float) -> void:
	if board.state == null:
		return
	_step_demo(delta)
	_step_job()
	# 詰まっているかを数える（遊んでいる間だけ。お手本・窓・メニューの間は数えない）
	if not menus.visible and mode in ["", "custom", "run"] and not hud.panel_open():
		progress.add_stat("secs", minf(delta, 0.25))
	if not menus.visible and mode in ["", "custom"] and not demo_on and not hud.panel_open() and board.state.result == PuzzleState.Result.PLAYING:
		var was := help.ready()
		help.tick(delta)
		if help.ready() and not was:
			hud.set_hint_ready(true, _has_demo())
	# 全体を見るとき：陸が画面で占める四角の真ん中を、上下の文字のあいだの真ん中に。近くで見るとき：主人公の方へ寄せる
	var target := board.center() if mode == "edit" else board.land_center()
	var th := 6.0
	if mode == "edit":
		pass
	elif zoomed_in and not board.demo:
		var land := ViewFit.land_rect(board.stage).size
		var k := clampf((maxf(land.x, land.y) * board.scale.x - 6.0) / 5.0, 0.3, 0.8)
		target = target.lerp(PuzzleBoard.world(board.state.hero), k)
		th = float(board.state.hero_z()) * StackSprite.LEVEL_PX * k - 2.0 + HUD_SHIFT
	else:
		var mid := ViewFit.screen_rect(board.stage, camera.angle).get_center()
		var shift := Vector2(mid.x, 0.0)
		if menus.visible and menus.page == "title":
			shift.x += TITLE_SHIFT / board.scale.x
		target += shift.rotated(camera.angle)
		th = -mid.y + HUD_SHIFT / board.scale.x
	target += _free_pan
	# はじめの画面では回り続けるので、遅れてついていかせず、すぐに合わせる
	var follow := 1.0 if board.demo and mode != "edit" else minf(1.0, delta * 4.0)
	camera.focus = camera.focus.lerp(target, follow)
	if mode != "edit" and not _free_look:
		th += _hero_nudge(target, th)
	camera.focus_height = lerpf(camera.focus_height, th, follow)
	if atmo:
		var cur_tex := board.occluder_texture()
		if cur_tex != null and cur_tex != _last_occ_tex:
			_last_occ_tex = cur_tex
			atmo.set_occluder_map(cur_tex, board.map_size_vec(), ShadowMap.HEIGHT_RANGE)
		atmo.board_scale = board.scale.x
		atmo.focus_height = camera.focus_height
		var lit := board.lights(atmo.is_dark())
		if menus.visible and menus.page in ["title", "ending"] and Regions.all_cleared(progress):
			lit.append([board.center(), 24.0, 120.0, 0.7, 0.9, 3.0])
		atmo.set_lights(lit)
	if hud.saying():
		hud.move_say(board.hero_hud_pos())
	if hud.visible and mode != "edit" and not board.demo and not demo_on and get_viewport().gui_get_hovered_control() == null:
		hud.set_aim_tip(board.hover_tip(), board.hover_urgent())
	else:
		hud.set_aim_tip("")

## 主人公が上下の文字の下に入りそうなら、そのぶんだけ画面を上下にずらす（ふだんは動かさない。#030）。
## 返り値は focus_height に足す量。上の文字は3行（〜34px）、下は1行（166px〜）。
const HERO_TOP := 34.0
const HERO_BOTTOM := 162.0
const HERO_HEAD := 22.0
func _hero_nudge(focus: Vector2, th: float) -> float:
	var z := board.scale.x
	var rel := (PuzzleBoard.world(board.state.hero) - focus).rotated(-camera.angle)
	var feet := 90.0 + z * (rel.y - float(board.state.hero_z()) * StackSprite.LEVEL_PX + th)
	var head := feet - z * HERO_HEAD
	var top_pad := hud.top_clearance(rel.x > 0.0) if hud != null and hud.visible else HERO_TOP
	if head < top_pad:
		return (top_pad - head) / z
	if feet > HERO_BOTTOM:
		return (HERO_BOTTOM - feet) / z
	return 0.0

# ---- 画面の確認 ----

var _late_move := []
func _apply_args() -> void:
	var frames := 12
	var late_at := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--late="):
			late_at = int(a.trim_prefix("--late="))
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
				if Challenges.of(id):
					progress.challenges[id] = true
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
					# 敵のタブ。狼と影を置き、溶岩ガメの道を決めている所
					editor.tool = "wolf"
					editor.click_cell(Vector2i(1, 1))
					editor.tool = "shadow"
					editor.click_cell(Vector2i(1, 4))
					editor.tool = "turtle"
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
		elif a.begins_with("--extra="):
			# やりこみのページ（0 試練・1 勝ち抜き・2 鉄球・3 記録）
			menus.extra_tab = int(a.trim_prefix("--extra="))
			show_menu("extra")
		elif a.begins_with("--challenge="):
			# 挑戦を先頭から N 個達成したことに（--menu などより前に置く）
			for id in Regions.all_ids().slice(0, int(a.trim_prefix("--challenge="))):
				progress.best[id] = 99
				progress.challenges[id] = true
		elif a.begins_with("--run="):
			# 勝ち抜き（`--run=boss`、`--run=r0:2` で2回失敗したところ）
			var rp := a.trim_prefix("--run=").split(":")
			progress.best[Marathon.course(rp[0])["need"]] = 99
			start_run(rp[0])
			for n in int(rp[1]) if rp.size() > 1 else 0:
				_run_miss("turns")
		elif a.begins_with("--ball="):
			PuzzleBoard.hero_ball = a.trim_prefix("--ball=")
			board.refresh_graphics()
		elif a.begins_with("--menu"):
			show_menu(a.trim_prefix("--menu=") if a.contains("=") else "title")
		elif a == "--embedded":
			# エディタの「ゲーム」タブの中で動いているときの、設定の注意を出す
			menus.embedded_note = true
			menus.refresh()
		elif a.begins_with("--codex="):
			# 図鑑でその id を選んだところ（`--codex=turtle:20` で説明を 20px 送る）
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
				board.history.append(board._with_log(board.state.clone()))
				if board.state.act(mv[0], mv[1], -1):
					board.move_log.append(m)
			board._rebuild_all()
			_on_changed()
			if board.state.result != PuzzleState.Result.PLAYING:
				_on_finished(board.state.result)
		elif a in ["--solve", "--solve=shard", "--solve=challenge"]:
			var moves: Array = {"--solve=shard": board.stage.shard_solution, "--solve=challenge": Challenges.of(stage_ids[current]).get("solution", [])}.get(a, board.stage.solution)
			for m in moves.slice(0, moves.size() - 1):
				var mv := PuzzleSolver.decode(m)
				board.state.act(mv[0], mv[1], -1)
				board.move_log.append(m)
			board._rebuild_all()
			_late_move = PuzzleSolver.decode(moves[-1])
			if late_at <= 0:
				board.try_action(_late_move[0], _late_move[1])
		elif a.begins_with("--late="):
			# --solve の最後の1手を N フレームあとに（倒した瞬間の火花などを写す。`--late=20 --frames=26`）
			late_at = int(a.trim_prefix("--late="))
		elif a.begins_with("--select="):
			board.selected[int(a.trim_prefix("--select="))] = true
		elif a == "--far":
			set_zoom(false)
		elif a == "--near":
			set_zoom(true)
		elif a == "--clean":
			# 文字を消して箱庭だけを写す（ストアの画像の素材）
			hud.visible = false
			menus.visible = false
			board._overlay.visible = false
		elif a == "--routes":
			board.show_all = true
		elif a == "--points":
			hud.show_info("points")
		elif a == "--controls":
			hud.show_info("controls")
		elif a == "--hint":
			help.fail()
			help.fail()
			hud.set_hint_ready(true, _has_demo())
			hud.show_info("hint")
		elif a == "--demo" or a.begins_with("--demo="):
			# お手本の途中（`--demo=3` で3手目まで進めたところ）
			start_demo()
			for n in int(a.trim_prefix("--demo=")) if a.contains("=") else 0:
				var mv := PuzzleSolver.decode(_demo_moves[_demo_i])
				_demo_i += 1
				board.state.act(mv[0], mv[1], -1)
			board._rebuild_all()
			hud.show_demo(_demo_i, _demo_moves.size())
			_demo_wait = 99.0
		elif a == "--demo-end":
			hud.show_demo_end()
		elif a.begins_with("--bump="):
			# 歩けない向きへ押したところ（`--bump=E`）
			board.try_action("move", PuzzleSolver.decode(a.trim_prefix("--bump="))[1])
		elif a == "--help-ready":
			for n in StuckHelp.RESTARTS:
				help.restart()
			hud.set_hint_ready(help.ready(), _has_demo())
		elif a.begins_with("--frames="):
			frames = int(a.trim_prefix("--frames="))
	if _shot_path != "":
		for i in frames:
			if i == late_at and not _late_move.is_empty():
				board.try_action(_late_move[0], _late_move[1])
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png(_shot_path)
		get_tree().quit()
