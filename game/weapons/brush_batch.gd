extends RefCounted
## (class_name 없음: 새 전역 클래스는 --import 로 캐시를 고쳐야 해서, 쓰는 쪽이 preload 상수 BrushBatch 로 부른다.)
## 붓 획 묶음(렌더 전용, 재설계 M3 반복 2 — docs/redesign/04 §6 '획: 시작이 굵고 끝이 가늘다 · 흰 심 → 금/적 → 사라짐'). 소유: combat.
## 내 공격이 '내 붓 힘'으로 읽히게: 넓은 자리(쓸고 간 띠)는 옅은 금 → 한지 갈필 가닥(α ≤ body_a), 붉음·흰빛은 머리의 가는 심(1~2px)에만.
## 한 점이 지나간 뒤 vis_s(0.35초) 안에 획은 한지 잔상(α ≤ after_a)까지 내려가고, 그 뒤로는 잔상 가닥(가운데 셋)만 남는다.
## 가닥은 길이·자리가 고르지 않고(고정 해시) 군데군데 끊기며(갈필) 조금 휜다 — 한 점으로 모이는 곧은 쐐기 면이 되지 않게.
## 그리기: 1px·2px 두 묶음의 선분 목록(두 점 + 선분 색 하나)으로 모았다가 flush 에서 층마다 묶음 둘(draw_multiline_colors).
##   GDScript 는 선분마다 점 둘·색 하나만 적는다(삼각형은 엔진이 만든다) — 9:00 무구 층 그리기 예산(≤ 0.8ms, M3 반복 2) 때문.
##   알파를 자르지 않는다(RingBatch 처럼 색 칸으로 묶지 않는다 — 옅은 α 를 ⅓ 단위로 올려 붉은 면이 되던 원인).
## 측정(measure_*): 같은 중심선·같은 나이 곡선에서 보이는(α ≥ vis_min_a) 토막만 TierFx.mseg 로 넣는다 — atk_cover 는 보이는 것만 센다.
##   폭은 가닥이 실제로 덮는 만큼(cover_w): 가닥 수 × 8px(측정 칸) 이하, 잔상 단계(나이 > vis_s)는 가운데 셋 폭(머리 폭의 AFTER_W) 이하.
## 값: data/weapons.json globals.cover_budget.brush(없으면 아래 기본값). 시뮬·난수 무관(가닥 무늬는 seed 해시).

const COL_PALE_GOLD: Color = Color(0.96, 0.89, 0.70)      # 옅은 금(#f5e3b3 — 금 밝음 #ffe9a8 과 한지 #e9dcc0 사이, 채도 낮음)
const COL_HANJI: Color = Color(233.0 / 255.0, 220.0 / 255.0, 192.0 / 255.0)
const COL_CORE: Color = Color(1.0, 250.0 / 255.0, 240.0 / 255.0)
const COL_GOLD_HI: Color = Color(1.0, 233.0 / 255.0, 168.0 / 255.0)
const COL_RED_HI: Color = Color(228.0 / 255.0, 96.0 / 255.0, 79.0 / 255.0)
## 가닥 표(가운데가 가장 길고 밝다). 자리는 고르지 않게 — 자로 그은 줄무늬가 되지 않게. 시작(머리에서 늦게 붙는 털)도 조금씩 다르다.
const ST_LEN: PackedFloat32Array = [1.0, 0.82, 0.9, 0.66, 0.86, 0.58, 0.76]
const ST_OFF: PackedFloat32Array = [0.0, 0.42, -0.34, 0.8, -0.74, 0.18, -0.56]
const ST_A: PackedFloat32Array = [1.0, 0.8, 0.88, 0.62, 0.78, 0.7, 0.74]
const ST_S0: PackedFloat32Array = [0.0, 0.04, 0.02, 0.1, 0.06, 0.03, 0.08]
const AFTER_N: int = 3                     # 잔상 단계 가닥 수(가운데 셋)
const AFTER_W: float = 0.6                 # 잔상 단계 측정 폭(머리 폭 비) — 가운데 셋이 ±0.25 폭 + 선 굵기
const CAP_SEG: int = 6000                  # 한 묶음 한 프레임 선분 상한(넘으면 그 획은 버림)

# 값(첫 획에서 한 번 읽는다 — 획마다 사전 조회를 하지 않게)
static var _ld: bool = false
static var c_body: float = 0.15
static var c_after: float = 0.07
static var c_vis: float = 0.35
static var c_vmin: float = 0.05
static var c_fade_k: float = 0.35
static var c_core_s: float = 0.16
static var c_core_t: float = 0.02
static var c_gap: float = 0.2
static var c_strand_px: float = 6.0
static var c_seg_px: float = 24.0
static var c_tail_soft: float = 0.2

# 출력: 1px · 2px 선분 목록(점 2개 + 색 1개)
var _l1: PackedVector2Array = PackedVector2Array()
var _c1: PackedColorArray = PackedColorArray()
var _n1: int = 0
var _l2: PackedVector2Array = PackedVector2Array()
var _c2: PackedColorArray = PackedColorArray()
var _n2: int = 0
var stat_seg: int = 0                       # 지난 flush 선분 수(디버그)
## 화면(월드 좌표, 여유 포함): 이 밖의 획은 건너뛴다. WeaponManager 가 프레임마다 넣는다(빈 사각형 = 거르지 않음).
var view: Rect2 = Rect2()

# 다시 쓰는 작업 배열(획마다 새로 만들지 않는다): 점 · 나이 · 길이 비 · 법선 · 몸통 색(α 포함)
var _rp: PackedVector2Array = PackedVector2Array()
var _rt: PackedFloat32Array = PackedFloat32Array()
var _rs: PackedFloat32Array = PackedFloat32Array()
var _rn: PackedVector2Array = PackedVector2Array()
var _rc: PackedColorArray = PackedColorArray()
var _rw: PackedVector2Array = PackedVector2Array()
var _acc: PackedFloat32Array = PackedFloat32Array()


static func _load() -> void:
	_ld = true
	var k: String = "globals.cover_budget.brush."
	c_body = minf(0.16, Data.num("weapons", k + "body_a", 0.15))
	c_after = minf(0.08, Data.num("weapons", k + "after_a", 0.07))
	c_vis = minf(0.35, Data.num("weapons", k + "vis_s", 0.35))
	c_vmin = Data.num("weapons", k + "vis_min_a", 0.05)
	c_fade_k = Data.num("weapons", k + "fade_k", 0.35)
	c_core_s = Data.num("weapons", k + "core_s", 0.16)
	c_core_t = Data.num("weapons", k + "core_s_tier", 0.02)
	c_gap = Data.num("weapons", k + "gap", 0.2)
	c_strand_px = maxf(2.0, Data.num("weapons", k + "strand_px", 6.0))
	c_seg_px = maxf(6.0, Data.num("weapons", k + "seg_px", 24.0))
	c_tail_soft = maxf(0.01, Data.num("weapons", k + "tail_soft", 0.2))


static func body_a() -> float:
	if not _ld:
		_load()
	return c_body


static func after_a() -> float:
	if not _ld:
		_load()
	return c_after


static func vis_s() -> float:
	if not _ld:
		_load()
	return c_vis


static func vis_min_a() -> float:
	if not _ld:
		_load()
	return c_vmin


## 나이 tau(초)의 몸통 알파: 0 → vis_s 동안 body_a → after_a(옅은 금 → 한지), 그 뒤 잔상 after_a 를 버티다 tau_end 앞 fade_k 구간에서 0.
static func prof_a(tau: float, tau_end: float) -> float:
	if not _ld:
		_load()
	if tau <= c_vis:
		return lerpf(c_body, c_after, clampf(tau / c_vis, 0.0, 1.0))
	if tau >= tau_end:
		return 0.0
	var f0: float = lerpf(tau_end, c_vis, c_fade_k)            # 잔상 끝 fade_k 비율에서 사라지기 시작
	return c_after * clampf((tau_end - tau) / maxf(0.001, tau_end - f0), 0.0, 1.0)


## 꼬리 끝 부드럽게(획 길이 마지막 tail_soft 비율): 시작점(손)에 모이는 뾰족한 끝이 남지 않게.
static func _end_k(s: float) -> float:
	return clampf((1.0 - s) / c_tail_soft, 0.0, 1.0)


static func _h(x: int) -> int:
	x = ((x >> 16) ^ x) * 0x45d9f3b
	x = ((x >> 16) ^ x) * 0x45d9f3b
	x = (x >> 16) ^ x
	return x & 0x7fffffff


func begin() -> void:
	_n1 = 0
	_n2 = 0


func flush(ci: CanvasItem) -> void:
	stat_seg = _n1 + _n2
	if _n1 + _n2 <= 0:
		return
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)   # 앞선 그리기(시트 회전 등)가 남긴 변환에 끌려가지 않게
	if _n2 > 0:
		ci.draw_multiline_colors(_l2.slice(0, _n2 * 2), _c2.slice(0, _n2), 2.0)
	if _n1 > 0:
		ci.draw_multiline_colors(_l1.slice(0, _n1 * 2), _c1.slice(0, _n1), 1.0)
	_n1 = 0
	_n2 = 0


## 선분 하나(굵기 1px / 2px 묶음). 자리가 모자라면 늘린다.
func _s1(a: Vector2, b: Vector2, c: Color) -> void:
	var n: int = _n1
	if n >= _c1.size():
		if n >= CAP_SEG:
			return
		_c1.resize(mini(CAP_SEG, n + 3072))
		_l1.resize(_c1.size() * 2)
	_l1[n * 2] = a
	_l1[n * 2 + 1] = b
	_c1[n] = c
	_n1 = n + 1


func _s2(a: Vector2, b: Vector2, c: Color) -> void:
	var n: int = _n2
	if n >= _c2.size():
		if n >= CAP_SEG:
			return
		_c2.resize(mini(CAP_SEG, n + 2048))
		_l2.resize(_c2.size() * 2)
	_l2[n * 2] = a
	_l2[n * 2 + 1] = b
	_c2[n] = c
	_n2 = n + 1


## 가닥 수(머리 폭 w0): strand_px 마다 하나 + 1, 1~7.
static func strands(w0: float) -> int:
	return clampi(int(roundf(w0 / c_strand_px)) + 1, 1, ST_OFF.size())


## 보이는 단계 측정 폭: 가닥 사이가 측정 칸(8px)보다 벌어지면 칸이 비므로 가닥 수 × 8px 까지만.
static func cover_w(w: float, after: bool) -> float:
	var ns: int = mini(strands(w), AFTER_N) if after else strands(w)
	return minf(w * (AFTER_W if after else 1.0), float(ns) * 8.0)


## 토막 수(획 길이 tot): seg_px 마다 하나, 2~6(그리기 예산 — 휨은 토막 사이 직선이어도 칸 단위로 충분).
static func _seg_n(tot: float) -> int:
	return clampi(int(tot / c_seg_px), 2, 6)


## 중심선(머리 → 꼬리)을 m 토막으로 고르게 다시 나눈다(+ 휨). _rp 점 · _rt 나이 · _rs 길이 비 · _rn 법선.
func _resample(line: PackedVector2Array, tau: PackedFloat32Array, m: int, bow: float, tot: float) -> void:
	var n: int = line.size()
	_rp.resize(m + 1)
	_rt.resize(m + 1)
	_rs.resize(m + 1)
	_rn.resize(m + 1)
	var seg: int = 0
	for q in m + 1:
		var d: float = tot * float(q) / float(m)
		while seg < n - 2 and _acc[seg + 1] < d:
			seg += 1
		var l0: float = _acc[seg]
		var l1: float = _acc[seg + 1]
		var u: float = clampf((d - l0) / (l1 - l0), 0.0, 1.0) if l1 > l0 else 0.0
		_rp[q] = line[seg].lerp(line[seg + 1], u)
		_rt[q] = lerpf(tau[seg], tau[seg + 1], u)
		_rs[q] = float(q) / float(m)
	for q2 in m + 1:
		var dd: Vector2 = _rp[mini(q2 + 1, m)] - _rp[maxi(q2 - 1, 0)]
		_rn[q2] = Vector2(-dd.y, dd.x).normalized() if dd.length_squared() > 0.0001 else Vector2.UP
	if absf(bow) > 0.001:
		for q3 in m + 1:
			_rp[q3] += _rn[q3] * (bow * tot * sin(PI * _rs[q3]))


## 곧은 획(머리 p → 뒤 방향 d, 길이 ln): 배열을 만들지 않고 바로 m 토막으로. 나이는 머리 t0 → 꼬리 t0 + ln/sp.
func _straight(p: Vector2, d: Vector2, ln: float, t0: float, sp: float, m: int, bow: float) -> void:
	_rp.resize(m + 1)
	_rt.resize(m + 1)
	_rs.resize(m + 1)
	_rn.resize(m + 1)
	var nr: Vector2 = Vector2(-d.y, d.x)
	var dt: float = ln / maxf(1.0, sp)
	for q in m + 1:
		var s: float = float(q) / float(m)
		_rp[q] = p + d * (ln * s) + nr * (bow * ln * sin(PI * s))
		_rt[q] = t0 + dt * s
		_rs[q] = s
		_rn[q] = nr


## 호 획(공전체 꼬리): 가운데 c, 반경 r, 머리 각 a_head 에서 뒤로 span(rad), 나이는 머리 t0 → 꼬리 t0 + span/om. 배열을 만들지 않는다.
func stroke_arc(c: Vector2, r: float, a_head: float, span: float, t0: float, om: float, tau_end: float, w0: float, k_tail: float,
		red: bool, tier: int, seed: int, hole: Rect2, fxa: float, core_k: float = 1.0) -> void:
	var tot: float = r * span
	if tot < 2.0 or fxa <= 0.01 or _n1 > CAP_SEG - 200:
		return
	if not _ld:
		_load()
	var m: int = _seg_n(tot)
	_rp.resize(m + 1)
	_rt.resize(m + 1)
	_rs.resize(m + 1)
	_rn.resize(m + 1)
	var dt: float = span / maxf(0.1, om)
	for q in m + 1:
		var s: float = float(q) / float(m)
		var u: Vector2 = Vector2.from_angle(a_head - span * s)
		_rp[q] = c + u * r
		_rt[q] = t0 + dt * s
		_rs[q] = s
		_rn[q] = u
	_emit(m, tau_end, w0, k_tail, red, tier, _h(seed), hole, fxa, core_k)


## 호 획 측정(stroke_arc 와 같은 곡선): 4토막 현(chord)으로, 보이는 토막만.
static func measure_arc(fp: TierFx, c: Vector2, r: float, a_head: float, span: float, t0: float, om: float, tau_end: float, w0: float,
		k_tail: float) -> void:
	if r * span < 2.0 or not fp.record_m:
		return
	var vm: float = vis_min_a()
	var dt: float = span / maxf(0.1, om)
	for j in 4:
		var s0: float = float(j) * 0.25
		var sm: float = s0 + 0.125
		var tm: float = t0 + dt * sm
		if prof_a(tm, tau_end) * _end_k(sm) < vm:
			continue
		fp.mseg(c + Vector2.from_angle(a_head - span * s0) * r, c + Vector2.from_angle(a_head - span * (s0 + 0.25)) * r,
			maxf(1.0, cover_w(w0 * lerpf(1.0, k_tail, sm), tm > c_vis)))


## 붓 획 하나. line: 머리 → 꼬리 중심선, tau: 점마다 나이(초, 머리가 가장 작다), tau_end: 이 나이에 사라짐.
## w0 머리 폭(px) → 꼬리 w0×k_tail. red: 붉은 무구(심이 흰 → 금 → 붉음), tier: 시각 단계(4 = 진화·결합: 심 2px·붉음 대신 한지).
## seed: 가닥 끊김·휨 방향 해시. bow: 휨(길이 비, ±는 seed). core_k: 심 세기(0 = 심 없음, 탄이 사라진 잔상은 빨리 줄인다).
func stroke(line: PackedVector2Array, tau: PackedFloat32Array, tau_end: float, w0: float, k_tail: float, red: bool, tier: int,
		seed: int, hole: Rect2, fxa: float, bow: float = 0.0, core_k: float = 1.0) -> void:
	var n0: int = line.size()
	if n0 < 2 or tau.size() != n0 or fxa <= 0.01 or _n1 > CAP_SEG - 200:
		return
	if not _ld:
		_load()
	_acc.resize(n0)
	_acc[0] = 0.0
	var tot: float = 0.0
	for i0 in range(1, n0):
		tot += line[i0].distance_to(line[i0 - 1])
		_acc[i0] = tot
	if tot < 2.0:
		return
	var m: int = _seg_n(tot)
	var hs: int = _h(seed)
	_resample(line, tau, m, bow if (hs & 1) == 0 else -bow, tot)
	_emit(m, tau_end, w0, k_tail, red, tier, hs, hole, fxa, core_k)


## 곧은 붓 획(날리는 무구): 머리 p, 뒤 방향 d(단위), 길이 ln, 머리 나이 t0, 속도 sp(px/s) — 나이는 꼬리로 갈수록 ln/sp 만큼 늘어난다.
func stroke_straight(p: Vector2, d: Vector2, ln: float, t0: float, sp: float, tau_end: float, w0: float, k_tail: float, red: bool,
		tier: int, seed: int, hole: Rect2, fxa: float, bow: float = 0.0, core_k: float = 1.0) -> void:
	if ln < 2.0 or fxa <= 0.01 or _n1 > CAP_SEG - 200 or t0 >= tau_end:
		return
	if view.has_area() and not Rect2(p, Vector2.ZERO).expand(p + d * ln).grow(w0).intersects(view):
		return
	if not _ld:
		_load()
	var m: int = _seg_n(ln)
	var hs: int = _h(seed)
	_straight(p, d, ln, t0, sp, m, bow if (hs & 1) == 0 else -bow)
	_emit(m, tau_end, w0, k_tail, red, tier, hs, hole, fxa, core_k)


## _rp/_rt/_rs/_rn(m 토막)을 가닥·심 선분으로 낸다.
func _emit(m: int, tau_end: float, w0: float, k_tail: float, red: bool, tier: int, hs: int, hole: Rect2, fxa: float, core_k: float) -> void:
	# 점마다 몸통 색(옅은 금 → 한지)·알파(가닥마다 다시 계산하지 않는다)
	_rc.resize(m + 1)
	var any: bool = false
	for q in m + 1:
		var t: float = _rt[q]
		var cc: Color = COL_PALE_GOLD.lerp(COL_HANJI, clampf(t / c_vis, 0.0, 1.0))
		cc.a = prof_a(t, tau_end) * _end_k(_rs[q]) * fxa
		if cc.a > 0.004:
			any = true
		_rc[q] = cc
	var hh: bool = hole.has_area()
	var hg: Rect2 = hole.grow(1.0)
	var gap_n: int = int(c_gap * 1000.0)
	# ── 몸통: 갈필 가닥(옅은 금 → 한지). 잔상 단계(나이 > vis_s)는 가운데 셋만 ──
	if any:
		# 점마다 폭 방향 벡터(법선 × 그 자리 폭) — 가닥마다 곱하기 하나로 자리를 낸다
		_rw.resize(m + 1)
		for q1 in m + 1:
			_rw[q1] = _rn[q1] * (w0 * lerpf(1.0, k_tail, _rs[q1]))
		var ns: int = strands(w0)
		var om: float = 0.01
		for k0 in ns:
			om = maxf(om, absf(ST_OFF[k0]))
		var thick: bool = w0 >= 6.0
		for k in ns:
			var off: float = (ST_OFF[k] / om * 0.46) if ns > 1 else 0.0
			var j_end: int = mini(m, maxi(1, int(roundf(ST_LEN[k] * float(m)))))
			var j_0: int = mini(j_end - 1, int(ST_S0[k] * float(m) + 0.5))
			var wk: float = ST_A[k] * 0.5
			var hk: int = hs + k * 977
			var pa: Vector2 = _rp[j_0] + _rw[j_0] * off
			for j in range(j_0, j_end):
				if k >= AFTER_N and _rt[j] > c_vis:
					break
				var pb: Vector2 = _rp[j + 1] + _rw[j + 1] * off
				var p0: Vector2 = pa
				pa = pb
				if not (k == 0 and j == 0) and ((hk + j * 7919) * 2654435761 & 0x7fffffff) % 1000 < gap_n:
					continue
				var ca: Color = _rc[j]
				var al: float = (ca.a + _rc[j + 1].a) * wk
				if al < 0.004:
					continue
				if hh and hg.has_point((p0 + pb) * 0.5):
					continue
				# 가운데 가닥 앞 절반은 2px(붓을 누른 자리), 나머지는 1px — 꼬리로 갈수록 가늘다
				if k == 0 and thick and _rs[j] < 0.5:
					var n2: int = _n2
					if n2 >= _c2.size():
						if n2 >= CAP_SEG:
							continue
						_c2.resize(mini(CAP_SEG, n2 + 2048))
						_l2.resize(_c2.size() * 2)
					_l2[n2 * 2] = p0
					_l2[n2 * 2 + 1] = pb
					_c2[n2] = Color(ca, al)
					_n2 = n2 + 1
				else:
					var n1: int = _n1
					if n1 >= _c1.size():
						if n1 >= CAP_SEG:
							continue
						_c1.resize(mini(CAP_SEG, n1 + 3072))
						_l1.resize(_c1.size() * 2)
					_l1[n1 * 2] = p0
					_l1[n1 * 2 + 1] = pb
					_c1[n1] = Color(ca, al)
					_n1 = n1 + 1
	# ── 심: 머리의 가는 선(흰 → 금 → 붉음/한지 → 사라짐), 나이 core_s 까지 ──
	if core_k <= 0.01:
		return
	var cs: float = c_core_s + c_core_t * float(tier)
	var wide: bool = tier >= 4 or w0 >= 12.0
	var ck: float = core_k * fxa
	for j2 in m:
		var t0: float = _rt[j2]
		if t0 >= cs:
			break
		var t1: float = _rt[j2 + 1]
		var u2: float = clampf((cs - t0) / maxf(0.0001, t1 - t0), 0.0, 1.0) if t1 > cs else 1.0
		var qa1: Vector2 = _rp[j2]
		var qb1: Vector2 = _rp[j2].lerp(_rp[j2 + 1], u2)
		if hh and hg.has_point((qa1 + qb1) * 0.5):
			continue
		var c2: Color = _core_col((t0 + lerpf(t0, t1, u2)) * 0.5 / cs, red, tier, ck)
		if wide and j2 == 0:
			_s2(qa1, qb1, c2)
		else:
			_s1(qa1, qb1, c2)


## 심 색: 0 흰 심(α0.9) → ⅓ 금 밝음(0.8) → ⅔ 붉은 무구 #e4604f(0.55) / 흰 무구·진화 한지(0.45) → 1 사라짐.
static func _core_col(u: float, red: bool, tier: int, k: float) -> Color:
	var c: Color
	var rd: bool = red and tier < 4
	if u < 0.33:
		c = COL_CORE.lerp(COL_GOLD_HI, u / 0.33)
		c.a = lerpf(0.9, 0.8, u / 0.33)
	elif u < 0.66:
		c = COL_GOLD_HI.lerp(COL_RED_HI if rd else COL_HANJI, (u - 0.33) / 0.33)
		c.a = lerpf(0.8, 0.55 if rd else 0.45, (u - 0.33) / 0.33)
	else:
		c = COL_RED_HI if rd else COL_HANJI
		c.a = lerpf(0.55 if rd else 0.45, 0.0, clampf((u - 0.66) / 0.34, 0.0, 1.0))
	c.a *= k
	return c


## 측정 전용(획과 같은 중심선·폭·나이 곡선): 보이는 토막(몸통 α ≥ vis_min_a)만 선분으로 넣는다. 휨·끊김은 칸(8px)보다 작아 무시.
## k: 획 전체 세기(사라진 탄의 잔상 1 → 0) — 그리기의 fxa 몫(설정 '내 무기 효과' 배율은 빼고). 잔상 단계는 가운데 셋 폭(AFTER_W)만.
static func measure_stroke(fp: TierFx, line: PackedVector2Array, tau: PackedFloat32Array, tau_end: float, w0: float, k_tail: float, k: float = 1.0) -> void:
	var n: int = line.size()
	if n < 2 or tau.size() != n or not fp.record_m:
		return
	var tot: float = 0.0
	var acc: PackedFloat32Array = PackedFloat32Array()
	acc.resize(n)
	for i in range(1, n):
		tot += line[i].distance_to(line[i - 1])
		acc[i] = tot
	if tot < 2.0:
		return
	var vm: float = vis_min_a()
	for j in n - 1:
		var sm: float = (acc[j] + acc[j + 1]) * 0.5 / tot
		var tm: float = (tau[j] + tau[j + 1]) * 0.5
		var a: float = prof_a(tm, tau_end) * _end_k(sm) * k
		if a < vm:
			continue
		fp.mseg(line[j], line[j + 1], maxf(1.0, cover_w(w0 * lerpf(1.0, k_tail, sm), tm > c_vis)))


## 곧은 획 측정(stroke_straight 와 같은 곡선): 머리 p → p + d·ln, 나이 t0 → t0 + ln/sp. 4토막으로 나눠 보이는 토막만.
static func measure_straight(fp: TierFx, p: Vector2, d: Vector2, ln: float, t0: float, sp: float, tau_end: float, w0: float,
		k_tail: float, k: float = 1.0) -> void:
	if ln < 2.0 or not fp.record_m:
		return
	var vm: float = vis_min_a()
	var dt: float = ln / maxf(1.0, sp)
	for j in 4:
		var s0: float = float(j) * 0.25
		var sm: float = s0 + 0.125
		var tm: float = t0 + dt * sm
		var a: float = prof_a(tm, tau_end) * _end_k(sm) * k
		if a < vm:
			continue
		fp.mseg(p + d * (ln * s0), p + d * (ln * (s0 + 0.25)), maxf(1.0, cover_w(w0 * lerpf(1.0, k_tail, sm), tm > c_vis)))


## 갈필 고리·호(가운데 c, 반경 r, a0..a1, 굵기 w ≥ 1.5 → 2px 묶음): 고정 해시로 군데군데 끊긴 한 가닥. col 알파 그대로(자르지 않음).
## 오라 물결 뒤 띠·베기·파동 잔상의 동심 가닥에 쓴다. 토막은 약 10px(4~40).
func arc_strand(c: Vector2, r: float, a0: float, a1: float, w: float, col: Color, seed: int, hole: Rect2, gap: float = -1.0) -> void:
	if r < 2.0 or col.a < 0.004 or _n1 > CAP_SEG - 200:
		return
	var span: float = a1 - a0
	var nseg: int = clampi(int(absf(span) * r / 10.0), 4, 40)
	if not _ld:
		_load()
	var gn: int = int((gap if gap >= 0.0 else c_gap) * 1000.0)
	var hh: bool = hole.has_area()
	var thick: bool = w >= 1.5
	var prev: Vector2 = c + Vector2.from_angle(a0) * r
	for k in nseg:
		var p1: Vector2 = c + Vector2.from_angle(a0 + span * float(k + 1) / float(nseg)) * r
		var p0: Vector2 = prev
		prev = p1
		if _h(seed * 313 + k * 7919) % 1000 < gn:
			continue
		if hh and hole.has_point((p0 + p1) * 0.5):
			continue
		if thick:
			_s2(p0, p1, col)
		else:
			_s1(p0, p1, col)


## 곧은 가닥(a → b, 굵기 w ≥ 1.5 → 2px 묶음, 끝으로 갈수록 col → col_b): 끊김 해시. 찌르기·빛 기둥 잔상 가닥.
func seg_strand(a: Vector2, b: Vector2, w: float, col: Color, col_b: Color, seed: int, hole: Rect2, gap: float = -1.0) -> void:
	var ln: float = a.distance_to(b)
	if ln < 2.0 or (col.a < 0.004 and col_b.a < 0.004) or _n1 > CAP_SEG - 200:
		return
	var nseg: int = clampi(int(ln / 14.0), 2, 16)
	if not _ld:
		_load()
	var gn: int = int((gap if gap >= 0.0 else c_gap) * 1000.0)
	var hh: bool = hole.has_area()
	var thick: bool = w >= 1.5
	for k in nseg:
		if k > 0 and _h(seed * 197 + k * 7919) % 1000 < gn:
			continue
		var u0: float = float(k) / float(nseg)
		var u1: float = float(k + 1) / float(nseg)
		var p0: Vector2 = a.lerp(b, u0)
		var p1: Vector2 = a.lerp(b, u1)
		if hh and hole.has_point((p0 + p1) * 0.5):
			continue
		var cc: Color = col.lerp(col_b, (u0 + u1) * 0.5)
		if thick:
			_s2(p0, p1, cc)
		else:
			_s1(p0, p1, cc)
