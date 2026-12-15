extends MultiMeshInstance2D
## 신령의 무대 둘레 소품(재설계 M6). 소유: vfx. vfx/arena_look.gd 가 자식으로 하나 둔다.
## 그 신령 무대의 그림(data/deities.json arena.rim + vfx/arena_art.gd DEFS)을 아틀라스 한 장에 모으고, 소품 하나 = 인스턴스 하나로
## 발 y 순서대로 넣는다 → draw call 1번(소품마다 그림이 바뀌어 70번 남짓 끊기던 것). 솟기·흔들림·불빛은 shaders/arena_prop.gdshader.
## 자리는 무대가 열릴 때 한 번만 넣는다(할당도 그때뿐). 등불 빛은 Juice.light_frame 으로 매 프레임.
## class_name 없음 → preload 로 쓴다.

const ART = preload("res://vfx/arena_art.gd")

const POSTS: int = 12                       # 금줄 기둥 수(shaders/ground_stage1.gdshader ROPE_POSTS 와 같다)
const RIM_CAP: int = 192                    # 인스턴스 상한(덧그림 포함)
const CELLS: int = 24                       # 아틀라스 칸 상한(shaders/arena_prop.gdshader cell_rect[24] 와 같다)
const ATLAS_W: int = 512                    # 아틀라스 너비(px, 높이는 그림에 맞춘다)

var radius: float = 288.0
var _mm: MultiMesh
var _mat: ShaderMaterial
var _atlas: Dictionary = {}                            # 신령 id → {"tex": 아틀라스, "rects": 그림 이름 → Rect2i}
var _rects: Dictionary = {}                            # 지금 아틀라스의 칸 자리
var _cells: Dictionary = {}                            # 소품 정의 키 → 칸 번호
var _cell_rect: PackedVector4Array = PackedVector4Array()
var _cell_tint: PackedVector4Array = PackedVector4Array()
var _sent_rise: float = -1.0
var _sent_lit: float = -1.0
var _tq: float = -1.0
var _lx: PackedFloat32Array = PackedFloat32Array()     # 등불: 자리(무대 가운데 기준)·반지름·세기·색조
var _ly: PackedFloat32Array = PackedFloat32Array()
var _lr: PackedFloat32Array = PackedFloat32Array()
var _li: PackedFloat32Array = PackedFloat32Array()
var _lt: PackedByteArray = PackedByteArray()
var _items: Array[Dictionary] = []                     # 놓을 소품(자리는 무대 가운데 기준)


func _init() -> void:
	name = "ArenaRim"
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/arena_prop.gdshader") as Shader
	_cell_rect.resize(CELLS)
	_cell_tint.resize(CELLS)
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_2D
	_mm.use_custom_data = true
	_mm.mesh = _unit_quad()
	_mm.instance_count = RIM_CAP
	_mm.visible_instance_count = 0
	multimesh = _mm
	z_as_relative = false
	z_index = -6                        # 평소 소품과 같은 층: 바닥 위, 장판·예고·적·무당 아래
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	material = _mat
	visible = false


func item_count() -> int:
	return _items.size()


func light_count() -> int:
	return _lx.size()


## 데우기: 솟기 0(보이지 않게)으로 자리만 잡아 그린다 — 셰이더·아틀라스가 그래픽 카드에 오른다.
func warm_draw(d: StringName, th: Dictionary, c: Vector2, r_px: float) -> void:
	build(d, th, c, r_px)
	_mat.set_shader_parameter("rise_k", 0.0)
	_sent_rise = 0.0
	visible = true


## data rim 목록 → 그릴 소품. 옆쪽은 그림 안쪽 끝이, 남쪽은 그림 위 끝이 금줄 밖에 오게 민다(무대 안을 가리지 않게).
func build(d: StringName, th: Dictionary, c: Vector2, r_px: float) -> void:
	radius = r_px
	var at: Dictionary = _atlas_of(d, th)
	texture = at["tex"]
	_rects = at["rects"]
	_cells.clear()
	_items.clear()
	_lx.clear()
	_ly.clear()
	_lr.clear()
	_li.clear()
	_lt.clear()
	for r: Variant in th.get("rim", []):
		var id: String = String(r[0])
		var df: Dictionary = ART.DEFS.get(id, {})
		var tn: String = String(df.get("tex", ""))
		var t: Texture2D = ART.tex(tn) if tn != "" else null
		if t == null:
			continue
		var size: Vector2 = t.get_size()
		for a: Variant in r[2]:
			var ang: float = deg_to_rad(float(a))
			var u: Vector2 = Vector2.from_angle(ang)
			var off: float = float(r[1])
			var foot: Vector2 = u * (radius + off) + Vector2(signf(u.x) * maxf(0.0, absf(u.x) - 0.35) * size.x * 0.6, 0.0)
			foot.y += maxf(0.0, u.y) * (float(df.get("foot", size.y)) - 8.0)
			_add_item(id, df, tn, size, foot.round(), off)
	var pt: Texture2D = ART.tex("~post")
	for i in POSTS:
		var pu: Vector2 = Vector2.from_angle(TAU * float(i) / float(POSTS))
		_add_item("post", ART.DEFS["post"], "~post", pt.get_size(), (pu * radius).round() + Vector2(0, 2), 0.0)
	_items.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["fy"]) < float(y["fy"]))
	position = c
	_fill()


func _add_item(id: String, df: Dictionary, tn: String, size: Vector2, foot: Vector2, off: float) -> void:
	# 멀리 있는 것일수록 어둠에 잠긴다(무대 밖은 어둡다). 기둥(off 0)은 제 빛 그대로.
	var dim: float = clampf(1.0 - maxf(0.0, off - 24.0) / 130.0, 0.45, 1.0)
	var ta: Array = df.get("tint", [1.0, 1.0, 1.0])
	var rnd: float = float(absi(int(foot.x) * 7349 + int(foot.y) * 9151) % 64) / 64.0
	var cell: int = _cell(id, tn, Color(float(ta[0]), float(ta[1]), float(ta[2])))
	var it: Dictionary = {"fy": foot.y, "cell": cell, "size": size, "dim": dim,
		"pos": foot - Vector2(floorf(size.x * 0.5), float(df.get("foot", size.y))),
		"code": _code(rnd, bool(df.get("lit", false)), float(df.get("sway", 0.0)))}
	var add: Array = df.get("add", [])
	if add.size() >= 5:
		var t2: Texture2D = ART.tex(String(add[0]))
		if t2 != null:
			it["cell2"] = _cell("+" + id, String(add[0]), Color.WHITE)
			it["size2"] = t2.get_size()
			it["pos2"] = foot + Vector2(float(add[1]), float(add[2]))
			it["code2"] = _code(rnd, bool(add[3]), float(add[4]))
	_items.append(it)
	var lg: Array = df.get("light", [])
	if lg.size() >= 4:
		_lx.append(foot.x)
		_ly.append(foot.y - float(lg[0]))
		_lr.append(float(lg[1]) * K.UNIT_PX)
		_li.append(float(lg[2]) * dim)
		_lt.append(int(lg[3]))
	if id == "sea_hall" or id == "hall":                   # 당집 창 양옆 등불(평소 당집과 같은 자리)
		for sx: float in [-36.0, 36.0]:
			_lx.append(foot.x + sx)
			_ly.append(foot.y - 36.0)
			_lr.append(1.8 * K.UNIT_PX)
			_li.append(0.35)
			_lt.append(int(lg[3]))


## 소품 정의 하나 = 아틀라스 칸 하나(자리 + 색 곱). 같은 그림이라도 정의가 다르면 칸이 다르다.
func _cell(key: String, tn: String, tint: Color) -> int:
	if _cells.has(key):
		return _cells[key]
	if _cells.size() >= CELLS:
		push_warning("arena: 소품 칸이 %d 개를 넘었다(%s)" % [CELLS, key])
		return CELLS - 1
	var ci: int = _cells.size()
	_cells[key] = ci
	var r: Rect2i = _rects.get(tn, Rect2i())
	_cell_rect[ci] = Vector4(r.position.x, r.position.y, r.size.x, r.size.y)
	_cell_tint[ci] = Vector4(tint.r, tint.g, tint.b, 1.0)
	return ci


## 난수 0..63 + 64 × 불 켜짐 + 128 × 흔들림 px(셰이더가 푼다 — 반정밀도에서도 정확한 정수).
static func _code(rnd: float, is_lit: bool, sway: float) -> float:
	return floorf(rnd * 63.0) + (64.0 if is_lit else 0.0) + 128.0 * clampf(roundf(sway), 0.0, 6.0)


## 발 y 순서대로 인스턴스를 넣는다(덧그림은 제 소품 바로 뒤). 무대가 열릴 때 한 번.
func _fill() -> void:
	var n: int = 0
	for it: Dictionary in _items:
		if n >= RIM_CAP:
			break
		_put(n, it["cell"], it["pos"], it["size"], it["code"], it["dim"])
		n += 1
		if it.has("cell2") and n < RIM_CAP:
			_put(n, it["cell2"], it["pos2"], it["size2"], it["code2"], 1.0)
			n += 1
	_mm.visible_instance_count = n
	_mat.set_shader_parameter("cell_rect", _cell_rect)
	_mat.set_shader_parameter("cell_tint", _cell_tint)


func _put(i: int, cell: int, pos: Vector2, size: Vector2, code: float, dim: float) -> void:
	_mm.set_instance_transform_2d(i, Transform2D(Vector2(size.x, 0.0), Vector2(0.0, size.y), pos))
	_mm.set_instance_custom_data(i, Color(float(cell), code, dim, 0.0))


static func _unit_quad() -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var m: ArrayMesh = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


## 그 신령 무대에 쓰는 그림 이름(소품 + 덧그림 + 금줄 기둥).
static func tex_names(th: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray(["~post"])
	for r: Variant in th.get("rim", []):
		var df: Dictionary = ART.DEFS.get(String(r[0]), {})
		var tn: String = String(df.get("tex", ""))
		if tn != "" and not out.has(tn):
			out.append(tn)
		var add: Array = df.get("add", [])
		if add.size() >= 5 and not out.has(String(add[0])):
			out.append(String(add[0]))
	return out


func _atlas_of(d: StringName, th: Dictionary) -> Dictionary:
	if not _atlas.has(d):
		make_atlas(d, th)
	return _atlas[d]


## 아틀라스: 키 큰 그림부터 선반에 쌓는다(칸 사이 1px 빈틈). 데우기 끝 무렵 한 칸, 못 데웠으면 열 때 한 번.
func make_atlas(d: StringName, th: Dictionary) -> void:
	if _atlas.has(d):
		return
	var names: PackedStringArray = tex_names(th)
	var imgs: Array[Image] = []
	for tn: String in names:
		imgs.append(ART.image(tn))
	var order: Array[int] = []
	for i in names.size():
		if imgs[i] != null:
			order.append(i)
	order.sort_custom(func(x: int, y: int) -> bool: return imgs[x].get_height() > imgs[y].get_height())
	var rects: Dictionary = {}
	var x: int = 0
	var y: int = 0
	var row: int = 0
	for i: int in order:
		var sz: Vector2i = imgs[i].get_size()
		if x > 0 and x + sz.x > ATLAS_W:
			x = 0
			y += row + 1
			row = 0
		rects[names[i]] = Rect2i(Vector2i(x, y), sz)
		x += sz.x + 1
		row = maxi(row, sz.y)
	var img: Image = Image.create_empty(ATLAS_W, maxi(1, y + row), false, Image.FORMAT_RGBA8)
	for i: int in order:
		var r: Rect2i = rects[names[i]]
		img.blit_rect(imgs[i], Rect2i(Vector2i.ZERO, r.size), r.position)
	_atlas[d] = {"tex": ImageTexture.create_from_image(img), "rects": rects}


## 소품 솟기·불빛. 다시 그리지 않고 셰이더 값만 바꾼다. k = 열린 정도, lit = 무대 밝기, t = 연출 시계, view = 화면(월드).
func update(k: float, lit: float, t: float, view_rect: Rect2) -> void:
	var rise: float = clampf((k - 0.35) / 0.65, 0.0, 1.0)
	if rise != _sent_rise:
		_sent_rise = rise
		_mat.set_shader_parameter("rise_k", rise)
	if lit != _sent_lit:
		_sent_lit = lit
		_mat.set_shader_parameter("lit_k", lit)
	var tq: float = floorf(t * 10.0) / 10.0
	if tq != _tq:
		_tq = tq
		_mat.set_shader_parameter("fx_time", tq)
	if rise < 0.7 or lit < 0.7:
		return
	var view: Rect2 = view_rect.grow(90.0)
	for i in _lx.size():
		var p: Vector2 = position + Vector2(_lx[i], _ly[i])
		if view.has_point(p):
			var f: float = sin(tq * 9.0 + float(i) * 2.4) * 0.5 + sin(tq * 23.0 + float(i)) * 0.5
			Juice.light_frame(p, _lr[i] + f * 2.0, _li[i] + f * 0.04, _lt[i])
