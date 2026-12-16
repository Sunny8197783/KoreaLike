extends Control
## M7 '고른 순간'(docs/redesign/10-vfx-rebuild.md §1-8): 점지 카드를 고른 직후 무엇이 생겼는지 몸으로 보여 준다.
## ① 고른 카드의 아이콘이 화면 가운데에서 그 무구 칸(왼쪽 위)으로 날아가 꽂힌다(칸이 금빛으로 한 번 터진다).
## ② 무당 머리 위에 이름표: "신칼 얻음!" / "신칼 Lv3" + 그 레벨에 생긴 것 한 줄(levels[].plain_ko).
## ③ 발밑에서 무구 색 고리가 한 번 퍼진다.
## ④ 그 무구가 처음 발동하면 이름표가 금빛으로 세 번 깜박이고 화살표가 무당을 가리킨다("지금 나온 게 이것").
## 신령의 힘(시험 보상 포함)은 deity_power_gained 로 같은 이름표를 띄운다.
## 연출 전용 — 시뮬레이션 상태는 읽기만 한다. run.gd 가 HUDLayer 에 붙인다.

const FLY_S: float = 0.42          # 아이콘이 칸까지 날아가는 시간
const BURST_S: float = 0.30        # 칸 도착 금빛 터짐
const LABEL_S: float = 2.6         # 이름표 기본 수명(발동을 기다리면 최대 LABEL_MAX)
const LABEL_MAX: float = 4.5
const RING_S: float = 0.38
const LABEL_DELAY: float = 0.24    # 날아가는 아이콘이 머리 위를 지나간 뒤에 이름표(겹쳐 보이지 않게)
const HEAD_DY: float = -56.0       # 무당 발(원점) → 이름표 아래 끝
const SLOT0: Vector2 = Vector2(6, 7)   # hud._draw_tl_s1 무구 칸(18px, 20 간격)
const PSV0: Vector2 = Vector2(6, 31)   # 아이템 칸(13px, 15 간격)

var _t: float = -1.0               # 연출 시작 뒤 시간(<0 = 없음)
var _kind: String = ""
var _id: String = ""
var _white: bool = false
var _line1: String = ""
var _line2: String = ""
var _accent: Color = UiKit.HWANG_HI
var _label_until: float = LABEL_S
var _fired_t: float = -1.0         # 고른 무구가 처음 발동한 시각(연출 시간 기준)
var _from: Vector2 = Vector2(320, 180)
var _f_big: Font
var _f_small: Font


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_f_big = UiKit.bold()
	_f_small = UiKit.small()
	Events.levelup_chosen.connect(_on_chosen)
	Events.deity_power_gained.connect(_on_power)
	Events.weapon_fired.connect(_on_fired)


func _on_chosen(c: Dictionary) -> void:
	var kind: String = String(c.get("kind", "weapon"))
	var id: String = String(c.get("id", ""))
	var lv: int = int(c.get("level", 1))
	if kind == "deity_power":
		return                             # deity_power_gained 가 곧 온다(같은 이름표를 두 번 띄우지 않는다)
	_reset(kind, id)
	if kind == "weapon":
		var def: Dictionary = Data.weapon(id)
		_white = String(def.get("color", "red")) == "white"
		var nm: String = String(def.get("name_ko", c.get("title", id)))
		var lvls: Array = def.get("levels", []) if def.get("levels", []) is Array else []
		var row: Dictionary = {}
		if lv >= 1 and lv - 1 < lvls.size() and lvls[lv - 1] is Dictionary:
			row = lvls[lv - 1]
		if lv <= 1:
			_line1 = "%s 얻음!" % nm
			_line2 = String(def.get("plain_ko", ""))
		else:
			_line1 = "%s Lv%d" % [nm, lv]
			_line2 = String(row.get("plain_ko", row.get("change", "")))
		_accent = UiKit.HANJI_UI if _white else UiKit.JEOK_HI
		_label_until = LABEL_MAX           # 첫 발동을 기다린다(④)
	elif kind == "passive":
		var pd: Dictionary = Data.passive(id)
		var nm2: String = String(pd.get("name_ko", c.get("title", id)))
		UiKit._glyph_cache[id] = nm2.left(1)   # 메달 글자 = 아이템 이름 첫 글자(무구 이름표가 아니라)
		_line1 = ("%s 얻음!" % nm2) if lv <= 1 else ("%s Lv%d" % [nm2, lv])
		var l5: String = String(pd.get("lv5_plain_ko", ""))
		_line2 = l5 if lv >= 5 and l5 != "" else String(pd.get("plain_ko", ""))
		_accent = UiKit.HWANG_HI
	else:
		_line1 = String(c.get("title", ""))
		_line2 = String(c.get("desc", "")).get_slice("\n", 0)
		_accent = UiKit.HWANG_HI
	_line2 = _clip(_line2)


func _on_power(deity_id: StringName, power_id: StringName, level: int, _grade: StringName) -> void:
	_reset("deity_power", String(power_id))
	var dd: Dictionary = Data.deity(String(deity_id))
	var nm: String = String(power_id)
	var plain: String = ""
	var pl: Variant = dd.get("powers", [])
	if pl is Array:
		for p: Variant in pl:
			if p is Dictionary and String((p as Dictionary).get("id", "")) == String(power_id):
				nm = String((p as Dictionary).get("name_ko", (p as Dictionary).get("title", nm)))
				plain = String((p as Dictionary).get("plain_ko", ""))
	var dn: String = UiKit.deity_name(String(deity_id))
	_line1 = ("%s 얻음!" % nm) if level <= 1 else ("%s Lv%d" % [nm, level])
	_line2 = _clip(("%s의 힘 · %s" % [dn, plain]) if plain != "" else ("%s의 힘" % dn))
	_accent = UiKit.HWANG_HI


func _on_fired(weapon_id: StringName, _slot: int, _pos: Vector2) -> void:
	if _t < 0.0 or _kind != "weapon" or _fired_t >= 0.0:
		return
	if String(weapon_id) != _id:
		return
	_fired_t = _t
	_label_until = minf(LABEL_MAX, _t + 1.4)


func _reset(kind: String, id: String) -> void:
	_t = 0.0
	_kind = kind
	_id = id
	_white = false
	_fired_t = -1.0
	_label_until = LABEL_S
	var vs: Vector2 = get_viewport_rect().size
	_from = Vector2(roundf(vs.x * 0.5), roundf(vs.y * 0.5))


func _clip(s: String) -> String:
	return s if s.length() <= 22 else s.left(21) + "…"


func _process(delta: float) -> void:
	if _t < 0.0:
		return
	if Game.is_sim_paused():   # 이 게임은 SceneTree.paused 를 쓰지 않는다(Game.push_pause)
		return                             # 쉼 창·다음 점지 동안은 멈춘다(이어서 고르면 _reset)
	_t += delta
	if _t > maxf(_label_until, FLY_S + BURST_S) + 0.05:
		_t = -1.0
	queue_redraw()


func _draw() -> void:
	if _t < 0.0:
		return
	var foot: Vector2 = _player_screen()
	if foot.x > -1e5:
		_draw_ring(foot)
		_draw_label(foot)
	_draw_fly()


## 무당 발 위치(화면 좌표, 정수).
func _player_screen() -> Vector2:
	var p: Node2D = Game.player as Node2D
	if p == null or not is_instance_valid(p):
		return Vector2(-1e6, -1e6)
	var v: Vector2 = p.get_global_transform_with_canvas().origin
	return Vector2(roundf(v.x), roundf(v.y))


## ③ 발밑 고리: 1px 무구 색 + 안쪽 먹, 빠르게 퍼지고 끝에서 끊긴 점선으로 사라진다.
func _draw_ring(foot: Vector2) -> void:
	if _t > RING_S:
		return
	var k: float = UiKit.ease_out_cubic(_t / RING_S)
	var r: float = roundf(10.0 + 34.0 * k)
	var c: Vector2 = foot + Vector2(0, -2)
	var seg: int = 40
	for i in seg:
		if k > 0.6 and i % 2 == 1:
			continue
		var a0: float = TAU * float(i) / float(seg)
		var a1: float = a0 + TAU / float(seg)
		var u0: Vector2 = Vector2(cos(a0), sin(a0) * 0.5)
		var u1: Vector2 = Vector2(cos(a1), sin(a1) * 0.5)
		draw_line((c + u0 * r).round(), (c + u1 * r).round(), _accent, 1.0)
		draw_line((c + u0 * (r - 1.0)).round(), (c + u1 * (r - 1.0)).round(), UiKit.MEOK, 1.0)


## ② 머리 위 이름표: 먹 판 + 무구 색 왼쪽 띠 + 굵은 이름 · 작은 한 줄. 처음 0.16초 아래에서 6px 솟는다.
func _draw_label(foot: Vector2) -> void:
	if _t > _label_until or _line1 == "" or _t < LABEL_DELAY:
		return
	var rise: float = roundf(6.0 * (1.0 - UiKit.ease_out_cubic(clampf((_t - LABEL_DELAY) / 0.16, 0.0, 1.0))))
	var fade: float = clampf((_label_until - _t) / 0.3, 0.0, 1.0)
	var bs: int = UiKit.SZ_BODY
	var ss: int = UiKit.SZ_SMALL
	var w1: float = _f_big.get_string_size(_line1, HORIZONTAL_ALIGNMENT_LEFT, -1, bs).x
	var w2: float = _f_small.get_string_size(_line2, HORIZONTAL_ALIGNMENT_LEFT, -1, ss).x if _line2 != "" else 0.0
	var w: float = roundf(maxf(w1, w2) + 14.0)
	var h: float = 17.0 + (12.0 if _line2 != "" else 0.0)
	var vs: Vector2 = get_viewport_rect().size     # 부모가 CanvasLayer 라 size 가 0 일 수 있다
	var x0: float = clampf(foot.x - roundf(w * 0.5), 4.0, vs.x - w - 4.0)
	var y1: float = clampf(foot.y + HEAD_DY + rise, h + 4.0, vs.y - 4.0)
	var r: Rect2 = Rect2(x0, y1 - h, w, h)
	draw_rect(r.grow(1.0), Color(UiKit.MEOK, 0.95 * fade))
	draw_rect(r, Color(UiKit.MEOK, 0.88 * fade))
	draw_rect(Rect2(r.position, Vector2(2.0, r.size.y)), Color(_accent, fade))
	var hot: bool = false
	# ④ 첫 발동: 금 테 세 번 깜박 + 무당을 가리키는 화살표
	if _fired_t >= 0.0:
		var ft: float = _t - _fired_t
		hot = ft < 0.9
		if hot and fposmod(ft, 0.3) < 0.18:
			draw_rect(r.grow(2.0), UiKit.HWANG_HI, false, 1.0)
		if ft < 1.2:
			var ax: float = roundf(clampf(foot.x, r.position.x + 6.0, r.end.x - 6.0))
			var ay: float = r.end.y + 3.0 + roundf(2.0 * sin(ft * 14.0))
			for i in 4:
				draw_rect(Rect2(ax - float(3 - i), ay + float(i), float(7 - 2 * i), 1.0), Color(UiKit.HWANG_HI, fade))
	var tc: Color = Color(UiKit.HWANG_HI if hot else UiKit.HANJI_UI, fade)
	UiKit.text(self, _f_big, bs, Vector2(r.position.x + 7.0, r.position.y + 13.0), _line1, tc, 0, false)
	if _line2 != "":
		UiKit.text(self, _f_small, ss, Vector2(r.position.x + 7.0, r.position.y + 25.0), _line2, Color(UiKit.HANJI, fade), 0, false)


## ① 아이콘 비행: 가운데 → 칸. 큰 아이콘은 반쯤 날면 16px 아이콘으로 바뀐다(배율 없이 1배 두 장). 뒤에 금 점 세 개.
func _draw_fly() -> void:
	var target: Rect2 = _target_rect()
	if target.size.x <= 0.0:
		return
	if _t <= FLY_S:
		var k: float = _t / FLY_S
		var e: float = k * k * (3.0 - 2.0 * k)
		var to: Vector2 = target.get_center()
		var ctrl: Vector2 = Vector2(_from.x, to.y + 40.0)
		for j in 3:
			var kk: float = clampf(e - 0.06 * float(j + 1), 0.0, 1.0)
			var tp: Vector2 = _bez(_from, ctrl, to, kk)
			var d: float = 2.0 if j == 0 else 1.0
			draw_rect(Rect2(roundf(tp.x) - 1.0, roundf(tp.y) - 1.0, d, d), UiKit.HWANG_HI if j == 0 else UiKit.HWANG)
		var p: Vector2 = _bez(_from, ctrl, to, e)
		_draw_icon(Vector2(roundf(p.x), roundf(p.y)), k < 0.55)
	elif _t <= FLY_S + BURST_S:
		var b: float = (_t - FLY_S) / BURST_S
		var g: float = roundf(1.0 + 6.0 * UiKit.ease_out_cubic(b))
		draw_rect(target.grow(g), UiKit.HWANG_HI if b < 0.5 else UiKit.HWANG, false, 1.0)
		if b < 0.35:
			draw_rect(target.grow(1.0), UiKit.HANJI_UI, false, 1.0)
		for i in 4:   # 네 모서리 불똥
			var cx: float = (target.position.x - g - 1.0) if i % 2 == 0 else (target.end.x + g)
			var cy: float = (target.position.y - g - 1.0) if i < 2 else (target.end.y + g)
			draw_rect(Rect2(cx, cy, 1, 1), UiKit.HWANG_HI)


func _bez(a: Vector2, c: Vector2, b: Vector2, k: float) -> Vector2:
	return a.lerp(c, k).lerp(c.lerp(b, k), k)


func _draw_icon(c: Vector2, big: bool) -> void:
	if _kind == "weapon":
		var t: Texture2D = UiKit.weapon_icon(_id, not big)
		if t != null:
			var reg: Rect2 = UiKit.icon_region(t)
			var pos: Vector2 = c - (reg.size * 0.5).round()
			var frame: Rect2 = Rect2(pos - Vector2(2, 2), reg.size + Vector2(4, 4))
			draw_rect(frame, Color(UiKit.MEOK, 0.9))
			draw_rect(frame, _accent, false, 1.0)
			draw_texture_rect_region(t, Rect2(pos, reg.size), reg)
			return
	var s: float = 22.0 if big else 13.0
	var r: Rect2 = Rect2((c - Vector2(s, s) * 0.5).round(), Vector2(s, s))
	UiKit.draw_glyph_medallion(self, r, _id, _white, _f_big if big else _f_small, UiKit.SZ_BODY if big else UiKit.SZ_SMALL)


## 날아갈 칸: 무구 = 무구 줄의 그 칸, 아이템 = 아이템 줄의 그 칸. 그 밖(신령의 힘·충전)은 날지 않는다.
func _target_rect() -> Rect2:
	var wm: WeaponManager = Game.weapons as WeaponManager
	if wm == null:
		return Rect2()
	if _kind == "weapon":
		for i in mini(wm.slot_count(), 6):
			var w: WeaponBase = wm.weapon_at(i)
			if w != null and String(w.id) == _id:
				return Rect2(SLOT0 + Vector2(i * 20, 0), Vector2(18, 18))
	elif _kind == "passive":
		var j: int = wm.passive_order.find(StringName(_id))
		if j >= 0 and j < 6:
			return Rect2(PSV0 + Vector2(j * 15, 0), Vector2(13, 13))
	return Rect2()
