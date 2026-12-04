class_name KeyBinds
extends RefCounted
## キーの割り当て（2026-11-29、桜井さんの原則 #195 ボタン設定・#173）。アクションゲームの KeyBinds をパズルの動作に合わせたもの。
## 動作ごとにキーを2つまで持つ（物理キー：キーボードの並びが違っても、同じ場所のキー）。
## 設定の「キーの割り当て」で変え、Progress と一緒に progress.json に保存する。
## Esc（選ぶ画面へ・窓を閉じる）・Enter（次の面へ）・F11（全画面）・Shift（向きだけ変える）とマウスは変えない（FIXED）。
## 使うときは Godot の InputMap に入れる（apply）。ゲームパッドのボタンも同じ動作に入れる（PAD_BUTTONS）。
## パッドの LB・RB（カメラ）・RT（近く／全体）・LT（押しながらで向きだけ）・X（はしご・縄・降りる）は main.gd が受け持つ。

## 1つの動作に付けられるキーの数
const SLOTS := 2

## [動作の id, 画面に出す名前, はじめのキー]（はじめのキーは前と同じ）
const ACTIONS := [
	["move_up", "上へ歩く", [KEY_W, KEY_UP]],
	["move_down", "下へ歩く", [KEY_S, KEY_DOWN]],
	["move_left", "左へ歩く", [KEY_A, KEY_LEFT]],
	["move_right", "右へ歩く", [KEY_D, KEY_RIGHT]],
	["drop", "鉄球を落とす", [KEY_SPACE]],
	["drop_down", "真下に落とす", [KEY_Q]],
	["undo", "1手戻す", [KEY_X, KEY_BACKSPACE]],
	["retry", "やり直す", [KEY_R]],
	["ladder", "はしごを掛ける", [KEY_F]],
	["rope", "縄で渡る", [KEY_G]],
	["descend", "足場を降りる", [KEY_C]],
	["routes", "敵・仕掛け表示", [KEY_TAB]],
	["view", "近く／全体", [KEY_V]],
	["cam_left", "カメラ左回転", [KEY_1]],
	["cam_right", "カメラ右回転", [KEY_2]],
	["points", "ポイント", [KEY_Z]],
	["hint", "ヒント", [KEY_H]],
	["controls", "操作", [KEY_E]],
]

## 割り当てられないキー（ほかの決まった働きがある）
const FIXED := [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_F11, KEY_SHIFT]

## ゲームパッドのボタン（変えない）。動作 → [ボタン, ...]。軸は [軸, 向き(+1/-1)]（左スティックは main.gd が1歩ずつにする）。
const PAD_BUTTONS := {
	"move_up": [JOY_BUTTON_DPAD_UP],
	"move_down": [JOY_BUTTON_DPAD_DOWN],
	"move_left": [JOY_BUTTON_DPAD_LEFT],
	"move_right": [JOY_BUTTON_DPAD_RIGHT],
	"drop": [JOY_BUTTON_A],
	"undo": [JOY_BUTTON_B],
	"routes": [JOY_BUTTON_Y],
	"cam_left": [JOY_BUTTON_LEFT_SHOULDER],
	"cam_right": [JOY_BUTTON_RIGHT_SHOULDER],
	"retry": [JOY_BUTTON_BACK],
	"points": [JOY_BUTTON_RIGHT_STICK],
	"hint": [JOY_BUTTON_LEFT_STICK],
}
const PAD_AXES := {}
## 歩く動作と画面の向き
const MOVES := {"move_up": Vector2.UP, "move_down": Vector2.DOWN, "move_left": Vector2.LEFT, "move_right": Vector2.RIGHT}
## スティックの遊び（これより小さい傾きは0）
const DEADZONE := 0.25

## 動作 → [キー, キー]（0 は空き）
var keys := {}
## 最後に InputMap に入れた割り当て（画面の「F：開ける」などの文字に使う。label）
static var current: KeyBinds = null

func _init() -> void:
	reset()

## はじめの割り当てに戻す。
func reset() -> void:
	keys.clear()
	for a in ACTIONS:
		keys[a[0]] = _slots(a[2])

static func _slots(list: Array) -> Array:
	var out: Array = []
	for i in SLOTS:
		out.append(int(list[i]) if i < list.size() else 0)
	return out

static func ids() -> Array:
	return ACTIONS.map(func(a): return a[0])

static func title(action: String) -> String:
	for a in ACTIONS:
		if a[0] == action:
			return a[1]
	return action

func key_at(action: String, slot: int) -> int:
	return int(keys[action][slot]) if keys.has(action) and slot >= 0 and slot < SLOTS else 0

## key を使っている動作（なければ ""）。
func action_of(key: int) -> String:
	for a in keys:
		if key != 0 and key in keys[a]:
			return a
	return ""

## action の slot 番目に key を入れる。ほかの動作（または同じ動作のもう1つ）が使っていれば入れかえる
## （そちらには、こちらの前のキーが入る）。入れかえでその動作のキーがなくなるとき・割り当てられないキーは false。
func assign(action: String, slot: int, key: int) -> bool:
	if not keys.has(action) or slot < 0 or slot >= SLOTS or key == 0 or key in FIXED:
		return false
	var old: int = keys[action][slot]
	if old == key:
		return true
	var other := action_of(key)
	if other != "":
		var i: int = keys[other].find(key)
		if other != action and old == 0 and _count(other) <= 1:
			return false
		keys[other][i] = old
		_compact(other)
	keys[action][slot] = key
	_compact(action)
	return true

## action の slot 番目のキーを外す。最後の1つは外せない。
func clear(action: String, slot: int) -> bool:
	if key_at(action, slot) == 0 or _count(action) <= 1:
		return false
	keys[action][slot] = 0
	_compact(action)
	return true

func _count(action: String) -> int:
	return keys[action].filter(func(k): return k != 0).size()

## 空きを後ろへ（1つめがいつも埋まっている）。
func _compact(action: String) -> void:
	var list: Array = keys[action].filter(func(k): return k != 0)
	keys[action] = _slots(list)

func to_dict() -> Dictionary:
	var d := {}
	for a in keys:
		d[a] = (keys[a] as Array).duplicate()
	return d

## 保存したものを読む。壊れた値・割り当てられないキーは前のまま。同じキーが2つの動作にあれば、はじめに戻す。
func load_dict(d: Dictionary) -> void:
	for a in keys:
		var v = d.get(a)
		if not v is Array or (v as Array).is_empty():
			continue
		var list: Array = []
		var ok := true
		for k in v:
			if not (k is int or k is float) or int(k) in FIXED or int(k) < 0:
				ok = false
				break
			if int(k) != 0:
				list.append(int(k))
		if ok and not list.is_empty():
			keys[a] = _slots(list)
	var seen := {}
	for a in keys:
		for k in keys[a]:
			if k == 0:
				continue
			if seen.has(k):
				reset()
				return
			seen[k] = true

## InputMap に入れる（キーと、ゲームパッドのボタン・スティック）。
func apply() -> void:
	current = self
	for a in keys:
		if InputMap.has_action(a):
			InputMap.action_erase_events(a)
		else:
			InputMap.add_action(a, DEADZONE)
		for k in keys[a]:
			if k != 0:
				var ev := InputEventKey.new()
				ev.physical_keycode = k
				InputMap.action_add_event(a, ev)
		for b in PAD_BUTTONS.get(a, []):
			var jb := InputEventJoypadButton.new()
			jb.button_index = b
			InputMap.action_add_event(a, jb)
		if PAD_AXES.has(a):
			var jm := InputEventJoypadMotion.new()
			jm.axis = PAD_AXES[a][0]
			jm.axis_value = float(PAD_AXES[a][1])
			InputMap.action_add_event(a, jm)

## event が歩くキーなら、画面の向き（上キー＝Vector2.UP）。ちがえば ZERO。
static func move_dir(event: InputEvent, allow_echo := false) -> Vector2:
	for a in MOVES:
		if event_is(event, a, allow_echo):
			return MOVES[a]
	return Vector2.ZERO

## 動作のキーが押されているか。InputMap にまだなければ、はじめのキーで調べる。
static func pressed(action: String) -> bool:
	if InputMap.has_action(action):
		return Input.is_action_pressed(action)
	for a in ACTIONS:
		if a[0] == action:
			for k in a[2]:
				if Input.is_physical_key_pressed(k):
					return true
	return false

## event がその動作を押したところか。スティックの傾きは歩くためだけに使い、ここでは数えない
## （傾けている間ずっと届くので、メニューが流れてしまう）。
static func event_is(event: InputEvent, action: String, allow_echo := false) -> bool:
	if event is InputEventJoypadMotion:
		return false
	return InputMap.has_action(action) and event.is_action_pressed(action, allow_echo)

## 画面に出す、その動作の1つめのキーの名前（例「F」）。
static func label(action: String) -> String:
	if current != null:
		return key_name(current.key_at(action, 0))
	for a in ACTIONS:
		if a[0] == action:
			return key_name(a[2][0])
	return "?"

## キーの短い名前（画面に出す）。矢印は記号。
static func key_name(key: int) -> String:
	match key:
		0:
			return "－"
		KEY_UP:
			return "↑"
		KEY_DOWN:
			return "↓"
		KEY_LEFT:
			return "←"
		KEY_RIGHT:
			return "→"
		KEY_SPACE:
			return "Space"
		KEY_ESCAPE:
			return "Esc"
		KEY_CTRL:
			return "Ctrl"
		KEY_SHIFT:
			return "Shift"
		KEY_ALT:
			return "Alt"
		KEY_ENTER:
			return "Enter"
		KEY_TAB:
			return "Tab"
		KEY_BACKSPACE:
			return "BS"
		KEY_COMMA:
			return ","
		KEY_PERIOD:
			return "."
		KEY_BRACKETLEFT:
			return "["
		KEY_BRACKETRIGHT:
			return "]"
	var s := OS.get_keycode_string(key)
	return s.substr(0, 6) if s != "" else "?"
