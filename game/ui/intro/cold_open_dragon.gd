extends "res://vfx/dragon_renderer.gd"
## 콜드 오픈 전용 흑룡 그림. 소유: N(재설계 M5).
## 판의 렌더러(vfx/dragon_renderer.gd)를 그대로 쓰고, 시뮬 대신 대본 모형(Mock: 05 §7.4 읽기 API)을 읽는다.
## 바꾸는 것: 찾기(_dragon → 모형) · 고개 돌릴 곳(_player_pos → 어머니 넋 자리) · 화면 밖 표지 끔 · 성능 로그 끔 ·
## 그룹 &"dragon_renderer" 에서 빠짐(판의 dragon_cinematics 가 이 노드를 찾지 않게). Events 신호는 내지 않는다.
## 시계: Game.anim_time() — 콜드 오픈이 런 전(시뮬 없음)에 Game.anim_tick_prev/cur 를 직접 채운다(cold_open.gd).

var mock: Mock = null
var face_at: Vector2 = Vector2.INF       # 고개 돌릴 곳(월드). INF 면 가는 방향 그대로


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
