extends Control
## 판 안 이야기 줄 — 화면 아래 가운데 영화 자막 한 줄. 소유: S(재설계 M5 반복 2). 연출 전용(시뮬·난수·저장과 무관).
## 콜드 오픈에서 흑룡이 삼킨 어머니의 목소리가 10분 동안 이어진다: 첫 판은 왜 버티는지(배 속 · 10분 · 풀려남 · 넋 풀기),
## 그 뒤로는 용의 전조마다 한마디. 말 앞의 작은 흰 빛 = 콜드 오픈에서 용의 배 속에 비치던 넋.
## 데이터: waves_stage1.story {enabled, gap_sec, max_wait_sec, resume_hold_sec, lines[]}(뜻은 story_doc).
##   줄마다 시작 조건 하나: time_sec | omen + n(그 종류의 n번째) | dragon_phase. delay_sec 뒤에 줄을 선다.
## 첫 실전(Save.runs_done()==0) 또는 콜드 오픈 바로 뒤 판(런 메타 after_prologue)이면 모든 줄, 아니면 first_run_only 가 아닌 줄만.
## 시계: 판 시각(Game.time_sec) — 쉼·레벨업에서 멈춘다. 그동안은 숨고, 돌아오면 남은 시간(적어도 resume_hold_sec) 을 마저 보인다.
## 한 번에 한 목소리(M5 반복 2 통합): 위 글 칸(waves/wave_presenter)과 번갈아 말한다 — 칸에 글이 떠 있으면 줄은 기다리고(max_wait_sec 까지),
##   줄이 말하는 동안 칸의 낮은 글(힌트·알림·막)이 기다린다. 지금 피할 것(칸 순위 4·5)만 끼어들며, 그동안 줄은 숨었다가 남은 말을 잇는다.
## 숨는 때: 시뮬 멈춤(레벨업·쉼 창) · 용 등장 연출(1~3단계) · 용 처치 연출 ~ 판 끝. 등장·처치에 걸린 줄은 버린다.
## 예전 가운데 붓 자막(waves_stage1.banners 0:12·0:25 caption, 9:30 dread)을 대신한다(wave_presenter 는 더 그리지 않음).
## 로그(--autotest): [story] lines n=… first=… / [story] line t=… id=… voice=… '…' / [story] drop id=… why=… / [story] yield id=… left=…
## class_name 을 쓰지 않는다 — run/run.gd 가 preload 로 붙인다(HUDLayer 의 HUD 바로 위).

const COLD_OPEN := preload("res://ui/intro/cold_open.gd")      # 넋 빛 표(draw_soul_mark) — 콜드 오픈 자막과 같은 그림

const CENTER_Y: float = 330.0              # 줄 가운데(640×360 기준, 아래에서 30px)
const PAD_X: float = 9.0
const BAND_H: float = 19.0
const FADE_IN: float = 0.22
const FADE_OUT: float = 0.3
const Q_CAP: int = 4                       # 줄 서기 칸
const C_MOTHER: Color = Color("fff4dc")    # 콜드 오픈의 어머니 자막과 같은 빛
const BACK_A: float = 0.66

const ST_IDLE: int = 0
const ST_WAIT: int = 1                     # 조건이 맞아 delay 를 기다림
const ST_QUEUED: int = 2
const ST_DONE: int = 3

var _on: bool = false
var _gap: float = 0.6
var _max_wait: float = 8.0
var _resume_hold: float = 1.2
# 줄 표(SoA, _ready 에서 한 번 채움)
var _id: PackedStringArray = PackedStringArray()
var _text: PackedStringArray = PackedStringArray()
var _w: PackedFloat32Array = PackedFloat32Array()
var _mother: PackedByteArray = PackedByteArray()
var _sec: PackedFloat32Array = PackedFloat32Array()
var _at: PackedFloat32Array = PackedFloat32Array()     # 시각 조건(초). 사건 조건이면 −1 → 사건이 오면 그 시각 + delay
var _delay: PackedFloat32Array = PackedFloat32Array()
var _st: PackedByteArray = PackedByteArray()
var _omen: Array[StringName] = []                       # 전조 종류(없으면 &"")
var _omen_n: PackedInt32Array = PackedInt32Array()
var _phase: PackedInt32Array = PackedInt32Array()       # 흑룡 단계(0 = 조건 아님)
var _omen_cnt: Dictionary = {}                          # 전조 종류 → 받은 수
# 줄 서기(고정 칸)
var _q: PackedInt32Array = PackedInt32Array()
var _q_t: PackedFloat32Array = PackedFloat32Array()     # 줄 선 시각
var _qn: int = 0
# 지금 줄
var _cur: int = -1
var _cur_t0: float = 0.0                                # 판 시각 기준 시작
var _cur_end: float = 0.0
var _free_at: float = 0.0                               # 다음 줄을 띄울 수 있는 시각
var _vis_a: float = 0.0                                 # 그리는 투명도(실시간 완만)
var _cine: bool = false                                 # 용 등장·처치 연출 중
var _dead: bool = false                                 # 용이 죽음 → 판 끝까지 조용히
var _was_paused: bool = false
var _font: Font
var _levelup: CanvasItem = null
var _presenter: Node = null                             # waves/wave_presenter(위 글 칸) — 한 번에 한 목소리
var _yield_left: float = -1.0                           # 위급한 칸 글에 비켜 있는 동안 남은 시간(−1 = 비키지 않음)
const YIELD_LEVEL: int = 4                              # 이 순위부터 줄을 끊고 들어온다(전환 4 · 지금 피할 것 5)
const YIELD_DROP: float = 1.0                           # 남은 시간이 이보다 짧으면 다시 잇지 않는다
# 밑에 위협(자홍 예고)이 있으면 먹 띠를 옅게 하고 글에 먹 테를 둔다 — 피할 자리를 글 띠가 가리지 않게(M5 반복 2 리뷰 수정, 심사 9).
# 위협 층에 묻는 법은 위 글 칸과 같다(ThreatLayer.watch). 위 칸에 글이 떠 있으면 그쪽이 묻는 중이라 쉰다.
const BACK_A_THREAT: float = 0.26
const WATCH_EVERY: int = 6
const OL4: Array[Vector2] = [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]
var _under: bool = false
var _back_a: float = BACK_A
var _wcyc: int = 0
var _log_s: String = ""                                 # 신호 처리(시뮬 틱) 안에서는 찍지 않고 _process 에서
## 가시성 측정(tests/vis_probe.gd): 글 사각형(640×360)
var vis_rects: Dictionary = {}
var _vr: Array = [Rect2(), 0]


func _ready() -> void:
	name = "StoryLane"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_q.resize(Q_CAP)
	_q_t.resize(Q_CAP)
	UiKit.setup_fonts()
	_font = UiKit.bold()
	_read_data()
	set_process(_on)
	if not _on:
		return
	Events.omen.connect(_on_omen)
	Events.dragon_entrance.connect(_on_dragon_entrance)
	Events.dragon_phase_changed.connect(_on_dragon_phase)
	Events.dragon_died.connect(_on_dragon_died)
	Events.run_ended.connect(_on_run_ended)


## 레벨업 창(떠 있으면 숨는다)·위 글 칸의 주인(번갈아 말한다). run.gd 가 넘긴다.
func setup(levelup: CanvasItem, presenter: Node = null) -> void:
	_levelup = levelup
	_presenter = presenter if (presenter != null and presenter.has_method(&"slot_level")) else null
	if _presenter != null and _on:
		_presenter.set(&"story_lane", self)


func _read_data() -> void:
	var d: Variant = Data.get_value("waves_stage1", "story", {})
	if not d is Dictionary or Game.tutorial_mode or not bool((d as Dictionary).get("enabled", true)):
		return
	var s: Dictionary = d
	_gap = float(s.get("gap_sec", _gap))
	_max_wait = float(s.get("max_wait_sec", _max_wait))
	_resume_hold = float(s.get("resume_hold_sec", _resume_hold))
	var first: bool = Save.runs_done() == 0
	if Game.run_root != null and bool(Game.run_root.get_meta(&"after_prologue", false)):
		first = true
	var now: float = Game.stage_sec()
	var raw: Variant = s.get("lines", [])
	if raw is Array:
		for e: Variant in raw:
			if not e is Dictionary:
				continue
			var l: Dictionary = e
			var tx: String = String(l.get("text_ko", ""))
			if tx == "" or (bool(l.get("first_run_only", false)) and not first):
				continue
			var at: float = float(l.get("time_sec", -1.0))
			_id.append(String(l.get("id", "")))
			_text.append(tx)
			_w.append(_font.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY).x)
			_mother.append(1 if String(l.get("voice", "narration")) == "mother" else 0)
			_sec.append(maxf(1.0, float(l.get("sec", 3.0))))
			_delay.append(maxf(0.0, float(l.get("delay_sec", 0.0))))
			_at.append(at)
			_omen.append(StringName(String(l.get("omen", ""))))
			_omen_n.append(maxi(1, int(l.get("n", 1))))
			_phase.append(int(l.get("dragon_phase", 0)))
			# 중간 시작(--start-sec): 지난 시각의 줄은 건너뛴다
			_st.append(ST_DONE if at >= 0.0 and at < now - 0.5 else (ST_WAIT if at >= 0.0 else ST_IDLE))
	_on = not _id.is_empty()
	if Game.autotest:
		print("[story] lines n=%d first=%s" % [_id.size(), str(first)])


# ─── 조건 ────────────────────────────────────────────────────────────────

func _on_omen(kind: StringName, _p: Dictionary) -> void:
	var n: int = int(_omen_cnt.get(kind, 0)) + 1
	_omen_cnt[kind] = n
	for i in _id.size():
		if _st[i] == ST_IDLE and _omen[i] == kind and _omen_n[i] == n:
			_at[i] = Game.stage_sec() + _delay[i]
			_st[i] = ST_WAIT


func _on_dragon_phase(ph: int, _r: float) -> void:
	for i in _id.size():
		if _st[i] == ST_IDLE and _phase[i] > 0 and _phase[i] == ph:
			_at[i] = Game.stage_sec() + _delay[i]
			_st[i] = ST_WAIT


## 등장 1~3단계(하늘이 어두워짐 → 내려옴 → 포효)에는 조용히. 4단계(싸움 시작)부터 다시.
func _on_dragon_entrance(stage: int, _p: Dictionary) -> void:
	_cine = stage < 4
	if _cine:
		_clear("entrance")


func _on_dragon_died(_pos: Vector2) -> void:
	_dead = true
	_clear("dragon_died")


func _on_run_ended(_r: Dictionary) -> void:
	_dead = true
	_clear("run_ended")


## 지금 줄과 줄 선 것들을 버린다.
func _clear(why: String) -> void:
	if _cur >= 0:
		_drop_log(_cur, why)
		_cur = -1
	for k in _qn:
		_drop_log(_q[k], why)
	_qn = 0


func _drop_log(i: int, why: String) -> void:
	if Game.autotest:
		_log_s += "[story] drop id=%s why=%s t=%.1f\n" % [_id[i], why, Game.time_sec()]


# ─── 매 프레임 ───────────────────────────────────────────────────────────

func _process(delta: float) -> void:
	if _log_s != "":
		print(_log_s.strip_edges())
		_log_s = ""
	var paused: bool = Game.is_sim_paused() or (_levelup != null and _levelup.visible)
	var t: float = Game.time_sec()
	var slot: int = int(_presenter.call(&"slot_level")) if _presenter != null else 0      # 위 글 칸에 떠 있는 글의 순위(0 = 없음)
	if not paused and not _dead and Game.run_active:
		if _was_paused and _cur >= 0:
			_cur_end = maxf(_cur_end, t + _resume_hold)      # 창이 닫힌 뒤 읽을 시간
		_yield_step(t, slot)
		_arm(t)
		_advance(t, slot)
	_was_paused = paused
	var hush: bool = paused or _cine or _dead or _yield_left >= 0.0
	var want: float = 1.0 if (_cur >= 0 and not hush and t < _cur_end - FADE_OUT) else 0.0
	if hush:
		_vis_a = 0.0                                          # 창·연출 밑에 남지 않게 바로
	elif want > _vis_a:
		_vis_a = minf(1.0, _vis_a + delta / FADE_IN)
	elif want < _vis_a:
		_vis_a = maxf(0.0, _vis_a - delta / FADE_OUT)
	var show_now: bool = _vis_a > 0.0 and _cur >= 0
	if show_now:
		_watch_under(slot)
	if show_now or visible:
		visible = show_now
		queue_redraw()


## 글 띠 밑에 위협이 있나 — WATCH_EVERY 프레임마다 묻고 다음다음 프레임에 읽는다.
func _watch_under(slot: int) -> void:
	if slot > 0:
		_wcyc = 0
		_under = false
	else:
		_wcyc += 1
		if _wcyc == 1:
			var w: float = _w[_cur] + 15.0 + PAD_X * 2.0
			var inv: Transform2D = get_viewport().get_canvas_transform().affine_inverse()
			var a: Vector2 = inv * Vector2(size.x * 0.5 - w * 0.5, size.y - (360.0 - CENTER_Y) - BAND_H * 0.5)
			ThreatLayer.watch = Rect2(a, Vector2(w, BAND_H))
			ThreatLayer.watch_hit = false
			ThreatLayer.watch_on = true
		elif _wcyc == 3:
			_under = ThreatLayer.watch_hit
			ThreatLayer.watch_on = false
		elif _wcyc >= WATCH_EVERY:
			_wcyc = 0
	_back_a = move_toward(_back_a, BACK_A_THREAT if _under else BACK_A, 0.08 if _under else 0.03)


## 때가 된 줄을 줄 세운다(표 순서 = 우선순위). 때는 굿판 시계(멈추면 같이 멈춤), t 는 싸움 시계(기다린 시간을 재는 데 쓴다).
func _arm(t: float) -> void:
	var stage_t: float = Game.stage_sec()
	for i in _st.size():
		if _st[i] != ST_WAIT or stage_t < _at[i]:
			continue
		if _cine:
			_st[i] = ST_DONE
			_drop_log(i, "cine")
			continue
		if _qn >= Q_CAP:
			_st[i] = ST_DONE
			_drop_log(i, "full")
			continue
		_st[i] = ST_QUEUED
		_q[_qn] = i
		_q_t[_qn] = t
		_qn += 1


## 위급한 글이 위 칸에 뜨면 줄을 숨기고 시계를 멈춘다. 칸이 비면 남은 말을 잇는다(조금 남았으면 버림).
func _yield_step(t: float, slot: int) -> void:
	if _cur < 0:
		_yield_left = -1.0
		return
	if slot >= YIELD_LEVEL:
		if _yield_left < 0.0:
			if _cur_end - t < FADE_OUT:
				return                        # 어차피 걷히는 중 — 그대로 끝낸다
			_yield_left = _cur_end - t
			if Game.autotest:
				print("[story] yield id=%s left=%.1f t=%.1f" % [_id[_cur], _yield_left, t])
		_cur_end = t + maxf(_yield_left, 0.1)
	elif _yield_left >= 0.0:
		_cur_end = t + (maxf(_yield_left, _resume_hold) if _yield_left >= YIELD_DROP else 0.0)
		_yield_left = -1.0


func _advance(t: float, slot: int) -> void:
	if _cur >= 0 and t >= _cur_end:
		_cur = -1
		_vis_a = 0.0
		_free_at = t + _gap
	while _cur < 0 and _qn > 0 and t >= _free_at and not _cine and slot == 0:
		var i: int = _q[0]
		var waited: float = t - _q_t[0]
		for k in range(1, _qn):
			_q[k - 1] = _q[k]
			_q_t[k - 1] = _q_t[k]
		_qn -= 1
		_st[i] = ST_DONE
		if waited > _max_wait:
			_drop_log(i, "late %.1fs" % waited)
			continue
		_cur = i
		_cur_t0 = t
		_cur_end = t + _sec[i]
		_vis_a = 0.0
		if _mother[i] != 0:
			Audio.play_sfx(&"sfx_sys_haewon_elite", &"SFX", -9.0)      # 콜드 오픈의 어머니 목소리(구음 한 호흡), 작게
		if Game.autotest:
			print("[story] line t=%.1f id=%s voice=%s '%s'" % [t, _id[i], "mother" if _mother[i] != 0 else "narration", _text[i]])


## 지금 이 줄이 화면에 떠 있나(아래 가운데를 쓰는 다른 글이 비켜야 할 때 묻는다).
func is_showing() -> bool:
	return visible and _cur >= 0


## 줄이 말하는 중이면 남은 시간(초), 아니면 0 — 위 글 칸이 차례를 기다릴지 묻는다.
func speaking_left() -> float:
	if _cur < 0 or _cine or _dead:
		return 0.0
	if _yield_left >= 0.0:
		return _yield_left if _yield_left >= YIELD_DROP else 0.0      # 비켜 있는 중: 곧 이어 말할 몫
	return maxf(0.0, _cur_end - Game.time_sec())


## 이번 판에 그 줄을 말하는가(HUD 가 같은 말을 위 칸에 또 올리지 않게).
func has_line(id: String) -> bool:
	return _on and _id.has(id)


func _draw() -> void:
	if _cur < 0 or _vis_a <= 0.0:
		return
	var mom: bool = _mother[_cur] != 0
	var tw: float = _w[_cur]
	var mark: float = 15.0 if mom else 0.0
	var w: float = tw + mark + PAD_X * 2.0
	var x: float = roundf(size.x * 0.5 - w * 0.5)
	var y: float = roundf(size.y - (360.0 - CENTER_Y) - BAND_H * 0.5)
	# 작은 먹 띠(양 끝 2px 계단으로 얇아짐) + 아래 한 줄 테
	draw_rect(Rect2(x, y, w, BAND_H), Color(UiKit.MEOK, _back_a * _vis_a))
	draw_rect(Rect2(x - 3.0, y + 3.0, 3.0, BAND_H - 6.0), Color(UiKit.MEOK, _back_a * _vis_a))
	draw_rect(Rect2(x + w, y + 3.0, 3.0, BAND_H - 6.0), Color(UiKit.MEOK, _back_a * _vis_a))
	if mom:
		COLD_OPEN.draw_soul_mark(self, Vector2(x + PAD_X + 4.0, y + 9.0), _vis_a, Game.time_sec() - _cur_t0)
	if _back_a < BACK_A - 0.05:
		for o: Vector2 in OL4:
			draw_string(_font, Vector2(x + PAD_X + mark, y + 14.0) + o, _text[_cur], HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY, Color(UiKit.MEOK, _vis_a))
	UiKit.text(self, _font, UiKit.SZ_BODY, Vector2(x + PAD_X + mark, y + 14.0), _text[_cur],
		Color(C_MOTHER if mom else UiKit.HANJI_UI, _vis_a))
	_vr[0] = Rect2(x, y, w, BAND_H)
	_vr[1] = Engine.get_process_frames()
	vis_rects["bottom:story"] = _vr
