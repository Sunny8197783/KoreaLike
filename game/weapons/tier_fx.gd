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
var s_n: int = 0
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
	for a: String in ["c_r", "c_life", "a_r", "a_a0", "a_a1", "a_life", "s_w", "s_life"]:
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
	sp_pos.resize(SP_CAP)
	sp_vel.resize(SP_CAP)
	sp_t0.resize(SP_CAP)
	sp_t0.fill(-100.0)
	sp_col.resize(SP_CAP)
	rb = RingBatch.new(self)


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


func mcircle(c: Vector2, r: float) -> void:
	if m_c.size() < M_CAP and r >= 1.0:
		m_c.append(Vector3(c.x, c.y, r))


func mseg(a: Vector2, b: Vector2, w: float) -> void:
	if m_s.size() < M_CAP * 5:
		m_s.append_array(PackedFloat32Array([a.x, a.y, b.x, b.y, maxf(1.0, w)]))


func circle(c: Vector2, r: float, tier: int, col: Color, mode: int = M_AREA, life: float = 1.0) -> void:
	if c_n >= CAP or r < 1.0:
		return
	c_pos[c_n] = c
	c_r[c_n] = r
	c_t[c_n] = tier
	c_m[c_n] = mode
	c_life[c_n] = clampf(life, 0.0, 1.0)
	c_col[c_n] = col
	c_n += 1


func arc(c: Vector2, r: float, a0: float, a1: float, tier: int, col: Color, life: float = 1.0) -> void:
	if a_n >= CAP or r < 1.0:
		return
	a_pos[a_n] = c
	a_r[a_n] = r
	a_a0[a_n] = a0
	a_a1[a_n] = a1
	a_t[a_n] = tier
	a_life[a_n] = clampf(life, 0.0, 1.0)
	a_col[a_n] = col
	a_n += 1


func seg(a: Vector2, b: Vector2, w: float, tier: int, col: Color, life: float = 1.0) -> void:
	if s_n >= CAP or a.distance_squared_to(b) < 1.0:
		return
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
		_sp_budget = 12 if WeaponBase.fx_crowd() else 24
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

func _process(_d: float) -> void:
	queue_redraw()


func _draw() -> void:
	if Game.player == null:
		return
	var p: Player = Game.player as Player
	var hole: Rect2 = Rect2(K.rndv(p.render_pos if p != null else Vector2.ZERO) + Vector2(-16, -42), Vector2(32, 48))
	var at: float = Game.anim_time()
	var fxa: float = WeaponBase.fx_alpha()
	var crowd: bool = WeaponBase.fx_crowd()
	for i in c_n:
		_draw_circle(c_pos[i], c_r[i], c_t[i], c_m[i], c_life[i], c_col[i], at, fxa, crowd, hole, i)
	for i2 in a_n:
		_draw_arc(a_pos[i2], a_r[i2], a_a0[i2], a_a1[i2], a_t[i2], a_life[i2], a_col[i2], fxa, hole)
	for i3 in s_n:
		_draw_seg(s_a[i3], s_b[i3], s_w[i3], s_t[i3], s_life[i3], s_col[i3], fxa, hole)
	rb.flush(self)
	_draw_sparks(at, hole)


## 상시 원: 테를 도는 반짝 혜성(단계 1: 2개 · 2: 3 · 3: 4 · 4: 6, 큰 원일수록 +1) — 고리는 더 늘리지 않는다(고리 정리 원칙).
## 순간 원(파동): 단계 2+ 금 밝음 테, 3+ 안쪽 흰 심 1px + 바깥 불티 8가닥, 4 바깥 r+5 메아리.
## 작은 물체: 단계 1+ 둘레 반짝 고리(r+2), 3+ 흰 심 점.
func _draw_circle(c: Vector2, r: float, t: int, m: int, life: float, col: Color, at: float, fxa: float, crowd: bool, hole: Rect2, idx: int) -> void:
	if t <= 0:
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
				rb.ring(cc, roundf(r), qa(COL_GOLD_HI if col != K.COL_HANJI else K.COL_BAEK, al), 2 if t >= 3 else 1, false, hole)
			else:
				rb.dotted(cc, roundf(r), qa(col, 0.6 * al), 3, at, -1, hole)
			if t >= 3:
				rb.ring(cc, roundf(r) - 2.0, qa(COL_CORE, 0.85 * al), 1, false, hole)
				var nr: int = 8 if t == 3 else 12
				var pts: PackedVector2Array = PackedVector2Array()
				for k2 in nr:
					var a2: float = TAU * float(k2) / float(nr) + float(idx) * 0.37
					var u: Vector2 = Vector2.from_angle(a2)
					pts.append(K.rndv(cc + u * (r + 1.0)))
					pts.append(K.rndv(cc + u * (r + 3.0 + 4.0 * life)))
				rb.lines(pts, qa(COL_GOLD_HI, al), 1.0, hole)
			if t >= 4:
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


## 호(베기): 단계 1 무구 색 바깥 호 r+2, 2+ 금 밝음 테(r+1), 3+ 흰 심(r−1)·호 끝 불티, 4 바깥 r+5 메아리.
func _draw_arc(c: Vector2, r: float, a0: float, a1: float, t: int, life: float, col: Color, fxa: float, hole: Rect2) -> void:
	if t <= 0:
		return
	var al: float = life * fxa
	if al <= 0.02:
		return
	var cc: Vector2 = K.rndv(c)
	var seg_n: int = clampi(int((a1 - a0) * r / 6.0), 6, 48)
	var rr: float = roundf(r)
	if t == 1:
		rb.arc(cc, rr + 2.0, a0, a1, seg_n, qa(col, 0.7 * al), false, hole)
		return
	rb.arc(cc, rr + 1.0, a0, a1, seg_n, qa(COL_GOLD_HI if col != K.COL_HANJI else K.COL_BAEK, al), false, hole, false, 2.0 if t >= 3 else 1.0)
	if t >= 3:
		rb.arc(cc, rr - 1.0, a0, a1, seg_n, qa(COL_CORE, 0.9 * al), false, hole)
		var pts: PackedVector2Array = PackedVector2Array()
		for a: float in [a0, a1, (a0 + a1) * 0.5]:
			var u: Vector2 = Vector2.from_angle(a)
			pts.append(K.rndv(cc + u * (rr + 2.0)))
			pts.append(K.rndv(cc + u * (rr + 6.0 + 4.0 * life)))
		rb.lines(pts, qa(COL_GOLD_HI, al), 1.0, hole)
	if t >= 4:
		rb.arc(cc, rr + 5.0, a0, a1, seg_n, qa(COL_CORE, 0.5 * al), false, hole)


## 선분(찌르기·빛줄기·길베 천): 단계 1 끝 반짝, 2+ 양옆 금 밝음 1px, 3+ 가운데 흰 심 + 끝 불꽃, 4 폭 +2 바깥 메아리.
func _draw_seg(a: Vector2, b: Vector2, w: float, t: int, life: float, col: Color, fxa: float, hole: Rect2) -> void:
	if t <= 0:
		return
	var al: float = life * fxa
	if al <= 0.02:
		return
	var d: Vector2 = (b - a).normalized()
	var nrm: Vector2 = Vector2(-d.y, d.x)
	var hw: float = roundf(w * 0.5) + 1.0
	if t >= 2:
		var pts: PackedVector2Array = PackedVector2Array([K.rndv(a + nrm * hw), K.rndv(b + nrm * hw), K.rndv(a - nrm * hw), K.rndv(b - nrm * hw)])
		if t >= 4:
			pts.append_array(PackedVector2Array([K.rndv(a + nrm * (hw + 2.0)), K.rndv(b + nrm * (hw + 2.0)), K.rndv(a - nrm * (hw + 2.0)), K.rndv(b - nrm * (hw + 2.0))]))
		rb.lines(pts, qa(COL_GOLD_HI if col != K.COL_HANJI else K.COL_BAEK, al), 1.0, hole)
	if t >= 3:
		rb.lines(PackedVector2Array([K.rndv(a), K.rndv(b)]), qa(COL_CORE, 0.9 * al), 1.0, hole)
	_glint(K.rndv(b), COL_GOLD_HI if t >= 2 else col, t, fxa * life, hole)


func _draw_sparks(at: float, hole: Rect2) -> void:
	_sp_lines.resize(0)
	_sp_cols.resize(0)
	for i in SP_CAP:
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
	if not _sp_lines.is_empty():
		draw_multiline_colors(_sp_lines, _sp_cols, 1.0)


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
	for i in c_n:
		sum += _mark_circle(view, gw, gh, c_pos[i], c_r[i], 0.0, TAU, false)
	for i2 in a_n:
		sum += _mark_circle(view, gw, gh, a_pos[i2], a_r[i2], a_a0[i2], a_a1[i2], true)
	for i3 in s_n:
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


func _mark_circle(view: Rect2, gw: int, gh: int, c: Vector2, r: float, a0: float, a1: float, sector: bool) -> int:
	var x0: int = clampi(int(floorf((c.x - r - view.position.x) / GRID)), 0, gw)
	var x1: int = clampi(int(ceilf((c.x + r - view.position.x) / GRID)), 0, gw)
	var y0: int = clampi(int(floorf((c.y - r - view.position.y) / GRID)), 0, gh)
	var y1: int = clampi(int(ceilf((c.y + r - view.position.y) / GRID)), 0, gh)
	var n: int = 0
	var r2: float = r * r
	var mid: float = (a0 + a1) * 0.5
	var half: float = (a1 - a0) * 0.5
	for gy in range(y0, y1):
		for gx in range(x0, x1):
			var q: Vector2 = view.position + Vector2((float(gx) + 0.5) * GRID, (float(gy) + 0.5) * GRID)
			var d: Vector2 = q - c
			if d.length_squared() > r2:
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
			var tt: float = clampf((q - a).dot(ab) / l2, 0.0, 1.0)
			if q.distance_squared_to(a + ab * tt) > hw * hw:
				continue
			n += 1
			_grid[gy * gw + gx] = 1
	return n
