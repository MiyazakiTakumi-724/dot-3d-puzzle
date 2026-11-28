extends GutTest

func test_window_is_the_biggest_whole_multiple_that_fits_with_the_title_bar():
	# 1920×1080 の画面（タスクバーを除くと 1920×1040）では、1920×1080 は入らないので 2倍
	assert_eq(WindowFit.size_for(Vector2i(1920, 1040)), Vector2i(1280, 720))
	assert_eq(WindowFit.size_for(Vector2i(2560, 1400)), Vector2i(1920, 1080))
	assert_eq(WindowFit.size_for(Vector2i(3840, 2100)), Vector2i(3200, 1800))

func test_small_screen_still_gets_at_least_one_times():
	assert_eq(WindowFit.size_for(Vector2i(1366, 728)), Vector2i(640, 360))
	assert_eq(WindowFit.size_for(Vector2i(600, 300)), Vector2i(640, 360))

func test_window_sits_in_the_middle_of_the_usable_area():
	var r := Rect2i(Vector2i(0, 0), Vector2i(1920, 1040))
	assert_eq(WindowFit.centered(r, Vector2i(1280, 720)), Vector2i(320, 160))
	var r2 := Rect2i(Vector2i(1920, 0), Vector2i(1920, 1040))
	assert_eq(WindowFit.centered(r2, Vector2i(1280, 720)), Vector2i(2240, 160))
