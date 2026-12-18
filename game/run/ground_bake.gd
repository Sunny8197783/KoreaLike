class_name GroundBake
extends RefCounted
## 맵 바닥 굽기: 땅바닥 타일(assets/tiles/tile_guksadang_*.png, PixelLab Wang 16타일 · 32px)을 맵 크기(정사각형) 한 장 이미지로 이어 붙인다.
## 바닥 셰이더(shaders/ground_stage1.gdshader)가 이 이미지를 월드 px 로 읽고, 시간대 색보정·불탄 땅·신령의 무대를 그 위에 얹는다.
##
## 지형(코너 값): 0 흙(공용 바탕) · 1 솔잎 · 2 풀 · 3 판석
##   가운데 굿판 마당 = 흙, 맵 가장자리 한 칸 = 판석(벽 앞 돌길), 그 사이는 낮은 주파수 노이즈로 솔잎·풀 얼룩.
##   타일 하나에 흙 아닌 지형이 둘 섞이면 Wang 세트가 없으므로, 섞이는 코너를 흙으로 바꿔 사이를 흙으로 띄운다.
## 같은 무늬 반복을 줄이려고 네 코너가 같은 타일(전면 흙·전면 솔잎…)은 좌우·상하 뒤집기 4가지 중 하나를 고른다.
## 결정론: 노이즈 시드 고정 → 판마다 같은 바닥(시뮬과 무관, 연출 전용).

const TILE: int = 32
const SETS: Dictionary = {
	1: "res://assets/tiles/tile_guksadang_earth_needles",
	2: "res://assets/tiles/tile_guksadang_earth_grass",
	3: "res://assets/tiles/tile_guksadang_earth_stone",
}
const YARD_R_U: float = 7.0          # 가운데 흙 마당 반지름(u)
const EDGE_STONE: int = 1            # 가장자리 판석 코너 줄 수

static var _cache_half: float = -1.0
static var _cache_tex: ImageTexture = null
static var _cache_ref: Color = Color(0.3, 0.27, 0.22)


## 맵 반폭(px) 바닥 텍스처. 같은 크기면 다시 굽지 않는다.
static func texture(half_px: float) -> ImageTexture:
	if _cache_tex != null and is_equal_approx(_cache_half, half_px):
		return _cache_tex
	_bake(half_px)
	return _cache_tex


## 바닥 평균색(셰이더가 시간대 바탕색으로 다시 맞출 때 기준).
static func ref_color() -> Color:
	return _cache_ref


static func _load_set(base: String) -> Dictionary:
	var tex: Texture2D = load(base + ".png") as Texture2D
	if tex == null:
		return {}
	var img: Image = tex.get_image()
	if img == null:
		return {}
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var lookup: Dictionary = {}
	var mp: String = base + ".metadata.json"
	if not FileAccess.file_exists(mp):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(mp))
	if not (d is Dictionary):
		return {}
	for t: Variant in (d as Dictionary).get("tileset_data", {}).get("tiles", []):
		var c: Dictionary = t.get("corners", {})
		var key: int = (1 if c.get("NW") == "upper" else 0) | ((1 if c.get("NE") == "upper" else 0) << 1) \
			| ((1 if c.get("SW") == "upper" else 0) << 2) | ((1 if c.get("SE") == "upper" else 0) << 3)
		var bb: Dictionary = t.get("bounding_box", {})
		lookup[key] = Rect2i(int(bb.get("x", 0)), int(bb.get("y", 0)), int(bb.get("width", TILE)), int(bb.get("height", TILE)))
	return {"img": img, "lookup": lookup}


static func _bake(half_px: float) -> void:
	var n: int = maxi(2, int(round(half_px * 2.0 / float(TILE))))     # 한 변 타일 수
	var size: int = n * TILE
	var sets: Dictionary = {}
	for k: int in SETS:
		var s: Dictionary = _load_set(SETS[k])
		if not s.is_empty():
			sets[k] = s
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.24, 0.21, 0.17))
	if sets.is_empty():
		_cache_half = half_px
		_cache_tex = ImageTexture.create_from_image(img)
		return
	# 코너 지형
	var cn: int = n + 1
	var corner: PackedByteArray = PackedByteArray()
	corner.resize(cn * cn)
	var nz: FastNoiseLite = FastNoiseLite.new()
	nz.seed = 4401
	nz.frequency = 0.07
	nz.fractal_octaves = 3
	var nz2: FastNoiseLite = FastNoiseLite.new()
	nz2.seed = 9127
	nz2.frequency = 0.05
	nz2.fractal_octaves = 2
	var mid: float = float(n) * 0.5
	for y in cn:
		for x in cn:
			var v: int = 0
			var edge: bool = x < EDGE_STONE or y < EDGE_STONE or x > n - EDGE_STONE or y > n - EDGE_STONE
			if edge:
				v = 3
			else:
				var dx: float = float(x) - mid
				var dy: float = float(y) - mid
				var d: float = sqrt(dx * dx + dy * dy) * float(TILE) / K.UNIT_PX
				if d > YARD_R_U:
					var a: float = nz.get_noise_2d(float(x), float(y))
					var b: float = nz2.get_noise_2d(float(x), float(y))
					var far: float = clampf((d - YARD_R_U) / 6.0, 0.0, 1.0)      # 마당에서 멀수록 얼룩이 잦다
					if a > 0.18 - 0.12 * far:
						v = 1
					elif b > 0.30 - 0.10 * far:
						v = 2
			corner[y * cn + x] = v
	# 흙 아닌 지형끼리 맞닿으면(한 타일 안에 둘) 그 코너를 흙으로 — 판석 줄은 건드리지 않는다
	for _pass in 2:
		var fix: PackedByteArray = corner.duplicate()
		for y in cn:
			for x in cn:
				var v0: int = corner[y * cn + x]
				if v0 == 0 or v0 == 3:
					continue
				var clash: bool = false
				for oy in range(-1, 2):
					for ox in range(-1, 2):
						var xx: int = x + ox
						var yy: int = y + oy
						if xx < 0 or yy < 0 or xx >= cn or yy >= cn:
							continue
						var v1: int = corner[yy * cn + xx]
						if v1 != 0 and v1 != v0:
							clash = true
				if clash:
					fix[y * cn + x] = 0
		corner = fix
	# 뒤집은 전면 타일(4가지)
	var full_var: Dictionary = {}            # "set:key" -> Array[Image]
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7741
	var sum: Vector3 = Vector3.ZERO
	var cnt: int = 0
	for ty in n:
		for tx in n:
			var c00: int = corner[ty * cn + tx]
			var c10: int = corner[ty * cn + tx + 1]
			var c01: int = corner[(ty + 1) * cn + tx]
			var c11: int = corner[(ty + 1) * cn + tx + 1]
			var up: int = maxi(maxi(c00, c10), maxi(c01, c11))   # 흙 아닌 지형(있으면 하나뿐)
			var setk: int = up if up > 0 else 1                  # 전면 흙은 솔잎 세트의 흙 타일(세트끼리 흙 타일이 같다)
			if not sets.has(setk):
				setk = sets.keys()[0]
			var st: Dictionary = sets[setk]
			var key: int = (1 if c00 == up and up > 0 else 0) | ((1 if c10 == up and up > 0 else 0) << 1) \
				| ((1 if c01 == up and up > 0 else 0) << 2) | ((1 if c11 == up and up > 0 else 0) << 3)
			var lk: Dictionary = st["lookup"]
			var src: Rect2i = lk.get(key, lk.get(0, Rect2i(0, 0, TILE, TILE)))
			var dst: Vector2i = Vector2i(tx * TILE, ty * TILE)
			if key == 0 or key == 15:
				var vk: String = "%d:%d" % [setk, key]
				if not full_var.has(vk):
					var base: Image = (st["img"] as Image).get_region(src)
					var arr: Array = [base]
					var h: Image = base.duplicate()
					h.flip_x()
					arr.append(h)
					var v: Image = base.duplicate()
					v.flip_y()
					arr.append(v)
					var hv: Image = h.duplicate()
					hv.flip_y()
					arr.append(hv)
					full_var[vk] = arr
				var pick: Image = (full_var[vk] as Array)[rng.randi() % 4]
				img.blit_rect(pick, Rect2i(0, 0, TILE, TILE), dst)
			else:
				img.blit_rect(st["img"] as Image, src, dst)
			if (tx & 3) == 0 and (ty & 3) == 0:
				var c: Color = img.get_pixel(dst.x + 16, dst.y + 16)
				sum += Vector3(c.r, c.g, c.b)
				cnt += 1
	if cnt > 0:
		sum /= float(cnt)
		_cache_ref = Color(sum.x, sum.y, sum.z)
	_cache_half = half_px
	_cache_tex = ImageTexture.create_from_image(img)
