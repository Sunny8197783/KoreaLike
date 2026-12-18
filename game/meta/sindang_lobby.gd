extends Control
## 신당 로비(한 화면 신당 + 시설 메뉴, meta_economy.sindang_v1). 소유: meta.
## 왼쪽 한지 표찰 메뉴 → 오른쪽 패널(출발·신령의 시험·신당 강화·무기 상점·무당·특별 의뢰·도감). 쉬운 말: design/19 §2.5.
## '목표'는 '출발'의 '다음 목표' 칸을 눌러 연다(재설계 M6: 메뉴 여덟 칸이 꽉 차 '신령의 시험'에 자리를 내주었다 — 두 칸의 글이 같았다).
## 메타 루프(design/19 §7): 들어오면 이야기 비트(B01·B02, 화자 서리·명부 서기) → 살 수 있는 칸에 포커스·주색 점 배지 →
## '출발' 패널 맨 위 '다음 목표'. 한글 글자는 10px 이상(대사 12px, 화자 Bold 10).
## 강화·무기·새 무당은 0.6초 길게 눌러 확정(09 §5.3 CONFIRM). 결과는 Save 트랜잭션(원자 저장, 실패 시 롤백).
## 입력: 방향키/WASD/스틱·D패드, Enter/Space/A(길게 = 봉헌), Esc/Backspace/B(닫기), 마우스(호버·클릭·휠).
## UI 는 _draw 일괄(열 때·변경 때만 문자열을 만든다). 배경은 meta/sindang_backdrop.gd.

signal back_requested
signal start_requested(char_id: StringName)

const Backdrop: GDScript = preload("res://meta/sindang_backdrop.gd")
const Defs: GDScript = preload("res://deities/deity_defs.gd")

const HOLD_S: float = 0.6
const PANEL_W: float = 268.0
const PANEL_X: float = 364.0
const PANEL_Y: float = 36.0
const PANEL_H: float = 292.0
const MENU_X: float = 12.0
const MENU_Y: float = 62.0
const MENU_W: float = 122.0
const MENU_H: float = 26.0
const BARK_RECT: Rect2 = Rect2(140, 320, 360, 36)        # 패널 닫힘
const BARK_RECT_OPEN: Rect2 = Rect2(12, 320, 344, 36)    # 패널 열림(왼쪽)
const BARK_TEXT_W: float = 270.0

const C_MEOK: Color = Color("0e0b16")
const C_MEOK1: Color = Color("17131f")
const C_MEOK2: Color = Color("221c2e")
const C_MEOK3: Color = Color("2f2840")
const C_MEOK4: Color = Color("3f3654")
const C_HANJI: Color = Color("e9dcc0")
const C_HANJI_UI: Color = Color("f6eedc")
const C_HANJI2: Color = Color("d2c19c")
const C_HANJI3: Color = Color("b29d76")
const C_HANJI4: Color = Color("857154")
const C_HANJI5: Color = Color("5a4a37")
const C_JEOK: Color = Color("c8322d")
const C_JEOK_HI: Color = Color("e4604f")
const C_JEOK_DK: Color = Color("8c1f22")
const C_HWANG: Color = Color("e8b931")
const C_HWANG_HI: Color = Color("f5d66b")
const C_HWANG_DK: Color = Color("a97c1b")
const C_NOK: Color = Color("55b8aa")

# '신령의 시험' 여섯 칸(3 × 2) + 바닥 설명 카드
const TR_COLS: int = 3
const TR_W: float = 84.0
const TR_H: float = 79.0
const TR_GAP: float = 2.0
const TR_PIC_H: float = 43.0
const TR_CARD_H: float = 68.0
const TR_UNLOCK_S: float = 0.9            # 자물쇠가 풀리는 연출
const TR_HINT_KEY: String = "ui.hints_seen.lobby_trial"   # 첫 안내 한 번(설정 '길잡이 처음부터'가 다시 켠다)
## 신령 그림에서 얼굴이 오는 자리(가운데 x, 위 y) — 캔버스 크기가 신령마다 달라 칸 안에 얼굴을 맞춘다.
const TR_FACE: Dictionary = {
	"deity_sansin": Vector2i(64, 60), "deity_yongwang": Vector2i(64, 7), "deity_chilseong": Vector2i(48, 4),
	"deity_janggun": Vector2i(22, 3), "deity_barigongju": Vector2i(78, 32), "deity_jeseok_daegam": Vector2i(64, 28),
}

var backdrop: Node2D
var _ui: Control
var _pc: Control                       # 패널(클립)

var _f_body: Font
var _f_bold: Font
var _f_small: Font
var _f_tiny: Font
var _f_big: Font
var _f_brush: Font

var _menu: Array[Dictionary] = []
var _menu_i: int = 0
var _zone: int = 0                     # 0 메뉴, 1 패널
var _panel: String = ""
var _panel_k: float = 0.0              # 0 닫힘 .. 1 열림(슬라이드)
var _items: Array[Dictionary] = []
var _item_i: int = 0
var _scroll: float = 0.0
var _scroll_target: float = 0.0
var _content_h: float = 0.0
var _tl_icon: HudTimeline = null      # 도감 흑룡 칸 그림(진행 바 용 머리 표지, 처음 그릴 때 한 번)
var _header: String = ""
var _header_sub: PackedStringArray = PackedStringArray()
var _foot: PackedStringArray = PackedStringArray()

var _hold_on: bool = false
var _hold_t: float = 0.0
var _hold_item: int = -1
var _nudge: float = 0.0                # 거절 흔들림
var _nudge_i: int = -1
var _pulse: float = 0.0                # 성공 번쩍임(항목)
var _pulse_i: int = -1

var _toasts: Array[String] = []
var _toast: PackedStringArray = PackedStringArray()
var _toast_t: float = 0.0
var _bark_full: String = ""
var _bark_shown: String = ""
var _bark_n: float = 0.0
var _bark_speaker: String = "명부 서기"
var _bark_queue: Array[Array] = []     # [[speaker, text], …] 이야기 비트·긴 대사 쪽(2줄씩)
var _bark_hold: float = 0.0            # 다 찍힌 뒤 다음 쪽까지 남은 시간
var _beat_id: String = ""              # 재생 중인 비트(끝나면 Save.mark_beat_done)
var _flash_item: String = ""           # 금 모서리 깜박일 항목 id(신당 강화 칸 안내)
var _flash_t: float = 0.0
var _aff_dj: int = 0                   # 살 수 있는 신당 강화 칸 수(배지)
var _aff_wp: int = 0                   # 살 수 있는 무기 수
var _aff_ch: int = 0                   # 열 수 있는 무당 수
var _aff_tr: int = 0                   # 지금 시험 문을 열 수 있으면 1
var _menu_flash: String = ""           # 금 모서리로 깜박일 메뉴 id(새로 열린 '신령의 시험' 첫 안내)
var _menu_flash_t: float = 0.0
var _menu_flash_cue: String = ""       # 이 대사 쪽이 화면에 오르면 깜박이기 시작한다(앞 대사를 읽는 동안 다 지나가지 않게)
var _unlock_id: String = ""            # 자물쇠가 풀리는 중인 신령 칸
var _unlock_t: float = 0.0
var _slam_text: String = ""            # 화면 가운데 붓 글씨(내림굿 등)
var _slam_t: float = 0.0
var _screen_flash: float = 0.0

var _disp_g: float = 0.0
var _disp_b: float = 0.0
var _txt_g: String = "0"
var _txt_b: String = "0"
var _wallet_bump: float = 0.0
var _count_delay: float = 0.0          # 정산 굴림 시작 전 대기(로비 첫 진입)
var _count_rate: float = 8.0           # 지갑 굴림 속도(정산 굴림 중엔 느리게)
var _t: float = 0.0
var _starting: bool = false
var _start_t: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	Game.state = Game.State.LOBBY
	UiKit.setup_fonts()
	_f_body = UiKit.body()
	_f_bold = UiKit.bold()
	_f_small = UiKit.small()
	_f_tiny = UiKit.tiny()
	_f_big = UiKit.big()
	_f_brush = UiKit.brush()
	var bg: ColorRect = ColorRect.new()
	bg.color = C_MEOK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	backdrop = Backdrop.new()
	backdrop.name = "Backdrop"
	add_child(backdrop)
	_ui = Control.new()
	_ui.name = "UiLayer"
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.draw.connect(_draw_ui)
	add_child(_ui)
	_pc = Control.new()
	_pc.name = "Panel"
	_pc.clip_contents = true
	_pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pc.position = Vector2(640.0, PANEL_Y)
	_pc.size = Vector2(PANEL_W, PANEL_H)
	_pc.draw.connect(_draw_panel)
	add_child(_pc)
	Save.profile_changed.connect(_on_profile_changed)
	_disp_g = float(Save.wallet(MetaRules.CUR_G))
	_disp_b = float(Save.wallet(MetaRules.CUR_B))
	# 굿을 치르고 처음 들어왔으면: 이번 굿에서 번 만큼 뺀 값에서 굴려 올린다(정산이 눈에 보이게).
	var sv: Dictionary = Save.settlement_view()
	if not sv.is_empty() and not bool(Save.last_settlement.get("lobby_shown", false)):
		Save.last_settlement["lobby_shown"] = true
		var gg: int = int(sv["gain_G"])
		var gb: int = int(sv["gain_B"])
		if gg > 0 or gb > 0:
			_disp_g = maxf(0.0, _disp_g - float(gg))
			_disp_b = maxf(0.0, _disp_b - float(gb))
			_count_delay = 0.7
			_count_rate = 2.2
			_toasts.append("이번 굿 — 공덕 +%s · 엽전 +%s" % [_fmt(gg), _fmt(gb)])
	_txt_g = _fmt(int(_disp_g))
	_txt_b = _fmt(int(_disp_b))
	_refresh_backdrop()
	backdrop.call("set_character", Save.selected_char(), false)
	_build_menu()
	# 정산 화면이 한지 카드로 이미 보여 준 기록성 알림(사연 조각·벽사록)은 다시 띄우지 않는다. 해금·시설 안내는 남긴다.
	# 카드는 최대 4장이라 잘린 종류도 있다(첫 판의 '신령의 시험' 열림 카드 등) — 정말 카드로 나온 종류만 건너뛴다.
	var shown: bool = bool(Save.last_settlement.get("result_cards_shown", false))
	var kinds: Dictionary = {}
	var cv: Variant = Save.last_settlement.get("cards", [])
	if cv is Array:
		for c: Variant in (cv as Array):
			if c is Dictionary:
				kinds[String((c as Dictionary).get("kind", ""))] = true
	for n: String in Save.pending_notices:
		if shown and ((n.begins_with("사연") and kinds.has("sayeon")) or (n.begins_with("처치 기록") and kinds.has("byeoksa"))):
			continue
		_toasts.append(n)
	Save.pending_notices.clear()
	if not Save.last_error.is_empty():
		_toasts.append(Save.last_error)
	_focus_affordable()       # _greet 가 첫 안내 표시를 적기 전에 본다
	_greet()
	Audio.play_music(&"jd_gutgeori_mix")
	if not Save.flag("lobby_seen"):
		Save.set_flag("lobby_seen", true)
	print("[meta] lobby enter beat=%s upgrades=%d weapons=%d chars=%d trials=%d menu=%s panel=%s goal=%s" % [
		_beat_id, _aff_dj, _aff_wp, _aff_ch, _aff_tr, String(_menu[_menu_i]["id"]), _panel, Save.next_goal_line()])


## 안내가 앞세울 '살 수 있는 것' 하나. 시험을 치러 봤는데 아직 문을 하나도 안 열었고 지금 열 수 있으면 시험 문,
## 아니면 살 수 있는 것 중 첫째(신당 강화 → 무기 → 무당 → 시험 문).
func _lead_affordable() -> Dictionary:
	var aff: Array[Dictionary] = Save.affordable()
	if aff.is_empty():
		return {}
	var last: Dictionary = aff[aff.size() - 1]
	if String(last["kind"]) == "trial" and MetaRules.trials_opened_n(Save.profile) == 0 and _met_trial():
		return last
	return aff[0]


## 신령의 시험을 한 번이라도 치렀는가(방금 판에서 이기거나 졌거나, 이긴 기록이 있거나).
func _met_trial() -> bool:
	var t: Variant = Save.last_settlement.get("trial", {})
	return (t is Dictionary and not (t as Dictionary).is_empty()) or MetaRules.trial_ever_won(Save.profile)


## 살 수 있는 칸이 있으면 그 메뉴에 포커스. 첫 굿 뒤 첫 방문이면 '신당 강화'를 열고 그 칸을 1초 금 모서리로 깜박인다.
func _focus_affordable() -> void:
	var first: Dictionary = _lead_affordable()
	if first.is_empty():
		return
	var mid: String = {"danjang": "danjang", "weapon": "weapons", "char": "char", "trial": "trials"}.get(String(first["kind"]), "")
	for i in _menu.size():
		if String(_menu[i]["id"]) == mid:
			_menu_i = i
	var s: Dictionary = Save.last_settlement
	var fresh: bool = not bool(Save.get_value(TR_HINT_KEY, false)) if mid == "trials" else not Save.flag("lobby_upgrade_hint")
	if fresh and not s.is_empty() and mid != "":
		if mid != "trials":
			Save.set_flag("lobby_upgrade_hint", true)      # 시험 쪽 첫 안내 표시는 _greet 가 적는다
		open_panel(mid)
		_flash_item = String(first["id"])
		_flash_t = 1.2


# ═══ 메뉴 ═════════════════════════════════════════════════════════════

func _build_menu() -> void:
	var runs: int = Save.runs_done()
	var u_need: int = int(MetaRules.num("sindang_v1.uiroe_open_after_runs", 3.0))
	_aff_dj = 0
	_aff_wp = 0
	_aff_ch = 0
	_aff_tr = 0
	for a: Dictionary in Save.affordable():
		match String(a["kind"]):
			"danjang": _aff_dj += 1
			"weapon": _aff_wp += 1
			"char": _aff_ch += 1
			"trial": _aff_tr += 1
	var tr_open: bool = Save.facility_open("trial_unlock_open_after_runs")
	_menu = [
		{"id": "depart", "label": "출발", "sub": "다음: " + Save.next_goal_tiny(), "on": true, "badge": ""},   # 강화를 사고 나오는 길에 다음 목표가 보이게
		{"id": "trials", "label": "신령의 시험", "sub": ("이번 판: " + MetaRules.trial_name(String(Save.trial_deity()))) if tr_open else "첫 굿 뒤 열림", "on": tr_open, "badge": "새 문" if _aff_tr > 0 else ""},
		{"id": "danjang", "label": "신당 강화", "sub": "다음 판을 더 강하게" if Save.facility_open("danjang_open_after_runs") else "첫 굿 뒤 열림", "on": Save.facility_open("danjang_open_after_runs"), "badge": ("강화 %d" % _aff_dj) if _aff_dj > 0 else ""},
		{"id": "weapons", "label": "무기 상점", "sub": "새 무기 사기" if Save.facility_open("weapon_offering_open_after_runs") else "첫 굿 뒤 열림", "on": Save.facility_open("weapon_offering_open_after_runs"), "badge": ("%d" % _aff_wp) if _aff_wp > 0 else ""},
		{"id": "char", "label": "무당", "sub": _char_menu_sub(), "on": true, "badge": "새" if _aff_ch > 0 else ""},
		{"id": "uiroe", "label": "특별 의뢰", "sub": _uiroe_menu_sub(runs, u_need), "on": true, "badge": ""},
		{"id": "singirok", "label": "도감", "sub": "만난 귀신·사연" if Save.facility_open("singirok_open_after_runs") else "첫 굿 뒤 열림", "on": Save.facility_open("singirok_open_after_runs"), "badge": ""},
		{"id": "title", "label": "타이틀로", "sub": "처음 화면", "on": true, "badge": ""},
	]
	if not MetaRules.stage_trial_on():       # 데이터에서 시험을 끈 판: 그 자리에 예전 '목표'
		_menu[1] = {"id": "goals", "label": "목표", "sub": Save.next_goal_tiny(), "on": true, "badge": ""}
	for m: Dictionary in _menu:
		m["fit"] = _fit(String(m["sub"]), _f_small, 10, MENU_W - 14.0)
	_menu_i = clampi(_menu_i, 0, _menu.size() - 1)
	_ui.queue_redraw()


## 폭에 맞게 자르고 말줄임(열 때만).
func _fit(s: String, f: Font, size: int, w: float) -> String:
	if f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= w:
		return s
	var t: String = s
	while t.length() > 1 and f.get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > w:
		t = t.left(t.length() - 1)
	return t + "…"


func _char_menu_sub() -> String:
	var ready: Variant = Save.get_value("unlocks.char_ready", [])
	if ready is Array and not (ready as Array).is_empty():
		return "새 무당을 열 수 있다!"
	return "지금: " + UiKit.char_name(String(Save.selected_char()))


func _uiroe_menu_sub(runs: int, need: int) -> String:
	var a: String = Save.uiroe_accepted()
	if a != "":
		return "받음: " + String(MetaRules.uiroe_def(a).get("sayeon_ko", a))
	if not Save.flag(Save.JINOGI_FLAG):
		return "어머니를 보내는 굿"
	if not Save.uiroe_open():
		return "굿 %d번 뒤 (%d/%d)" % [need, mini(runs, need), need]
	return "사연 %d장이 와 있다" % Save.uiroe_offers().size()


const SPEAKER_KO: Dictionary = {"npc_myeongbu_seogi": "명부 서기", "char_mansin": "서리", "npc_eunsil": "은실"}


## 들어올 때: 이야기 비트(B01·B02, 한 번씩) → 이어서 신당 안내 한 줄(살 수 있는 것·다음 목표).
func _greet() -> void:
	var beat: Dictionary = Save.next_lobby_beat({"first_hub_visit": true})
	if not beat.is_empty():
		_beat_id = String(beat.get("id", ""))
		for ln: Variant in beat.get("lines", []):
			if ln is Dictionary:
				var sp: String = String((ln as Dictionary).get("speaker", ""))
				_queue_bark(String((ln as Dictionary).get("ko", "")), String(SPEAKER_KO.get(sp, UiKit.char_name(sp))))
		Save.mark_beat_done(_beat_id)   # 한 번만(틀기 시작하면 끝난 것으로 적는다)
	# '신령의 시험' 첫 안내(한 번): 무엇을 하는 칸인지 말하고 메뉴를 금 모서리로 깜박인다
	var tr_hint: bool = MetaRules.stage_trial_on() and Save.facility_open("trial_unlock_open_after_runs") and not bool(Save.get_value(TR_HINT_KEY, false))
	if not tr_hint or String(_lead_affordable().get("kind", "")) != "trial":
		_queue_bark(_guide_line(), "명부 서기")             # 안내가 시험 문이면 아래 첫 안내와 같은 말이라 하나만
	if tr_hint:
		Save.set_value(TR_HINT_KEY, true)
		Save.save_profile()
		var hint: String = "판마다 %s에 신령이 시험하러 내려오오. 누가 올지는 '신령의 시험'에서 고르시오." % K.fmt_time(MetaRules.stage_trial_sec())
		_menu_flash = "trials"
		_menu_flash_cue = _bark_pages(hint)[0]
		_queue_bark(hint, "명부 서기")
		_queue_bark("다른 신령의 시험 문은 공덕으로 여오.", "명부 서기")
	_next_bark()


## 신당 안내 한 줄(명부 서기): 살 수 있는 것 > 의뢰 마침 > 다음까지 남은 것 > 다음 목표.
func _guide_line() -> String:
	var s: Dictionary = Save.last_settlement
	var a: Dictionary = _lead_affordable()
	if not a.is_empty():
		var nm: String = String(a["name"])
		match String(a["kind"]):
			"danjang": return "공덕이 모였소. '신당 강화'에서 %s%s 올리면 다음 판에 %s." % [nm, MetaRules.josa(nm, "을", "를"), String(a["effect"])]
			"weapon": return "'무기 상점'에서 %s%s 살 수 있소. 사 두면 굿판에서 고를 수 있소." % [nm, MetaRules.josa(nm, "을", "를")]
			"char": return "새 무당 %s%s 인연이 닿았소. '무당'에서 열어 보시오." % [nm, MetaRules.josa(nm, "과", "와")]
			"trial": return "공덕이 모였소. '신령의 시험'에서 새 시험 문을 열면 다른 신령이 내려와 다른 힘을 주오."
	if not s.is_empty() and bool(s.get("uiroe_done", false)):
		return "재가집에서 고맙다는 기별이 왔소. \"%s\"" % String(s.get("uiroe_thanks", ""))
	var np: Dictionary = Save.nearest_purchase()
	if not np.is_empty() and not s.is_empty():
		return "%s까지 %s %s 남았소. 한 판 더 다녀오시오." % ["새 시험 문을 열기" if String(np.get("kind", "")) == "trial" else String(np["name"]), String(np["cur_ko"]), _fmt(int(np["need"]))]
	return "다음 목표: %s. '출발'에서 굿판으로 가시오." % Save.next_goal_line()


## 긴 대사는 2줄씩 쪽으로 나눠 줄에 넣는다(대사 12px, 상자 2줄).
func _queue_bark(s: String, speaker: String) -> void:
	if s.strip_edges() == "":
		return
	for page: String in _bark_pages(s):
		_bark_queue.append([speaker, page])


## 대사 한 줄을 대사 칸 쪽(두 줄씩)으로 나눈다.
func _bark_pages(s: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var lines: PackedStringArray = UiKit.wrap(_f_body, 12, s, BARK_TEXT_W, 12)
	var i: int = 0
	while i < lines.size():
		var page: String = lines[i]
		if i + 1 < lines.size():
			page += "\n" + lines[i + 1]
		out.append(page)
		i += 2
	return out


func _next_bark() -> void:
	if _bark_queue.is_empty():
		return
	var e: Array = _bark_queue.pop_front()
	_set_bark(String(e[1]), String(e[0]))


## 행동 반응 대사: 줄을 끊고 바로(길면 쪽으로 나뉜다).
func _say(s: String, speaker: String = "명부 서기") -> void:
	_bark_queue.clear()
	_queue_bark(s, speaker)
	_next_bark()


func _set_bark(s: String, speaker: String = "명부 서기") -> void:
	if _menu_flash_cue != "" and s == _menu_flash_cue:
		_menu_flash_cue = ""
		_menu_flash_t = 6.0
	_bark_full = s
	_bark_speaker = speaker
	_bark_n = 0.0
	_bark_shown = ""
	_bark_hold = 1.8 + 0.05 * float(s.length())


# ═══ 패널 ═════════════════════════════════════════════════════════════

func open_panel(id: String) -> void:
	var fresh: bool = _panel != id
	if fresh:
		_scroll = 0.0
		_scroll_target = 0.0
		_item_i = 0
	_panel = id
	_zone = 1
	_build_panel()
	if id == "char":
		for i in _items.size():
			if String(_items[i].get("id", "")) == String(Save.selected_char()):
				_item_i = i
	elif fresh:
		# 살 수 있는 칸에 먼저 포커스(신당 강화·무기 상점·무당·시험 문). 시험은 살 수 없으면 이번 판 신령 칸.
		for i in _items.size():
			if bool(_items[i].get("afford_now", false)):
				_item_i = i
				break
			if bool(_items[i].get("today", false)) or String(_items[i].get("id", "")) == "start":
				_item_i = i
	Audio.play_sfx(&"sfx_ui_card_select", &"UI")
	_ensure_visible()


func close_panel() -> void:
	if _panel == "":
		return
	if _panel == "goals" and MetaRules.stage_trial_on():
		open_panel("depart")     # '출발'의 '다음 목표' 칸에서 들어온 자리 → 그 칸으로 되돌아간다
		return
	_panel = ""
	_zone = 0
	_hold_on = false
	Audio.play_sfx(&"sfx_ui_back", &"UI")


func _build_panel() -> void:
	_items.clear()
	_foot = PackedStringArray()
	_header_sub = PackedStringArray()
	match _panel:
		"depart": _build_depart()
		"char": _build_char()
		"danjang": _build_danjang()
		"uiroe": _build_uiroe()
		"singirok": _build_singirok()
		"weapons": _build_weapons()
		"goals": _build_goals()
		"trials": _build_trials()
	_content_h = 0.0
	for it: Dictionary in _items:
		var r: Rect2 = it["rect"]
		_content_h = maxf(_content_h, r.end.y + 6.0)
	if _panel == "singirok":
		_content_h += 70.0      # 바닥 사연 카드에 가리지 않게
	_item_i = clampi(_item_i, 0, maxi(0, _items.size() - 1))
	_pc.queue_redraw()


## 머리 설명 아래 첫 항목 y(설명 10px 한 줄 = 12px)
func _y0() -> float:
	return 44.0 + 12.0 * float(_header_sub.size())


func _wrap(s: String, w: float, f: Font = null, size: int = 10, lines: int = 4) -> PackedStringArray:
	return UiKit.wrap(f if f != null else _f_small, size, s, w, lines)


## 스테이지 1 보스 이름(재설계 M4·M5: 흑룡) — 판 데이터 waves_stage1.boss.name_ko. 신당 글에 쓴다.
static func _boss_ko() -> String:
	return String(Data.get_value("waves_stage1", "boss.name_ko", UiCopy.BOSS_NAME))


## 보스 시각(초, 스테이지 1 = 10:00) — 판 데이터 waves_stage1.boss_time_sec.
static func _boss_sec() -> float:
	return Data.num("waves_stage1", "boss_time_sec", 600.0)


func _build_depart() -> void:
	_header = "출발"
	# 재설계 M5 O: 옛 '20분 버티면 끝 · 마지막에 역려' → 10분 판 + 흑룡(시각·이름은 판 데이터)
	_header_sub = _wrap("선바위 굿당 · %d분 버티면 %s 내려온다" % [int(roundf(_boss_sec() / 60.0)), UiCopy.iga(_boss_ko())],
		PANEL_W - 24.0, _f_small, 10, 1)
	var y: float = _y0()
	# 다음 목표(최고 기록 사다리) — 맨 위
	var ng: Dictionary = Save.next_goal()
	_items.append({"kind": "goal_box", "id": "goto_goals", "rect": Rect2(8, y, PANEL_W - 16, 44), "sel": true, "hold": false, "on": true,
		"lines": _wrap(String(ng.get("long", "")), PANEL_W - 40.0, _f_body, 12, 2)})
	y += 49.0
	var req: String = Save.current_request_line()
	var bonus: String = Save.run_start_bonus_text(2)
	if MetaRules.stage_trial_on():
		# 이번 판에 내려올 신령(누르면 '신령의 시험')
		var did: String = String(Save.trial_deity())
		var dnm: String = MetaRules.trial_name(did)
		_items.append({"kind": "trial_today", "id": "goto_trials", "rect": Rect2(8, y, PANEL_W - 16, 45), "sel": Save.facility_open("trial_unlock_open_after_runs"),
			"hold": false, "on": true, "deity": did, "tex": _deity_tex(did),
			"cap": "%s 신령의 시험" % K.fmt_time(MetaRules.stage_trial_sec()),
			"title": _fit("%s%s 내려온다 · %s" % [dnm, MetaRules.josa(dnm, "이", "가"), MetaRules.trial_place(did)], _f_bold, 12, PANEL_W - 84.0),
			"note": _fit("특별 의뢰가 정한 신령이다" if Save.trial_by_uiroe() != "" else "이기면 판이 끝날 때까지 신령의 힘", _f_small, 10, PANEL_W - 84.0)})
		y += 50.0
	var gh: float = 61.0 if MetaRules.stage_trial_on() else 111.0
	_items.append({"kind": "guide", "rect": Rect2(8, y, PANEL_W - 16, gh - 1.0), "sel": false, "lh": 14.0 if gh < 100.0 else 28.0,
		"l1": _fit("붉은 무기는 저절로 벤다 — 걸으며 버틴다", _f_small, 10, PANEL_W - 52.0),
		"l2": _fit("구슬을 모아 새 힘을 고르고 무기를 키운다", _f_small, 10, PANEL_W - 52.0),
		"l3": _fit(bonus if bonus != "" else "판이 끝나면 신당을 더 강하게 만든다", _f_small, 10, PANEL_W - 52.0)})
	y += gh + 4.0
	var cid: String = String(Save.selected_char())
	_items.append({"kind": "button", "id": "start", "rect": Rect2(8, y, PANEL_W - 16, 38), "sel": true,
		"title": "굿판 열기", "sub": _fit("%s · %s" % [UiKit.char_name(cid), _start_weapons_text(cid)], _f_small, 10, PANEL_W - 30.0), "hold": false, "on": true})
	y += 42.0
	_items.append({"kind": "button", "id": "goto_char", "rect": Rect2(8, y, (PANEL_W - 22) * 0.5, 24), "sel": true,
		"title": "무당 바꾸기", "sub": "", "hold": false, "on": true})
	var ut: String = req if req != "" else "특별 의뢰 고르기"
	_items.append({"kind": "button", "id": "goto_uiroe", "rect": Rect2(14 + (PANEL_W - 22) * 0.5, y, (PANEL_W - 22) * 0.5, 24), "sel": true,
		"title": _fit(ut, _f_small, 10, (PANEL_W - 22) * 0.5 - 8.0), "sub": "", "hold": false, "on": true})


func _start_weapons_text(cid: String) -> String:
	var sw: Variant = Data.character(cid).get("start_weapons", [])
	var names: PackedStringArray = PackedStringArray()
	if sw is Array:
		for w: Variant in sw:
			if w is Dictionary:
				var wd: Dictionary = Data.weapon(String((w as Dictionary).get("wpn", "")).split("__")[0])
				names.append(String(wd.get("name_ko", (w as Dictionary).get("wpn", ""))))
	return "·".join(names)


func _build_char() -> void:
	_header = "무당"
	_header_sub = _wrap("데려갈 무당을 고른다. 인연이 닿으면 공덕으로 새 무당을 연다.", PANEL_W - 24.0, _f_small, 10, 2)
	var y: float = _y0()
	for c: Variant in MetaRules.char_defs():
		var cid: String = String((c as Dictionary).get("id", ""))
		var unlocked: bool = Save.char_unlocked(StringName(cid))
		var ready: bool = not unlocked and MetaRules.char_ready(Save.profile, cid)
		var pr: Vector2i = MetaRules.char_progress(Save.profile, cid)
		var cond: Dictionary = MetaRules.char_condition(cid)
		var cost: int = MetaRules.char_cost(cid)
		var status: String
		if unlocked:
			status = "데려감" if StringName(cid) == Save.selected_char() else "고르기"
		elif ready:
			status = "새 무당 열기 · 공덕 %s (길게 눌러)" % _fmt(cost)
		else:
			var ctext: String = String(cond.get("text", ""))
			var paren: int = ctext.find(" (v1")
			if paren >= 0:
				ctext = ctext.left(paren)
			status = "인연: %s (%d/%d)" % [ctext, pr.x, pr.y]
		var def: Dictionary = Data.character(cid)
		var tb: Variant = def.get("tendency_bar", {})
		var frames: Array[Texture2D] = SpriteLib.anim_frames_any(cid, "idle", "south")
		var tex: Texture2D = frames[0] if not frames.is_empty() else SpriteLib.dir_tex(cid, "south", 64)
		_items.append({"kind": "char", "id": cid, "rect": Rect2(6, y, PANEL_W - 12, 60), "sel": true,
			"title": UiKit.char_name(cid), "tex": tex,
			"unlocked": unlocked, "ready": ready, "status": _wrap(status, PANEL_W - 84.0, _f_small, 10, 2),
			"weapons": _fit(_start_weapons_text(cid), _f_small, 10, PANEL_W - 84.0), "toechi": int((tb as Dictionary).get("toechi", 0)) if tb is Dictionary else 0,
			"haewon": int((tb as Dictionary).get("haewon", 0)) if tb is Dictionary else 0,
			"afford_now": ready and Save.wallet(MetaRules.CUR_G) >= cost,
			"hold": ready, "on": unlocked or ready, "chosen": unlocked and StringName(cid) == Save.selected_char()})
		y += 64.0


func _build_danjang() -> void:
	_header = "신당 강화"
	_header_sub = _wrap("모은 공덕·엽전으로 다음 판을 더 강하게. 길게 눌러 올린다.", PANEL_W - 24.0, _f_small, 10, 2)
	var y: float = _y0()
	for it: Variant in MetaRules.danjang_items():
		var d: Dictionary = it
		var id: String = String(d.get("id", ""))
		var r: int = Save.danjang_rank(id)
		var mx: int = int(d.get("max_rank", 1))
		var cost: int = MetaRules.danjang_next_cost(Save.profile, id)
		var cur: StringName = MetaRules.danjang_currency(id)
		var afford: bool = cost >= 0 and Save.wallet(cur) >= cost
		var nm: String = String(d.get("name_ko", id))
		_items.append({"kind": "danjang", "id": id, "rect": Rect2(6, y, PANEL_W - 12, 40), "sel": true,
			"title": nm, "seal": nm.left(1),
			"effect": _fit(MetaRules.danjang_effect_easy(id) + (" (지금 %d/%d)" % [r, mx] if r > 0 else ""), _f_small, 10, PANEL_W - 120.0),
			"rank": r, "max": mx, "cost": cost, "cost_txt": ("다 갖춤" if cost < 0 else _fmt(cost)), "cur": cur, "afford": afford,
			"afford_now": afford, "hold": cost >= 0, "on": cost >= 0})
		y += 43.0
	_foot = PackedStringArray()


func _build_uiroe() -> void:
	_header = "특별 의뢰"
	_header_sub = _wrap("굿을 청한 집의 사연. 받으면 이번 굿판이 그 사연대로 바뀌고, 끝까지 마치면 보답이 있다.", PANEL_W - 24.0, _f_small, 10, 2)
	var y: float = _y0()
	var acc: String = Save.uiroe_accepted()
	# 고정 의뢰(첫 판부터, 수정자 없음): 어머니(은실)를 보내는 진오기굿 — 첫 클리어 전까지 늘 받은 상태
	var jin_done: bool = Save.flag(Save.JINOGI_FLAG)
	_items.append({"kind": "uiroe", "id": "_jinogi", "rect": Rect2(6, y, PANEL_W - 12, 52), "sel": true,
		"title": Save.JINOGI_TITLE, "mods": PackedStringArray([_fit("· 바뀌는 것 없음 — %s 풀면 마친다" % UiCopy.eul(_boss_ko()), _f_small, 10, PANEL_W - 60.0)]),
		"reward": "보답: 어머니의 사연" if not jin_done else "마침 — 어머니의 넋이 돌아왔다",
		"accepted": acc == "" and not jin_done, "done": jin_done, "hold": false, "on": true})
	y += 56.0
	if not Save.uiroe_open():
		var need: int = int(MetaRules.num("sindang_v1.uiroe_open_after_runs", 3.0))
		_items.append({"kind": "note", "rect": Rect2(8, y, PANEL_W - 16, 40), "sel": false,
			"lines": _wrap("굿을 %d번 치르면 다른 집에서도 의뢰가 들어온다. (%d/%d)" % [need, mini(Save.runs_done(), need), need], PANEL_W - 32.0)})
		return
	for id: Variant in Save.uiroe_offers():
		var sid: String = String(id)
		var tx: Dictionary = MetaRules.uiroe_text(sid, Save.profile)
		var mods: PackedStringArray = PackedStringArray()
		for m: String in (tx["mods"] as Array):
			mods.append(_fit("· " + m, _f_small, 10, PANEL_W - 60.0))
		_items.append({"kind": "uiroe", "id": sid, "rect": Rect2(6, y, PANEL_W - 12, 74), "sel": true,
			"title": String(tx["sayeon"]), "mods": mods, "reward": _fit("보답: " + String(tx["reward"]), _f_small, 10, PANEL_W - 40.0),
			"accepted": sid == acc, "done": false, "hold": false, "on": true})
		y += 78.0
	_items.append({"kind": "button", "id": "uiroe_none", "rect": Rect2(6, y, PANEL_W - 12, 22), "sel": true,
		"title": "특별 의뢰 받지 않기" + (" (지금)" if acc == "" else ""), "sub": "", "hold": false, "on": true})


func _build_weapons() -> void:
	_header = "무기 상점"
	_header_sub = _wrap("산 무기만 굿판의 새 힘 고르기에 나온다. 흰 무기는 공덕, 붉은 무기는 엽전. 길게 눌러 산다.", PANEL_W - 24.0, _f_small, 10, 2)
	var y: float = _y0()
	for w: Variant in MetaRules.weapon_defs():
		var d: Dictionary = w
		var id: String = String(d.get("id", ""))
		if not Data.is_v1(Data.weapon(id)) and not Data.weapon(id).is_empty():
			continue
		var st: String = MetaRules.weapon_state(Save.profile, id)
		var cost: int = MetaRules.weapon_cost(id)
		var cur: StringName = MetaRules.weapon_currency(id)
		var white: bool = String(d.get("color", "red")) == "white"
		var note: String = ""
		match st:
			"owned": note = "가짐"
			# 재설계 M5 통합 R-8: 찾음(weapons_discovered)을 적는 곳이 아직 없어 조건 글('스테이지 보스 살형 퇴치' 등)은 지킬 수 없는 약속이었다
			"undiscovered": note = "아직 찾지 못한 무기"
			"gate": note = "같은 색 무기 %d개를 먼저 사면 열린다" % int(d.get("gate_same_color_purchased", 0))
			_: note = "무기"
		var afford: bool = Save.wallet(cur) >= cost
		_items.append({"kind": "weapon", "id": id, "rect": Rect2(6, y, PANEL_W - 12, 34), "sel": true,
			"title": String(d.get("name_ko", id)) if st != "undiscovered" else "???", "white": white, "tier": int(d.get("tier", 0)),
			"state": st, "note": _fit(note, _f_small, 10, PANEL_W - 110.0), "cost": cost, "cost_txt": _fmt(cost), "cur": cur,
			"afford": afford, "afford_now": st == "buyable" and afford, "icon": UiKit.weapon_icon(id, true), "hold": st == "buyable", "on": st == "buyable"})
		y += 37.0


func _build_singirok() -> void:
	_header = "도감"
	_header_sub = _wrap("만난 귀신. 처음 처치하면 사연 한 조각을 듣는다.", PANEL_W - 24.0, _f_small, 10, 1)
	var species: Array = Data.get_value("enemies", "enemies", [])
	var x0: float = 6.0
	var y0: float = _y0()
	var cw: float = 64.0
	var ch: float = 64.0
	var i: int = 0
	for e: Variant in species:
		if not (e is Dictionary):
			continue
		var sid: String = String((e as Dictionary).get("id", ""))
		var h: int = int(Save.get_value("singirok.haewonrok.%s.haewon" % sid, 0))
		var t: int = int(Save.get_value("singirok.byeoksarok.%s.toechi" % sid, 0))
		var pieces: Variant = Save.get_value("singirok.haewonrok.%s.pieces" % sid, [])
		var tier: int = int(Save.get_value("singirok.byeoksarok.%s.tier" % sid, 0))
		var seen: bool = h > 0 or t > 0
		var card: Dictionary = Save.sayeon_card(sid) if seen else {}
		var body: String = "아직 만나지 못한 귀신이다."
		if seen:
			var ps: Array = card.get("pieces", [])
			if not ps.is_empty():
				body = "「%s」" % String(ps[ps.size() - 1])
			elif String(card.get("neokduri", "")) != "":
				body = "\"%s\" — 처치하면 사연을 들을 수 있다" % String(card["neokduri"])
			else:
				body = "처치하면 사연을 들을 수 있다."
		var col: int = i % 4
		var row: int = i / 4
		_items.append({"kind": "species", "id": sid, "rect": Rect2(x0 + float(col) * cw, y0 + float(row) * ch, cw - 2.0, ch - 2.0),
			"sel": true, "title": MetaRules.enemy_ko(sid) if seen else "???", "tex": SpriteLib.dir_tex(sid, "south", 32),
			"title_fit": _fit(MetaRules.enemy_ko(sid) if seen else "???", _f_small, 10, cw - 6.0),
			"seen": seen, "haewon": h, "toechi": t, "pieces": (pieces as Array).size() if pieces is Array else 0, "tier": tier,
			"who": String(card.get("who", MetaRules.enemy_ko(sid))) if seen else "???",
			"detail": _wrap(body, PANEL_W - 22.0, _f_small, 10, 3),
			"hold": false, "on": true})
		i += 1
	# 재설계 M5 O: 스테이지 1 보스 흑룡 칸(enemies.json 'enemies' 밖이라 따로) — 기록은 같은 해원록·벽사록(처치 정산이 boss_heukryong 으로 적는다).
	# 몸 그림이 없어 진행 바 용 머리 표지(HudTimeline)를 크게 그린다. 못 만났으면 흐리게 + 이름 '???'.
	var bid: String = String(Data.get_value("waves_stage1", "boss.id", ""))
	if bid != "" and not Data.enemy(bid).is_empty():
		var bh: int = int(Save.get_value("singirok.haewonrok.%s.haewon" % bid, 0))
		var bt: int = int(Save.get_value("singirok.byeoksarok.%s.toechi" % bid, 0))
		var bp: Variant = Save.get_value("singirok.haewonrok.%s.pieces" % bid, [])
		var b_seen: bool = bh > 0 or bt > 0
		var bcard: Dictionary = Save.sayeon_card(bid) if b_seen else {}
		var bbody: String = "%s 내려오는 검은 용. 쓰러뜨리면 사연을 듣는다." % K.fmt_time(_boss_sec())
		if b_seen:
			var bps: Array = bcard.get("pieces", [])
			bbody = ("「%s」" % String(bps[bps.size() - 1])) if not bps.is_empty() else "\"%s\"" % String(bcard.get("neokduri", ""))
		var bnm: String = MetaRules.enemy_ko(bid) if b_seen else "???"
		_items.append({"kind": "species", "id": bid, "rect": Rect2(x0 + float(i % 4) * cw, y0 + float(i / 4) * ch, cw - 2.0, ch - 2.0),
			"sel": true, "title": bnm, "tex": null, "icon": HudTimeline.K_DRAGON,
			"title_fit": _fit(bnm, _f_small, 10, cw - 6.0),
			"seen": b_seen, "haewon": bh, "toechi": bt, "pieces": (bp as Array).size() if bp is Array else 0,
			"tier": int(Save.get_value("singirok.byeoksarok.%s.tier" % bid, 0)),
			"who": String(bcard.get("who", bnm)) if b_seen else "???",
			"detail": _wrap(bbody, PANEL_W - 22.0, _f_small, 10, 3),
			"hold": false, "on": true})


func _deity_tex(id: String) -> Texture2D:
	var ent: String = Defs.avatar_entity(StringName(id))
	var fr: Array[Texture2D] = SpriteLib.anim_frames_any(ent, "idle", "south")
	return fr[0] if not fr.is_empty() else SpriteLib.dir_tex(ent, "south", 48)


## 신령의 시험(재설계 M6): 여섯 칸(3 × 2). 열린 칸을 누르면 다음 판에 그 신령이 내려오고, 잠긴 칸은 길게 눌러 시험 문을 연다.
func _build_trials() -> void:
	_header = "신령의 시험"
	var by: String = Save.trial_by_uiroe()
	var sub: String = "고른 신령이 다음 판 %s에 내려온다" % K.fmt_time(MetaRules.stage_trial_sec())
	if by != "":
		sub = "특별 의뢰를 받아 이번 판은 %s%s 내려온다" % [MetaRules.trial_name(by), MetaRules.josa(MetaRules.trial_name(by), "이", "가")]
	_header_sub = _wrap(sub, PANEL_W - 24.0, _f_small, 10, 1)
	var y0: float = _y0() - 5.0
	var i: int = 0
	for t: Dictionary in Save.trial_list():
		var id: String = String(t["id"])
		var did: StringName = StringName(id)
		var locked: bool = not bool(t["unlocked"])
		var afford: bool = locked and bool(t["afford"])
		var wins: int = int(t["wins"])
		var cur_ko: String = MetaRules.currency_name(t["cur"])
		# 칸 아래 글 = 문의 상태(이번 판은 그림 위 붉은 표로 따로 보인다), 바닥 카드 오른쪽 = 누르면 무엇이 되는가
		var state: String = "처음부터 열림" if bool(t["free"]) else "열림"
		var info: String = "눌러 고르기"
		if bool(t["today"]):
			info = "이번 판에 내려온다"
		elif bool(t["chosen"]):
			state = "그다음 판"       # 골라 두었지만 이번 판은 특별 의뢰가 정한 신령이 내려온다
			info = "그다음 판에 내려온다"
		if wins > 0:
			info = "%d번 이김 · %s" % [wins, info]
		if locked:
			state = "%s %s" % [cur_ko, _fmt(int(t["cost"]))]
			info = "길게 눌러 문 열기" if afford else "%s %s 모자람" % [cur_ko, _fmt(int(t["cost"]) - Save.wallet(t["cur"]))]
		var dw: float = PANEL_W - 24.0
		_items.append({"kind": "trial", "id": id, "sel": true, "on": true, "hold": afford, "afford_now": afford,
			"rect": Rect2(6.0 + float(i % TR_COLS) * (TR_W + TR_GAP), y0 + float(i / TR_COLS) * (TR_H + TR_GAP), TR_W, TR_H),
			"title": String(t["name"]), "place": _fit(String(t["place"]), _f_small, 10, TR_W - 6.0), "tex": _deity_tex(id), "tint": Defs.color(did),
			"locked": locked, "afford": afford, "today": bool(t["today"]), "state": _fit(state, _f_small, 10, TR_W - 4.0), "faces": t["faces"],
			"head": "%s의 시험" % String(t["name"]), "info": _fit(info, _f_small, 10, 140.0),
			"task": _fit("%s — %s" % [String(t["place"]), Defs.task_name(did)], _f_small, 10, dw),
			"w": _fit("싸워 이기면: " + Defs.face_short(did, &"wieom"), _f_small, 10, dw - 11.0),
			"g": _fit("모셔 이기면: " + Defs.face_short(did, &"gaho"), _f_small, 10, dw - 11.0)})
		i += 1


## 목표: 다음 목표 사다리 한 칸 + 업적 목표 목록(achievements.json goal_v1, counters 로 판정). '출발'의 '다음 목표' 칸에서 연다.
func _build_goals() -> void:
	_header = "목표"
	_header_sub = _wrap("굿판을 하다 보면 저절로 채워진다.", PANEL_W - 24.0, _f_small, 10, 1)
	var y: float = _y0()
	var ng: Dictionary = Save.next_goal()
	_items.append({"kind": "goal_box", "rect": Rect2(8, y, PANEL_W - 16, 44), "sel": false,
		"lines": _wrap(String(ng.get("long", "")), PANEL_W - 40.0, _f_body, 12, 2)})
	y += 50.0
	var gl: Array[Dictionary] = Save.goal_list()
	gl.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if bool(a["done"]) != bool(b["done"]):
			return not bool(a["done"])
		return float(a["cur"]) / float(a["need"]) > float(b["cur"]) / float(b["need"]))
	for g: Dictionary in gl:
		_items.append({"kind": "goal", "id": String(g["id"]), "rect": Rect2(6, y, PANEL_W - 12, 28), "sel": true,
			"title": String(g["name"]), "goal": _fit(String(g["goal"]), _f_small, 10, PANEL_W - 100.0),
			"cur": int(g["cur"]), "need": int(g["need"]), "done": bool(g["done"]), "hold": false, "on": true})
		y += 31.0


# ═══ 행동 ═════════════════════════════════════════════════════════════

func _activate_menu(i: int) -> void:
	var m: Dictionary = _menu[i]
	if not bool(m["on"]):
		_reject(-1, String(m["sub"]))
		return
	if String(m["id"]) == "title":
		Audio.play_sfx(&"sfx_ui_back", &"UI")
		back_requested.emit()
		return
	open_panel(String(m["id"]))


func _activate_item(i: int) -> void:
	if i < 0 or i >= _items.size():
		return
	var it: Dictionary = _items[i]
	match String(it["kind"]):
		"button":
			match String(it["id"]):
				"start": _start_run()
				"goto_char": open_panel("char")
				"goto_uiroe": open_panel("uiroe")
				"uiroe_none":
					Save.accept_uiroe("")
					Audio.play_sfx(&"sfx_ui_confirm", &"UI")
					_say("이번엔 특별 의뢰 없이 가오. 그것도 괜찮소.")
		"goal_box": open_panel("goals")
		"trial_today": open_panel("trials")
		"trial": _activate_trial(i, it)
		"char":
			var cid: StringName = StringName(String(it["id"]))
			if bool(it["unlocked"]):
				if cid != Save.selected_char():
					Save.select_char(cid)
					backdrop.call("set_character", cid, true)
					Audio.play_sfx(&"sfx_ui_confirm", &"UI")
					_pulse_item(i)
					_say(_char_bark(String(cid)), UiKit.char_name(String(cid)))
			elif bool(it["ready"]):
				var r: Dictionary = Save.unlock_char(cid)
				if bool(r["ok"]):
					backdrop.call("set_character", cid, true)
					backdrop.call("burst", Vector2(320, 250), 40)
					backdrop.set("shake", 1.0)
					_slam("새 무당")
					_screen_flash = 0.7
					Audio.play_sfx(&"sfx_ui_unlock", &"UI")
					Audio.play_sfx(&"sfx_trl_bingui", &"SFX", -6.0)
					_say("새 무당이 신당에 들었소. '무당'에서 골라 데려가시오.")
				else:
					_reject(i, String(r["reason"]))
			else:
				_reject(i, "아직 인연이 닿지 않았다")
		"danjang":
			var res: Dictionary = Save.buy_danjang(String(it["id"]))
			if bool(res["ok"]):
				backdrop.call("celebrate", String(it["id"]))
				Audio.play_sfx(&"sfx_ui_unlock", &"UI")
				_pulse_item(i)
				_wallet_bump = 1.0
				_say(String(MetaRules.danjang_item(String(it["id"])).get("flavor_ko", "")) + " 다음 판부터 " + MetaRules.danjang_effect_easy(String(it["id"])) + ".")
			else:
				_reject(i, String(res["reason"]))
		"weapon":
			if String(it["state"]) != "buyable":
				_reject(i, String(it["note"]) if String(it["state"]) != "owned" else "")
				return
			var wr: Dictionary = Save.buy_weapon(String(it["id"]))
			if bool(wr["ok"]):
				backdrop.call("burst", Vector2(320, 160), 30)
				backdrop.set("shake", 0.7)
				Audio.play_sfx(&"sfx_ui_unlock", &"UI")
				_pulse_item(i)
				_wallet_bump = 1.0
				_say("%s%s 생겼소. 이제 굿판의 새 힘 고르기에 나오오." % [String(it["title"]), MetaRules.josa(String(it["title"]), "이", "가")])
			else:
				_reject(i, String(wr["reason"]))
		"uiroe":
			var uid: String = String(it["id"])
			if uid == "_jinogi":
				# 고정 의뢰: 다른 의뢰를 내려놓으면 이 굿으로 돌아온다(끌 수 없다)
				if bool(it.get("done", false)):
					_say("어머니를 보내는 굿은 마쳤소. 그래도 넋들은 계속 오오.")
				elif not bool(it["accepted"]):
					Save.accept_uiroe("")
					_pulse_item(i)
					_say("어머니를 보내는 굿으로 가오. %s까지 버티고 %s 쓰러뜨리시오." % [K.fmt_time(_boss_sec()), UiCopy.eul(_boss_ko())])
				else:
					_say("첫 판부터 받은 의뢰요. %s 쓰러뜨리면 마치오." % UiCopy.eul(_boss_ko()))
				return
			Save.accept_uiroe("" if bool(it["accepted"]) else uid)
			Audio.play_sfx(&"sfx_ui_card_select", &"UI")
			_pulse_item(i)
			if not bool(it["accepted"]):
				_say("\"%s\" — 그 집의 사연을 품고 가시오." % String(it["title"]))
		_:
			pass


## 시험 칸: 열린 칸 = 다음 판 신령으로 고르기, 잠긴 칸 = 시험 문 열기(연 신령이 바로 다음 판 신령이 된다).
func _activate_trial(i: int, it: Dictionary) -> void:
	var id: StringName = StringName(String(it["id"]))
	var nm: String = String(it["title"])
	var nm_i: String = nm + MetaRules.josa(nm, "이", "가")
	var opened: bool = bool(it["locked"])
	if opened:
		var r: Dictionary = Save.unlock_trial(id)
		if not bool(r["ok"]):
			_reject(i, String(r["reason"]))
			return
		_unlock_id = String(id)
		_unlock_t = TR_UNLOCK_S
		backdrop.call("burst", Vector2(250, 170), 40)
		backdrop.set("shake", 1.0)
		_slam("시험 문이 열렸다")
		_screen_flash = 0.5
		_wallet_bump = 1.0
		Audio.play_sfx(&"sfx_ui_unlock", &"UI")
		Audio.play_sfx(&"sfx_trl_bingui", &"SFX", -6.0)
	else:
		if String(id) == MetaRules.trial_chosen(Save.profile) and Save.trial_by_uiroe() == "":
			_say("%s%s 이미 골랐소. '출발'에서 굿판으로 가시오." % [nm, MetaRules.josa(nm, "을", "를")])
			return
		if not Save.choose_trial(id):
			_reject(i, Save.last_error)
			return
		Audio.play_sfx(&"sfx_ui_confirm", &"UI")
	_pulse_item(i)
	var by: String = Save.trial_by_uiroe()
	if by != "" and by != String(id):
		var bn: String = MetaRules.trial_name(by)
		_say("%s%s 골라 두었소. 다만 이번 판은 특별 의뢰대로 %s%s 내려오오." % [nm, MetaRules.josa(nm, "을", "를"), bn, MetaRules.josa(bn, "이", "가")])
	elif opened:
		_say("%s의 시험 문이 열렸소. 다음 판에는 %s 내려오오." % [nm, nm_i])
	else:
		_say("다음 판에는 %s 내려오오. 싸우거나 모셔서 막대를 채우시오." % nm_i)


func _char_bark(cid: String) -> String:
	match cid:
		"char_mansin": return "신칼을 던져 벤다. 고르게 잘한다."
		"char_baksu": return "큰 칼을 쥐었다. 베어 처치하는 데 강하다."
		"char_dangol": return "삼지창으로 찌른다. 버티는 데 강하다."
		"char_myeongdu": return "아이 넋이 곁에 붙는다. 활로 멀리서 쏜다."
		"char_simbang": return "제주 무당이다. 새 힘을 다시 고르는 데 강하다."
	return "이 무당으로 굿을 연다."


func _reject(i: int, reason: String) -> void:
	_nudge = 1.0
	_nudge_i = i
	Audio.play_sfx(&"sfx_ui_error", &"UI")
	if reason != "":
		_push_toast(reason)


func _pulse_item(i: int) -> void:
	_pulse = 1.0
	_pulse_i = i


func _slam(s: String) -> void:
	_slam_text = s
	_slam_t = 1.6


func _push_toast(s: String) -> void:
	if _toast_t > 0.0 and _toast.size() > 0 and " ".join(_toast) == s:
		return
	_toasts.append(s)
	if _toast_t > 0.3:
		_toast_t = 0.3      # 떠 있는 알림은 빨리 접고 새 알림을 올린다


func _start_run() -> void:
	if _starting:
		return
	_starting = true
	_start_t = 0.0
	Audio.play_sfx(&"sfx_ui_title_start", &"UI")
	backdrop.set("shake", 0.5)
	_slam("굿판 열기")
	_screen_flash = 0.3


func _emit_start() -> void:
	var cid: StringName = Save.selected_char()
	print("[meta] lobby start char=%s uiroe=%s gongdeok=%d bokjeon=%d" % [cid, Save.uiroe_accepted(), Save.wallet(MetaRules.CUR_G), Save.wallet(MetaRules.CUR_B)])
	if start_requested.get_connections().is_empty():
		# TODO(core): main.gd 가 start_requested → _go_run 을 연결하면 이 분기는 필요 없다.
		var p: Node = get_parent()
		if p != null and p.has_method("_go_run"):
			p.call("_go_run", cid)
			return
	start_requested.emit(cid)


func _on_profile_changed() -> void:
	_build_menu()
	if _panel != "":
		_build_panel()
	_refresh_backdrop()


func _refresh_backdrop() -> void:
	var d: Variant = Save.get_value("danjang", {})
	backdrop.call("refresh", d if d is Dictionary else {})


# ═══ 입력 ═════════════════════════════════════════════════════════════

func _unhandled_input(e: InputEvent) -> void:
	if _starting:
		return
	if e is InputEventKey or e is InputEventJoypadButton or e is InputEventJoypadMotion:
		if _pressed(e, [&"ui_up", &"move_up"]):
			_move(0, -1)
		elif _pressed(e, [&"ui_down", &"move_down"]):
			_move(0, 1)
		elif _pressed(e, [&"ui_left", &"move_left"]):
			_move(-1, 0)
		elif _pressed(e, [&"ui_right", &"move_right"]):
			_move(1, 0)
		elif _pressed(e, [&"ui_accept", &"confirm"]):
			_accept_down()
		elif _released(e, [&"ui_accept", &"confirm"]):
			_accept_up()
		elif _pressed(e, [&"ui_cancel", &"cancel", &"pause"]):
			if _zone == 1:
				close_panel()
		else:
			return
		get_viewport().set_input_as_handled()


func _pressed(e: InputEvent, acts: Array[StringName]) -> bool:
	for a: StringName in acts:
		if InputMap.has_action(a) and e.is_action_pressed(a, false):
			return true
	return false


func _released(e: InputEvent, acts: Array[StringName]) -> bool:
	for a: StringName in acts:
		if InputMap.has_action(a) and e.is_action_released(a):
			return true
	return false


func _gui_input(e: InputEvent) -> void:
	if _starting:
		return
	if e is InputEventMouseMotion:
		_hover((e as InputEventMouseMotion).position)
	elif e is InputEventMouseButton:
		var mb: InputEventMouseButton = e
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_scroll_target = maxf(0.0, _scroll_target - 24.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_scroll_target = clampf(_scroll_target + 24.0, 0.0, maxf(0.0, _content_h - PANEL_H))
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and _bark_rect().has_point(mb.position):
				_advance_bark()
			elif mb.pressed:
				if _hover(mb.position):
					_accept_down()
				elif _zone == 1 and not Rect2(_pc.position, _pc.size).has_point(mb.position):
					close_panel()
			else:
				_accept_up()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed and _zone == 1:
			close_panel()


## 마우스 위치의 항목에 초점. 항목 위면 true.
func _hover(p: Vector2) -> bool:
	for i in _menu.size():
		if _menu_rect(i).has_point(p):
			if _zone != 0 or _menu_i != i:
				if _zone == 0:
					Audio.play_sfx(&"sfx_ui_nav", &"UI", -8.0)
				_zone = 0
				_menu_i = i
			return true
	if _panel != "" and Rect2(_pc.position, _pc.size).has_point(p):
		var lp: Vector2 = p - _pc.position + Vector2(0.0, _scroll)
		for i in _items.size():
			if bool(_items[i].get("sel", false)) and (_items[i]["rect"] as Rect2).has_point(lp):
				if _zone != 1 or _item_i != i:
					Audio.play_sfx(&"sfx_ui_nav", &"UI", -8.0)
					_zone = 1
					_item_i = i
					_hold_on = false
				return true
	return false


func _move(dx: int, dy: int) -> void:
	_hold_on = false
	if _zone == 0:
		if dx > 0 and _panel != "":
			_zone = 1
		elif dy != 0:
			_menu_i = wrapi(_menu_i + dy, 0, _menu.size())
		Audio.play_sfx(&"sfx_ui_nav", &"UI", -6.0)
		return
	var cols: int = 4 if _panel == "singirok" else (TR_COLS if _panel == "trials" else 1)
	if dx < 0 and _item_i % cols == 0:
		_zone = 0
		Audio.play_sfx(&"sfx_ui_nav", &"UI", -6.0)
		return
	var n: int = _items.size()
	if n == 0:
		return
	if cols > 1:
		var ni: int = _item_i + dx + dy * cols
		if ni >= 0 and ni < n:
			_item_i = ni
	else:
		# 2열 버튼(굿판 문 아래)은 좌우로, 나머지는 위아래로
		var step: int = dy if dy != 0 else dx
		var j: int = _item_i
		for k in n:
			j = wrapi(j + step, 0, n)
			if bool(_items[j].get("sel", false)):
				break
		_item_i = j
	Audio.play_sfx(&"sfx_ui_nav", &"UI", -6.0)
	_ensure_visible()


func _ensure_visible() -> void:
	if _items.is_empty() or _item_i < 0 or _item_i >= _items.size():
		return
	var r: Rect2 = _items[_item_i]["rect"]
	# 도감은 바닥 사연 카드(70px)가 덮으므로 그 위까지만 보이는 칸으로 친다(재설계 M5 O: 넷째 줄 흑룡 칸이 카드 밑에 숨었다)
	var vis_h: float = PANEL_H - (70.0 if _panel == "singirok" else 0.0)
	if r.position.y - 46.0 < _scroll_target:
		_scroll_target = maxf(0.0, r.position.y - 46.0)
	elif r.end.y + 6.0 > _scroll_target + vis_h:
		_scroll_target = r.end.y + 6.0 - vis_h
	_scroll_target = clampf(_scroll_target, 0.0, maxf(0.0, _content_h - PANEL_H))


func _accept_down() -> void:
	if _zone == 0:
		_activate_menu(_menu_i)
		return
	if _item_i < 0 or _item_i >= _items.size():
		return
	var it: Dictionary = _items[_item_i]
	if not bool(it.get("sel", false)):
		return
	if bool(it.get("hold", false)):
		_hold_on = true
		_hold_t = 0.0
		_hold_item = _item_i
		Audio.play_sfx(&"sfx_ui_card_hover__red", &"UI", -4.0)
	else:
		_activate_item(_item_i)


func _accept_up() -> void:
	if _hold_on:
		_hold_on = false
		if _hold_t < HOLD_S:
			_push_toast("길게 눌러 문을 연다" if _panel == "trials" else "길게 눌러 올린다")


# ═══ 진행 ═════════════════════════════════════════════════════════════

func _process(delta: float) -> void:
	_t += delta
	var target: float = 1.0 if _panel != "" else 0.0
	_panel_k = move_toward(_panel_k, target, delta / 0.18)
	var e: float = UiKit.ease_out_cubic(_panel_k)
	_pc.position = Vector2(roundf(640.0 - (640.0 - PANEL_X) * e), PANEL_Y)
	backdrop.set("base_pos", Vector2(-roundf(64.0 * e), 0.0))
	backdrop.set("dim", e * 0.6)
	_scroll = lerpf(_scroll, _scroll_target, minf(1.0, delta * 14.0))
	if absf(_scroll - _scroll_target) < 0.5:
		_scroll = _scroll_target
	if _hold_on:
		_hold_t += delta
		if _hold_t >= HOLD_S:
			_hold_on = false
			_activate_item(_hold_item)
	_nudge = maxf(0.0, _nudge - delta * 4.0)
	_pulse = maxf(0.0, _pulse - delta * 2.5)
	_wallet_bump = maxf(0.0, _wallet_bump - delta * 3.0)
	_screen_flash = maxf(0.0, _screen_flash - delta * 2.0)
	_slam_t = maxf(0.0, _slam_t - delta)
	# 지갑 굴림
	var tg: float = float(Save.wallet(MetaRules.CUR_G))
	var tb: float = float(Save.wallet(MetaRules.CUR_B))
	if _count_delay > 0.0:
		_count_delay -= delta
	elif _disp_g != tg or _disp_b != tb:
		_disp_g = tg if absf(tg - _disp_g) < 1.0 else lerpf(_disp_g, tg, minf(1.0, delta * _count_rate))
		_disp_b = tb if absf(tb - _disp_b) < 1.0 else lerpf(_disp_b, tb, minf(1.0, delta * _count_rate))
		if _disp_g == tg and _disp_b == tb and _count_rate < 8.0:
			_count_rate = 8.0
			_wallet_bump = 1.0
			Audio.play_sfx(&"sfx_ui_settle_tick", &"UI")
		var sg: String = _fmt(int(roundf(_disp_g)))
		if sg != _txt_g:
			_txt_g = sg
		var sb: String = _fmt(int(roundf(_disp_b)))
		if sb != _txt_b:
			_txt_b = sb
	# 대사(타자)
	if _bark_n < float(_bark_full.length()):
		_bark_n += delta * 28.0
		var n: int = mini(_bark_full.length(), int(_bark_n))
		if n != _bark_shown.length():
			_bark_shown = _bark_full.left(n)
	elif not _bark_queue.is_empty():
		_bark_hold -= delta
		if _bark_hold <= 0.0:
			_next_bark()
	_flash_t = maxf(0.0, _flash_t - delta)
	_menu_flash_t = maxf(0.0, _menu_flash_t - delta)
	_unlock_t = maxf(0.0, _unlock_t - delta)
	# 알림
	if _toast_t > 0.0:
		_toast_t -= delta
	elif not _toasts.is_empty():
		var s: String = _toasts.pop_front()
		_toast = UiKit.wrap(_f_small, 10, s, 200.0 if _panel != "" else 300.0, 3)
		_toast_t = 3.4
		Audio.play_sfx(&"sfx_ui_settle_tick", &"UI", -6.0)
	if _starting:
		_start_t += delta
		if _start_t >= 0.9:
			_starting = false
			_emit_start()
	_ui.queue_redraw()
	_pc.queue_redraw()


# ═══ 그리기 ═══════════════════════════════════════════════════════════

func _bark_rect() -> Rect2:
	return BARK_RECT_OPEN if _panel != "" else BARK_RECT


## 대사 상자 누름: 찍히는 중이면 끝까지, 다 찍혔으면 다음 쪽.
func _advance_bark() -> void:
	if _bark_n < float(_bark_full.length()):
		_bark_n = float(_bark_full.length())
		_bark_shown = _bark_full
	else:
		_next_bark()


func _menu_rect(i: int) -> Rect2:
	return Rect2(MENU_X, MENU_Y + float(i) * (MENU_H + 6.0), MENU_W, MENU_H)


func _draw_ui() -> void:
	var c: CanvasItem = _ui
	# 제목
	UiKit.text_outline(c, _f_brush, 32, Vector2(16, 44), "신당", C_HANJI, 0, 2)
	UiKit.text(c, _f_small, 10, Vector2(76, 40), "선바위 굿당", C_HANJI3, 0)
	# 지갑
	var bump: float = roundf(_wallet_bump * -2.0)
	_draw_chip(c, Rect2(432, 18 + bump, 98, 18), "공덕", _txt_g, C_HANJI, true)
	_draw_chip(c, Rect2(536, 18 + bump, 92, 18), "엽전", _txt_b, C_HWANG, false)
	# 청룡의 혼(기획 2026-12 3단계 보상): 하나라도 있으면 지갑 밑에 보인다(쓰임새는 나중에)
	var souls: int = Save.souls("cheongryong")
	if souls > 0:
		var sr: Rect2 = Rect2(536, 40 + bump, 92, 18)
		UiKit.draw_meok_panel(c, sr, 0.92)
		var sic: Vector2 = sr.position + Vector2(9, 9)
		c.draw_circle(sic, 4.5, Color("1b3a70"))
		c.draw_circle(sic, 3.5, Color("5f93de"))
		c.draw_rect(Rect2(sic + Vector2(-2, -2), Vector2(2, 2)), Color("f6eedc"))
		UiKit.text(c, _f_small, 10, sr.position + Vector2(17, 13), "청룡의 혼", C_HANJI3, 0)
		UiKit.text(c, _f_body, 12, Vector2(sr.end.x - 5, sr.position.y + 13), str(souls), Color("9cc4ff"), 2)
	# 메뉴
	for i in _menu.size():
		_draw_menu_item(c, i)
	# 대사(명부 서기·서리): 화자 Bold 10, 본문 12px 두 줄. 줄이 남았으면 오른쪽 아래 ▼
	if _bark_full != "":
		var br: Rect2 = _bark_rect()
		UiKit.draw_meok_panel(c, br, 0.92)
		UiKit.draw_seal(c, br.position + Vector2(5, 5), 14.0, _bark_speaker.left(1), _f_small, 10)
		UiKit.text(c, _f_bold, 10, br.position + Vector2(5, 31), _bark_speaker, C_JEOK_HI, 0)
		var lines: PackedStringArray = _bark_lines()
		for li in lines.size():
			UiKit.text(c, _f_body, 12, br.position + Vector2(66, 15 + li * 14), lines[li], C_HANJI_UI, 0)
		if not _bark_queue.is_empty() and _bark_n >= float(_bark_full.length()):
			var bx: Vector2 = br.end - Vector2(9, 6 - roundf(sin(_t * 6.0)))
			c.draw_colored_polygon(PackedVector2Array([bx + Vector2(-3, -3), bx + Vector2(3, -3), bx + Vector2(0, 1)]), C_HWANG)
	# 알림(한지 두루마리)
	if _toast_t > 0.0 and _toast.size() > 0:
		var k: float = clampf((3.4 - _toast_t) / 0.18, 0.0, 1.0) * clampf(_toast_t / 0.3, 0.0, 1.0)
		var h: float = 10.0 + 11.0 * float(_toast.size())
		# 패널이 열려 있으면 패널에 가리지 않게 왼쪽(신단 위)으로 옮긴다.
		var pe: float = UiKit.ease_out_cubic(_panel_k)
		var tcx: float = roundf(lerpf(320.0, 248.0, pe))
		var tw: float = roundf(lerpf(320.0, 216.0, pe))
		var tr: Rect2 = Rect2(roundf(tcx - tw * 0.5), roundf(-h + (h + 46.0) * UiKit.ease_out_cubic(k)), tw, h)
		UiKit.draw_hanji_panel(c, tr)
		for li in _toast.size():
			UiKit.text(c, _f_small, 10, Vector2(tcx, tr.position.y + 13 + li * 11), _toast[li], C_MEOK, 1, false)
	# 붓 슬램
	if _slam_t > 0.0:
		var a: float = clampf(_slam_t / 0.4, 0.0, 1.0)
		var grow: float = UiKit.ease_out_back(clampf((1.6 - _slam_t) / 0.25, 0.0, 1.0))
		var sz: int = 40 + int(roundf(8.0 * (1.0 - grow)))
		c.draw_rect(Rect2(0, 150, 640, 50), Color(C_MEOK, 0.55 * a))
		UiKit.text_outline(c, _f_brush, sz, Vector2(320 - (64 if _panel != "" else 0), 190), _slam_text, Color(C_HANJI, a), 1, 3)
	if _screen_flash > 0.0:
		c.draw_rect(Rect2(0, 0, 640, 360), Color(C_HANJI_UI, _screen_flash * 0.6))


var _bark_cache_src: String = ""
var _bark_cache: PackedStringArray = PackedStringArray()

func _bark_lines() -> PackedStringArray:
	if _bark_shown != _bark_cache_src:
		_bark_cache_src = _bark_shown
		var parts: PackedStringArray = _bark_shown.split("
")
		_bark_cache = parts.slice(0, 2)
	return _bark_cache


func _draw_chip(c: CanvasItem, r: Rect2, label: String, val: String, col: Color, hanji_icon: bool) -> void:
	UiKit.draw_meok_panel(c, r, 0.92)
	var ic: Vector2 = r.position + Vector2(9, 9)
	if hanji_icon:
		# 접힌 한지(공덕)
		c.draw_rect(Rect2(ic - Vector2(4, 4), Vector2(8, 8)), C_HANJI)
		c.draw_rect(Rect2(ic - Vector2(4, 4), Vector2(8, 1)), C_HANJI3)
		c.draw_rect(Rect2(ic + Vector2(-1, -3), Vector2(1, 7)), C_JEOK)
	else:
		# 엽전(복전)
		c.draw_circle(ic, 4.5, C_HWANG_DK)
		c.draw_circle(ic, 3.5, C_HWANG)
		c.draw_rect(Rect2(ic - Vector2(1, 1), Vector2(2, 2)), C_MEOK)
	UiKit.text(c, _f_small, 10, r.position + Vector2(17, 13), label, C_HANJI3, 0)
	UiKit.text(c, _f_body, 12, Vector2(r.end.x - 5, r.position.y + 13), val, col, 2)


func _draw_menu_item(c: CanvasItem, i: int) -> void:
	var m: Dictionary = _menu[i]
	var r: Rect2 = _menu_rect(i)
	var focus: bool = _zone == 0 and i == _menu_i
	var open: bool = _panel == String(m["id"]) or (_panel == "goals" and String(m["id"]) == "depart" and String(_menu[1]["id"]) != "goals")
	var on: bool = bool(m["on"])
	if focus:
		r.position.x += 4.0
	if i == _nudge_i and _nudge > 0.0 and _zone == 0:
		r.position.x += roundf(sin(_nudge * 30.0) * 2.0 * _nudge)
	# 한지 표찰(걸린 종이)
	c.draw_rect(r.grow(1.0), C_MEOK)
	c.draw_rect(r, C_HANJI if on else C_HANJI4)
	c.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), C_HANJI_UI if on else C_HANJI3)
	c.draw_rect(Rect2(r.position + Vector2(0, r.size.y - 1), Vector2(r.size.x, 1)), C_HANJI3 if on else C_HANJI5)
	if focus or open:
		c.draw_rect(Rect2(r.position + Vector2(-4, 0), Vector2(3, r.size.y)), C_JEOK)
	if focus:
		UiKit.draw_corners(c, r.grow(2.0), C_JEOK)
	elif _menu_flash_t > 0.0 and String(m["id"]) == _menu_flash and fposmod(_t, 0.6) < 0.4:
		UiKit.draw_corners(c, r.grow(2.0), C_HWANG_HI)
	var tc: Color = C_MEOK if on else C_MEOK3
	UiKit.text(c, _f_bold, 12, r.position + Vector2(8, 12), String(m["label"]), tc, 0, false)
	UiKit.text(c, _f_small, 10, r.position + Vector2(8, 23), String(m["fit"]), C_HANJI5 if on else C_MEOK4, 0, false)
	# 주색 점 배지('강화 2'): 살 수 있는 칸이 있다
	var badge: String = String(m.get("badge", ""))
	if badge != "":
		var bw: float = _f_small.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 12.0
		var brc: Rect2 = Rect2(r.end.x - bw - 2.0, r.position.y + 2.0, bw, 12.0)
		var pa: float = 0.8 + 0.2 * sin(_t * 6.0)
		c.draw_rect(brc.grow(1.0), C_MEOK)
		c.draw_rect(brc, Color(C_JEOK, pa))
		c.draw_circle(brc.position + Vector2(5, 6), 2.0, C_HWANG_HI)
		UiKit.text(c, _f_small, 10, brc.position + Vector2(9, 10), badge, C_HANJI_UI, 0, false)


func _draw_panel() -> void:
	if _panel == "" and _panel_k <= 0.0:
		return
	var c: CanvasItem = _pc
	var full: Rect2 = Rect2(Vector2.ZERO, _pc.size)
	UiKit.draw_meok_panel(c, full, 0.94)
	c.draw_rect(Rect2(1, 1, full.size.x - 2, 3), C_JEOK_DK)
	var oy: float = -_scroll
	# 머리
	UiKit.text_outline(c, _f_big, 15, Vector2(10, 24 + oy), _header, C_HANJI_UI, 0, 1)
	c.draw_rect(Rect2(10, 30 + oy, PANEL_W - 20, 1), Color(C_HANJI5, 0.8))
	for li in _header_sub.size():
		UiKit.text(c, _f_small, 10, Vector2(12, 42 + li * 12 + oy), _header_sub[li], C_HANJI2, 0)
	for i in _items.size():
		var it: Dictionary = _items[i]
		var r: Rect2 = (it["rect"] as Rect2)
		r.position.y += oy
		if r.end.y < 0.0 or r.position.y > PANEL_H:
			continue
		var focus: bool = _zone == 1 and i == _item_i
		if i == _nudge_i and _nudge > 0.0 and _zone == 1:
			r.position.x += roundf(sin(_nudge * 30.0) * 2.0 * _nudge)
		match String(it["kind"]):
			"guide": _draw_guide(c, r, it)
			"button": _draw_button(c, r, it, focus)
			"char": _draw_char_row(c, r, it, focus)
			"danjang": _draw_danjang_row(c, r, it, focus)
			"uiroe": _draw_uiroe_card(c, r, it, focus)
			"species": _draw_species(c, r, it, focus)
			"weapon": _draw_weapon_row(c, r, it, focus)
			"goal_box": _draw_goal_box(c, r, it, focus)
			"trial": _draw_trial_slot(c, r, it, focus)
			"trial_today": _draw_trial_today(c, r, it, focus)
			"goal": _draw_goal_row(c, r, it, focus)
			"note":
				UiKit.draw_hanji_panel(c, r)
				var ls: PackedStringArray = it["lines"]
				for li in ls.size():
					UiKit.text(c, _f_small, 10, r.position + Vector2(8, 14 + li * 11), ls[li], C_MEOK, 0, false)
		if focus and _hold_on and _hold_item == i:
			var k: float = clampf(_hold_t / HOLD_S, 0.0, 1.0)
			c.draw_rect(Rect2(r.position + Vector2(0, r.size.y - 3), Vector2(roundf(r.size.x * k), 3)), C_JEOK_HI)
			c.draw_rect(Rect2(r.position, Vector2(roundf(r.size.x * k), r.size.y)), Color(C_JEOK, 0.18))
		if i == _pulse_i and _pulse > 0.0:
			c.draw_rect(r.grow(2.0 * (1.0 - _pulse)), Color(C_HWANG_HI, _pulse), false, 1.0)
		if bool(it.get("afford_now", false)):
			c.draw_circle(r.position + Vector2(3, 3), 3.5, C_MEOK)
			c.draw_circle(r.position + Vector2(3, 3), 2.5, Color(C_JEOK_HI, 0.75 + 0.25 * sin(_t * 6.0)))
		if _flash_t > 0.0 and String(it.get("id", "")) == _flash_item and _flash_item != "":
			if int(_flash_t * 8.0) % 2 == 0:
				UiKit.draw_corners(c, r.grow(4.0), C_HWANG_HI)
	if _panel == "trials" and _item_i >= 0 and _item_i < _items.size():
		_draw_trial_card(c, _items[_item_i])
	# 넋기록: 초점 종 설명(바닥 고정)
	if _panel == "singirok" and _item_i >= 0 and _item_i < _items.size():
		var it2: Dictionary = _items[_item_i]
		# 사연 카드(한지): 이름 · 풀어 줌/처치 · 받은 사연 조각 문장(마지막 것)
		var dr: Rect2 = Rect2(4, PANEL_H - 70, PANEL_W - 8, 66)
		UiKit.draw_hanji_panel(c, dr)
		c.draw_rect(Rect2(dr.position.x + 2, dr.position.y + 2, 2, dr.size.y - 4), C_HANJI_UI)
		UiKit.text(c, _f_bold, 12, dr.position + Vector2(8, 14), String(it2.get("who", it2["title"])), C_MEOK, 0, false)
		var stat: String = "◆ 처치 %d · 사연 %d/3" % [int(it2["toechi"]), int(it2["pieces"])]
		var sw: float = _f_small.get_string_size(stat, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		UiKit.text(c, _f_small, 10, Vector2(dr.end.x - 8 - sw, dr.position.y + 14), stat, C_JEOK_DK, 0, false)
		var dl: PackedStringArray = it2["detail"]
		for li in dl.size():
			UiKit.text(c, _f_small, 10, dr.position + Vector2(8, 28 + li * 12), dl[li], C_MEOK, 0, false)
	# 스크롤 표시
	if _content_h > PANEL_H + 1.0:
		var k2: float = _scroll / maxf(1.0, _content_h - PANEL_H)
		var bh: float = maxf(16.0, PANEL_H * PANEL_H / _content_h)
		c.draw_rect(Rect2(PANEL_W - 4, 6, 2, PANEL_H - 12), C_MEOK3)
		c.draw_rect(Rect2(PANEL_W - 4, roundf(6.0 + (PANEL_H - 12.0 - bh) * k2), 2, bh), C_HANJI4)


func _draw_focus(c: CanvasItem, r: Rect2, focus: bool) -> void:
	if focus:
		c.draw_rect(r.grow(1.0), C_JEOK, false, 1.0)
		UiKit.draw_corners(c, r.grow(3.0), C_HWANG)


func _draw_guide(c: CanvasItem, r: Rect2, it: Dictionary) -> void:
	UiKit.draw_hanji_panel(c, r)
	UiKit.text(c, _f_bold, 12, r.position + Vector2(8, 14), "굿 길잡이", C_JEOK_DK, 0, false)
	var lh: float = float(it["lh"])
	var rr: float = 5.0 if lh < 20.0 else 8.0          # 흰 길 고리 그림 반지름(줄이 좁으면 작게)
	var y: float = r.position.y + 16.0
	var keys: Array[String] = ["l1", "l2", "l3"]
	for k in 3:
		var icon_c: Vector2 = Vector2(r.position.x + 16, y + roundf(lh * 0.5))
		match k:
			0:  # 붉은 무구 ◆ + 귀신
				UiKit.draw_diamond(c, icon_c, minf(5.0, rr), C_JEOK)
				c.draw_rect(Rect2(icon_c + Vector2(-1, -1), Vector2(2, 2)), C_HANJI_UI)
			1:  # 고리 닫기(길베 점선이 돌아 닫힌다)
				var ph: float = fmod(_t * 0.8, 1.0)
				var n: int = 12
				var shown: int = int(ph * float(n + 4))
				for s in mini(shown, n):
					var a0: float = TAU * float(s) / float(n)
					var a1: float = TAU * float(s + 1) / float(n)
					c.draw_line((icon_c + Vector2(cos(a0), sin(a0)) * rr).round(), (icon_c + Vector2(cos(a1), sin(a1)) * rr).round(), C_HANJI4, 1.0)
				c.draw_circle(icon_c, 2.5 if rr > 5.0 else 1.5, C_HANJI5 if shown < n else C_HWANG)
				if shown >= n and rr > 5.0:
					c.draw_circle(icon_c, rr + 1.5 + 2.0 * fmod(_t * 3.0, 1.0), Color(C_HWANG, 0.4), false, 1.0)
			2:  # 넋 → 공덕
				c.draw_rect(Rect2(icon_c - Vector2(4, 4), Vector2(8, 8)), C_HANJI_UI)
				c.draw_rect(Rect2(icon_c + Vector2(-1, -3), Vector2(1, 7)), C_JEOK)
		UiKit.text(c, _f_small, 10, Vector2(r.position.x + 32, icon_c.y + 4), String(it[keys[k]]), C_MEOK, 0, false)
		y += lh


func _draw_button(c: CanvasItem, r: Rect2, it: Dictionary, focus: bool) -> void:
	var on: bool = bool(it.get("on", true))
	var big: bool = String(it.get("id", "")) == "start"
	var bg: Color = C_JEOK_DK if big else C_MEOK2
	if focus:
		bg = C_JEOK if big else C_MEOK3
	if not on:
		bg = C_MEOK1
	c.draw_rect(r.grow(1.0), C_MEOK)
	c.draw_rect(r, bg)
	c.draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color(C_HANJI, 0.25))
	_draw_focus(c, r, focus)
	var tc: Color = C_HANJI_UI if on else C_HANJI5
	if big:
		var pulse: float = 0.5 + 0.5 * sin(_t * 4.0)
		UiKit.text_outline(c, _f_big, 15, Vector2(r.position.x + r.size.x * 0.5, r.position.y + 17), String(it["title"]), tc, 1, 1)
		UiKit.text(c, _f_small, 10, Vector2(r.position.x + r.size.x * 0.5, r.position.y + 32), String(it["sub"]), Color(C_HANJI2, 0.75 + 0.25 * pulse), 1)
	else:
		UiKit.text(c, _f_small, 10, Vector2(r.position.x + r.size.x * 0.5, r.position.y + 16), String(it["title"]), tc, 1)


## '다음 목표' 칸(출발·목표 패널 맨 위): 본문 12px 두 줄. '출발'에서는 누르면 목표 목록이 열린다(오른쪽 위 '모두 보기').
func _draw_goal_box(c: CanvasItem, r: Rect2, it: Dictionary, focus: bool = false) -> void:
	c.draw_rect(r.grow(1.0), C_MEOK)
	c.draw_rect(r, C_MEOK3 if focus else C_MEOK1)
	c.draw_rect(r, C_HWANG_DK, false, 1.0)
	UiKit.text(c, _f_bold, 10, r.position + Vector2(8, 12), "다음 목표", C_HWANG_HI, 0)
	if bool(it.get("sel", false)):
		_draw_focus(c, r, focus)
		_draw_more(c, r.position + Vector2(r.size.x - 8, 12), "모두 보기", focus)
	else:
		UiKit.draw_diamond(c, r.position + Vector2(r.size.x - 10, 8), 3.5, C_JEOK)
	var ls: PackedStringArray = it["lines"]
	for li in ls.size():
		UiKit.text(c, _f_body, 12, r.position + Vector2(8, 26 + li * 14), ls[li], C_HANJI_UI, 0)


## 오른쪽 맞춤 '모두 보기 ▶'(다른 패널로 가는 칸 표시). p = 글 기준선 오른쪽 끝.
func _draw_more(c: CanvasItem, p: Vector2, s: String, focus: bool) -> void:
	var col: Color = C_HWANG_HI if focus else C_HANJI3
	UiKit.text(c, _f_small, 10, p - Vector2(8, 0), s, col, 2)
	c.draw_colored_polygon(PackedVector2Array([p + Vector2(-5, -8), p + Vector2(-5, 0), p + Vector2(-1, -4)]), col)


# ─── 신령의 시험 ───

## 신령 그림 칸: 신령 빛깔을 옅게 깐 바탕에 얼굴을 맞춰 잘라 그린다. lit 0 = 먹 그림자(잠김) .. 1 = 제 빛깔.
func _draw_deity_pic(c: CanvasItem, r: Rect2, id: String, tex: Texture2D, tint: Color, lit: float) -> void:
	c.draw_rect(r, C_MEOK1.lerp(tint, 0.16 + 0.14 * lit))
	c.draw_rect(Rect2(r.position + Vector2(0, r.size.y - 10), Vector2(r.size.x, 10)), Color(C_MEOK, 0.35))
	if tex == null:
		UiKit.text(c, _f_big, 15, r.get_center() + Vector2(0, 6), MetaRules.trial_name(id).left(1), C_HANJI if lit > 0.5 else C_MEOK4, 1, false)
		return
	var f: Vector2i = TR_FACE.get(id, Vector2i(tex.get_width() / 2, 0))
	var src: Rect2 = Rect2(float(f.x) - r.size.x * 0.5, float(f.y) - 2.0, r.size.x, r.size.y)
	var clip: Rect2 = src.intersection(Rect2(Vector2.ZERO, tex.get_size()))
	c.draw_texture_rect_region(tex, Rect2(r.position + clip.position - src.position, clip.size), clip, Color(0.13, 0.11, 0.20).lerp(Color.WHITE, lit))


## 놋쇠 자물쇠(옛 ㄷ자 자물쇠: 긴 몸통 + 위 빗장). k 0 = 잠김 .. 1 = 빗장이 빠지고 몸통이 떨어짐.
func _draw_lock(c: CanvasItem, p: Vector2, k: float, gold: bool) -> void:
	var a: float = 1.0 - k * k
	var hi: Color = Color(C_HWANG_HI if gold else C_HANJI3, a)
	var md: Color = Color(C_HWANG if gold else C_HANJI4, a)
	var dk: Color = Color(C_HWANG_DK if gold else C_HANJI5, a)
	var up: Vector2 = (p + Vector2(roundf(5.0 * k), roundf(-12.0 * k))).round()
	var dn: Vector2 = (p + Vector2(0, roundf(16.0 * k * k))).round()
	var ol: Color = Color(C_MEOK, a)
	# 빗장(위 막대 + 두 기둥)
	c.draw_rect(Rect2(up + Vector2(-10, -8), Vector2(20, 4)), ol)
	c.draw_rect(Rect2(up + Vector2(-10, -8), Vector2(4, 9)), ol)
	c.draw_rect(Rect2(up + Vector2(6, -8), Vector2(4, 9)), ol)
	c.draw_rect(Rect2(up + Vector2(-9, -7), Vector2(18, 2)), md)
	c.draw_rect(Rect2(up + Vector2(-9, -7), Vector2(2, 7)), md)
	c.draw_rect(Rect2(up + Vector2(7, -7), Vector2(2, 7)), md)
	# 몸통
	c.draw_rect(Rect2(dn + Vector2(-13, -1), Vector2(26, 10)), ol)
	c.draw_rect(Rect2(dn + Vector2(-12, 0), Vector2(24, 8)), md)
	c.draw_rect(Rect2(dn + Vector2(-12, 0), Vector2(24, 1)), hi)
	c.draw_rect(Rect2(dn + Vector2(-12, 7), Vector2(24, 1)), dk)
	c.draw_rect(Rect2(dn + Vector2(-9, 0), Vector2(1, 8)), dk)
	c.draw_rect(Rect2(dn + Vector2(8, 0), Vector2(1, 8)), dk)
	c.draw_rect(Rect2(dn + Vector2(-1, 2), Vector2(2, 4)), ol)


func _draw_trial_slot(c: CanvasItem, r: Rect2, it: Dictionary, focus: bool) -> void:
	var locked: bool = bool(it["locked"])
	var today: bool = bool(it["today"])
	var id: String = String(it["id"])
	var uk: float = 1.0                                  # 자물쇠가 풀리는 연출 0 → 1(끝났거나 아니면 1)
	if id == _unlock_id and _unlock_t > 0.0:
		uk = 1.0 - _unlock_t / TR_UNLOCK_S
	c.draw_rect(r.grow(1.0), C_MEOK)
	c.draw_rect(r, C_MEOK1 if locked else (C_MEOK3 if focus else C_MEOK2))
	var pic: Rect2 = Rect2(r.position + Vector2(1, 1), Vector2(r.size.x - 2, TR_PIC_H))
	var lit: float = 0.0 if locked else clampf(uk * 2.0 - 0.6, 0.0, 1.0)
	_draw_deity_pic(c, pic, id, it["tex"], it["tint"], lit)
	var cx: float = r.position.x + r.size.x * 0.5
	var lock_p: Vector2 = Vector2(cx, r.position.y + 24.0).round()
	if locked:
		_draw_lock(c, lock_p, 0.0, bool(it["afford"]))
	elif uk < 1.0:
		_draw_lock(c, lock_p, clampf(uk * 1.4, 0.0, 1.0), true)
		for q in 8:                                      # 금빛이 사방으로
			var dv: Vector2 = Vector2.from_angle(TAU * float(q) / 8.0 + 0.2)
			var d0: float = 8.0 + 34.0 * UiKit.ease_out_cubic(uk)
			c.draw_line((lock_p + dv * d0).round(), (lock_p + dv * (d0 + 7.0 * (1.0 - uk))).round(), Color(C_HWANG_HI, 1.0 - uk), 1.0)
	# 이긴 길 표지(◆ 싸움 · ○ 모심)
	var mx: float = pic.end.x - 6.0
	for fc: Variant in it["faces"]:
		c.draw_circle(Vector2(mx, pic.position.y + 6.0), 4.5, Color(C_MEOK, 0.8))
		UiKit.draw_kind_mark(c, Vector2(mx, pic.position.y + 6.0), 2.5, String(fc) == "face_gaho")
		mx -= 11.0
	_draw_focus(c, r, focus)
	if today:
		if not focus:
			c.draw_rect(r, C_HWANG, false, 1.0)
		var tw: float = _f_small.get_string_size("이번 판", HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 6.0
		c.draw_rect(Rect2(pic.position, Vector2(tw + 1, 13)), C_MEOK)
		c.draw_rect(Rect2(pic.position, Vector2(tw, 12)), C_JEOK)
		UiKit.text(c, _f_small, 10, pic.position + Vector2(3, 10), "이번 판", C_HANJI_UI, 0, false)
	UiKit.text(c, _f_bold, 12, Vector2(cx, r.position.y + 55), String(it["title"]), C_HANJI3 if locked else C_HANJI_UI, 1)
	UiKit.text(c, _f_small, 10, Vector2(cx, r.position.y + 65), String(it["place"]), C_HANJI3 if locked else C_HANJI2, 1)
	var sc: Color = C_HWANG if today else C_NOK
	if locked:
		sc = C_HWANG_HI if bool(it["afford"]) else C_HANJI3
	UiKit.text(c, _f_small, 10, Vector2(cx, r.position.y + 76), String(it["state"]), sc, 1)


## 초점 칸 설명(바닥 고정 한지 카드): 시험 이름 · 이긴 횟수/모자란 공덕 · 무대와 할 일 · 이기면 받는 힘 두 줄.
func _draw_trial_card(c: CanvasItem, it: Dictionary) -> void:
	var dr: Rect2 = Rect2(4, PANEL_H - TR_CARD_H - 3.0, PANEL_W - 8, TR_CARD_H)
	var x: float = dr.position.x + 8.0
	UiKit.draw_hanji_panel(c, dr)
	UiKit.text(c, _f_bold, 12, Vector2(x, dr.position.y + 15), String(it["head"]), C_MEOK, 0, false)
	UiKit.text(c, _f_small, 10, Vector2(dr.end.x - 8, dr.position.y + 14), String(it["info"]), C_JEOK_DK if bool(it["locked"]) else C_HANJI5, 2, false)
	UiKit.text(c, _f_small, 10, Vector2(x, dr.position.y + 30), String(it["task"]), C_HANJI5, 0, false)
	UiKit.draw_diamond(c, Vector2(x + 4, dr.position.y + 40), 3.0, C_JEOK)
	UiKit.text(c, _f_small, 10, Vector2(x + 11, dr.position.y + 44), String(it["w"]), C_MEOK, 0, false)
	UiKit.draw_kind_mark(c, Vector2(x + 4, dr.position.y + 54), 3.0, true)
	UiKit.text(c, _f_small, 10, Vector2(x + 11, dr.position.y + 58), String(it["g"]), C_MEOK, 0, false)


## '출발' 패널의 이번 판 신령 칸(누르면 '신령의 시험').
func _draw_trial_today(c: CanvasItem, r: Rect2, it: Dictionary, focus: bool) -> void:
	var did: String = String(it["deity"])
	var tint: Color = Defs.color(StringName(did))
	c.draw_rect(r.grow(1.0), C_MEOK)
	c.draw_rect(r, C_MEOK3 if focus else C_MEOK1)
	_draw_deity_pic(c, Rect2(r.position + Vector2(1, 1), Vector2(52, r.size.y - 2)), did, it["tex"], tint, 1.0)
	c.draw_rect(r, tint.darkened(0.25), false, 1.0)
	_draw_focus(c, r, focus)
	var x: float = r.position.x + 60.0
	UiKit.text(c, _f_bold, 10, Vector2(x, r.position.y + 12), String(it["cap"]), C_HWANG_HI, 0)
	if bool(it["sel"]):
		_draw_more(c, Vector2(r.end.x - 8, r.position.y + 12), "고르기", focus)
	UiKit.text(c, _f_bold, 12, Vector2(x, r.position.y + 26), String(it["title"]), C_HANJI_UI, 0)
	UiKit.text(c, _f_small, 10, Vector2(x, r.position.y + 39), String(it["note"]), C_HANJI2, 0)


func _draw_goal_row(c: CanvasItem, r: Rect2, it: Dictionary, focus: bool) -> void:
	var done: bool = bool(it["done"])
	c.draw_rect(r.grow(1.0), C_MEOK)
	c.draw_rect(r, C_MEOK2 if not focus else C_MEOK3)
	_draw_focus(c, r, focus)
	UiKit.text(c, _f_bold, 12, r.position + Vector2(8, 13), String(it["title"]), C_HWANG_HI if done else C_HANJI_UI, 0)
	UiKit.text(c, _f_small, 10, r.position + Vector2(8, 25), String(it["goal"]), C_HANJI3, 0)
	var bar: Rect2 = Rect2(r.end.x - 74, r.position.y + 8, 66, 5)
	UiKit.draw_bar(c, bar, float(it["cur"]) / float(maxi(1, int(it["need"]))), C_HWANG if done else C_HANJI2)
	var t: String = "다 됨" if done else "%s/%s" % [_fmt(int(it["cur"])), _fmt(int(it["need"]))]
	UiKit.text(c, _f_small, 10, Vector2(r.end.x - 8, r.position.y + 25), t, C_HWANG if done else C_HANJI3, 2)


func _draw_char_row(c: CanvasItem, r: Rect2, it: Dictionary, focus: bool) -> void:
	var unlocked: bool = bool(it["unlocked"])
	var ready: bool = bool(it["ready"])
	c.draw_rect(r.grow(1.0), C_MEOK)
	c.draw_rect(r, C_MEOK2 if not focus else C_MEOK3)
	if bool(it["chosen"]):
		c.draw_rect(Rect2(r.position, Vector2(3, r.size.y)), C_JEOK)
	_draw_focus(c, r, focus)
	var tex: Texture2D = it["tex"]
	if tex != null:
		var mod: Color = Color.WHITE if unlocked else (Color(0.55, 0.45, 0.4) if ready else Color(0.1, 0.08, 0.14))
		var src: Rect2 = Rect2(0, 4, mini(64, tex.get_width()), mini(56, tex.get_height() - 4))
		c.draw_texture_rect_region(tex, Rect2(r.position + Vector2(2, 2), src.size), src, mod)
	var x: float = r.position.x + 66.0
	var name_c: Color = C_HANJI_UI if unlocked else (C_HWANG_HI if ready else C_HANJI4)
	UiKit.text(c, _f_bold, 12, Vector2(x, r.position.y + 13), String(it["title"]), name_c, 0)
	# 성향 막대(◆ 처치 적 / ○ 풀기 한지)
	var bx: float = x
	var by: float = r.position.y + 17.0
	UiKit.draw_diamond(c, Vector2(bx + 3, by + 5), 3.0, C_JEOK)
	for k in 5:
		c.draw_rect(Rect2(bx + 9 + k * 6, by + 2, 4, 6), C_JEOK if k < int(it["toechi"]) else C_MEOK4)
	UiKit.text(c, _f_small, 10, Vector2(x, r.position.y + 36), String(it["weapons"]), C_HANJI3, 0)
	var st: PackedStringArray = it["status"]
	var sc: Color = C_JEOK_HI if bool(it["chosen"]) else (C_HWANG if ready else (C_NOK if unlocked else C_HANJI3))
	for li in mini(2, st.size()):
		UiKit.text(c, _f_small, 10, Vector2(x, r.position.y + 48 + li * 11), st[li], sc, 0)
	if bool(it["chosen"]):
		UiKit.draw_seal(c, Vector2(r.end.x - 20, r.position.y + 4), 16.0, "함", _f_small, 10)


func _draw_danjang_row(c: CanvasItem, r: Rect2, it: Dictionary, focus: bool) -> void:
	var maxed: bool = int(it["cost"]) < 0
	c.draw_rect(r.grow(1.0), C_MEOK)
	c.draw_rect(r, C_MEOK2 if not focus else C_MEOK3)
	_draw_focus(c, r, focus)
	# 낙관(이름 첫 글자, 단계가 있으면 붉게)
	var seal_r: Rect2 = Rect2(r.position + Vector2(5, 7), Vector2(26, 26))
	c.draw_rect(seal_r, C_JEOK if int(it["rank"]) > 0 else C_MEOK4)
	c.draw_rect(seal_r.grow(-2.0), C_HANJI_UI if int(it["rank"]) > 0 else C_HANJI5, false, 1.0)
	UiKit.text(c, _f_big, 15, seal_r.get_center() + Vector2(0, 6), String(it["seal"]), C_HANJI_UI if int(it["rank"]) > 0 else C_HANJI3, 1, false)
	var x: float = r.position.x + 37.0
	UiKit.text(c, _f_bold, 12, Vector2(x, r.position.y + 13), String(it["title"]), C_HANJI_UI, 0)
	# 단계 구슬(이름 옆)
	var tw: float = _f_bold.get_string_size(String(it["title"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	for k in int(it["max"]):
		var pc: Vector2 = Vector2(x + tw + 8 + k * 8, r.position.y + 9)
		c.draw_circle(pc, 3.0, C_MEOK)
		c.draw_circle(pc, 2.0, C_HWANG if k < int(it["rank"]) else C_MEOK4)
	UiKit.text(c, _f_small, 10, Vector2(x, r.position.y + 27), String(it["effect"]), C_HWANG_HI if bool(it["afford"]) else C_HANJI2, 0)
	# 값
	var cur: StringName = it["cur"]
	var cc: Color = C_HANJI if cur == MetaRules.CUR_G else C_HWANG
	if maxed:
		UiKit.text(c, _f_small, 10, Vector2(r.end.x - 6, r.position.y + 15), "다 갖춤", C_NOK, 2)
	else:
		var afford: bool = bool(it["afford"])
		UiKit.text(c, _f_body, 12, Vector2(r.end.x - 6, r.position.y + 14), String(it["cost_txt"]), cc if afford else C_HANJI3, 2)
		var lab: String = MetaRules.currency_name(cur) + (" · 길게 눌러" if focus else "")
		UiKit.text(c, _f_small, 10, Vector2(r.end.x - 6, r.position.y + 27), lab, C_HANJI2 if afford else C_JEOK_HI, 2)


func _draw_weapon_row(c: CanvasItem, r: Rect2, it: Dictionary, focus: bool) -> void:
	var st: String = String(it["state"])
	c.draw_rect(r.grow(1.0), C_MEOK)
	c.draw_rect(r, C_MEOK2 if not focus else C_MEOK3)
	_draw_focus(c, r, focus)
	var ic: Texture2D = it["icon"]
	var mod: Color = Color.WHITE if st == "owned" or st == "buyable" else Color(0.18, 0.15, 0.25)
	if ic != null:
		c.draw_texture(ic, r.position + Vector2(6, 9), mod)
	UiKit.draw_kind_mark(c, r.position + Vector2(28, 10), 2.5, bool(it["white"]))
	UiKit.text(c, _f_bold, 12, r.position + Vector2(34, 14), String(it["title"]), C_HANJI_UI if st != "undiscovered" else C_HANJI4, 0)
	UiKit.text(c, _f_small, 10, r.position + Vector2(34, 28), String(it["note"]), C_NOK if st == "owned" else C_HANJI3, 0)
	if st == "buyable":
		var cur: StringName = it["cur"]
		var afford: bool = bool(it["afford"])
		UiKit.text(c, _f_body, 12, Vector2(r.end.x - 6, r.position.y + 14), String(it["cost_txt"]), (C_HANJI if cur == MetaRules.CUR_G else C_HWANG) if afford else C_HANJI3, 2)
		UiKit.text(c, _f_small, 10, Vector2(r.end.x - 6, r.position.y + 28), MetaRules.currency_name(cur) + (" · 길게 눌러" if focus else ""), C_HANJI2 if afford else C_JEOK_HI, 2)
	elif st == "owned":
		UiKit.draw_seal(c, Vector2(r.end.x - 20, r.position.y + 9), 14.0, "가", _f_small, 10)


func _draw_uiroe_card(c: CanvasItem, r: Rect2, it: Dictionary, focus: bool) -> void:
	var acc: bool = bool(it["accepted"])
	UiKit.draw_hanji_panel(c, r)
	if acc:
		c.draw_rect(r.grow(-2.0), Color(C_JEOK, 0.12))
	_draw_focus(c, r, focus)
	UiKit.text(c, _f_bold, 12, r.position + Vector2(8, 15), String(it["title"]), C_MEOK, 0, false)
	var mods: PackedStringArray = it["mods"]
	for li in mini(3, mods.size()):
		UiKit.text(c, _f_small, 10, r.position + Vector2(10, 28 + li * 11), mods[li], C_HANJI5, 0, false)
	UiKit.text(c, _f_small, 10, r.position + Vector2(10, r.size.y - 5), String(it["reward"]), C_JEOK_DK, 0, false)
	if acc:
		UiKit.draw_seal(c, Vector2(r.end.x - 24, r.position.y + 5), 18.0, "받", _f_small, 10)
	elif bool(it.get("done", false)):
		UiKit.draw_seal(c, Vector2(r.end.x - 24, r.position.y + 5), 18.0, "끝", _f_small, 10)
	elif focus:
		UiKit.text(c, _f_bold, 10, Vector2(r.end.x - 8, r.position.y + 15), "받기", C_JEOK, 2, false)


func _draw_species(c: CanvasItem, r: Rect2, it: Dictionary, focus: bool) -> void:
	var seen: bool = bool(it["seen"])
	c.draw_rect(r.grow(1.0), C_MEOK)
	c.draw_rect(r, C_MEOK2 if not focus else C_MEOK3)
	_draw_focus(c, r, focus)
	var tex: Texture2D = it["tex"]
	if tex != null:
		var tw: float = float(mini(tex.get_width(), int(r.size.x) - 4))
		var th: float = float(mini(tex.get_height(), 40))
		var src: Rect2 = Rect2((float(tex.get_width()) - tw) * 0.5, float(tex.get_height()) - th, tw, th)
		var dst: Rect2 = Rect2(Vector2(roundf(r.position.x + (r.size.x - tw) * 0.5), r.position.y + 42.0 - th), Vector2(tw, th))
		c.draw_texture_rect_region(tex, dst, src, Color.WHITE if seen else Color(0.16, 0.13, 0.22))
	elif it.has("icon"):
		# 몸 그림이 없는 보스(흑룡): 진행 바 표지 ×3(코드 픽셀). 기록이 있으면(= 풀어 보냄) 결과 화면처럼 흰 용 머리,
		# 못 만났으면 검은 용 머리를 먹빛으로 흐리게
		if _tl_icon == null:
			_tl_icon = HudTimeline.new()
		c.draw_set_transform(Vector2(roundf(r.position.x + r.size.x * 0.5), r.position.y + 29.0), 0.0, Vector2(3.0, 3.0))
		if seen and int(it["icon"]) == HudTimeline.K_DRAGON:
			_tl_icon.draw_dragon_white(c, Vector2.ZERO)
		else:
			_tl_icon.draw_icon(c, int(it["icon"]), Vector2.ZERO, 0.0 if seen else 0.85, false)
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	UiKit.text(c, _f_small, 10, Vector2(r.position.x + r.size.x * 0.5, r.position.y + 53), String(it.get("title_fit", it["title"])), C_HANJI if seen else C_HANJI4, 1)
	# 사연 조각 점
	for k in 3:
		c.draw_rect(Rect2(r.position.x + r.size.x * 0.5 - 8 + k * 6, r.position.y + 57, 4, 3), C_HANJI2 if k < int(it["pieces"]) else C_MEOK4)
	if int(it["tier"]) > 0:
		UiKit.draw_diamond(c, r.position + Vector2(7, 7), 3.0 + float(int(it["tier"])), C_JEOK)


func _fmt(n: int) -> String:
	var s: String = str(absi(n))
	var out: String = ""
	var cnt: int = 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		cnt += 1
		if cnt % 3 == 0 and i > 0:
			out = "," + out
	return ("-" if n < 0 else "") + out
