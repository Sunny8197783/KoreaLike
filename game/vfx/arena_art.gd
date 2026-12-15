extends RefCounted
## 신령의 무대 소품 그림(재설계 M6, docs/redesign/09 §3). 소유: vfx. 쓰는 곳: vfx/arena_look.gd.
## 있는 소품 그림(assets/props)을 먼저 쓰고, 없는 것(산호·바닷말·구름·오색 깃발·화톳불·말뚝…)만 여기서 픽셀로 굽는다.
## 굽기는 무대마다 한 번(판 초반에 나눠 데운다 — arena_look._warm_step). 결과는 static 캐시라 판이 바뀌어도 남는다.
## class_name 없음(새 전역 이름은 편집기 재색인 전 headless 에서 안 보인다) → preload 로 쓴다.

const ROOT: String = "res://assets/props/"
const OUT: Color = Color(0.075, 0.063, 0.098)             # 외곽선(있는 소품의 먹빛과 같은 계열)

## 소품 정의. tex = 파일 이름 또는 "~굽는 이름", foot = 그림 안 발(바닥) y, tint = 곱,
## lit = 불꽃(깜빡임·신령이 떠나면 꺼짐), sway = 흔들림 px, light = [발에서 위로 px, 반지름 u, 세기, 색조(0 난색·1 흰 푸른빛)],
## add = 함께 그릴 조각 [그림, 발 기준 왼쪽 위 x, y, lit, sway].
const DEFS: Dictionary = {
	"pine_a": {"tex": "prop_pine_a", "foot": 91}, "pine_b": {"tex": "prop_pine_b", "foot": 85}, "pine_c": {"tex": "prop_pine_c", "foot": 93},
	"rock_l": {"tex": "prop_rock_l", "foot": 56}, "rock_m": {"tex": "prop_rock_m", "foot": 41}, "rock_s": {"tex": "prop_rock_s", "foot": 22},
	"bush_a": {"tex": "prop_bush_a", "foot": 26, "sway": 1.0}, "bush_c": {"tex": "prop_bush_c", "foot": 23}, "bush_d": {"tex": "prop_bush_d", "foot": 24},
	"doltap": {"tex": "prop_seonang_doltap", "foot": 42}, "sotdae": {"tex": "prop_sotdae", "foot": 63},
	"seonbawi": {"tex": "lm_guksadang_seonbawi", "foot": 142, "tint": [0.80, 0.80, 1.10]},
	"kelp_a": {"tex": "~kelp_a", "foot": 55, "sway": 3.0}, "kelp_b": {"tex": "~kelp_b", "foot": 71, "sway": 4.0},
	"coral_a": {"tex": "~coral_a", "foot": 25}, "coral_b": {"tex": "~coral_b", "foot": 18},
	"sea_rock_l": {"tex": "prop_rock_l", "foot": 56, "tint": [0.62, 0.86, 1.12]}, "sea_rock_m": {"tex": "prop_rock_m", "foot": 41, "tint": [0.62, 0.86, 1.12]},
	"sea_lamp": {"tex": "prop_seokdeung", "foot": 45, "tint": [0.74, 0.94, 1.14], "lit": true, "light": [27, 3.0, 0.55, 1]},
	"sea_hall": {"tex": "lm_guksadang_dangjip", "foot": 117, "tint": [0.62, 0.90, 1.16], "lit": true, "light": [34, 5.0, 0.5, 1]},
	"cloud_a": {"tex": "~cloud_a", "foot": 19, "sway": 1.0}, "cloud_b": {"tex": "~cloud_b", "foot": 15, "sway": 1.0},
	"night_candle": {"tex": "prop_chotdae_pair", "foot": 23, "lit": true, "light": [16, 2.2, 0.5, 0]},
	"banner_cheong": {"tex": "~banner_cheong", "foot": 85, "sway": 2.0}, "banner_jeok": {"tex": "~banner_jeok", "foot": 85, "sway": 2.0},
	"banner_baek": {"tex": "~banner_baek", "foot": 85, "sway": 2.0}, "banner_heuk": {"tex": "~banner_heuk", "foot": 85, "sway": 2.0},
	"banner_hwang": {"tex": "~banner_hwang", "foot": 85, "sway": 2.0},
	"palisade": {"tex": "~palisade", "foot": 27}, "brazier": {"tex": "~brazier", "foot": 25, "lit": true, "light": [18, 3.0, 0.6, 0]},
	"flag_bundle": {"tex": "prop_obanggi_bundle", "foot": 60}, "jangseung": {"tex": "prop_jangseung_pair", "foot": 61},
	"flower_a": {"tex": "~flower_a", "foot": 17, "sway": 1.0}, "flower_b": {"tex": "~flower_b", "foot": 25, "sway": 2.0},
	"lotus": {"tex": "~lotus", "foot": 13, "lit": true, "light": [8, 1.8, 0.45, 0]},
	"lantern_pole": {"tex": "~lantern_pole", "foot": 61, "lit": true, "light": [38, 2.6, 0.55, 0], "add": ["prop_yeondeung", 2, -52, true, 1.0]},
	"neokjeon": {"tex": "prop_neokjeon_line", "foot": 44},
	"gutsang": {"tex": "obj_gongmulsang_full", "foot": 25, "lit": true, "light": [12, 2.8, 0.5, 0]},
	"jangdok": {"tex": "prop_jangdok", "foot": 26}, "jar_big": {"tex": "~jar_big", "foot": 24},
	"sack": {"tex": "~sack", "foot": 19}, "musindo": {"tex": "prop_musindo_hanging", "foot": 45},
	"stone_lamp": {"tex": "prop_seokdeung", "foot": 45, "lit": true, "light": [27, 2.6, 0.55, 0]},
	"hall": {"tex": "lm_guksadang_dangjip", "foot": 117, "lit": true, "light": [34, 5.0, 0.55, 0]},
	"post": {"tex": "~post", "foot": 19},
}

## 글자 그림(한 글자 = 1px, '.' = 비움). 좌우 대칭인 것은 왼쪽 반만 적고 뒤집어 붙인다(mirror).
const GLYPH: Dictionary = {
	"coral_a": {"pal": {"o": "#1d1424", "a": "#8a4a48", "b": "#b06a5c", "c": "#5e3238"}, "rows": [
		"......oo..............",
		".....oabo......oo.....",
		".....oabo.....oabo....",
		"..oo.oabo.....oabo....",
		".oabooabo..oo.oaco....",
		".oabo.oabooaboaco.....",
		".oaco.oabo.oaboaco....",
		"..oacooabo.oacoaco.oo.",
		"..oacoaabo..oaaco.oabo",
		"...oaaaabo..oaaco.oabo",
		"....oaaabo.oaaco.oaco.",
		".....ocaaboaaaco.oaco.",
		"oo....ocaaaaaco.oaco..",
		"oabo...ocaaaaco.oaco..",
		"oacoo..ocaaaacooaaco..",
		".oaaco..oaaaaaoaaco...",
		"..oaaco.oaaaaaaaco....",
		"...oaacooaaaaaaco.....",
		"....oaaaaaaaaaco......",
		".....ocaaaaaaco.......",
		"......ocaaaaco........",
		"......ocaaaaco........",
		"......ocaaaaco........",
		".....occaaaacco.......",
		"....occccaaccccco.....",
		"....ooooooooooooo....."]},
	"coral_b": {"pal": {"o": "#141a2a", "a": "#8a7a52", "b": "#b3a06c", "c": "#5c5240"}, "rows": [
		"........oooo........",
		"......oobbbboo......",
		".....obbabbabbo.....",
		"....obabcbacbabo....",
		"...obbcbabcbabbbo...",
		"..obabbacbabbcbabo..",
		"..obcbabbcbabbabbo..",
		".obabbcbabbacbabcbo.",
		".obbabbabcbabbabbbo.",
		".oacbabbcbabbcbabao.",
		".oaabcbabbabbabacao.",
		"..oaababcbabcbaaao..",
		"..ocaaababbabaaaco..",
		"...occaaaaaaaacco...",
		"....oocccaaccccoo...",
		"......oocccccoo.....",
		"......occccccco.....",
		".....occccccccco....",
		".....ooooooooooo...."]},
	"lotus": {"pal": {"o": "#241622", "a": "#a8736e", "b": "#c99b88", "c": "#774c52", "g": "#3d5a45", "h": "#2a4034", "y": "#fff1b8", "f": "#f5d66b"}, "mirror": true, "rows": [
		"........o",
		".......ob",
		".......ob",
		"...oo.oby",
		"..oaboabf",
		"..oabbaby",
		"oo.oabbaf",
		"oaboaabba",
		"ocabbaaab",
		".ocaabbaa",
		"..occaaaa",
		"ghhocccaa",
		"oghhhoccc",
		".oohhhhhh"]},
	"brazier": {"pal": {"o": "#17131c", "a": "#4a4450", "b": "#6a6470", "r": "#c2562a", "f": "#f5d66b", "y": "#fff1b8"}, "mirror": true, "rows": [
		"........r",
		".......rf",
		"....r..rf",
		"....rr.ff",
		"..r..rrff",
		"..rr.rffy",
		"...rrffyy",
		"..rrfffyy",
		"..rrffyyy",
		"oorrrffyy",
		"oborrrfff",
		"oabobobob",
		".oabababa",
		".oababaaa",
		".oaaaaaaa",
		"..oaaaaaa",
		"...oooooo",
		"....oaoaa",
		"...oao.oa",
		"...oao.oa",
		"..oao..oa",
		"..oao..oa",
		".oao...oa",
		".oao...oa",
		".oo....oo"]},
	"sack": {"pal": {"o": "#1c1510", "a": "#80683f", "b": "#9c8353", "c": "#5c4a2d", "r": "#4a3a22"}, "rows": [
		".......oooooooooo.......",
		".....oobbabbabbaboo.....",
		"....obbrbabbabrbabbo....",
		"...oabbrabbabbrabbaao...",
		"...oaabrbabbabrabbaao...",
		"...oaaarabbabbrbaaaao...",
		"...ocaarbabbabraaacco...",
		"....occraaaaaarcccoo....",
		"..oooooooocccooooooooo..",
		".obbabbabboooobabbabbbo.",
		"obbrbabbabrobbrabbabrbao",
		"oabrabbabbroabrbabbabrao",
		"oabrbabbabroaabrabbabrao",
		"oaararabbabroaabrabbarao",
		"oaarbabbaabroaarbabbarao",
		"oaararabaaaroaaaraaaraao",
		"ocaraaaaaaacocaraaaaraco",
		"occrccccccccooccrcccrcco",
		".oocccccccooooocccccccoo",
		"...oooooooo....ooooooo.."]},
	"jar_big": {"pal": {"o": "#150f14", "a": "#4f332a", "b": "#6b4636", "c": "#37231f", "h": "#8d6650"}, "mirror": true, "rows": [
		"........oooo",
		"......oobbbb",
		".....obbhhbb",
		".....oaabbbb",
		"....oooooooo",
		"....obbbbbbb",
		"...ooaaaaaaa",
		"..obbaaaaaaa",
		".obhbbaaaaaa",
		".obhbbaaaaaa",
		"obhhbbaaaaaa",
		"obhbbaaaaaaa",
		"obhbbaaaaaaa",
		"oabbbaaaaaaa",
		"oabbaaaaaaaa",
		"oabbaaaaaaac",
		"oaabaaaaaaac",
		"ocaaaaaaaaac",
		".ocaaaaaaacc",
		".ocaaaaaaacc",
		"..ocaaaaaccc",
		"..occaaacccc",
		"...occcccccc",
		"...occcccccc",
		"....oooooooo"]},
}

## 오색 깃발 [밝음, 바탕, 어두움, 테]
const BANNER: Dictionary = {
	"banner_cheong": ["#4d73a3", "#37567f", "#263d5d", "#b79a55"], "banner_jeok": ["#a34a3c", "#7f332c", "#5c2422", "#b79a55"],
	"banner_baek": ["#b3a88f", "#938870", "#6d6453", "#8a3a32"], "banner_heuk": ["#4a4652", "#34303c", "#232029", "#b79a55"],
	"banner_hwang": ["#b8933e", "#92722e", "#695022", "#8a3a32"],
}

const SWAY_PAD: int = 4
const SWAYS: Array[String] = ["~kelp_a", "~kelp_b", "~cloud_a", "~cloud_b", "~flower_a", "~flower_b",
	"~banner_cheong", "~banner_jeok", "~banner_baek", "~banner_heuk", "~banner_hwang"]

static var _cache: Dictionary = {}                        # 이름 → Texture2D
static var _imgs: Dictionary = {}                         # 이름 → Image(무대 아틀라스 재료)


static func tex(name_: String) -> Texture2D:
	if not name_.begins_with("~"):
		return SpriteLib.tex(ROOT + name_ + ".png")
	if _cache.has(name_):
		return _cache[name_]
	var img: Image = _bake(name_.substr(1))
	if img != null and SWAYS.has(name_):                   # 흔들리는 그림은 양옆에 빈칸을 둔다(셰이더가 옆으로 밀 때 잘리지 않게)
		var wide: Image = _img(img.get_width() + SWAY_PAD * 2, img.get_height())
		wide.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(SWAY_PAD, 0))
		img = wide
	var t: Texture2D = ImageTexture.create_from_image(img) if img != null else null
	_cache[name_] = t
	_imgs[name_] = img
	return t


## 그림의 픽셀(RGBA8). 만든 그림은 보관한 것, 파일 그림은 그래픽 카드에서 한 번 읽어 온다(작은 그림 하나 — 데우기 한 칸).
static func image(name_: String) -> Image:
	if _imgs.has(name_):
		return _imgs[name_]
	var t: Texture2D = tex(name_)
	if _imgs.has(name_):
		return _imgs[name_]
	var img: Image = t.get_image() if t != null else null
	if img != null:
		if img.is_compressed():
			img.decompress()
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
	_imgs[name_] = img
	return img


static func _bake(n: String) -> Image:
	if GLYPH.has(n):
		return _glyph(GLYPH[n])
	if BANNER.has(n):
		return _banner(BANNER[n])
	match n:
		"kelp_a":
			return _kelp(26, 56, 3, 11)
		"kelp_b":
			return _kelp(30, 72, 3, 29)
		"cloud_a":
			return _cloud(72, 22, 5)
		"cloud_b":
			return _cloud(48, 17, 23)
		"palisade":
			return _palisade()
		"lantern_pole":
			return _lantern_pole()
		"flower_a":
			return _flowers(26, 18, 7, 41)
		"flower_b":
			return _flowers(30, 26, 9, 77)
		"post":
			return _post()
	return null


static func _img(w: int, h: int) -> Image:
	return Image.create(w, h, false, Image.FORMAT_RGBA8)


static func _rc(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	img.fill_rect(Rect2i(x, y, w, h), c)


## 시작값이 같으면 늘 같은 0..1(그림이 판마다 같게).
static func _h(a: int, b: int) -> float:
	var h: int = (a * 73856093) ^ (b * 19349663)
	h = (h ^ (h >> 13)) * 1274126177
	return float(absi(h ^ (h >> 16)) % 10007) / 10007.0


## 바깥 1px 먹 테(빈칸 가운데 그림과 닿는 곳).
static func _outline(img: Image) -> void:
	var src: Image = img.duplicate() as Image
	var w: int = img.get_width()
	var h: int = img.get_height()
	for y in h:
		for x in w:
			if src.get_pixel(x, y).a > 0.0:
				continue
			if (x > 0 and src.get_pixel(x - 1, y).a > 0.0) or (x < w - 1 and src.get_pixel(x + 1, y).a > 0.0) \
					or (y > 0 and src.get_pixel(x, y - 1).a > 0.0) or (y < h - 1 and src.get_pixel(x, y + 1).a > 0.0):
				img.set_pixel(x, y, OUT)


static func _glyph(g: Dictionary) -> Image:
	var rows: Array = g["rows"]
	var mirror: bool = bool(g.get("mirror", false))
	var rw: int = String(rows[0]).length()
	var img: Image = _img(rw * 2 if mirror else rw, rows.size())
	var pal: Dictionary = {}
	for k: Variant in (g["pal"] as Dictionary):
		pal[String(k)] = Color(String(g["pal"][k]))
	for y in rows.size():
		var row: String = rows[y]
		for x in mini(row.length(), rw):
			if not pal.has(row[x]):
				continue
			img.set_pixel(x, y, pal[row[x]])
			if mirror:
				img.set_pixel(rw * 2 - 1 - x, y, pal[row[x]])
	return img


## 세로로 긴 진영 깃발: 장대 + 가로대 + 제비꼬리 천(테 두른 바탕, 가운데 둥근 무늬).
static func _banner(cols: Array) -> Image:
	var hi: Color = Color(String(cols[0]))
	var md: Color = Color(String(cols[1]))
	var dk: Color = Color(String(cols[2]))
	var ed: Color = Color(String(cols[3]))
	var img: Image = _img(26, 88)
	_rc(img, 3, 4, 2, 82, Color("#5b432d"))
	_rc(img, 4, 4, 1, 82, Color("#3f2e20"))
	_rc(img, 2, 1, 4, 3, Color("#a98f52"))                 # 장대 머리
	_rc(img, 3, 8, 21, 2, Color("#5b432d"))               # 가로대
	for y in range(10, 62):
		var x1: int = 23
		_rc(img, 7, y, x1 - 7, 1, md)
		img.set_pixel(7, y, ed)
		img.set_pixel(x1 - 1, y, ed)
		if (y / 7) % 2 == 0:
			_rc(img, 9, y, 3, 1, hi)                       # 천 주름(밝음)
		else:
			_rc(img, 17, y, 3, 1, dk)
	_rc(img, 7, 10, 16, 1, ed)
	for y2 in range(62, 72):                              # 제비꼬리
		var cut: int = y2 - 62
		_rc(img, 7, y2, 16, 1, md)
		_rc(img, 15 - cut / 2 - 1, y2, 2 + (cut / 2) * 2, 1, Color(0, 0, 0, 0))
	for y3 in range(27, 43):                              # 둥근 무늬
		for x3 in range(7, 23):
			var d: float = Vector2(float(x3) - 14.5, float(y3) - 34.5).length()
			if d < 5.6 and d > 3.6:
				img.set_pixel(x3, y3, ed)
			elif d <= 2.0:
				img.set_pixel(x3, y3, ed)
	_outline(img)
	return img


## 바닷말: 물결치는 잎 몇 가닥(아래 굵고 위로 가늘다).
static func _kelp(w: int, h: int, blades: int, sd: int) -> Image:
	var img: Image = _img(w, h)
	var cols: Array[Color] = [Color("#2c5547"), Color("#3c6b4f"), Color("#22443f")]
	for b in blades:
		var bx: float = float(w) * (float(b) + 0.9) / (float(blades) + 0.8)
		var bh: int = int(float(h - 3) * (0.62 + 0.38 * _h(sd, b * 7 + 1)))
		var ph: float = _h(sd, b + 31) * TAU
		for k in bh:
			var u: float = float(k) / float(bh)
			var x: int = int(roundf(bx + sin(u * 6.0 + ph) * (1.0 + 2.2 * u)))
			var y: int = h - 2 - k
			var hw: int = 2 if u < 0.75 else 1
			_rc(img, x - hw, y, hw * 2, 1, cols[b % 3])
			img.set_pixel(clampi(x, 0, w - 1), y, cols[b % 3].lightened(0.16))
			if k % 7 == 3 and u < 0.9:                     # 잎 톱니
				var s: int = 1 if (k / 7) % 2 == 0 else -1
				_rc(img, clampi(x + (2 if s > 0 else -4), 0, w - 3), y, 2, 2, cols[(b + 1) % 3])
	_outline(img)
	return img


## 뭉게구름 한 덩이(아래가 평평한 세 톤, 남빛).
static func _cloud(w: int, h: int, sd: int) -> Image:
	var img: Image = _img(w, h)
	var tones: Array[Color] = [Color("#2c2d56"), Color("#3d3f72"), Color("#545894")]
	for t in 3:
		for c in 6:
			var u: float = (float(c) + 0.5) / 6.0
			var r: float = float(h) * (0.30 + 0.28 * _h(sd, c * 5 + 2)) * (0.65 + 0.5 * sin(u * PI))
			var cx: float = float(w) * (0.10 + 0.80 * u)
			var cy: float = float(h) - 2.0 - r * 0.55 - float(t) * 1.8
			var rr: float = r - float(t) * 2.2
			for y in h - 1:
				for x in w:
					if Vector2((float(x) - cx) * 0.8, float(y) - cy).length() < rr:
						img.set_pixel(x, y, tones[t])
	# 아래 끝은 디더로 풀린다
	for x2 in w:
		for y2 in range(h - 4, h):
			if (x2 + y2 * 2) % 4 < y2 - (h - 4) + 1:
				img.set_pixel(x2, y2, Color(0, 0, 0, 0))
	return img


static func _palisade() -> Image:
	var img: Image = _img(34, 30)
	for k in 4:
		var x: int = 2 + k * 8
		var top: int = 3 + int(_h(5, k) * 5.0)
		_rc(img, x, top + 3, 6, 26 - top, Color("#553d2a"))
		_rc(img, x + 1, top + 1, 4, 2, Color("#6f5238"))
		_rc(img, x + 2, top, 2, 1, Color("#8d6b49"))
		_rc(img, x + 1, top + 3, 1, 25 - top, Color("#6f5238"))
		_rc(img, x + 5, top + 3, 1, 26 - top, Color("#3a291e"))
	_rc(img, 1, 14, 32, 2, Color("#7a6238"))               # 묶은 새끼줄
	_rc(img, 1, 15, 32, 1, Color("#4d3d24"))
	_outline(img)
	return img


## 등을 매단 장대(등은 prop_yeondeung 을 얹어 그린다).
static func _lantern_pole() -> Image:
	var img: Image = _img(24, 62)
	_rc(img, 4, 4, 2, 57, Color("#4f3a28"))
	_rc(img, 5, 4, 1, 57, Color("#362819"))
	_rc(img, 4, 6, 14, 2, Color("#4f3a28"))
	_rc(img, 7, 8, 2, 2, Color("#362819"))
	_rc(img, 3, 59, 4, 2, Color("#3c3a44"))
	_outline(img)
	return img


## 꽃 무더기: 줄기 + 다섯 빛 꽃송이(자홍·밝은 흰색 없음).
static func _flowers(w: int, h: int, n: int, sd: int) -> Image:
	var img: Image = _img(w, h)
	var heads: Array[Color] = [Color("#a65a55"), Color("#b39a58"), Color("#7382b8"), Color("#a99c8c"), Color("#7d78ad")]
	for k in n:
		var x: int = 3 + int(float(w - 7) * (float(k) + 0.5) / float(n))
		var top: int = 3 + int(_h(sd, k) * float(h) * 0.45)
		_rc(img, x, top + 2, 1, h - 2 - top, Color("#3f5a3f"))
		if k % 2 == 0:
			_rc(img, x + 1, top + 6, 2, 1, Color("#567050"))
		else:
			_rc(img, x - 2, top + 5, 2, 1, Color("#567050"))
	for k2 in n:
		var x2: int = 3 + int(float(w - 7) * (float(k2) + 0.5) / float(n))
		var y2: int = 3 + int(_h(sd, k2) * float(h) * 0.45)
		var c: Color = heads[int(_h(sd + 3, k2) * 4.99)]
		_rc(img, x2 - 2, y2 - 1, 5, 3, c)
		_rc(img, x2 - 1, y2 - 2, 3, 5, c)
		_rc(img, x2 - 1, y2 - 2, 2, 1, c.lightened(0.2))
		img.set_pixel(x2, y2, Color("#d9b65c") if k2 % 3 != 1 else Color("#4a2c30"))
	for b in w / 3:                                        # 밑동 풀
		var gx: int = 1 + b * 3
		var gh: int = 2 + int(_h(sd + 9, b) * 4.0)
		_rc(img, mini(gx, w - 2), h - 1 - gh, 1, gh, Color("#35503a"))
	_outline(img)
	return img


## 금줄을 맨 나무 기둥.
static func _post() -> Image:
	var img: Image = _img(7, 20)
	_rc(img, 2, 1, 3, 18, Color("#6a4d33"))
	_rc(img, 2, 1, 1, 18, Color("#86664a"))
	_rc(img, 4, 2, 1, 17, Color("#432f20"))
	_rc(img, 1, 5, 5, 3, Color("#a58a58"))
	_rc(img, 1, 7, 5, 1, Color("#5c4729"))
	_outline(img)
	return img
