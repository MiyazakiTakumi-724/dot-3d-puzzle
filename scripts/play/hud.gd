class_name PuzzleHud
extends CanvasLayer
## 遊んでいる間の画面の文字：ステージの名前・目標・ターン数・持ち物・操作、クリアとやられたときの窓。
## 画面の中央の窓（2026-11-27）：ポイント（Z でいつでも。新しいギミックが出たステージでは初めに出す）と、
## ヒント（同じステージで2回続けて失敗したときだけ、ヒントのボタンが出る）、操作の説明（E でいつでも）。
## 2026-11-29（桜井さんの原則でのレビュー）：ヒントとお手本は StuckHelp が決めたときに出す。ポイントとヒントは画面の下の帯にして箱庭を隠さない。
## 右上の3行目は、次の星の線（Progress.star_goal）。クリアの星は1つずつ出る。窓のボタンはキーとパッドでも選べる（focusable）。

signal next_pressed
signal run_again_pressed  ## 勝ち抜きをはじめからもう一度
signal retry_pressed
signal undo_pressed
signal menu_pressed
signal hint_pressed
signal demo_pressed
signal controls_pressed
signal points_pressed
signal cam_left_pressed
signal cam_right_pressed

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
var _info_kind := ""  # "points"・"hint"・"controls"・"intro"
var _controls := ""
var _points := ""
var _hint_text := ""
var _intro_title := ""
var _intro_text := ""
var _softlock_text := ""
var _shard_status := ""  # "" なし / "need" 未回収 / "got" 回収済み
var _hint_ready := false
var _hint_button: Button
var _demo_button: Button
var _demo_ready := false
var _help_row: HBoxContainer
## お手本を見せている間の帯
var _demo_label: Label
## ほめ言葉（「まとめて倒した！」など）
var _praise: Label
var _praise_t := -1.0
## 実績の知らせ（画面の上。何個か取れたら順に出す）。窓やメニューの上にも出るよう、別の層に置く
var _toast: Label
var _toast_t := -1.0
var _toast_queue: Array = []
const TOAST_TIME := 3.2
## 歩けない理由（主人公の頭の上）
var _say: Label
var _say_t := -1.0
var _say_pos := Vector2.ZERO
## クリアの窓の星：出す数（1つずつ出す）と、「最短！」の印
var _star_count := 0
var _stars_shown := 0
var _best_stamp: Label
var _hud_bar: HBoxContainer
var _menu_btn: Button
var _undo_btn: Button
var _retry_btn: Button
var _help_bar: HBoxContainer
var _controls_btn: Button
var _points_btn: Button
var _aim_tip: Label
var _softlock_tip: Label
var _pad_mode := false
var _back_label := ""
var _panel_dim: ColorRect
var _panel: PanelContainer
var _panel_title: Label
var _panel_stars: Label
var _panel_text: Label
## クリアの窓に出す、瞳の記憶（新しく記憶のかけらを持ち帰ったとき）
var _panel_memory: Label
var _panel_buttons: HFlowContainer
## 挑戦（Challenges）：遊んでいる間の1行（左上の3行目）と、クリアの窓の1行
var _challenge: Label
var _panel_challenge: Label
var _challenge_text := ""
## 勝ち抜き：右上に出すのこりの回数など
var _run_text := ""
var _panel_t := 0.0

func _ready() -> void:
	layer = 2
	var root := Control.new()
	root.size = Vector2(320, 180)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_title = _label(root, Vector2(6, 4), true)
	_goal = _label(root, Vector2(6, 19))
	_challenge = _label(root, Vector2(6, 31))
	_challenge.visible = false
	_items = _label(root, Vector2(164, 43))
	_items.size = Vector2(150, 12)
	_items.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_items.modulate = GOLD
	_turns = _label(root, Vector2(214, 4), true)
	_turns.size = Vector2(100, 14)
	_turns.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# 星の線は目標の行と重ならないよう、ターン数の2つ下の行（目標の文が長い面がある）
	_best = _label(root, Vector2(150, 31))
	_best.size = Vector2(164, 12)
	_best.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_best.modulate = DIM
	# ヒントとお手本のボタン（詰まったときだけ。StuckHelp）
	_help_row = HBoxContainer.new()
	_help_row.add_theme_constant_override("separation", 3)
	_help_row.position = Vector2(6, 33)
	root.add_child(_help_row)
	_hint_button = Button.new()
	_hint_button.text = "ヒント（%s）" % KeyBinds.label("hint")
	UiText.style_button(_hint_button)
	_hint_button.focus_mode = Control.FOCUS_NONE
	_hint_button.visible = false
	_hint_button.pressed.connect(func(): Sfx.play("ui_click"); hint_pressed.emit())
	_help_row.add_child(_hint_button)
	_demo_button = Button.new()
	_demo_button.text = "お手本を見る"
	UiText.style_button(_demo_button)
	_demo_button.focus_mode = Control.FOCUS_NONE
	_demo_button.visible = false
	_demo_button.pressed.connect(func(): Sfx.play("ui_click"); demo_pressed.emit())
	_help_row.add_child(_demo_button)
	_demo_label = _label(root, Vector2(0, 150))
	_demo_label.size = Vector2(320, 12)
	_demo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_demo_label.modulate = GOLD
	_demo_label.visible = false
	_praise = _label(root, Vector2(0, 136), true)
	_praise.size = Vector2(320, 14)
	_praise.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_praise.modulate = GOLD
	_praise.visible = false
	_toast = _label(root, Vector2(0, 146))
	var tbox := StyleBoxFlat.new()
	tbox.bg_color = PANEL_BG
	tbox.border_color = Color.WHITE
	tbox.set_border_width_all(1)
	tbox.set_content_margin_all(3)
	_toast.add_theme_stylebox_override("normal", tbox)
	_toast.modulate = GOLD
	_toast.visible = false
	_toast.z_index = 10
	_say = _label(root, Vector2.ZERO)
	_say.modulate = Color(1, 0.9, 0.75)
	_say.visible = false
	_aim_tip = _label(root, Vector2(6, 150))
	_aim_tip.size = Vector2(308, 12)
	_aim_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aim_tip.modulate = Color(1, 0.94, 0.78)
	_aim_tip.visible = false
	_softlock_tip = _label(root, Vector2(6, 138))
	_softlock_tip.size = Vector2(308, 12)
	_softlock_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_softlock_tip.modulate = Color(1.0, 0.78, 0.35)
	_softlock_tip.visible = false
	# 下左：一覧（またはためし時の「作る画面」）・戻す・やり直す・カメラ回転
	_hud_bar = HBoxContainer.new()
	_hud_bar.add_theme_constant_override("separation", 2)
	_hud_bar.position = Vector2(4, 163)
	root.add_child(_hud_bar)
	_menu_btn = _hud_button(_hud_bar, "一覧", 28, func(): Sfx.play("ui_close"); menu_pressed.emit())
	_undo_btn = _hud_button(_hud_bar, "戻す", 28, func(): undo_pressed.emit())
	_retry_btn = _hud_button(_hud_bar, "最初", 28, func(): retry_pressed.emit())
	_hud_button(_hud_bar, "↺", 16, func(): cam_left_pressed.emit())
	_hud_button(_hud_bar, "↻", 16, func(): cam_right_pressed.emit())
	# 下右：操作の説明（E / Start）・ポイント（Z / R3）。マウスでもクリックできる
	_help_bar = HBoxContainer.new()
	_help_bar.add_theme_constant_override("separation", 2)
	root.add_child(_help_bar)
	_controls_btn = _hud_button(_help_bar, "", 42, func(): controls_pressed.emit())
	_points_btn = _hud_button(_help_bar, "", 54, func(): points_pressed.emit())
	_refresh_key_hints()
	_build_info(root)
	_build_panel(root)

func _hud_button(parent: Control, text: String, w: float, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	UiText.style_button(b)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(w, 0)
	b.pressed.connect(on_press)
	parent.add_child(b)
	return b

func _layout_help_bar() -> void:
	var w := _help_bar.get_combined_minimum_size().x
	_help_bar.position = Vector2(roundf(316.0 - w), 163.0)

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
	_panel_dim = ColorRect.new()
	_panel_dim.color = Color(0, 0, 0, 0.45)
	_panel_dim.size = Vector2(320, 180)
	_panel_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel_dim.visible = false
	root.add_child(_panel_dim)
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
	# 「最短！」の印（星のあとに、少し傾けて押す）
	_best_stamp = UiText.label(true)
	_best_stamp.text = "最短！"
	_best_stamp.modulate = Color(1, 0.55, 0.35)
	_best_stamp.rotation = -0.2
	_best_stamp.visible = false
	_best_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_text = UiText.label()
	_panel_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_panel_text)
	_panel_challenge = UiText.label()
	_panel_challenge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel_challenge.visible = false
	v.add_child(_panel_challenge)
	_panel_memory = UiText.label()
	_panel_memory.custom_minimum_size = Vector2(230, 0)
	_panel_memory.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_panel_memory.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel_memory.modulate = Color(0.75, 0.9, 1.0)
	_panel_memory.visible = false
	v.add_child(_panel_memory)
	# ボタンが多いとき（ターン切れ）は2行に折り返す
	_panel_buttons = HFlowContainer.new()
	_panel_buttons.add_theme_constant_override("h_separation", 4)
	_panel_buttons.add_theme_constant_override("v_separation", 3)
	_panel_buttons.alignment = FlowContainer.ALIGNMENT_CENTER
	_panel_buttons.custom_minimum_size = Vector2(250, 0)
	v.add_child(_panel_buttons)
	_panel.visible = false
	root.add_child(_panel)
	root.add_child(_best_stamp)

## ステージのはじめ。show_points なら、ポイントの窓を出す（新しいものが出るステージ）。
## 窓の「選ぶ画面へ」のボタンの名前（カスタムでは一覧へ・作る画面へ）
var menu_label := "ステージを選ぶ"

func _accept_key() -> String:
	return "A" if _pad_mode else "Enter"

func _cancel_key() -> String:
	return "Start" if _pad_mode else "Esc"

func _undo_key() -> String:
	return "B" if _pad_mode else KeyBinds.label("undo")

func _retry_key() -> String:
	return "Back" if _pad_mode else KeyBinds.label("retry")

func _hint_key() -> String:
	return "L3" if _pad_mode else KeyBinds.label("hint")

func _points_key() -> String:
	return "R3" if _pad_mode else KeyBinds.label("points")

func _refresh_key_hints() -> void:
	_hint_button.text = "ヒント(%s)" % _hint_key()
	_controls_btn.text = "操作(%s)" % KeyBinds.label("controls")
	_points_btn.text = "ポイント(%s)" % _points_key()
	if _softlock_text != "":
		set_softlock_tip(_softlock_text)
	_layout_help_bar.call_deferred()

func set_pad_mode(on: bool) -> void:
	if _pad_mode == on:
		return
	_pad_mode = on
	_refresh_key_hints()

func set_can_undo(on: bool) -> void:
	_undo_btn.disabled = not on

func set_aim_tip(text: String, urgent := false) -> void:
	_aim_tip.text = text
	_aim_tip.modulate = Color(1, 0.52, 0.45) if urgent else Color(1, 0.94, 0.78)
	_aim_tip.visible = text != "" and not _info_box.visible and not _panel.visible and not _demo_label.visible

func set_softlock_tip(why: String) -> void:
	_softlock_text = why
	_softlock_tip.text = ("%s（%s で1手戻す）" % [why, _undo_key()]) if why != "" else ""
	_softlock_tip.visible = _softlock_text != "" and not _info_box.visible and not _panel.visible and not _demo_label.visible

func _refresh_tips() -> void:
	var allow := not _info_box.visible and not _panel.visible and not _demo_label.visible
	_aim_tip.visible = _aim_tip.text != "" and allow
	_softlock_tip.visible = _softlock_text != "" and allow

func top_clearance(on_right: bool) -> float:
	var h := 34.0
	if not on_right and _challenge.visible:
		h = maxf(h, 46.0)
	if not on_right and (_hint_button.visible or _demo_button.visible):
		h = maxf(h, _help_row.position.y + 15.0)
	if on_right and _items.text != "":
		h = maxf(h, minf(70.0, 44.0 + float(_items.text.split("\n").size()) * 11.0))
	return h

## number が数字でなければ（「カスタム」「ためし」）、「ステージ」を付けない。
func show_stage(number: String, s: StageData, show_points: bool, shard_status := "") -> void:
	var numbered := not number.is_empty() and (number[0].is_valid_int() or number.begins_with("裏"))
	_title.text = ("ステージ %s　%s" if numbered else "%s　%s") % [number, s.name]
	_shard_status = shard_status
	_refresh_key_hints()
	_points = s.points
	_hint_text = s.hint
	set_hint_ready(false)
	_controls = help_text(s)
	set_challenge("")
	set_run("")
	hide_panel()
	hide_info()
	set_aim_tip("")
	set_softlock_tip("")
	if show_points and _points != "":
		show_info("points")

## 操作の説明（E で出す窓）。そのステージで使う操作だけ足す。キーは割り当て（KeyBinds）の名前。
static func help_text(s: StageData) -> String:
	var kinds := s.kinds()
	var k := func(a: String) -> String: return KeyBinds.label(a)
	# 画面（180px）に収まるように、1行に2つまでまとめる（全部の道具がある面でも9行まで）
	var lines := ["%s%s%s%s・矢印　歩く（1ターン）　Shift＋方向　向きだけ" % [k.call("move_up"), k.call("move_left"), k.call("move_down"), k.call("move_right")],
		"%s・となりをクリック　鉄球を落とす" % k.call("drop")]
	if kinds.has("platform"):
		lines.append("浮き足場で　%s　真下へ降りる　%s　真下へ鉄球" % [k.call("descend"), k.call("drop_down")])
	var tools := PackedStringArray()
	if kinds.has("ladder"):
		tools.append("%s　はしごを掛ける" % k.call("ladder"))
	if kinds.has("rope"):
		tools.append("%s　縄で2マス先へ" % k.call("rope"))
	if not tools.is_empty():
		lines.append("　".join(tools))
	lines.append("右クリック　敵と仕掛けの動き　%s　全部の動き" % k.call("routes"))
	lines.append("右ドラッグ・%s/%s　カメラを回す　%s　近く／全体" % [k.call("cam_left"), k.call("cam_right"), k.call("view")])
	lines.append("ホイール長押し　自由に見る")
	lines.append("%s　1手戻す　%s　やり直す　%s　ポイント" % [k.call("undo"), k.call("retry"), k.call("points")])
	lines.append("キーは設定で変えられる。ゲームパッドでも遊べる")
	return "\n".join(lines)

## 左下の戻るボタンの名前（"" なら「一覧」、ためしている間は「作る画面」）。
func set_back(label: String) -> void:
	_back_label = label
	_menu_btn.text = "作る画面" if label != "" else "一覧"
	_menu_btn.custom_minimum_size.x = 46 if label != "" else 28

## 詰まったときのボタンを出す（StuckHelp）。ヒントはヒントの言葉がある面だけ、お手本は手順がある面だけ（demo）。
func set_hint_ready(on: bool, demo := false) -> void:
	_hint_ready = on and _hint_text != ""
	_demo_ready = on and demo
	_hint_button.visible = _hint_ready
	_demo_button.visible = _demo_ready

func hint_ready() -> bool:
	return _hint_ready

func demo_ready() -> bool:
	return _demo_ready

## お手本を見せている間の帯（i 手目 / n 手）。n が 0 なら隠す。
func show_demo(i: int, n: int) -> void:
	_demo_label.visible = n > 0
	_help_row.visible = n <= 0
	_hud_bar.visible = n <= 0
	_help_bar.visible = n <= 0
	if n > 0:
		_aim_tip.visible = false
		_softlock_tip.visible = false
	else:
		_refresh_tips()
	_demo_label.text = "お手本　%d / %d　　何かキーかクリックで止める" % [i, n]

## お手本が終わった窓：やってみる（はじめから）か、もう一度見るか。
func show_demo_end() -> void:
	_panel_memory.visible = false
	_panel_challenge.visible = false
	_panel_title.text = "お手本おわり"
	_panel_title.modulate = GOLD
	_panel_stars.text = ""
	_panel_text.text = "こんどは自分でやってみよう"
	_set_buttons([["やってみる（%s）" % _accept_key(), retry_pressed], ["もう一度見る", demo_pressed], ["選ぶ画面（%s）" % _cancel_key(), menu_pressed]])
	_open_panel()

## 挑戦の1行（"" なら出さない）。broken はもう条件をやぶった、done は前に達成したことがある。
func set_challenge(text: String, broken := false, done := false) -> void:
	_challenge_text = text
	_challenge.visible = text != ""
	_challenge.text = "%s挑戦：%s%s" % ["◎" if done else "", text, "　×" if broken else ""]
	_challenge.modulate = Color(0.72, 0.62, 0.6) if broken else (GOLD if done else Color(0.75, 0.9, 1.0))
	_help_row.position.y = 44.0 if text != "" else 33.0

## 勝ち抜きの右上の行（のこりの回数と合計ターン。"" なら出さない）。
func set_run(text: String) -> void:
	_run_text = text

## 勝ち抜きのおわりの窓（title と本文、もう一度のボタンと一覧へのボタン）。
func show_run_end(title: String, text: String, good: bool) -> void:
	_panel_memory.visible = false
	_panel_challenge.visible = false
	_panel_title.text = title
	_panel_title.modulate = GOLD if good else Color(1, 0.55, 0.5)
	_panel_stars.text = ""
	_panel_text.text = text
	_set_buttons([["もう一度挑む", run_again_pressed], ["一覧へ（%s）" % _cancel_key(), menu_pressed]])
	_open_panel()

## 主人公の頭の上に、歩けない理由を少しの間出す（#104）。pos は画面の文字の層での位置。
func say(text: String, pos: Vector2) -> void:
	_say.text = text
	_say.visible = true
	_say.reset_size()
	_say_t = 0.0
	move_say(pos)

func saying() -> bool:
	return _say_t >= 0.0

## 理由の言葉の位置（主人公の頭の上）。カメラが動いてもついていく。
func move_say(pos: Vector2) -> void:
	var w := _say.get_combined_minimum_size().x
	_say_pos = pos - Vector2(w * 0.5, 0)
	# 画面の外や上の文字に重ならないように（主人公が画面の上の方にいるときは足元の下に出す）
	if _say_pos.y < 46.0:
		_say_pos.y += 40.0
	_say_pos.x = clampf(_say_pos.x, 4.0, 316.0 - w)

## ほめ言葉を画面の上の方に少しの間出す（「まとめて倒した！」など。#095）。
func praise(text: String) -> void:
	_praise.text = text
	_praise.visible = true
	_praise_t = 0.0

## 実績が取れた知らせ。
func achieved(title: String) -> void:
	_toast_queue.append("実績　%s" % title)

## 新しく開いたもの（試練の箱庭・鉄球の見た目）の知らせ。
func notice(text: String) -> void:
	_toast_queue.append(text)

func _step_toast(delta: float) -> void:
	if _toast_t < 0.0:
		if _toast_queue.is_empty():
			return
		_toast.text = _toast_queue.pop_front()
		_toast.visible = true
		_toast.reset_size()
		_toast.position.x = roundf((320.0 - _toast.size.x) * 0.5)
		_toast_t = 0.0
		Sfx.play("level_up", null, -8.0)
	_toast_t += delta
	_toast.position.y = 146.0 + 14.0 * maxf(0.0, 1.0 - _toast_t * 5.0)
	_toast.modulate.a = clampf((TOAST_TIME - _toast_t) * 3.0, 0.0, 1.0)
	if _toast_t >= TOAST_TIME:
		_toast_t = -1.0
		_toast.visible = false

## 中央の窓：kind は "points"（ポイント）か "hint"（ヒント）。同じものをもう一度出すと閉じる。
func toggle_info(kind: String) -> void:
	if _info_box.visible and _info_kind == kind:
		hide_info()
	else:
		show_info(kind)

func show_intro(region_name: String, text: String) -> void:
	if text == "":
		return
	_intro_title = "― %s ―" % region_name
	_intro_text = text
	show_info("intro")

func show_info(kind: String) -> void:
	var text: String = {"points": _points, "hint": _hint_text, "controls": _controls, "intro": _intro_text}.get(kind, "")
	if text == "" or (kind == "hint" and not _hint_ready):
		return
	_info_kind = kind
	_info_title.text = {"points": "ポイント", "hint": "ヒント", "controls": "操作", "intro": _intro_title}[kind]
	_info_text.text = text
	# ポイントとヒントは画面の下の帯（箱庭を隠さない。2026-11-29、#017・#085）。操作の説明・地域導入は真ん中
	_info_text.custom_minimum_size = Vector2(270 if kind == "intro" else 296, 0)
	var foot_key: String = _points_key() if kind == "points" else (_hint_key() if kind == "hint" else KeyBinds.label("controls"))
	if kind == "intro":
		_info_foot.text = "クリック・歩くと閉じる"
	else:
		_info_foot.text = "%s で閉じる（歩くと消える）" % foot_key if kind != "controls" else "%s で閉じる" % foot_key
	_info_title.visible = kind != "points"
	_info_box.visible = true
	_aim_tip.visible = false
	_softlock_tip.visible = false
	_info_box.reset_size()
	_info_box.size = _info_box.get_combined_minimum_size()
	if kind in ["controls", "intro"]:
		_info_box.position = ((Vector2(320, 180) - _info_box.size) * 0.5).round()
	else:
		_info_box.position = Vector2(round((320 - _info_box.size.x) * 0.5), 164 - _info_box.size.y)
	Sfx.play("ui_open")

func hide_info() -> void:
	_info_box.visible = false
	_refresh_tips()

func info_visible() -> bool:
	return _info_box.visible

func update_state(st: PuzzleState) -> void:
	var goals := PackedStringArray()
	for o in st.stage.objectives:
		if o == "goal":
			goals.append("旗まで行く")
		elif o == "defeat":
			goals.append("敵をすべて倒す（のこり%d）" % st.alive_count())
	_goal.text = "目標：" + "・".join(goals)
	var left := st.stage.par - st.turn
	_turns.text = "ターン %d / %d" % [st.turn, st.stage.par]
	_turns.modulate = Color(1, 0.45, 0.4) if left <= 2 else Color.WHITE
	_best.text = star_line(st)
	_best.modulate = GOLD if (not st.shard_got and st.stage.best > 0 and Progress.star_goal(st.turn, st.stage.best, st.stage.par).x > 0) else DIM
	var items := PackedStringArray()
	if _run_text != "":
		items.append(_run_text)
	if st.balls_held > 1:
		items.append("鉄球 ×%d" % st.balls_held)
	elif not st.has_ball:
		# 地面に鉄球（予備の鉄球も）があるときだけ「地面」。どこにもなければ「なし」
		items.append("鉄球は地面" if not st.balls.is_empty() else "鉄球なし")
	if st.ropes_held > 0:
		items.append("縄 ×%d（%s で渡る）" % [st.ropes_held, KeyBinds.label("rope")])
	if st.shard_got:
		items.append("記憶のかけら ◆")
	elif _shard_status == "need":
		items.append("記憶のかけら ◇ 未回収")
	elif _shard_status == "got":
		items.append("記憶のかけら ◆ 回収済")
	if st.ladders_held > 0:
		items.append("はしご ×%d（%s で掛ける）" % [st.ladders_held, KeyBinds.label("ladder")])
	_items.text = "\n".join(items)

## 右上の3行目：次の星の線（#023 目の前に吊るす）。かけら取得中・最短の分からない面（ためし）は残りのターン数。
static func star_line(st: PuzzleState) -> String:
	if st.result == PuzzleState.Result.CLEARED:
		return ""
	if st.shard_got:
		return "かけら取得中（のこり %d）" % maxi(0, st.stage.par - st.turn)
	if st.stage.best <= 0:
		return "のこり %d" % maxi(0, st.stage.par - st.turn)
	var g := Progress.star_goal(st.turn, st.stage.best, st.stage.par)
	if g.x <= 0:
		return "のこり 0"
	return "%sは %dターンまで" % ["★".repeat(g.x), g.y]

## memory：下に足す言葉（新しく持ち帰った記憶のかけらの記憶など。なければ ""）。
## shard_clear が true のとき（かけら回収でクリア）は星の評価を表示しない。
func show_clear(turns: int, s: StageData, stars: int, new_record: bool, has_next: bool, memory := "", next_text := "次のステージへ", shard_clear := false, show_stars := true, can_retry := true) -> void:
	_panel_title.text = "クリア！"
	_panel_title.modulate = GOLD
	var with_stars := show_stars and not shard_clear
	if with_stars:
		# 星は窓が出てから1つずつ（_process）。はじめは空の星だけ
		_star_count = stars
		_stars_shown = 0
		_panel_stars.text = "☆☆☆"
	else:
		_star_count = 0
		_stars_shown = 0
		_panel_stars.text = ""
	var lines := ["%dターン（目標 %d）" % [turns, s.par]]
	if shard_clear:
		lines.append("記憶のかけらを持ち帰った！" if memory != "" else "かけら回収でクリア！")
	elif show_stars:
		if turns <= s.best:
			lines.append("最短の手数でクリア！")
		else:
			lines.append("最短は %dターン" % s.best)
		if new_record:
			lines.append("記録を更新した")
	_panel_text.text = "\n".join(lines)
	_panel_memory.visible = memory != ""
	_panel_memory.text = memory
	_panel_challenge.visible = false
	_set_buttons([[next_text + "（%s）" % _accept_key(), next_pressed] if has_next else [menu_label + "（%s）" % _accept_key(), menu_pressed],
		["もう一度（%s）" % _retry_key(), retry_pressed]] if can_retry else [[next_text + "（%s）" % _accept_key(), next_pressed]])
	_open_panel()
	_best_stamp.visible = false
	_best_stamp.set_meta("show", with_stars and turns <= s.best and s.best > 0)

## クリアの窓に挑戦の行を足す。got は今回達成した、had は前から達成していた。
func show_clear_challenge(text: String, got: bool, had: bool) -> void:
	_panel_challenge.visible = text != ""
	if got:
		_panel_challenge.text = "◎ 挑戦を達成！　%s" % text if not had else "◎ 挑戦　%s" % text
	else:
		_panel_challenge.text = ("◎ 挑戦　%s（達成ずみ）" if had else "挑戦　%s") % text
	_panel_challenge.modulate = GOLD if got else Color(0.75, 0.9, 1.0)

## クリアの窓の下の言葉を替える（ためしたあとの最短の計算が終わったとき）。
func set_clear_note(text: String) -> void:
	_panel_memory.visible = text != ""
	_panel_memory.text = text

## run_left が 0 以上なら勝ち抜きの途中（のこり run_left 回。戻す・ヒントは出さない）。
func show_fail(reason: String, run_left := -1) -> void:
	_panel_memory.visible = false
	_panel_challenge.visible = false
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
		"give_up":
			_panel_title.text = "やり直し"
			_panel_text.text = "この面をはじめから"
		_:
			_panel_title.text = "ターン切れ"
			_panel_text.text = "目標のターン数を使い切った"
	if run_left >= 0:
		_panel_text.text += "\nあと%d回失敗すると、おわり" % run_left
		_set_buttons([["もう一度（%s）" % _accept_key(), retry_pressed], ["やめる（%s）" % _cancel_key(), menu_pressed]])
		_open_panel()
		return
	var buttons := [["1手戻す（%s）" % _undo_key(), undo_pressed], ["やり直す（%s）" % _retry_key(), retry_pressed]]
	if _hint_ready:
		buttons.append(["ヒント（%s）" % _hint_key(), hint_pressed])
	if _demo_ready:
		buttons.append(["お手本を見る", demo_pressed])
	buttons.append(["選ぶ画面（%s）" % _cancel_key(), menu_pressed])
	_set_buttons(buttons)
	_open_panel()

func hide_panel() -> void:
	_panel_dim.visible = false
	_panel.visible = false
	_best_stamp.visible = false
	_refresh_tips()
	var f := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if f != null and _panel.is_ancestor_of(f):
		f.release_focus()

func demo_end_open() -> bool:
	return _panel.visible and _panel_title.text == "お手本おわり"

func panel_open() -> bool:
	return _panel.visible

func _set_buttons(list: Array) -> void:
	for c in _panel_buttons.get_children():
		c.queue_free()
	for item in list:
		var b := Button.new()
		b.text = item[0]
		UiText.style_button(b)
		focusable(b)
		var sig: Signal = item[1]
		b.pressed.connect(func(): Sfx.play("ui_click"); sig.emit())
		_panel_buttons.add_child(b)

## キー（矢印・Enter）とパッド（十字・A）でも選べるボタンにする。選んでいるボタンは金色のふち（2026-11-29、#104・#195）。
static func focusable(b: Button) -> void:
	b.focus_mode = Control.FOCUS_ALL
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0)
	box.border_color = GOLD
	box.set_border_width_all(1)
	box.draw_center = false
	b.add_theme_stylebox_override("focus", box)

func _open_panel() -> void:
	_panel_stars.visible = _panel_stars.text != ""
	_panel_dim.visible = true
	_panel.visible = true
	_aim_tip.visible = false
	_softlock_tip.visible = false
	_panel.reset_size()
	_panel_t = 0.0
	_layout_panel()
	# 1つめのボタンを選んでおく（Enter・Space・パッドの A で押せる）
	_focus_first.call_deferred()

func _focus_first() -> void:
	if not _panel.visible:
		return
	for b in _panel_buttons.get_children():
		if b is Button and not b.is_queued_for_deletion():
			b.grab_focus()
			return

func _layout_panel() -> void:
	var sz := _panel.get_combined_minimum_size()
	_panel.size = sz
	_panel.position = Vector2(roundf((320.0 - sz.x) * 0.5), clampf((180.0 - sz.y) * 0.5 - 6.0, 4.0, maxf(4.0, 176.0 - sz.y)))

func _process(delta: float) -> void:
	_step_toast(delta)
	if _panel.visible:
		_panel_t += delta
		_layout_panel()
		# 出てくるときに少し弾む
		var k := minf(1.0, _panel_t / 0.25)
		_panel.scale = Vector2.ONE * (0.85 + 0.15 * (1.0 - pow(1.0 - k, 3.0)))
		_panel.pivot_offset = _panel.size * 0.5
		_step_stars()
	if _say_t >= 0.0:
		_say_t += delta
		_say.position = (_say_pos + Vector2(0, -_say_t * 6.0)).round()
		_say.modulate.a = clampf(1.4 - _say_t, 0.0, 1.0)
		if _say_t > 1.4:
			_say_t = -1.0
			_say.visible = false
	if _praise_t >= 0.0:
		_praise_t += delta
		_praise.position.y = 136.0 - _praise_t * 8.0
		_praise.modulate.a = clampf(1.6 - _praise_t, 0.0, 1.0)
		var pop := 1.0 + 0.4 * maxf(0.0, 1.0 - _praise_t * 6.0)
		_praise.pivot_offset = _praise.size * 0.5
		_praise.scale = Vector2.ONE * pop
		if _praise_t > 1.6:
			_praise_t = -1.0
			_praise.visible = false

## クリアの星を1つずつ出す（上がっていく音と一緒に。#095 ほめてやれ）。そのあと「最短！」の印。
const STAR_FIRST := 0.3
const STAR_STEP := 0.22

func _step_stars() -> void:
	if _panel_title.text != "クリア！" or _panel_stars.text == "":
		return
	var want := clampi(int((_panel_t - STAR_FIRST) / STAR_STEP) + 1, 0, _star_count) if _panel_t >= STAR_FIRST else 0
	while _stars_shown < want:
		_stars_shown += 1
		Sfx.play("coin", null, -2.0 + _stars_shown * 1.5, 0.0, 1.0 + 0.2 * _stars_shown)
	_panel_stars.text = "★".repeat(_stars_shown) + "☆".repeat(3 - _stars_shown)
	var stamp_at := STAR_FIRST + STAR_STEP * _star_count + 0.1
	if _best_stamp.get_meta("show", false) and not _best_stamp.visible and _panel_t >= stamp_at:
		_best_stamp.visible = true
		_best_stamp.position = _panel.position + Vector2(_panel.size.x - 40, 4)
		Sfx.play("level_up", null, -4.0)
	if _best_stamp.visible:
		var q := clampf((_panel_t - stamp_at) / 0.15, 0.0, 1.0)
		_best_stamp.pivot_offset = _best_stamp.size * 0.5
		_best_stamp.scale = Vector2.ONE * lerpf(2.0, 1.0, q)
