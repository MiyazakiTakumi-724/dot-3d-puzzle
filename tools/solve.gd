extends SceneTree
## ステージを全部解いて、最短の手数と目標ターン数の案を出す。
## godot --headless -s tools/solve.gd [-- 01]   （名前を付けるとそのステージだけ。手順も出す）
func _init():
	var only := ""
	for a in OS.get_cmdline_user_args():
		only = a
	var dir := DirAccess.open("res://stages")
	var names := Array(dir.get_files()).filter(func(n): return n.ends_with(".json"))
	names.sort()
	for n in names:
		if only != "" and not n.begins_with(only):
			continue
		var s := StageData.load_file("res://stages/" + n)
		var t0 := Time.get_ticks_msec()
		var r := PuzzleSolver.solve(s)
		var dirs := ["N", "E", "S", "W"]
		var steps := PackedStringArray()
		for m in r["moves"]:
			steps.append(("" if m[0] == "move" else m[0] + ":") + dirs[m[1]])
		print("%s %s best=%d par(now)=%d par(suggest)=%d states=%d %dms" % [n, s.name, r["turns"], s.par,
			PuzzleSolver.par_for(r["turns"]), r["states"], Time.get_ticks_msec() - t0])
		if only != "":
			print("  ", " ".join(steps))
	quit()
