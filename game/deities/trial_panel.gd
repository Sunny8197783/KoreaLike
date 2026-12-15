extends Control
## 스테이지 1 신령의 시험 안내판(재설계 M6, docs/redesign/09 §3). 소유: ui(시험 HUD). trial_hud.gd 가 자식으로 붙이고 step() 으로 민다.
## 시험 동안 진행 바('용이 내려오기까지')와 '다음 · …' 줄 자리(y 28~58)를 대신 쓴다 — 강철이·흑룡 체력 바처럼 '지금 이 싸움'만 남는다.
##   [◆ 싸움 · 할 일 + 붉은 바] [신령 이름 / 남은 시간] [○ 모심 · 할 일 + 금빛 바]
##   남은 10초: 이름을 걷고 숫자를 두 배로, 붉게 깜박. 이기면 그 자리에 큰 금 글자 '시험 통과', 지면 빛이 꺼지며 걷힌다.
## 읽기 전용(시뮬 값을 쓰지 않는다). 글은 상태·초가 바뀔 때만 만든다(매 프레임 포맷 없음).

const Defs := preload("res://deities/deity_defs.gd")

const PANEL_Y: float = 28.0
const PANEL_H: float = 30.0               # 아래 끝 y 58 — 글 칸(y 60~88) 바로 위
const PANEL_H_LARGE: float = 31.0         # 큰 글자: 15px 글이 윗줄에 닿지 않게 1px 더(아래 끝 y 59, 글 칸은 y 60 그대로)
const PANEL_W: float = 400.0              # 왼쪽 무구 칸(x 124)·오른쪽 Lv 판에 닿지 않는 폭
const PANEL_W_LARGE: float = 444.0
const MID_W: float = 66.0                 # 가운데 칸(이름·시간)
const PAD: float = 6.0
const BAR_DY: float = 19.0
const BAR_H: float = 7.0
const BAR_DY_LARGE: float = 20.0
const BAR_H_LARGE: float = 6.0
const LATE_SEC: float = 10.0
const FADE_IN: float = 0.2
const FADE_OUT: float = 0.3
const PANEL_A: float = 0.84
const RISE_SEC: float = 0.25              # 바가 찬 직후 끝이 밝은 시간
## 모심 할 일(10자 안팎, 신령마다 다름). 자세한 문장은 DeityDefs.task_hint — 여기는 한눈에 읽는 말만.
const SERVE: Dictionary = {
	"deity_sansin": "쉼터에서 넋 지키기",
	"deity_yongwang": "넋 건져 가운데로",
	"deity_chilseong": "별을 번호대로 밟기",
	"deity_janggun": "깃발 자리에 서기",
	"deity_barigongju": "넋들을 문으로 몰기",
	"deity_jeseok_daegam": "흰 길로 빙 감싸기",
}
const FIGHT: String = "곁에서 무기로 치기"
const FIGHT_NOW: String = "지금 다가가 치세요!"      # 큰 신령이 숨을 고르는 동안(피해가 더 들어간다)
const PASS_WORD: String = "시험 통과"

var shown: bool = false                   # 이번 프레임 보이는가
var late: bool = false                    # 남은 10초
var _a: float = 0.0
var _deity: StringName = &""
var _dcol: Color = UiKit.HWANG
var _name: String = ""
var _serve: String = ""
var _sec: int = -1
var _time_s: String = ""
var _left: float = 0.0
var _dur: float = 45.0
var _w: float = 0.0                       # 그리는 값(부드럽게 따라감)
var _g: float = 0.0
var _w_up: float = 0.0
var _g_up: float = 0.0
var _w_last: float = 0.0
var _g_last: float = 0.0
var _now_hit: bool = false
var _stamp: float = -1.0                  # 통과 도장 나이(초, -1 = 없음)
var _face: StringName = &""
var _lost: bool = false
var _was_shown: bool = false


## 안내판 자리(640×360 화면 px, 화면이 넓으면 가운데 기준). 떠 있지 않아도 앉을 자리를 돌려준다.
static func rect_for(view_w: float) -> Rect2:
	var w: float = PANEL_W_LARGE if UiKit.text_large else PANEL_W
	return Rect2(roundf(view_w * 0.5 - w * 0.5), PANEL_Y, w, PANEL_H_LARGE if UiKit.text_large else PANEL_H)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false


static func serve_text(d: StringName) -> String:
	return String(SERVE.get(String(d), Defs.task_object_name(d) + " 지키기"))


## 시험 시작(무대가 열릴 때): 지난 값 비우기.
func begin(deity: StringName, dur: float) -> void:
	_deity = deity
	_dcol = Defs.color(deity)
	_name = Defs.short_name(deity)
	_serve = serve_text(deity)
	_dur = maxf(dur, 1.0)
	_left = _dur
	_sec = -1
	_w = 0.0
	_g = 0.0
	_w_last = 0.0
	_g_last = 0.0
	_w_up = 0.0
	_g_up = 0.0
	_stamp = -1.0
	_face = &""
	_lost = false
	_now_hit = false
	late = false


## 이김: 도장(금 글자). 짐: 빛을 끄고 걷는다.
func finish(win: bool, face: StringName) -> void:
	_lost = not win
	_face = face
	if win:
		_stamp = 0.0


## 매 프레임(trial_hud._process). 판이 멈춰 있으면 delta 만 흐르고 값은 그대로다.
func step(td: TrialDirector, delta: float) -> void:
	var ph: int = td.ph
	var want: bool = td.st_live and ph >= TrialDirector.Ph.CLEAR and ph <= TrialDirector.Ph.POSSESSION
	var ta: float = 1.0 if want else 0.0
	if ph == TrialDirector.Ph.JEOMJI or not td.st_live:
		_a = 0.0                          # 카드 화면이 제 글을 말한다 · 시험이 끝나면 진행 바가 이 자리로 돌아온다
	else:
		_a = move_toward(_a, ta, delta / (FADE_IN if want else FADE_OUT))
	shown = _a > 0.0
	if not shown:
		if _was_shown:
			_was_shown = false
			visible = false
			late = false
		return
	_was_shown = true
	visible = true
	if ph == TrialDirector.Ph.TRIAL:
		_left = td.t_left
		_dur = maxf(td.trial_dur_cur, 1.0)
		_now_hit = td.avatar != null and bool(td.avatar.call("is_vulnerable"))
	else:
		_now_hit = false
	late = ph == TrialDirector.Ph.TRIAL and _left <= LATE_SEC
	var s: int = int(ceilf(_left))
	if s != _sec:
		_sec = s
		_time_s = "%d:%02d" % [s / 60, s % 60]
	if ph >= TrialDirector.Ph.TRIAL:
		if td.wieom > _w_last + 0.0005:
			_w_up = RISE_SEC
		if td.gaho > _g_last + 0.0005:
			_g_up = RISE_SEC
		_w_last = td.wieom
		_g_last = td.gaho
	_w_up = maxf(0.0, _w_up - delta)
	_g_up = maxf(0.0, _g_up - delta)
	_w = lerpf(_w, _w_last, minf(1.0, delta * 12.0))
	_g = lerpf(_g, _g_last, minf(1.0, delta * 12.0))
	if _stamp >= 0.0:
		_stamp += delta
	# 무당이 안내판 밑으로 오면 옅게(HUD 다른 칸과 같은 규칙)
	var ma: float = 1.0
	if Game.player != null and is_instance_valid(Game.player):
		var sp: Vector2 = get_viewport().get_canvas_transform() * Game.player.global_position
		if rect_for(size.x).grow(26.0).has_point(sp + Vector2(0, -16)):
			ma = 0.4
	modulate.a = move_toward(modulate.a, ma, delta / 0.15 * 0.65)
	queue_redraw()


func _draw() -> void:
	if _a <= 0.0:
		return
	var r: Rect2 = rect_for(size.x)
	var a: float = _a
	var now: float = Game.time_sec()
	var fs: int = UiKit.sz(&"body")
	var f: Font = UiKit.font_sz(fs)
	var fb: Font = UiKit.font_sz(fs, true)
	var alarm: bool = late and (Juice.reduce_motion or fposmod(now, 0.5) < 0.28)   # 움직임 줄이기: 깜박이지 않고 붉게
	# 받침 + 신령 색 윗줄 + 남은 시간 아랫줄(줄어드는 선 — 숫자를 읽지 않아도 얼마 남았는지 보인다)
	draw_rect(r, Color(UiKit.MEOK, PANEL_A * a))
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1.0), Color(_dcol, a))
	var tk: float = clampf(_left / _dur, 0.0, 1.0)
	var tw: float = roundf(r.size.x * 0.5 * tk)
	draw_rect(Rect2(r.position.x, r.end.y - 1.0, r.size.x, 1.0), Color(UiKit.MEOK_3, a))
	draw_rect(Rect2(roundf(r.get_center().x) - tw, r.end.y - 1.0, tw * 2.0, 1.0), Color(UiKit.JEOK_HI if late else UiKit.HWANG, a))
	if _stamp >= 0.0:
		_draw_pass(r, a)
		return
	var cw: float = (r.size.x - MID_W) * 0.5
	# 가운데 칸 양옆 가는 금: 큰 글자에서 '…치기'와 신령 이름이 한 줄로 붙어 읽히지 않게
	for sx: float in [r.position.x + cw, r.end.x - cw - 1.0]:
		draw_rect(Rect2(sx, r.position.y + 4.0, 1.0, r.size.y - 8.0), Color(UiKit.HANJI_5, 0.7 * a))
	_draw_side(Rect2(r.position.x, r.position.y, cw, r.size.y), false, f, fb, fs, a, now)
	_draw_side(Rect2(r.end.x - cw, r.position.y, cw, r.size.y), true, f, fb, fs, a, now)
	_draw_mid(Rect2(r.position.x + cw, r.position.y, MID_W, r.size.y), fb, fs, a, alarm)


## 한쪽 길: 표(◆/○) + 이름 + 할 일, 그 아래 바. 다 차면 통과라 오른쪽 끝에 금 매듭.
func _draw_side(c: Rect2, serve: bool, f: Font, fb: Font, fs: int, a: float, now: float) -> void:
	var x: float = c.position.x + PAD
	var big: bool = fs > UiKit.SZ_BODY
	var by: float = c.position.y + (16.0 if big else 14.0)  # 큰 글자: 15px 글이 윗줄에 닿지 않게 2px 아래로
	var col: Color = UiKit.HWANG_HI if serve else UiKit.JEOK_HI
	var txt: Color = UiKit.HANJI
	var s: String = _serve if serve else FIGHT
	if _lost:
		col = UiKit.HANJI_4
		txt = UiKit.HANJI_4
	elif not serve and _now_hit:
		s = FIGHT_NOW
		txt = UiKit.HWANG_HI if Juice.reduce_motion or fposmod(now, 0.3) < 0.18 else UiKit.HANJI_UI
	var mc: Vector2 = Vector2(x + 4.0, by - 4.5)
	if serve:
		UiKit.px_dot(self, mc, 4.0, Color(col, a))
		UiKit.px_dot(self, mc, 2.2, Color(UiKit.MEOK, a))
	else:
		UiKit.px_diamond(self, mc, 4.0, Color(col, a))
	x += 12.0
	var nm: String = "모심" if serve else "싸움"
	x += _ink(fb, fs, Vector2(x, by), nm, Color(col, a)) + 5.0
	_ink(f, fs, Vector2(x, by), s, Color(txt, a))
	var b: Rect2 = Rect2(c.position.x + PAD, c.position.y + (BAR_DY_LARGE if big else BAR_DY), c.size.x - PAD * 2.0, BAR_H_LARGE if big else BAR_H)
	var k: float = _g if serve else _w
	var up: float = _g_up if serve else _w_up
	draw_rect(b.grow(1.0), Color(UiKit.HANJI_5 if not _lost else UiKit.MEOK_4, a))
	draw_rect(b, Color(UiKit.MEOK_1, a))
	var fw: float = roundf(b.size.x * clampf(k, 0.0, 1.0))
	if k > 0.0 and fw < 1.0:
		fw = 1.0
	if fw > 0.0:
		var body: Color = UiKit.HWANG if serve else UiKit.JEOK
		var top: Color = UiKit.HWANG_HI if serve else UiKit.JEOK_HI
		if _lost:
			body = UiKit.MEOK_5
			top = UiKit.HANJI_5
		draw_rect(Rect2(b.position, Vector2(fw, b.size.y)), Color(body, a))
		draw_rect(Rect2(b.position, Vector2(fw, 2.0)), Color(top, a))
		if up > 0.0:
			draw_rect(Rect2(b.position.x + maxf(0.0, fw - 2.0), b.position.y, minf(2.0, fw), b.size.y), Color(UiKit.HANJI_UI, a * up / RISE_SEC))
	for q in range(1, 4):
		draw_rect(Rect2(roundf(b.position.x + b.size.x * 0.25 * float(q)), b.end.y - 2.0, 1.0, 2.0), Color(UiKit.MEOK, 0.8 * a))
	# 끝 매듭: 여기까지 채우면 통과(80% 넘으면 깜박)
	var near: bool = k >= 0.8 and not _lost and (Juice.reduce_motion or fposmod(now, 0.4) < 0.22)
	draw_rect(Rect2(b.end.x - 2.0, b.position.y - 2.0, 3.0, b.size.y + 4.0), Color(UiKit.MEOK, a))
	draw_rect(Rect2(b.end.x - 1.0, b.position.y - 2.0, 1.0, b.size.y + 4.0), Color(UiKit.HANJI_UI if near else (UiKit.HWANG if not _lost else UiKit.HANJI_5), a))


## 가운데: 신령 이름 + 남은 시간. 마지막 10초는 숫자만 두 배로(붉은 바탕이 깜박).
func _draw_mid(c: Rect2, fb: Font, fs: int, a: float, alarm: bool) -> void:
	var cx: float = roundf(c.get_center().x)
	if late:
		draw_rect(Rect2(c.position.x, c.position.y + 1.0, c.size.x, c.size.y - 2.0), Color(UiKit.JEOK_DK if alarm else UiKit.JEOK_DDK, 0.92 * a))
		var w: float = fb_width(_time_s)
		UiKit.text_outline(self, UiKit.bold(), UiKit.SZ_BODY * 2, Vector2(cx - roundf(w * 0.5), c.position.y + 24.0), _time_s,
			Color(UiKit.HANJI_UI if alarm else UiKit.HWANG_HI, a), 0, 2)
		return
	var dn: float = 2.0 if fs > UiKit.SZ_BODY else 0.0      # 큰 글자: 이름과 시간 사이를 벌린다
	_ink(fb, fs, Vector2(cx, c.position.y + 13.0 + dn), _name, Color(_dcol.lightened(0.35) if not _lost else UiKit.HANJI_4, a), 1)
	_ink(UiKit.big(), UiKit.SZ_BIG, Vector2(cx, c.position.y + 28.0 + dn), _time_s, Color(UiKit.HANJI_UI if not _lost else UiKit.HANJI_4, a), 1)


func fb_width(s: String) -> float:
	return UiKit.bold().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY * 2).x


## 통과 도장: 찬 쪽 색으로 한 번 번쩍 → 큰 금 글자. 1.5초(빙의 연출) 뒤 카드 화면이 뜨며 걷힌다.
func _draw_pass(r: Rect2, a: float) -> void:
	var col: Color = UiKit.HWANG_HI if _face == &"gaho" else UiKit.JEOK_HI
	var fl: float = clampf(1.0 - _stamp / 0.35, 0.0, 1.0)
	draw_rect(Rect2(r.position.x, r.position.y + 1.0, r.size.x, r.size.y - 2.0), Color(col, 0.55 * fl * a))
	var drop: float = roundf(-5.0 * (1.0 - clampf(_stamp / 0.12, 0.0, 1.0)))
	var cx: float = roundf(r.get_center().x)
	# 15px 글꼴의 두 배: 굵은 12px 글꼴은 '통'이 '동'으로 읽힌다(m6/h 캡처). 1px 비껴 한 번 더 그려 획을 굵게.
	var bf: Font = UiKit.big()
	var hw: float = roundf(bf.get_string_size(PASS_WORD, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BIG * 2).x * 0.5)
	var bp: Vector2 = Vector2(cx - hw, r.position.y + 26.0 + drop)
	UiKit.text_outline(self, bf, UiKit.SZ_BIG * 2, bp, PASS_WORD, Color(UiKit.HWANG_HI, a), 0, 2)
	draw_string(bf, bp + Vector2(1, 0), PASS_WORD, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BIG * 2, Color(UiKit.HWANG_HI, a))
	hw += 12.0
	for sx: float in [-1.0, 1.0]:
		UiKit.px_diamond(self, Vector2(cx + sx * hw, r.position.y + 15.0), 3.0, Color(_dcol.lightened(0.2), a))
		draw_rect(Rect2(cx + (hw + 8.0 if sx > 0.0 else -r.size.x * 0.5 + 10.0), r.position.y + 14.0, r.size.x * 0.5 - hw - 18.0, 1.0), Color(_dcol, 0.7 * a))


## 먹 외곽 1px 글(HUD 글과 같은 꼴). align 0 왼쪽 · 1 가운데. 폭을 돌려준다.
func _ink(f: Font, fs: int, pos: Vector2, s: String, col: Color, align: int = 0) -> float:
	var w: float = f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p: Vector2 = Vector2(roundf(pos.x - (w * 0.5 if align == 1 else 0.0)), pos.y)
	var oc: Color = Color(UiKit.MEOK, col.a)
	draw_string(f, p + Vector2(-1, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, oc)
	draw_string(f, p + Vector2(1, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, oc)
	draw_string(f, p + Vector2(0, -1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, oc)
	draw_string(f, p + Vector2(0, 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, oc)
	draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	return w
