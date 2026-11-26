extends SceneTree
## ステージを解いて、最短の手数と目標ターン数の案を出す。
## godot --headless -s tools/solve.gd [-- 01 02 --write]
##   名前を付けるとそのステージだけ（手順も出す）。--write で best・par・solution を JSON に書く。
func _init():
	var only: Array = []
	var write := false
	for a in OS.get_cmdline_user_args():
		if a == "--write":
			write = true
		else:
			only.append(a)
	var dir := DirAccess.open("res://stages")
	var names := Array(dir.get_files()).filter(func(n): return n.ends_with(".json"))
	names.sort()
	for n in names:
		if not only.is_empty() and not only.any(func(o): return n.begins_with(o)):
			continue
		var path: String = "res://stages/" + n
		var s := StageData.load_file(path)
		var t0 := Time.get_ticks_msec()
		var r := PuzzleSolver.solve(s)
		var steps := PackedStringArray()
		for m in r["moves"]:
			steps.append(PuzzleSolver.encode(m[0], m[1]))
		var best: int = r["turns"]
		print("%s %s best=%d(now %d) par=%d(now %d) states=%d %dms" % [n, s.name, best, s.best,
			PuzzleSolver.par_for(best), s.par, r["states"], Time.get_ticks_msec() - t0])
		if not only.is_empty():
			print("  ", " ".join(steps))
		if write and best > 0:
			_write(path, best, PuzzleSolver.par_for(best), steps)
	quit()

## JSON の見た目（行ごとの地図）を崩さないように、数と手順の行だけ書き換える。
func _write(path: String, best: int, par: int, steps: PackedStringArray) -> void:
	var text := FileAccess.get_file_as_string(path)
	var re := RegEx.new()
	re.compile("\"par\": *\\d+")
	text = re.sub(text, "\"par\": %d" % par)
	re.compile("\"best\": *\\d+")
	text = re.sub(text, "\"best\": %d" % best)
	var quoted := PackedStringArray()
	for st in steps:
		quoted.append("\"%s\"" % st)
	var line := "\"solution\": [%s]" % ", ".join(quoted)
	re.compile("\"solution\": *\\[[^\\]]*\\]")
	if re.search(text):
		text = re.sub(text, line)
	else:
		re.compile("\"best\": *\\d+,")
		text = re.sub(text, "\"best\": %d,\n  %s," % [best, line])
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()
