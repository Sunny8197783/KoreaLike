extends Node2D
## 결계(기획 2026-12 2단계): !귀신과 함께 생기는 둥근 벽.
##   · 밖으로 나갈 수 없다(Player.sim_step 이 radius 로 자른다). 닿으면 하트 1칸 + 안쪽으로 살짝 튕긴다.
##   · 조금씩 줄어든다(delay 초 뒤부터 shrink px/s, r_min 까지). !귀신을 쓰러뜨리면 풀린다(close).
## 시뮬(열기 · 줄이기 · 닫기)은 SpawnDirector 가 틱마다 step() 으로 돌린다(결정론). 여기서는 상태와 그림만 맡는다.
## class_name 을 쓰지 않는다 — 쓰는 쪽은 preload("res://run/gyeolgye.gd") 로 타입을 잡는다(에디터 재스캔 없이도 돌게).

const SEG: int = 128                    # 원 분할 수
const DIM_W: float = 900.0              # 결계 밖 어둠 띠 폭(px)
const SLASH_SEC: float = 0.3            # 할퀴기 자국이 남는 시간(초)
const TALISMAN_N: int = 20              # 둘레 부적 수

var on: bool = false                    # 판정이 살아 있는가(Player 가 읽는다)
var center: Vector2 = Vector2.ZERO
var radius: float = 320.0               # 지금 반지름(px)
var r_min: float = 176.0
var shrink: float = 2.0                 # 줄어드는 속도(px/s)
var delay: float = 3.0                  # 열린 뒤 줄기 시작까지(초)
var knock_px: float = 38.0              # 닿았을 때 안쪽으로 튕기는 거리(px)

var _age: float = 0.0                   # 열린 뒤 시뮬 초
var _fade: float = 0.0                  # 0..1 그림 농도
var _hit: float = 0.0                   # 닿았을 때 번쩍(1 → 0)
var _spin: float = 0.0
var _slash: Array[Dictionary] = []      # 할퀴기 자국 {a: Vector2, d: Vector2, len: float, w: float, t: float}


var _dim: Node2D = null                 # 결계 밖 어둠(바닥 위 · 귀신 아래 — 밖에서 다가오는 귀신과 벽에 선 !귀신은 그대로 보인다)


func _ready() -> void:
	z_index = 5
	visible = false
	_dim = Node2D.new()
	_dim.name = "Dim"
	_dim.z_as_relative = false
	_dim.z_index = -2
	_dim.draw.connect(_draw_dim)
	add_child(_dim)


func _draw_dim() -> void:
	if _fade > 0.0:
		_dim.draw_arc(center, roundf(radius) + DIM_W * 0.5, 0.0, TAU, SEG, Color(0.03, 0.0, 0.06, 0.6 * _fade), DIM_W)


## 결계를 연다. c = 가운데, r0 = 처음 반지름, rmin = 가장 작은 반지름(px), shrink_px = 초당 줄어드는 px, delay_s = 줄기 전 유예.
func open(c: Vector2, r0: float, rmin: float, shrink_px: float, delay_s: float, knock: float) -> void:
	center = c
	radius = maxf(r0, rmin)
	r_min = rmin
	shrink = maxf(0.0, shrink_px)
	delay = maxf(0.0, delay_s)
	knock_px = knock
	_age = 0.0
	on = true
	visible = true
	queue_redraw()


## 결계를 푼다(그림은 서서히 사라진다).
func close() -> void:
	on = false


## 시뮬 틱마다(SpawnDirector): 유예 뒤부터 r_min 까지 줄어든다.
func step(dt: float) -> void:
	if not on:
		return
	_age += dt
	if _age >= delay and radius > r_min:
		radius = maxf(r_min, radius - shrink * dt)


## 닿았을 때 번쩍(Player 가 부른다).
func flash() -> void:
	_hit = 1.0


## 할퀴기 자국 하나(!귀신 공격이 터지는 순간). a = 시작점, dir = 방향, length · width px.
func slash(a: Vector2, dir: Vector2, length: float, width: float) -> void:
	if _slash.size() >= 12:
		_slash.pop_front()
	_slash.append({"a": a, "d": dir.normalized(), "len": length, "w": width, "t": 0.0})
	visible = true


func _process(delta: float) -> void:
	if not visible:
		return
	_fade = move_toward(_fade, 1.0 if on else 0.0, delta * (2.5 if on else 1.6))
	_hit = move_toward(_hit, 0.0, delta * 5.0)
	_spin += delta * 0.12
	var k: int = 0
	while k < _slash.size():
		_slash[k]["t"] = float(_slash[k]["t"]) + delta
		if float(_slash[k]["t"]) >= SLASH_SEC:
			_slash.remove_at(k)
		else:
			k += 1
	if not on and _fade <= 0.0 and _slash.is_empty():
		visible = false
		return
	queue_redraw()
	_dim.queue_redraw()


func _draw() -> void:
	if _fade > 0.0:
		var r: float = roundf(radius)
		var th: Color = K.THREAT
		var hi: Color = K.THREAT_HI
		var pulse: float = 0.5 + 0.5 * sin(_spin * 26.0)
		# 안쪽으로 번지는 빛
		draw_arc(center, r - 5.0, 0.0, TAU, SEG, Color(th, 0.16 * _fade), 10.0)
		draw_arc(center, r - 12.0, 0.0, TAU, SEG, Color(th, 0.07 * _fade), 8.0)
		# 벽
		draw_arc(center, r + 1.0, 0.0, TAU, SEG, Color(K.THREAT_DARK, _fade), 5.0)
		draw_arc(center, r, 0.0, TAU, SEG, Color(th, _fade), 3.0)
		draw_arc(center, r - 1.0, 0.0, TAU, SEG, Color(hi, (0.45 + 0.4 * pulse) * _fade), 1.0)
		if _hit > 0.0:
			draw_arc(center, r, 0.0, TAU, SEG, Color(1.0, 0.95, 0.9, _hit * _fade), 5.0)
		# 둘레 부적(천천히 돈다)
		for n in TALISMAN_N:
			var a: float = _spin + TAU * float(n) / float(TALISMAN_N)
			var p: Vector2 = (center + Vector2(cos(a), sin(a)) * r).round()
			draw_rect(Rect2(p + Vector2(-3.0, -5.0), Vector2(6.0, 10.0)), Color(K.THREAT_DARK, _fade))
			draw_rect(Rect2(p + Vector2(-2.0, -4.0), Vector2(4.0, 8.0)), Color(0.91, 0.73, 0.19, _fade))
			draw_rect(Rect2(p + Vector2(-1.0, -2.0), Vector2(2.0, 4.0)), Color(th, _fade))
	# 할퀴기 자국: 가운데가 굵은 흰 자국이 붉게 식으며 사라진다
	for s: Dictionary in _slash:
		var kk: float = clampf(float(s["t"]) / SLASH_SEC, 0.0, 1.0)
		var a0: Vector2 = s["a"]
		var d: Vector2 = s["d"]
		var ln: float = float(s["len"])
		var w: float = float(s["w"]) * (1.0 - 0.5 * kk)
		var nrm: Vector2 = Vector2(-d.y, d.x)
		var mid: Vector2 = a0 + d * ln * 0.5
		var col: Color = Color(1.0, 0.96, 0.92).lerp(K.THREAT_HI, kk)
		col.a = 1.0 - kk * kk
		draw_colored_polygon(PackedVector2Array([a0, mid + nrm * w * 0.5, a0 + d * ln, mid - nrm * w * 0.5]), col)
		var core: Color = Color(1.0, 1.0, 1.0, (1.0 - kk) * 0.9)
		draw_colored_polygon(PackedVector2Array([a0 + d * ln * 0.1, mid + nrm * w * 0.18, a0 + d * ln * 0.9, mid - nrm * w * 0.18]), core)
