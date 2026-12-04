extends SceneTree
## 候補のステージをまとめて解く（ステージ作りの道具）。
## godot --headless -s tools/stage_gen/batch_solve.gd -- <in.json> <out.json> [max_states]
## in.json はステージの dict の配列。out.json に [{"turns", "states", "shard", "noball"}] を書く。
## without は check_without（entities の番号の配列）を除いて解いた手数。
## noball は、はじめに鉄球を持たないで解いたときの手数（-1 なら鉄球が要る）。
func _init():
	var args := OS.get_cmdline_user_args()
	var src: Array = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var max_states := int(args[2]) if args.size() > 2 else 200000
	var out: Array = []
	for d in src:
		var s := StageData.from_dict(d)
		var r := PuzzleSolver.solve(s, max_states)
		var rec := {"turns": r["turns"], "states": r["states"], "moves": r["moves"].map(func(m): return PuzzleSolver.encode(m[0], m[1]))}
		if d.get("check_shard", false) and r["turns"] > 0:
			rec["shard"] = PuzzleSolver.solve(s, max_states, true)["turns"]
		if d.get("check_noball", false) and r["turns"] > 0:
			var d2: Dictionary = d.duplicate(true)
			d2["hero_ball"] = false
			rec["noball"] = PuzzleSolver.solve(StageData.from_dict(d2), max_states)["turns"]
		if d.has("check_without") and r["turns"] > 0:
			# この番号の entities を除いたときの手数（その敵・仕掛けがどれだけ効いているか）
			var d3: Dictionary = d.duplicate(true)
			var keep: Array = []
			for k in d3["entities"].size():
				if not (float(k) in d3["check_without"] or k in d3["check_without"]):
					keep.append(d3["entities"][k])
			d3["entities"] = keep
			rec["without"] = PuzzleSolver.solve(StageData.from_dict(d3), max_states)["turns"]
		out.append(rec)
	var f := FileAccess.open(args[1], FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()
	quit()
