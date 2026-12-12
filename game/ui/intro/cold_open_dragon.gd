extends "res://vfx/dragon_renderer.gd"
## 콜드 오픈 전용 흑룡 그림. 소유: N(재설계 M5).
## 판의 렌더러(vfx/dragon_renderer.gd)를 그대로 쓰고, 시뮬 대신 대본 모형(Mock: 05 §7.4 읽기 API)을 읽는다.
## 바꾸는 것: 찾기(_dragon → 모형) · 고개 돌릴 곳(_player_pos → 어머니 넋 자리) · 화면 밖 표지 끔 · 성능 로그 끔 ·
## 그룹 &"dragon_renderer" 에서 빠짐(판의 dragon_cinematics 가 이 노드를 찾지 않게). Events 신호는 내지 않는다.
## 색(재설계 M5 반복 2 S): 판의 용과 따로 INK_NIGHT 팔레트 — 거의 검은 몸 + 찬 테 빛 + 배·턱 밑은 마을 불빛. 자홍은 눈·갈기 빛만.
## 시계: Game.anim_time() — 콜드 오픈이 런 전(시뮬 없음)에 Game.anim_tick_prev/cur 를 직접 채운다(cold_open.gd).

## 밤하늘의 검은 용(콜드 오픈만): 몸은 먹, 위·옆은 찬 달빛 테, 아래(배 띠·턱·입술)는 불타는 마을의 불빛.
const C_MOUTH_DK: Color = Color("24080c")
const C_MOUTH_LIT: Color = Color("ffe6b4")       # 넋 빛이 입 안을 비출 때
const THROAT_SEG_PX: float = 14.4                # 몸 표본 간격(마디 28.8px 의 절반)

var mock: Mock = null
var face_at: Vector2 = Vector2.INF       # 고개 돌릴 곳(월드). INF 면 가는 방향 그대로
var mouth_lit: float = 0.0               # 입 안이 넋 빛으로 밝은 정도 0..1(cold_open 이 정한다)


static func _night_palette(src: PackedColorArray) -> PackedColorArray:
	var p: PackedColorArray = src.duplicate()
	p[P_OUT] = Color("04030a")
	p[P_RIM] = Color("5f77a6")
	p[P_SHADE] = Color("08070d")
	p[P_BASE] = Color("0d0b13")
	p[P_BELLY] = Color("2a130f")
	p[P_LINE] = Color("2a2d42")
	p[P_LINE_DK] = Color("07060b")
	p[P_HI] = Color("9db4dc")
	p[P_BONE] = Color("7688ab")
	p[P_BONE_HI] = Color("d2d9ec")
	p[P_TOOTH] = Color("f2ece0")
	p[P_SOCKET] = Color("030205")
	p[P_MOUTH] = C_MOUTH_DK
	p[P_TONGUE] = Color("6a2018")
	p[P_FAR] = Color("0b0a11")
	p[P_FAR_BONE] = Color("35405c")
	p[P_TUFT_O] = Color("4d6391")
	p[P_TUFT_F] = Color("0b0a12")
	return p


## 메시를 굽기 전에 몸 피부만 밤 팔레트로 바꾼다(다른 피부·판의 렌더러는 그대로).
func _build_shapes() -> void:
	_skins[SK_INK] = _night_palette(_skins[SK_INK])
	_pal = _skins[SK_INK]
	super._build_shapes()


func _ready() -> void:
	super._ready()
	remove_from_group(GROUP)
	mock = Mock.new()
	add_child(mock)


func _dragon() -> Node:
	return mock


func _player_pos() -> Vector2:
	return face_at


func _update_marker() -> void:
	_mk_on = false


func _log_perf(_final: bool) -> void:
	pass


## 그린 입 안(벌린 두 턱 사이, 월드). 머리가 안 보이면 INF.
func mouth_world() -> Vector2:
	if not _head_vis:
		return Vector2.INF
	return (_xf_up * Vector2(46.0, 1.0) + _xf_lo * Vector2(46.0, 6.0)) * 0.5


## 입 안: 넋 빛이 가까우면 목구멍부터 밝아진다(이 위에 이가 그려져 검은 이빨 줄이 선다).
func _emit_mouth() -> void:
	if mouth_lit <= 0.01 or _mouth < 0.06:
		super._emit_mouth()
		return
	# _gf 는 삼각형 4장까지(판의 렌더러가 잡은 크기) — 바탕 1 + 빛 3. 불 뿜기로 읽히지 않게 주황이 아니라 흰 금빛.
	_gf.tri(_xf_head * Vector2(0.0, 5.0), _xf_up * Vector2(66.0, 3.0), _xf_lo * Vector2(62.0, 7.0), C_MOUTH_DK.lerp(Color("6b3a24"), mouth_lit))
	_gf.tri(_xf_head * Vector2(12.0, 5.5), _xf_up * Vector2(64.0, 4.0), _xf_lo * Vector2(60.0, 7.0), C_MOUTH_DK.lerp(Color("b9824a"), mouth_lit))
	_gf.tri(_xf_head * Vector2(26.0, 5.5), _xf_up * Vector2(62.0, 6.0), _xf_lo * Vector2(58.0, 6.0), C_MOUTH_DK.lerp(Color("f3cf8a"), mouth_lit))
	_gf.tri(_xf_head * Vector2(38.0, 5.5), _xf_up * Vector2(60.0, 9.0), _xf_lo * Vector2(56.0, 4.0), C_MOUTH_DK.lerp(C_MOUTH_LIT, mouth_lit))


## 다문 이빨 줄 위의 점(k 0 = 입꼬리, 1 = 코끝) — 삼킨 뒤 이 사이로 새는 빛.
func teeth_world(k: float) -> Vector2:
	if not _head_vis:
		return Vector2.INF
	return (_xf_up * Vector2(lerpf(10.0, 66.0, k), 4.0) + _xf_lo * Vector2(lerpf(10.0, 62.0, k), 7.5)) * 0.5


## 머리에서 몸을 따라 d px 뒤의 몸 가운데와 반지름(x, y, 폭). 넋 빛이 목 → 가슴으로 내려가는 자리.
func body_world(d: float) -> Vector3:
	if _ns < 3:
		return Vector3(INF, INF, 0.0)
	var f: float = clampf(d / THROAT_SEG_PX, 0.0, float(_ns - 2))
	var i: int = int(f)
	var q: Vector2 = _q[i].lerp(_q[i + 1], f - float(i))
	return Vector3(q.x, q.y, lerpf(_qw[i], _qw[i + 1], f - float(i)))


## 머리가 보는 쪽(단위).
func head_fwd() -> Vector2:
	return _xf_head.x.normalized()


## 그린 머리 가운데(월드).
func head_world() -> Vector2:
	return _hd_pos if _head_vis else Vector2.INF


## 대본 모형 — 렌더러가 .call() 로 읽는 값만 둔다. 하늘(sky·head_height 1)로 떠서 그림자는 땅에, 몸은 30px 위에.
## 등장 단계(ph 0): est 2 = 몸이 보임(자홍 테 없음) · est 3 = 포효(갈기 부풂·고개를 face_at 쪽으로).
class Mock extends Node:
	const SEG_N: int = 18
	const SPACING: float = 28.8
	var ph: int = 0
	var est: int = 2
	var et: float = 0.0
	var hp: Vector2 = Vector2.ZERO
	var hpv: Vector2 = Vector2.ZERO
	var hd: Vector2 = Vector2.LEFT
	var hh: float = 1.0
	var sp: PackedVector2Array = PackedVector2Array()
	var spv: PackedVector2Array = PackedVector2Array()
	var sr: PackedFloat32Array = PackedFloat32Array()
	var ft: PackedInt32Array = PackedInt32Array()
	var pop: PackedByteArray = PackedByteArray()
	var sky: bool = true
	var mouth: float = 0.0
	var trail: PackedVector2Array = PackedVector2Array()

	func _init() -> void:
		name = "ColdOpenDragon"
		sp.resize(SEG_N)
		spv.resize(SEG_N)
		sr.resize(SEG_N)
		ft.resize(SEG_N + 1)
		ft.fill(-100000)
		pop.resize(SEG_N)
		for k in SEG_N:
			sr[k] = lerpf(28.0, 10.0, float(k) / float(SEG_N - 1))

	## 머리를 옮기고(지나온 길 4px 간격 기록) 마디를 길 위에 일정 간격으로 둔다. prev = cur(보간 없음 — 연출 시계로 직접 움직임).
	func move_head(p: Vector2) -> void:
		var d: Vector2 = p - hp
		if d.length_squared() > 0.0001:
			hd = d.normalized()
		hp = p
		hpv = p
		if trail.is_empty() or trail[trail.size() - 1].distance_to(p) >= 4.0:
			trail.append(p)
			if trail.size() > 400:
				trail.remove_at(0)
		_place()

	func _place() -> void:
		var a: Vector2 = hp
		var i: int = trail.size() - 1
		var walked: float = 0.0
		var target: float = SPACING
		var k2: int = 0
		var back: Vector2 = -hd
		var guard: int = 0
		while k2 < SEG_N and guard < 2000:
			guard += 1
			var b: Vector2 = trail[i] if i >= 0 else a + back * 2000.0
			var l: float = a.distance_to(b)
			if l > 0.0001 and walked + l >= target:
				sp[k2] = a.lerp(b, (target - walked) / l)
				k2 += 1
				target += SPACING
				continue
			if l > 0.0001:
				back = (b - a).normalized()
			walked += l
			a = b
			i -= 1
		for k in SEG_N:
			spv[k] = sp[k]

	# ── 05 §7.4 읽기 API(렌더러가 부르는 것) ──
	func phase() -> int: return ph
	func entrance_stage() -> int: return est
	func entrance_t() -> float: return et
	func in_transition() -> bool: return false
	func transition_t() -> float: return 0.0
	func transition_to() -> int: return 1
	func head_pos() -> Vector2: return hp
	func head_prev() -> Vector2: return hpv
	func head_dir() -> Vector2: return hd
	func head_height() -> float: return hh
	func seg_pos() -> PackedVector2Array: return sp
	func seg_prev() -> PackedVector2Array: return spv
	func seg_radius() -> PackedFloat32Array: return sr
	func flash_ticks() -> PackedInt32Array: return ft
	func seg_popped() -> PackedByteArray: return pop
	func is_sky() -> bool: return sky
	func is_burning() -> bool: return false
	func is_cracked() -> bool: return false
	func mouth_open() -> float: return mouth
	func yeouiju_pos() -> Vector2: return Vector2.INF
	func yeouiju_charge() -> float: return 0.0
	func pattern(_slot: int = 0) -> StringName: return &""
	func pattern_tele_left(_slot: int = 0) -> float: return 0.0
	func pattern_aim(_slot: int = 0) -> Vector2: return Vector2.ZERO
	func pattern_dir(_slot: int = 0) -> Vector2: return hd
	func arena_center() -> Vector2: return Vector2.ZERO
	func arena_radius() -> float: return 0.0
	func hp_ratio() -> float: return 1.0
	func phase_ticks() -> PackedFloat32Array: return PackedFloat32Array([0.65, 0.30])
	func pressure() -> float: return 0.0
	func death_t() -> float: return -1.0
	func death_pos() -> Vector2: return Vector2.INF
	func head_slot() -> int: return 0
	func head_handle() -> int: return 0
