class_name SolverJob
extends RefCounted
## PuzzleSolver を別のスレッドで動かす（2026-12-24）。作った面をためしたあとの最短の計算で、数秒画面が止まっていたため。
## start のあと毎フレーム poll を呼び、終わっていれば結果が返る。やめるときは cancel。

var _thread: Thread
var _stop := {"stop": false}

func start(stage: StageData, max_states: int) -> void:
	cancel()
	_stop = {"stop": false}
	_thread = Thread.new()
	_thread.start(PuzzleSolver.solve.bind(stage, max_states, false, _stop))

func running() -> bool:
	return _thread != null

## 終わっていれば結果（PuzzleSolver.solve の返り値）、まだなら {}。
func poll() -> Dictionary:
	if _thread == null or _thread.is_alive():
		return {}
	var r: Dictionary = _thread.wait_to_finish()
	_thread = null
	return r

func cancel() -> void:
	if _thread == null:
		return
	_stop["stop"] = true
	_thread.wait_to_finish()
	_thread = null
