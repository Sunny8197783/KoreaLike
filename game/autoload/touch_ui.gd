extends CanvasLayer
## 폰·태블릿 터치 조작(웹 빌드용, 데스크톱에서도 터치 화면이면 동작).
##  - 떠다니는 조이스틱: 판이 돌고 있을 때 화면 아무 데나 누른 채 끌면 걷는다(손가락을 뗀 자리에서 다시 시작).
##  - 쉼 버튼: 오른쪽 위 ‖ — 탭하면 'pause' 동작을 보낸다(run.gd 가 쉼 메뉴를 연다).
##  - touch_mode: 마지막 입력이 터치였는지. UI 안내 글은 pick(키보드 글, 터치 글)로 고른다.
## 메뉴 탭은 엔진의 '터치 → 마우스 흉내'(기본 켬)로 기존 마우스 처리에 그대로 들어간다.
## 자동 테스트(봇)에는 터치가 없으므로 결정성에 영향이 없다.

signal mode_changed(touch: bool)

const STICK_R: float = 26.0          # 손잡이가 움직이는 반지름(게임 px)
const STICK_DEAD: float = 0.14       # 반지름 비율 — 이 안쪽은 멈춤
const BTN_SIZE: float = 18.0         # 쉼 버튼 그림 크기
const BTN_HIT: Vector2 = Vector2(64, 52)   # 오른쪽 위 탭 영역(손가락 크기)

var touch_mode: bool = false
var stick: Vector2 = Vector2.ZERO    # 길이 ≤ 1, player.gd 가 읽는다

var _finger: int = -1
var _origin: Vector2 = Vector2.ZERO
var _btn_finger: int = -1
var _btn_down: bool = false
var _fade: float = 0.0               # 조이스틱 그림 투명도(뗀 뒤 잠깐 남김)
var _view: Control


func _ready() -> void:
	layer = 15     # HUD(10)·시련 HUD(12) 위, 레벨업·쉼 메뉴(20) 아래
	process_mode = Node.PROCESS_MODE_ALWAYS
	_view = Control.new()
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.draw.connect(_draw_view)
	add_child(_view)
	if OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("mobile"):
		_set_mode(true)
		# 폰은 화면이 작아 정수 배율의 검은 여백이 아깝다 — 화면을 꽉 채운다(데스크톱은 그대로 정수 배율)
		get_tree().root.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL


## 키보드 글과 터치 글 중 지금 입력에 맞는 것.
func pick(keyboard_text: String, touch_text: String) -> String:
	return touch_text if touch_mode else keyboard_text


func _set_mode(on: bool) -> void:
	if touch_mode == on:
		return
	touch_mode = on
	mode_changed.emit(on)


func _stick_allowed() -> bool:
	return Game.run_active and not Game.is_sim_paused() and not Game.autotest


func _btn_rect() -> Rect2:
	var vs: Vector2 = _view.size
	# 화면 밖 검은 테두리(정수 배율 여백)까지 넉넉히 받는다
	return Rect2(vs.x - BTN_HIT.x, -200.0, BTN_HIT.x + 200.0, BTN_HIT.y + 200.0)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_set_mode(true)
		var st: InputEventScreenTouch = event
		if st.pressed:
			if _stick_allowed() and _btn_rect().has_point(st.position):
				_btn_finger = st.index
				_btn_down = true
				get_viewport().set_input_as_handled()
			elif _stick_allowed() and _finger < 0:
				_finger = st.index
				_origin = st.position
				stick = Vector2.ZERO
		else:
			if st.index == _btn_finger:
				var hit: bool = _btn_down and _btn_rect().has_point(st.position)
				_btn_finger = -1
				_btn_down = false
				if hit and _stick_allowed():
					_send_pause()
				get_viewport().set_input_as_handled()
			elif st.index == _finger:
				_release_stick()
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event
		if sd.index == _finger:
			var d: Vector2 = sd.position - _origin
			var l: float = d.length()
			if l > STICK_R:
				_origin += d * ((l - STICK_R) / l)     # 멀리 끌면 받침이 따라온다
				d = sd.position - _origin
				l = STICK_R
			stick = Vector2.ZERO if l < STICK_R * STICK_DEAD else d / STICK_R
		elif sd.index == _btn_finger:
			_btn_down = _btn_rect().has_point(sd.position)
	elif (event is InputEventKey and (event as InputEventKey).pressed) or event is InputEventJoypadButton:
		_set_mode(false)


func _send_pause() -> void:
	var ev: InputEventAction = InputEventAction.new()
	ev.action = &"pause"
	ev.pressed = true
	Input.parse_input_event(ev)
	var up: InputEventAction = InputEventAction.new()
	up.action = &"pause"
	up.pressed = false
	Input.parse_input_event(up)


func _release_stick() -> void:
	_finger = -1
	stick = Vector2.ZERO


func _process(delta: float) -> void:
	if not _stick_allowed():
		if _finger >= 0:
			_release_stick()
		_btn_finger = -1
		_btn_down = false
	_fade = clampf(_fade + (delta * 8.0 if _finger >= 0 else -delta * 4.0), 0.0, 1.0)
	_view.queue_redraw()


func _draw_view() -> void:
	if not touch_mode or not _stick_allowed():
		return
	var ci: Control = _view
	# 쉼 버튼(‖) — 무당 금색·해원 흰색·적 탄 청색을 피해 먹 바탕 + 한지 테
	var vs: Vector2 = ci.size
	var b: Rect2 = Rect2(vs.x - BTN_SIZE - 8.0, 18.0, BTN_SIZE, BTN_SIZE)
	ci.draw_rect(b, Color(UiKit.MEOK, 0.85 if _btn_down else 0.55))
	ci.draw_rect(b, Color(UiKit.HANJI_2, 0.8), false, 1.0)
	ci.draw_rect(Rect2(b.position.x + 6, b.position.y + 5, 2, 8), Color(UiKit.HANJI, 0.9))
	ci.draw_rect(Rect2(b.position.x + 10, b.position.y + 5, 2, 8), Color(UiKit.HANJI, 0.9))
	if _fade <= 0.0:
		return
	# 조이스틱: 받침 고리 + 손잡이
	var o: Vector2 = _origin.round()
	var k: Vector2 = (_origin + stick * STICK_R).round()
	ci.draw_circle(o, STICK_R + 4.0, Color(UiKit.MEOK, 0.35 * _fade))
	ci.draw_arc(o, STICK_R + 4.0, 0.0, TAU, 40, Color(UiKit.HANJI_2, 0.45 * _fade), 1.0)
	ci.draw_circle(k, 9.0, Color(UiKit.HANJI_3, 0.55 * _fade))
	ci.draw_arc(k, 9.0, 0.0, TAU, 20, Color(UiKit.HANJI, 0.7 * _fade), 1.0)
