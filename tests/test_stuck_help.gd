extends GutTest
## 詰まったときの助け（2026-11-29、桜井さんの原則 #211 クリアできないよりマシ）

func test_hint_after_two_fails():
	var h := StuckHelp.new()
	assert_false(h.ready())
	h.fail()
	assert_false(h.ready())
	h.fail()
	assert_true(h.ready())

## やられなくても、自分からやり直し続けたら出す
func test_hint_after_restarts():
	var h := StuckHelp.new()
	for i in StuckHelp.RESTARTS - 1:
		h.restart()
	assert_false(h.ready())
	h.restart()
	assert_true(h.ready())

## 同じ面で長く考えていても出す
func test_hint_after_time():
	var h := StuckHelp.new()
	h.tick(StuckHelp.SECONDS - 1.0)
	assert_false(h.ready())
	h.tick(1.0)
	assert_true(h.ready())

func test_reset_on_new_stage():
	var h := StuckHelp.new()
	h.fail()
	h.fail()
	h.reset()
	assert_false(h.ready())
