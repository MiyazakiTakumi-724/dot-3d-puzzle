extends GutTest
## キーの割り当て（2026-11-29、桜井さんの原則 #195 ボタン設定・#173）

func test_defaults_keep_the_current_keys():
	var k := KeyBinds.new()
	assert_eq(k.key_at("move_left", 0), KEY_A)
	assert_eq(k.key_at("move_left", 1), KEY_LEFT)
	assert_eq(k.key_at("drop", 0), KEY_SPACE)
	assert_eq(k.key_at("undo", 0), KEY_X)
	assert_eq(k.key_at("undo", 1), KEY_BACKSPACE)
	assert_eq(k.key_at("retry", 0), KEY_R)
	assert_eq(k.key_at("points", 0), KEY_Z, "ポイントは Z のまま（ユーザーの指示）")
	assert_eq(k.key_at("ladder", 0), KEY_F)
	assert_eq(k.key_at("rope", 0), KEY_G)
	assert_eq(k.key_at("descend", 0), KEY_C)
	assert_eq(k.key_at("drop_down", 0), KEY_Q)
	assert_eq(k.key_at("cam_left", 0), KEY_1)
	assert_eq(k.key_at("cam_right", 0), KEY_2)
	assert_eq(k.key_at("routes", 0), KEY_TAB)
	assert_eq(k.action_of(KEY_ESCAPE), "")

func test_assign_swaps_and_refuses_to_leave_an_action_empty():
	var k := KeyBinds.new()
	assert_true(k.assign("drop", 0, KEY_R))
	assert_eq(k.key_at("drop", 0), KEY_R)
	assert_eq(k.key_at("retry", 0), KEY_SPACE, "やり直しには前のキー")
	assert_false(k.assign("drop", 1, KEY_SPACE), "やり直しのキーがなくなるので入れない")

func test_fixed_keys():
	var k := KeyBinds.new()
	for key in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_F11, KEY_SHIFT]:
		assert_false(k.assign("drop", 0, key))

func test_clear_keeps_one():
	var k := KeyBinds.new()
	assert_true(k.clear("undo", 0))
	assert_eq(k.key_at("undo", 0), KEY_BACKSPACE)
	assert_false(k.clear("undo", 0))

func test_load_broken_falls_back():
	var k := KeyBinds.new()
	k.load_dict({"drop": [KEY_R], "retry": [KEY_R]})
	assert_eq(k.to_dict(), KeyBinds.new().to_dict())

func test_apply_and_event_is():
	var k := KeyBinds.new()
	k.assign("points", 0, KEY_P)
	k.apply()
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_P
	ev.pressed = true
	assert_true(KeyBinds.event_is(ev, "points"))
	assert_false(KeyBinds.event_is(ev, "drop"))
	assert_eq(KeyBinds.label("points"), "P")
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	pad.pressed = true
	assert_true(KeyBinds.event_is(pad, "drop"), "パッドの A で鉄球")
	KeyBinds.new().apply()

## 歩く向き（画面の上下左右）。押したキーがどの向きか
func test_move_dir():
	var k := KeyBinds.new()
	k.apply()
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_LEFT
	ev.pressed = true
	assert_eq(KeyBinds.move_dir(ev), Vector2.LEFT)
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_DPAD_DOWN
	pad.pressed = true
	assert_eq(KeyBinds.move_dir(pad), Vector2.DOWN)
	ev.physical_keycode = KEY_SPACE
	assert_eq(KeyBinds.move_dir(ev), Vector2.ZERO)

func test_echo_requires_allow_echo_flag():
	var k := KeyBinds.new()
	k.apply()
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_LEFT
	ev.pressed = true
	ev.echo = true
	assert_eq(KeyBinds.move_dir(ev, false), Vector2.ZERO)
	assert_eq(KeyBinds.move_dir(ev, true), Vector2.LEFT)
	ev.physical_keycode = KEY_X
	assert_false(KeyBinds.event_is(ev, "undo", false))
	assert_true(KeyBinds.event_is(ev, "undo", true))
