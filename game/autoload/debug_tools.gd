extends Node
## DebugTools — 디버그 키 + 명령행 인자. 소유: core(리드).
##   F1  시간 ×10 토글(프레임당 10틱)      F2  즉시 레벨업
##   F3  무적 토글                          F4  적 200 즉시 스폰(성능 확인)
##   F5  시련 즉시 시작                     F6  풀릴 기색 강제(화면 안 적 전부)
##   F9  성능 덤프(콘솔)
## 명령행(엔진 인자 뒤 또는 `--` 뒤 모두 인식):
##   --autotest            타이틀 건너뛰고 런 시작, 봇 이동·점지 자동 선택
##   --char=<char_id>      캐릭터 지정 (기본 char_mansin)
##   --seed=<int>          RNG 시드 고정
##   --start-sec=<sec>     런 시작 시각 건너뛰기(스폰 디렉터 테스트)
##   --speed=<n>           시뮬레이션 배속
##   --quit-at=<sec>       런 시각 sec 에 종료(봇 테스트용, 게임 시각 기준)
##   --perf-log            (릴리스 포함) 2초마다 [perf] 한 줄: fps·프레임 CPU·시뮬/렌더 단계별 ms(웹 성능 비교용)
##   --perf-spike-ms=<ms>  (--perf-log 와) 1배속에서 이보다 긴 프레임은 [spike] 줄(늘어난 구간 6개, 기본 45)
##   --speed-until=<sec>   --speed 배속을 런 시각 sec 까지만(그 뒤 1배속 — 성능 측정 장면까지 빨리 감기)
##   --autotest-die=<sec>|settle  그 시각(또는 보스 해결 뒤 정산 단계)에 봇 부활을 끄고 정기 0 → 사망/굿판 거둠 경로 시험
##   --bot-pick=greedy|random|pair  봇 점지 정책(pair: 짝 패시브 > 빈 칸 새 무구 > 진화 짝 패시브 > 강화)
##   --result-hold=<sec> / --autotest-lobby  정산 화면 유지 시간 / 정산 뒤 신당 로비 거치기
##   --vis-stats --vis-at=<초,초..> --vis-out=<절대경로>  가시성 기준 캡처(tests/vis_probe.gd 머리말)
##   (릴리스 포함) Alt+Enter·F11 전체 화면 토글 = Game._input

var args: Dictionary = {}
var perf_on: bool = false
var _perf: Dictionary = {}          # 구간 이름 → 누적 µs
var _perf_frames: int = 0
var _perf_proc_s: float = 0.0
var _perf_phys_s: float = 0.0
var _perf_t0: int = 0
var _perf_fstart: int = 0
var _perf_pre: int = 0
var _perf_post: int = 0
var _perf_ph: int = 0
var _perf_last_us: int = 0
var _perf_spike_us: int = 45000      # --perf-spike-ms (기본 45ms)
var _perf_fmax_us: int = 0         # 창(2초) 안 가장 긴 프레임 간격 — 끊김(히치) 확인


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var all: PackedStringArray = OS.get_cmdline_args() + OS.get_cmdline_user_args()
	for a in all:
		if not a.begins_with("--"):
			continue
		var s: String = a.substr(2)
		var eq: int = s.find("=")
		if eq >= 0:
			args[s.substr(0, eq)] = s.substr(eq + 1)
		else:
			args[s] = "true"
	Game.autotest = args.has("autotest")
	perf_on = args.has("perf-log")
	_perf_spike_us = int(float(args.get("perf-spike-ms", "45")) * 1000.0)   # [spike] 줄 문턱(재설계 M4 반복 2: 포효 프레임 찾기에 15ms 로 낮춤)
	if perf_on:
		process_priority = -1000     # 프레임의 _process 중 가장 먼저 → 그리기 직전까지 = 처리+그리기 준비
		RenderingServer.frame_pre_draw.connect(func() -> void:
			_perf_pre = Time.get_ticks_usec()
			perf_mark(&"")
			_perf_draw_tick(&"")
			_dr_open = false
			if _perf_fstart > 0:
				perf_add(&"f_process", _perf_pre - _perf_fstart))
		RenderingServer.frame_post_draw.connect(func() -> void:
			_perf_post = Time.get_ticks_usec()
			if _perf_pre > 0:
				perf_add(&"f_render", _perf_post - _perf_pre))
		process_physics_priority = -1000
	_perf_t0 = Time.get_ticks_msec()
	if args.has("seed"):
		Rng.reseed(int(args["seed"]))
	if args.has("quit-at"):
		Game.autotest_quit_sec = float(args["quit-at"])
	if Game.autotest:
		print("[DebugTools] autotest on, args=", args)
	# --vis-stats: 가시성 기준 캡처(tests/vis_probe.gd, 디버그 빌드 전용 — 내보내기에서 tests/ 제외)
	if args.has("vis-stats") and OS.is_debug_build() and ResourceLoader.exists("res://tests/vis_probe.gd"):
		add_child.call_deferred((load("res://tests/vis_probe.gd") as GDScript).new())
	# --dc-probe=<초>: draw call 출처 조사(tests/dc_probe.gd, 디버그 빌드 전용)
	if args.has("dc-probe") and OS.is_debug_build() and ResourceLoader.exists("res://tests/dc_probe.gd"):
		add_child.call_deferred((load("res://tests/dc_probe.gd") as GDScript).new())


## --perf-log: 구간 시간 누적(호출 쪽이 perf_on 일 때만 부른다)
func perf_add(k: StringName, usec: int) -> void:
	_perf[k] = int(_perf.get(k, 0)) + usec


func _process(_delta: float) -> void:
	if not perf_on:
		return
	_perf_fstart = Time.get_ticks_usec()
	if _perf_last_us > 0:
		var fint: int = _perf_fstart - _perf_last_us
		_perf_fmax_us = maxi(_perf_fmax_us, fint)
		if fint > _perf_spike_us and Game.sim_speed == 1:
			_perf_spike(fint)
	_perf_last_us = _perf_fstart
	_perf_snap = _perf.duplicate()
	if _perf_ph > 0:
		perf_add(&"f_physics_all", _perf_fstart - _perf_ph)
		_perf_ph = 0
	elif _perf_post > 0:
		perf_add(&"f_gap_before_proc", _perf_fstart - _perf_post)
	perf_mark(&"AL_first")
	_perf_frames += 1
	_perf_proc_s += Performance.get_monitor(Performance.TIME_PROCESS)
	_perf_phys_s += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	var now: int = Time.get_ticks_msec()
	if now - _perf_t0 < 2000:
		return
	var f: float = float(maxi(_perf_frames, 1))
	var n: int = int(Game.enemies.get("active_count")) if Game.enemies != null else 0
	var parts: PackedStringArray = PackedStringArray()
	var keys: Array = _perf.keys()
	keys.sort()
	for k: Variant in keys:
		parts.append("%s=%.2f" % [String(k), float(_perf[k]) / 1000.0 / f])
	print("[perf] t=%s fps=%.1f fmax_ms=%.1f frame_ms=%.2f proc_ms=%.2f phys_ms=%.2f enemies=%d dc=%d speed=%d | %s" % [
		K.fmt_time(Game.time_sec()), f * 1000.0 / float(now - _perf_t0), float(_perf_fmax_us) / 1000.0, float(now - _perf_t0) / f,
		_perf_proc_s * 1000.0 / f, _perf_phys_s * 1000.0 / f, n,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Game.sim_speed, " ".join(parts)])
	_perf.clear()
	_perf_frames = 0
	_perf_proc_s = 0.0
	_perf_phys_s = 0.0
	_perf_fmax_us = 0
	_perf_t0 = now


var _perf_snap: Dictionary = {}


## 45ms 넘는 프레임: 직전 프레임 동안 가장 많이 늘어난 구간 6개(끊김 원인 찾기)
func _perf_spike(fint: int) -> void:
	var rows: Array = []
	for k: Variant in _perf:
		var dv: int = int(_perf[k]) - int(_perf_snap.get(k, 0))
		if dv > 1500 and not String(k).begins_with("f_") and String(k) != "n_plays":
			rows.append([dv, String(k)])
	rows.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	var parts: PackedStringArray = PackedStringArray()
	for r: Array in rows.slice(0, 6):
		parts.append("%s=%.1f" % [r[1], float(r[0]) / 1000.0])
	print("[spike] t=%s ms=%.1f | %s" % [K.fmt_time(Game.time_sec()), float(fint) / 1000.0, " ".join(parts)])


## --perf-log: 노드 묶음별 _process 시간. 각 자식 앞에 표지 노드를 끼워, 표지 사이 시간 = 그 묶음의 처리 시간.
var _mk_last: int = 0
var _mk_name: StringName = &""


func perf_mark(name: StringName) -> void:
	var now: int = Time.get_ticks_usec()
	if _mk_name != &"" and _mk_last > 0:
		perf_add(StringName("p_" + String(_mk_name)), now - _mk_last)
	_mk_last = now
	_mk_name = name


func perf_install_marks(root: Node) -> void:
	if not perf_on:
		return
	var tr: Window = get_tree().root
	for al: Node in tr.get_children():
		if al == self or al is _PerfMark:
			continue
		var am: _PerfMark = _PerfMark.new()
		am.label = StringName("AL/" + String(al.name))
		tr.add_child(am)
		tr.move_child(am, al.get_index())
	var groups: Array[Node] = [root]
	for n: Node in root.get_children():
		if n.get_child_count() > 0 and (n.name == &"World" or n.name == &"Systems"):
			groups.append(n)
	for g: Node in groups:
		var kids: Array[Node] = g.get_children()
		for k: Node in kids:
			var m: _PerfMark = _PerfMark.new()
			m.label = StringName(String(g.name) + "/" + String(k.name))
			g.add_child(m)
			g.move_child(m, k.get_index())
		var tail: _PerfMark = _PerfMark.new()
		tail.label = StringName(String(g.name) + "/_after")
		g.add_child(tail)
	# 맨 끝(뒤에 붙는 런타임 노드 다음): 이후 ~ 그리기 직전 = 지연 호출·_draw
	# _draw 별: 각 CanvasItem 의 draw 신호(= 그 _draw 직전) 사이 시간을 앞 항목 스크립트에 돌린다
	# (재설계 M4 통합, m4_requests_P2.txt 1c) 실행 루트만이 아니라 트리 전체(autoload·CanvasLayer HUD 포함)
	for n: Node in get_tree().root.find_children("*", "CanvasItem", true, false):
		_perf_hook_draw(n)
	get_tree().node_added.connect(_perf_hook_draw)
	var endm: _PerfMark = _PerfMark.new()
	endm.label = &"zz_deferred_draw"
	endm.process_priority = 1000
	root.add_child(endm)


var _dr_last: int = 0
var _dr_key: StringName = &""
var _dr_open: bool = false     # 지연 그리기 창(zz_deferred_draw 표시 → frame_pre_draw) 안일 때만 d_<키> 에 붙인다(M4 통합, P2 요청 1b)


func _perf_hook_draw(n: Node) -> void:
	if not (n is CanvasItem) or n.has_meta(&"_perf_dr"):
		return
	n.set_meta(&"_perf_dr", true)
	# (M4 통합, P2 요청 1) 키: 스크립트 이름, 스크립트 없는 노드는 '가장 가까운 스크립트 조상(4단계)/노드 이름'. c<키> = 프레임당 그리기 수(×1000).
	var sc: Script = n.get_script() as Script
	var key: StringName
	if sc != null:
		key = StringName("d_" + sc.resource_path.get_file().get_basename())
	else:
		var par: Node = n.get_parent()
		var hop: int = 0
		while par != null and par.get_script() == null and hop < 4:
			par = par.get_parent()
			hop += 1
		var ps: Script = (par.get_script() as Script) if par != null else null
		var pn: String = ps.resource_path.get_file().get_basename() if ps != null else "?"
		var nm: String = String(n.name)
		if nm.begins_with("@"):
			nm = n.get_class()
		key = StringName("d_" + pn + "/" + nm)
	var ck: StringName = StringName("c" + String(key))
	# 훅이 맨 앞: 이미 draw 에 걸린 처리기(예: WeaponManager 가 하위 노드에 건 draw.connect)를 떼었다가 훅 뒤에 다시 건다(1a)
	var conns: Array = n.get_signal_connection_list(&"draw")
	for c: Dictionary in conns:
		n.disconnect(&"draw", c["callable"])
	(n as CanvasItem).draw.connect(func() -> void:
		_perf_draw_tick(key)
		if _dr_open:
			_perf[ck] = int(_perf.get(ck, 0)) + 1000)
	for c2: Dictionary in conns:
		n.connect(&"draw", c2["callable"], c2["flags"])


func _perf_draw_tick(key: StringName) -> void:
	var now: int = Time.get_ticks_usec()
	if not _dr_open:
		# 지연 그리기 창 밖(물리 단계 뒤 flush 등)의 그리기는 붙이지 않는다 — _process 시간 전체가 한 키로 새던 문제(1b)
		_dr_key = &""
		_dr_last = 0
		return
	if _dr_key != &"" and _dr_last > 0:
		perf_add(_dr_key, now - _dr_last)
	_dr_key = key
	_dr_last = now


class _PerfMark extends Node:
	var label: StringName = &""
	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
	func _process(_d: float) -> void:
		DebugTools.perf_mark(label)
		if label == &"zz_deferred_draw":
			DebugTools._dr_open = true
			DebugTools._dr_key = &""
			DebugTools._dr_last = Time.get_ticks_usec()


func _physics_process(_d: float) -> void:
	if not perf_on or _perf_ph > 0:
		return
	_perf_ph = Time.get_ticks_usec()
	if _perf_post > 0:
		perf_add(&"f_gap_before_phys", _perf_ph - _perf_post)


func arg(name: String, default: String = "") -> String:
	return String(args.get(name, default))


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if not OS.is_debug_build():
		return
	var k: Key = (event as InputEventKey).keycode
	match k:
		KEY_F1:
			Game.set_sim_speed(10 if Game.sim_speed == 1 else 1)
		KEY_F2:
			if Game.run_active:
				Game.add_xp(maxf(0.0, Game.xp_next - Game.xp))
		KEY_F3:
			Game.debug_invuln = not Game.debug_invuln
			Events.debug_toggled.emit(&"invuln", Game.debug_invuln)
		KEY_F4:
			if Game.enemies != null and Game.enemies.has_method("debug_spawn_ring"):
				Game.enemies.call("debug_spawn_ring", 200)
		KEY_F5:
			Events.debug_trial_now.emit()
		KEY_F6:
			if Game.enemies != null and Game.enemies.has_method("debug_force_pullil"):
				Game.enemies.call("debug_force_pullil")
		KEY_F9:
			_dump_perf()
		_:
			return
	get_viewport().set_input_as_handled()


func _dump_perf() -> void:
	var n: int = int(Game.enemies.get("active_count")) if Game.enemies != null else 0
	print("[perf] fps=%d enemies=%d draw_calls=%d obj=%d t=%s" % [
		Engine.get_frames_per_second(), n,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.OBJECT_COUNT), K.fmt_time(Game.time_sec())])
