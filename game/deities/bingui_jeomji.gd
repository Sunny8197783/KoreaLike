extends CanvasLayer
## 빙의 점지(06 §7.7): 빙의 직후 그 신령의 권능 카드(완성 4장 = 공통 3 + 면 전용 1 / 미완 2장·몸주 3장) 중 하나를 받는다. 소유: deities.
## 게임 시계는 TrialDirector 가 Game.push_pause(&"bingui_jeomji") 로 멈춘다. 이 층은 실시간(_process delta)으로만 움직인다.
## 입력: 1~4 직접, ←/→ + Enter/Space, 마우스. 열린 뒤 0.35초 잠금 + 눌려 있던 키는 한 번 떼야 인식. --autotest 는 0.6초 뒤 자동 선택.
## 색: 카드 바탕 한지빛, 위엄 = 적 + 칼(◆) 표식, 가호 = 한지 + ○ 표식(색만으로 구분하지 않음). 백(#f2ece0) 미사용.
## 문자열·배치는 open() 에서 한 번만 만든다(매 프레임 할당 없음).
## 스테이지 1 시험(재설계 M6, td.st_live): 처음 보는 사람 말로 — "네 장 중 하나만 골라요 · 이번 판 끝까지 가요". 절반 성공·자세한 숫자 줄은 없다.
## 글자 크기 크게(UiKit.text_large): 글 단계마다 한 칸 올리고 줄 간격도 따라간다(_fs_*).
## 디버그(--autotest): --jeomji-shot=<png 절대 경로> 열린 뒤 0.7초에 화면을 2배로 저장(숨은 창 캡처용, 그때까지 고르지 않는다).

const Defs := preload("res://deities/deity_defs.gd")

const CARD_W: float = 140.0
const CARD_H: float = 176.0
const CARD_GAP: float = 10.0
const CARD_Y: float = 96.0
const ST_CARD_H: float = 148.0      # 스테이지 1 시험: 자세한 숫자 줄이 없어 짧다 — 남은 자리는 제목 쪽 숨통으로
const ST_CARD_Y: float = 106.0
const LOCK_S: float = 0.35
const STAGGER: float = 0.06
const ANIM: float = 0.22
const CLOSE_S: float = 0.28

const C_HANJI: Color = Color(0.913, 0.863, 0.753, 1.0)
const C_HANJI_DK: Color = Color(0.698, 0.616, 0.463, 1.0)
const C_PAPER: Color = Color(0.87, 0.81, 0.69, 1.0)
const C_JEOK: Color = Color(0.784, 0.196, 0.176, 1.0)
const C_JEOK_HI: Color = Color(0.894, 0.376, 0.31, 1.0)
const C_MEOK: Color = Color(0.055, 0.043, 0.086, 1.0)
const C_MEOK2: Color = Color(0.133, 0.11, 0.18, 1.0)
const C_INK: Color = Color(0.16, 0.12, 0.13, 1.0)
const C_HWANG: Color = Color(0.91, 0.725, 0.192, 1.0)
const C_CHEONG: Color = Color(0.165, 0.36, 0.667, 1.0)

const HELD: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"confirm", &"ui_accept", &"choice_1", &"choice_2", &"choice_3"]
## 등급 표기(쉬운 말): 길·평·대길은 설명 없이 읽히지 않는다(검토 11-26)
const GRADE_KO: Dictionary = {"평": "보통", "길": "좋음", "대길": "아주 좋음"}
const TYPE_KO: Dictionary = {"ptype_ta": "공격", "ptype_hae": "풀어 주기", "ptype_haeng": "넋 동무 · 흰 길", "ptype_su": "지킴 · 회복", "ptype_un": "운 · 보상"}

var dir: Node = null

var _c: Control
var _font: Font
var _bold: Font
var _small: Font
var _brush: Font
var _open: bool = false
var _t: float = 0.0
var _lock: float = 0.0
var _need_release: bool = false
var _auto: float = -1.0
var _focus: int = 0
var _picked: int = -1
var _close_t: float = 0.0
var _n: int = 0
var _deity: StringName = &""
var _face: StringName = &""
var _dcol: Color = C_HANJI

# 카드 표시 자료(open 시 1회)
var _name: PackedStringArray = PackedStringArray()
var _desc: PackedStringArray = PackedStringArray()
var _type: PackedStringArray = PackedStringArray()
var _grade: PackedStringArray = PackedStringArray()
var _lvl: PackedStringArray = PackedStringArray()
var _tag: PackedStringArray = PackedStringArray()
var _gmult: PackedFloat32Array = PackedFloat32Array()
var _is_face: PackedByteArray = PackedByteArray()
var _s_title: String = ""
var _s_sub: String = ""
var _s_hint: String = ""
var _s_keep: String = ""      # 첫 빙의 고르기: '받은 힘은 이번 판 끝까지 간다'
var _detail: PackedStringArray = PackedStringArray()   # 숫자 자세히(작게)
var _opens: int = 0
var _st: bool = false         # 스테이지 1 시험의 카드 화면
var _wrapd: Array[PackedStringArray] = []      # 카드마다 줄바꿈한 쉬운 말 · 자세히
var _wrapt: Array[PackedStringArray] = []
# 글 단계(크게면 한 칸 위): 본문 12/15 · 보조 10/12
var _fs_b: int = 12
var _fs_s: int = 10
var _cy: float = CARD_Y
var _ch: float = CARD_H
var _shot: String = ""
const COUNT_KO: Array[String] = ["", "한", "두", "세", "네"]


func _ready() -> void:
	_c = Control.new()
	_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_c.draw.connect(_on_draw)
	_c.visible = false
	add_child(_c)
	# 글꼴: UiKit 단계(T3 12 / T4 10 / 이름 Bold 12)를 직접 쓴다(design/19 §4.1)
	UiKit.setup_fonts()
	_font = UiKit.body()
	_bold = UiKit.bold()
	_small = UiKit.small()
	var bf: FontFile = load("res://assets/fonts/nanum_brush/NanumBrushScript-Regular.ttf") as FontFile
	if bf != null:
		bf = bf.duplicate() as FontFile
		bf.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		_brush = bf
	else:
		_brush = _font
	set_process(false)
	set_process_input(false)


## TrialDirector 가 호출. cards = deity_powers.jeomji_cards() 결과.
func open(cards: Array[Dictionary], deity: StringName, face: StringName, complete: bool) -> void:
	_n = mini(4, cards.size())
	_deity = deity
	_face = face
	_dcol = Defs.color(deity)
	_st = dir != null and (dir as TrialDirector).st_live
	_set_sizes()
	_cy = ST_CARD_Y if _st else CARD_Y
	_ch = (ST_CARD_H + (18.0 if UiKit.text_large else 0.0)) if _st else CARD_H
	_name.resize(_n)
	_desc.resize(_n)
	_detail.resize(_n)
	_type.resize(_n)
	_grade.resize(_n)
	_lvl.resize(_n)
	_tag.resize(_n)
	_gmult.resize(_n)
	_is_face.resize(_n)
	for i in _n:
		var c: Dictionary = cards[i]
		_name[i] = String(c.get("name", ""))
		# 큰 줄 = deities.json powers[].plain_ko(쉬운 말), 작은 줄 = 숫자 자세히(처음 세 판은 숨김)
		var plain: String = _power_plain(deity, String(c.get("power_id", "")))
		_desc[i] = plain if plain != "" else String(c.get("desc", ""))
		_detail[i] = String(c.get("desc", "")) if plain != "" and not _st and not _easy() else ""
		_type[i] = String(TYPE_KO.get(String(c.get("type", "")), "신령의 힘"))
		_grade[i] = String(GRADE_KO.get(String(c.get("grade_name", "평")), String(c.get("grade_name", ""))))
		_gmult[i] = float(c.get("grade_mult", 1.0))
		var lv: int = int(c.get("level", 1))
		_lvl[i] = "새 힘" if lv <= 1 else "Lv %d→%d" % [lv - 1, lv]
		var f: String = String(c.get("face", "common"))
		_is_face[i] = 0 if f == "common" else 1
		if f == "common":
			_tag[i] = ""
		elif f == "wieom":
			_tag[i] = "◆ 싸움으로 얻은 힘" if _st else "◆ 싸워 이긴 힘"
			_type[i] = ""      # 면 카드는 꼬리표가 면을 말한다 — 힘 종류('풀어 주기' 등)를 겹쳐 적으면 서로 어긋나 보인다
		else:
			_tag[i] = "○ 모심으로 얻은 힘" if _st else "○ 모셔 받은 힘"
			_type[i] = ""
	_s_title = "%s의 힘" % Defs.short_name(deity)
	if complete:
		_s_sub = "신령의 힘이 실렸다 — 하나를 고르세요"
	else:
		_s_sub = "절반 성공 — %d장 중 하나를 고르세요" % _n
	# 시련 수행이 카드 등급을 정한다(trial_director._set_perf) — 잘 모시면 보상이 달라진다는 것을 말로 알린다.
	var pt: StringName = StringName(String(dir.get("perf_tier"))) if dir != null else &""
	match pt:
		&"clean_bonus", &"clean":
			_s_sub = "깔끔하게 이겼다 — 좋은 카드가 나온다. 하나를 고르세요"
		&"bonus":
			_s_sub = "정성이 닿았다 — 아주 좋은 카드가 나오기 쉽다. 하나를 고르세요"
		&"incomplete":
			_s_sub = "절반 성공 — %d장 중 하나를 고르세요" % _n
	_opens += 1
	_s_keep = "받은 힘은 이번 판 끝까지 간다" if _opens == 1 else ""
	if _st:
		_s_keep = "%s 장 중 하나만 골라요 · 이번 판 끝까지 써요" % COUNT_KO[_n]
		match pt:
			&"clean_bonus", &"clean":
				_s_sub = "깔끔하게 이겨서 모두 '좋음' 이상이에요"
			&"bonus":
				_s_sub = "정성이 닿아 '아주 좋음'이 잘 나와요"
			_:
				_s_sub = "시험을 통과해 받는 신령의 힘이에요"
	_s_hint = TouchUi.pick("1~%d 바로 고르기   ·   ← → 옮기고 Enter" % _n, "고를 것을 탭하세요")
	_wrapd.resize(_n)
	_wrapt.resize(_n)
	for i in _n:
		_wrapd[i] = UiKit.wrap(_font, _fs_b, _desc[i], CARD_W - 12.0, 4)
		_wrapt[i] = UiKit.wrap(_small, _fs_s, _detail[i], CARD_W - 12.0, 2) if _detail[i] != "" else PackedStringArray()
	_log_open()
	_open = true
	_t = 0.0
	_lock = LOCK_S
	_need_release = true
	_picked = -1
	_close_t = 0.0
	_focus = 0
	_auto = 0.6 if Game.autotest else -1.0
	_shot = DebugTools.arg("jeomji-shot", "") if Game.autotest else ""
	if _shot != "":
		_auto = 1.2
	_c.visible = true
	set_process(true)
	set_process_input(true)
	Audio.play_sfx(&"sfx_ui_jeomji_open", &"UI")


## 글 단계와 글꼴(설정 '글자 크기 크게'면 한 칸 위 — 15px 는 Galmuri14, 12px 는 Galmuri11).
## 연습 굿판·옛 판 카드(176px, 숫자 줄 있음)는 예전 그대로 12/10 — 큰 글자는 스테이지 1 시험 카드에만(그 배치만 실측했다).
func _set_sizes() -> void:
	_fs_b = UiKit.sz(&"body") if _st else UiKit.SZ_BODY
	_fs_s = UiKit.sz(&"small") if _st else UiKit.SZ_SMALL
	_font = UiKit.font_sz(_fs_b)
	_bold = UiKit.font_sz(_fs_b, true)
	_small = UiKit.font_sz(_fs_s)


## 검사 줄(--autotest, 시험 글 검사 tools/check_trial_hud.sh): 제목·안내·카드가 화면 안에 다 들어가는가.
func _log_open() -> void:
	if not Game.autotest or not _st:
		return
	var w: float = _c.get_viewport_rect().size.x
	var cut: int = 0
	for i in _n:
		for ln: String in _wrapd[i]:
			if ln.ends_with("…") or _font.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs_b).x > CARD_W - 8.0:
				cut += 1
		if _bold.get_string_size(_name[i], HORIZONTAL_ALIGNMENT_LEFT, -1, _fs_b).x > CARD_W - 8.0:
			cut += 1
	var tw: float = maxf(_bold.get_string_size(_s_keep, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs_b).x, _font.get_string_size(_s_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs_b).x)
	var cw: float = float(_n) * CARD_W + float(_n - 1) * CARD_GAP
	print("[trialhud] cards n=%d fit=%s cut=%d '%s' / '%s' / '%s' [%s] [%s]" % [_n, cw <= w and tw <= w - 20.0, cut, _s_title, _s_keep, _s_sub,
		" | ".join(_name), " | ".join(_desc)])


## --jeomji-shot: 카드가 다 앉은 뒤(0.7초) 한 장.
func _save_shot() -> void:
	var path: String = _shot
	_shot = ""
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		return
	img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	img.save_png(path)


## 권능 쉬운 말(deities.json powers[].plain_ko). 없으면 "".
func _power_plain(deity: StringName, pid: String) -> String:
	var pl: Variant = Data.deity(String(deity)).get("powers", [])
	if pl is Array:
		for p: Variant in pl:
			if p is Dictionary and String((p as Dictionary).get("id", "")) == pid:
				return String((p as Dictionary).get("plain_ko", ""))
	return ""


## 처음 세 판: 숫자 자세히 줄을 숨긴다(점지 카드와 같은 규칙, design/19 §4.3)
func _easy() -> bool:
	var force: String = DebugTools.arg("easy-cards", "") if OS.is_debug_build() else ""   # 캡처용(levelup 과 같은 인자)
	if force != "":
		return force == "1"
	if Game.tutorial_mode:
		return false
	return Save.has_method(&"runs_done") and int(Save.call(&"runs_done")) < 3


func _any_held() -> bool:
	for a: StringName in HELD:
		if InputMap.has_action(a) and Input.is_action_pressed(a):
			return true
	return false


func _process(delta: float) -> void:
	if not _open:
		return
	_t += delta
	if _shot != "" and _t >= 0.7 and DisplayServer.get_name() != "headless":
		_save_shot()
	if _picked >= 0:
		_close_t += delta
		if _close_t >= CLOSE_S:
			_finish()
			return
	else:
		if _lock > 0.0:
			_lock -= delta
		if _need_release and not _any_held():
			_need_release = false
		if _auto >= 0.0:
			_auto -= delta
			if _auto < 0.0:
				_pick(_auto_choice())
	_c.queue_redraw()


## 봇: 면 전용 카드를 먼저(없으면 등급 높은 것).
func _auto_choice() -> int:
	var best: int = 0
	var bs: float = -1.0
	for i in _n:
		var s: float = _gmult[i] + (0.5 if _is_face[i] == 1 else 0.0)
		if s > bs:
			bs = s
			best = i
	return best


func _card_rect(i: int) -> Rect2:
	var vs: Vector2 = _c.size
	var total: float = float(_n) * CARD_W + float(_n - 1) * CARD_GAP
	var x0: float = roundf((vs.x - total) * 0.5)
	return Rect2(x0 + float(i) * (CARD_W + CARD_GAP), _cy, CARD_W, _ch)


func _input(event: InputEvent) -> void:
	if not _open or _picked >= 0:
		return
	if event is InputEventMouseMotion:
		var mp: Vector2 = (event as InputEventMouseMotion).position
		for i in _n:
			if _card_rect(i).has_point(mp):
				_focus = i
		return
	if _lock > 0.0 or _need_release:
		if event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton:
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			for i in _n:
				if _card_rect(i).has_point(mb.position):
					_pick(i)
					get_viewport().set_input_as_handled()
					return
		return
	if event is InputEventKey:
		var ke: InputEventKey = event
		if ke.pressed and not ke.echo:
			var k: int = ke.physical_keycode if ke.physical_keycode != 0 else ke.keycode
			var idx: int = -1
			if k >= KEY_1 and k <= KEY_4:
				idx = k - KEY_1
			elif k >= KEY_KP_1 and k <= KEY_KP_4:
				idx = k - KEY_KP_1
			if idx >= 0:
				if idx < _n:
					_pick(idx)
				get_viewport().set_input_as_handled()
				return
	if _act(event, &"move_left") or _act(event, &"ui_left"):
		_focus = (_focus + _n - 1) % _n
		Audio.play_sfx(&"sfx_ui_move", &"UI", -6.0)
		get_viewport().set_input_as_handled()
	elif _act(event, &"move_right") or _act(event, &"ui_right"):
		_focus = (_focus + 1) % _n
		Audio.play_sfx(&"sfx_ui_move", &"UI", -6.0)
		get_viewport().set_input_as_handled()
	elif _act(event, &"confirm") or _act(event, &"ui_accept"):
		_pick(_focus)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey or event is InputEventJoypadButton:
		# 점지 중에는 다른 키(일시정지 등)가 뒤로 새지 않게 막는다
		get_viewport().set_input_as_handled()


func _act(event: InputEvent, a: StringName) -> bool:
	return InputMap.has_action(a) and event.is_action_pressed(a)


func _pick(i: int) -> void:
	if _picked >= 0 or i < 0 or i >= _n:
		return
	_picked = i
	_focus = i
	_close_t = 0.0
	Audio.play_sfx(&"sfx_ui_jeomji_pick", &"UI")


func _finish() -> void:
	var i: int = _picked
	_open = false
	_picked = -1
	_c.visible = false
	set_process(false)
	set_process_input(false)
	if dir != null:
		dir.call("on_jeomji_chosen", i)


# ─── 그리기 ────────────────────────────────────────────────────────────

func _text(pos: Vector2, s: String, size: int, col: Color, align: HorizontalAlignment, width: float, f: Font = null, outline: bool = false) -> void:
	if s == "":
		return
	var fo: Font = f if f != null else _font
	var p: Vector2 = Vector2(roundf(pos.x), roundf(pos.y))
	if outline:
		fo.draw_string_outline(_c.get_canvas_item(), p, s, align, width, size, 4, Color(C_MEOK, col.a * 0.9))
	fo.draw_string(_c.get_canvas_item(), p, s, align, width, size, col)


func _on_draw() -> void:
	if not _open:
		return
	var vs: Vector2 = _c.size
	var cx: float = roundf(vs.x * 0.5)
	var k_in: float = clampf(_t / 0.25, 0.0, 1.0)
	var k_out: float = clampf(_close_t / CLOSE_S, 0.0, 1.0) if _picked >= 0 else 0.0
	var dim: float = 0.86 * k_in * (1.0 - k_out)   # 0.72 → 0.86: 뒤 HUD 목표 줄이 붓 제목과 겹쳐 읽히지 않게
	_c.draw_rect(Rect2(Vector2.ZERO, vs), Color(C_MEOK, dim))
	# 위아래 금줄 띠(신령색)
	_c.draw_rect(Rect2(0, 30, vs.x, 1), Color(_dcol, 0.7 * k_in * (1.0 - k_out)))
	_c.draw_rect(Rect2(0, vs.y - 31, vs.x, 1), Color(_dcol, 0.7 * k_in * (1.0 - k_out)))
	var ta: float = k_in * (1.0 - k_out)
	var fc: Color = C_JEOK_HI if _face == &"wieom" else C_HANJI
	var ty0: float = 50.0 if _s_keep != "" else 62.0
	if _st:
		ty0 = 56.0               # 붓 글이 위 띠(y 30)에 걸리지 않게
	var kd: float = (22.0 + float(_fs_b - UiKit.SZ_BODY) * 0.7 if _st else 18.0)      # 붓 글 꼬리가 다음 줄을 덮지 않게(큰 글자는 2px 더)
	_text(Vector2(cx - 300, ty0), _s_title, 32, Color(fc, ta), HORIZONTAL_ALIGNMENT_CENTER, 600.0, _brush, true)
	if _s_keep != "":
		_text(Vector2(cx - 300, ty0 + kd), _s_keep, _fs_b, Color(C_HWANG, ta), HORIZONTAL_ALIGNMENT_CENTER, 600.0, _bold, true)
	_text(Vector2(cx - 300, ty0 + (kd + 3.0 + float(_fs_b) if _s_keep != "" else 20.0)), _s_sub, _fs_b, Color(C_HANJI, ta), HORIZONTAL_ALIGNMENT_CENTER, 600.0, null, true)
	for i in _n:
		_draw_card(i, k_out)
	if _picked < 0:
		var ha: float = 0.0 if _lock > 0.0 else 0.85
		_text(Vector2(cx - 300, _cy + _ch + 26), _s_hint, _fs_s, Color(C_HANJI_DK.lightened(0.2), ha), HORIZONTAL_ALIGNMENT_CENTER, 600.0, _small, true)


func _draw_card(i: int, k_out: float) -> void:
	var r: Rect2 = _card_rect(i)
	var k: float = clampf((_t - float(i) * STAGGER) / ANIM, 0.0, 1.0)
	if k <= 0.0:
		return
	var e: float = 1.0 - pow(1.0 - k, 3.0)
	var a: float = e
	var oy: float = roundf((1.0 - e) * 22.0)
	var sel: bool = i == _focus and _lock <= 0.0
	if _picked >= 0:
		if i == _picked:
			oy = -roundf(6.0 * sin(k_out * PI))
			a = 1.0 - maxf(0.0, k_out - 0.6) / 0.4
		else:
			a = 1.0 - clampf(k_out / 0.4, 0.0, 1.0)
			oy = roundf(k_out * 14.0)
	elif sel:
		oy -= 4.0
	if a <= 0.0:
		return
	r.position.y += oy
	var is_face: bool = _is_face[i] == 1
	var band: Color = _dcol
	# 그림자 · 바탕
	_c.draw_rect(Rect2(r.position + Vector2(2, 3), r.size), Color(C_MEOK, 0.6 * a))
	_c.draw_rect(r, Color(C_PAPER, a))
	_c.draw_rect(Rect2(r.position, Vector2(r.size.x, 22)), Color(band.darkened(0.45), a))
	_c.draw_rect(Rect2(r.position + Vector2(0, 22), Vector2(r.size.x, 1)), Color(band, a))
	# 테두리(먹 1px + 선택 시 신령색 2px)
	_c.draw_rect(r, Color(C_INK, a), false, 1.0)
	if sel or i == _picked:
		var pulse: float = 0.75 + 0.25 * sin(_t * 9.0)
		_c.draw_rect(r.grow(2.0), Color(C_HWANG if i == _picked else band.lightened(0.3), a * pulse), false, 2.0)
	# 단청 모서리(네 귀 3px)
	for q in 4:
		var cxp: float = r.position.x + (1.0 if q % 2 == 0 else r.size.x - 4.0)
		var cyp: float = r.position.y + (r.size.y - 4.0 if q >= 2 else 23.0)
		_c.draw_rect(Rect2(cxp, cyp, 3, 3), Color(C_JEOK if is_face and _face == &"wieom" else C_CHEONG, 0.8 * a))
	# 번호 · 등급
	_text(r.position + Vector2(5, 15), str(i + 1), _fs_b, Color(C_HANJI, a), HORIZONTAL_ALIGNMENT_LEFT, 20.0, _bold)
	var gcol: Color = C_HANJI_DK
	if _gmult[i] >= 1.55:
		gcol = C_HWANG
	elif _gmult[i] >= 1.25:
		gcol = C_HANJI
	var gw: float = 56.0 if _fs_b <= 12 else 70.0      # 등급 글 칸('아주 좋음' 12px 47 · 15px 64)
	_text(r.position + Vector2(r.size.x - 5.0 - gw, 15), _grade[i], _fs_b, Color(gcol, a), HORIZONTAL_ALIGNMENT_RIGHT, gw, _bold)
	if _gmult[i] >= 1.55:
		_c.draw_rect(Rect2(r.position.x + r.size.x - 6.0 - gw, r.position.y + 16.0 - float(_fs_b), gw + 2.0, float(_fs_b) + 3.0), Color(C_HWANG, 0.7 * a), false, 1.0)
	_text(r.position + Vector2(18.0 if _fs_b <= UiKit.SZ_BODY else 21.0, 15), _lvl[i], _fs_s, Color(C_HANJI_DK.lightened(0.2), a), HORIZONTAL_ALIGNMENT_LEFT, 70.0, _small)
	# 이름(Bold 12 — 아이템 이름에 붓 금지, design/19 §4.1)
	_text(r.position + Vector2(4, 42), _name[i], _fs_b, Color(C_INK, a), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8.0, _bold)
	# 면 표식
	var tcol: Color = C_INK
	if is_face:
		tcol = C_JEOK if _face == &"wieom" else Color(0.36, 0.28, 0.2)
	_text(r.position + Vector2(4, 57), _tag[i], _fs_s, Color(tcol, a), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8.0, _small)
	_c.draw_rect(Rect2(r.position.x + 10, r.position.y + 63, r.size.x - 20, 1), Color(C_INK, 0.35 * a))
	# 큰 줄(쉬운 말, T3 12, 최대 4줄) + 숫자 자세히(T4 10, 최대 3줄)
	var ly: float = r.position.y + 80.0
	if _st:
		# 구분선과 종류 줄 사이 한가운데(두 줄짜리 설명이 위에 매달려 보이지 않게)
		var lh: float = float(_fs_b) + 2.0
		ly = roundf((ly - float(_fs_b) + r.end.y - 20.0 - lh * float(_wrapd[i].size())) * 0.5) + float(_fs_b) - 2.0
	for ln: String in _wrapd[i]:
		_text(Vector2(r.position.x + 4, ly), ln, _fs_b, Color(C_INK, a), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8.0)
		ly += float(_fs_b) + 2.0
	if _detail[i] != "":
		var dy: float = maxf(ly + 4.0, r.position.y + 140.0)
		for ln2: String in _wrapt[i]:
			_text(Vector2(r.position.x + 4, dy), ln2, _fs_s, Color(0.36, 0.28, 0.2, a), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8.0, _small)
			dy += float(_fs_s) + 2.0
	# 종류
	_text(r.position + Vector2(4, r.size.y - 7), _type[i], _fs_s, Color(0.36, 0.28, 0.2, a), HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 8.0, _small)
