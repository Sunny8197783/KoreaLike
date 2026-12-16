class_name VfxLib
## 스프라이트시트 이펙트 로더(pixelfx / Aseprite JSON) + 누락 시 절차적 플레이스홀더. 소유: vfx.
## 규약: res://assets/vfx/<fx_id>.png + <fx_id>.json
## JSON 형식(pixelfx tools/render.mjs --sheet 출력 = Aseprite "Array" 형식):
##   { "frames": [ {"frame": {x,y,w,h}, "duration": ms, ...}, ... ]   (또는 Aseprite "Hash": {"name": {...}})
##     "meta": { "pixelfx": { "fps": 12, "loop": false, "frames": n, "frameSize": [w,h], "pivot": [x,y], "columns": c },
##               "korealike": { "impact_frame": i, "impact_hold": 2.0, "blend": "add" } } }
## 반환 Dictionary(읽기 전용 — 캐시 공유):
##   texture, regions: Array[Rect2], fps, loop, pivot: Vector2, size: Vector2, placeholder: bool   (기존 계약)
##   durations: PackedFloat32Array(초, 프레임별)  t_end: PackedFloat32Array(누적 끝 시각)  total: float  uniform: bool
##   impact_frame: int(-1 없음)
##   blend: &"normal" | &"add" | &"multiply"   beat_snap: bool   max_concurrent: int(0 = 목록 없음)   layer: int(L 번호, 10 기본)
## blend·beat_snap·max_concurrent·layer 의 원본은 data/art_vfx_list.json(13장 §6). 변주 ID(vfx_x_<신령>, vfx_x__pilot)는
## 뒤 토막을 떼어 가며 기본 ID 의 항목을 물려받는다. VfxPlayer 가 이 값을 자동 적용한다.
## 직접 그리는 모듈은 frame_at(fx, t) 로 프레임을 고르면 프레임별 duration(판정 프레임 홀드)을 그대로 따른다.

const VFX_ROOT: String = "res://assets/vfx"
const LIST_KEY: StringName = &"__art_vfx_list_index"


## art_vfx_list.json → {fx_id: [blend, beat_snap, max_concurrent, layer]} (AssetCache 에 1회 색인).
static func _list_index() -> Dictionary:
	if AssetCache.fx.has(LIST_KEY):
		return AssetCache.fx[LIST_KEY]
	var idx: Dictionary = {}
	var d: Variant = Data.table("art_vfx_list")
	if d is Dictionary:
		var keys: Array = d.get("tuple", [])
		var ib: int = keys.find("blend")
		var is_: int = keys.find("beat_snap")
		var im: int = keys.find("max_concurrent")
		var il: int = keys.find("layer")
		for row: Variant in d.get("vfx", []):
			if not (row is Array) or row.size() <= maxi(maxi(ib, is_), maxi(im, il)) or ib < 0 or is_ < 0 or im < 0 or il < 0:
				continue
			idx[StringName(String(row[0]))] = [StringName(String(row[ib])), bool(row[is_]), int(row[im]),
				int(String(row[il]).trim_prefix("L"))]
	AssetCache.fx[LIST_KEY] = idx
	return idx


## 목록 항목(없으면 빈 배열). 변주 ID 는 "__pilot" → 끝 "_토막" 순으로 떼어 가며 찾는다.
static func list_entry(fx_id: StringName) -> Array:
	var idx: Dictionary = _list_index()
	if idx.has(fx_id):
		return idx[fx_id]
	var s: String = String(fx_id)
	var cut: int = s.find("__")
	if cut > 0:
		s = s.substr(0, cut)
		if idx.has(StringName(s)):
			return idx[StringName(s)]
	for n in 3:
		cut = s.rfind("_")
		if cut <= 4:
			break
		s = s.substr(0, cut)
		if idx.has(StringName(s)):
			return idx[StringName(s)]
	return []


## 재생 시각 t(초) → 프레임 번호. 반복 시트는 감아 돌고, 원샷은 끝나면 -1.
static func frame_at(fx: Dictionary, t: float) -> int:
	var n: int = (fx["regions"] as Array).size()
	if n <= 0:
		return -1
	var total: float = fx["total"]
	if t >= total:
		if not bool(fx["loop"]) or total <= 0.0:
			return -1
		t = fmod(t, total)
	if bool(fx["uniform"]):
		return mini(n - 1, int(t * float(fx["fps"])))
	var te: PackedFloat32Array = fx["t_end"]
	for i in n:
		if t < te[i]:
			return i
	return n - 1


static func get_fx(fx_id: StringName) -> Dictionary:
	if AssetCache.fx.has(fx_id):
		return AssetCache.fx[fx_id]
	var fx: Dictionary = _load_sheet(String(fx_id))
	if fx.is_empty():
		fx = _placeholder(String(fx_id))
	_finish(fx_id, fx)
	AssetCache.fx[fx_id] = fx
	return fx


## 팔레트 치환 사본(렌더 전용, 재설계 M1 반복 2): base_id 시트의 색(소문자 "rrggbb") → pairs 의 색으로 바꾼 텍스처를 한 번 만들어
## AssetCache 에 out_id 로 둔다. 이후 get_fx(out_id)·draw_sheet(out_id) 는 그 사본을 쓴다(프레임·피벗·메타는 base 그대로).
## 시트가 없거나(플레이스홀더) 이미지를 읽지 못하면 base 를 그대로 돌려준다(그래도 out_id 로 캐시 — 다음 호출이 싸다).
## 예: 청록 쑥물 웅덩이(04 §2: 청록은 넋 구슬 전용) → 한지. 크기가 작은 시트(≤ 128×96)에만 — 첫 사용 때 픽셀을 한 번 돈다.
static func recolored(base_id: StringName, out_id: StringName, pairs: Dictionary) -> Dictionary:
	if AssetCache.fx.has(out_id):
		return AssetCache.fx[out_id]
	var base: Dictionary = get_fx(base_id)
	var out: Dictionary = base
	var tex: Texture2D = base.get("texture", null) as Texture2D
	if not bool(base.get("placeholder", true)) and tex != null:
		var img: Image = tex.get_image()
		if img != null and not img.is_empty():
			img = img.duplicate() as Image
			if img.is_compressed():
				img.decompress()
			img.convert(Image.FORMAT_RGBA8)
			var cmap: Dictionary = {}
			for k: Variant in pairs:
				cmap[String(k).to_lower().trim_prefix("#")] = Color(String(pairs[k]))
			for y in img.get_height():
				for x in img.get_width():
					var c: Color = img.get_pixel(x, y)
					if c.a <= 0.0:
						continue
					var key: String = c.to_html(false)
					if cmap.has(key):
						var nc: Color = cmap[key]
						img.set_pixel(x, y, Color(nc.r, nc.g, nc.b, c.a))
			out = base.duplicate()
			out["texture"] = ImageTexture.create_from_image(img)
	AssetCache.fx[out_id] = out
	return out


## 목록 메타(blend·beat_snap·max_concurrent·layer)와 누적 시각을 채운다.
static func _finish(fx_id: StringName, fx: Dictionary) -> void:
	var n: int = (fx["regions"] as Array).size()
	var fps: float = maxf(float(fx["fps"]), 0.001)
	var dur: PackedFloat32Array = fx.get("durations", PackedFloat32Array())
	if dur.size() != n:
		dur.resize(n)
		dur.fill(1.0 / fps)
	var te: PackedFloat32Array = PackedFloat32Array()
	te.resize(n)
	var acc: float = 0.0
	var uniform: bool = true
	for i in n:
		if absf(dur[i] - dur[0]) > 0.0005:
			uniform = false
		acc += dur[i]
		te[i] = acc
	if uniform and n > 0:
		acc = float(n) / fps
	fx["durations"] = dur
	fx["t_end"] = te
	fx["total"] = acc
	fx["uniform"] = uniform
	if not fx.has("impact_frame"):
		fx["impact_frame"] = -1
	var e: Array = list_entry(fx_id)
	var blend: StringName = fx.get("blend", &"")
	if blend == &"":
		blend = e[0] if e.size() >= 4 else &"normal"
	fx["blend"] = blend
	fx["beat_snap"] = bool(e[1]) if e.size() >= 4 else false
	fx["max_concurrent"] = int(e[2]) if e.size() >= 4 else 0
	fx["layer"] = int(e[3]) if e.size() >= 4 else 10


static func _load_sheet(fx_id: String) -> Dictionary:
	# 정식 경로 res://assets/vfx/<fx_id>. 옛 "<id>__pilot" ID 는 정식 <id> 시트가 있으면 그것으로(G1 승격, 2026-11-22),
	# 없을 때만 파일럿 보관본 res://assets/pilot/<fx_id>/ 을 읽는다(호환). --pilot-legacy 는 파일럿 보관본을 우선(전후 비교).
	var json_path: String = "%s/%s.json" % [VFX_ROOT, fx_id]
	var png_path: String = "%s/%s.png" % [VFX_ROOT, fx_id]
	var cut: int = fx_id.find("__pilot")
	if cut > 0:
		var base: String = fx_id.substr(0, cut)
		var pj: String = "%s/%s/%s.json" % [SpriteLib.PILOT_ROOT, fx_id, fx_id]
		var fj: String = "%s/%s.json" % [VFX_ROOT, base]
		if FileAccess.file_exists(fj) and not (SpriteLib.pilot_legacy() and FileAccess.file_exists(pj)):
			json_path = fj
			png_path = "%s/%s.png" % [VFX_ROOT, base]
		elif FileAccess.file_exists(pj):
			json_path = pj
			png_path = "%s/%s/%s.png" % [SpriteLib.PILOT_ROOT, fx_id, fx_id]
	if not FileAccess.file_exists(json_path):
		return {}
	var tex: Texture2D = SpriteLib.tex(png_path)
	if tex == null:
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(json_path))
	if not (parsed is Dictionary):
		push_warning("[VfxLib] JSON 오류: " + json_path)
		return {}
	return parse_aseprite(parsed, tex)


## Aseprite/pixelfx JSON → fx 사전. 테스트에서 직접 호출 가능.
static func parse_aseprite(d: Dictionary, tex: Texture2D) -> Dictionary:
	var regions: Array[Rect2] = []
	var durations: PackedFloat32Array = PackedFloat32Array()
	var frames: Variant = d.get("frames", [])
	var list: Array = []
	if frames is Array:
		list = frames
	elif frames is Dictionary:
		var keys: Array = frames.keys()
		keys.sort_custom(func(a: Variant, b: Variant) -> bool: return String(a).naturalnocasecmp_to(String(b)) < 0)
		for k: Variant in keys:
			list.append(frames[k])
	for f: Variant in list:
		if not (f is Dictionary):
			continue
		var r: Dictionary = f.get("frame", {})
		regions.append(Rect2(float(r.get("x", 0)), float(r.get("y", 0)), float(r.get("w", 0)), float(r.get("h", 0))))
		durations.append(float(f.get("duration", 83)))
	var meta: Dictionary = d.get("meta", {})
	var pfx: Dictionary = meta.get("pixelfx", {})
	var fps: float = float(pfx.get("fps", 0.0))
	if fps <= 0.0 and durations.size() > 0:
		fps = 1000.0 / maxf(durations[0], 1.0)
	if fps <= 0.0:
		fps = 12.0
	var size: Vector2 = regions[0].size if regions.size() > 0 else Vector2(32, 32)
	var pivot: Vector2 = size * 0.5
	var pv: Variant = pfx.get("pivot", null)
	if pv is Array and pv.size() >= 2:
		pivot = Vector2(float(pv[0]), float(pv[1]))
	elif pv is Dictionary:
		pivot = Vector2(float(pv.get("x", pivot.x)), float(pv.get("y", pivot.y)))
	# M7 재제작 시트: 16 방향 줄(dirs) — regions 는 0번 방향(동쪽) 줄만 두어 옛 호출부와 맞추고, 줄 전체는 dir_rows 에.
	var dirs: int = int(pfx.get("dirs", 1))
	var nper: int = int(pfx.get("frames", regions.size()))
	var dir_rows: Array = []
	if dirs > 1 and nper > 0 and nper * dirs == regions.size():
		for di in dirs:
			dir_rows.append(regions.slice(di * nper, (di + 1) * nper))
		regions = dir_rows[0]
		durations = durations.slice(0, nper)
	var out: Dictionary = {"texture": tex, "regions": regions, "fps": fps, "loop": bool(pfx.get("loop", false)),
		"pivot": pivot, "size": size, "placeholder": false}
	if not dir_rows.is_empty():
		out["dir_rows"] = dir_rows
		out["dirs"] = dirs
	# M7 크기 사다리(ladder): 판정 반경·길이마다 1배로 따로 그린 시트 id 목록 — variant() 가 가장 가까운 것을 고른다.
	var lad: Variant = pfx.get("ladder", null)
	if lad is Dictionary and (lad as Dictionary).get("ids", []) is Array:
		var lv: PackedFloat32Array = PackedFloat32Array()
		var li: Array[StringName] = []
		for k in ((lad as Dictionary)["ids"] as Array).size():
			li.append(StringName(String((lad as Dictionary)["ids"][k])))
			lv.append(float(((lad as Dictionary).get("values", []) as Array)[k]))
		out["ladder_ids"] = li
		out["ladder_values"] = lv
	# 프레임별 duration(ms → 초). 시트가 fps 로만 지정됐고 duration 이 전부 같으면 fps 가 정본(B15).
	var kl: Dictionary = meta.get("korealike", {})
	var imp: int = int(kl.get("impact_frame", pfx.get("impact_frame", -1)))
	var hold: float = float(kl.get("impact_hold", 1.0))
	var dur: PackedFloat32Array = PackedFloat32Array()
	dur.resize(regions.size())
	var vary: bool = false
	for i in regions.size():
		if absf(durations[i] - durations[0]) > 1.0:
			vary = true
	for i in regions.size():
		dur[i] = (durations[i] / 1000.0) if vary else (1.0 / fps)
		if i == imp and hold > 1.0:
			dur[i] *= hold                      # 판정 프레임 홀드(ART_STYLE 4.1 — 시트가 명시할 때만)
	out["durations"] = dur
	out["impact_frame"] = imp if imp < regions.size() else -1
	var bl: String = String(kl.get("blend_override", ""))
	if bl != "":
		out["blend"] = StringName(bl)
	return out


## M7 크기 사다리: fx_id 시트가 사다리를 가지면 value(판정 반경·길이 px)에 가장 가까운 칸의 id. 없으면 fx_id 그대로.
## 가까움은 비율로 잰다(작은 쪽으로 넘치지 않게 value 의 1.04배까지는 큰 칸을 피한다). 결과는 정수 value 마다 캐시.
static var _variant_cache: Dictionary = {}


static func variant(fx_id: StringName, value: float) -> StringName:
	if value <= 0.0 or fx_id == &"":
		return fx_id
	var key: String = "%s@%d" % [fx_id, roundi(value)]
	var c: Variant = _variant_cache.get(key, null)
	if c != null:
		return c
	var fx: Dictionary = get_fx(fx_id)
	var out: StringName = fx_id
	if fx.has("ladder_ids"):
		var ids: Array = fx["ladder_ids"]
		var vals: PackedFloat32Array = fx["ladder_values"]
		var best: float = INF
		for k in vals.size():
			var d: float = absf(log(maxf(vals[k], 1.0) / value))
			if vals[k] > value * 1.04:
				d += 0.02                               # 판정보다 큰 그림은 살짝 덜 반긴다
			if d < best:
				best = d
				out = ids[k]
	_variant_cache[key] = out
	if out != fx_id:
		_ladder_in_use[fx_id] = out
	return out


## 쓰고 있는 사다리(base id → 지금 칸 id). warm_ladders 가 다음 칸을 미리 읽는 데 쓴다.
static var _ladder_in_use: Dictionary = {}


## 레벨업 창이 떠서 게임 시계가 멈춘 동안 부른다(ui/levelup.gd): 쓰고 있는 사다리마다 한 칸 큰 시트를 미리 읽는다.
## 무구가 강해지면(범위·길이 증가) 다음 칸으로 넘어가는데, 그 첫 그리기에서 시트를 읽으면 웹에서 한 프레임이
## 수십 ms 끊긴다. 멈춘 동안 읽어 두면 그 끊김이 없다. 한 번에 max_n 장까지(창이 뜨는 첫 프레임 부담 제한).
static func warm_ladders(max_n: int = 6) -> void:
	var n: int = 0
	for base: Variant in _ladder_in_use:
		if n >= max_n:
			return
		var fx: Dictionary = get_fx(base)
		if not fx.has("ladder_ids"):
			continue
		var ids: Array = fx["ladder_ids"]
		var k: int = ids.find(_ladder_in_use[base])
		if k < 0 or k + 1 >= ids.size():
			continue
		var nxt: StringName = ids[k + 1]
		if AssetCache.fx.has(nxt):
			continue
		get_fx(nxt)
		n += 1


## M7 방향 줄: 각도(라디안, 0 = 동쪽, 시계 방향 +)에 맞는 프레임 줄. 방향 시트가 아니면 regions 그대로.
static func regions_for(fx: Dictionary, ang: float) -> Array:
	if is_finite(ang) and fx.has("dir_rows"):
		var n: int = int(fx["dirs"])
		var di: int = posmod(roundi(ang / TAU * float(n)), n)
		return (fx["dir_rows"] as Array)[di]
	return fx["regions"]


## 절차적 플레이스홀더: ID 로 색·모양 추정. 퇴치(toechi/burst/hit) = 적 방사형 파열, 해원(haewon/cheondo) = 백 상승 빛줄기,
## 그 외 = 한지 고리. 6프레임 32×32.
static func _placeholder(fx_id: String) -> Dictionary:
	var n: int = 6
	var s: int = 32
	var img: Image = Image.create(s * n, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var mode: int = 2
	var col: Color = K.COL_HANJI
	if fx_id.contains("toechi") or fx_id.contains("burst") or fx_id.contains("hit") or fx_id.contains("hanpa"):
		mode = 0
		col = K.COL_JEOK_HI
	elif fx_id.contains("haewon") or fx_id.contains("cheondo") or fx_id.contains("pullil"):
		mode = 1
		col = K.COL_BAEK
	var c: float = s * 0.5
	for f in n:
		var prog: float = float(f + 1) / float(n)
		var fade: float = 1.0 - float(f) / float(n)
		for y in s:
			for x in s:
				var dx: float = x + 0.5 - c
				var dy: float = y + 0.5 - c
				var d: float = sqrt(dx * dx + dy * dy)
				var a: float = 0.0
				match mode:
					0:
						var ang: float = atan2(dy, dx)
						var spike: float = absf(sin(ang * 4.0 + float(fx_id.hash() % 7)))
						var r: float = prog * c * (0.6 + 0.4 * spike)
						a = 1.0 if (d <= r and d >= r - 2.5) or (f < 2 and d < 4.0 * (2 - f)) else 0.0
					1:
						var colw: float = 3.0 + 3.0 * (1.0 - prog)
						a = 1.0 if absf(dx) < colw and y < s * (1.0 - prog * 0.5) and y > s * (0.6 - prog * 0.6) else 0.0
						if absf(dx) < colw * 0.4:
							a = 1.0
					_:
						var rr: float = prog * c * 0.9
						a = 1.0 if absf(d - rr) < 1.2 else 0.0
				if a > 0.0:
					img.set_pixel(f * s + x, y, Color(col, fade))
	var regions: Array[Rect2] = []
	for f in n:
		regions.append(Rect2(f * s, 0, s, s))
	var pivot: Vector2 = Vector2(c, s * 0.8 if mode == 1 else c)
	return {"texture": ImageTexture.create_from_image(img), "regions": regions, "fps": 18.0, "loop": false,
		"pivot": pivot, "size": Vector2(s, s), "placeholder": true}


static func clear_cache() -> void:
	AssetCache.fx.clear()
	_ladder_in_use.clear()
