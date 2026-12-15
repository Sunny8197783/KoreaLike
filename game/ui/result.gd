extends Control
## 정산 화면('이번 판에서 얻은 것'). 소유: meta(이 화면 파일만, ARCHITECTURE §5 예외). design/11 §9.4 → design/19 §7(메타 루프).
## 1막 결말(붓 제목·촛불 — 흑룡을 풀어 보낸 판은 새벽빛 + 하늘로 오르는 작은 흰 용, 코드 그림)
## → 2막 장부(진행 막대: 0:00–보스 시각 사건 표지(hud_marks, HUD 진행 바와 같은 그림) + 보스 싸움 구간 + 끝 용 머리 ✓,
##    풀어 줌/처치 같은 크기, 요약 줄(흑룡과 싸운 시간·레벨·연속 처치 최고), 무기(진화한 무기는 금 '진화' + 별))
## → 환산(풀어 준 넋 → 공덕, 모은 엽전 → 엽전: 숫자 카운트업, 줄마다 '딸깍' — 열을 맞춘 표, 덧붙임(사연·처치 기록)은
##    들어가면 오른쪽 열, 아니면 아래 줄) → 사연 한 줄 → '신당에서 지금 할 수 있는 것' → 다음 목표
## → 3막 한지 카드(해금·사연) → 버튼 [신당으로 (할 것 N)] [다시 굿판]. 살 수 있는 게 있으면 신당이 기본 포커스.
## 장부는 줄이 나타날 때마다 아래로 펼쳐진다(재설계 M4 반복 2 C — 처음부터 다 큰 빈 장부가 아니게).
## 입력: setup(result)(main.gd) + 세이브 ui.last_run(RunLedger 보충 통계) + Save.settlement_view()(메타 정산 묶음)
##   + HudTimeline.fight(이번 판 흑룡 싸움 — HUD 가 메모리에만 남긴 것) + Juice.kill_streak_best(이번 판 연속 처치 최고). 새 세이브 키 없음.
## Enter/Esc 는 연출 중이면 끝까지 건너뛰기, 끝났으면 버튼(Esc = 신당/타이틀).
## 글: 한글은 10px 이상(design/19 §4.1), 한자 없음. 화면 재화는 넋·공덕·엽전 셋. 숫자는 7자리(9,999,999)까지 줄 안에 들어간다.

signal retry_requested
signal title_requested

const HudTL := preload("res://ui/hud_timeline.gd")   # 진행 막대 사건 표지 · 흑룡 싸움 요약(HudTL.fight)

const T_PANEL: float = 0.6          # 2막 장부
const T_ROLL: float = 0.8           # 풀어 줌·처치 롤링
const T_BTN: float = 1.3            # 버튼(마우스 입력 허용)
const T_CONV: float = 1.05          # 환산 줄 시작(재설계 M4 반복 2 C: 1.35 → 1.05, 2초 캡처에서 장부가 다 펼쳐져 있게)
const ROW_GAP: float = 0.2          # 환산 줄 사이(0.3 → 0.2)
const ROW_FROM: float = 0.35        # 왼쪽 수(넋·엽전) 굴림
const ROW_TO: float = 0.45          # 오른쪽 수(공덕·엽전) 굴림(왼쪽 0.15초 뒤 시작)
const CARD_GAP: float = 0.32        # 한지 카드 사이
const CARD_W: float = 104.0
const CARD_H: float = 78.0
const PANEL_W: float = 400.0
const PANEL_Y: float = 72.0
const SEAL_FALLBACK: Dictionary = {"巫": "무", "壇": "강", "錄": "도", "願": "의", "緣": "넋", "辟": "처"}
## 진행 막대(재설계 M4 반복 2 C): [0:00 ─ 사건 표지 ─ 보스 시각] 틈 3px [보스 싸움 구간(BOSS_SEG_K)] [끝 용 머리 BAR_END_W]
const BOSS_SEG_K: float = 0.24      # 막대에서 보스 싸움 구간 몫(나머지 = 0:00–보스 시각)
const BAR_END_W: float = 18.0       # 막대 끝 용 머리 자리
const BAR_Y: float = 28.0           # 막대 위 끝(장부 안 y)
const W_PITCH: float = 22.0         # 무기 칸 간격(칸 18 + '진화' 글 폭 20 이 이웃과 붙지 않게)
const CONV_LH: float = 14.0         # 환산 줄 높이
const Y_CONV: float = 106.0         # 환산 첫 줄 기준선(장부 안 y)
const Y_TOP_END: float = 96.0       # 머리 묶음(결말·막대·수·무기·요약) 아래 끝 — 장부가 처음 펼쳐지는 높이
const PANEL_H_MAX: float = 257.0    # 장부가 아래 단추를 덮지 않는 가장 큰 높이(넘으면 사연 → 할 일 둘째 줄 → 도움말 순으로 뺀다)
const DRAGON_TIP_TIMEOUT: String = "흑룡은 몸 어디를 때려도 체력이 깎여요 — 자홍빛만 피하고 계속 때리세요"

var result: Dictionary = {}
var _last: Dictionary = {}
var _t: float = 0.0
var _focus: int = 0
var _f_body: Font
var _f_bold: Font
var _f_small: Font
var _f_big: Font
var _f_brush: Font
var _paper: Texture2D
var _vignette: Texture2D
var _title: String = ""
var _ending: String = ""
var _tip: PackedStringArray = PackedStringArray()
var _weapons: Array[Dictionary] = []
var _news: Array = []
var _victory: bool = false
var _haewon: int = 0
var _toechi: int = 0
var _ratio_line: String = ""
var _btn_labels: PackedStringArray = PackedStringArray(["신당으로", "다시 굿판"])
var _primary: bool = false            # 신당 버튼을 주색으로(살 수 있는 게 있음)
var _lock_left: float = 0.4           # 진입 직후 입력 잠금(사망 직전 연타가 먹히지 않게)
# 진행 막대(재설계 M4 반복 2 C: 0:00–보스 시각 사건 표지 + 보스 싸움 구간 + 끝 용 머리)
var _time_s: float = 0.0
var _best_s: float = 0.0
var _new_best: bool = false
var _marks: Array[Dictionary] = []    # 막대 아래 이름표 {label, done, t(막대 시각, -1 = 끝 용 머리)}
var _tl: HudTL = null                 # 사건 표지(waves_stage1.hud_marks — HUD 진행 바와 같은 그림)
var _boss_t: float = 600.0            # 보스 시각(waves_stage1.boss_time_sec)
var _end_t: float = 810.0             # 보스 싸움 끝(저승사자, waves_stage1.forced_saja_sec)
var _mb_t: float = 300.0              # 중간보스 시각(waves_stage1.midboss.time_sec)
var _boss_k: float = 0.0              # 보스 싸움 구간 채움 0..1(흑룡 체력을 깎은 만큼, 처치 = 1)
var _boss_done: bool = false          # 보스를 끝냈다(끝 용 머리 ✓ · 흰 용)
var _fight_s: float = -1.0            # 흑룡과 싸운 시간(초, HudTL.fight — 없으면 -1)
var _boss_hp: float = -1.0            # 끝났을 때 흑룡 남은 체력 0..1(없으면 -1)
var _summary: String = ""             # 요약 줄(풀어 줌 % · 레벨 · 흑룡과 싸움 · 진화 · 연속 처치)
var _cnt_font: Font                   # 풀어 줌·처치 숫자 글꼴(7자리가 무기 칸을 넘으면 한 단계 작게)
var _cnt_sz: int = 15
var _w_pitch: float = W_PITCH         # 무기 칸 간격(진화 무구가 있으면 '진화' 글 폭 + 5 — 이웃 '진화' 글과 붙지 않게)
var _ph: float = 0.0                  # 장부가 지금 펼쳐진 높이(줄이 나타날 때마다 아래로)
# 메타 환산(Save.settlement_view)
var _conv: Array[Dictionary] = []     # {from, from_n, to, to_n, gold, t0, col, row}
var _mult_line: String = ""
var _wallet_line: String = ""
var _err_line: String = ""
var _sayeon: String = ""
var _trial: String = ""               # 신령의 시험 한 줄(치르지 않은 판은 빈 글)
var _trial_note: String = ""          # 그 줄 오른쪽 작은 글(받은 상 / 진 까닭)
var _trial_face: String = ""          # "wieom" 싸워 이김 · "gaho" 모셔 이김 · "" 짐
var _can: Array[String] = []          # '신당에서 지금 할 수 있는 것' 줄(최대 2)
var _can_ok: bool = false             # 살 수 있는 게 있다(아니면 '○○까지 N 남음')
var _goal: String = ""
var _next_tick_s: float = -1.0           # 다음 목표가 막대 눈금 하나면 그 막대 시각(금 테로 깜박 + '다음', 끝 용 머리 = _end_t)
var _cards: Array[Dictionary] = []    # {kind, seal, title, body:PackedStringArray, reward, t0, side, slot}
var _t_cards: float = 0.0             # 카드·할 수 있는 것 시작
var _t_end: float = 2.6               # 연출 끝(건너뛰기 목표)
var _cue_done: int = 0                # 이미 울린 소리 비트(줄 시작·착지·카드)
var _cards_marked: bool = false
# 세로 배치(패널 안 y, _build 에서 정함)
var _y_conv: float = 0.0
var _y_trial: float = 0.0
var _y_say: float = 0.0
var _y_can: float = 0.0
var _y_goal: float = 0.0
var _y_tip: float = 0.0
var _panel_h: float = 200.0
var _tc1: float = 0.0                 # 환산 표: 넋 수 오른쪽 끝(장부 안쪽 x0 기준)
var _tc2: float = 0.0                 # 환산 표: +수 오른쪽 끝
var _wallet_own: bool = false         # 지갑 줄을 표 아래 제 줄에(아니면 '신당에서…' 제목 줄 오른쪽)


func setup(p_result: Dictionary) -> void:
	result = p_result


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	UiKit.setup_fonts()
	_f_body = UiKit.body()
	_f_bold = UiKit.bold()
	_f_small = UiKit.small()
	_f_big = UiKit.big()
	_f_brush = UiKit.brush()
	_paper = UiKit.skin("tile_hanji_paper.png")
	_vignette = UiKit.skin("vignette.png")
	var lr: Variant = Save.get_value("ui.last_run", {})
	_last = lr if lr is Dictionary else {}
	_build()
	Audio.play_sfx(&"sfx_ui_result", &"UI")
	print("[result] focus=%s affordable=%d next_goal=%s sayeon=%s cards=%d trial=%s" % [
		"sindang" if _focus == 0 else "retry", _can.size() if _can_ok else 0, _goal, "yes" if _sayeon != "" else "no", _cards.size(),
		(_trial + " / " + _trial_note) if _trial != "" else "-"])


func _g(key: String, default: Variant = 0) -> Variant:
	if result.has(key):
		return result[key]
	return _last.get(key, default)


## 이 판의 보스가 흑룡인가(재설계 M4 통합): --boss-id 디버그 인자 → waves_stage1.boss.id.
func _dragon_run() -> bool:
	var bid: String = DebugTools.arg("boss-id")
	if bid == "":
		bid = String(Data.get_value("waves_stage1", "boss.id", ""))
	return bid.begins_with("boss_heukryong")


## 배치 시험(디버그 빌드 + `--result-test-digits`): 풀어 줌·처치·환산 넋·공덕/엽전·지갑을 7자리로 바꿔 줄이 장부 안에 드는지 본다.
## 화면에만 쓰는 값이다(세이브·정산은 그대로).
func _test_digits() -> bool:
	return OS.is_debug_build() and DebugTools.arg("result-test-digits") != ""


## 보스 이름: 흑룡 판이면 흑룡, 아니면 옛 보스 역려(--boss-id 시험 판만 — 스테이지 1 플레이어는 보지 않는다).
func _boss_nm() -> String:
	return String(Data.get_value("boss_heukryong", "name_ko", "흑룡")) if _dragon_run() else "역려"


## 이번 판 흑룡 싸움(HudTL.fight — HUD 가 메모리에만 남긴 것, 세이브 아님) → 싸운 시간 · 남은 체력 · 막대 보스 구간 채움.
## 기록이 없으면(용까지 못 감·HUD 없음) 시각으로만: 보스 시각 전 = 0, 뒤 = (시각 − 보스 시각) / (사자 시각 − 보스 시각).
func _read_fight(ending: String) -> void:
	var fd: Dictionary = HudTL.fight
	if _dragon_run() and not fd.is_empty():
		var st: float = float(fd.get("start", -1.0))
		var en: float = float(fd.get("end", st))
		if st >= 0.0 and st <= _time_s + 2.0:      # 지난 판 기록이 남아 있으면 쓰지 않는다
			_fight_s = maxf(0.0, en - st)
			_boss_hp = 0.0 if bool(fd.get("killed", false)) else clampf(float(fd.get("hp", 1.0)), 0.0, 1.0)
	_boss_done = ending == "dragon_ascend" or (_victory and _dragon_run()) or (_fight_s >= 0.0 and _boss_hp == 0.0)
	if _boss_done:
		_boss_k = 1.0
	elif _boss_hp >= 0.0:
		_boss_k = clampf(1.0 - _boss_hp, 0.0, 1.0)
	elif _time_s > _boss_t:
		_boss_k = clampf((_time_s - _boss_t) / maxf(_end_t - _boss_t, 1.0), 0.0, 1.0)


## m:ss(앞 0 없이 — '흑룡까지 2:48 남았다').
static func _mss(s: float) -> String:
	var n: int = maxi(0, int(ceilf(s)))
	return "%d:%02d" % [n / 60, n % 60]


## 받침에 따라 과/와.
static func _gwa(word: String) -> String:
	var c: int = word.unicode_at(word.length() - 1) if word != "" else 0
	return word + ("과" if c >= 0xAC00 and c <= 0xD7A3 and (c - 0xAC00) % 28 != 0 else "와")


## 무기 칸 왼쪽 끝(장부 안쪽 x0 기준). 무기는 오른쪽 끝에 붙인다(최대 6칸). 무기가 없으면 안쪽 폭 전체.
func _weapons_x(iw: float) -> float:
	var n: int = mini(_weapons.size(), 6)
	return iw if n == 0 else iw - float(n) * _w_pitch + (_w_pitch - 18.0)


## 요약 줄(재설계 M4 반복 2 C — 아래가 비어 보이던 장부 채우기): 이미 있는 이번 판 값만(새 세이브 키 없음).
## 풀어 줌 % · 레벨 · 흑룡과 싸움 m:ss · 진화 N · 연속 처치 최고 — 무기 칸 왼쪽에 안 들어가면 뒤에서부터 뺀다.
func _build_summary(n_evo: int) -> void:
	var parts: PackedStringArray = PackedStringArray([_ratio_line])
	var lv: int = int(_g("level", 0))
	if lv > 0:
		parts.append("레벨 %d" % lv)
	if _fight_s >= 0.0:
		parts.append("%s 싸움 %s" % [_gwa(_boss_nm()), _mss(_fight_s)])
	if n_evo > 0:
		parts.append("진화 %d" % n_evo)
	if Juice.kill_streak_best >= 10:
		parts.append("연속 처치 %s" % _comma(Juice.kill_streak_best))
	var room: float = _weapons_x(PANEL_W - 28.0) - 8.0
	while parts.size() > 1 and _f_small.get_string_size("  ·  ".join(parts), HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL).x > room:
		parts.resize(parts.size() - 1)
	_summary = _fit(_f_small, UiKit.SZ_SMALL, "  ·  ".join(parts), room)


## 풀어 줌·처치 숫자 글꼴: 큰 글(15) → 굵은 글(12) → 작은 글(10) 순으로, 두 칸이 무기 칸 왼쪽에 들어가는 것.
func _fit_counts() -> void:
	var room: float = _weapons_x(PANEL_W - 28.0) - 8.0
	var fonts: Array = [[_f_big, UiKit.SZ_BIG], [_f_bold, UiKit.SZ_BODY], [_f_small, UiKit.SZ_SMALL]]
	for fz: Array in fonts:
		_cnt_font = fz[0]
		_cnt_sz = int(fz[1])
		if _counts_w() <= room:
			return


## 풀어 줌·처치 줄 폭(현재 숫자 글꼴). 두 번째 칸 x = _count_x2().
func _counts_w() -> float:
	return _count_x2() + _count_w(1)


func _count_w(i: int) -> float:
	var lab: String = "풀어 줌" if i == 0 else "처치"
	var n: int = _haewon if i == 0 else _toechi
	var w: float = 13.0 + _f_body.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY).x + 4.0
	w += _cnt_font.get_string_size(_comma(n), HORIZONTAL_ALIGNMENT_LEFT, -1, _cnt_sz).x
	if _news.has("haewon" if i == 0 else "toechi"):
		w += 17.0
	return w


func _count_x2() -> float:
	return maxf(118.0, _count_w(0) + 14.0)


func _build() -> void:
	_victory = bool(_g("victory", false))
	var ending: String = String(_last.get("ending", result.get("ending", "")))
	_time_s = float(_g("time_sec", 0.0))
	_boss_t = Data.num("waves_stage1", "boss_time_sec", 600.0)
	_end_t = maxf(_boss_t + 60.0, Data.num("waves_stage1", "forced_saja_sec", _boss_t + 210.0))
	_mb_t = Data.num("waves_stage1", "midboss.time_sec", 300.0)
	_read_fight(ending)
	var bn: String = _boss_nm()
	if ending == "abandon":
		_title = "굿판을 거두었다"
		_ending = "굿을 멈추고 판을 거두었다"
	elif ending == "timeout" or ending == "hard_cap":
		# 보스를 풀지 못해 저승사자가 거둬 감(forced_saja_sec — 스테이지 1 은 13:30) — 사망이 아니다 (core 통합)
		_title = "사자가 판을 거두었다"
		_ending = "%s 다 풀지 못했다 — 저승사자가 굿판을 거두었다" % UiCopy.eul(bn)
		if _dragon_run():
			# 흑룡 판: 13:30 에 흑룡은 물러가고(DragonBoss.leave) 사자가 굿판을 거둔다 — 이야기(어머니의 넋)로 말한다(재설계 M5 O).
			# 어디서 멈췄는지는 남은 체력으로(재설계 M4 반복 2 C). 용까지 못 갔으면(기록 없음) 체력 줄 없이.
			_title = "%s 물러갔다" % UiCopy.iga(bn)
			_ending = "어머니의 넋을 되찾지 못했다"
			if _boss_hp > 0.0:
				_ending += " — %s 체력 %d%%" % [bn, maxi(1, int(ceilf(_boss_hp * 100.0)))]
	elif ending == "dragon_ascend" or (_victory and _dragon_run()):
		# 재설계 M4: 흑룡을 쓰러뜨려 흰 용으로 올려 보냄(spawn_director route) — 처치 연출의 "굿이 끝났다"를 그대로 잇는다
		_title = "굿이 끝났다"
		_ending = "흑룡을 풀어 보냈다 — 어머니의 넋이 돌아왔다"
	elif _victory:
		_title = "굿이 끝났다"
		_ending = "%s까지 지켜 냈다 — 넋길이 열렸다" % K.fmt_time(_boss_t)
	else:
		_title = "굿판이 흩어졌다"
		# 흑룡 판(재설계 M4 반복 2 C): 어디서 멈췄는지 — 용 앞(남은 시간) / 용과 싸우다(남은 체력)
		if _dragon_run() and _time_s < _boss_t:
			_ending = "굿판에서 쓰러졌다 — %s까지 %s 남았다" % [bn, _mss(_boss_t - _time_s)]
		elif _dragon_run() and _boss_hp > 0.0:
			_ending = "%s 앞에서 쓰러졌다 — %s 체력 %d%% 남았다" % [bn, bn, maxi(1, int(ceilf(_boss_hp * 100.0)))]
		elif _dragon_run():
			_ending = "%s 앞에서 쓰러졌다 — 다음 판은 더 강해진다" % bn
		else:
			_ending = "굿판에서 쓰러졌다 — 다음 판은 더 강해진다"
	_ending = _fit(_f_body, UiKit.SZ_BODY, _ending, PANEL_W - 28.0 - 96.0)
	_haewon = int(_g("haewon", 0))
	_toechi = int(_g("toechi", 0))
	if _test_digits():
		_haewon = 9876543
		_toechi = 9999999
	var tot: int = _haewon + _toechi
	var nr: float = 0.5 if tot == 0 else float(_haewon) / float(tot)
	var face: String = "반반의 얼굴"
	if nr >= 0.55:
		face = "한의 얼굴"
	elif nr <= 0.45:
		face = "살의 얼굴"
	# 흑룡 판(재설계 M4 통합): 역려의 한·살 얼굴은 없다 — 풀어 준 비율만
	_ratio_line = ("풀어 줌 %d%%" % int(roundf(nr * 100.0))) if _dragon_run() else ("풀어 줌 %d%% — 역려: %s" % [int(roundf(nr * 100.0)), face])
	_news = _last.get("new_best", [])
	var ws: Variant = _last.get("weapons", [])
	var n_evo: int = 0
	if ws is Array:
		for e: Variant in ws:
			var parts: PackedStringArray = String(e).split(":")
			var id: String = parts[0]
			# 진화·결합 무구는 최대 레벨이 1 이라 '1' 로 보였다(재설계 M4 반복 2 C) — 레벨 대신 금 '진화'/'결합' 표
			var tag: String = "진화" if not Data.evolution(id).is_empty() else ("결합" if not Data.union(id).is_empty() else "")
			if tag != "":
				n_evo += 1
			_weapons.append({"id": id, "lv": int(parts[1]) if parts.size() > 1 else 1, "tag": tag,
				"icon": UiKit.weapon_icon(id, true), "white": UiKit.weapon_color(id) == "white"})
			if tag != "":
				_w_pitch = maxf(_w_pitch, _f_bold.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL).x + 5.0)
	_build_summary(n_evo)
	_fit_counts()
	# '다음 굿판의 길'(첫 세 판, onboarding_hints.death_cards_first3)
	var runs: int = int(Save.get_value("ui.runs", 1))
	var tip: String = ""
	if ending == "timeout" and runs <= 3:
		# 흑룡에게는 흰 매듭이 없다(옛 역려 한형 도움말) — 몸 마디를 때려도 머리 체력이 깎인다(05 §6)
		tip = String(Data.get_value("waves_stage1", "hud.result_tip_timeout_dragon_ko", DRAGON_TIP_TIMEOUT)) if _dragon_run() else UiCopy.DEATH_TIP_TIMEOUT
	elif not _victory and runs <= 3 and ending not in ["timeout", "hard_cap", "abandon"]:
		if int(_last.get("rings", 1)) == 0:
			tip = UiCopy.DEATH_TIP_NO_RING
		elif nr < 0.15:
			tip = UiCopy.DEATH_TIP_LOW_HAEWON
		elif nr > 0.85:
			tip = UiCopy.DEATH_TIP_HIGH_HAEWON
		elif _weapons.size() <= 3:
			tip = UiCopy.DEATH_TIP_FEW_WEAPONS
	if tip != "":
		_tip = UiKit.wrap(_f_small, UiKit.SZ_SMALL, "도움말: " + tip, PANEL_W - 28.0, 2)
	_build_settlement()
	_layout()


## 메타 정산 → 진행 막대·환산 줄·지갑 줄·사연·할 수 있는 것·다음 목표·한지 카드(시간표 포함).
func _build_settlement() -> void:
	var sv: Dictionary = Save.settlement_view()
	# 진행 막대(정산이 없으면 결과 사전만으로)
	var pg: Dictionary = sv.get("progress", {}) if sv.get("progress") is Dictionary else {}
	var trials: int = int(pg.get("trials", 0))
	var mboss: bool = bool(pg.get("mboss", false))
	var boss: bool = bool(pg.get("boss", _victory)) or _boss_done
	_boss_done = boss
	if boss:
		_boss_k = 1.0
	_best_s = float(pg.get("best_s", _time_s))
	_new_best = bool(pg.get("new_best", false))
	# 진행 막대 사건 표지(재설계 M4 반복 2 C): HUD 진행 바와 같은 hud_marks — 0:00–보스 시각 구간 위에
	_tl = HudTL.new()
	_tl.load_marks(_boss_t, true)
	# 막대 아래 이름표: 중간보스(강철이) · 끝 용 머리(흑룡). 시련이 켜진 판(스테이지 1 밖)만 첫 시험.
	_marks = []
	var trials_on: bool = TrialDirector.stage_flag("trials_enabled", true)
	if trials_on:
		var tr: Variant = Data.get_value("waves_stage1", "trials", [])
		var t1: float = float((tr[0] as Dictionary).get("time_sec", 180)) if (tr is Array and not (tr as Array).is_empty() and tr[0] is Dictionary) else 180.0
		if t1 < _boss_t:
			_marks.append({"label": "첫 시험", "done": trials >= 1, "t": t1})
	# 신령의 시험(재설계 M6): 시각은 판 데이터, ✓ = 이번 판에 이김
	var tv: Dictionary = sv.get("trial", {}) if sv.get("trial") is Dictionary else {}
	var st_sec: float = MetaRules.stage_trial_sec() if MetaRules.stage_trial_on() else -1.0
	if st_sec > 0.0 and st_sec < _boss_t:
		_marks.append({"label": "신령의 시험", "done": bool(tv.get("won", false)), "t": st_sec})
	_build_trial(tv, bool(sv.get("ok", false)))
	var mi: int = _tl.first_of(HudTL.K_MIDBOSS)
	if mi >= 0:
		_mb_t = _tl.time_at(mi)
	if _mb_t > 0.0 and _mb_t < _boss_t:
		var mb_lab: String = _tl.label_of(mi) if mi >= 0 else "큰 귀신"
		_marks.append({"label": mb_lab if mb_lab != "" else "큰 귀신", "done": mboss, "t": _mb_t})
	_marks.append({"label": _boss_nm(), "done": boss, "t": -1.0})
	var t: float = T_CONV
	if not sv.is_empty():
		if not bool(sv.get("ok", false)):
			_err_line = String(sv.get("error", "")) if String(sv.get("error", "")) != "" else "기록이 저장되지 않았습니다"
		else:
			# 환산 표(재설계 M4 반복 2 C): 한 열에 줄마다 같은 칸(이름 · 넋 수 · 화살 · 공덕/엽전 · +수) — 두 열로 나눠
			# '공덕 +N' 이 옆 열 '사연' 에 겹치고 '엽전 +N' 이 장부 밖으로 나가던 것. 줄은 최대 4.
			for r: Variant in sv.get("rows", []):
				if not (r is Dictionary) or _conv.size() >= 4:
					continue
				var d: Dictionary = r
				_conv.append({"from": String(d.get("from", d.get("label", ""))), "from_n": int(d.get("from_n", 0)),
					"to": String(d.get("to", "")), "to_n": int(d.get("to_n", 0)), "gold": bool(d.get("gold", false)),
					"t0": t, "col": 0, "row": _conv.size()})
				if _test_digits():
					_conv[_conv.size() - 1]["from_n"] = 9876543 if int(d.get("from_n", 0)) >= 0 else -1
					_conv[_conv.size() - 1]["to_n"] = 9999999
				t += ROW_GAP
			var ml: PackedStringArray = PackedStringArray()
			for m: Variant in sv.get("mults", []):
				var ms: String = String(m)
				if _dragon_run():
					# 흑룡 판(재설계 M4 반복 2 C): 정산 줄의 역려 시절 말 — '푼 매듭 n/7'(흑룡엔 매듭이 없다)은 빼고 이름은 흑룡으로. 배수 값은 그대로.
					var ki: int = ms.find(" · 푼 매듭 ")
					if ki >= 0:
						var xi: int = ms.find(" ×", ki)
						ms = ms.substr(0, ki) + (ms.substr(xi) if xi >= 0 else "")
					ms = ms.replace("역려를", UiCopy.eul(_boss_nm())).replace("역려", _boss_nm())
				ml.append(ms)
			_mult_line = "  ·  ".join(ml)
			_wallet_line = "가진 것  공덕 %s  ·  엽전 %s" % [_comma(int(sv.get("wallet_G", 0))), _comma(int(sv.get("wallet_B", 0)))]
			if _test_digits():
				_wallet_line = "가진 것  공덕 %s  ·  엽전 %s" % [_comma(9999999), _comma(9876543)]
			# 사연 한 줄
			var sy: Dictionary = sv.get("sayeon", {}) if sv.get("sayeon") is Dictionary else {}
			if String(sy.get("quote", "")) != "":
				# 인용을 먼저 줄이고 '— 이름'은 남긴다(말한 사람이 '…'로 잘리던 것)
				var who: String = " — " + String(sy.get("who", "")) if String(sy.get("who", "")) != "" else ""
				var ww: float = _f_body.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY).x
				_sayeon = _fit(_f_body, UiKit.SZ_BODY, "「%s」" % String(sy["quote"]), PANEL_W - 28.0 - ww) + who
			# 신당에서 지금 할 수 있는 것
			var aff: Array = sv.get("affordable", []) if sv.get("affordable") is Array else []
			var pick: Array = aff.duplicate()
			if not aff.is_empty() and String((aff[aff.size() - 1] as Dictionary).get("kind", "")) == "trial":
				pick.push_front(pick.pop_back())     # 시험 문은 목록 맨 끝이라 두 줄에서 잘린다 — 열 수 있으면 첫 줄로
			for a: Variant in pick:
				if _can.size() >= 2 or not (a is Dictionary):
					continue
				var ad: Dictionary = a
				_can.append(_fit(_f_body, UiKit.SZ_BODY, "%s — %s  (%s %s)" % [String(ad["name"]), String(ad["effect"]), String(ad["cur_ko"]), _comma(int(ad["cost"]))], PANEL_W - 44.0))
			_can_ok = not _can.is_empty()
			if not _can_ok:
				var np: Dictionary = sv.get("nearest", {}) if sv.get("nearest") is Dictionary else {}
				if not np.is_empty():
					_can.append(_fit(_f_body, UiKit.SZ_BODY, "%s까지 %s %s 남음 — %s" % [String(np["name"]), String(np["cur_ko"]), _comma(int(np["need"])), String(np["effect"])], PANEL_W - 44.0))
			var up_n: int = int(sv.get("upgrades_n", 0))
			var ng: Dictionary = sv.get("next_goal", {}) if sv.get("next_goal") is Dictionary else {}
			var gl: String = String(ng.get("long", ng.get("short", "")))
			var gid: String = String(ng.get("id", ""))
			# 흑룡 판(재설계 M4 반복 2 C): 큰 귀신 = 막대 이름표와 같은 이름(강철이), 한·살 얼굴 목표(bow·sal)는 용에게 없다 — 줄을 뺀다
			var mlab: String = _tl.label_of(mi) if mi >= 0 else ""
			if gid == "mboss" and mlab != "":
				gl = gl.replace("큰 귀신을", UiCopy.eul(mlab)).replace("큰 귀신", mlab)
			if _dragon_run() and gid in ["bow", "sal"]:
				ng = {}
			# 한 줄에 안 들면 중간 형(mid) → 짧은 형(short) 순으로(재설계 M5 통합 R-9) — 그래도 안 들면 말줄임
			if not ng.is_empty() and gl != "" and _f_bold.get_string_size("다음 목표: " + gl, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY).x > PANEL_W - 44.0:
				for alt_k: String in ["mid", "short"]:
					var alt: String = String(ng.get(alt_k, ""))
					if gid == "mboss" and mlab != "":
						alt = alt.replace("큰 귀신을", UiCopy.eul(mlab)).replace("큰 귀신", mlab)
					if alt != "" and _f_bold.get_string_size("다음 목표: " + alt, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY).x <= PANEL_W - 44.0:
						gl = alt
						break
			_goal = _fit(_f_bold, UiKit.SZ_BODY, "다음 목표: " + gl, PANEL_W - 44.0) if not ng.is_empty() and gl != "" else ""
			# 다음 목표가 막대 위 표지 하나면 깜박(시험·중간보스 = 그 표지, 보스 = 끝 용 머리).
			_next_tick_s = float({"mboss": _mb_t, "boss": _end_t, "trial": st_sec, "trial_one": st_sec}.get(String(ng.get("id", "")), -1.0))
			_primary = _can_ok
			# 단추 숫자 = 지금 살 수 있는 것 수(위 목록과 같은 셈). 강화 칸 총수(up_n)는 살 수 없는 것까지 세어 어긋나 보였다.
			if _can_ok:
				_btn_labels[0] = "신당으로 (할 것 %d)" % aff.size()
			elif up_n > 0:
				_btn_labels[0] = "신당으로"
	if not Save.lobby_route():
		_btn_labels[0] = "타이틀로"
		_primary = false
	_focus = 0 if _primary else 1
	if not _conv.is_empty():
		t = float(_conv[_conv.size() - 1]["t0"]) + ROW_TO + 0.2 + 0.15
	_t_cards = maxf(t, T_CONV)
	var cards: Variant = sv.get("cards", []) if not sv.is_empty() else []
	var i: int = 0
	if cards is Array:
		for c: Variant in cards:
			if not (c is Dictionary) or i >= 4:
				continue
			var cd: Dictionary = c
			var seal: String = String(cd.get("seal", "넋"))
			if SEAL_FALLBACK.has(seal):
				seal = String(SEAL_FALLBACK[seal])
			_cards.append({"kind": String(cd.get("kind", "")), "seal": seal, "title": String(cd.get("title", "")),
				"body": UiKit.wrap(_f_small, UiKit.SZ_SMALL, String(cd.get("body", "")), CARD_W - 12.0, 4),
				"reward": String(cd.get("reward", "")), "t0": _t_cards + float(i) * CARD_GAP,
				"side": 1 if i % 2 == 0 else -1, "slot": i >> 1})
			i += 1
	_t_end = maxf(2.6, (_t_cards + float(_cards.size() - 1) * CARD_GAP + 0.45) if not _cards.is_empty() else _t_cards + 0.3)


## 신령의 시험 한 줄(이겼든 졌든, 치른 판만). 상 = 정산표 값(배율 전 — '모은 엽전' 줄에 이미 든 것).
## saved = 정산이 저장되었는가. 저장이 실패해 정산이 되돌려졌으면 '받았다'고 하지 않는다(이긴 것은 참이니 남긴다).
func _build_trial(tv: Dictionary, saved: bool = true) -> void:
	if tv.is_empty():
		return
	var nm: String = String(tv.get("name", "신령"))
	_trial_face = String(tv.get("face", ""))
	if bool(tv.get("won", false)):
		_trial = "%s의 시험을 %s 이겼다" % [nm, "싸워" if _trial_face == "wieom" else "모셔"]
		_trial_note = ("%s %s을 받았다" % [String(tv.get("reward_ko", "")), _comma(int(tv.get("reward_n", 0)))]) if saved else "기록되지 않았다"
	else:
		_trial = "%s의 시험에 졌다" % nm
		_trial_note = {"timeout": "시간이 다 되었다", "down": "시험 중에 쓰러졌다"}.get(String(tv.get("why", "")), "다음 판에 다시 온다")


## 패널 안 세로 배치. 다 담으면 단추를 덮을 때만 덜 급한 줄부터 뺀다: 사연 → '할 수 있는 것' 둘째 줄 → 도움말.
func _layout() -> void:
	_stack()
	if _panel_h > PANEL_H_MAX and _sayeon != "":
		_sayeon = ""
		_stack()
	if _panel_h > PANEL_H_MAX and _can.size() > 1:
		_can.resize(1)
		_stack()
	if _panel_h > PANEL_H_MAX and not _tip.is_empty():
		_tip = PackedStringArray()
		_stack()


## 있는 칸만 쌓는다. y = 지금까지 그린 것의 아래 끝(장부 안 y).
## 재설계 M4 반복 2 C: 환산은 한 열 표(최대 4줄), 지갑 줄은 '신당에서 지금 할 수 있는 것' 제목 줄 오른쪽(없으면 표 아래 한 줄).
func _stack() -> void:
	_conv_cols()
	_y_conv = Y_CONV
	var y: float = Y_TOP_END
	var nrow: int = _conv.size() if not _conv.is_empty() else (1 if _err_line != "" else 0)
	if nrow > 0:
		y = Y_CONV + CONV_LH * float(nrow - 1) + 4.0
	_wallet_own = _wallet_line != "" and not _wallet_beside()
	if _wallet_own:
		y += 14.0
	_y_trial = y + 11.0
	if _trial != "":
		y += 14.0
	_y_say = y + 7.0
	if _sayeon != "":
		y += 18.0
	elif not _tip.is_empty():
		_y_tip = y + 7.0
		y += 13.0 * float(_tip.size()) + 5.0
	_y_can = y + 12.0
	if not _can.is_empty():
		y += 22.0 + 14.0 * float(_can.size())
	_y_goal = y + 12.0
	if _goal != "":
		y += 18.0
	_panel_h = maxf(Y_TOP_END, y + 6.0)
	_ph = Y_TOP_END


## 환산 표 칸(장부 안쪽 x0 기준): _tc1 = 넋 수 오른쪽 끝, _tc2 = +수 오른쪽 끝. 줄들의 실제 글 폭으로 정한다(7자리까지 안).
## 배율 줄은 표 오른쪽 빈칸(첫 줄 높이)에 들어가는 만큼만(뒤 배율부터 뺀다).
func _conv_cols() -> void:
	var lw: float = 0.0
	var nw: float = 0.0
	var tw: float = 0.0
	var vw: float = 0.0
	for c: Dictionary in _conv:
		lw = maxf(lw, _f_body.get_string_size(String(c["from"]), HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY).x)
		if int(c["from_n"]) >= 0:
			nw = maxf(nw, _f_bold.get_string_size(_comma(int(c["from_n"])), HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY).x)
		tw = maxf(tw, _f_body.get_string_size(String(c["to"]), HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY).x)
		vw = maxf(vw, _f_bold.get_string_size("+" + _comma(int(c["to_n"])), HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY).x)
	_tc1 = 11.0 + lw + 6.0 + nw
	_tc2 = _tc1 + 21.0 + tw + 6.0 + vw
	var room: float = PANEL_W - 28.0 - _tc2 - 14.0
	var ml: PackedStringArray = _mult_line.split("  ·  ", false)
	while ml.size() > 1 and _f_small.get_string_size("  ·  ".join(ml), HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL).x > room:
		ml.resize(ml.size() - 1)
	_mult_line = _fit(_f_small, UiKit.SZ_SMALL, "  ·  ".join(ml), room) if room >= 30.0 and not ml.is_empty() else ""


## 지갑 줄이 '신당에서…' 제목 줄 오른쪽에 들어가나(안 들어가면 '가진 것' 머리말을 빼 보고, 그래도 안 되면 제 줄).
func _wallet_beside() -> bool:
	if _can.is_empty():
		return false
	var room: float = PANEL_W - 28.0 - _f_bold.get_string_size(_can_title(), HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY).x - 16.0
	if _f_small.get_string_size(_wallet_line, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL).x <= room:
		return true
	var short: String = _wallet_line.trim_prefix("가진 것  ")
	if _f_small.get_string_size(short, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL).x <= room:
		_wallet_line = short
		return true
	return false


func _can_title() -> String:
	return "신당에서 지금 할 수 있는 것" if _can_ok else "신당에서 다음에 할 것"


## 장부가 지금 펼쳐질 높이: 머리 묶음 → 환산 줄이 나타날 때마다 그 줄까지 → 사연·할 수 있는 것·다음 목표 차례에 끝까지.
## 글보다 조금 먼저 펼친다(글이 장부 밖에 먼저 찍히지 않게).
func _ph_target() -> float:
	var hgt: float = Y_TOP_END
	for c: Dictionary in _conv:
		if _t >= float(c["t0"]) - 0.15:
			hgt = maxf(hgt, Y_CONV + CONV_LH * float(c["row"]) + 6.0)
	if _err_line != "" and _t >= T_CONV - 0.25:
		hgt = maxf(hgt, Y_CONV + 6.0)
	if _t >= _t_cards - 0.5:
		hgt = _panel_h
	return minf(hgt, _panel_h)


static func _fit(f: Font, sz: int, s: String, w: float) -> String:
	if f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x <= w:
		return s
	var t: String = s
	while t.length() > 1 and f.get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > w:
		t = t.left(t.length() - 1)
	return t + "…"


func _process(delta: float) -> void:
	_t += delta
	_lock_left = maxf(0.0, _lock_left - delta)
	var tg: float = _ph_target()
	_ph = tg if absf(tg - _ph) < 0.5 else _ph + (tg - _ph) * (1.0 - exp(-18.0 * delta))
	_cues()
	queue_redraw()


## 소리: 환산 줄 착지마다 '딸깍', 한지 카드마다 종이 넘김(+해금 카드는 인장 소리). 건너뛰면 남은 소리는 울리지 않는다.
func _cues() -> void:
	for i in _conv.size():
		var bit: int = 1 << i
		if _cue_done & bit == 0 and _t >= float(_conv[i]["t0"]) + 0.15 + ROW_TO:
			_cue_done |= bit
			Audio.play_sfx(&"sfx_ui_settle_tick", &"UI")
	for i in _cards.size():
		var bit2: int = 1 << (8 + i)
		if _cue_done & bit2 == 0 and _t >= float(_cards[i]["t0"]):
			_cue_done |= bit2
			Audio.play_sfx(&"sfx_ui_singirok_page", &"UI")
		var bit3: int = 1 << (16 + i)
		if _cue_done & bit3 == 0 and _t >= float(_cards[i]["t0"]) + 0.18:
			_cue_done |= bit3
			if String(_cards[i]["kind"]) in ["inyeon", "open", "uiroe"]:
				Audio.play_sfx(&"sfx_ui_unlock", &"UI")
	if not _cards_marked and not _cards.is_empty() and _t >= _t_cards:
		_cards_marked = true
		Save.last_settlement["result_cards_shown"] = true   # 신당이 같은 사연 알림을 다시 띄우지 않게


func _skip() -> void:
	_t = _t_end
	_ph = _panel_h
	_cue_done = 0x7fffffff           # 건너뛴 연출의 소리를 한꺼번에 몰아 울리지 않는다
	if not _cards.is_empty():
		_cards_marked = true
		Save.last_settlement["result_cards_shown"] = true


func _unhandled_input(event: InputEvent) -> void:
	if _lock_left > 0.0:
		if event is InputEventKey or event is InputEventJoypadButton:
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"move_left") or event.is_action_pressed(&"ui_left"):
		_focus = 0
	elif event.is_action_pressed(&"move_right") or event.is_action_pressed(&"ui_right"):
		_focus = 1
	elif event.is_action_pressed(&"confirm") or event.is_action_pressed(&"ui_accept"):
		if _t < _t_end:
			_skip()          # 연출 건너뛰기
		else:
			_press(_focus)
	elif event.is_action_pressed(&"pause") or event.is_action_pressed(&"cancel"):
		if _t < _t_end:
			_skip()          # 연출 중 Esc 는 건너뛰기만(결과를 못 보고 넘어가지 않게)
		else:
			_press(0)
	else:
		return
	get_viewport().set_input_as_handled()


## 0 = 신당으로(신당이 안 열렸으면 타이틀), 1 = 다시 굿판
func _press(i: int) -> void:
	Audio.play_sfx(&"sfx_ui_confirm", &"UI")
	if i == 1:
		retry_requested.emit()
	else:
		title_requested.emit()


func _btn_rect(i: int) -> Rect2:
	var cx: float = roundf(size.x * 0.5)
	if i == 0:
		return Rect2(cx - 164, size.y - 30, 184, 22)
	return Rect2(cx + 32, size.y - 30, 132, 22)


func _gui_input(event: InputEvent) -> void:
	if _lock_left > 0.0 or _t < T_BTN:
		return
	if event is InputEventMouseMotion:
		for i in 2:
			if _btn_rect(i).has_point((event as InputEventMouseMotion).position):
				_focus = i
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		for i in 2:
			if _btn_rect(i).has_point((event as InputEventMouseButton).position):
				_press(i)
				accept_event()
				return
		if _t < _t_end:
			_skip()
			accept_event()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	var cx: float = roundf(w * 0.5)
	draw_rect(Rect2(0, 0, w, h), UiKit.MEOK)
	var asc: bool = _boss_done and _dragon_run()
	if asc:
		_draw_dawn(w, cx)        # 흑룡을 풀어 보낸 판: 위쪽 새벽빛(촛불 뒤)
	# 촛불(1막): 제목 뒤 작은 불꽃, 0.5Hz 깜박
	var fl: float = 0.85 + 0.15 * sin(_t * TAU * 0.5) + 0.05 * sin(_t * 23.0)
	var cy: float = 18.0
	for k in 4:
		var rr: float = 34.0 * fl * (1.0 - float(k) * 0.22)
		draw_circle(Vector2(cx, cy + 14.0), rr, Color(UiKit.HWANG_DK, 0.04 + 0.025 * float(k)))
	if _vignette != null:
		draw_texture_rect(_vignette, Rect2(0, 0, w, h), false, Color(1, 1, 1, 0.5))
	if asc:
		_draw_white_dragon(cx)   # 비네트 위(어둠에 먹히지 않게) — 제목 오른쪽 위로 오르는 작은 흰 용
	# 1막 제목 + 부제
	var a1: float = clampf(_t / 0.5, 0.0, 1.0)
	# 붓 글꼴은 '흩'·'끝'처럼 세로로 쌓인 글자가 기준선 아래로 ~19px 내려온다 — 제목을 6px 올리고 부제를 장부 바로 위(67)로(재설계 M4 반복 2 C: 겹침)
	var ty: float = 38.0 - roundf((1.0 - UiKit.ease_out_cubic(a1)) * 8.0)
	UiKit.text_outline(self, _f_brush, 36, Vector2(cx, ty), _title, Color(UiKit.HANJI_UI if _victory else UiKit.HANJI, a1), 1, 2)
	UiKit.text(self, _f_bold, UiKit.SZ_BODY, Vector2(cx, ty + 29.0), "이번 판에서 얻은 것", Color(UiKit.HWANG_HI, a1), 1)
	# 2막 장부(줄이 나타날 때마다 아래로 펼쳐진다 — _ph)
	var a2: float = clampf((_t - T_PANEL) / 0.3, 0.0, 1.0)
	if a2 <= 0.0:
		return
	var pr: Rect2 = Rect2(cx - PANEL_W * 0.5, PANEL_Y, PANEL_W, roundf(_ph))
	pr.position.y += roundf((1.0 - UiKit.ease_out_cubic(a2)) * 10.0)
	draw_rect(Rect2(pr.position + Vector2(3, 4), pr.size), Color(UiKit.MEOK_1, 0.8 * a2))
	UiKit.draw_hanji_panel(self, pr, _paper)
	UiKit.draw_dancheong(self, Rect2(pr.position.x + 2, pr.position.y + 2, pr.size.x - 4, 4))
	var ink: Color = UiKit.INK
	var x0: float = pr.position.x + 14.0
	var iw: float = pr.size.x - 28.0
	var py: float = pr.position.y
	draw_string(_f_body, Vector2(x0, py + 20), _ending, HORIZONTAL_ALIGNMENT_LEFT, iw, UiKit.SZ_BODY, ink)
	_draw_progress(x0, py + BAR_Y, iw)
	draw_rect(Rect2(x0, py + 53, iw, 1), UiKit.HANJI_4)
	# 풀어 줌 · 처치(같은 크기·굵기, 숫자 롤링). 두 번째 칸은 첫 칸 폭을 따라 밀린다(7자리도 겹치지 않게).
	var roll: float = UiKit.ease_out_cubic(clampf((_t - T_ROLL) / 0.9, 0.0, 1.0))
	var ry: float = py + 70.0
	var rows: Array = [["풀어 줌", _haewon, true, "haewon"], ["처치", _toechi, false, "toechi"]]
	for i in 2:
		var rw: Array = rows[i]
		var rx: float = x0 + (0.0 if i == 0 else _count_x2())
		UiKit.draw_kind_mark(self, Vector2(rx + 5, ry - 5), 3.5, bool(rw[2]))
		draw_string(_f_body, Vector2(rx + 13, ry), String(rw[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY, ink if bool(rw[2]) else UiKit.JEOK_DK)
		var lw: float = _f_body.get_string_size(String(rw[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY).x
		var n: int = int(roundf(float(rw[1]) * roll))
		var nyo: float = 1.0 if _cnt_sz >= UiKit.SZ_BIG else 0.0
		draw_string(_cnt_font, Vector2(rx + 17 + lw, ry + nyo), _comma(n), HORIZONTAL_ALIGNMENT_LEFT, -1, _cnt_sz, ink)
		if _news.has(String(rw[3])) and roll >= 1.0:
			var nw: float = _cnt_font.get_string_size(_comma(int(rw[1])), HORIZONTAL_ALIGNMENT_LEFT, -1, _cnt_sz).x
			_new_seal(Vector2(rx + 20 + lw + nw, ry - 12))
	# 요약 줄(풀어 줌 % · 레벨 · 흑룡과 싸움 · 진화 · 연속 처치) — 숫자가 다 구른 뒤 옅게 들어온다
	var a_sum: float = clampf((_t - T_ROLL - 0.5) / 0.3, 0.0, 1.0)
	if a_sum > 0.0:
		draw_string(_f_small, Vector2(x0, py + 86), _summary, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL, Color(UiKit.HANJI_5, a_sum))
	# 무기(오른쪽 끝에 붙여, 최대 6칸): 레벨 숫자 / 진화·결합 무구는 금 테 + 금 반짝임 + 금 '진화'·'결합'(최대 레벨 1 이라 '1' 로 보이던 것)
	var wx: float = x0 + _weapons_x(iw)
	for i in mini(_weapons.size(), 6):
		var wd: Dictionary = _weapons[i]
		var r: Rect2 = Rect2(wx + float(i) * _w_pitch, py + 57, 18, 18)
		var tag: String = String(wd["tag"])
		draw_rect(r, UiKit.MEOK_2)
		var tex: Texture2D = wd["icon"]
		if tex != null:
			draw_texture(tex, r.position + Vector2(1, 1))
		else:
			UiKit.draw_glyph_medallion(self, r.grow(-1.0), String(wd["id"]), bool(wd["white"]), _f_small)
		if tag != "":
			draw_rect(r, UiKit.HWANG, false, 1.0)
			UiKit.px_diamond(self, r.position + Vector2(17, 1), 3.0, UiKit.MEOK)
			UiKit.px_diamond(self, r.position + Vector2(17, 1), 2.0, UiKit.HWANG_HI)
			var tgw: float = _f_bold.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL).x
			draw_string(_f_bold, Vector2(roundf(r.get_center().x - tgw * 0.5), r.end.y + 10), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL, UiKit.HWANG_DK)
		else:
			draw_rect(r, UiKit.HANJI_3 if bool(wd["white"]) else UiKit.JEOK, false, 1.0)
			var ls: String = "%d" % int(wd["lv"])
			var lsw: float = _f_small.get_string_size(ls, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL).x
			draw_string(_f_small, Vector2(roundf(r.get_center().x - lsw * 0.5), r.end.y + 10), ls, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL, UiKit.INK)
	draw_rect(Rect2(x0, py + 91, iw, 1), UiKit.HANJI_4)
	# 환산(풀어 준 넋 → 공덕 · 모은 엽전 → 엽전 · 사연 → 공덕 · 처치 기록 → 엽전: 한 열 표)
	if not _conv.is_empty() or _err_line != "":
		_draw_conversion(Rect2(x0, py + _y_conv, iw, CONV_LH * float(maxi(1, _conv.size()))))
	# 사연 한 줄 / 도움말, 할 수 있는 것, 다음 목표(환산이 끝난 뒤 차례로)
	var a4: float = clampf((_t - _t_cards + 0.2) / 0.3, 0.0, 1.0)
	if a4 > 0.0:
		if _wallet_own and _wallet_line != "":
			var yw: float = py + Y_CONV + CONV_LH * float(maxi(1, _conv.size()) - 1) + 16.0
			var ww: float = _f_small.get_string_size(_wallet_line, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL).x
			draw_string(_f_small, Vector2(x0 + iw - ww, yw), _wallet_line, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL, Color(UiKit.INK, a4))
		if _trial != "":
			var won: bool = _trial_face != ""
			var yt: float = py + _y_trial + 1.0
			if won:
				UiKit.draw_kind_mark(self, Vector2(x0 + 5, yt - 4), 3.5, _trial_face == "gaho")
			else:
				draw_arc(Vector2(x0 + 5, yt - 4), 3.5, 0.0, TAU, 16, Color(UiKit.HANJI_5, a4), 1.0)
			draw_string(_f_bold, Vector2(x0 + 14, yt), _trial, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY, Color(ink if won else UiKit.JEOK_DK, a4))
			var tnw: float = _f_small.get_string_size(_trial_note, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL).x
			draw_string(_f_small, Vector2(x0 + iw - tnw, yt), _trial_note, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL, Color(UiKit.INK, a4))
		if _sayeon != "":
			draw_string(_f_body, Vector2(x0, py + _y_say + 8), _sayeon, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY, Color(UiKit.HANJI_5, a4))
		elif not _tip.is_empty():
			var yy: float = py + _y_tip + 8.0
			for ln: String in _tip:
				draw_string(_f_small, Vector2(x0, yy), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL, Color(UiKit.JEOK_DK, a4))
				yy += 13.0
		if not _can.is_empty():
			var yc: float = py + _y_can + 4.0
			draw_rect(Rect2(x0 - 4, yc - 10, iw + 8, 14.0 * float(_can.size()) + 18.0), Color(UiKit.HANJI_2, 0.55 * a4))
			draw_string(_f_bold, Vector2(x0, yc), _can_title(), HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY, Color(UiKit.JEOK_DK, a4))
			if not _wallet_own and _wallet_line != "":
				# 가진 것(공덕·엽전)은 '할 수 있는 것' 제목 줄 오른쪽 — 무엇을 살 수 있는지와 나란히
				var ww2: float = _f_small.get_string_size(_wallet_line, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL).x
				draw_string(_f_small, Vector2(x0 + iw - ww2, yc), _wallet_line, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL, Color(UiKit.INK, a4))
			for i in _can.size():
				var ly: float = yc + 15.0 + 14.0 * float(i)
				if _can_ok:
					var pulse: float = 0.75 + 0.25 * sin(_t * 5.0)
					draw_circle(Vector2(x0 + 6, ly - 4), 3.0, Color(UiKit.JEOK, a4 * pulse))
				else:
					draw_circle(Vector2(x0 + 6, ly - 4), 3.0, Color(UiKit.HANJI_4, a4), false, 1.0)
				draw_string(_f_body, Vector2(x0 + 14, ly), _can[i], HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY, Color(ink, a4))
		if _goal != "":
			var yg: float = py + _y_goal + 4.0
			UiKit.draw_diamond(self, Vector2(x0 + 5, yg - 4), 4.0, Color(UiKit.JEOK, a4))
			draw_string(_f_bold, Vector2(x0 + 14, yg), _goal, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY, Color(ink, a4))
	# 3막: 한지 카드(해금·사연)
	for i in _cards.size():
		_draw_card(_cards[i], pr, i)
	# 버튼: 나타나기 전엔 아무것도 그리지 않는다(draw_meok_panel 은 틀을 늘 진하게 그려 글 없는 빈 상자가 먼저 보였다)
	var a3: float = clampf((_t - T_BTN) / 0.3, 0.0, 1.0)
	if a3 > 0.0:
		for i in 2:
			var r2: Rect2 = _btn_rect(i)
			var foc: bool = i == _focus
			if i == 0 and _primary:
				draw_rect(r2.grow(1.0), Color(UiKit.MEOK, a3))
				draw_rect(r2, Color(UiKit.JEOK if foc else UiKit.JEOK_DK, 0.95 * a3))
				if foc:
					UiKit.draw_corners(self, r2.grow(3.0), Color(UiKit.HWANG, a3))
				# 주색 점 배지(살 수 있는 것이 있다)
				var pulse2: float = 0.6 + 0.4 * sin(_t * 6.0)
				draw_circle(r2.position + Vector2(r2.size.x - 4, 3), 3.5, Color(UiKit.HWANG_HI, a3 * pulse2))
			elif a3 >= 1.0:
				UiKit.draw_meok_panel(self, r2, 0.95, foc, UiKit.HWANG if foc else UiKit.HANJI_5)
			else:
				draw_rect(r2, Color(UiKit.MEOK_2, 0.95 * a3))
				draw_rect(r2, Color(UiKit.HWANG if foc else UiKit.HANJI_5, a3), false, 1.0)
			var tc: Color = UiKit.HANJI_UI if (i == 0 and _primary) else (UiKit.HWANG_HI if foc else UiKit.HANJI)
			UiKit.text(self, _f_bold, UiKit.SZ_BODY, Vector2(r2.get_center().x, r2.position.y + 15), _btn_labels[i], Color(tc, a3), 1)
	if _t < _t_end and _t > T_BTN + 0.4:
		UiKit.text(self, _f_small, UiKit.SZ_SMALL, Vector2(w - 8, h - 6), TouchUi.pick("Enter 건너뛰기", "탭하면 건너뛰기"), Color(UiKit.HANJI_3, 0.8), 2, false)


## 흑룡을 풀어 보낸 판(재설계 M4 반복 2 C — 결말의 보상감): 화면 위 가장자리부터 새벽빛이 4px 띠로 옅게 번지고,
## 제목 뒤로 넓고 흐린 한지빛 원. 1.2초에 걸쳐 밝아진다. 코드 그림(외부 그림 없음).
func _draw_dawn(w: float, cx: float) -> void:
	var k: float = UiKit.ease_out_cubic(clampf(_t / 1.2, 0.0, 1.0))
	if k <= 0.0:
		return
	for i in 16:
		var f: float = float(i) / 16.0
		var col: Color = UiKit.HWANG.lerp(UiKit.JEOK_DK, f)
		col.a = 0.16 * (1.0 - f) * (1.0 - f) * k
		draw_rect(Rect2(0, float(i) * 4.0, w, 4.0), col)
	draw_rect(Rect2(0, 0, w, 1), Color(UiKit.HWANG_HI, 0.45 * k))
	draw_set_transform(Vector2(cx, 30.0), 0.0, Vector2(2.6, 1.0))
	for j in 3:
		draw_circle(Vector2.ZERO, 46.0 - float(j) * 12.0, Color(UiKit.HANJI_UI, 0.035 * k))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 하늘로 오르는 작은 흰 용(boss_heukryong.cine.banner_sub_ko '흰 용이 되어 하늘로 돌아갔다'를 정산 화면에서 한 번 더):
## 제목 오른쪽 위로 꼬리(왼쪽 아래) → 머리(오른쪽 위)가 S자로 오른다. 흐린 한지빛 후광 → 먹 외곽 → 흰 몸(머리 쪽이 굵다) →
## 배 금빛 줄 → 등 금 갈기(셋에 하나) → 발 둘(금 발톱) → 흰 용 머리(HudTL, 결과 막대 끝 표지와 같은 얼굴) + 금 수염 둘 → 오르는 금 티끌.
## 0.3초부터 0.5초에 걸쳐 나타나고 1.8초 동안 16px 떠오른다. 코드 그림(외부 그림 없음), 결과 화면에서만 그린다.
const WD_N: int = 34
func _draw_white_dragon(cx: float) -> void:
	var a: float = clampf((_t - 0.3) / 0.5, 0.0, 1.0)
	if a <= 0.0 or _tl == null:
		return
	var k: float = UiKit.ease_out_cubic(clampf((_t - 0.3) / 1.8, 0.0, 1.0))
	var base: Vector2 = Vector2(cx + 96.0, 68.0 - 16.0 * k + roundf(sin(_t * 1.1) * 1.0))
	var span: Vector2 = Vector2(84.0, -36.0)
	var nrm: Vector2 = Vector2(span.y, -span.x).normalized()      # 몸의 '위'(등) 쪽
	var pts: PackedVector2Array = PackedVector2Array()
	var rad: PackedFloat32Array = PackedFloat32Array()
	for i in WD_N:
		var s: float = float(i) / float(WD_N - 1)          # 0 = 꼬리, 1 = 머리
		var wave: float = sin(s * TAU * 1.1 - _t * 2.0) * 6.0 * (1.0 - 0.55 * s)
		pts.append(base + span * s + nrm * wave)
		# 꼬리 1px → 몸 가운데 3.5px → 목 2.5px(머리 그림과 이어지게)
		rad.append(1.0 + 2.5 * sin(clampf(s * 1.15, 0.0, 1.0) * PI * 0.5) - (1.0 if s > 0.9 else 0.0))
	# 금 티끌(용 아래에서 위로 — 5개, 3초 주기)
	for m in 5:
		var ph: float = fposmod(_t * 0.33 + float(m) * 0.2, 1.0)
		var mp: Vector2 = base + Vector2(8.0 + float(m) * 16.0, 8.0 - ph * 50.0)
		draw_rect(Rect2(mp.round(), Vector2.ONE), Color(UiKit.HWANG_HI, a * (1.0 - ph) * 0.9))
	# 후광(흐린 한지빛, 몸 둘레 4px)
	for i in range(0, WD_N, 2):
		draw_circle(pts[i].round(), rad[i] + 4.0, Color(UiKit.HANJI_UI, 0.05 * a))
	# 발 둘(몸 0.35 · 0.62, 배 쪽으로 — 먹 외곽 흰 다리 + 금 발톱)
	for fi: int in [int(WD_N * 0.35), int(WD_N * 0.62)]:
		var fp: Vector2 = (pts[fi] - nrm * (rad[fi] + 2.0)).round()
		draw_rect(Rect2(fp - Vector2(2, 1), Vector2(4, 4)), Color(UiKit.MEOK, a))
		draw_rect(Rect2(fp - Vector2(1, 0), Vector2(2, 2)), Color(UiKit.BAEK, a))
		draw_rect(Rect2(fp + Vector2(-1, 2), Vector2(3, 1)), Color(UiKit.HWANG, a))
	# 먹 외곽 → 흰 몸 → 배 금빛 줄
	for pass_i in 2:
		for i in WD_N - 1:
			var r: float = rad[i] + (1.0 if pass_i == 0 else 0.0)
			var bc: Color = Color(UiKit.MEOK, a) if pass_i == 0 else Color(UiKit.BAEK, a)
			draw_circle(pts[i].round(), r, bc)
			# 마디 사이를 이어 그린다(가는 꼬리가 점선처럼 끊기지 않게)
			draw_line(pts[i].round(), pts[i + 1].round(), bc, maxf(1.0, r * 2.0 - 1.0))
	for i in range(4, WD_N - 3, 2):
		draw_rect(Rect2((pts[i] - nrm * maxf(0.0, rad[i] - 1.0)).round(), Vector2.ONE), Color(UiKit.HWANG_HI, 0.8 * a))
	# 등 금 갈기(셋에 하나, 머리 쪽이 길다)
	for i in range(5, WD_N - 2, 3):
		var mb: Vector2 = pts[i] + nrm * rad[i]
		var ml: float = 1.0 + roundf(2.0 * float(i) / float(WD_N))
		draw_line(mb.round(), (mb + nrm * ml - span.normalized() * 1.0).round(), Color(UiKit.HWANG, a), 1.0)
	if a >= 0.6:
		var hp: Vector2 = (pts[WD_N - 1] + Vector2(5.0, -2.0)).round()
		# 금 수염 둘(주둥이에서 뒤로 흐르며 물결)
		for wi in 2:
			var w0: Vector2 = hp + Vector2(6.0, 1.0 + float(wi) * 2.0)
			var w1: Vector2 = w0 + Vector2(-4.0, 3.0 + sin(_t * 3.0 + float(wi)) * 1.5)
			var w2: Vector2 = w1 + Vector2(-5.0, 1.0 + sin(_t * 3.0 + float(wi) + 1.2) * 2.0)
			draw_line(w0.round(), w1.round(), Color(UiKit.HWANG_HI, a), 1.0)
			draw_line(w1.round(), w2.round(), Color(UiKit.HWANG, a * 0.8), 1.0)
		_tl.draw_dragon_white(self, hp)


## 진행 막대(재설계 M4 반복 2 C): [0:00 ─ 사건 표지(hud_marks, HUD 진행 바와 같은 그림) ─ 보스 시각] 틈 [보스 싸움 구간] [끝 용 머리].
## 앞 구간은 시각만큼 차고(간 표지 또렷 · 못 간 표지 흐림), 보스 구간은 흑룡 체력을 깎은 만큼(처치 = 끝까지, 금).
## 처치하면 끝 용 머리가 흰 용(✓). 시간 초과·쓰러짐은 멈춘 자리에 먹 세로줄. 아랫줄: 강철이 ✓ · 흑룡 ✓ 는 그 표지 바로 아래.
func _draw_progress(x0: float, y: float, iw: float) -> void:
	var roll: float = UiKit.ease_out_cubic(clampf((_t - T_PANEL - 0.1) / 1.1, 0.0, 1.0))
	var bh: float = 6.0
	var body_w: float = iw - BAR_END_W - 2.0
	var w1: float = roundf(body_w * (1.0 - BOSS_SEG_K))
	var r1: Rect2 = Rect2(x0, y, w1, bh)
	var r2: Rect2 = Rect2(x0 + w1 + 3.0, y, body_w - w1 - 3.0, bh)
	var dc: Vector2 = Vector2(roundf(x0 + body_w + 2.0 + BAR_END_W * 0.5), roundf(y + bh * 0.5))
	# 채움: 앞 구간 → 보스 구간을 이어서 한 번에 굴린다(cur 0..2)
	var k1: float = clampf(_time_s / maxf(_boss_t, 1.0), 0.0, 1.0)
	var tot: float = k1 + (_boss_k if _time_s >= _boss_t - 0.5 or _boss_done else 0.0)
	var cur: float = tot * roll
	for seg in 2:
		var rr: Rect2 = r1 if seg == 0 else r2
		draw_rect(rr.grow(1.0), UiKit.MEOK)
		draw_rect(rr, UiKit.MEOK_3)
		var kk: float = clampf(cur - float(seg), 0.0, 1.0)
		if kk > 0.0:
			var fw: float = roundf(rr.size.x * kk)
			var fc: Color = UiKit.HWANG if (seg == 1 and _boss_done) else UiKit.HANJI_2
			draw_rect(Rect2(rr.position, Vector2(fw, bh)), fc)
			draw_rect(Rect2(rr.position, Vector2(fw, 1.0)), UiKit.HANJI_UI)
	# 1분 눈금(앞 구간)
	var fx1: float = x0 + w1 * minf(cur, 1.0)
	for m in range(1, int(_boss_t / 60.0)):
		var mx: float = roundf(x0 + w1 * float(m) * 60.0 / _boss_t)
		draw_rect(Rect2(mx, y + bh - 2.0, 1.0, 2.0), UiKit.HANJI_5 if mx < fx1 else UiKit.MEOK_5)
	# 최고 기록 금 눈금(앞 구간 안일 때만 — 보스 구간은 시각이 아니라 체력)
	if _best_s > 0.0 and _best_s < _boss_t:
		var bx: float = roundf(x0 + w1 * _best_s / _boss_t)
		draw_rect(Rect2(bx, y - 4.0, 1.0, bh + 8.0), UiKit.HWANG_DK)
	# 사건 표지(간 것 또렷 · 못 간 것 흐림 — 채움이 지나가며 켜진다)
	if _tl != null:
		_tl.draw_marks(self, r1, _boss_t * minf(cur, 1.0), 0.62)
	# 끝 용 머리: 처치 = 흰 용 + 금 테, 싸우다 멈춤 = 자홍 그대로, 못 감 = 흐림
	var end_done: bool = _boss_done and cur >= 1.999
	if end_done:
		draw_rect(Rect2(dc.x - 9.0, dc.y - 9.0, 18.0, 18.0), Color(UiKit.HWANG, 0.35))
		draw_rect(Rect2(dc.x - 9.0, dc.y - 9.0, 18.0, 18.0), UiKit.HWANG, false, 1.0)
		if _tl != null:
			_tl.draw_dragon_white(self, dc)
	elif _tl != null:
		_tl.draw_icon(self, HudTL.K_DRAGON, dc, 0.0 if _time_s >= _boss_t else 0.62, false)
	else:
		UiKit.draw_diamond(self, dc, 4.0, UiKit.JEOK)
	# 지금 자리(멈춘 곳): 먹 세로줄 — 끝까지 간 처치 판은 없음(흰 용이 대신)
	if not end_done:
		var nxp: float = (x0 + w1 * cur) if cur <= 1.0 else (r2.position.x + r2.size.x * (cur - 1.0))
		nxp = roundf(nxp)
		draw_rect(Rect2(nxp - 1.0, y - 2.0, 2.0, bh + 4.0), UiKit.INK)
	# 시각(막대 위 오른쪽, 결말 줄과 같은 높이)
	var tt: String = K.fmt_time(_time_s)
	var ttw: float = _f_bold.get_string_size(tt, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY).x
	draw_string(_f_bold, Vector2(x0 + iw - ttw, y - 8.0), tt, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY, UiKit.INK)
	# 다음 목표 표지: 금 테로 깜박(검토 11-26 — 다음 목표가 막대 어디인지 보이게)
	if _next_tick_s > 0.0 and fposmod(_t, 0.8) < 0.55:
		if _next_tick_s >= _end_t - 0.5:
			draw_rect(Rect2(dc.x - 10.0, dc.y - 10.0, 20.0, 20.0), UiKit.HWANG, false, 1.0)
		elif _next_tick_s < _boss_t:
			var gx: float = roundf(x0 + w1 * _next_tick_s / _boss_t)
			draw_rect(Rect2(gx - 8.0, dc.y - 8.0, 16.0, 16.0), UiKit.HWANG, false, 1.0)
	# 아랫줄 이름표: 그 표지 바로 아래(끝 용 머리 이름은 오른쪽 끝에 붙여)
	var ly: float = y + bh + 14.0
	var used_r: Array[Vector2] = []
	for mk: Dictionary in _marks:
		var lab: String = String(mk["label"])
		var lw: float = _f_small.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL).x
		var full: float = lw + 13.0
		var tx: float = dc.x if float(mk["t"]) < 0.0 else x0 + w1 * float(mk["t"]) / _boss_t
		var lx: float = roundf(clampf(tx - full * 0.5, x0, x0 + iw - full))
		draw_string(_f_small, Vector2(lx, ly), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL, UiKit.INK)
		_mark(Vector2(lx + lw + 7, ly - 4), bool(mk["done"]))
		used_r.append(Vector2(lx, lx + full))
	# 최고 기록: 끝 이름표 왼쪽 빈자리(안 되면 생략 — 막대 위 금 눈금은 남는다)
	var bs: String = "최고 %s" % K.fmt_time(_best_s)
	if _new_best:
		bs += "  새 기록!"
	var bw: float = _f_small.get_string_size(bs, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL).x
	var bx2: float = (used_r[used_r.size() - 1].x - 10.0 - bw) if not used_r.is_empty() else (x0 + iw - bw)
	if bx2 >= x0 and _free(used_r, bx2, bx2 + bw):
		draw_string(_f_small, Vector2(bx2, ly), bs, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL, UiKit.JEOK_DK if _new_best else UiKit.HWANG_DK)


func _free(used: Array[Vector2], a: float, b: float) -> bool:
	for u: Vector2 in used:
		if a < u.y + 4.0 and b > u.x - 4.0:
			return false
	return true


## 코드 그림 ✓(주) / ✗(흐린 먹) — 글꼴에 기대지 않는다.
func _mark(c: Vector2, done: bool) -> void:
	if done:
		draw_line(c + Vector2(-4, 0), c + Vector2(-1, 3), UiKit.JEOK_DK, 2.0)
		draw_line(c + Vector2(-1, 3), c + Vector2(4, -4), UiKit.JEOK_DK, 2.0)
	else:
		draw_arc(c, 3.5, 0.0, TAU, 16, UiKit.HANJI_5, 1.0)       # 아직 = 빈 원(✗ 는 한지 위에서 거의 안 보였다)


## 환산 표(재설계 M4 반복 2 C): 한 열, 줄마다 같은 칸 — [표지] 이름 · 넋 수(오른쪽 맞춤 _tc1) → 공덕/엽전 · +수(큰 글, 오른쪽 맞춤 _tc2).
## 7자리(9,999,999)까지 장부 안. 줄마다 왼쪽 수가 먼저 차오르고, 화살표가 그어진 뒤 오른쪽 수가 굴러 착지(1px 튀고 금빛 밑줄). 0이면 '—'.
## 배율 줄은 표 첫 줄 오른쪽 빈칸(마지막 줄 착지 뒤).
func _draw_conversion(r: Rect2) -> void:
	if _t < T_CONV - 0.1:
		return
	var a: float = clampf((_t - (T_CONV - 0.1)) / 0.2, 0.0, 1.0)
	if _err_line != "":
		draw_string(_f_body, Vector2(r.position.x, r.position.y), _err_line, HORIZONTAL_ALIGNMENT_LEFT, r.size.x, UiKit.SZ_BODY, Color(UiKit.JEOK_DK, a))
		return
	for i in _conv.size():
		var c: Dictionary = _conv[i]
		var t0: float = float(c["t0"])
		if _t < t0:
			continue
		var p: Vector2 = Vector2(r.position.x, r.position.y + float(c["row"]) * CONV_LH)
		var ar: float = clampf((_t - t0) / 0.15, 0.0, 1.0)
		var gold: bool = bool(c["gold"])
		var ink: Color = Color(UiKit.INK, ar)
		var fn: int = int(c["from_n"])
		var tn: int = int(c["to_n"])
		var zero: bool = fn <= 0 and tn <= 0
		# 표지: 넋 = 흰 ○, 엽전 = 금빛 엽전(네모 구멍)
		var mx: float = p.x + 4.0
		if gold:
			draw_circle(Vector2(mx, p.y - 4.0), 3.5, Color(UiKit.HWANG_DK, ar))
			draw_rect(Rect2(mx - 1.0, p.y - 5.0, 2, 2), Color(UiKit.HANJI_2, ar))
		else:
			UiKit.draw_kind_mark(self, Vector2(mx, p.y - 4.0), 3.0, true)
		draw_string(_f_body, Vector2(p.x + 11.0, p.y), String(c["from"]), HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY, ink)
		if fn >= 0 and not zero:
			var kf: float = UiKit.ease_out_cubic(clampf((_t - t0) / ROW_FROM, 0.0, 1.0))
			var fs: String = _comma(int(roundf(float(fn) * kf)))
			var fw: float = _f_bold.get_string_size(fs, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY).x
			draw_string(_f_bold, Vector2(p.x + _tc1 - fw, p.y), fs, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY, ink)
		# 화살표(먹 붓선이 오른쪽으로 그어짐)
		var t1: float = t0 + 0.15
		var ka: float = clampf((_t - t1) / 0.18, 0.0, 1.0)
		if ka <= 0.0:
			continue
		var x: float = p.x + _tc1 + 5.0
		var aw: float = 12.0
		draw_rect(Rect2(x, p.y - 4.0, roundf(aw * ka), 1), UiKit.HANJI_5)
		if ka >= 1.0:
			draw_rect(Rect2(x + aw - 2.0, p.y - 6.0, 1, 1), UiKit.HANJI_5)
			draw_rect(Rect2(x + aw - 2.0, p.y - 2.0, 1, 1), UiKit.HANJI_5)
			draw_rect(Rect2(x + aw - 1.0, p.y - 5.0, 1, 3), UiKit.HANJI_5)
		x = p.x + _tc1 + 21.0
		var to_s: String = String(c["to"])
		var to_col: Color = UiKit.HWANG_DK if gold else UiKit.JEOK_DK
		draw_string(_f_body, Vector2(x, p.y), to_s, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY, Color(to_col, ka))
		var xr: float = p.x + _tc2
		if zero:
			var dw: float = _f_bold.get_string_size("—", HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY).x
			draw_string(_f_bold, Vector2(xr - dw, p.y), "—", HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY, Color(UiKit.HANJI_5, ka))
			continue
		var kt: float = UiKit.ease_out_cubic(clampf((_t - t1) / ROW_TO, 0.0, 1.0))
		var ts: String = "+" + _comma(int(roundf(float(tn) * kt)))
		var tw: float = _f_bold.get_string_size(ts, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY).x
		# 착지: 0.12초 동안 1px 튀고 밝게
		var since: float = _t - (t1 + ROW_TO)
		var bump: float = -1.0 if since >= 0.0 and since < 0.08 else 0.0
		var land: Color = UiKit.HWANG if (since >= 0.0 and since < 0.12) else to_col
		# 큰 글(18px)은 14px 줄보다 커서 밑줄·다음 줄과 겹쳤다(M5 반복 2 리뷰 수정, 심사 12) → 굵은 본문 크기. 밑줄은 착지 순간만 긋고 걷힌다.
		draw_string(_f_bold, Vector2(xr - tw, p.y + bump), ts, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_BODY, land)
		if since >= 0.0 and since < 0.6:
			var sweep: float = clampf(since / 0.15, 0.0, 1.0)
			draw_rect(Rect2(xr - tw, p.y + 2.0, roundf(tw * sweep), 1), Color(UiKit.HWANG_DK, 0.8 * clampf((0.6 - since) / 0.3, 0.0, 1.0)))
	# 배율(마지막 줄 착지 뒤) — 표 첫 줄 오른쪽 빈칸
	if _conv.is_empty() or _mult_line == "":
		return
	var tl: float = float(_conv[_conv.size() - 1]["t0"]) + 0.15 + ROW_TO
	var am: float = clampf((_t - tl) / 0.25, 0.0, 1.0)
	if am <= 0.0:
		return
	var mw: float = _f_small.get_string_size(_mult_line, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL).x
	draw_string(_f_small, Vector2(r.end.x - mw, r.position.y), _mult_line, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL, Color(UiKit.HWANG_DK, am))


## 한지 카드: 장부 양옆 여백에 매단 쪽지. 위에서 내려와(뒤로 살짝 넘침) 자리 잡고, 0.18초 뒤 붉은 낙관이 찍힌다.
func _draw_card(c: Dictionary, pr: Rect2, i: int) -> void:
	var t0: float = float(c["t0"])
	if _t < t0:
		return
	var k: float = clampf((_t - t0) / 0.28, 0.0, 1.0)
	var side: int = int(c["side"])
	var slot: int = int(c["slot"])
	var gx: float = pr.end.x + 8.0 if side > 0 else pr.position.x - 8.0 - CARD_W
	gx = clampf(gx, 2.0, size.x - CARD_W - 2.0)
	var gy: float = pr.position.y + 4.0 + float(slot) * (CARD_H + 18.0)
	var drop: float = roundf((1.0 - UiKit.ease_out_back(k)) * -16.0)
	var sway: float = roundf(sin(_t * 1.3 + float(i) * 1.7) * 0.6)    # 매단 쪽지의 아주 작은 흔들림(1px)
	var cr: Rect2 = Rect2(Vector2(gx + sway, gy + drop), Vector2(CARD_W, CARD_H))
	var a: float = clampf(k * 1.6, 0.0, 1.0)
	# 매단 끈 + 매듭
	var sx: float = roundf(cr.get_center().x)
	draw_rect(Rect2(sx, gy - 10.0, 1, cr.position.y - (gy - 10.0)), Color(UiKit.HANJI_5, 0.8 * a))
	draw_rect(Rect2(sx - 1.0, gy - 11.0, 3, 2), Color(UiKit.JEOK_DK, a))
	# 그림자 + 한지
	draw_rect(Rect2(cr.position + Vector2(2, 3), cr.size), Color(UiKit.MEOK_1, 0.7 * a))
	if a < 1.0:
		draw_rect(cr, Color(UiKit.HANJI, a))
	else:
		UiKit.draw_hanji_panel(self, cr, _paper)
	var ink: Color = Color(UiKit.INK, a)
	var kind: String = String(c["kind"])
	# 종류 띠: 사연 = 흰 넋(한지 밝음), 처치 = 적, 해금(인연·시설·의뢰) = 금
	var band: Color = UiKit.HANJI_UI if kind == "sayeon" else (UiKit.JEOK_DK if kind == "byeoksa" else UiKit.HWANG_DK)
	draw_rect(Rect2(cr.position.x + 2.0, cr.position.y + 2.0, 2.0, cr.size.y - 4.0), Color(band, a))
	draw_string(_f_bold, cr.position + Vector2(24, 15), String(c["title"]), HORIZONTAL_ALIGNMENT_LEFT, CARD_W - 28.0, UiKit.SZ_BODY, ink)
	draw_rect(Rect2(cr.position.x + 6.0, cr.position.y + 21.0, CARD_W - 12.0, 1), Color(UiKit.HANJI_4, a))
	var yy: float = cr.position.y + 32.0
	for ln: String in (c["body"] as PackedStringArray):
		draw_string(_f_small, Vector2(cr.position.x + 7.0, yy), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL, ink)
		yy += 11.0
	var rw: String = String(c["reward"])
	if rw != "":
		var rwd: float = _f_small.get_string_size(rw, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL).x
		draw_string(_f_small, Vector2(cr.end.x - 6.0 - rwd, cr.end.y - 4.0), rw, HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL, Color(UiKit.HWANG_DK, a))
	# 낙관: 0.18초 뒤 크게 찍혔다가(2px 큼) 제자리 — 먹 번짐 점 몇 개
	var ks: float = _t - t0 - 0.18
	if ks >= 0.0:
		var grow: float = 2.0 if ks < 0.06 else (1.0 if ks < 0.12 else 0.0)
		var sp: Vector2 = cr.position + Vector2(6, 5) - Vector2(grow, grow)
		UiKit.draw_seal(self, sp, 14.0 + grow * 2.0, String(c["seal"]), _f_small, UiKit.SZ_SMALL)
		if ks < 0.3:
			var ka: float = 1.0 - ks / 0.3
			for d: Vector2 in [Vector2(-3, 2), Vector2(17, -1), Vector2(15, 16), Vector2(-1, 15)]:
				draw_rect(Rect2(cr.position + Vector2(6, 5) + d, Vector2.ONE), Color(UiKit.JEOK, ka))


func _new_seal(p: Vector2) -> void:
	draw_rect(Rect2(p, Vector2(13, 13)), UiKit.JEOK)
	draw_rect(Rect2(p + Vector2(1, 1), Vector2(11, 11)), UiKit.HANJI_UI, false, 1.0)
	draw_string(_f_small, p + Vector2(2, 11), "새", HORIZONTAL_ALIGNMENT_LEFT, -1, UiKit.SZ_SMALL, UiKit.HANJI_UI)


static func _comma(n: int) -> String:
	var s: String = str(absi(n))
	var out: String = ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + out
