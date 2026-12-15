extends CanvasLayer
## 첫 판 수업 화면: 어둠 + 가르칠 것만 비추는 빛 + 금빛 화살표 + 글(제목·한 줄·그림) + 넘기기 입력. 소유: L.
## 감독(lesson_director.gd)이 틱 고리에서 부르고, 여기서는 실시간으로 그리고 입력만 받는다 — 시뮬을 바꾸지 않는다.
##   넘김은 next_req / skip_req 로 남기고 감독이 다음 물리 프레임에 읽는다.
## 층: HUD(10)·시험 HUD(12)·폰 조이스틱(15) 위, 레벨업·쉼 창(20) 아래.
## 색: 어둠 = 먹, 화살표·테 = 금(흰색은 풀어 줌, 자홍은 위험 예약).

const TUT := preload("res://ui/intro/tut_draw.gd")
const SPOT: Shader = preload("res://ui/lesson/spot.gdshader")

const DIM_A: float = 0.74
const OUT: Color = Color("1a1a1a")
const HUD_TOP: float = 64.0                  # 이 위는 시계·무기 칸 — 글 판을 두지 않는다
const ICON: float = 40.0
const DEMO := preload("res://ui/card_demo.gd")
## 베기·풀기·흰 길 감싸기 비교 그림을 붙이는 수업(사용자 요청: "흰길로 감싸면 뭐가 좋고 그냥 죽이면 뭐가 좋은지도 알기 쉽게")
const COMPARE_IDS: Array[StringName] = [&"soul", &"ring"]
const CMP_H: float = 66.0                    # 비교 그림 줄 높이(칸 3개, 그림 52 + 글 한 줄)
const CMP_W: float = 104.0                   # 칸 하나 너비
var _demo: RefCounted = null
const R_FROM: float = 330.0                  # 빛이 이만큼에서 좁아든다
const HOLD_KEYS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down"]

enum M { OFF, LEAD, SHOW, CLOSE }

var next_req: bool = false
var skip_req: bool = false

var _m: int = M.OFF
var _t: float = 0.0                          # 이 단계가 시작된 뒤(실시간)
var _lead: float = 0.35
var _clock: float = 0.0                      # 반짝임
var _dim: ColorRect
var _mat: ShaderMaterial
var _ui: Control
var _dim_k: float = 0.0
var _dim_from: float = 0.0
# 빛(0 = 가르칠 것, 1 = 곁들임)
var _lk: PackedInt32Array = PackedInt32Array([0, 0])            # 0 없음 1 동그라미 2 네모 3 길
var _lw: PackedByteArray = PackedByteArray([0, 0])              # 1 = 월드 좌표
var _lp: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO])
var _la: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO])      # 반지름 / 반폭·반높이
var _ld: PackedVector2Array = PackedVector2Array([Vector2.RIGHT, Vector2.RIGHT])
var _lc: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO])      # 이번 프레임 화면 자리
var _gap_on: bool = false                    # 둘째 빛 = 포위의 틈(화면 안으로 당겨 비춘다)
# 바깥으로 가리키는 화살표(떼·포위·위험)
var _an: int = 0
var _ap: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _ad: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _ar: PackedFloat32Array = PackedFloat32Array([0, 0, 0, 0])
# 글 판
var _id: StringName = &""
var _title: String = ""
var _text: String = ""
var _keys: String = ""
var _do: bool = false
var _pr: Rect2 = Rect2()
var _below: bool = true                      # 글 판이 빛 아래에 있나(화살표는 그 반대쪽에서 내려온다)
var _tex: Texture2D = null
var _reg: Rect2 = Rect2()
var _hint: String = ""
var _lock: float = 0.6
var _move_lock: float = 1.5
var _auto: float = -1.0
var _stick_rest: bool = false
# 해 보기 안내(멈추지 않음) · 알림
var _p_on: bool = false
var _p_title: String = ""
var _p_text: String = ""
var _p_t: float = 0.0
var _p_chip: Rect2 = Rect2()
var _toast_t: float = 0.0
var _toast_dur: float = 0.0
var _toast_title: String = ""
var _toast_text: String = ""
var _toast_gold: bool = true
# 폰: 멈추기 전에 걷던 손가락을 이어 준다
var _fi: int = -1
var _fp: Vector2 = Vector2.ZERO
var _keep_i: int = -1
var _keep_o: Vector2 = Vector2.ZERO
var _tri: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
var _icons: Dictionary = {}


func _ready() -> void:
	layer = 17
	process_mode = Node.PROCESS_MODE_ALWAYS
	UiKit.setup_fonts()
	_dim = ColorRect.new()
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = SPOT
	_dim.material = _mat
	_dim.visible = false
	add_child(_dim)
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ui.draw.connect(_draw_ui)
	add_child(_ui)
	set_process(false)


## 창을 다시 눌러 돌아온 그 클릭이 수업을 넘기지 않게.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and _m == M.SHOW:
		_lock = maxf(_lock, _t + 0.35)


# ─── 빛과 화살표(감독이 정한다) ───────────────────────────────────────────

func light_world(i: int, p: Vector2, r: float) -> void:
	_lk[i] = 1
	_lw[i] = 1
	_lp[i] = p
	_la[i] = Vector2(r, r)
	if i == 0:
		_gap_on = false


func light_band(i: int, p: Vector2, d: Vector2, half: float) -> void:
	_lk[i] = 3
	_lw[i] = 1
	_lp[i] = p
	_la[i] = Vector2(half, half)
	_ld[i] = d.normalized() if d.length_squared() > 0.0001 else Vector2.RIGHT


func light_rect(i: int, r: Rect2) -> void:
	_lk[i] = 2
	_lw[i] = 0
	_lp[i] = r.get_center()
	_la[i] = r.size * 0.5 + Vector2(3, 3)


## HUD 의 자리(hud.gd 와 같은 좌표): 경험치 막대 = 맨 위 한 줄, 무기 칸 = 왼쪽 위 여섯 칸.
func light_screen(i: int, what: StringName) -> void:
	match what:
		&"xp":
			light_rect(i, Rect2(0, 0, _ui.size.x, 4))
		&"slots":
			light_rect(i, Rect2(6, 7, 118, 18))


## 포위: 무당에게서 가장 가까이 보이는 금빛 틈(화면 밖이면 그쪽 가장자리).
func light_gap(pp: Vector2, gaps: PackedFloat32Array, rad: float) -> void:
	var best: float = INF
	for a: float in gaps:
		var d: Vector2 = Vector2.from_angle(a)
		# 화면은 가로로 넓다 — 가로 쪽 틈이 더 잘 보인다
		var cost: float = absf(d.y) * 1.78
		if cost < best:
			best = cost
			_lp[1] = pp + d * rad
	if best == INF:
		return
	_lk[1] = 1
	_lw[1] = 1
	_la[1] = Vector2(44, 44)
	_gap_on = true


func light_off(i: int) -> void:
	_lk[i] = 0


func arrows_off() -> void:
	_an = 0


func arrow_from(p: Vector2, d: Vector2, dist: float) -> void:
	if _an >= _ap.size():
		return
	_ap[_an] = p + Vector2(0, -10)
	_ad[_an] = d.normalized()
	_ar[_an] = dist
	_an += 1


# ─── 단계 ────────────────────────────────────────────────────────────────

func lead(sec: float) -> void:
	_m = M.LEAD
	_t = 0.0
	_lead = maxf(0.05, sec)
	_dim_from = _dim_k
	next_req = false
	skip_req = false
	_toast_t = 0.0
	_start()
	UiSettings.ui_sfx(&"sfx_ui_jeomji_open")


func open(id: StringName, title: String, text: String, keys: String, do_it: bool, lock: float, move_lock: float) -> void:
	_m = M.SHOW
	_t = 0.0
	_id = id
	_title = title
	_text = text
	_keys = keys
	_do = do_it
	_lock = lock
	_move_lock = move_lock
	next_req = false
	skip_req = false
	_stick_rest = _move_vec().length() < 0.3
	_keep_i = int(TouchUi.get(&"_finger"))
	_keep_o = TouchUi.get(&"_origin")
	if Game.autotest:
		_auto = float(DebugTools.arg("lesson-hold", "0.5"))
	_hint = TouchUi.pick("Space · 클릭  계속", "화면을 누르면 계속")
	if not Input.get_connected_joypads().is_empty() and not TouchUi.touch_mode:
		_hint = "Space · A  계속"
	_pick_icon()
	_place()
	_start()


func close() -> void:
	if _m == M.OFF:
		return
	_m = M.CLOSE
	_t = 0.0
	_dim_from = _dim_k
	UiSettings.ui_sfx(&"sfx_ui_confirm")
	# 걷던 손가락·방금 누른 손가락이 아직 닿아 있으면 그대로 걷기로 이어진다(멈춤이 조이스틱을 놓게 했다)
	if TouchUi.touch_mode and _fi >= 0 and not Game.autotest:
		_hand_over.call_deferred()


func _hand_over() -> void:
	if _fi < 0 or Game.is_sim_paused():
		return
	var o: Vector2 = _keep_o if _fi == _keep_i else _fp
	var v: Vector2 = (_fp - o) / float(TouchUi.STICK_R)
	TouchUi.set(&"_finger", _fi)
	TouchUi.set(&"_origin", o)
	TouchUi.stick = v.limit_length(1.0) if v.length() > float(TouchUi.STICK_DEAD) else Vector2.ZERO


func prompt(title: String, text: String, _can_skip: bool) -> void:
	_p_on = true
	_p_title = title
	_p_text = text
	_p_t = 0.0
	skip_req = false
	_start()


func prompt_off() -> void:
	_p_on = false


func toast(title: String, text: String, sec: float, good_news: bool) -> void:
	_toast_title = title
	_toast_text = text
	_toast_dur = sec
	_toast_t = sec
	_toast_gold = good_news
	if good_news:
		UiSettings.ui_sfx(&"sfx_ui_unlock")
	_start()


## 걷기를 해냈다: 짧게 한마디.
func good() -> void:
	toast("좋아요", "", 1.0, true)


func _start() -> void:
	set_process(true)
	_dim.visible = _m != M.OFF
	_sync_light()
	_ui.queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	_clock += delta
	match _m:
		M.LEAD:
			_dim_k = maxf(_dim_from, clampf(_t / _lead, 0.0, 1.0))
		M.SHOW:
			_dim_k = 1.0
			if _auto >= 0.0:
				_auto -= delta
				if _auto < 0.0:
					next_req = true
			_poll_stick()
		M.CLOSE:
			_dim_k = _dim_from * (1.0 - clampf(_t / 0.16, 0.0, 1.0))
			if _t >= 0.16:
				_m = M.OFF
				_dim_k = 0.0
				_dim.visible = false
	if _p_on:
		_p_t += delta
	var sim: float = 0.0 if Game.is_sim_paused() else delta
	_toast_t = maxf(0.0, _toast_t - sim)
	if _m != M.OFF:
		_sync_light()
		if _m == M.SHOW:
			_place_at(false)
	_ui.queue_redraw()
	if _m == M.OFF and not _p_on and _toast_t <= 0.0:
		set_process(false)


## 스틱은 '놓았다가 새로 민 것'만 넘김으로 친다(걷던 채로 멈춘 사람이 글을 못 보고 넘기지 않게).
func _poll_stick() -> void:
	var l: float = _move_vec().length()
	if l < 0.3:
		_stick_rest = true
	elif l > 0.6 and _stick_rest and _t >= _move_lock and _t >= _lock:
		next_req = true


func _move_vec() -> Vector2:
	return Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")


# ─── 입력 ────────────────────────────────────────────────────────────────

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event
		if st.pressed:
			_fi = st.index
			_fp = st.position
		elif st.index == _fi:
			_fi = -1
	elif event is InputEventScreenDrag and (event as InputEventScreenDrag).index == _fi:
		_fp = (event as InputEventScreenDrag).position
	if _m == M.SHOW:
		_input_show(event)
	elif _p_on and not Game.is_sim_paused():
		_input_do(event)


func _input_show(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		# 터치는 삼키지 않는다 — TouchUi 가 '지금은 손가락' 을 알아야 한다(멈춘 동안 조이스틱·쉼 단추는 쉰다)
		if (event as InputEventScreenTouch).pressed and _t >= _lock:
			next_req = true
		return
	if event is InputEventMouseMotion or event is InputEventScreenDrag or event is InputEventJoypadMotion:
		return
	if event is InputEventKey:
		var k: InputEventKey = event
		var kc: Key = k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		if (kc >= KEY_F1 and kc <= KEY_F12) or k.alt_pressed or k.ctrl_pressed or k.meta_pressed:
			return
	get_viewport().set_input_as_handled()       # 쉼 메뉴·HUD 로 새지 않게
	if not event.is_pressed() or event.is_echo() or _t < _lock:
		return
	if event is InputEventMouseButton:
		var b: int = (event as InputEventMouseButton).button_index
		if b == MOUSE_BUTTON_LEFT or b == MOUSE_BUTTON_RIGHT:
			next_req = true
		return
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"cancel"):
		skip_req = true
	elif event.is_action_pressed(&"confirm") or event.is_action_pressed(&"ui_accept"):
		next_req = true
	elif _t >= _move_lock:
		for a: StringName in HOLD_KEYS:
			if event.is_action_pressed(a):
				next_req = true
				return


## 해 보는 동안: Esc / 패드 B / '건너뛰기' 만 받는다. ‖ 단추와 패드 Start 는 평소처럼 쉼 메뉴.
func _input_do(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	var skip: bool = false
	if event is InputEventKey:
		skip = (event as InputEventKey).physical_keycode == KEY_ESCAPE or (event as InputEventKey).keycode == KEY_ESCAPE
	elif event is InputEventJoypadButton:
		skip = (event as InputEventJoypadButton).button_index == JOY_BUTTON_B
	elif event is InputEventScreenTouch:
		skip = _p_chip.grow(8.0).has_point((event as InputEventScreenTouch).position)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		skip = _p_chip.grow(2.0).has_point((event as InputEventMouseButton).position)
	if skip:
		skip_req = true
		get_viewport().set_input_as_handled()


# ─── 자리 ────────────────────────────────────────────────────────────────

func _to_screen(p: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform() * p


func _sync_light() -> void:
	var grow: float = 0.0
	if _m == M.LEAD:
		var k: float = UiKit.ease_out_cubic(clampf(_t / _lead, 0.0, 1.0))
		grow = (1.0 - k) * R_FROM
	elif _m == M.CLOSE:
		grow = 200.0 * clampf(_t / 0.16, 0.0, 1.0)
	_mat.set_shader_parameter(&"px_size", _ui.size)
	_mat.set_shader_parameter(&"dim_col", Color(UiKit.MEOK, DIM_A * _dim_k))
	for i in 2:
		var c: Vector2 = (_to_screen(_lp[i]) if _lw[i] == 1 else _lp[i]).round()
		if i == 1 and _gap_on:
			c = Vector2(clampf(c.x, 46.0, _ui.size.x - 46.0), clampf(c.y, 70.0, _ui.size.y - 50.0))
		_lc[i] = c
		var l: Vector4 = Vector4(float(_lk[i]), c.x, c.y, _la[i].x + (grow if i == 0 else 0.0))
		var m: Vector4 = Vector4(_la[i].y + (grow if i == 0 else 0.0), _ld[i].x, _ld[i].y, 0.0)
		# 곁들인 빛은 다 좁아든 뒤에 켠다
		if i == 1 and _m == M.LEAD:
			l.x = 0.0
		_mat.set_shader_parameter(&"light_a" if i == 0 else &"light_b", l)
		_mat.set_shader_parameter(&"more_a" if i == 0 else &"more_b", m)


## 글 판 크기(열 때 한 번). 자리는 _place_at 이 프레임마다(카메라가 기우는 동안 빛을 따라간다).
func _place() -> void:
	_sync_light()
	var fb: Font = UiKit.font_sz(UiKit.SZ_BIG, true)
	var hs: int = UiKit.sz(&"body")
	var f: Font = UiKit.font_sz(hs)
	var tw: float = maxf(fb.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BIG).x,
		f.get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, hs).x)
	if _keys != "":
		tw = maxf(tw, UiKit.small().get_string_size(_keys, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL).x)
	var w: float = roundf(clampf(tw + ICON + 42.0, 226.0, _ui.size.x - 40.0))
	var h: float = 56.0 + (13.0 if _keys != "" else 0.0)
	if COMPARE_IDS.has(_id):
		w = maxf(w, CMP_W * 3.0 + 4.0 * 2.0 + 16.0)
		h += CMP_H + 4.0
	_pr = Rect2(0, 0, w, h)
	_below = true
	_place_at(true)


## 빛 바로 아래, 자리가 없으면 위. 가로는 늘 가운데(눈이 같은 곳을 찾게). 길(떼)은 길 반대쪽 화면 절반.
## first = 열 때(아래·위를 정한다). 그 뒤에는 정한 쪽을 지키며 높이만 따라간다(판이 위아래로 뛰지 않게).
func _place_at(first: bool) -> void:
	var w: float = _pr.size.x
	var h: float = _pr.size.y
	var c: Vector2 = _lc[0]
	# 카메라가 조금 더 기울어 그것이 가운데로 온다 — 그만큼 미리 본다
	var r: float = _la[0].y
	if _lk[0] == 3:
		# 길은 화면을 가로지른다: 길이 화면 가운데보다 위면 판은 아래 끝, 아래면 위 끝
		var up: bool = c.y > _ui.size.y * 0.5
		if first:
			_below = not up
		var yb: float = _ui.size.y - 30.0 - h if _below else HUD_TOP
		var xb: float = (_ui.size.x - w) * 0.5
		if absf(_ld[0].y) > absf(_ld[0].x):
			# 세로 길: 판을 길 반대쪽 옆으로(가운데 아래·위에 두면 길을 덮는다)
			xb = _ui.size.x - 16.0 - w if c.x < _ui.size.x * 0.5 else 16.0
			yb = clampf(c.y + 40.0, HUD_TOP, _ui.size.y - 30.0 - h)
		_pr = Rect2(roundf(xb), roundf(yb), w, h)
		return
	var room_dn: float = _ui.size.y - 24.0 - (c.y + r + 12.0)
	var room_up: float = (c.y - r - 12.0) - HUD_TOP
	if first:
		_below = room_dn >= h or room_dn >= room_up
	var y: float = c.y + r + 12.0 if _below else c.y - r - 12.0 - h
	y = clampf(y, HUD_TOP, _ui.size.y - 24.0 - h)
	_pr = Rect2(roundf((_ui.size.x - w) * 0.5), roundf(y), w, h)


# ─── 그림 ────────────────────────────────────────────────────────────────

## 수업 id 에 맞는 작은 그림. 없으면 손으로 그린다(_draw_sign).
func _pick_icon() -> void:
	_tex = null
	_reg = Rect2()
	var key: String = String(_id)
	if _icons.has(key):
		var got: Array = _icons[key]
		_tex = got[0]
		_reg = got[1]
		return
	match _id:
		&"move":
			_from_entity(String(Game.char_id))
		&"orb":
			_tex = TUT.sheet_frame("res://assets/pickups/orb_s.png", 0) if ResourceLoader.exists("res://assets/pickups/orb_s.png") else null
		&"white", &"ring":
			_from_entity("enm_dalgyal_gwisin", true)
		&"soul":
			_tex = _pickup_icon(PickupManager.Pk.NEOK)
		&"chest", &"elite", &"midboss":
			_from_handle()
		&"box":
			_tex = _pickup_icon(PickupManager.Pk.BOX_GIL)
		&"money":
			_tex = _pickup_icon(PickupManager.Pk.YEOPJEON)
		&"heal":
			_tex = _pickup_icon(PickupManager.Pk.GONGMUL)
		&"talisman":
			_tex = _pickup_icon(PickupManager.Pk.BYEOKSA)
		&"magnet":
			_tex = _pickup_icon(PickupManager.Pk.CHOHON)
		&"evolve":
			_tex = _evolved_icon()
	if _tex != null and _reg.size == Vector2.ZERO:
		_reg = Rect2(Vector2.ZERO, _tex.get_size())
		var img: Image = _tex.get_image()
		if img != null and not img.is_empty():
			if img.is_compressed():
				img.decompress()
			var ur: Rect2i = img.get_used_rect()
			if ur.size.x > 0 and ur.size.y > 0:
				_reg = Rect2(ur)
	if _tex != null:
		# 칸보다 크면 위쪽 가운데(얼굴)만
		var lim: float = ICON - 4.0
		if _reg.size.x > lim:
			_reg = Rect2(roundf(_reg.get_center().x - lim * 0.5), _reg.position.y, lim, _reg.size.y)
		if _reg.size.y > lim:
			_reg.size.y = lim
	if _id != &"evolve" and _id != &"chest" and _id != &"elite" and _id != &"midboss":
		_icons[key] = [_tex, _reg]


func _from_entity(id: String, white_edge: bool = false) -> void:
	var fr: Array[Texture2D] = TUT.entity_frames(id)
	if fr.is_empty():
		return
	_tex = TUT.outlined(fr[0], UiKit.BAEK) if white_edge else fr[0]


func _from_handle() -> void:
	var d: Node = get_parent()
	var em: EnemyManager = Game.enemies as EnemyManager
	if d == null or em == null:
		return
	var l: Object = d.get(&"_cur")
	var s: int = em.slot_of(int(l.get(&"handle"))) if l != null else -1
	if s >= 0:
		_from_entity(String(em.species_id_of(s)))


func _pickup_icon(kind: int) -> Texture2D:
	var pk: Object = Game.pickups
	var a: Variant = pk.get(&"_icons") if pk != null else null
	return (a as Array)[kind] if a is Array and kind < (a as Array).size() else null


func _evolved_icon() -> Texture2D:
	var wm: WeaponManager = Game.weapons as WeaponManager
	if wm == null:
		return null
	for i in wm.slot_count():
		var w: WeaponBase = wm.weapon_at(i)
		if w != null and String(w.id).begins_with("evo_"):
			return UiKit.weapon_icon(String(w.id))
	return null


func _draw_ui() -> void:
	if _m != M.OFF:
		_draw_lights()
	if _m == M.SHOW:
		_draw_panel()
	if _p_on and _m == M.OFF:
		_draw_prompt()
	elif _toast_t > 0.0 and _m == M.OFF:
		_draw_toast()


func _draw_lights() -> void:
	var a: float = 1.0 if _m == M.SHOW else 0.0
	if _m == M.SHOW:
		a = clampf(_t / 0.1, 0.0, 1.0)
	if a <= 0.0:
		return
	for i in 2:
		match _lk[i]:
			1:
				_glint_ring(_lc[i], _la[i].x + 1.0, a)
			2:
				_glint_rect(Rect2(_lc[i] - _la[i], _la[i] * 2.0), a)
	if _lk[0] == 3:
		# 길: 두 가장자리에 금 점선
		var d: Vector2 = _ld[0]
		var nrm: Vector2 = Vector2(-d.y, d.x) * _la[0].x
		for s: float in [-1.0, 1.0]:
			var o: Vector2 = _lc[0] + nrm * s
			UiKit.draw_dashed(_ui, o - d * 420.0, o + d * 420.0, Color(UiKit.HWANG, 0.9 * a), 8.0, 6.0, _clock * 14.0, 2.0)
	# 바깥으로 비킬 곳(떼·포위·위험)
	var bob: float = roundf(2.0 + 2.0 * sin(_clock * 7.0))
	for k in _an:
		var dir: Vector2 = _ad[k]
		_arrow(_to_screen(_ap[k]).round() + dir * (_ar[k] + bob), dir, a)
	if _an > 0 or _lk[0] == 3:
		return
	# 가르칠 것을 가리키는 화살표: 글 판 반대쪽에서
	var c: Vector2 = _lc[0]
	var off: float = _la[0].x + 10.0 + bob
	if _below and c.y - off - 18.0 > 34.0:
		_arrow(c + Vector2(0, -off), Vector2.DOWN, a)
	elif not _below and c.y + off + 18.0 < _ui.size.y - 6.0:
		_arrow(c + Vector2(0, off), Vector2.UP, a)
	else:
		_arrow(c + Vector2(-off, 0), Vector2.RIGHT, a)
	if _lk[1] == 2 and _lc[1].y < 12.0:
		# 맨 위 막대: 바로 밑 빈 자리(무기 칸 오른쪽 · 큰 시계 왼쪽 · '용이 내려오기까지' 줄 위)에서 위로
		_arrow(Vector2(roundf(_ui.size.x * 0.35), _lc[1].y + _la[1].y + 4.0 + roundf(bob * 0.5)), Vector2.UP, a)


## 빛의 금 테: 얇은 고리 위를 밝은 조각 둘이 천천히 돈다(화면이 얼어붙은 것이 아님을 보인다).
func _glint_ring(c: Vector2, r: float, a: float) -> void:
	_ui.draw_arc(c, r + 1.0, 0.0, TAU, 56, Color(OUT, 0.8 * a), 4.0)
	_ui.draw_arc(c, r + 1.0, 0.0, TAU, 56, Color(UiKit.HWANG_DK, a), 2.0)
	for k in 2:
		var a0: float = _clock * 1.6 + PI * float(k)
		_ui.draw_arc(c, r + 1.0, a0, a0 + 0.9, 14, Color(UiKit.HWANG_HI, a), 2.0)


func _glint_rect(r: Rect2, a: float) -> void:
	_ui.draw_rect(r.grow(1.0), Color(UiKit.HWANG if fmod(_clock, 0.8) < 0.4 else UiKit.HWANG_HI, a), false, 1.0)


## 금빛 화살표(끝이 at, 방향 d). 먹 테 1px.
func _arrow(at: Vector2, d: Vector2, a: float) -> void:
	var n: Vector2 = Vector2(-d.y, d.x)
	for pass_i in 2:
		var g: float = 1.5 if pass_i == 0 else 0.0
		var col: Color = Color(OUT, a) if pass_i == 0 else Color(UiKit.HWANG_HI, a)
		_tri[0] = at + d * g * 1.4
		_tri[1] = at - d * (9.0 + g) + n * (8.0 + g * 1.6)
		_tri[2] = at - d * (9.0 + g) - n * (8.0 + g * 1.6)
		_ui.draw_colored_polygon(_tri, col)
		_ui.draw_line(at - d * (8.0), at - d * (17.0 + g), col, 6.0 + g * 2.0)


func _draw_panel() -> void:
	var k: float = clampf(_t / 0.16, 0.0, 1.0)
	var r: Rect2 = _pr
	r.position.y += roundf((1.0 - UiKit.ease_out_back(k)) * (14.0 if _below else -14.0))
	var a: float = clampf(_t / 0.08, 0.0, 1.0)
	_ui.draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color(0, 0, 0, 0.5 * a))
	UiKit.draw_meok_panel(_ui, r, 0.96 * a, false, Color(UiKit.HWANG_DK, a))
	_ui.draw_rect(Rect2(r.position.x + 1.0, r.position.y + 1.0, r.size.x - 2.0, 1.0), Color(UiKit.HWANG, a))
	UiKit.draw_corners(_ui, r, Color(UiKit.HWANG_HI, a))
	# 그림 칸
	var ic: Rect2 = Rect2(r.position + Vector2(8, 8), Vector2(ICON, ICON))
	_ui.draw_rect(ic, Color(UiKit.MEOK_3, a))
	_ui.draw_rect(ic, Color(UiKit.HWANG_DK, a), false, 1.0)
	if _tex != null and _reg.size.x > 0.0:
		var z: float = 2.0 if maxf(_reg.size.x, _reg.size.y) <= ICON * 0.5 - 2.0 else 1.0
		var ds: Vector2 = _reg.size * z
		_ui.draw_texture_rect_region(_tex, Rect2((ic.get_center() - ds * 0.5).round(), ds), _reg, Color(1, 1, 1, a))
	else:
		_draw_sign(ic.get_center(), a)
	# 글
	var x: float = ic.end.x + 10.0
	var hs: int = UiKit.sz(&"body")
	UiKit.text(_ui, UiKit.font_sz(UiKit.SZ_BIG, true), UiKit.SZ_BIG, Vector2(x, r.position.y + 24.0), _title, Color(UiKit.HWANG_HI, a))
	UiKit.text(_ui, UiKit.font_sz(hs), hs, Vector2(x, r.position.y + 43.0), _text, Color(UiKit.HANJI_UI, a))
	if _keys != "":
		UiKit.text(_ui, UiKit.small(), UiKit.SZ_SMALL, Vector2(x, r.position.y + 58.0), _keys, Color(UiKit.HANJI_2, a))
	if COMPARE_IDS.has(_id):
		_draw_compare(Rect2(r.position.x + 8.0, r.end.y - CMP_H - 6.0, r.size.x - 16.0, CMP_H), a)
	# 계속: 잠긴 동안은 아래 금 줄이 차오르고, 풀리면 글이 깜박인다
	var lk: float = clampf(_t / maxf(_lock, 0.01), 0.0, 1.0)
	_ui.draw_rect(Rect2(r.position.x + 1.0, r.end.y - 2.0, roundf((r.size.x - 2.0) * lk), 1.0), Color(UiKit.HWANG, a))
	if lk >= 1.0:
		var y: float = r.end.y + 15.0
		var on: bool = fmod(_t - _lock, 0.9) < 0.6
		UiKit.text(_ui, UiKit.small(), UiKit.SZ_SMALL, Vector2(r.end.x, y), _hint, Color(UiKit.HWANG_HI if on else UiKit.HANJI_3, 1.0), 2)
		if _do:
			UiKit.text(_ui, UiKit.small(), UiKit.SZ_SMALL, Vector2(r.position.x, y), TouchUi.pick("Esc  건너뛰기", ""), Color(UiKit.HANJI_3, 1.0))


## 그림이 없는 수업의 표(떼·포위·시험·신명·위험·흑룡): 12px 안팎의 간단한 픽셀 표.
func _draw_sign(c: Vector2, a: float) -> void:
	var g: Color = Color(UiKit.HWANG_HI, a)
	match _id:
		&"swarm":
			for k in 3:
				var p: Vector2 = c + Vector2(-12.0 + 8.0 * float(k), -6.0 + 6.0 * float(k % 2))
				UiKit.px_dot(_ui, p, 4.0, Color(UiKit.HANJI_3, a))
				_ui.draw_rect(Rect2(p + Vector2(-2, -1), Vector2(1, 2)), Color(OUT, a))
				_ui.draw_rect(Rect2(p + Vector2(1, -1), Vector2(1, 2)), Color(OUT, a))
			_arrow(c + Vector2(17, 8), Vector2.RIGHT, a)
		&"siege":
			_ui.draw_arc(c, 13.0, 0.5, TAU - 0.5, 24, Color(K.THREAT, a), 3.0)
			_arrow(c + Vector2(17, 0), Vector2.RIGHT, a)
		&"trial":
			# 무당방울 든 신령의 문: 기둥 둘과 빛
			_ui.draw_rect(Rect2(c + Vector2(-13, -10), Vector2(3, 22)), Color(UiKit.JEOK_HI, a))
			_ui.draw_rect(Rect2(c + Vector2(10, -10), Vector2(3, 22)), Color(UiKit.JEOK_HI, a))
			_ui.draw_rect(Rect2(c + Vector2(-16, -14), Vector2(32, 3)), Color(UiKit.JEOK_HI, a))
			UiKit.px_diamond(_ui, c + Vector2(0, 2), 6.0 + (1.0 if fmod(_clock, 0.8) < 0.4 else 0.0), g)
		&"spirit":
			for k in 8:
				var d: Vector2 = Vector2.from_angle(TAU * float(k) / 8.0)
				_ui.draw_line(c + d * 8.0, c + d * (13.0 + (2.0 if fmod(_clock, 0.6) < 0.3 else 0.0)), g, 2.0)
			UiKit.px_dot(_ui, c, 5.0, g)
		&"danger":
			_ui.draw_rect(Rect2(c + Vector2(-14, -4), Vector2(28, 8)), Color(OUT, a))
			_ui.draw_rect(Rect2(c + Vector2(-13, -3), Vector2(26, 6)), Color(UiKit.MEOK_5, a))
			_ui.draw_rect(Rect2(c + Vector2(-13, -3), Vector2(8, 6)), Color(UiKit.JEOK_HI if fmod(_clock, 0.5) < 0.25 else UiKit.JEOK, a))
		&"dragon":
			UiKit.px_dot(_ui, c, 13.0, Color(K.THREAT, 0.45 * a))
			_ui.draw_arc(c, 13.0, 0.0, TAU, 28, Color(K.THREAT, a), 2.0)
			_ui.draw_rect(Rect2(c + Vector2(-2, -7), Vector2(3, 9)), Color(UiKit.HANJI_UI, a))
			_ui.draw_rect(Rect2(c + Vector2(-2, 4), Vector2(3, 3)), Color(UiKit.HANJI_UI, a))
		&"soul":
			UiKit.px_dot(_ui, c, 7.0, Color(UiKit.HANJI_UI, a))
		&"orb":
			UiKit.px_diamond(_ui, c, 8.0, Color(UiKit.CHEONGNOK, a))
		_:
			UiKit.px_diamond(_ui, c, 7.0, g)


## 해 보는 동안의 작은 안내(멈추지 않는다): 위 가운데 한 줄 + 건너뛰기.
func _draw_prompt() -> void:
	var a: float = clampf(_p_t / 0.2, 0.0, 1.0)
	var hs: int = UiKit.sz(&"body")
	var f: Font = UiKit.font_sz(hs)
	var fb: Font = UiKit.font_sz(hs, true)
	var tw: float = fb.get_string_size(_p_title, HORIZONTAL_ALIGNMENT_LEFT, -1, hs).x
	var bw: float = f.get_string_size(_p_text, HORIZONTAL_ALIGNMENT_LEFT, -1, hs).x
	var w: float = tw + bw + 34.0
	var r: Rect2 = Rect2(roundf((_ui.size.x - w) * 0.5), HUD_TOP + 4.0, roundf(w), 22.0)
	UiKit.draw_meok_panel(_ui, r, 0.82 * a, true, Color(UiKit.HWANG_DK, a))
	UiKit.text(_ui, fb, hs, r.position + Vector2(10, 15), _p_title, Color(UiKit.HWANG_HI, a))
	UiKit.text(_ui, f, hs, r.position + Vector2(24.0 + tw, 15), _p_text, Color(UiKit.HANJI_UI, a))
	var sm: Font = UiKit.small()
	var s: String = TouchUi.pick("Esc  건너뛰기", "건너뛰기")
	var sw: float = sm.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL).x
	_p_chip = Rect2(roundf(r.get_center().x - sw * 0.5 - 6.0), r.end.y + 2.0, sw + 12.0, 15.0)
	_ui.draw_rect(_p_chip, Color(UiKit.MEOK, 0.6 * a))
	UiKit.text(_ui, sm, UiKit.SZ_SMALL, _p_chip.position + Vector2(6, 11), s, Color(UiKit.HANJI_2, a))


## 해냈을 때·다음에 또: 위 가운데 두 줄.
func _draw_toast() -> void:
	var e: float = _toast_dur - _toast_t
	var a: float = clampf(e / 0.12, 0.0, 1.0) * clampf(_toast_t / 0.3, 0.0, 1.0)
	var hs: int = UiKit.sz(&"body")
	var f: Font = UiKit.font_sz(hs)
	var fb: Font = UiKit.font_sz(UiKit.SZ_BIG, true)
	var w: float = maxf(fb.get_string_size(_toast_title, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BIG).x,
		f.get_string_size(_toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, hs).x) + 36.0
	var h: float = 42.0 if _toast_text != "" else 25.0
	var y: float = HUD_TOP + 4.0 + roundf((1.0 - UiKit.ease_out_back(clampf(e / 0.2, 0.0, 1.0))) * -10.0)
	var r: Rect2 = Rect2(roundf((_ui.size.x - w) * 0.5), y, roundf(w), h)
	UiKit.draw_meok_panel(_ui, r, 0.88 * a, true, Color(UiKit.HWANG if _toast_gold else UiKit.HANJI_5, a))
	UiKit.text(_ui, fb, UiKit.SZ_BIG, Vector2(r.get_center().x, r.position.y + 18.0), _toast_title, Color(UiKit.HWANG_HI if _toast_gold else UiKit.HANJI_UI, a), 1)
	if _toast_text != "":
		UiKit.text(_ui, f, hs, Vector2(r.get_center().x, r.position.y + 34.0), _toast_text, Color(UiKit.HANJI_UI, a), 1)


# ─── 베기 · 풀기 · 흰 길 감싸기 비교 ────────────────────────────────────

## 세 칸이 같은 2.4초를 되풀이한다: ◆ 베기 → 구슬 하나 / ○ 풀기 → 넋 동무 하나 / 흰 길 한 바퀴 → 셋이 한꺼번에(구슬 + 넋 동무 셋).
## 무당·귀신·넋은 게임 속 1배 스프라이트(CardDemo), 흰 길은 게임처럼 한지 점선 + 금 매듭.
func _draw_compare(area: Rect2, a: float) -> void:
	if _demo == null:
		_demo = DEMO.new()
	var gap: float = roundf((area.size.x - CMP_W * 3.0) * 0.5)
	var caps: Array[String] = ["◆ 베기 → 구슬", "○ 풀기 → 넋 동무", "감싸기 → 한꺼번에!"]
	for i in 3:
		var cell: Rect2 = Rect2(area.position.x + float(i) * (CMP_W + gap), area.position.y, CMP_W, CMP_H)
		var box: Rect2 = Rect2(cell.position, Vector2(CMP_W, 52.0))
		_ui.draw_rect(box, Color(UiKit.MEOK_3, a))
		_ui.draw_rect(box, Color(UiKit.HWANG if i == 2 else UiKit.HWANG_DK, a), false, 1.0)
		_cmp_cell(i, box, a)
		var col: Color = UiKit.JEOK_HI if i == 0 else (UiKit.HANJI_UI if i == 1 else UiKit.HWANG_HI)
		UiKit.text(_ui, UiKit.small(), UiKit.SZ_SMALL, Vector2(roundf(cell.get_center().x), cell.end.y - 2.0), caps[i], Color(col, a), 1)


func _cmp_cell(i: int, box: Rect2, alpha: float) -> void:
	var d: Object = _demo
	var loop: float = 2.4
	var t: float = fmod(_t, loop)
	d.set(&"ci", _ui)
	d.set(&"o", box.position)
	d.set(&"t", t)
	d.set(&"bw", box.size.x)
	d.set(&"_followers", 0)
	var fade: float = clampf((loop - t) / 0.2, 0.0, 1.0) * clampf(t / 0.12, 0.0, 1.0)
	d.set(&"a", alpha * fade)
	var P: Vector2 = box.position + Vector2(24, box.size.y - 3.0)
	d.set(&"P", P)
	d.set(&"white", i != 0)
	match i:
		0:
			# 붉은 칼이 휙 — 맞은 귀신이 터지고 구슬 하나가 무당에게
			if t > 0.35 and t < 0.6:
				var k: float = (t - 0.35) / 0.25
				_ui.draw_arc((P + Vector2(8, -20)).round(), 26.0, -1.1 + 1.6 * k - 0.7, -1.1 + 1.6 * k, 10, Color(UiKit.JEOK_HI, alpha * fade), 2.0)
			d.call(&"foe", P + Vector2(52, -2), 0.5, 0)
		1:
			# 흰 방울 소리 고리 — 흰 테두리 귀신이 풀려 넋이 되어 무당 뒤를 따른다
			if t > 0.25 and t < 0.75:
				var k2: float = (t - 0.25) / 0.5
				_ui.draw_arc((P + Vector2(0, -6)).round(), roundf(8.0 + 52.0 * k2), 0.0, TAU, 40, Color(UiKit.HANJI_UI, alpha * fade * (1.0 - k2)), 1.0)
			d.call(&"foe", P + Vector2(56, -2), 0.5, 1)
		2:
			# 흰 길로 세 귀신 둘레를 한 바퀴 → 금 매듭 → 셋이 한꺼번에 풀리고 구슬도 모인다
			var cc: Vector2 = box.position + Vector2(58, box.size.y - 15.0)
			var walk: float = clampf((t - 0.1) / 0.9, 0.0, 1.0)
			var ang: float = -PI * 0.5 + TAU * walk
			var me: Vector2 = cc + Vector2(cos(ang) * 32.0, sin(ang) * 14.0 + 12.0)
			if t < 1.25:
				var n: int = int(48.0 * walk)
				for s in n:
					if s % 2 == 1:
						continue
					var aa: float = -PI * 0.5 + TAU * float(s) / 48.0
					_ui.draw_rect(Rect2((cc + Vector2(cos(aa) * 32.0, sin(aa) * 14.0)).round(), Vector2(2, 1)), Color(UiKit.HANJI_UI, alpha * fade))
				if walk >= 1.0 and fmod(t, 0.12) < 0.08:
					_ui.draw_rect(Rect2((cc + Vector2(0, -14)).round() - Vector2(2, 2), Vector2(5, 5)), Color(UiKit.HWANG_HI, alpha * fade))
			d.set(&"P", me)
			for g in 3:
				var gp: Vector2 = cc + Vector2(-12.0 + 12.0 * float(g), 4.0 - 4.0 * float(g % 2))
				d.call(&"foe", gp, 1.05 + 0.04 * float(g), 1)
				if t > 1.05:
					d.call(&"orb_fly", gp + Vector2(0, -8), t - 1.15 - 0.05 * float(g), 0.5)
			P = me
	d.call(&"_draw_followers")
	d.call(&"_player", P)
