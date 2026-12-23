extends RefCounted
## model_sheet.gd が並べる模型。

const NO := Color(0, 0, 0, 0)

static func rows(set_name: String, only: String, opt: Dictionary) -> Array:
	var angles: Array = []
	for a in String(opt["angles"]).split(","):
		angles.append(float(a))
	var out: Array = []
	match set_name:
		"enemies":
			for id in ["slime", "archer", "boar", "wolf", "turtle", "shadow", "boss_boar", "boss_archer", "boss_wolf", "boss_turtle", "boss_shadow"]:
				if only != "" and not id in only.split(","):
					continue
				var kind: String = id.trim_prefix("boss_")
				var row: Array = []
				for pose in EnemyModels.ALL_POSES:
					var t := Time.get_ticks_usec()
					var m := PuzzleBoard.enemy_model(kind, kind != id, pose)
					if pose == "walk0":
						print("ms ", id, " ", (Time.get_ticks_usec() - t) / 1000.0)
					row.append([m, angles[0], 1.0, PuzzleBoard.OUTLINE])
				for a in angles.slice(1):
					row.append([PuzzleBoard.enemy_model(kind, kind != id), a, 1.0, PuzzleBoard.OUTLINE])
				out.append(row)
		"hero":
			for h in ["", "ball_1"]:
				var row: Array = []
				for pose in HeroModel.ANY_POSES + HeroModel.ITEMLESS_POSES:
					for a in angles:
						row.append([HeroModel.build(h, "", pose), a, 1.0, PuzzleBoard.OUTLINE])
				out.append(row)
		"props":
			var list := ["bonfire", "brazier", "chest", "bars", "plate", "lever", "crystal", "signboard", "pillar"]
			var row: Array = []
			for n in list:
				if only == "" or n in only.split(","):
					row.append([Callable(Props, n).call(), angles[0], 1.0, NO])
					if row.size() == int(opt["cols"]):
						out.append(row)
						row = []
			if not row.is_empty():
				out.append(row)
		"terrain":
			var list := [Terrain.tree_model(0), Terrain.tree_model(1), Terrain.pine_model(0), Terrain.deadtree_model(0), Terrain.bush_model(0), Terrain.rock_model(0), Terrain.rock_model(1), Terrain.rock_model(2), Terrain.tree_model(2), Terrain.wall_model(), Terrain.tallgrass_model(0), Terrain.stonewall_model(0), Terrain.stonewall_model(1), Terrain.stonewall_model(2), Terrain.column_model(0), Terrain.well_model(), Terrain.house_model(0, 0, 0), Terrain.house_model(1, 1, 0)]
			for i in range(0, list.size(), int(opt["cols"])):
				out.append(list.slice(i, i + int(opt["cols"])).map(func(m): return [m, angles[0], 1.0, NO, 2.0]))  # 地形は輪切りの間が倍
	return out
