extends Node2D
## 첫 판 수업 '해 보기'의 땅 위 금빛 표지(World 안, 적·무당 밑). 소유: L. 그리기만 한다 — 시뮬 상태를 바꾸지 않는다.
##   걷기: 무당 둘레 네 방향 화살표.  흰 길: 걸을 점선 원 + 앞서 도는 길잡이 점 + 걸은 자리 표시.
## 금색만 쓴다(흰색은 풀어 줌, 자홍은 위험 예약).

const U: float = 32.0
const COL: Color = Color("e8b931")
const COL_HI: Color = Color("f5d66b")
const COL_DK: Color = Color("a97c1b")
const OUT: Color = Color("1a1a1a")
const STEPS: int = 12
const DASH: int = 36                        # 원 점선 칸
const LEAD_A: float = 0.62                  # 길잡이 점이 무당보다 앞서는 각(rad)

var steps: int = 0                          # 걸은 칸(비트) — 감독이 채운다
var _mode: int = 0                          # 0 끔 · 1 걷기 · 2 흰 길(보여 주기) · 3 흰 길(해 보기) · 4 마침
var _c: Vector2 = Vector2.ZERO
var _r: float = 70.0
var _t: float = 0.0
var _fade: float = 0.0
var _strong: bool = false
var _ok: bool = false
var _ga: float = 0.0                        # 길잡이 점 각
var _gdir: float = 1.0
var _pa: float = 0.0                        # 무당 각(직전 프레임)
var _tri: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])


func _ready() -> void:
	z_index = -1                            # 흰 길과 같은 층, 귀신 밑
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_process(false)


func walk_on() -> void:
	_start(1)


func ring_on(c: Vector2, r: float) -> void:
	_c = c
	_r = r
	_strong = false
	steps = 0
	var v: Vector2 = _player() - c
	_ga = v.angle()
	_pa = _ga
	_gdir = 1.0
	_start(2)


## 이제 직접 걷는다: 길잡이 점이 무당 앞에서 기다린다.
func ring_go() -> void:
	if _mode == 2:
		_mode = 3


func ring_strong() -> void:
	_strong = true


func ring_done(ok: bool) -> void:
	_ok = ok
	_mode = 4
	_t = 0.0


func off() -> void:
	if _mode == 1:
		_mode = 4
		_ok = false
		_t = 0.3
	elif _mode != 4:
		_mode = 0
		set_process(false)
		queue_redraw()


func _start(m: int) -> void:
	_mode = m
	_t = 0.0
	_fade = 0.0
	set_process(true)


func _player() -> Vector2:
	var p: Player = Game.player as Player
	return p.render_pos if p != null else _c


func _process(delta: float) -> void:
	_t += delta
	_fade = minf(1.0, _fade + delta * 5.0)
	match _mode:
		2:
			_ga += delta * 1.65             # 혼자 한 바퀴 돌아 보인다(3.8초)
		3:
			var v: Vector2 = _player() - _c
			var a: float = v.angle()
			var turn: float = wrapf(a - _pa, -PI, PI)
			_pa = a
			if absf(turn) > 0.004 and absf(turn) < 0.6 and v.length() > 0.8 * U:
				_gdir = lerpf(_gdir, signf(turn), 0.2)
			# 무당이 도는 쪽으로 한 걸음 앞. 가만히 있으면 점이 앞뒤로 손짓한다
			var want: float = a + (LEAD_A + 0.22 * sin(_t * 5.0)) * (1.0 if _gdir >= 0.0 else -1.0)
			_ga += wrapf(want - _ga, -PI, PI) * (1.0 - exp(-delta * 9.0))
		4:
			if _t > 0.5:
				_mode = 0
				set_process(false)
	queue_redraw()


func _draw() -> void:
	match _mode:
		1:
			var pp: Vector2 = _player() + Vector2(0, -2)
			var bob: float = roundf(3.0 * absf(sin(_t * 4.0)))
			for k in 4:
				var d: Vector2 = Vector2.from_angle(float(k) * TAU / 4.0)
				_chevron(pp + d * (30.0 + bob) * Vector2(1.0, 0.8), d, 5.0, Color(COL_HI if fmod(_t, 0.5) < 0.3 else COL, _fade))
		2, 3:
			_ring(1.0)
			_guide_dot()
		4:
			if _ok:
				# 한 바퀴를 닫았다: 금빛 원이 안으로 모이며 사라진다
				var k2: float = clampf(_t / 0.4, 0.0, 1.0)
				draw_arc(_c, _r * (1.0 - 0.35 * k2), 0.0, TAU, 48, Color(COL_HI, 1.0 - k2), 2.0)


func _ring(a: float) -> void:
	var al: float = a * _fade
	for k in DASH:
		var a0: float = TAU * float(k) / float(DASH)
		var a1: float = a0 + TAU / float(DASH) * 0.58
		var lit: bool = (steps >> int(float(k) / float(DASH) * float(STEPS))) & 1 == 1
		var p0: Vector2 = _c + Vector2.from_angle(a0) * _r
		var p1: Vector2 = _c + Vector2.from_angle(a1) * _r
		draw_line(p0, p1, Color(OUT, 0.75 * al), 5.0 if lit or _strong else 4.0)
		draw_line(p0, p1, Color(COL_HI if lit else COL, al), 3.0 if lit or _strong else 2.0)


func _guide_dot() -> void:
	var s: float = -1.0 if _gdir < 0.0 else 1.0
	for j in 4:
		var aj: float = _ga - float(j + 1) * 0.11 * s
		var pj: Vector2 = (_c + Vector2.from_angle(aj) * _r).round()
		draw_circle(pj, 3.0 - float(j) * 0.5, Color(COL, (0.75 - float(j) * 0.17) * _fade))
	var p: Vector2 = (_c + Vector2.from_angle(_ga) * _r).round()
	var big: float = (7.0 if _strong else 5.0) + (1.0 if fmod(_t, 0.4) < 0.2 else 0.0)
	draw_circle(p, big + 1.0, Color(OUT, _fade))
	draw_circle(p, big, Color(COL, _fade))
	draw_circle(p, big - 2.5, Color(COL_HI, _fade))
	var t: Vector2 = Vector2.from_angle(_ga + PI * 0.5 * s)
	_chevron(p + t * (big + 7.0), t, 5.0, Color(COL_HI, _fade))


func _chevron(at: Vector2, d: Vector2, sz: float, col: Color) -> void:
	var n: Vector2 = Vector2(-d.y, d.x)
	_tri[0] = at + d * (sz + 2.0)
	_tri[1] = at - d * (sz * 0.5 + 1.0) + n * (sz + 1.5)
	_tri[2] = at - d * (sz * 0.5 + 1.0) - n * (sz + 1.5)
	draw_colored_polygon(_tri, Color(OUT, col.a))
	_tri[0] = at + d * sz
	_tri[1] = at - d * sz * 0.5 + n * sz
	_tri[2] = at - d * sz * 0.5 - n * sz
	draw_colored_polygon(_tri, col)
