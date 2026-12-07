extends Node
## 그리기 호출(draw call) 출처 조사 — 디버그 빌드 전용(tests/ 는 내보내기 제외).
## --dc-probe=<런 초>: 그 시각부터 Run 아래 보이는 CanvasItem 을 하나씩 숨겨 보고, 숨겼을 때 줄어든 draw call 수를 출력한다.
## 숨김 → 3프레임 뒤 측정 → 다시 보임 → 3프레임 뒤 기준 측정. 적 수가 변해 ±잡음이 있다(여러 번 돌려 본다).

var _at: float = 0.0
var _items: Array[CanvasItem] = []
var _i: int = -1
var _phase: int = 0
var _wait: int = 0
var _base: int = 0
var _res: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_at = float(DebugTools.arg("dc-probe", "600"))


func _dc() -> int:
	return int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))


func _collect() -> void:
	var run: Node = get_tree().root.find_child("Run", true, false)
	if run == null:
		return
	var depth0: int = run.get_path().get_name_count()
	var q: Array[Node] = [run]
	while not q.is_empty():
		var n: Node = q.pop_front()
		for c: Node in n.get_children():
			if c is CanvasItem:
				if (c as CanvasItem).is_visible_in_tree():
					_items.append(c)
				if c.get_path().get_name_count() - depth0 < 4:
					q.append(c)
			elif c is CanvasLayer or c.get_child_count() > 0:
				q.append(c)
	print("[dc_probe] items=%d" % _items.size())


func _process(_d: float) -> void:
	if _i < 0:
		if Game.run_active and Game.time_sec() >= _at:
			_collect()
			_i = 0
			_phase = 0
			_wait = 3
		return
	if _i >= _items.size():
		return
	_wait -= 1
	if _wait > 0:
		return
	var it: CanvasItem = _items[_i]
	if not is_instance_valid(it):
		_i += 1
		_wait = 1
		return
	if _phase == 0:
		_base = _dc()
		it.visible = false
		_phase = 1
		_wait = 3
	else:
		var d: int = _base - _dc()
		it.visible = true
		var sc: Script = it.get_script() as Script
		_res.append([d, String(it.get_path()).replace("/root/Main/", ""), sc.resource_path.get_file() if sc else it.get_class()])
		_phase = 0
		_i += 1
		_wait = 3
		if _i >= _items.size():
			_res.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
			for r: Array in _res:
				if int(r[0]) >= 3:
					print("[dc_probe] %4d  %s  (%s)" % [r[0], r[1], r[2]])
			print("[dc_probe] done base=%d" % _base)
			Game.quit_game(0)
