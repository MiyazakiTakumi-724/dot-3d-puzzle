class_name PuzzleSolver
extends RefCounted
## ステージを幅優先で解いて、最短の手数と手順を返す（カメラは自由に回せるので、幻の橋はいつでも渡れるとみなす）。
## 目標ターン数はここで決めないので、par を外して（0にして）解く。

const ACTIONS := ["move", "drop", "ladder"]

## 返り値：{"turns": 最短の手数（解けなければ -1）, "moves": [[行動, 向き], ...], "states": 調べた局面の数}
static func solve(stage: StageData, max_states := 300000) -> Dictionary:
	var par := stage.par
	stage.par = 0
	var start := PuzzleState.create(stage)
	var seen := {start.key(): true}
	var frontier: Array = [[start, []]]
	var count := 0
	var answer := {"turns": -1, "moves": [], "states": 0}
	while not frontier.is_empty() and count < max_states:
		var next: Array = []
		for item in frontier:
			var s: PuzzleState = item[0]
			for a in ACTIONS:
				for d in 4:
					var t := s.clone()
					if not t.act(a, d, -1):
						continue
					count += 1
					if t.result == PuzzleState.Result.CLEARED:
						answer = {"turns": t.turn, "moves": item[1] + [[a, d]], "states": count}
						stage.par = par
						return answer
					if t.result != PuzzleState.Result.PLAYING:
						continue
					var k := t.key()
					if seen.has(k):
						continue
					seen[k] = true
					next.append([t, item[1] + [[a, d]]])
		frontier = next
	answer["states"] = count
	stage.par = par
	return answer

## 目標ターン数：最短 + 最短の25%（切り上げ）、少なくとも +2（docs/design.md 1章）。
static func par_for(best: int) -> int:
	return best + maxi(2, ceili(best * 0.25))
