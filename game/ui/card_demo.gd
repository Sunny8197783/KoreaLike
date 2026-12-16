extends RefCounted
## 점지 카드 '보기 그림'(재설계 M7): 카드 위쪽 칸에서 무당·귀신·무구 효과가 되풀이된다 — 글을 읽지 않아도 무엇을 하는지 보인다.
## 붉은 무구: 맞은 귀신이 터지고 구슬이 무당에게 날아온다(베면 구슬).
## 흰 무구: 맞은 귀신에 흰 테두리가 생기고 흰 넋이 되어 무당 뒤를 따라온다(풀면 넋 동무).
## 움직임 모양·VFX 는 data/ui_card_demos.json. 작은 VFX 시트(≤ 64×16, ≤ 32×32)는 그대로, 큰 고리·파동은 같은 팔레트로 그린다
## (128px 시트를 0.35배로 줄이면 픽셀이 뭉개진다). 시뮬레이션과 무관한 화면 전용(실시간 t).
## 쓰는 곳: ui/levelup.gd(카드), ui/lesson/lesson_view.gd(베기·풀기 비교 그림).

const STATS := preload("res://ui/card_demo_stats.gd")

const Z: float = 1.0                         # M7: 무당·귀신·넋은 게임 속 그림 그대로 1배(배율 없이, 게임 화면과 같은 비율)
# 게임 속 스프라이트(엔터티, 애니, 발 피벗). 없으면 아래 작은 격자 그림으로 대신한다.
const REAL: Dictionary = {
	"player": ["char_mansin", "idle_south", Vector2(32, 58), 6.0],
	"ghost": ["enm_dalgyal_gwisin", "move", Vector2(16, 29), 8.0],
	"wisp": ["yeongga_body_f", "walk_east", Vector2(16, 29), 8.0],
}
static var _real: Dictionary = {}
const HIT_SEC: float = 0.75                  # 맞은 뒤 결과(터짐·넋)가 이어지는 시간
const GHOST_C: Color = Color("aab1b5")
const GHOST_D: Color = Color("6f7780")
const GHOST_E: Color = Color("26292e")

# 한 번만 만드는 작은 그림(텍스처)
static var _tx: Dictionary = {}

# 그리는 동안의 상태(draw 마다 채운다)
var ci: CanvasItem = null
var o: Vector2 = Vector2.ZERO                # 칸 왼쪽 위
var t: float = 0.0                           # 되풀이 안의 시각(초)
var a: float = 1.0
var white: bool = false
var P: Vector2 = Vector2.ZERO                # 무당 발 자리(칸 안)
var loop: float = 2.4
var spec: Dictionary = {}
var bw: float = 150.0                        # 칸 너비(귀신이 칸 밖으로 나가지 않게)
var _followers: int = 0                      # 이번 되풀이에서 따라붙은 넋 동무(무당 뒤 줄)


func _init() -> void:
	loop = Data.num("ui_card_demos", "loop_sec", 2.4)
	if _tx.is_empty():
		_build_textures()


## 카드 한 장의 보기 그림. card = levelup 의 표시 사전(kind·id·white·stat). time = 열린 뒤 실시간.
func draw(canvas: CanvasItem, box: Rect2, card: Dictionary, time: float, alpha: float) -> void:
	ci = canvas
	o = box.position
	a = alpha
	white = bool(card.get("demo_white", card.get("white", false)))
	t = fmod(time, loop)
	_followers = 0
	bw = box.size.x
	P = o + Vector2(40, box.size.y - 4.0)   # 무당 1배(키 45px)가 칸(52px) 안에 서도록 발을 아래로
	_frame(box)
	var kind: String = String(card.get("kind", "weapon"))
	var id: String = String(card.get("id", ""))
	var move: String = ""
	spec = {}
	if kind == "weapon":
		var wv: Variant = Data.get_value("ui_card_demos", "weapons." + _base_weapon(id), {})
		spec = wv if wv is Dictionary else {}
		move = String(spec.get("move", ""))
	elif kind == "passive":
		move = String(Data.get_value("ui_card_demos", "stats." + String(card.get("demo_stat", "")), ""))
	elif kind == "deity_power":
		move = String(Data.get_value("ui_card_demos", "powers." + id, ""))
	elif kind == "filler":
		move = String(Data.get_value("ui_card_demos", "fillers." + id, ""))
	# 들어옴·나감: 되풀이 끝 0.2초는 흐려진다(이어 붙는 자리가 튀지 않게)
	a *= clampf((loop - t) / 0.2, 0.0, 1.0) * clampf(t / 0.12, 0.0, 1.0)
	if not _weapon_move(move):
		if not STATS.draw_move(self, move):
			_simple_hit()
	_draw_followers()
	_player(P)
	a = alpha
	if kind == "weapon":
		_caption(box)


func _base_weapon(id: String) -> String:
	if id.begins_with("wpn_"):
		return id
	return String(UiKit.weapon_def(id).get("id", id))


# ─── 칸·글 ───────────────────────────────────────────────────────────────

func _frame(box: Rect2) -> void:
	ci.draw_rect(box, Color(UiKit.MEOK_2, a))
	# 땅: 흐린 점 두 줄(굿판 마당)
	for k in 9:
		var x: float = o.x + 9.0 + 16.0 * float(k)
		ci.draw_rect(Rect2(x, box.end.y - 11.0, 2.0, 1.0), Color(UiKit.MEOK_4, a))
		ci.draw_rect(Rect2(x + 8.0, box.end.y - 6.0, 2.0, 1.0), Color(UiKit.MEOK_3, a))
	ci.draw_rect(box, Color(UiKit.HANJI_4, a), false, 1.0)


## 칸 오른쪽 아래 한 줄: '◆ 베면 구슬' / '○ 풀면 넋 동무'(기호는 그림으로).
func _caption(box: Rect2) -> void:
	var key: String = "captions.white" if white else "captions.red"
	var s: String = String(Data.get_value("ui_card_demos", key, ""))
	if s == "":
		return
	var f: Font = UiKit.tiny()
	var sw: float = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_TINY).x
	var x: float = box.end.x - sw - 4.0
	var y: float = box.end.y - 3.0
	ci.draw_rect(Rect2(x - 12.0, y - 8.0, sw + 15.0, 10.0), Color(UiKit.MEOK, 0.75 * a))
	UiKit.draw_kind_mark(ci, Vector2(x - 6.0, y - 3.0), 2.0, white)
	ci.draw_string(f, Vector2(x, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_TINY, Color(UiKit.HANJI_UI if white else UiKit.JEOK_HI, a))


# ─── 작은 그림 ───────────────────────────────────────────────────────────

static func _build_textures() -> void:
	var out: Color = UiKit.OUTLINE
	var body: Array = ["..###..", ".#####.", "#######", "#e#e###", "#######", "#######", "#######", "#.#.#.#"]
	_tx["ghost"] = _mask_tex(body, {"#": GHOST_C, "e": GHOST_E}, out)
	_tx["ghost_w"] = _mask_tex(body, {"#": GHOST_C, "e": GHOST_E}, UiKit.BAEK)
	_tx["ghost_f"] = _mask_tex(body, {"#": UiKit.HANJI_UI, "e": UiKit.HANJI_UI}, out)
	_tx["player"] = _mask_tex([
		"..kkk..", ".kssk..", "..sss..", ".rrrrr.", "rryrryr", ".rrrrr.", ".wwwww.", "wwwwwww", ".w...w."],
		{"k": Color("1a1a1a"), "s": Color("d29d7a"), "r": UiKit.JEOK, "y": UiKit.HWANG, "w": UiKit.HANJI_2}, out)
	_tx["wisp"] = _mask_tex([
		".bb.", "bbbb", "bebe", "bbbb", ".bb.", "..b.", ".b..", "..b."],
		{"b": UiKit.BAEK, "e": UiKit.HANJI_4}, UiKit.HANJI_4)


## 문자 격자 → 1px 외곽선을 두른 작은 텍스처(빈칸 '.').
static func _mask_tex(rows: Array, cols: Dictionary, outline: Color) -> Texture2D:
	var h: int = rows.size()
	var w: int = String(rows[0]).length()
	var img: Image = Image.create(w + 2, h + 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in h:
		var row: String = String(rows[y])
		for x in w:
			if row[x] == ".":
				continue
			for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				var q: Vector2i = Vector2i(x + 1, y + 1) + d
				if img.get_pixelv(q).a == 0.0:
					img.set_pixelv(q, outline)
	for y2 in h:
		var row2: String = String(rows[y2])
		for x2 in w:
			var ch: String = row2[x2]
			if ch != ".":
				img.set_pixel(x2 + 1, y2 + 1, cols.get(ch, GHOST_C))
	return ImageTexture.create_from_image(img)


## 작은 그림 하나(발 자리 c 기준, 가운데 아래 맞춤).
func tex_at(key: String, c: Vector2, mod: Color = Color.WHITE) -> void:
	if _real_at(key, c, mod):
		return
	var tx: Texture2D = _tx.get(key)
	if tx == null:
		return
	var s: Vector2 = tx.get_size()
	s *= Z
	ci.draw_texture_rect(tx, Rect2((c - Vector2(s.x * 0.5, s.y)).round(), s), false, Color(mod.r, mod.g, mod.b, mod.a * a))


## 게임 속 스프라이트로 그린다(1배, 발 피벗). ghost_f = 맞은 순간 하얗게, ghost_w = 흰 테두리(풀리는 중).
func _real_at(key: String, c: Vector2, mod: Color) -> bool:
	var base: String = "ghost" if key.begins_with("ghost") else key
	if not REAL.has(base):
		return false
	var spec_r: Array = REAL[base]
	var anim: String = String(spec_r[1])
	if base == "ghost":
		anim = "move_east" if c.x < P.x else "move_west"   # 무당 쪽을 보고 걷는다
	var fk: String = String(spec_r[0]) + "/" + anim
	if not _real.has(fk):
		_real[fk] = SpriteLib.anim_frames(String(spec_r[0]), anim.rsplit("_", true, 1)[0], anim.rsplit("_", true, 1)[1])
	var frames: Array = _real[fk]
	if frames.is_empty():
		return false
	var tx: Texture2D = frames[int(t * float(spec_r[3]) + c.x * 0.07) % frames.size()]
	var pos: Vector2 = (c - (spec_r[2] as Vector2)).round()
	var col: Color = Color(mod.r, mod.g, mod.b, mod.a * a)
	if key == "ghost_w":
		var wc: Color = Color(8, 8, 8, a)   # 곱하기 색 → 흰 실루엣(테두리)
		for d: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
			ci.draw_texture(tx, pos + d, wc)
	elif key == "ghost_f":
		col = Color(8, 8, 8, a)
	ci.draw_texture(tx, pos, col)
	return true


func _player(c: Vector2) -> void:
	# 발밑 금 고리(게임 속 무당 표지와 같은 빛)
	ellipse(c + Vector2(0, -1), Vector2(10, 3), Color(UiKit.HWANG_DK, 0.25 * a), Color(UiKit.HWANG, 0.8 * a))
	tex_at("player", c)


## 무당 뒤 넋 동무 줄(풀어 준 귀신 수만큼, 살짝 출렁인다).
func _draw_followers() -> void:
	for k in _followers:
		var bob: float = sin(t * 6.0 + float(k)) * 1.0
		tex_at("wisp", P + Vector2(-20.0 - 12.0 * float(k), -1.0 + roundf(bob)))


## VFX 시트 한 프레임(시각 lt, 반복). 큰 시트는 JSON 에 넣지 않는다. 시트가 없으면 작은 마름모.
func sheet(fx_id: String, lt: float, c: Vector2, rot: float = 0.0, alpha: float = 1.0) -> void:
	if fx_id == "":
		return
	var fx: Dictionary = VfxLib.get_fx(StringName(fx_id))
	var regs: Array = fx.get("regions", [])
	if regs.is_empty() or bool(fx.get("placeholder", false)):
		UiKit.px_diamond(ci, c, 3.0, Color(UiKit.HANJI_UI if white else UiKit.JEOK_HI, a * alpha))
		return
	var n: int = regs.size()
	var i: int = clampi(int(maxf(lt, 0.0) * float(fx.get("fps", 12.0))) % n, 0, n - 1)
	var reg: Rect2 = regs[i]
	var pv: Vector2 = fx.get("pivot", reg.size * 0.5)
	ci.draw_set_transform(c.round(), rot, Vector2.ONE)
	ci.draw_texture_rect_region(fx["texture"], Rect2(-pv, reg.size), reg, Color(1, 1, 1, a * alpha))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# ─── 귀신과 결과 ─────────────────────────────────────────────────────────

## 귀신 하나: 맞기 전에는 무당 쪽으로 조금씩 걸어오고, hit 시각에 맞으면 결과가 이어진다(hit < 0 = 맞지 않음).
## free: -1 = 카드 색대로(흰 = 풀림), 0 = 터짐, 1 = 풀림. push = 맞고 밀려나는 거리. 돌려주는 값 = 지금 귀신 자리.
func foe(start: Vector2, hit: float, free: int = -1, push: Vector2 = Vector2.ZERO) -> Vector2:
	var released: bool = white if free < 0 else free == 1
	var walk: float = minf(t, hit) if hit >= 0.0 else t
	start.x = clampf(start.x, o.x + 10.0, o.x + bw - 10.0)
	var dir: Vector2 = (P + Vector2(0, -8) - start).normalized()
	var c: Vector2 = start + dir * walk * 6.0
	if hit < 0.0 or t < hit:
		tex_at("ghost", c)
		return c
	var e: float = t - hit
	c += push * clampf(e / 0.2, 0.0, 1.0)
	if released:
		_release(c, e)
	else:
		_pop(c, e)
	# 결과가 끝나면 같은 자리 뒤쪽에서 다음 귀신이 걸어 들어온다(칸이 비어 보이지 않게 — 귀신은 계속 온다)
	var ne: float = e - HIT_SEC - 0.2
	if ne > 0.0:
		var back: Vector2 = Vector2(clampf(start.x + 14.0, o.x + 10.0, o.x + bw - 8.0), start.y)
		tex_at("ghost", back + dir * ne * 6.0, Color(1, 1, 1, clampf(ne / 0.25, 0.0, 1.0)))
	return c


## 베기: 하얗게 번쩍 → 붉은 조각이 튀고 → 청록 구슬이 무당에게 날아온다.
func _pop(c: Vector2, e: float) -> void:
	if e < 0.08:
		tex_at("ghost_f", c)
		return
	var k: float = clampf((e - 0.08) / 0.3, 0.0, 1.0)
	if k < 1.0:
		for i in 5:
			var d: Vector2 = Vector2.from_angle(TAU * float(i) / 5.0 + 0.4)
			var p: Vector2 = c + Vector2(0, -9) + d * (4.0 + 12.0 * k)
			ci.draw_rect(Rect2(p.round(), Vector2(3, 3)), Color(UiKit.JEOK_HI if i % 2 == 0 else UiKit.JEOK, a * (1.0 - k)))
	orb_fly(c + Vector2(0, -8), e - 0.15, HIT_SEC - 0.15)


## 구슬 하나가 from 에서 무당에게 날아온다(e = 날기 시작한 뒤 시각, dur 동안).
func orb_fly(from: Vector2, e: float, dur: float) -> void:
	var ko: float = clampf(e / dur, 0.0, 1.0)
	if e < 0.0 or ko >= 1.0:
		return
	var q: Vector2 = (from.lerp(P + Vector2(0, -10), UiKit.ease_out_cubic(ko)) + Vector2(0, -8.0 * sin(PI * ko))).round()
	UiKit.px_diamond(ci, q, 3.5, Color(UiKit.OUTLINE, a))
	UiKit.px_diamond(ci, q, 2.5, Color(UiKit.CHEONGNOK, a))


## 풀기: 흰 테두리가 생기고 → 흰 넋이 위로 떴다가 → 무당 뒤 줄에 붙는다(넋 동무).
func _release(c: Vector2, e: float) -> void:
	if e < 0.22:
		tex_at("ghost_w", c)
		return
	var k: float = clampf((e - 0.22) / (HIT_SEC - 0.22), 0.0, 1.0)
	if k >= 1.0:
		_followers += 1
		return
	var slot: Vector2 = P + Vector2(-20.0 - 12.0 * float(_followers), -1.0)
	var q: Vector2 = c.lerp(slot, UiKit.ease_out_cubic(k)) + Vector2(0, -10.0 * sin(PI * k))
	if k < 0.25:
		# 떠오르며 빛기둥
		ci.draw_rect(Rect2(c.x - 1.0, c.y - 30.0, 3.0, 28.0), Color(UiKit.BAEK, a * (1.0 - k * 4.0)))
	tex_at("wisp", q)


# ─── 무구 움직임 ─────────────────────────────────────────────────────────

func _weapon_move(move: String) -> bool:
	var fx: String = String(spec.get("fx", ""))
	match move:
		"boomerang":
			# 오른쪽으로 던져서 → 되돌아온다. 가는 길에 둘이 맞는다
			var k: float = clampf((t - 0.25) / 1.3, 0.0, 1.0)
			var reach: float = 96.0
			foe(P + Vector2(50, -4), 0.25 + 1.3 * asin(50.0 / reach) / PI)
			foe(P + Vector2(90, -10), 0.25 + 1.3 * 0.42)
			if k > 0.0 and k < 1.0:
				sheet(fx, t, P + Vector2(reach * sin(PI * k), -8.0 - 6.0 * sin(PI * k)))
		"spin":
			foe(P + Vector2(26, -4), 0.62)
			foe(P + Vector2(-24, -2), 0.85, -1, Vector2(-3, 0))
			foe(P + Vector2(30, -18), 0.48)
			arc_sweep(0.35, 0.7, 20.0, white)
		"trident":
			for k2 in 3:
				var ang: float = (float(k2) - 1.0) * 0.32
				foe(P + Vector2(0, -2) + Vector2.from_angle(ang) * 56.0, 0.5 + 0.02 * float(k2))
			if t > 0.35 and t < 0.75:
				var s: float = clampf((t - 0.35) / 0.12, 0.0, 1.0)
				for k3 in 3:
					var ang2: float = (float(k3) - 1.0) * 0.32
					sheet(fx, t - 0.35, P + Vector2(0, -6) + Vector2.from_angle(ang2) * (24.0 * s + 8.0), ang2)
		"slam":
			foe(P + Vector2(30, -2), 0.6, -1, Vector2(6, 0))
			foe(P + Vector2(-26, 0), 0.62, -1, Vector2(-6, 0))
			foe(P + Vector2(44, -14), 0.75)
			if t > 0.35 and t < 0.75:
				sheet(fx, t - 0.35, P + Vector2(0, -2))
			ring(0.5, 0.45, 40.0, white)
		"beam":
			for k4 in 3:
				foe(P + Vector2(40.0 + 24.0 * float(k4), -4), 0.35 + (32.0 + 24.0 * float(k4)) / 220.0)
			if t > 0.35 and t < 1.0:
				sheet(fx, t, P + Vector2(10.0 + (t - 0.35) * 220.0, -7), 0.0, clampf(1.0 - (t - 0.8) * 5.0, 0.0, 1.0))
		"arrow":
			var tg: Array[Vector2] = [P + Vector2(52, -12), P + Vector2(86, -2)]
			for j in 2:
				var t0: float = 0.3 + 0.55 * float(j)
				var hit: float = t0 + 0.22 + 0.08 * float(j)
				var gp: Vector2 = foe(tg[j], hit)
				if t > t0 and t < hit:
					var from: Vector2 = P + Vector2(4, -7)
					sheet(fx, 0.0, from.lerp(gp + Vector2(0, -4), (t - t0) / (hit - t0)), (gp - from).angle())
				elif t >= hit and t < hit + 0.15:
					sheet(String(spec.get("fx_hit", "")), t - hit, gp + Vector2(0, -4))
		"lunge":
			P += Vector2(minf(t, 1.6) * 14.0, 0)
			foe(Vector2(o.x + 92.0, P.y - 6.0), 0.5)
			foe(Vector2(o.x + 118.0, P.y), 0.95)
			for j2 in 3:
				var tt: float = t - (0.35 + 0.4 * float(j2))
				if tt > 0.0 and tt < 0.18:
					sheet(fx, tt, P + Vector2(30.0 + 40.0 * tt, -7))
		"cone":
			foe(P + Vector2(36, -12), 0.48, -1, Vector2(14, -3))
			foe(P + Vector2(46, 0), 0.5, -1, Vector2(14, 2))
			foe(P + Vector2(70, -8), 0.62, -1, Vector2(10, 0))
			cone(0.38, 0.35, 64.0, white)
		"trail":
			P = Vector2(o.x + 20.0 + minf(t, 1.8) * 50.0, P.y)
			var drops: int = int(clampf(t / 0.3, 0.0, 6.0))
			for k5 in drops:
				var dp: Vector2 = Vector2(o.x + 24.0 + 15.0 * float(k5), P.y)
				if fx != "":
					sheet(fx, t, dp + Vector2(0, -2))
				else:
					ci.draw_rect(Rect2(dp + Vector2(-8, -4), Vector2(16, 5)), Color(UiKit.HANJI_UI, 0.75 * a))
					ci.draw_rect(Rect2(dp + Vector2(-8, 1), Vector2(16, 1)), Color(UiKit.HANJI_4, 0.75 * a))
			foe(Vector2(o.x + 40.0, P.y - 12.0), 1.0)
			foe(Vector2(o.x + 62.0, P.y - 14.0), 1.25)
		"fear":
			if fx != "":
				sheet(fx, t, P + Vector2(-9, -6))
			foe(P + Vector2(32, -4), 1.1, -1, Vector2(10, 0))
			foe(P + Vector2(-30, -10), 1.15, -1, Vector2(-8, 0))
			if t > 0.35 and t < 1.1:
				# 겁먹은 귀신 머리 위 '!'
				var sh: float = 1.0 if fmod(t, 0.1) < 0.05 else -1.0
				ci.draw_rect(Rect2(P + Vector2(30 + sh, -24), Vector2(2, 5)), Color(UiKit.HWANG_HI, a))
				ci.draw_rect(Rect2(P + Vector2(30 + sh, -17), Vector2(2, 2)), Color(UiKit.HWANG_HI, a))
			ring(0.35, 0.6, 46.0, false)
		"aura":
			var pr: float = 20.0 + 2.0 * sin(t * 9.0)
			ci.draw_arc(P + Vector2(0, -5), pr, 0.0, TAU, 32, Color(UiKit.HANJI_2, 0.35 * a), 3.0)
			ci.draw_arc(P + Vector2(0, -5), pr, 0.0, TAU, 32, Color(UiKit.HANJI_UI, 0.8 * a), 1.0)
			foe(P + Vector2(30, -6), 0.6)
			foe(P + Vector2(-26, -14), 0.9)
			foe(P + Vector2(72, -8), -1.0)
		"orbit":
			for k6 in 2:
				var ang3: float = t * 4.2 + PI * float(k6)
				var op: Vector2 = P + Vector2(0, -6) + Vector2(cos(ang3) * 22.0, sin(ang3) * 12.0)
				sheet(fx, t, op)
				if bool(spec.get("beam", false)) and fmod(t + 0.3 * float(k6), 0.9) < 0.12:
					ci.draw_line(op, op + Vector2.from_angle(ang3) * 30.0, Color(UiKit.HWANG_HI, 0.8 * a), 1.0)
			foe(P + Vector2(26, -8), 0.62)
			foe(P + Vector2(-22, -2), 1.05)
		"spread":
			for k7 in 3:
				var ang4: float = (float(k7) - 1.0) * 0.4
				var tt2: float = t - 0.35
				if tt2 > 0.0 and tt2 < 0.5:
					sheet(fx, t, P + Vector2(2, -7) + Vector2.from_angle(ang4) * tt2 * 150.0, ang4)
				foe(P + Vector2(0, -2) + Vector2.from_angle(ang4) * 50.0, 0.35 + 50.0 / 150.0)
		"pool":
			pool(P + Vector2(48, -2), 0.3)
			foe(P + Vector2(40, -2), 0.8)
			foe(P + Vector2(58, 0), 1.05)
		"barrier":
			var rr: float = 18.0 * clampf((t - 0.3) / 0.2, 0.0, 1.0)
			if rr > 0.0:
				for k8 in 14:
					var d2: Vector2 = Vector2.from_angle(TAU * float(k8) / 14.0 + t * 0.6)
					ci.draw_rect(Rect2((P + Vector2(0, -5) + Vector2(d2.x * rr * 1.4, d2.y * rr)).round(), Vector2(2, 2)), Color(UiKit.HANJI_UI, a))
			foe(P + Vector2(24, -4), 0.5, -1, Vector2(16, 0))
			foe(P + Vector2(-22, -2), 0.55, -1, Vector2(-12, 0))
			foe(P + Vector2(58, -10), -1.0)
		"pulse":
			ring(0.35, 0.45, 50.0, white)
			ring(1.15, 0.45, 50.0, white)
			foe(P + Vector2(30, -6), 0.55)
			foe(P + Vector2(-28, -10), 0.6)
			foe(P + Vector2(44, -16), 1.35)
		"zone":
			var zc: Vector2 = P + Vector2(8, 0)
			var gz: float = clampf((t - 0.25) / 0.2, 0.0, 1.0)
			ellipse(zc, Vector2(34, 10) * gz, Color(UiKit.HWANG_DK, 0.22 * a), Color(UiKit.HWANG_HI, 0.7 * a))
			if fx != "":
				sheet(fx, t, zc + Vector2(14, 4))     # M7 깃발 32×56, 중심 = 깃대 발(장판 안에 선다)
			if t > 0.5:
				STATS.up_arrow(self, P + Vector2(8, -22))
			foe(zc + Vector2(26, -2), 0.95)
			foe(P + Vector2(80, -8), -1.0)
		_:
			return false
	return true


## 쉬운 맞힘(그림을 정하지 않은 것): 귀신 둘이 차례로 맞는다.
func _simple_hit() -> void:
	foe(P + Vector2(40, -6), 0.6)
	foe(P + Vector2(70, -12), 1.0)
	for h: float in [0.6, 1.0]:
		if t > h - 0.25 and t < h:
			var tgt: Vector2 = P + Vector2(40, -10) if h < 0.8 else P + Vector2(70, -16)
			UiKit.px_diamond(ci, (P + Vector2(0, -8)).lerp(tgt, (t - (h - 0.25)) / 0.25), 2.0, Color(UiKit.HANJI_UI if white else UiKit.JEOK_HI, a))


# ─── 그리기 조각(card_demo_stats 도 쓴다) ────────────────────────────────

## 무당 둘레를 한 바퀴 베는 초승달(t0 부터 dur 동안).
func arc_sweep(t0: float, dur: float, r: float, w: bool) -> void:
	var k: float = (t - t0) / dur
	if k <= 0.0 or k >= 1.0:
		return
	var head: float = -PI * 0.5 + TAU * k
	var c: Vector2 = P + Vector2(0, -6)
	ci.draw_arc(c, r, head - 1.6, head, 14, Color(UiKit.HANJI_3 if w else UiKit.JEOK_DK, 0.6 * a), 4.0)
	ci.draw_arc(c, r, head - 0.8, head, 8, Color(UiKit.HANJI_UI if w else UiKit.JEOK_HI, a), 2.0)


## 퍼지는 고리(t0 부터 dur 동안 반지름 0 → r).
func ring(t0: float, dur: float, r: float, w: bool, c0: Vector2 = Vector2.INF) -> void:
	var k: float = (t - t0) / dur
	if k <= 0.0 or k >= 1.0:
		return
	var c: Vector2 = P + Vector2(0, -5) if c0 == Vector2.INF else c0
	var rr: float = r * UiKit.ease_out_cubic(k)
	ci.draw_arc(c, rr, 0.0, TAU, 36, Color(UiKit.OUTLINE, 0.5 * a * (1.0 - k)), 3.0)
	ci.draw_arc(c, rr, 0.0, TAU, 36, Color(UiKit.HANJI_UI if w else UiKit.JEOK_HI, a * (1.0 - k)), 1.0)


## 앞쪽 부채꼴(편곤 강타 / 부채 바람).
func cone(t0: float, dur: float, r: float, w: bool) -> void:
	var k: float = (t - t0) / dur
	if k <= 0.0 or k >= 1.0:
		return
	var c: Vector2 = P + Vector2(4, -6)
	var rr: float = r * UiKit.ease_out_cubic(k)
	var col: Color = Color(UiKit.HANJI_UI if w else UiKit.JEOK_HI, a * (1.0 - k))
	for s in 3:
		var ang: float = -0.45 + 0.45 * float(s)
		ci.draw_line(c + Vector2.from_angle(ang) * rr * 0.45, c + Vector2.from_angle(ang) * rr, col, 1.0)
	ci.draw_arc(c, rr, -0.5, 0.5, 12, col, 2.0)


## 던진 물이 떨어져 바닥에 고인다(t0 에 던짐).
func pool(land: Vector2, t0: float, rad: Vector2 = Vector2(22, 7)) -> void:
	var tt: float = t - t0
	if tt > 0.0 and tt < 0.3:
		var qk: float = tt / 0.3
		UiKit.px_dot(ci, (P + Vector2(4, -10)).lerp(land, qk) + Vector2(0, -16.0 * sin(PI * qk)), 2.0, Color(UiKit.HANJI_UI, a))
	elif tt >= 0.3:
		var grow: float = clampf((tt - 0.3) / 0.15, 0.0, 1.0)
		ellipse(land, rad * grow, Color(UiKit.HANJI_2, 0.45 * a), Color(UiKit.HANJI_UI, 0.9 * a))


func ellipse(c: Vector2, rad: Vector2, fill: Color, edge: Color) -> void:
	if rad.x < 1.0:
		return
	var pts: PackedVector2Array = PackedVector2Array()
	for i in 20:
		var d: Vector2 = Vector2.from_angle(TAU * float(i) / 20.0)
		pts.append(c + Vector2(d.x * rad.x, d.y * rad.y))
	ci.draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	ci.draw_polyline(pts, edge, 1.0)
