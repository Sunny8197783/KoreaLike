class_name ThreatLayer
extends RefCounted
## 위협 층(docs/redesign/04 §3·§4, 재설계 M1-B) — 렌더 전용(시뮬 상태를 읽기만, 난수 없음).
##   적 공격 예고 · 위험 장판 · 적 탄은 후처리 PostLayer(CanvasLayer 5) 뒤의 CanvasLayer(K.THREAT_LAYER / K.THREAT_SHOT_LAYER,
##   follow_viewport = 월드 좌표가 카메라를 따라감)에 그린다. → 내 공격 VFX(월드 z ≤ 8)가 위협을 덮지 못하고,
##   시간대 색보정·어둠·비네트가 위협을 어둡게 하지 못한다. 색은 K.THREAT_* (자홍) 다섯 개만.
##
## 묶음 그리기: 한 프레임의 채움(삼각형 목록, 인덱스 없음)은 canvas_item_add_triangle_array 1번,
##   1px 선은 draw_multiline_colors 1번 → 예고·장판이 몇 개든 draw call 2개. 선 좌표는 픽셀 중심(+0.5).
## 속도(웹 GDScript): 원은 단위원 표(_unit)를 재사용(삼각함수 없음), 픽셀 반올림은 함수 호출 없이 Vector2.floor() 로.
##   바뀌지 않는 모양(장판 등)은 따로 만든 ThreatLayer 를 캐시로 두고 merge()(append_array 4번)로 합친다.
##
## 사용:  var b := ThreatLayer.new();  b.begin()  …  b.fill_circle(…); b.circle(…)  …  b.flush(node)   (node 의 draw 신호 안에서)
##
## 무당 몸 구멍(M1 반복 2, 04 §1 위계 "무당 > 위협"): make_layer(…, true) 로 만든 층은 무당 몸 셀 픽셀에서 위협 픽셀을 버린다
##   (shaders/threat_hole.gdshader). 매 프레임 b.sync_hole(node) — 무당 셀·위치·반전이 바뀐 것만 유니폼으로 보낸다.
##   적 탄 층(K.THREAT_SHOT_LAYER)은 구멍 없이 무당 위에 그린다(탄은 무엇에도 가리지 않는다).

const H: Vector2 = Vector2(0.5, 0.5)
const HOLE_SHADER: String = "res://shaders/threat_hole.gdshader"

## host 아래에 follow_viewport CanvasLayer(layer) + 그리기용 Node2D 를 만든다. 반환: 그리기 노드(draw 신호를 연결해 쓴다).
## host 의 _ready 안에서 불러도 된다(자기 자식 추가). CanvasLayer 는 부모 Node2D 의 변환·z 를 물려받지 않는다.
## player_hole = true: 무당 몸 자리를 비우는 재질을 단다(sync_hole 로 구동).
static func make_layer(host: Node, layer: int, node_name: String, player_hole: bool = false) -> Node2D:
	var cl: CanvasLayer = CanvasLayer.new()
	cl.name = node_name + "Layer"
	cl.layer = layer
	cl.follow_viewport_enabled = true
	cl.follow_viewport_scale = 1.0
	host.add_child(cl)
	var n: Node2D = Node2D.new()
	n.name = node_name
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if player_hole:
		var sh: Shader = load(HOLE_SHADER) as Shader
		if sh != null:
			var m: ShaderMaterial = ShaderMaterial.new()
			m.shader = sh
			n.material = m
	cl.add_child(n)
	return n


# ─── 무당 몸 구멍(렌더 전용: 무당 스프라이트를 읽기만) ───────────────────
var _h_tex: Texture2D = null
var _h_tl: Vector2 = Vector2(INF, INF)
var _h_cell: Rect2 = Rect2()
var _h_flip: bool = false
var _h_on: bool = false


## node(make_layer(…, true) 의 그리기 노드) 재질에 무당 몸 셀을 맞춘다. 무당이 없거나 숨으면 구멍을 끈다.
func sync_hole(node: CanvasItem) -> void:
	var m: ShaderMaterial = node.material as ShaderMaterial
	if m == null:
		return
	var pn: Node2D = Game.player
	var p: Player = (pn as Player) if is_instance_valid(pn) else null
	var spr: Sprite2D = p.sprite if p != null else null
	var on: bool = spr != null and spr.texture != null and spr.visible and p.is_visible_in_tree()
	if not on:
		if _h_on:
			_h_on = false
			m.set_shader_parameter(&"cell_size", Vector2.ZERO)
		return
	var force: bool = not _h_on            # 다시 켤 때: 끌 때 0 으로 보낸 셀 크기를 다시 보낸다
	_h_on = true
	if spr.texture != _h_tex:
		_h_tex = spr.texture
		m.set_shader_parameter(&"body_tex", _h_tex)
	var tl: Vector2 = (spr.global_position + spr.offset).round()
	if tl != _h_tl:
		_h_tl = tl
		m.set_shader_parameter(&"body_tl", tl)
	var cell: Rect2 = spr.region_rect
	if cell.position != _h_cell.position:
		m.set_shader_parameter(&"cell_origin", cell.position)
	if force or cell.size != _h_cell.size:
		m.set_shader_parameter(&"cell_size", cell.size)
	_h_cell = cell
	if spr.flip_h != _h_flip:
		_h_flip = spr.flip_h
		m.set_shader_parameter(&"flip", 1.0 if _h_flip else 0.0)


# ─── 묶음 버퍼 ───────────────────────────────────────────────────────────
var tri_pts: PackedVector2Array = PackedVector2Array()     # 삼각형 목록(3개씩)
var tri_cols: PackedColorArray = PackedColorArray()
var ln_pts: PackedVector2Array = PackedVector2Array()      # 선분 쌍
var ln_cols: PackedColorArray = PackedColorArray()         # 선분마다 1색
static var _units: Dictionary = {}                         # 분할 수 → 단위원 꼭짓점(n+1개, 닫힘)


func begin() -> void:
	tri_pts.clear()
	tri_cols.clear()
	ln_pts.clear()
	ln_cols.clear()


func is_empty() -> bool:
	return tri_pts.is_empty() and ln_pts.is_empty()


## 다른 버퍼(캐시)를 이어 붙인다.
func merge(o: ThreatLayer) -> void:
	tri_pts.append_array(o.tri_pts)
	tri_cols.append_array(o.tri_cols)
	ln_pts.append_array(o.ln_pts)
	ln_cols.append_array(o.ln_cols)


## 채움 먼저(삼각형 1번) → 선(1번). node 의 draw 신호 안에서 부른다.
func flush(node: CanvasItem) -> void:
	if watch_on:
		watch_hit = hits_rect(watch)
		watch_on = false
	if tri_pts.size() >= 3:
		RenderingServer.canvas_item_add_triangle_array(node.get_canvas_item(), PackedInt32Array(), tri_pts, tri_cols)
	if ln_pts.size() >= 2:
		node.draw_multiline_colors(ln_pts, ln_cols, -1.0)


# ─── 글 자리 감시(재설계 M5 반복 2 H) ────────────────────────────────────
## 위쪽 글 칸(waves/wave_presenter 의 슬롯)이 "지금 이 칸 밑에 위협이 있나"를 묻는다. 물은 프레임(watch_on)에만 다음 flush 가
## 이번 프레임 위협 도형(삼각형·선)과 칸(월드 px)의 겹침을 재고 답(watch_hit)을 남긴다 — 묻지 않으면 비용 0.
static var watch_on: bool = false
static var watch: Rect2 = Rect2()
static var watch_hit: bool = false


## 이 버퍼의 도형이 사각형 r(월드 px)에 걸리는가. 삼각형은 감싼 상자로 거른 뒤 세 변의 바깥쪽에 r 이 통째로 있는지 본다(분리축).
## 첫 겹침에서 멈춘다. 선은 감싼 상자만(1px 선이라 조금 넉넉해도 된다).
func hits_rect(r: Rect2) -> bool:
	var x0: float = r.position.x
	var y0: float = r.position.y
	var x1: float = r.end.x
	var y1: float = r.end.y
	var c: Vector2 = r.get_center()
	var hx: float = r.size.x * 0.5
	var hy: float = r.size.y * 0.5
	var i: int = 0
	var n: int = tri_pts.size() - 2
	while i < n:
		var a: Vector2 = tri_pts[i]
		var b: Vector2 = tri_pts[i + 1]
		var d: Vector2 = tri_pts[i + 2]
		i += 3
		if minf(a.x, minf(b.x, d.x)) >= x1 or maxf(a.x, maxf(b.x, d.x)) <= x0 \
				or minf(a.y, minf(b.y, d.y)) >= y1 or maxf(a.y, maxf(b.y, d.y)) <= y0:
			continue
		if _edge_out(a, b, d, c, hx, hy) or _edge_out(b, d, a, c, hx, hy) or _edge_out(d, a, b, c, hx, hy):
			continue
		return true
	i = 0
	n = ln_pts.size() - 1
	while i < n:
		var p: Vector2 = ln_pts[i]
		var q: Vector2 = ln_pts[i + 1]
		i += 2
		if minf(p.x, q.x) < x1 and maxf(p.x, q.x) > x0 and minf(p.y, q.y) < y1 and maxf(p.y, q.y) > y0:
			return true
	return false


## 변 a→b 를 기준으로 사각형(가운데 c, 반폭 hx·hy)이 안쪽 꼭짓점 k 의 반대편에 통째로 있는가.
static func _edge_out(a: Vector2, b: Vector2, k: Vector2, c: Vector2, hx: float, hy: float) -> bool:
	var nx: float = a.y - b.y
	var ny: float = b.x - a.x
	var sk: float = nx * (k.x - a.x) + ny * (k.y - a.y)
	if absf(sk) < 0.0001:
		return false
	var sc: float = nx * (c.x - a.x) + ny * (c.y - a.y)
	var ext: float = absf(nx) * hx + absf(ny) * hy
	return sc + ext <= 0.0 if sk > 0.0 else sc - ext >= 0.0


static func seg_for(r: float) -> int:
	return clampi(int(r * 0.34) + 8, 10, 40)


static func _unit(n: int) -> PackedVector2Array:
	var u: Variant = _units.get(n)
	if u != null:
		return u
	var arr: PackedVector2Array = PackedVector2Array()
	arr.resize(n + 1)
	for k in n + 1:
		var a: float = TAU * float(k) / float(n)
		arr[k] = Vector2(cos(a), sin(a))
	arr[n] = arr[0]
	_units[n] = arr
	return arr


# ─── 채움 ──────────────────────────────────────────────────────────────

func fill_circle(c: Vector2, r: float, col: Color) -> void:
	if r < 0.75 or col.a <= 0.003:
		return
	var n: int = seg_for(r)
	var u: PackedVector2Array = _unit(n)
	var prev: Vector2 = c + u[0] * r
	for k in range(1, n + 1):
		var q: Vector2 = c + u[k] * r
		tri_pts.append(c)
		tri_pts.append(prev)
		tri_pts.append(q)
		tri_cols.append(col)
		tri_cols.append(col)
		tri_cols.append(col)
		prev = q


## 부채꼴(중심 포함), a0..a1 rad.
func fill_sector(c: Vector2, r: float, a0: float, a1: float, col: Color) -> void:
	if r < 0.75 or col.a <= 0.003:
		return
	var n: int = maxi(3, int(float(seg_for(r)) * absf(a1 - a0) / TAU) + 1)
	var prev: Vector2 = c + Vector2(cos(a0), sin(a0)) * r
	for k in range(1, n + 1):
		var a: float = lerpf(a0, a1, float(k) / float(n))
		var q: Vector2 = c + Vector2(cos(a), sin(a)) * r
		tri_pts.append(c)
		tri_pts.append(prev)
		tri_pts.append(q)
		tri_cols.append(col)
		tri_cols.append(col)
		tri_cols.append(col)
		prev = q


## 고리 띠(r0 < r1), a0..a1 rad.
func fill_band(c: Vector2, r0: float, r1: float, a0: float, a1: float, col: Color) -> void:
	if r1 - r0 < 0.25 or col.a <= 0.003:
		return
	r0 = maxf(r0, 0.0)
	var n: int = maxi(3, int(float(seg_for(r1)) * absf(a1 - a0) / TAU) + 1)
	var u0: Vector2 = Vector2(cos(a0), sin(a0))
	var pi0: Vector2 = c + u0 * r0
	var po0: Vector2 = c + u0 * r1
	for k in range(1, n + 1):
		var a: float = lerpf(a0, a1, float(k) / float(n))
		var u: Vector2 = Vector2(cos(a), sin(a))
		var pi1: Vector2 = c + u * r0
		var po1: Vector2 = c + u * r1
		tri_pts.append(pi0)
		tri_pts.append(po0)
		tri_pts.append(po1)
		tri_pts.append(pi0)
		tri_pts.append(po1)
		tri_pts.append(pi1)
		for m in 6:
			tri_cols.append(col)
		pi0 = pi1
		po0 = po1


## 볼록 사각형(p0→p1→p2→p3 순서).
func fill_quad(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, col: Color) -> void:
	if col.a <= 0.003:
		return
	tri_pts.append(p0)
	tri_pts.append(p1)
	tri_pts.append(p2)
	tri_pts.append(p0)
	tri_pts.append(p2)
	tri_pts.append(p3)
	for m in 6:
		tri_cols.append(col)


## 축 정렬 사각형(정수 픽셀).
func fill_rect(r: Rect2, col: Color) -> void:
	var a: Vector2 = r.position
	var b: Vector2 = r.position + r.size
	fill_quad(a, Vector2(b.x, a.y), b, Vector2(a.x, b.y), col)


# ─── 1px 선(픽셀 중심) ─────────────────────────────────────────────────

static func pc(v: Vector2) -> Vector2:
	return (v + H).floor() + H


func line(a: Vector2, b: Vector2, col: Color) -> void:
	if col.a <= 0.003:
		return
	ln_pts.append((a + H).floor() + H)
	ln_pts.append((b + H).floor() + H)
	ln_cols.append(col)


## 원(단위원 표, 삼각함수 없음). 중심을 정수 픽셀에 맞춘 뒤 꼭짓점을 픽셀 중심으로.
func circle(c: Vector2, r: float, col: Color) -> void:
	if r < 1.0 or col.a <= 0.003:
		return
	var n: int = seg_for(r)
	var u: PackedVector2Array = _unit(n)
	var cc: Vector2 = (c + H).floor() + H          # 정수 중심 + 0.5 → floor(cc + u·r) = 반올림
	var prev: Vector2 = (cc + u[0] * r).floor() + H
	for k in range(1, n + 1):
		var q: Vector2 = (cc + u[k] * r).floor() + H
		ln_pts.append(prev)
		ln_pts.append(q)
		ln_cols.append(col)
		prev = q


## 호 a0..a1 rad.
func arc(c: Vector2, r: float, a0: float, a1: float, col: Color) -> void:
	if r < 1.0 or col.a <= 0.003:
		return
	var n: int = maxi(3, int(float(seg_for(r)) * absf(a1 - a0) / TAU) + 1)
	var cc: Vector2 = (c + H).floor() + H
	var prev: Vector2 = (cc + Vector2(cos(a0), sin(a0)) * r).floor() + H
	for k in range(1, n + 1):
		var a: float = lerpf(a0, a1, float(k) / float(n))
		var q: Vector2 = (cc + Vector2(cos(a), sin(a)) * r).floor() + H
		ln_pts.append(prev)
		ln_pts.append(q)
		ln_cols.append(col)
		prev = q


## 점선 원(dash/gap px).
func dash_circle(c: Vector2, r: float, col: Color, dash: float = 4.0, gap: float = 3.0) -> void:
	if r < 2.0 or col.a <= 0.003:
		return
	var n: int = clampi(int(TAU * r / (dash + gap)), 6, 64)
	var step: float = TAU / float(n)
	var da: float = step * dash / (dash + gap)
	var cc: Vector2 = (c + H).floor() + H
	for k in n:
		var a0: float = step * float(k)
		ln_pts.append((cc + Vector2(cos(a0), sin(a0)) * r).floor() + H)
		ln_pts.append((cc + Vector2(cos(a0 + da), sin(a0 + da)) * r).floor() + H)
		ln_cols.append(col)


## 대각선 해칭(원 안 현). spacing px, phase = 0..1 흐름(장판이 천천히 '끓는' 느낌).
func hatch_circle(c: Vector2, r: float, col: Color, spacing: float, phase: float = 0.0) -> void:
	if r < 3.0 or col.a <= 0.003:
		return
	var s: float = -r * 1.42 + fposmod(phase, 1.0) * spacing
	var dirn: Vector2 = Vector2(0.70711, -0.70711)
	while s < r * 1.42:
		var dd: float = s * 0.70711
		if absf(dd) < r:
			var hh: float = sqrt(r * r - dd * dd)
			var base: Vector2 = c + Vector2(s * 0.5, s * 0.5)
			ln_pts.append((base - dirn * hh + H).floor() + H)
			ln_pts.append((base + dirn * hh + H).floor() + H)
			ln_cols.append(col)
		s += spacing
