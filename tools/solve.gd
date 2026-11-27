extends SceneTree
## ステージを解いて、最短の手数と目標ターン数の案を出す。
## godot --headless -s tools/solve.gd [-- 01 02 --write]
##   名前を付けるとそのステージだけ（手順も出す）。--write で best・par・solution を JSON に書く。
##   記憶のかけらのあるステージは、かけらを拾ってクリアする最短の手順も出す（--write で shard_solution）。
##   --dir=hidden で stages/hidden（裏ステージ）を解く。
##   --max=N で調べる局面の数の上限を変える（はじめは300万。1局面でおよそ1KBの記憶を使う）。
##   --shard-only は、JSON にある最短（best）をそのまま使い、かけらの手順だけを解く（広い面で時間を分けるため）。
func _init():
	var only: Array = []
	var write := false
	var max_states := 3000000
	var shard_only := false
	var folder := "res://stages"
	for a in OS.get_cmdline_user_args():
		if a == "--write":
			write = true
		elif a.begins_with("--max="):
			max_states = int(a.trim_prefix("--max="))
		elif a == "--shard-only":
			shard_only = true
		elif a.begins_with("--dir="):
			folder = "res://stages/" + a.trim_prefix("--dir=")
		else:
			only.append(a)
	var dir := DirAccess.open(folder)
	var names := Array(dir.get_files()).filter(func(n): return n.ends_with(".json"))
	names.sort()
	for n in names:
		if not only.is_empty() and not only.any(func(o): return n.begins_with(o)):
			continue
		var path: String = folder + "/" + n
		var s := StageData.load_file(path)
		var t0 := Time.get_ticks_msec()
		var steps := PackedStringArray()
		var best: int = s.best
		if shard_only:
			steps = PackedStringArray(s.solution)
			print("%s %s best=%d（JSON のまま）" % [n, s.name, best])
		else:
			var r := PuzzleSolver.solve(s, max_states)
			for m in r["moves"]:
				steps.append(PuzzleSolver.encode(m[0], m[1]))
			best = r["turns"]
			print("%s %s best=%d(now %d) par=%d(now %d) states=%d %dms" % [n, s.name, best, s.best,
				PuzzleSolver.par_for(best), s.par, r["states"], Time.get_ticks_msec() - t0])
			if not only.is_empty():
				print("  ", " ".join(steps))
		var shard_best := 0
		if _has_shard(s):
			var rs := PuzzleSolver.solve(s, max_states, true)
			var ss := PackedStringArray()
			for m in rs["moves"]:
				ss.append(PuzzleSolver.encode(m[0], m[1]))
			shard_best = rs["turns"]
			var detour: int = shard_best - best
			var note := ""
			if shard_best <= 0:
				note = "  ← 取れない！"
			elif detour < 2:
				note = "  ← 寄り道が短すぎる"
			elif shard_best >= PuzzleSolver.par_for(best):
				note = "  （目標ターン数を %d に広げる）" % PuzzleSolver.par_for(best, shard_best)
			print("  かけら：%d ターン（寄り道 +%d）%s states=%d" % [shard_best, detour, note, rs["states"]])
			if not only.is_empty():
				print("  ", " ".join(ss))
			if write and shard_best > 0:
				_write_list(path, "shard_solution", ss)
		if write and best > 0:
			_write(path, best, PuzzleSolver.par_for(best, maxi(0, shard_best)), steps)
	quit()

static func _has_shard(s: StageData) -> bool:
	for e in s.entities:
		if e["type"] == "item" and e.get("kind", "") == "shard":
			return true
	return false

func _write_list(path: String, key: String, steps: PackedStringArray) -> void:
	var text := FileAccess.get_file_as_string(path)
	var quoted := PackedStringArray()
	for st in steps:
		quoted.append("\"%s\"" % st)
	var line := "\"%s\": [%s]" % [key, ", ".join(quoted)]
	var re := RegEx.new()
	re.compile("\"%s\": *\\[[^\\]]*\\]" % key)
	if re.search(text):
		text = re.sub(text, line)
	else:
		re.compile("\"solution\": *\\[[^\\]]*\\],")
		var m := re.search(text)
		text = text.substr(0, m.get_end()) + "\n  " + line + "," + text.substr(m.get_end())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()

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
