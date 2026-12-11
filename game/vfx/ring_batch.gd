class_name RingBatch
extends RefCounted
## 고리·점선 고리 묶어 그리기(렌더 전용). 소유: combat.
## 무구 층(WeaponManager 본 층·바닥 층)의 draw_arc 가 고리 하나·점선 조각 하나마다 그리기 명령 1개였다
## (방울 점선 여운 한 바퀴 = 수십 개, 후반 진단 weapon_base:arc 12.8~14/프레임). 여기서 (색, 굵기)마다 선분 쌍을 모았다가
## flush 에서 먹 받침 → 색 순서로 draw_multiline 한 번씩 그린다.
## 굵기: draw_arc(width 1·2)와 같은 두꺼운 선(사각형)으로 그린다 — 1px 기본선(-1) 두 바퀴로 2px 를 만들면
## 동심원 사이에 계단·빈틈이 생겼다(18:00 weak 촘촘 캡처 비교).
## 좌표: 중심은 정수(K.rndv). 꼭짓점은 프로젝트 설정 snap_2d_vertices_to_pixel 이 정수로 맞춘다.
## (색, 굵기) 칸이 MAX_KEYS 를 넘으면 그 고리는 그 자리에서 바로 그린다(되돌림 경로).

const MAX_KEYS: int = 12              # '크게' 층(띠·굵은 선·원판)으로 칸이 늘었다(2회차)
const COL_INK: Color = Color(0.0549, 0.0431, 0.0863)    # 먹 #0e0b16

static var _unit: Dictionary = {}     # seg -> PackedVector2Array(단위 원 선분 쌍)
static var _dots: Dictionary = {}     # seg * 1024 + every -> PackedVector2Array(남길 조각만)

var _keys: Array[Color] = []
var _wid: PackedFloat32Array = PackedFloat32Array()
var _bufs: Array[PackedVector2Array] = []
var _ink: PackedVector2Array = PackedVector2Array()   # 먹 받침(굵기 1)
## 굵은 먹 받침(굵기 → 선분 쌍). 굵은 선(2~3px) 밑에 1px 테를 두르는 받침 — 굵은 것부터, 색 선보다 먼저 그린다.
var _inkw: Dictionary = {}
## 윗겹 선(색 칸들 다음에 그린다): 굵은 색 선 위 1px 심처럼 '반드시 위'여야 하는 선. 색 칸 순서는 처음 쓰인 순이라 겹치는 두 색은 위아래가 정해지지 않는다.
var _top_keys: Array[Color] = []
var _top_bufs: Array[PackedVector2Array] = []
var _ci: CanvasItem = null
var stat_rings: int = 0               # 이번 프레임 넣은 고리 수(디버그)
var stat_fallback: int = 0


func _init(ci: CanvasItem = null) -> void:
	_ci = ci


static func _unit_ring(seg: int) -> PackedVector2Array:
	var u: Variant = _unit.get(seg, null)
	if u != null:
		return u
	var pts: PackedVector2Array = PackedVector2Array()
	pts.resize(seg * 2)
	for k in seg:
		pts[k * 2] = Vector2.from_angle(TAU * float(k) / float(seg))
		pts[k * 2 + 1] = Vector2.from_angle(TAU * float(k + 1) / float(seg))
	_unit[seg] = pts
	return pts


static func _unit_dotted(seg: int, every: int) -> PackedVector2Array:
	var key: int = seg * 1024 + every
	var u: Variant = _dots.get(key, null)
	if u != null:
		return u
	var pts: PackedVector2Array = PackedVector2Array()
	for k in seg:
		if k % every == 0:
			pts.append(Vector2.from_angle(TAU * float(k) / float(seg)))
			pts.append(Vector2.from_angle(TAU * float(k + 1) / float(seg)))
	_dots[key] = pts
	return pts


func _buf(col: Color, w: float) -> int:
	for i in _keys.size():
		if _keys[i] == col and _wid[i] == w:
			return i
	if _keys.size() >= MAX_KEYS:
		# 가득 찼으면 이번 프레임 아직 비어 있는 칸(지난 프레임 색)을 이 색으로 바꿔 쓴다. 없을 때만 되돌림.
		for i in _keys.size():
			if _bufs[i].is_empty():
				_keys[i] = col
				_wid[i] = w
				return i
		return -1
	_keys.append(col)
	_wid.append(w)
	_bufs.append(PackedVector2Array())
	return _keys.size() - 1


## hole(월드 사각형)이 있으면 그 안에 닿는 선분은 버린다(무당 몸 상자 0px).
## pad: 구멍을 넓히는 폭(굵은 선이면 굵기/2 + 1). pad > 1 이면 선분 위 다섯 점을 본다(긴 선분이 모서리를 스치지 않게).
static func _clip(pts: PackedVector2Array, hole: Rect2, pad: float = 1.0) -> PackedVector2Array:
	var h: Rect2 = hole.grow(pad)
	var out: PackedVector2Array = PackedVector2Array()
	var n: int = pts.size() / 2
	var fine: bool = pad > 1.0
	for k in n:
		var a: Vector2 = pts[k * 2]
		var b: Vector2 = pts[k * 2 + 1]
		if h.has_point(a) or h.has_point(b) or h.has_point((a + b) * 0.5):
			continue
		if fine and (h.has_point(a.lerp(b, 0.25)) or h.has_point(a.lerp(b, 0.75))):
			continue
		out.append(a)
		out.append(b)
	return out


static func _near_hole(hole: Rect2, c: Vector2, rr: float) -> bool:
	return hole.has_area() and hole.intersects(Rect2(c - Vector2(rr, rr), Vector2(rr, rr) * 2.0).grow(2.0))


## 구멍(+pad)이 통째로 고리 안쪽(반경 rr 의 마디 dth 현이 닿는 원 rr·cos(dth/2) 안)에 들어가는가(M4-P2, 렌더 전용).
## 그러면 _clip 이 버릴 선분이 하나도 없다(_clip 이 보는 점은 모두 현 위 = 그 원 밖) — 무당 발밑 큰 고리마다 선분을 하나씩
## 검사하던 일을 건너뛴다. 결과는 _clip 을 거친 것과 같다.
static func _hole_inside(hole: Rect2, c: Vector2, rr: float, dth: float, pad: float) -> bool:
	if dth >= PI:
		return false
	var lim: float = rr * cos(dth * 0.5) - 0.5
	if lim <= 0.0:
		return false
	var h: Rect2 = hole.grow(pad)
	var l2: float = lim * lim
	return (h.position - c).length_squared() < l2 and (h.end - c).length_squared() < l2 \
		and (Vector2(h.position.x, h.end.y) - c).length_squared() < l2 and (Vector2(h.end.x, h.position.y) - c).length_squared() < l2


func _put(pts: PackedVector2Array, col: Color, w: float, hole: Rect2, c: Vector2, rr: float, dth: float = PI) -> void:
	if _near_hole(hole, c, rr + w):
		var pad: float = w * 0.5 + 1.0 if w > 2.0 else 1.0
		if not _hole_inside(hole, c, rr, dth, pad):
			pts = _clip(pts, hole, pad)   # 굵은 띠만 넓혀 자른다(1·2px 고리는 1회차 그대로)
			if pts.is_empty():
				return
	var bi: int = _buf(col, w)
	if bi < 0:
		stat_fallback += 1
		if _ci != null:
			_ci.draw_multiline(pts, col, w)
		return
	_app(bi, pts)


func _put_ink(pts: PackedVector2Array, hole: Rect2, c: Vector2, rr: float, dth: float = PI) -> void:
	if _near_hole(hole, c, rr) and not _hole_inside(hole, c, rr, dth, 1.0):
		pts = _clip(pts, hole)
	_ink.append_array(pts)


static func seg_for(r: float) -> int:
	return clampi(int(r * 0.5), 12, 64)


## 정수 고리(draw_arc(r, w) 와 같은 모양). ink=true 면 바깥(r + (w+1)/2) 먹 1px 받침.
func ring(c: Vector2, r: float, col: Color, w: int = 1, ink: bool = false, hole: Rect2 = Rect2(), seg: int = -1) -> void:
	var rr: float = roundf(r)
	if rr < 1.0:
		return
	stat_rings += 1
	var sg: int = seg if seg > 0 else seg_for(rr)
	var u: PackedVector2Array = _unit_ring(sg)
	var cc: Vector2 = K.rndv(c)
	var dth: float = TAU / float(sg)
	if ink:
		var ri: float = rr + (float(w) + 1.0) * 0.5
		_put_ink(Transform2D(0.0, Vector2(ri, ri), 0.0, cc) * u, hole, cc, ri, dth)
	_put(Transform2D(0.0, Vector2(rr, rr), 0.0, cc) * u, col, float(w), hole, cc, rr, dth)


## 점선 고리(every 조각마다 하나, 굵기 1). seg ≤0 이면 반경으로 정한다(clampi(r/3, 12, 72)).
func dotted(c: Vector2, r: float, col: Color, every: int = 2, phase: float = 0.0, seg: int = -1, hole: Rect2 = Rect2()) -> void:
	var rr: float = roundf(r)
	if rr < 1.0:
		return
	stat_rings += 1
	var sg: int = seg if seg > 0 else clampi(int(r / 3.0), 12, 72)
	var u: PackedVector2Array = _unit_dotted(sg, maxi(1, every))
	var cc: Vector2 = K.rndv(c)
	_put(Transform2D(phase, Vector2(rr, rr), 0.0, cc) * u, col, 1.0, hole, cc, rr, TAU / float(sg))


## 호의 선분 쌍(월드 좌표, 정수 중심).
static func arc_pts(c: Vector2, r: float, a0: float, a1: float, seg: int) -> PackedVector2Array:
	var cc: Vector2 = K.rndv(c)
	var u: PackedVector2Array = PackedVector2Array()
	u.resize(seg * 2)
	for k in seg:
		u[k * 2] = cc + Vector2.from_angle(lerpf(a0, a1, float(k) / float(seg))) * r
		u[k * 2 + 1] = cc + Vector2.from_angle(lerpf(a0, a1, float(k + 1) / float(seg))) * r
	return u


## 호(a0→a1, seg 마디, 굵기 w). ink=true 면 바깥(r + (w+1)/2) 1px 먹. to_ink=true 면 이 호 자체를 먹 버퍼에(안쪽 먹 받침).
func arc(c: Vector2, r: float, a0: float, a1: float, seg: int, col: Color, ink: bool = false, hole: Rect2 = Rect2(), to_ink: bool = false, w: float = 1.0) -> void:
	var rr: float = roundf(r)
	if rr < 1.0 or seg < 1:
		return
	stat_rings += 1
	var cc: Vector2 = K.rndv(c)
	var dth: float = absf(a1 - a0) / float(seg)
	if ink:
		var ri: float = rr + (w + 1.0) * 0.5
		_put_ink(arc_pts(cc, ri, a0, a1, seg), hole, cc, ri, dth)
	var u: PackedVector2Array = arc_pts(cc, rr, a0, a1, seg)
	if to_ink:
		_put_ink(u, hole, cc, rr, dth)
	else:
		_put(u, col, w, hole, cc, rr, dth)


## 선분 쌍(월드 좌표) 그대로 넣기 — 갈라짐·검광 등. 굵기 w(기본 1). hole 이 있으면 그 안(굵기/2+1 넓힘)에 닿는 선분은 버린다.
func lines(pts: PackedVector2Array, col: Color, w: float = 1.0, hole: Rect2 = Rect2()) -> void:
	if hole.has_area() and not pts.is_empty():
		pts = _clip(pts, hole, maxf(1.0, w * 0.5 + 1.0))
	if pts.is_empty():
		return
	var bi: int = _buf(col, w)
	if bi < 0:
		stat_fallback += 1
		if _ci != null:
			_ci.draw_multiline(pts, col, w)
		return
	_app(bi, pts)


## 정수 끝점 선분을 반 픽셀 옮긴 사본 — 홀수 굵기(1·3·5) 곧은 선이 화소 줄에 맞게(정수 중심선이면 꼭짓점 맞춤에서 1px 선이 사라지고 3px 가 2줄이 됐다).
static func half(pts: PackedVector2Array) -> PackedVector2Array:
	return Transform2D(0.0, Vector2(0.5, 0.5)) * pts


## 윗겹 선 넣기(색 칸들 위). hole 은 lines 와 같다. 굵기 1 만.
func top_lines(pts: PackedVector2Array, col: Color, hole: Rect2 = Rect2()) -> void:
	if hole.has_area() and not pts.is_empty():
		pts = _clip(pts, hole, 1.5)
	if pts.is_empty():
		return
	for i in _top_keys.size():
		if _top_keys[i] == col:
			var b: PackedVector2Array = _top_bufs[i]
			b.append_array(pts)
			_top_bufs[i] = b
			return
	_top_keys.append(col)
	_top_bufs.append(pts.duplicate())


## 칸 버퍼에 붙인다. 꺼내서 붙이고 되돌린다(패킹 배열이 참조든 값이든 같은 결과). 공유 빈 배열은 쓰지 않는다 —
## 참조 의미일 때 그 하나에 모든 칸·모든 프레임이 쌓였다(첫 캡처에서 지난 고리가 화면에 누적).
func _app(bi: int, pts: PackedVector2Array) -> void:
	var b: PackedVector2Array = _bufs[bi]
	b.append_array(pts)
	_bufs[bi] = b


## 먹 받침 선. w > 1 이면 굵은 먹(굵기 w) — 굵기 w−2 색 선 밑에 1px 테. hole 은 lines 와 같다.
## ext: 선분 양 끝을 그만큼 늘린다(굵은 선 끝에도 먹 테 — 기본은 w > 1 이면 1px).
func ink_lines(pts: PackedVector2Array, w: int = 1, hole: Rect2 = Rect2(), ext: float = -1.0) -> void:
	if hole.has_area() and not pts.is_empty():
		pts = _clip(pts, hole, maxf(1.0, float(w) * 0.5 + 1.0))
	var e: float = ext if ext >= 0.0 else (1.0 if w > 1 else 0.0)
	if e > 0.0 and not pts.is_empty():
		var q: PackedVector2Array = pts.duplicate()
		for k in q.size() / 2:
			var a: Vector2 = q[k * 2]
			var b: Vector2 = q[k * 2 + 1]
			var d: Vector2 = b - a
			if d.length_squared() < 0.01:
				continue
			var u: Vector2 = d.normalized() * e
			q[k * 2] = (a - u).round()
			q[k * 2 + 1] = (b + u).round()
		pts = q
	if pts.is_empty():
		return
	if w <= 1:
		_ink.append_array(pts)
		return
	var b: PackedVector2Array = _inkw.get(w, PackedVector2Array())
	b.append_array(pts)
	_inkw[w] = b


## 띠 고리(가운데 반경 r, 굵기 w — 충격파 한지 띠). 반투명 색이면 색·굵기마다 draw_multiline 1번(겹침은 마디 이음 몇 px 뿐).
func band(c: Vector2, r: float, col: Color, w: int, hole: Rect2 = Rect2(), seg: int = -1) -> void:
	var rr: float = roundf(r)
	if rr < 2.0 or w < 1:
		return
	stat_rings += 1
	var sg: int = seg if seg > 0 else clampi(int(rr * 0.6), 16, 72)
	var cc: Vector2 = K.rndv(c)
	_put(Transform2D(0.0, Vector2(rr, rr), 0.0, cc) * _unit_ring(sg), col, float(w), hole, cc, rr, TAU / float(sg))


## 꽉 찬 원판(반경 r) — 가로 1px 줄(반 정수 y, 정수 x 끝)로 쌓아 색 칸 하나에 넣는다. hole 안 구간은 잘라 낸다.
func disc(c: Vector2, r: float, col: Color, hole: Rect2 = Rect2()) -> void:
	var rr: int = int(roundf(r))
	if rr < 1:
		return
	stat_rings += 1
	var cc: Vector2 = K.rndv(c)
	var pts: PackedVector2Array = PackedVector2Array()
	var hx0: float = hole.position.x
	var hx1: float = hole.end.x
	for dy in range(-rr, rr):
		var yc: float = float(dy) + 0.5
		var hw: float = roundf(sqrt(maxf(0.0, float(rr * rr) - yc * yc)))
		if hw < 1.0:
			continue
		var y: float = cc.y + yc
		var x0: float = cc.x - hw
		var x1: float = cc.x + hw
		if hole.has_area() and y >= hole.position.y and y <= hole.end.y and x1 > hx0 and x0 < hx1:
			if x0 < hx0:
				pts.append(Vector2(x0, y))
				pts.append(Vector2(hx0, y))
			if x1 > hx1:
				pts.append(Vector2(hx1, y))
				pts.append(Vector2(x1, y))
			continue
		pts.append(Vector2(x0, y))
		pts.append(Vector2(x1, y))
	if pts.is_empty():
		return
	var bi: int = _buf(col, 1.0)
	if bi < 0:
		stat_fallback += 1
		if _ci != null:
			_ci.draw_multiline(pts, col, 1.0)
		return
	_app(bi, pts)


## 모은 선을 그린다: 먹 받침 먼저, 그다음 (색, 굵기)마다 1번. 버퍼는 비운다.
## 칸은 프레임을 넘어 다시 쓴다(칸마다 새 빈 배열). 이번 프레임 쓰이지 않은 칸만 버린다 — 지난 색이 8칸을 막지 않게.
func flush(ci: CanvasItem) -> void:
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)   # 앞선 그리기가 남긴 변환에 묶음이 끌려가지 않게
	if not _inkw.is_empty():
		var ws: Array = _inkw.keys()
		ws.sort()
		ws.reverse()
		for w: int in ws:
			var b: PackedVector2Array = _inkw[w]
			if not b.is_empty():
				ci.draw_multiline(b, COL_INK, float(w))
		_inkw.clear()
	if not _ink.is_empty():
		ci.draw_multiline(_ink, COL_INK, 1.0)
		_ink.resize(0)
	var i: int = _keys.size() - 1
	while i >= 0:
		if _bufs[i].is_empty():
			_keys.remove_at(i)
			_wid.remove_at(i)
			_bufs.remove_at(i)
		i -= 1
	for k in _keys.size():
		ci.draw_multiline(_bufs[k], _keys[k], _wid[k])
		_bufs[k] = PackedVector2Array()
	for k in _top_keys.size():
		ci.draw_multiline(_top_bufs[k], _top_keys[k], 1.0)
	_top_keys.clear()
	_top_bufs.clear()
	stat_rings = 0
