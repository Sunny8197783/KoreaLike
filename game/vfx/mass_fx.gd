class_name MassFx
extends Node2D
## M2-E 묶음 처치·특수 픽업 연출(렌더 전용 — 시뮬 상태를 읽기만, 게임 난수 없음). 소유: vfx(Package E).
## HitFeedback 이 VfxPlayer 자식으로 붙인다(z5 절대 — KillFx 와 같은 층, 적 탄 z8·무당 강조 위층 아래).
##   ring(pos)            큰 무리 처치(feedback_matrix j_levels.mass_kill — 0.25초 창 처치 ≥15): 무게중심 금 고리 + 금박 ring_flecks 장
##   vacuum(pos)          초혼발 집음: 화면 가장자리에서 무당으로 오므라드는 금 고리 + 금 줄 16가닥(0.45초). 구슬 금 줄은 PickupManager 가 그린다
##   벽사 부적 충격파       PickupManager.blast_* 를 매 프레임 읽어 그 시뮬 반경(틱 사이 보간)에 금 고리를 그린다 — 연출이 판정을 따라간다
## 색: 금 #e8b931 · 밝은 금 #ffd75a · 연금 #fff4c4(04 art — 무당 금 테 #f5d66b·위협 자홍 아님). 픽셀 좌표 정수, 무당 몸 상자(±14, −40~+4)
##   + 6px 에 걸리는 고리 마디는 그리지 않는다(무당을 덮지 않게). 동시 고리 RING_CAP, 그리기는 고리마다 polyline 몇 개(배치).

const RING_CAP: int = 4
const SEG_MIN: int = 24
const SEG_MAX: int = 128
const C_GOLD: Color = Color(232.0 / 255.0, 185.0 / 255.0, 49.0 / 255.0)
const C_GOLD_HI: Color = Color(1.0, 215.0 / 255.0, 90.0 / 255.0)
const C_PALE: Color = Color(1.0, 244.0 / 255.0, 196.0 / 255.0)
const C_INK: Color = Color(0.0549, 0.0431, 0.0863)

const FXB = preload("res://vfx/fx_budget.gd")
var ring_r: Vector2 = Vector2(10, 72)
var ring_life: float = 0.36
var ring_flecks: int = 10
var _r_pos: PackedVector2Array = PackedVector2Array()
var _r_t: PackedFloat32Array = PackedFloat32Array()
var _r_seed: PackedInt32Array = PackedInt32Array()
var _r_head: int = 0
var _v_pos: Vector2 = Vector2.ZERO
var _v_t: float = -10.0
const VAC_LIFE: float = 0.45
const VAC_R0: float = 300.0
const VAC_R1: float = 30.0
var _bl_tick_end: int = -1000              # 충격파가 끝난 연출 틱(잔광 8틱)
var _bl_seen: bool = false
var _bl_c: Vector2 = Vector2.ZERO
var _bl_rmax: float = 0.0
var _hole: Rect2 = Rect2()
var _hole_on: bool = false
var _pts: PackedVector2Array = PackedVector2Array()
var _drew_last: bool = false
var _view: Rect2 = Rect2()
var stat_rings: int = 0
var stat_vac: int = 0
var stat_blast_frames: int = 0


func _ready() -> void:
	z_as_relative = false
	z_index = 5
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_r_pos.resize(RING_CAP)
	_r_t.resize(RING_CAP)
	_r_t.fill(-10.0)
	_r_seed.resize(RING_CAP)
	var rr: Variant = Data.get_value("feedback_matrix", "j_levels.mass_kill.ring_r", null)
	if rr is Array and (rr as Array).size() >= 2:
		ring_r = Vector2(float(rr[0]), float(rr[1]))
	ring_life = maxf(0.1, Data.num("feedback_matrix", "j_levels.mass_kill.ring_life_s", ring_life))
	ring_flecks = clampi(int(Data.num("feedback_matrix", "j_levels.mass_kill.flecks", ring_flecks)), 0, 24)


## 큰 무리 처치 금 고리(무게중심). seed = 연출 해시(처치 수·틱 등 — 게임 난수 아님).
func ring(pos: Vector2, seed: int = 0) -> void:
	_r_pos[_r_head] = pos
	_r_t[_r_head] = Game.anim_time()
	_r_seed[_r_head] = seed
	_r_head = (_r_head + 1) % RING_CAP
	stat_rings += 1


# ─── 큰 쓸기 앞머리(M5 반복 2 V) ───
## 무당 발밑에서 한 번 퍼지는 앞머리: 밝은 1px + 금 2px + 뒤따르는 옅은 금 띠(안으로 갈수록 옅게). 죽은 몸이 이 앞머리 차례대로 튄다.
## M7(docs/redesign/10 §6 규칙 1 '그림 끝 = 판정 끝'): 물결은 이번에 죽은 몸 가운데 가장 먼 것까지만 간다 — 예전 최소 130px·+28/+60px 여유는
## 월도·삼지창 Lv4/Lv8 판정 반경 너머까지 금 원판을 키워 '내 무구가 여기까지 닿는다'로 읽혔다. 물결이 켜지기 전(같은 틱) 처치 거리도 모아 둔다.
var _f_c: Vector2 = Vector2.ZERO
var _f_t: float = -10.0
var _f_r0: float = 26.0
var _f_v: float = 840.0
var _f_end: float = 140.0
var _pre_r: float = 0.0                    # 물결이 켜지기 전 같은 틱 처치 거리 최댓값
var _pre_tick: int = -1
const F_FADE: float = 0.16
const F_RMAX: float = 300.0


func front(c: Vector2, r0: float, px_s: float) -> void:
	_f_c = c
	_f_t = Game.anim_time()
	_f_r0 = r0
	_f_v = maxf(60.0, px_s)
	_f_end = clampf(_pre_r if _pre_tick == Game.game_tick else 0.0, r0 + 8.0, F_RMAX)
	FXB.hush = 1.0


## 이번 물결이 닿아야 할 거리(죽은 몸 가운데 가장 먼 것, 무당 발에서 px — 여유를 더하지 않는다).
func front_reach(r: float) -> void:
	if front_live():
		_f_end = clampf(r, _f_end, F_RMAX)
		return
	if _pre_tick != Game.game_tick:
		_pre_tick = Game.game_tick
		_pre_r = 0.0
	_pre_r = maxf(_pre_r, r)


func front_live() -> bool:
	return Game.anim_time() - _f_t < (_f_end - _f_r0) / _f_v + F_FADE


func blast_live() -> bool:
	var pm: PickupManager = _pm()
	return pm != null and pm.blast_on


## 초혼발: 오므라드는 금 고리 + 금 줄.
func vacuum(pos: Vector2) -> void:
	_v_pos = pos
	_v_t = Game.anim_time()
	stat_vac += 1


func _process(_dt: float) -> void:
	# 살아 있는 연출이 있거나 지난 프레임에 그렸을 때만 다시 그린다(빈 프레임 0)
	var now: float = Game.anim_time()
	var live: bool = now - _v_t < VAC_LIFE
	for k in RING_CAP:
		if now - _r_t[k] < ring_life:
			live = true
	var pm: PickupManager = _pm()
	if pm != null and (pm.blast_on or (_bl_seen and Game.anim_tick_cur - _bl_tick_end < 9)):
		live = true
	if front_live():
		live = true
	if front_live() or (pm != null and pm.blast_on):
		FXB.hush = 1.0                          # 물결이 지나가는 동안 낱개 소리를 쉬게(끝나면 0.5초에 걸쳐 돌아온다 = 짧은 고요)
	if live or _drew_last:
		queue_redraw()
	_drew_last = live


func _pm() -> PickupManager:
	return Game.pickups as PickupManager if is_instance_valid(Game.pickups) else null


func _draw() -> void:
	var now: float = Game.anim_time()
	var pl: Player = Game.player as Player
	_hole_on = pl != null
	if pl != null:
		_hole = Rect2(K.rndv(pl.render_pos) + Vector2(-14, -40), Vector2(29, 45)).grow(6.0)
	var my_a: float = clampf(float(Juice.my_fx_alpha), 0.4, 1.0)
	var inv: Transform2D = get_canvas_transform().affine_inverse()
	var vr: Rect2 = get_viewport_rect()
	var v0: Vector2 = inv * vr.position
	var v1: Vector2 = inv * vr.end
	_view = Rect2(v0, v1 - v0).abs().grow(8.0)
	# 1) 벽사 부적 충격파(시뮬 반경을 따라간다)
	var pm: PickupManager = _pm()
	if pm != null:
		var tick: int = Game.anim_tick_cur
		if pm.blast_on:
			var ra: float = Game.render_alpha if Game.anim_tick_cur != Game.anim_tick_prev else 1.0
			var r: float = lerpf(pm.blast_r_prev, pm.blast_r, ra)
			_bl_seen = true
			_bl_c = pm.blast_c
			_bl_rmax = pm.blast_rmax
			_bl_tick_end = tick
			stat_blast_frames += 1
			_draw_blast(pm.blast_c, r, pm.blast_rmax, 1.0)
		elif _bl_seen and tick - _bl_tick_end < 8:
			# 끝 잔광: 마지막 반경에서 8틱 동안 옅어진다
			_draw_blast(_bl_c, _bl_rmax, _bl_rmax, 1.0 - float(tick - _bl_tick_end) / 8.0)
	# 1-2) 큰 쓸기 앞머리
	var fa: float = now - _f_t
	if fa >= 0.0 and front_live():
		var fr: float = minf(_f_end, _f_r0 + _f_v * fa)
		var over: float = fa - (_f_end - _f_r0) / _f_v
		_wave(K.rndv(_f_c + Vector2(0, -4)), fr, 1.0 if over <= 0.0 else 1.0 - over / F_FADE, 26.0)
	# 2) 큰 무리 처치 금 고리
	for k in RING_CAP:
		var age: float = now - _r_t[k]
		if age < 0.0 or age >= ring_life:
			continue
		_draw_mass_ring(K.rndv(_r_pos[k] + Vector2(0, -10)), age, _r_seed[k], my_a)
	# 3) 초혼발
	var va: float = now - _v_t
	if va >= 0.0 and va < VAC_LIFE:
		var c: Vector2 = K.rndv((pl.render_pos if pl != null else _v_pos) + Vector2(0, -16))
		_draw_vacuum(c, va, my_a)


## 충격파: 앞 가장자리 연금 1px + 금 띠 3px(먹 1px 받침) + 뒤 옅은 금 띠 + 안쪽 메아리 고리. fade 0..1.
func _draw_blast(c: Vector2, r: float, rmax: float, fade: float) -> void:
	if r < 28.0 or fade <= 0.0:
		return
	var cc: Vector2 = K.rndv(c + Vector2(0, -16))
	var k: float = clampf(r / maxf(rmax, 1.0), 0.0, 1.0)
	_wave(cc, r, fade * (1.0 if k < 0.8 else lerpf(1.0, 0.6, (k - 0.8) / 0.2)), 44.0)


## 물결 한 모양(M5 반복 2 V — 벽사 부적·큰 쓸기 공통): 앞머리 밝은 2px + 금 2px, 그 뒤 폭 band 의 금 띠가 안으로 갈수록 옅어진다.
## 예전 겹고리 6줄(먹·연금·금·밝은 금·띠·메아리)은 멀리서 과녁처럼 보였다 → 앞이 또렷하고 뒤가 풀리는 한 물결.
const WAVE_A: PackedFloat32Array = [0.28, 0.17, 0.09, 0.04]


func _wave(cc: Vector2, r: float, a: float, band: float) -> void:
	if a <= 0.01 or r < 6.0:
		return
	var bw: float = roundf(band / float(WAVE_A.size()))
	for i in WAVE_A.size():
		var rr: float = r - 4.0 - bw * (float(i) + 0.5)
		if rr > 10.0:
			_ring(cc, rr, bw, Color(C_GOLD if i < 2 else C_GOLD_HI, WAVE_A[i] * a))
	_ring(cc, r - 2.5, 2.0, Color(C_GOLD, 0.9 * a))
	_ring(cc, r, 2.0, Color(C_PALE, a))


## 큰 무리 처치 고리: r ring_r.x → ring_r.y ease-out, 두께 3 → 1, 금박이 고리를 따라 퍼지며 내려앉는다.
func _draw_mass_ring(c: Vector2, age: float, sd: int, my_a: float) -> void:
	var u: float = age / ring_life
	var e: float = 1.0 - (1.0 - u) * (1.0 - u)
	var r: float = lerpf(ring_r.x, ring_r.y, e)
	var a: float = (1.0 if u < 0.55 else (1.0 - u) / 0.45) * my_a
	var w: float = 2.0 if u < 0.35 else 1.0
	_ring(c, r, w, Color(C_GOLD, a * lerpf(0.85, 0.5, FXB.load_k)))      # M5 반복 2 V: 세 겹 → 한 줄
	# 금박: 고리 바깥 4px 에서 시작해 조금 더 멀리, 아래로 처지며(연출 해시 각)
	var n: int = ring_flecks
	for i in n:
		var ang: float = TAU * (float(i) + KillFx._h(sd, i) * 0.6) / float(maxi(1, n))
		var d: float = r + 4.0 + e * 10.0
		var p: Vector2 = c + Vector2(cos(ang), sin(ang) * 0.8) * d + Vector2(0, u * u * 10.0)
		var q: Vector2 = K.rndv(p)
		if _hole_on and _hole.has_point(q):
			continue
		var col: Color = C_PALE if ((i + int(age * 20.0)) % 3) == 0 else (C_GOLD_HI if (i & 1) == 0 else C_GOLD)
		var sz: float = 2.0 if u < 0.6 else 1.0
		draw_rect(Rect2(q, Vector2(sz, sz)), Color(col, a))


## 초혼발: 고리가 바깥에서 무당으로 오므라든다(ease-in) + 금 줄 16가닥이 같이 빨려 든다.
func _draw_vacuum(c: Vector2, age: float, my_a: float) -> void:
	var u: float = age / VAC_LIFE
	var e: float = u * u
	var r: float = lerpf(VAC_R0, VAC_R1, e)
	var a: float = (0.55 + 0.45 * u) * my_a * (1.0 if u < 0.85 else (1.0 - u) / 0.15)
	if r > 32.0:
		_ring(c, r, 2.0, Color(C_GOLD, a * 0.8))
		_ring(c, r - 2.0, 1.0, Color(C_PALE, a * 0.6))
	for i in 16:
		var ang: float = TAU * float(i) / 16.0 + 0.2
		var d0: float = lerpf(VAC_R0 + 20.0, VAC_R1 + 6.0, minf(1.0, e * 1.15 + float(i & 3) * 0.03))
		var ln: float = 10.0 + 14.0 * (1.0 - u)
		var dir: Vector2 = Vector2(cos(ang), sin(ang) * 0.75)
		var p0: Vector2 = K.rndv(c + dir * d0)
		var p1: Vector2 = K.rndv(c + dir * (d0 + ln))
		if _hole_on and (_hole.has_point(p0) or _hole.has_point(p1)):
			continue
		draw_line(p0, p1, Color(C_GOLD_HI if (i & 1) == 0 else C_GOLD, a), 1.0, false)


## 고리 한 겹: 무당 몸 상자(+6)에 걸리는 마디는 빼고 이어진 구간마다 polyline 1번. 화면 밖 마디도 뺀다.
func _ring(c: Vector2, r: float, w: float, col: Color) -> void:
	if r < 1.0 or col.a <= 0.01:
		return
	var n: int = clampi(int(r * 0.6), SEG_MIN, SEG_MAX)
	_pts.clear()
	for i in n + 1:
		var ang: float = TAU * float(i) / float(n)
		var q: Vector2 = c + Vector2(cos(ang), sin(ang)) * r
		var cut: bool = (_hole_on and _hole.has_point(q)) or not _view.has_point(q)
		if cut:
			if _pts.size() >= 2:
				draw_polyline(_pts, col, w, false)
			_pts.clear()
			continue
		_pts.append(Vector2(roundf(q.x), roundf(q.y)))
	if _pts.size() >= 2:
		draw_polyline(_pts, col, w, false)


func stats_line() -> String:
	return "mass rings=%d vac=%d blast_frames=%d" % [stat_rings, stat_vac, stat_blast_frames]
