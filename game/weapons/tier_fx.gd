class_name TierFx
extends Node2D
## 무구 시각 단계 장식 + 꽂힘 조각 + 공격 덮음 측정(재설계 M2-F, docs/redesign/04 §6 '성장 단계마다 크기·개수·궤적·광택'). 소유: combat.
## 렌더 전용 — 시뮬·판정·난수를 바꾸지 않는다(조각 방향은 위치·순번 해시).
##
## 흐름: WeaponManager._draw 가 매 프레임 begin() → 무구마다 WeaponBase.footprint(self) 로 '지금 보이는 공격 모양'을 넣는다
##   (원 circle · 호 arc · 선분 seg, 각자 단계 0..4·신선도 life 0..1) → 이 노드 _draw 가 단계 장식을 RingBatch 로 묶어 그린다.
##   단계 0 = 장식 없음 · 1 = 무구 색 반짝 · 2 = 금 밝음 테 1px · 3 = 흰 심 + 테 2px + 불티 · 4(진화) = 바깥 메아리 + 두 배 반짝.
## 층: 월드 z 5(내 공격·처치 연출, 04 §3) — 위협 층(CanvasLayer 7·9)보다 아래라 적 탄·예고를 가리지 않는다. 무당 몸 상자는 비운다.
## 측정: measure(view) → [덮음 합(각 모양을 화면으로 잘라 더함, 상한 1), 합집합] — vis_probe 의 atk_cover / atk_union.
##   (화면 640×360 을 8px 칸 80×45 로 나눠 칸 중심이 모양 안이면 덮음. 내 탄은 ProjectilePool.footprint 가 넣는다.)

const COL_GOLD_HI: Color = Color(1.0, 233.0 / 255.0, 168.0 / 255.0)     # 금 밝음 #ffe9a8 (04 §2 내 공격 코어·궤적)
const COL_CORE: Color = Color(1.0, 250.0 / 255.0, 240.0 / 255.0)        # 흰 심 #fffaf0
const COL_GOLD: Color = Color(245.0 / 255.0, 214.0 / 255.0, 107.0 / 255.0)   # 금 #f5d66b
const M_AREA: int = 0        # 상시 원(오라·장판): 테를 도는 반짝 혜성
const M_PULSE: int = 1       # 순간 원(파동·회전 베기): 금 테 + 흰 심
const M_SMALL: int = 2       # 작은 물체(공전체·마름쇠): 둘레 반짝 고리

const CAP: int = 96
var c_pos: PackedVector2Array = PackedVector2Array()
var c_r: PackedFloat32Array = PackedFloat32Array()
var c_t: PackedInt32Array = PackedInt32Array()
var c_m: PackedInt32Array = PackedInt32Array()
var c_life: PackedFloat32Array = PackedFloat32Array()
var c_col: PackedColorArray = PackedColorArray()
var c_n: int = 0
var a_pos: PackedVector2Array = PackedVector2Array()
var a_r: PackedFloat32Array = PackedFloat32Array()
var a_a0: PackedFloat32Array = PackedFloat32Array()
var a_a1: PackedFloat32Array = PackedFloat32Array()
var a_t: PackedInt32Array = PackedInt32Array()
var a_life: PackedFloat32Array = PackedFloat32Array()
var a_col: PackedColorArray = PackedColorArray()
var a_n: int = 0
var s_a: PackedVector2Array = PackedVector2Array()
var s_b: PackedVector2Array = PackedVector2Array()
var s_w: PackedFloat32Array = PackedFloat32Array()
var s_t: PackedInt32Array = PackedInt32Array()
var s_life: PackedFloat32Array = PackedFloat32Array()
var s_col: PackedColorArray = PackedColorArray()
var s_after: PackedByteArray = PackedByteArray()      # 1 = 휘두름 선분(단계 0 도 잔상을 그린다, M3-G2)
var s_n: int = 0
## 나이(초, 재설계 M3 반복 2): 휘두름·파동·빛줄기처럼 '한 번 친' 모양은 친 뒤 흐른 초(≥0), 늘 있는 모양(오라·장판·공전체)은 −1.
## 나이 ≤ vis_s(0.35초) = 획(단계 장식이 1 → 0 으로 옅어짐), 그 뒤 여운 = 한지 갈필 잔상(α ≤ 0.08)만 — 측정도 보이는 동안만 센다.
var c_age: PackedFloat32Array = PackedFloat32Array()
var a_age: PackedFloat32Array = PackedFloat32Array()
var s_age: PackedFloat32Array = PackedFloat32Array()
## 잔상 가닥 묶음(꼭짓점 색 삼각형, 이 층 그리기 1번).
var brush_b: WeaponBase.BrushBatch = null
## 좌표는 렌더 좌표(무당 둘레 모양은 render_origin 기준)로 넣는다 — 측정에서는 지면 좌표와 몇 px 차이뿐이라 그대로 쓴다.
var rb: RingBatch = null
const AREA_GLINTS: PackedInt32Array = [0, 2, 3, 4, 6]

# 꽂힘 조각(impact): 고리 버퍼. 시작 시각은 연출 시계(Game.anim_time) — 슬로모션·히트스톱에서 같이 느려진다.
const SP_CAP: int = 192
const SP_LIFE: float = 0.24
var sp_pos: PackedVector2Array = PackedVector2Array()
var sp_vel: PackedVector2Array = PackedVector2Array()
var sp_t0: PackedFloat32Array = PackedFloat32Array()
var sp_col: PackedColorArray = PackedColorArray()
var _sp_head: int = 0
var _sp_seq: int = 0
var _sp_budget_tick: int = -1
var _sp_budget: int = 0
var _sp_lines: PackedVector2Array = PackedVector2Array()
var _sp_cols: PackedColorArray = PackedColorArray()
var stat_sparks: int = 0


func _ready() -> void:
	z_as_relative = false
	z_index = 5
	for a: String in ["c_r", "c_life", "a_r", "a_a0", "a_a1", "a_life", "s_w", "s_life", "c_age", "a_age", "s_age"]:
		var f: PackedFloat32Array = PackedFloat32Array()
		f.resize(CAP)
		set(a, f)
	for a2: String in ["c_t", "c_m", "a_t", "s_t"]:
		var i: PackedInt32Array = PackedInt32Array()
		i.resize(CAP)
		set(a2, i)
	for a3: String in ["c_pos", "a_pos", "s_a", "s_b"]:
		var v: PackedVector2Array = PackedVector2Array()
		v.resize(CAP)
		set(a3, v)
	for a4: String in ["c_col", "a_col", "s_col"]:
		var cc: PackedColorArray = PackedColorArray()
		cc.resize(CAP)
		set(a4, cc)
	s_after.resize(CAP)
	sp_pos.resize(SP_CAP)
	sp_vel.resize(SP_CAP)
	sp_t0.resize(SP_CAP)
	sp_t0.fill(-100.0)
	sp_col.resize(SP_CAP)
	rb = RingBatch.new(self)
	brush_b = WeaponBase.BrushBatch.new()


# ─── 모양 넣기(WeaponBase.footprint 가 부른다) ─────────────────────────

func begin() -> void:
	c_n = 0
	a_n = 0
	s_n = 0
	m_c.resize(0)
	m_s.resize(0)


## 측정 전용(장식 없음) 모양: 원 (x, y, r) · 선분 (ax, ay, bx, by, w). 장식 모양(circle/arc/seg)은 측정에 자동으로 들어간다.
var m_c: PackedVector3Array = PackedVector3Array()
var m_s: PackedFloat32Array = PackedFloat32Array()
const M_CAP: int = 2048
## 측정 전용 모양을 모을지(재설계 M3-G2): 화면에 그리는 TierFx(WeaponManager 자식)는 측정을 하지 않으니 false 로 두어
## 무구 footprint 의 측정 전용 계산(탄 획·길베 궤적)을 건너뛴다. vis_probe 의 측정용 TierFx 는 true.
var record_m: bool = false


func mcircle(c: Vector2, r: float) -> void:
	if record_m and m_c.size() < M_CAP and r >= 1.0:
		m_c.append(Vector3(c.x, c.y, r))


func mseg(a: Vector2, b: Vector2, w: float) -> void:
	if record_m and m_s.size() < M_CAP * 5:
		m_s.append_array(PackedFloat32Array([a.x, a.y, b.x, b.y, maxf(1.0, w)]))


func circle(c: Vector2, r: float, tier: int, col: Color, mode: int = M_AREA, life: float = 1.0, age: float = -1.0) -> void:
	if c_n >= CAP or r < 1.0:
		return
	c_age[c_n] = age
	c_pos[c_n] = c
	c_r[c_n] = r
	c_t[c_n] = tier
	c_m[c_n] = mode
	c_life[c_n] = clampf(life, 0.0, 1.0)
	c_col[c_n] = col
	c_n += 1


func arc(c: Vector2, r: float, a0: float, a1: float, tier: int, col: Color, life: float = 1.0, age: float = -1.0) -> void:
	if a_n >= CAP or r < 1.0:
		return
	a_age[a_n] = age
	a_pos[a_n] = c
	a_r[a_n] = r
	a_a0[a_n] = a0
	a_a1[a_n] = a1
	a_t[a_n] = tier
	a_life[a_n] = clampf(life, 0.0, 1.0)
	a_col[a_n] = col
	a_n += 1


## after0 = 휘두름(찌르기) 선분: 단계 0(Lv1-2)에도 여운 잔상(무구 색 1px 옅게)을 그린다(재설계 M3-G2). 장판 천처럼 늘 있는 선분은 false.
func seg(a: Vector2, b: Vector2, w: float, tier: int, col: Color, life: float = 1.0, after0: bool = false, age: float = -1.0) -> void:
	if s_n >= CAP or a.distance_squared_to(b) < 1.0:
		return
	s_age[s_n] = age
	s_after[s_n] = 1 if after0 else 0
	s_a[s_n] = a
	s_b[s_n] = b
	s_w[s_n] = maxf(1.0, w)
	s_t[s_n] = tier
	s_life[s_n] = clampf(life, 0.0, 1.0)
	s_col[s_n] = col
	s_n += 1


# ─── 꽂힘 조각 ────────────────────────────────────────────────────────

## 맞은 자리에서 n 개 조각이 맞은 방향(±50°)으로 튄다. 연출 틱당 24개 상한(군중 12).
func impact(p: Vector2, dir: Vector2, n: int, col: Color, tier: int) -> void:
	if n <= 0:
		return
	var tk: int = Game.game_tick
	if tk != _sp_budget_tick:
		_sp_budget_tick = tk
		_sp_budget = WeaponBase.FXB.cap(24.0, 6.0)      # M5 반복 2 V: 짐에 따라 24 → 6(예전: 군중 12)
	if _sp_budget <= 0:
		return
	n = mini(n, _sp_budget)
	_sp_budget -= n
	var base: Vector2 = dir if dir.length_squared() > 0.01 else Vector2.UP
	var t0: float = Game.anim_time()
	for k in n:
		_sp_seq += 1
		var h: int = _hash(int(p.x) * 73 + int(p.y) * 151 + _sp_seq * 977)
		var ang: float = (float(h & 1023) / 1023.0 - 0.5) * 1.75
		var spd: float = 70.0 + float((h >> 10) & 63) * (1.6 + 0.35 * float(tier))
		var i: int = _sp_head
		_sp_head = (_sp_head + 1) % SP_CAP
		sp_pos[i] = p
		sp_vel[i] = base.normalized().rotated(ang) * spd
		sp_t0[i] = t0
		sp_col[i] = COL_CORE if (tier >= 3 and k == 0) else col
		stat_sparks += 1


## RingBatch 칸(색·굵기) 수를 묶어 두려고 알파를 3단(⅓·⅔·1)으로 자른다.
static func qa(col: Color, a: float) -> Color:
	return Color(col, ceilf(clampf(a, 0.0, 1.0) * 3.0) / 3.0)


static func _hash(x: int) -> int:
	x = ((x >> 16) ^ x) * 0x45d9f3b
	x = ((x >> 16) ^ x) * 0x45d9f3b
	x = (x >> 16) ^ x
	return x & 0x7fffffff


# ─── 그리기 ──────────────────────────────────────────────────────────

## 짐이 큰 화면(FXB.load_k > 0.45): 겹 테(흰 심 안쪽 줄·바깥 메아리)를 빼고 테는 1px — 무구마다 한 줄만 남긴다.
var _lean: bool = false


func _process(_d: float) -> void:
	queue_redraw()


func _draw() -> void:
	if Game.player == null:
		return
	var t0: int = Time.get_ticks_usec()
	var p: Player = Game.player as Player
	var hole: Rect2 = Rect2(K.rndv(p.render_pos if p != null else Vector2.ZERO) + Vector2(-16, -42), Vector2(32, 48))
	var at: float = Game.anim_time()
	var fxa: float = WeaponBase.fx_alpha() * WeaponBase.FXB.sec      # 단계 장식 = 두 번째 소리: 짐이 크면 옅게(M5 반복 2 V)
	_lean = WeaponBase.FXB.load_k > 0.45
	var crowd: bool = WeaponBase.fx_crowd()
	brush_b.begin()
	for i in c_n:
		var ka: float = wake_k(c_age[i], c_life[i])
		if ka > 0.004 and c_m[i] == M_PULSE:
			_after_circle(c_pos[i], c_r[i], ka * fxa, c_age[i], hole, i)
		_draw_circle(c_pos[i], c_r[i], c_t[i], c_m[i], stroke_k(c_age[i], c_life[i]), c_col[i], at, fxa, crowd, hole, i)
	for i2 in a_n:
		var ka2: float = wake_k(a_age[i2], a_life[i2])
		if ka2 > 0.004:
			_after_arc(a_pos[i2], a_r[i2], a_a0[i2], a_a1[i2], ka2 * fxa, a_age[i2], hole, i2)
		_draw_arc(a_pos[i2], a_r[i2], a_a0[i2], a_a1[i2], a_t[i2], stroke_k(a_age[i2], a_life[i2]), a_col[i2], fxa, hole)
	for i3 in s_n:
		# 찌르기(after0)는 친 순간부터 붓 자국, 빛줄기·천(after0 아님)은 원형이 붓 획을 따로 그려 잔상만
		var ka3: float = wake_k(s_age[i3], s_life[i3]) if s_after[i3] != 0 else after_k(s_age[i3], s_life[i3])
		if ka3 > 0.004:
			_after_seg(s_a[i3], s_b[i3], s_w[i3], ka3 * fxa, s_age[i3], hole, i3)
		_draw_seg(s_a[i3], s_b[i3], s_w[i3], s_t[i3], stroke_k(s_age[i3], s_life[i3]), s_col[i3], fxa, hole, s_after[i3] != 0)
	brush_b.flush(self)
	rb.flush(self)
	_draw_sparks(at, hole)
	var wm: WeaponManager = get_parent() as WeaponManager
	if wm != null:
		wm.note_draw_us(Time.get_ticks_usec() - t0)


# ─── 획 → 잔상(재설계 M3 반복 2, 04 §6 '수명 0.12~0.35초') ──────────────────
## 한 번 친 모양(나이 ≥ 0)의 단계 장식 세기: 나이 0 → vis_s(0.35초) 동안 1 → 0 (life 가 더 작으면 life). 늘 있는 모양(나이 −1)은 life.
static func stroke_k(age: float, life: float) -> float:
	if age < 0.0:
		return life
	return minf(life, clampf(1.0 - age / WeaponBase.BrushBatch.vis_s(), 0.0, 1.0))


## 여운 잔상 세기(α): 나이 0.6·vis_s 부터 한지 갈필(α after_a ≤ 0.08)이 차오르고, 수명 끝 35%(life < 0.35)에서 사라진다.
## 늘 있는 모양·여운 없는 모양(수명이 vis_s 안에 끝남)은 0.
static func after_k(age: float, life: float) -> float:
	if age < 0.0:
		return 0.0
	var vs: float = WeaponBase.BrushBatch.vis_s()
	var fin: float = clampf((age - vs * 0.6) / (vs * 0.4), 0.0, 1.0)
	return WeaponBase.BrushBatch.after_a() * fin * clampf(life / 0.35, 0.0, 1.0)


## 붓 자국 세기(α, 파동·회전 베기·부채꼴 베기·찌르기): 친 순간부터 쓸고 간 자리에 옅은 금 갈필 가닥(body_a × 0.8 ≤ 0.13)이 남고
## vis_s 동안 한지 잔상(after_a ≤ 0.08)으로 내려간 뒤 수명 끝 35%에서 사라진다. 늘 있는 모양(나이 −1)은 0.
## (예전: 넓은 자리는 그리지 않고 테만 그리면서 원판·부채꼴 전체를 셌다 — '보이는 것만 센다'에 어긋남.)
static func wake_k(age: float, life: float) -> float:
	if age < 0.0:
		return 0.0
	var vs: float = WeaponBase.BrushBatch.vis_s()
	var a0: float = WeaponBase.BrushBatch.body_a() * 0.8
	return lerpf(a0, WeaponBase.BrushBatch.after_a(), clampf(age / vs, 0.0, 1.0)) * clampf(life / 0.35, 0.0, 1.0)


## 측정 규칙(보이는 것만 센다): 늘 있는 모양은 그대로. 한 번 친 모양은 붓 자국 α ≥ vis_min_a 일 때만(빛줄기·천은 획 단계 + 잔상).
static func counts(age: float, life: float) -> bool:
	if age < 0.0:
		return true
	return wake_k(age, life) >= WeaponBase.BrushBatch.vis_min_a()


static func counts_seg(age: float, life: float, thrust: bool) -> bool:
	if age < 0.0 or thrust:
		return counts(age, life)
	if age <= WeaponBase.BrushBatch.vis_s():
		return true
	return after_k(age, life) >= WeaponBase.BrushBatch.vis_min_a()


## 붓 자국 동심 가닥이 덮는 안쪽 반경(측정용, _after_circle·_after_arc 와 같은 간격·고리 수 WAKE_RINGS).
## M5 반복 2 V: 6줄 → 4줄(간격을 넓혀 덮는 폭은 비슷) — 동심 줄무늬가 과녁처럼 무당을 둘렀다.
const WAKE_RINGS: int = 4
static func wake_sp(r: float, sector: bool) -> float:
	return clampf(r / 5.0, 8.0, 12.0) if sector else clampf(r / 5.0, 9.0, 14.0)


static func wake_r_in(r: float, sector: bool) -> float:
	return maxf(r * (0.3 if sector else 0.2), r - float(WAKE_RINGS - 1) * wake_sp(r, sector))


## 파동·회전 베기 잔상: 끝 반경에서 안쪽으로 동심 한지 가닥(간격 ≤10px, 군데군데 끊김) — 쓸고 간 원판이 먹 번짐처럼 남는다.
func _after_circle(c: Vector2, r: float, a: float, age: float, hole: Rect2, idx: int) -> void:
	var sp: float = wake_sp(r, false)
	var rr: float = r
	var k: int = 0
	var cb: Color = _wake_col(age)
	while rr >= maxf(6.0, r * 0.2) and k < WAKE_RINGS:
		var ph: float = float(_hash(idx * 97 + k * 13) & 1023) / 1023.0 * TAU
		brush_b.arc_strand(c, rr, ph, ph + TAU, 1.0 if k > 0 else 1.5, Color(cb, a * (0.55 + 0.45 * rr / r)), idx * 53 + k, hole)
		rr -= sp
		k += 1


## 붓 자국 색: 친 순간 옅은 금 → vis_s 에 한지.
static func _wake_col(age: float) -> Color:
	return WeaponBase.BrushBatch.COL_PALE_GOLD.lerp(K.COL_HANJI, clampf(age / WeaponBase.BrushBatch.vis_s(), 0.0, 1.0))


## 베기(부채꼴) 잔상: 부채꼴 안을 동심 한지 호 가닥으로(안쪽일수록 짧고 옅게) — 붓으로 쓸어 낸 자리.
func _after_arc(c: Vector2, r: float, a0: float, a1: float, a: float, age: float, hole: Rect2, idx: int) -> void:
	var sp: float = wake_sp(r, true)
	var span: float = a1 - a0
	var rr: float = r
	var k: int = 0
	var cb: Color = _wake_col(age)
	while rr >= maxf(6.0, r * 0.3) and k < WAKE_RINGS:
		var h: int = _hash(idx * 211 + k * 17)
		var trim0: float = span * 0.1 * float(h & 255) / 255.0 * (1.0 - rr / r + 0.3)
		var trim1: float = span * 0.1 * float((h >> 8) & 255) / 255.0 * (1.0 - rr / r + 0.3)
		brush_b.arc_strand(c, rr, a0 + trim0, a1 - trim1, 1.0 if k > 0 else 1.5, Color(cb, a * (0.55 + 0.45 * rr / r)), idx * 59 + k, hole)
		rr -= sp
		k += 1


## 찌르기·빛줄기 잔상: 판정 폭 안 나란한 한지 가닥(간격 ≤ 6px), 끝으로 옅어짐.
func _after_seg(pa: Vector2, pb: Vector2, w: float, a: float, age: float, hole: Rect2, idx: int) -> void:
	var d: Vector2 = (pb - pa).normalized()
	var nr: Vector2 = Vector2(-d.y, d.x)
	var ns: int = clampi(int(w / 6.0) + 1, 2, 6)
	var cb: Color = _wake_col(age)
	for k in ns:
		var off: float = (float(k) / float(ns - 1) - 0.5) * w * 0.85
		var h: int = _hash(idx * 389 + k * 29)
		var cut: float = 0.12 * float(h & 255) / 255.0
		var q0: Vector2 = pa + nr * off
		var q1: Vector2 = pa.lerp(pb, 1.0 - cut) + nr * off
		brush_b.seg_strand(q0, q1, 1.0 if k != ns / 2 else 1.5, Color(cb, a), Color(cb, a * 0.5), idx * 61 + k, hole)


## 상시 원: 테를 도는 반짝 혜성(단계 1: 2개 · 2: 3 · 3: 4 · 4: 6, 큰 원일수록 +1) — 고리는 더 늘리지 않는다(고리 정리 원칙).
## 순간 원(파동): 단계 2+ 금 밝음 테, 3+ 안쪽 흰 심 1px + 바깥 불티 8가닥, 4 바깥 r+5 메아리.
## 작은 물체: 단계 1+ 둘레 반짝 고리(r+2), 3+ 흰 심 점.
func _draw_circle(c: Vector2, r: float, t: int, m: int, life: float, col: Color, at: float, fxa: float, crowd: bool, hole: Rect2, idx: int) -> void:
	if t <= 0 and m != M_PULSE:
		return
	var cc: Vector2 = K.rndv(c)
	match m:
		M_AREA:
			var n: int = AREA_GLINTS[t] + (1 if r > 120.0 else 0)
			if crowd:
				n = maxi(1, n - 1)
			var spd: float = 1.6 + 0.25 * float(t)
			var tail: float = 0.10 + 0.035 * float(t)          # 꼬리 호 길이(rad)
			var gc: Color = col if t < 2 else COL_GOLD_HI
			for k in n:
				var a: float = at * spd + TAU * float(k) / float(n) + float(idx) * 0.7
				var q: Vector2 = K.rndv(cc + Vector2.from_angle(a) * r)
				if hole.has_point(q):
					continue
				rb.arc(cc, roundf(r), a - tail, a, 6, qa(gc, 0.55 * fxa), false, hole)
				if t >= 3:
					rb.arc(cc, roundf(r) - 1.0, a - tail * 0.5, a, 3, qa(COL_CORE, 0.8 * fxa), false, hole)
				_glint(q, gc, t, fxa, hole)
		M_PULSE:
			var al: float = life * fxa
			if al <= 0.02:
				return
			if t >= 2:
				rb.ring(cc, roundf(r), qa(COL_GOLD_HI if col != K.COL_HANJI else K.COL_BAEK, al), 2 if (t >= 3 and not _lean) else 1, false, hole)
			else:
				# 단계 0(Lv1-2, M3-G2): 같은 점선을 더 옅게 — 파동·회전 베기 자리가 여운 동안 남는 잔상
				rb.dotted(cc, roundf(r), qa(col, (0.6 if t >= 1 else 0.35) * al), 3, at, -1, hole)
			if t >= 3 and not _lean:
				rb.ring(cc, roundf(r) - 2.0, qa(COL_CORE, 0.85 * al), 1, false, hole)
				var nr: int = 8 if t == 3 else 12
				var pts: PackedVector2Array = PackedVector2Array()
				for k2 in nr:
					var a2: float = TAU * float(k2) / float(nr) + float(idx) * 0.37
					var u: Vector2 = Vector2.from_angle(a2)
					pts.append(K.rndv(cc + u * (r + 1.0)))
					pts.append(K.rndv(cc + u * (r + 3.0 + 4.0 * life)))
				rb.lines(pts, qa(COL_GOLD_HI, al), 1.0, hole)
			if t >= 4 and not _lean:
				rb.ring(cc, roundf(r) + 5.0, qa(COL_CORE, 0.45 * al), 1, false, hole)
		M_SMALL:
			# 작은 물체: 둘레(r+2)를 도는 반짝 1~3개(단계 1: 1px 점 1개 · 2: 십자 2개 · 3+: 십자 3개 + 흰 심) — 괄호 모양 고리는 표적처럼 읽혀 뺐다.
			var al2: float = fxa * life
			if al2 <= 0.02:
				return
			var ng: int = 1 if t <= 1 else (2 if t == 2 else 3)
			for k3 in ng:
				var a3: float = at * 4.0 + TAU * float(k3) / float(ng) + float(idx) * 0.9
				var q3: Vector2 = K.rndv(cc + Vector2.from_angle(a3) * (r + 2.0))
				if t <= 1:
					if not hole.has_point(q3):
						draw_rect(Rect2(q3, Vector2(1, 1)), Color(col, 0.9 * al2))
				else:
					_glint(q3, COL_GOLD_HI, t, al2, hole)
			if t >= 3 and not hole.has_point(cc):
				draw_rect(Rect2(cc - Vector2(1, 1), Vector2(2, 2)), Color(COL_CORE, al2))


## 반짝(3px 십자, 단계 3+ 5px + 흰 심).
func _glint(q: Vector2, col: Color, t: int, fxa: float, hole: Rect2) -> void:
	if hole.has_point(q):
		return
	var s: float = 1.0 if t < 3 else 2.0
	draw_rect(Rect2(q + Vector2(-s, 0), Vector2(s * 2.0 + 1.0, 1)), Color(col, 0.9 * fxa))
	draw_rect(Rect2(q + Vector2(0, -s), Vector2(1, s * 2.0 + 1.0)), Color(col, 0.9 * fxa))
	if t >= 3:
		draw_rect(Rect2(q, Vector2(1, 1)), COL_CORE)


## 호(베기): 단계 0 무구 색 1px 호 옅게(여운 잔상, M3-G2), 1 무구 색 바깥 호 r+2, 2+ 금 밝음 테(r+1), 3+ 흰 심(r−1)·호 끝 불티, 4 바깥 r+5 메아리.
func _draw_arc(c: Vector2, r: float, a0: float, a1: float, t: int, life: float, col: Color, fxa: float, hole: Rect2) -> void:
	var al: float = life * fxa
	if al <= 0.02:
		return
	var cc: Vector2 = K.rndv(c)
	var seg_n: int = clampi(int((a1 - a0) * r / 6.0), 6, 48)
	var rr: float = roundf(r)
	if t <= 0:
		rb.arc(cc, rr + 1.0, a0, a1, seg_n, qa(col, 0.4 * al), false, hole)
		return
	if t == 1:
		rb.arc(cc, rr + 2.0, a0, a1, seg_n, qa(col, 0.7 * al), false, hole)
		return
	rb.arc(cc, rr + 1.0, a0, a1, seg_n, qa(COL_GOLD_HI if col != K.COL_HANJI else K.COL_BAEK, al), false, hole, false, 2.0 if (t >= 3 and not _lean) else 1.0)
	if t >= 3:
		rb.arc(cc, rr - 1.0, a0, a1, seg_n, qa(COL_CORE, 0.9 * al), false, hole)
		var pts: PackedVector2Array = PackedVector2Array()
		for a: float in [a0, a1, (a0 + a1) * 0.5]:
			var u: Vector2 = Vector2.from_angle(a)
			pts.append(K.rndv(cc + u * (rr + 2.0)))
			pts.append(K.rndv(cc + u * (rr + 6.0 + 4.0 * life)))
		rb.lines(pts, qa(COL_GOLD_HI, al), 1.0, hole)
	if t >= 4 and not _lean:
		rb.arc(cc, rr + 5.0, a0, a1, seg_n, qa(COL_CORE, 0.5 * al), false, hole)


## 선분(찌르기·빛줄기·길베 천): 단계 0 찌르기만 양옆 무구 색 1px 옅게(여운 잔상, M3-G2), 1 끝 반짝, 2+ 양옆 금 밝음 1px,
## 3+ 가운데 흰 심 + 끝 불꽃, 4 폭 +2 바깥 메아리.
func _draw_seg(a: Vector2, b: Vector2, w: float, t: int, life: float, col: Color, fxa: float, hole: Rect2, after0: bool = false) -> void:
	if t <= 0 and not after0:
		return
	var al: float = life * fxa
	if al <= 0.02:
		return
	var d: Vector2 = (b - a).normalized()
	var nrm: Vector2 = Vector2(-d.y, d.x)
	var hw: float = roundf(w * 0.5) + 1.0
	if t <= 0:
		rb.lines(PackedVector2Array([K.rndv(a + nrm * hw), K.rndv(b + nrm * hw), K.rndv(a - nrm * hw), K.rndv(b - nrm * hw)]), qa(col, 0.35 * al), 1.0, hole)
		return
	if t == 1:
		# M3-G2: 단계 1 도 찌르기·빛줄기 판정 폭 양옆에 무구 색 1px(여운 동안 쓸고 간 띠가 보이게 — 예전엔 끝 반짝만)
		rb.lines(PackedVector2Array([K.rndv(a + nrm * hw), K.rndv(b + nrm * hw), K.rndv(a - nrm * hw), K.rndv(b - nrm * hw)]), qa(col, 0.6 * al), 1.0, hole)
	if t >= 2:
		var pts: PackedVector2Array = PackedVector2Array([K.rndv(a + nrm * hw), K.rndv(b + nrm * hw), K.rndv(a - nrm * hw), K.rndv(b - nrm * hw)])
		if t >= 4 and not _lean:
			pts.append_array(PackedVector2Array([K.rndv(a + nrm * (hw + 2.0)), K.rndv(b + nrm * (hw + 2.0)), K.rndv(a - nrm * (hw + 2.0)), K.rndv(b - nrm * (hw + 2.0))]))
		rb.lines(pts, qa(COL_GOLD_HI if col != K.COL_HANJI else K.COL_BAEK, al), 1.0, hole)
	if t >= 3:
		rb.lines(PackedVector2Array([K.rndv(a), K.rndv(b)]), qa(COL_CORE, 0.9 * al), 1.0, hole)
	_glint(K.rndv(b), COL_GOLD_HI if t >= 2 else col, t, fxa * life, hole)


func _draw_sparks(at: float, hole: Rect2) -> void:
	_sp_lines.resize(0)
	_sp_cols.resize(0)
	# 살아 있는 불티만(M4-P2): 고리 버퍼는 _sp_head 앞에서부터 거꾸로 갈수록 오래된 것(시작 시각이 줄어든다) — 수명 넘은 첫 칸에서 멈춘다.
	# 그린 순서는 예전처럼 칸 번호 오름차순(0..head-1, 그다음 감긴 끝 칸들). 연출 시계는 틱 경계에서 1틱 안쪽으로 되돌 수 있어 여유 0.05초.
	var live: int = 0
	while live < SP_CAP:
		var j: int = (_sp_head - 1 - live + SP_CAP) % SP_CAP
		if at - sp_t0[j] > SP_LIFE + 0.05:
			break
		live += 1
	if live <= 0:
		return
	if live <= _sp_head:
		_sparks_range(_sp_head - live, _sp_head, at, hole)
	else:
		_sparks_range(0, _sp_head, at, hole)
		_sparks_range(SP_CAP - (live - _sp_head), SP_CAP, at, hole)
	if not _sp_lines.is_empty():
		draw_multiline_colors(_sp_lines, _sp_cols, 1.0)


func _sparks_range(i0: int, i1: int, at: float, hole: Rect2) -> void:
	for i in range(i0, i1):
		var age: float = at - sp_t0[i]
		if age < 0.0 or age > SP_LIFE:
			continue
		var u: float = age / SP_LIFE
		var v: Vector2 = sp_vel[i]
		var q: Vector2 = sp_pos[i] + v * age * (1.0 - 0.5 * u)
		if hole.has_point(q):
			continue
		var tl: Vector2 = v.normalized() * (2.0 + 3.0 * (1.0 - u))
		_sp_lines.append(K.rndv(q - tl))
		_sp_lines.append(K.rndv(q))
		_sp_cols.append(Color(sp_col[i], 1.0 - u * u))


# ─── 덮음 측정(vis_probe) ─────────────────────────────────────────────

const GRID: float = 8.0
var _grid: PackedByteArray = PackedByteArray()


## 화면 사각형(월드 좌표) 안에서 [각 모양 덮음 합 / 화면 넓이(상한 1), 합집합 / 화면 넓이]. 지금 begin()~ 으로 쌓인 모양 + 추가 모양(내 탄).
func measure(view: Rect2, x_c: PackedVector3Array = PackedVector3Array(), x_s: PackedFloat32Array = PackedFloat32Array()) -> Vector2:
	var gw: int = int(ceilf(view.size.x / GRID))
	var gh: int = int(ceilf(view.size.y / GRID))
	_grid.resize(gw * gh)
	_grid.fill(0)
	var sum: int = 0
	# 보이는 것만(M3 반복 2): 한 번 친 모양의 여운은 잔상 α ≥ vis_min_a 동안만 센다(counts)
	# 한 번 친 원·부채꼴은 붓 자국 동심 가닥이 덮는 띠(wake_r_in ~ r)만 — 큰 파동 안쪽 빈 원판은 세지 않는다
	for i in c_n:
		if counts(c_age[i], c_life[i]):
			var rin: float = wake_r_in(c_r[i], false) if (c_age[i] >= 0.0 and c_m[i] == M_PULSE) else 0.0
			sum += _mark_circle(view, gw, gh, c_pos[i], c_r[i], 0.0, TAU, false, rin)
	for i2 in a_n:
		if counts(a_age[i2], a_life[i2]):
			var rin2: float = wake_r_in(a_r[i2], true) if a_age[i2] >= 0.0 else 0.0
			sum += _mark_circle(view, gw, gh, a_pos[i2], a_r[i2], a_a0[i2], a_a1[i2], true, rin2)
	for i3 in s_n:
		if counts_seg(s_age[i3], s_life[i3], s_after[i3] != 0):
			sum += _mark_seg(view, gw, gh, s_a[i3], s_b[i3], s_w[i3])
	for cb: PackedVector3Array in [m_c, x_c]:
		for v: Vector3 in cb:
			sum += _mark_circle(view, gw, gh, Vector2(v.x, v.y), v.z, 0.0, TAU, false)
	for sb: PackedFloat32Array in [m_s, x_s]:
		for k in sb.size() / 5:
			var o: int = k * 5
			sum += _mark_seg(view, gw, gh, Vector2(sb[o], sb[o + 1]), Vector2(sb[o + 2], sb[o + 3]), sb[o + 4])
	var uni: int = 0
	for b: int in _grid:
		uni += b
	var tot: float = float(gw * gh)
	return Vector2(minf(1.0, float(sum) / tot), float(uni) / tot)


func _mark_circle(view: Rect2, gw: int, gh: int, c: Vector2, r: float, a0: float, a1: float, sector: bool, r_in: float = 0.0) -> int:
	var x0: int = clampi(int(floorf((c.x - r - view.position.x) / GRID)), 0, gw)
	var x1: int = clampi(int(ceilf((c.x + r - view.position.x) / GRID)), 0, gw)
	var y0: int = clampi(int(floorf((c.y - r - view.position.y) / GRID)), 0, gh)
	var y1: int = clampi(int(ceilf((c.y + r - view.position.y) / GRID)), 0, gh)
	var n: int = 0
	var r2: float = r * r
	var ri2: float = r_in * r_in
	var mid: float = (a0 + a1) * 0.5
	var half: float = (a1 - a0) * 0.5
	for gy in range(y0, y1):
		for gx in range(x0, x1):
			var q: Vector2 = view.position + Vector2((float(gx) + 0.5) * GRID, (float(gy) + 0.5) * GRID)
			var d: Vector2 = q - c
			var dl: float = d.length_squared()
			if dl > r2 or dl < ri2:
				continue
			if sector and absf(wrapf(d.angle() - mid, -PI, PI)) > half:
				continue
			n += 1
			_grid[gy * gw + gx] = 1
	return n


func _mark_seg(view: Rect2, gw: int, gh: int, a: Vector2, b: Vector2, w: float) -> int:
	var hw: float = w * 0.5
	var lo: Vector2 = Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(hw, hw)
	var hi: Vector2 = Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(hw, hw)
	var x0: int = clampi(int(floorf((lo.x - view.position.x) / GRID)), 0, gw)
	var x1: int = clampi(int(ceilf((hi.x - view.position.x) / GRID)), 0, gw)
	var y0: int = clampi(int(floorf((lo.y - view.position.y) / GRID)), 0, gh)
	var y1: int = clampi(int(ceilf((hi.y - view.position.y) / GRID)), 0, gh)
	var n: int = 0
	var ab: Vector2 = b - a
	var l2: float = maxf(ab.length_squared(), 0.0001)
	for gy in range(y0, y1):
		for gx in range(x0, x1):
			var q: Vector2 = view.position + Vector2((float(gx) + 0.5) * GRID, (float(gy) + 0.5) * GRID)
			# 평평한 끝(재설계 M3-G2): 굵은 선(draw_line·RingBatch)은 끝이 둥글지 않다 — 끝 반원을 세면 이어진 토막(획·궤적 호)의
			# 이음매마다 같은 칸을 두 번 더해 합(atk_cover)이 부풀었다(넋전 궤적 Lv8 33%). 선분 사이 투영 0..1 만 센다.
			var tt: float = (q - a).dot(ab) / l2
			if tt < 0.0 or tt > 1.0:
				continue
			if q.distance_squared_to(a + ab * tt) > hw * hw:
				continue
			n += 1
			_grid[gy * gw + gx] = 1
	return n
