class_name GameCamera
extends Camera2D
## 런 카메라: 데드존·룩어헤드·평활(combat_core.camera) + Juice 흔들림. 소유: vfx (카메라 연출), 기본 추종은 core.
## 반올림 일원화(GAME_FEEL 2.6): 렌더 단계 R3 에서 run.gd 가 render() 를 부른다(자체 _process 없음).
##   P_f = 플레이어 보간 발 좌표 + (0, −cam_lift)      (카메라 대상점)
##   P_r = K.rndv(P_f)                                 (플레이어 스프라이트가 그려지는 정수 기준과 같다)
##   C   = 데드존·룩어헤드·지수 추종(float). 추종이 멈춘 프레임에는 C 를 정수에 고정
##   cam = P_r + K.rndv(C − P_f) + shake_int           → 정상 추종에서 주인공 화면 좌표가 고정(역전 0)

var target: Node2D = null
var _deadzone: float = 0.25 * 32.0
var _lookahead: float = 1.0 * 32.0
var _look_rate: float = 4.0
var _follow_rate: float = 10.0
var _max_offset: float = 1.6 * 32.0
var _look: Vector2 = Vector2.ZERO
var _pos: Vector2 = Vector2.ZERO
var _off_i: Vector2 = Vector2.ZERO          # round(C − P_f) 정수(경계 히스테리시스 0.15px — 추종 수렴 중 1px 깜빡임 방지)
const OFF_HYS: float = 0.15
## 렌더 전용 끌림(재설계 M4): 흑룡 연출(등장 포효·전환·처치)이 화면을 끈다. focus_w 0 = 끔(평소 추종 그대로).
##   목표 끌림 = clamp((focus_pt − P_f) × focus_k, ±상한) × focus_w
##   상한 = 화면 반폭·반높이 − focus_margin(px, 화면 크기에서 나온다 — 고정 u 아님). focus_cap(px)을 주면 그것과 작은 쪽.
##   끌림은 추종 목표에 섞지 않고 정수 오프셋에 더하는 따로 평활한 값(_fbias, 속도 focus_rate 1/s)이다 — 끌림을 크게 바꿔도
##   최대 오프셋(_max_offset) 고정에 걸려 한 프레임에 튀지 않는다. 끌림이 있는 동안 (카메라 − P_f)를 ±(반화면 − focus_margin)
##   안으로 잘라 추종 지연·룩어헤드가 있어도 무당이 화면 가장자리에서 focus_margin px 안쪽에 남는다.
## 시뮬은 카메라를 읽지 않는다(컬링·소리 위치만) → 결정론 그대로.
var focus_pt: Vector2 = Vector2.ZERO
var focus_w: float = 0.0
var focus_k: float = FOCUS_K
var focus_cap: Vector2 = Vector2.ZERO       # px, ZERO = 화면에서 나온 상한만
var focus_margin: float = FOCUS_MARGIN_PX
var focus_rate: float = FOCUS_RATE
var _fbias: Vector2 = Vector2.ZERO          # 지금 끌림(평활, px)
var _fhold: float = 0.0                     # 끌림 중 추종 지연·룩어헤드를 거두는 비율(평활 0..1, M4 반복 2 D) —
                                            # 1 이면 카메라 가운데 = P_f + 끌림(연출이 구한 틀 가운데 그대로), 0 이면 평소 추종 그대로
## 렌더 전용 싸움 틀(재설계 M4 반복 2 리뷰 수정, 심사 1·3): 흑룡 머리가 위 HUD(보스 막대·시계·무기 칸) 밑에 들면 연출이 목표 px 를
## frame_bias 에 쓴다(ZERO = 끔). 끌림(focus_*)과 달리 추종 지연·룩어헤드를 거두지 않고, 느리게(FRAME_RATE 1/s) 따로 평활해 오프셋에 더한다.
var frame_bias: Vector2 = Vector2.ZERO
var _xbias: Vector2 = Vector2.ZERO
const FRAME_RATE: float = 3.0
const FOCUS_K: float = 0.6
const FOCUS_MARGIN_PX: float = 60.0         # 무당(대상점)이 화면 가장자리에서 떨어질 최소 px(640×360 내부 px)
const FOCUS_RATE: float = 12.0              # 끌림 평활 1/s — 0.25초에 95%


func _ready() -> void:
	_deadzone = Data.num("combat_core", "camera.deadzone_u", 0.25) * K.UNIT_PX
	_lookahead = Data.num("combat_core", "camera.lookahead_u", 1.0) * K.UNIT_PX
	_look_rate = Data.num("combat_core", "camera.lookahead_rate", 4.0)
	_follow_rate = Data.num("combat_core", "camera.follow_rate", 10.0)
	_max_offset = Data.num("combat_core", "camera.max_offset_u", 1.6) * K.UNIT_PX
	process_callback = Camera2D.CAMERA2D_PROCESS_IDLE
	position_smoothing_enabled = false
	set_process(false)
	make_current()


## 플레이어 보간 대상점(P_f). 플레이어가 아니면 노드 위치.
func _target_point() -> Vector2:
	var p: Player = target as Player
	if p != null:
		return p.interp_pos + Vector2(0.0, -float(p.cam_lift))
	return target.global_position


## R3. alpha 는 보간 비율(플레이어가 이미 R2 에서 interp_pos 를 계산), delta 는 실시간(추종 평활).
func render(_alpha: float, delta: float) -> void:
	if target == null:
		return
	var pf: Vector2 = _target_point()
	var p: Player = target as Player
	var want_look: Vector2 = Vector2.ZERO
	if p != null and p.vel.length_squared() > 4.0:
		want_look = p.vel.normalized() * _lookahead
	var look_before: Vector2 = _look
	_look = _look.lerp(want_look, 1.0 - exp(-delta * _look_rate))
	var goal: Vector2 = pf + _look
	var diff: Vector2 = goal - _pos
	var moved: bool = false
	if diff.length() > _deadzone:
		_pos = _pos.lerp(goal - diff.normalized() * _deadzone, 1.0 - exp(-delta * _follow_rate))
		moved = true
	var off: Vector2 = _pos - pf
	if off.length() > _max_offset:
		_pos = pf + off.normalized() * _max_offset
		moved = true
	var lim: Vector2 = view_half() - Vector2(focus_margin, focus_margin)
	lim = lim.max(Vector2.ZERO)
	var fw: float = clampf(focus_w, 0.0, 1.0)
	var want: Vector2 = Vector2.ZERO
	if fw > 0.0:
		var cap: Vector2 = lim if focus_cap == Vector2.ZERO else focus_cap.min(lim)
		var fb: Vector2 = (focus_pt - pf) * focus_k
		want = Vector2(clampf(fb.x, -cap.x, cap.x), clampf(fb.y, -cap.y, cap.y)) * fw
	if _fbias != want:
		_fbias = _fbias.lerp(want, 1.0 - exp(-delta * maxf(focus_rate, 0.1)))
		if _fbias.distance_squared_to(want) < 0.04:
			_fbias = want
		moved = true
	# 싸움 틀은 끌림(연출 틀)이 걸리면 끌림 빠르기로 거둔다 — 처치·전환 틀 계산(카메라 = P_f + 끌림)이 어긋나지 않게
	var xb_want: Vector2 = frame_bias if fw <= 0.0 else Vector2.ZERO
	if _xbias != xb_want:
		_xbias = _xbias.lerp(xb_want, 1.0 - exp(-delta * (FRAME_RATE if fw <= 0.0 else maxf(focus_rate, 0.1))))
		if _xbias.distance_squared_to(xb_want) < 0.04:
			_xbias = xb_want
		moved = true
	# 끌림 중에는 추종 지연·룩어헤드(최대 _max_offset)를 같은 빠르기로 거둔다 — 연출이 구한 틀 가운데(무당·머리 여백)가
	# 무당이 걷는 쪽으로 최대 51px 밀리지 않게. 끌림이 끝나면 같은 빠르기로 돌아온다(튀지 않음).
	var hold_w: float = 1.0 if fw > 0.0 else 0.0
	if _fhold != hold_w:
		_fhold = lerpf(_fhold, hold_w, 1.0 - exp(-delta * maxf(focus_rate, 0.1)))
		if absf(_fhold - hold_w) < 0.002:
			_fhold = hold_w
		moved = true
	if not moved and look_before.distance_squared_to(_look) < 0.0001:
		_pos = K.rndv(_pos)                    # 카메라 정지: 내부값을 정수에 고정 → 월드 떨림 없음
	var pr: Vector2 = K.rndv(pf)
	var cont: Vector2 = (_pos - pf) * (1.0 - _fhold) + _fbias + _xbias
	if fw > 0.0 or _fbias != Vector2.ZERO or _xbias != Vector2.ZERO:
		# 끌림 중: 무당이 화면 가장자리 focus_margin px 안쪽에 남게(추종 지연·룩어헤드 포함)
		cont = Vector2(clampf(cont.x, -lim.x, lim.x), clampf(cont.y, -lim.y, lim.y))
	if absf(cont.x - _off_i.x) > 0.5 + OFF_HYS:
		_off_i.x = K.rnd(cont.x)
	if absf(cont.y - _off_i.y) > 0.5 + OFF_HYS:
		_off_i.y = K.rnd(cont.y)
	if not moved:
		_off_i = K.rndv(cont)                  # 정지 중엔 C 가 정수 → pr + off = C 정확
	global_position = pr + _off_i + Juice.shake_offset()


func snap_to_target() -> void:
	if target != null:
		_pos = K.rndv(_target_point())
		_off_i = Vector2.ZERO
		_fbias = Vector2.ZERO
		_fhold = 0.0
		_xbias = Vector2.ZERO
		global_position = _pos


## 화면 반폭·반높이(월드 px, 줌 반영). 끌림 상한·무당 여백의 기준.
func view_half() -> Vector2:
	return get_viewport_rect().size * 0.5 / zoom


## 지금 끌림(px, 평활된 값) — 연출이 틀 맞춤 결과를 확인할 때.
func focus_bias() -> Vector2:
	return _fbias


## 지금 싸움 틀 오프셋(px, 평활된 값) — 연출이 "틀이 없을 때의 화면 자리"를 구할 때(되먹임 없이).
func frame_bias_now() -> Vector2:
	return _xbias
