extends Control
## 콜드 오픈 캡처(재설계 M5 N). 소유: N. 디버그 전용(tests/ 는 내보내기에서 빠짐).
## 창 실행이어야 화면이 그려진다 — autoload/bg_window.gd 가 창을 화면 밖·무포커스·무음으로 둔다(사용자 인자 필수).
## 실행(눈으로 보지 않음):
##   godot --path game --audio-driver Dummy --fixed-fps 60 --disable-vsync res://tests/cold_open_preview.tscn -- \
##     --profile=<고유> --out=<절대 폴더> [--step=0.5] [--scale=3] [--cold-open-skip-at=<초>] [--reduce] [--noflash] [--noshake]
## 결과: <out>/co_<t×100>.png(640×360 ×scale 최근접), 로그 [co_preview] shot t=… / [cold_open] … / [co_preview] done.
## --title(+ --autotest 로 첫 실행 권유 창 끔): 타이틀을 띄워 '길잡이' 하위 메뉴를 찍고(title_guide.png) '이야기 다시 보기'를 눌러
##   콜드 오픈을 같은 간격으로 찍은 뒤 첫 인트로 카드(title_card1.png)까지 찍는다. --cards=N: 카드 N 장까지(title_cardN.png, 넘김 = Enter).
## --perf(재설계 M5 통합 최악 FPS): 장을 찍지 않고 콜드 오픈 동안 프레임 시간(실시간 틱 차)을 모아 한 줄로 낸다:
##   [co_preview] perf n=… avg=… p95=… p99=… max=… over16=… over33=… (첫 10프레임 = 세계 만들기 데우기는 뺀다)
## --input-test(재설계 M5 반복 2 S): 장을 찍지 않고 길게 눌러 건너뛰기의 셈(_consume)을 검사한다(헤드리스 가능):
##   [co_preview] input ok=<맞음>/<모두> — Ctrl 을 누른 채 뗀 키가 남지 않는가 · F 키·조합은 통과 · L2/R2 방아쇠 누름·뗌 · 스틱은 안 셈.

const PROLOGUE := preload("res://run/prologue_director.gd")

var _co: Control
var _out: String = ""
var _step: float = 0.5
var _scale: int = 3
var _next: float = 0.0
var _to: float = 99.0
var _busy: bool = false
var _end_t: float = -1.0
var _n: int = 0
var _title: Control = null
var _card_t: float = -1.0
var _cards: int = 1
var _card_n: int = 0
var _perf: bool = false
var _pf_last: int = 0
var _pf: PackedFloat32Array = PackedFloat32Array()
var _pf_skip: int = 10


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var a: Dictionary = DebugTools.args
	_out = String(a.get("out", ProjectSettings.globalize_path("res://captures/m5_cold_open")))
	_step = maxf(0.05, float(a.get("step", "0.5")))
	_next = float(a.get("from", "0.0"))         # --from=<초>: 이 시각부터 찍기(--to 까지)
	_to = float(a.get("to", "99.0"))
	_scale = clampi(int(a.get("scale", "3")), 1, 4)
	_cards = maxi(1, int(a.get("cards", "1")))
	_perf = a.has("perf")
	# --win=1920x1080: 화면 밖 자동 창(BgWindow)일 때만 창 크기를 바꾼다(vis_probe --vis-win 과 같은 방법 — 위치 그대로, 포커스 없음)
	var vw: PackedStringArray = String(a.get("win", "")).split("x", false)
	if vw.size() == 2 and DisplayServer.get_name() != "headless" and BgWindow.is_auto():
		var wpos: Vector2i = DisplayServer.window_get_position()
		DisplayServer.window_set_size(Vector2i(int(vw[0]), int(vw[1])))
		DisplayServer.window_set_position(wpos)
		print("[co_preview] window size=%s pos=%s" % [str(DisplayServer.window_get_size()), str(DisplayServer.window_get_position())])
	if a.has("reduce"):
		Juice.reduce_motion = true
	if a.has("noflash"):
		Juice.flash_enabled = false
	if a.has("noshake"):
		Juice.shake_scale = 0.0
	if a.has("input-test"):
		_input_test.call_deferred()
		return
	DirAccess.make_dir_recursive_absolute(_out)
	if a.has("title"):
		_start_title.call_deferred()
		return
	_co = PROLOGUE.make_cold_open()
	add_child(_co)
	_co.connect("finished", _on_done)
	_co.call(&"open", &"replay", false)
	print("[co_preview] out=%s step=%.2f scale=%d size=%s" % [_out, _step, _scale, str(get_viewport().get_visible_rect().size)])


func _start_title() -> void:
	Game.state = Game.State.TITLE
	_title = (load("res://ui/title.tscn") as PackedScene).instantiate() as Control
	add_child(_title)
	_title.call(&"_set_mode", 2)
	_title.set(&"_mode_t", 5.0)
	for i in 30:
		await get_tree().process_frame
	await _save("title_guide.png")
	_title.call(&"_activate_guide", 0)
	_co = _title.get(&"_cold") as Control
	_co.connect("finished", _on_done)


func _save(nm: String) -> void:
	_busy = true
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.resize(img.get_width() * _scale, img.get_height() * _scale, Image.INTERPOLATE_NEAREST)
	img.save_png(_out.path_join(nm))
	print("[co_preview] saved %s" % nm)
	_busy = false


func _process(delta: float) -> void:
	if _busy or _co == null:
		return
	if _title != null and _end_t >= 0.0:
		_card_t += delta
		if _card_t >= 1.6:
			_card_n += 1
			_card_t = 0.0
			await _save("title_card%d.png" % _card_n)
			if _card_n >= _cards:
				_end_t = -2.0
				Game.quit_game(0)
			else:
				_press_enter()
		return
	var t: float = float(_co.get(&"_t"))
	if _perf:
		var now_us: int = Time.get_ticks_usec()
		if _pf_last > 0 and _end_t < 0.0:
			if _pf_skip > 0:
				_pf_skip -= 1
			else:
				_pf.append(float(now_us - _pf_last) * 0.001)
		_pf_last = now_us
		if _end_t < 0.0:
			return
	if _end_t >= 0.0:
		if Time.get_ticks_msec() / 1000.0 - _end_t > 0.4 and _n >= 0:
			print("[co_preview] done shots=%d" % _n)
			_n = -1
			Game.quit_game(0)
		return
	if t + 0.0001 >= _next and t <= _to + 0.0001:
		_next += _step
		_shot(t)


func _shot(t: float) -> void:
	_busy = true
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var raw: Vector2i = img.get_size()
	img.resize(raw.x * _scale, raw.y * _scale, Image.INTERPOLATE_NEAREST)
	var nm: String = "co_%03d.png" % int(roundf(t * 100.0))
	img.save_png(_out.path_join(nm))
	_n += 1
	var dr: Node = _co.get(&"_dragon") as Node
	var hw: Vector2 = dr.call(&"head_world") as Vector2 if dr != null else Vector2.INF
	var mw: Vector2 = dr.call(&"mouth_world") as Vector2 if dr != null else Vector2.INF
	var cam: Camera2D = _co.get(&"_cam") as Camera2D
	print("[co_preview] shot t=%.2f raw=%dx%d file=%s head=%s mouth=%s soul=%s cam=%s" % [t, raw.x, raw.y, nm, str(hw), str(mw),
		str(_co.get(&"_soul_pos")), str(cam.position if cam != null else Vector2.ZERO)])
	_busy = false


func _press_enter() -> void:
	for down: bool in [true, false]:
		var e: InputEventKey = InputEventKey.new()
		e.keycode = KEY_ENTER
		e.physical_keycode = KEY_ENTER
		e.pressed = down
		Input.parse_input_event(e)


func _perf_line() -> void:
	var s: PackedFloat32Array = _pf.duplicate()
	s.sort()
	var n: int = s.size()
	if n == 0:
		print("[co_preview] perf n=0")
		return
	var sum: float = 0.0
	var o16: int = 0
	var o33: int = 0
	for v: float in s:
		sum += v
		if v > 16.7:
			o16 += 1
		if v > 33.3:
			o33 += 1
	print("[co_preview] perf n=%d avg=%.2f p95=%.2f p99=%.2f max=%.2f over16=%d over33=%d size=%s" % [n, sum / float(n),
		s[mini(n - 1, int(float(n) * 0.95))], s[mini(n - 1, int(float(n) * 0.99))], s[n - 1], o16, o33,
		str(get_viewport().get_visible_rect().size)])


func _on_done(skipped: bool) -> void:
	if _end_t >= 0.0:
		return
	if _perf:
		_perf_line()
	print("[co_preview] finished skipped=%s" % str(skipped))
	_end_t = Time.get_ticks_msec() / 1000.0
	_card_t = 0.0


# ─── 입력 셈 검사 ────────────────────────────────────────────────────────

static func _key(kc: Key, down: bool, ctrl: bool = false) -> InputEventKey:
	var e: InputEventKey = InputEventKey.new()
	e.keycode = kc
	e.physical_keycode = kc
	e.pressed = down
	e.ctrl_pressed = ctrl
	return e


static func _axis(ax: JoyAxis, v: float) -> InputEventJoypadMotion:
	var e: InputEventJoypadMotion = InputEventJoypadMotion.new()
	e.axis = ax
	e.axis_value = v
	return e


func _input_test() -> void:
	var co: Control = PROLOGUE.make_cold_open()
	add_child(co)
	var held: Dictionary = co.get(&"_held")
	# [입력, 막아야 하나, 그 뒤 눌린 수]
	var steps: Array = [
		[_key(KEY_A, true), true, 1],
		[_key(KEY_CTRL, true, true), false, 1],
		[_key(KEY_A, false, true), false, 0],              # Ctrl 을 누른 채 뗌 → 남지 않는다(예전엔 1)
		[_key(KEY_S, true, true), false, 0],               # 조합은 세지 않는다
		[_key(KEY_F5, true), false, 0],
		[_axis(JOY_AXIS_TRIGGER_RIGHT, 0.4), true, 0],
		[_axis(JOY_AXIS_TRIGGER_RIGHT, 0.9), true, 1],     # R2 누름
		[_axis(JOY_AXIS_TRIGGER_RIGHT, 0.4), true, 1],     # 살짝 풀림 = 아직 누름
		[_axis(JOY_AXIS_TRIGGER_LEFT, 0.8), true, 2],
		[_axis(JOY_AXIS_TRIGGER_RIGHT, 0.1), true, 1],
		[_axis(JOY_AXIS_TRIGGER_LEFT, 0.0), true, 0],
		[_axis(JOY_AXIS_LEFT_X, 1.0), true, 0],            # 스틱은 막기만
	]
	var ok: int = 0
	for i in steps.size():
		var r: bool = bool(co.call(&"_consume", steps[i][0]))
		if r == bool(steps[i][1]) and held.size() == int(steps[i][2]):
			ok += 1
		else:
			print("[co_preview] input FAIL step=%d blocked=%s held=%d" % [i, str(r), held.size()])
	print("[co_preview] input ok=%d/%d" % [ok, steps.size()])
	Game.quit_game(0)
