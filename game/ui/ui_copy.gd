class_name UiCopy
extends RefCounted
## UI 문구(카드 한 줄 설명·무당 소개·안내 문장·목표 줄·쉬운 말 사전). 소유: ui.
## 수치가 아니라 표시 문구라 여기 둔다. 근거: design/19 §1~4(쉬운 말·목표 줄), design/04 §3·§4, design/03 무당 소개.

## 무구 기능 한 줄(점지 카드 '새 항목' 설명, plain_ko 가 없을 때). 키 = 기본 무구 ID. 쉬운 말(design/19 §2).
const WEAPON_LINE: Dictionary = {
	"wpn_sinkal": "칼을 던졌다 거둬들인다. 가는 길·오는 길 모두 벤다",
	"wpn_woldo": "몸 둘레를 크게 한 바퀴 휘둘러 벤다",
	"wpn_samjichang": "세 갈래로 찔러 꿰뚫는다",
	"wpn_jakdu": "작두를 들어 내리찍어 땅을 울린다",
	"wpn_sainsageom": "곧은 칼바람이 줄지어 꿰뚫는다. 강한 귀신에 세다",
	"wpn_gakgung": "가장 가까운 귀신을 활로 쏜다",
	"wpn_jangchang": "가는 방향으로 빠르게 연달아 찌른다",
	"wpn_pyeongon": "넓게 후려쳐 밀어낸다",
	"wpn_cheoljillyeo": "지나간 길에 마름쇠를 뿌린다",
	"wpn_hojakdo": "등 뒤로 범의 기세를 내질러 겁을 준다",
	"wpn_bangul": "방울 소리가 둘레로 퍼져 흰 테두리 귀신을 풀어 준다",
	"wpn_buchae": "앞으로 돌풍을 부친다. 흰 테두리 귀신은 끌어온다",
	"wpn_neokjeon": "종이 넋 인형이 둘레를 돈다",
	"wpn_jijeon": "종이돈을 흩뿌려 넋을 달랜다",
	"wpn_gilbe": "가는 길에 흰 베를 깐다",
	"wpn_ssukmul": "정화수를 끼얹어 자리를 씻는다",
	"wpn_sogeum": "둥글게 소금을 뿌린다. 원한을 걷는다",
	"wpn_myeongdu": "거울이 돌며 빛줄기를 쏜다. 어둠에 세다",
	"wpn_janggu": "박마다 '덩!' 사방으로 울린다",
	"wpn_obanggi": "오색 깃발 자리가 힘을 북돋는다",
}

## 무당 소개 한 줄(무당 고르기)
const CHAR_LINE: Dictionary = {
	"char_mansin": "기준이 되는 무당. 붉은 칼과 흰 방울을 고루 쓴다",
	"char_baksu": "월도로 맞받아치는 남무. 맞으면 되갚는다",
	"char_dangol": "장단을 타는 무당. 흰 무기와 흰 길 감싸기에 능하다",
	"char_myeongdu": "동자령이 흰 테두리 귀신을 먼저 귀띔한다. 정밀 사격",
	"char_simbang": "제주 심방. 새 힘을 한 번 더 고를 수 있다",
}

## 쉬운 말 표기층(design/19 §2). 내부 용어·id → 화면 말. UiKit.word(id) 가 읽는다(키 = 영문 id 또는 내부 한글 용어).
## 규칙·내부 id·데이터 키는 바꾸지 않는다. 화면에 나가는 글만 이 표로 바꾼다.
const WORDS: Dictionary = {
	"toechi": "처치", "퇴치": "처치",
	"toechi_verb": "베기",
	"haewon": "풀어 줌", "해원": "풀어 줌",
	"haewon_verb": "풀기",
	"red": "붉은 무기", "붉은 무구": "붉은 무기",
	"white": "흰 무기", "흰 무구": "흰 무기",
	"mugu": "무기", "무구": "무기",
	"pullil": "흰 테두리 귀신", "풀릴 기색": "흰 테두리 귀신",
	"knot_lock": "매듭", "매듭 잠금": "매듭",
	"japgwi": "귀신", "잡귀": "귀신", "원혼": "귀신",
	"elite": "강한 귀신", "정예": "강한 귀신",
	"midboss": "큰 귀신", "중간보스": "큰 귀신",
	"boss": "흑룡",   # 스테이지 1 보스(재설계 M5 O: 옛 '역병 귀신 역려' 말을 뺐다 — 옛 보스는 --boss-id 시험 전용)
	"yeongga": "넋 동무", "영가": "넋 동무", "행렬": "넋 동무 수",
	"cheondo": "넋 동무가 떠남", "천도": "넋 동무가 떠남",
	"gilbe": "흰 길", "길베": "흰 길",
	"ring": "흰 길로 감싸기", "고리 닫기": "흰 길로 감싸기",
	"gildakkeum": "한꺼번에 풀림", "길닦음": "한꺼번에 풀림",
	"sal": "원한", "살": "원한", "살기": "원한",
	"wongwi": "성난 귀신", "원귀": "성난 귀신",
	"giun": "기운", "굿판의 기운": "기운",
	"jeomji": "새 힘 고르기", "점지": "새 힘 고르기",
	"evo_pair": "진화 짝",
	"passive": "아이템", "패시브": "아이템",
	"box": "상자", "길흉 상자": "상자", "넋함": "상자",
	"sinmyeong": "신명!", "신명 오름": "신명!",
	"trial": "신령의 시험", "시련": "신령의 시험",
	"kkeokgi": "싸워 이기기", "꺾기": "싸워 이기기",
	"mosigi": "모셔 드리기", "모시기": "모셔 드리기",
	"wieom": "싸움", "위엄": "싸움",
	"gaho": "모심", "가호": "모심",
	"hwasin": "큰 신령", "화신": "큰 신령",
	"bingui": "신령의 힘", "빙의": "신령의 힘",
	"mi_bingui": "절반 성공", "미완 빙의": "절반 성공",
	"hapil": "신령 모두 내림", "합일": "신령 모두 내림",
	"momju": "내 신령", "몸주신": "내 신령",
	"reroll": "다시 고르기", "다시 묻기": "다시 고르기",
	"geumjul": "흰 줄", "금줄": "흰 줄",
	"neok": "넋", "gongdeok": "공덕",
	"yeopjeon": "엽전", "bokjeon": "엽전", "복전": "엽전",
	"sindang": "신당 강화", "신당 단장": "신당 강화",
	"shop": "무기 상점", "무구 진열장": "무기 상점",
	"uiroe": "특별 의뢰", "재가집 의뢰": "특별 의뢰",
	"dogam": "도감", "넋기록 서고": "도감",
	"naerimgut": "새 무당 열기", "내림굿": "새 무당 열기",
	"gutpan_door": "출발", "굿판 문": "출발",
	"gongmul": "차린 상", "공물상": "차린 상",
}

## 스탯 화면 이름(design/19 §2.4). data/stats.json 의 name_ui 가 정본이고, 이 표는 데이터에 없을 때의 사본.
const STATS: Dictionary = {
	"stat_jeonggi": "체력", "stat_saenggi": "회복", "stat_sinbok": "방어", "stat_jeopsin_hoepi": "회피",
	"stat_myeongjul": "부활", "stat_sinppal": "공격력", "stat_jangdan": "공격 속도", "stat_gyeoldan": "치명타",
	"stat_puri": "풀기 힘", "stat_sinjang": "발사 수", "stat_doryang": "범위", "stat_gise": "탄속",
	"stat_yeongheom": "지속 시간", "stat_domu": "이동 속도", "stat_chohon": "줍기 범위", "stat_haewon_suryeon": "경험치",
	"stat_siju": "엽전 획득", "stat_jeomgwae": "행운", "stat_salgi": "위험도", "stat_haengnyeol": "넋 동무 수",
	"stat_neok_sumyeong": "넋 동무 시간", "stat_gilbe": "흰 길 길이", "stat_gongsu_gyojeong": "다시 고르기",
	"stat_mullim": "건너뛰기", "stat_geumgi": "빼기",
}
## 화면에서 방향을 뒤집어 읽는 스탯('장단 −10%'(쿨다운) → '공격 속도 +10%'). UiKit.stat_invert(id).
const STAT_INVERT: Array[String] = ["stat_jangdan"]

## '지금 할 일' 목표 줄(design/19 §1.3). 행동부터, 어미 '~세요'. HUD(hud.gd _pick_goal)가 우선순위로 하나 고른다.
## 재설계 M3 H: 스테이지 1 이 쓰는 줄은 16자 안팎(한눈에 읽히게) — 설명은 waves 예고 띠·길잡이 힌트가 한다. 괄호 없음.
## 스테이지 1(재설계 M3 J): 목표 줄은 쓸모 있을 때만(처음 몇 초·위험·포위·강철이·보스) — 나머지 때는 그 자리에 '다음 · 사건 0:24' 한 줄.
## 스테이지 1 보스 = 흑룡(검은 용). %s 자리에 보스 이름(UiCopy.eul 로 을/를)을 넣는 문장은 이름을 데이터에서 받는다.
## 왼쪽 아래 힌트 줄(HINT)은 같은 말을 되풀이하지 않는다 — 목표 줄 = 무엇을 할지, 힌트 = 어떻게·왜.
const GOAL: Dictionary = {
	"goal": "%s까지 버티세요",
	"goal2": "그때 검은 용이 내려와요",
	"bonus": "신당의 힘: %s",
	"next_goal": "이번 판 목표: %s",
	"danger": "위험! 무리에서 빠져나가세요",
	"danger_long": "귀신이 적은 쪽으로 걸으세요",
	"trial_low": "물러나세요 — 시험은 져도 괜찮아요",
	"trial_fight": "큰 신령 곁에서 무기로 싸우세요",
	"trial_serve": "작은 넋들을 문으로 모셔 오세요",
	"trial_any": "큰 신령과 싸우거나 넋을 모시세요",
	"trial_soon": "곧 신령의 시험 — 빛나는 원으로 가세요",
	"sal_near": "원한이 차요 — 흰 무기로 풀어 늦추세요",
	"midboss": "%s — 쓰러뜨리거나 풀어 주세요",
	"midboss_s1": "%s 쓰러뜨리세요",
	"ring_out": "금빛 틈으로 나가세요",
	"boss_han": "흰 매듭을 밟아 풀어 주세요",
	"boss_han_n": "흰 매듭 밟기 %d/%d",
	"boss_sal": "%s 쓰러뜨리세요",
	"settle": "저승사자가 와요 · 버티세요",
	"walk": "걷기만 하면 저절로 싸워요",
	"white": "흰 테두리 귀신에게 다가가세요",
	"yeongga": "흰 테두리를 더 풀어 넋 동무를 모으세요",
	"ring": "걸어온 흰 길로 귀신을 한 바퀴 감싸세요",
	"grow": "구슬을 모아 무기를 키우세요",
	"next_trial": "버티세요 · 다음 시험 %s",
	"last_stand": "버티세요 · %s 흑룡이 와요",
	"elite": "강한 귀신을 잡아 상자를 얻으세요",
	"to_hapil": "버티며 신령을 모으세요 · 18:00 모두 내려와요",
	"hapil": "신령과 함께 마지막 공세를 버티세요",
	"to_hapil_solo": "버티세요 · 18:00 마지막 공세가 와요",
	"hapil_solo": "홀로 마지막 공세를 버티세요",
	"gongmul": "차린 상(공물상)을 흰 길로 감싸세요",
	"boss_soon": "곧 %s 내려와요 — 준비하세요",
	"box_first": "상자를 주우면 무기가 강해져요",
	"box_evo": "상자를 주우면 무기가 진화해요",
	# 스테이지 1 신령의 시험(재설계 M6): 글 칸에 올리는 [제목 · 할 일] 짝. 신령 이름은 iga() 로 조사를 맞춘다(deities/trial_hud.gd)
	"st_omen": "%s 내려온다",
	"st_omen_do": "곧 신령의 시험이 시작돼요",
	"st_rule": "신령의 시험",
	"st_rule_do": "두 막대 중 하나만 채우면 통과",
	"st_low": "위험!",
	"st_low_do": "물러나세요 · 쓰러지면 시험에 져요",
	# 이긴 뒤 얻은 것 한 줄('시험 통과'는 이긴 순간 안내판 큰 글자가 말한다). 상은 판이 끝나 정산할 때 들어온다.
	"st_pass": "%s 끝까지 함께해요",
	"st_pass_do": "판이 끝나면 %s +%s",
	"st_pass_do0": "이번 판 내내 도와줘요",
	"st_fail": "시험 실패",
	"st_fail_time": "시간이 다 됐어요 · 굿판은 이어져요",
	"st_fail_down": "괜찮아요 · 굿판은 이어져요",
	"st_with": "%s 함께",
	"next_soon": "곧",          # '다음 · 신령의 시험 곧' — 시각이 됐는데 강한 귀신이 남아 시험이 기다리는 동안
}

## 글 칸(재설계 M5 반복 2 H, waves/wave_presenter 슬롯) 문구: 사건 id → [제목(빈 글이면 데이터 제목), 할 일 한 마디]. 한 문장, 쉬운 말, 14자까지.
## 데이터(waves_stage1.telegraph)의 긴 글은 옛 배치(연습 굿판)가 쓴다. 제목은 시계 밑 '다음' 칸의 이름과 같은 말로 맞춘다.
const SLOT: Dictionary = {
	"evt_ttemolli": ["귀신 떼", "옆으로 비켜서세요"],
	"evt_ewossagi": ["포위", "금빛 틈으로 나가세요"],
	"elite": ["강한 귀신", "잡으면 상자가 나와요"],
	"chest_ghost": ["빛나는 귀신", "잡으면 상자가 나와요"],
	"midboss": ["용이 보낸 강철이", ""],
	"midboss_exit": ["강철이가 물러났다", ""],
	# 9:30 이야기 줄이 이미 "용이 온다"고 했다 — 9:45 에는 지금 화면에 벌어지는 일(넋이 모두 모여듦)과 할 일만
	"pre_clear": ["남은 넋이 모여든다", "흑룡과 싸울 채비를 하세요"],
}
## 떼몰이가 이어질 때(7:00 세 번) 오는 쪽: 왼·오·위·아래
const MARCH_FROM: Array[String] = ["이번엔 왼쪽에서 와요", "이번엔 오른쪽에서 와요", "이번엔 위에서 와요", "이번엔 아래에서 와요"]
## 강철이 예고의 할 일 한 마디: 그 상자가 정말 진화를 주는가(hud.box_evolves)에 따라
const MB_WIN_EVO: String = "이기면 무기가 진화해요"
const ELITE_EVO: String = "잡으면 무기가 진화해요"      # 8:00 강한 귀신 — 그 상자가 정말 진화를 줄 때만
const MB_WIN_BOX: String = "이기면 큰 상자가 나와요"
const MB_LEFT_BOX: String = "두고 간 상자를 주우세요"
## HUD 할 일(GOAL id) → 글 칸 [제목, 할 일]. "%s" = 그때의 할 일 글(시각·이름이 든 것). 없는 id 는 칸에 올리지 않는다.
const GOAL_SLOT: Dictionary = {
	"goal": ["%s", "그때 검은 용이 내려와요"],
	"bonus": ["%s", ""],
	"next_goal": ["%s", ""],
	"danger": ["위험!", "무리에서 빠져나가세요"],
	"danger_long": ["위험!", "귀신 적은 쪽으로 가세요"],
	"danger_dragon": ["위험!", "자홍빛 밖으로 나가세요"],
	"danger_long_dragon": ["위험!", "용 몸에서 떨어지세요"],
	"settle": ["저승사자가 와요", "끝까지 버티세요"],
	"ring_out": ["포위", "금빛 틈으로 나가세요"],
	"boss_han": ["%s", ""],
	"box_first": ["상자가 나왔다", "주우면 무기가 강해져요"],
	"box_evo": ["상자가 나왔다", "주우면 무기가 진화해요"],
}
## 진화 준비(Lv8 + 짝): 준비된 순간 칸에 한 번 + 무기 칸 오른쪽 작은 표(EVO_TAG)가 진화할 때까지 남는다.
const EVO_READY_SLOT: Array[String] = ["%s 진화 준비", "강철이를 이기면 진화해요"]
const EVO_READY_SLOT_BOX: Array[String] = ["%s 진화 준비", "다음 상자를 열면 진화해요"]
const EVO_TAG: String = "진화 준비"
const EVO_TAG_MB: String = "강철이 %d:%02d"
const EVO_TAG_FIGHT: String = "강철이 잡기"
const EVO_TAG_PICK: String = "상자 줍기"
const EVO_TAG_ELITE: String = "강한 귀신 %d:%02d"
const EVO_TAG_ELITE_FIGHT: String = "강한 귀신 잡기"
## 길잡이 힌트(HINT id) → 글 칸 [제목, 할 일]. 긴 HINT 글은 연습 굿판·옛 배치가 쓴다.
const HINT_SLOT: Dictionary = {
	"move": ["WASD·방향키로 걸으세요", "무기는 저절로 싸워요"],
	"move_touch": ["눌러 끌면 걸어요", "무기는 저절로 싸워요"],
	"orbs": ["구슬을 주우세요", "모으면 곧 새 힘을 골라요"],
	"white_grant": ["새 무기 %s", "흰 테두리 귀신을 풀어요"],
	"pullil": ["흰 테두리 귀신", "방울 곁에 두면 풀려요"],
	"need_white": ["흰 무기가 필요해요", "새 힘에서 ○를 고르세요"],
	"ring": ["흰 길 감싸기", "점선 끝 매듭을 밟으세요"],
	"ring_walk": ["흰 길 감싸기", "귀신 둘레를 빙 도세요"],
	"ring_retry": ["흰 길 감싸기", "처음 흰 길로 돌아오세요"],
	"ring_done": ["한꺼번에 풀림", "감싼 귀신이 모두 풀려요"],
}

## 스테이지 1 보스 이름(데이터 waves_stage1.boss.name_ko · hud.boss_name_ko 가 없을 때).
const BOSS_NAME: String = "흑룡"
## 진행 바 이름표(데이터 hud.bar_label_ko 가 없을 때) · '다음' 한 줄(%s 이름, %s 남은 시간 m:ss)
const BAR_LABEL: String = "용이 내려오기까지"
const NEXT_FMT: String = "다음 · %s %s"
## 진행 바 표지 이름(데이터 hud_marks[].label 이 없을 때). 키 = HudTimeline.KIND_NAME.
const MARK_LABEL: Dictionary = {
	"chest": "상자 귀신",
	"swarm": "귀신 떼",
	"elite": "강한 귀신",
	"ring": "포위",
	"midboss": "강철이",
	"talisman": "귀신 쫓는 부적",
	"vacuum": "구슬 모으기",
	"dragon": "흑룡",
	"fire": "용의 불씨",
	"omen": "용의 기척",
}

## 이야기 카드(실전 00:01, design/19 §1.1·§3 → 재설계 03 §0). 데이터 banners 에 0:06 전 글이 있으면 띄우지 않는다.
## 셋째 줄(작게)은 Save.current_request_line() 이 있으면 그것.
const STORY_TITLE: String = "어머니의 넋을 찾아서"
const STORY_LINE: String = "10분 버티면 검은 용이 내려와요"

## 쉼 메뉴 규칙 3줄(design/19 §4.7-4)
const PAUSE_RULES: Array[String] = [
	"◆ 붉은 무기 = 베어 처치 (엽전)",
	"○ 흰 테두리 귀신 = 흰 무기로 풀어 넋 동무로 (넋)",
	"흰 길로 한 바퀴 감싸면 안쪽이 한꺼번에 풀린다",
]

## 온보딩 문장(첫 런 길잡이 순서). 쉬운 말(design/19 §2), 어미 '~요'. 목표 줄(GOAL)과 같은 말을 하지 않는다.
## 용어(화면 전체 통일): ◆ 붉은 무기 = 베어 처치 · ○ 흰 무기 = 풀어 줌 · 흰 길 · 흰 테두리 귀신 · 넋 동무 · 한꺼번에 풀림
const HINT: Dictionary = {
	"move": "WASD·방향키로 걸으며 귀신을 피해요",
	"orbs": "구슬을 주우세요 — 모으면 곧 새 힘을 골라요",
	"pullil": "○ 흰 테두리 귀신은 방울 곁에 두면 저절로 풀려요",
	"white_grant": "흰 무기 %s 받았어요",
	"first_haewon": "풀어 줌! 풀린 넋은 넋 동무가 되어 대신 맞아 줘요",
	"ring": "점선 끝 매듭을 밟으면 감싸기가 닫혀요 — 안쪽이 한꺼번에 풀려요",
	"ring_walk": "흰 테두리 귀신 둘레를 동그랗게 걸어 보세요 — 안쪽이 한꺼번에 풀려요",
	"ring_retry": "다시 해 보세요 — 한 바퀴 돌아 처음 밟은 흰 길로 돌아오면 닫혀요",
	"ring_done": "한꺼번에 풀림! 감싼 안쪽 흰 테두리가 모두 풀렸어요",
	"ring_done_first": "한꺼번에 풀림! 풀린 넋은 넋 동무가 되어 대신 맞아 줘요",
	"ring_done_empty": "한꺼번에 풀림! 감싼 안쪽 흰 테두리는 한꺼번에 풀려요",
	"trial_warn": "왼쪽·오른쪽 원 중 모실 신령 쪽으로 걸어가세요",
	"trial_choose": "들어가는 원이 곧 선택이에요",
	"trial_faces": "◆ 싸움이나 ○ 모심 — 먼저 가득 찬 쪽 힘을 받아요",
	"sal": "원한이 차면 성난 귀신이 와요 — 흰 무기로 풀면 늦춰요",
	"wongwi": "벤 귀신이 원한을 모아 성난 귀신으로 돌아왔어요",
	"need_white": "○ 흰 무기가 있어야 풀 수 있어요 — 새 힘 고르기에서 ○ 를 고르세요",
	"jeomji": "하나를 고르세요 · ◆ 붉은 무기는 베기, ○ 흰 무기는 풀기",
	"sinmyeong": "신명! 흰 길 감싸기가 더 쉽게 닫혀요",
	"giun": "↑ 풀어 준 만큼 흰 칸, 벤 만큼 검은 칸 — 끝에 오는 보스 모습이 바뀌어요",
	"daesin": "넋 동무가 대신 맞고 떠났어요 — 많이 풀수록 방패가 두꺼워요",
	"eoduk_1": "쳐다볼수록 커진다… 어둑시니",
	"eoduk_2": "어둑시니는 붉은 무기로 칠수록 커져요 — 등을 돌려 걸으면 사라져요",
	"midboss": "쓰러뜨리면 상자와 엽전, 풀면 따르던 넋까지 함께 — 위 막대 시간 안에",
	"midboss_pullil": "흰 테 — 이제 ○ 흰 무기로 풀 수 있어요",
	"evo_ready": "진화 준비! 강한 귀신이 남긴 상자를 열면 무기가 진화해요",
	"box_first": "벤 귀신은 상자, 풀어 준 귀신은 넋함을 남겨요",
}

## 연속 굿 추임새(hud_combo, 20/40/80/150)
const CHUIMSAE_HAEWON: Array[String] = ["얼씨구", "좋다", "잘한다", "그렇지!"]
const CHUIMSAE_TOECHI: Array[String] = ["물렀거라!", "썩 물렀거라!", "훠이, 물렀거라!", "잡귀잡신은 썩 물렀거라!"]

## 첫 세 판 '다음 굿판의 길' 카드(onboarding_hints.death_cards_first3)
const DEATH_TIP_LOW_HAEWON: String = "흰 무기로 풀어 주면 넋 동무가 대신 맞아 줘요"
const DEATH_TIP_HIGH_HAEWON: String = "붉은 무기로 베면 원혼 구슬이 온전히 모여요 — 빨리 강해져요"
const DEATH_TIP_NO_RING: String = "걸어온 흰 길을 다시 밟아 귀신을 한 바퀴 감싸 보세요"
const DEATH_TIP_FEW_WEAPONS: String = "새 힘 고르기에서 새 무기를 받아 칸을 채우세요"
## 옛 보스(한형 흰 매듭이 있는 보스, --boss-id 시험 전용) 시간 초과 도움말. 흑룡 판은 result.gd 가 waves_stage1.hud.result_tip_timeout_dragon_ko 를 쓴다.
const DEATH_TIP_TIMEOUT: String = "흰 매듭이 뜨면 그 자리로 가 밟아 풀어 주세요"

## 보스 직전 예고: 지금 기운(넋 비율 N)이 부를 보스의 얼굴(한형 N≥0.55 · 살형 ≤0.45). design/19 §4.5.
## 얼굴이 있는 옛 보스(--boss-id 시험) 전용 — 스테이지 1 보스 흑룡은 얼굴이 없어 guide.gd 가 이 줄을 띄우지 않는다(재설계 M4).
## 재설계 M3 H: 공수 레인 한 줄이라 16자 안팎.
const BOSS_FORM_HAN: String = "마지막 귀신이 한의 얼굴로 와요"
const BOSS_FORM_SAL: String = "마지막 귀신이 살의 얼굴로 와요"
const BOSS_FORM_MID: String = "마지막 귀신의 얼굴은 아직 몰라요"


static func weapon_line(id: String) -> String:
	var base: String = id.split("__")[0]
	if WEAPON_LINE.has(base):
		return String(WEAPON_LINE[base])
	return String(Data.weapon(id).get("archetype", ""))


## 받침에 따라 을/를(마지막 글자가 한글이 아니면 '를')
static func eul(word: String) -> String:
	if word == "":
		return word
	var c: int = word.unicode_at(word.length() - 1)
	if c >= 0xAC00 and c <= 0xD7A3 and (c - 0xAC00) % 28 != 0:
		return word + "을"
	return word + "를"


## 받침에 따라 이/가(마지막 글자가 한글이 아니면 '가')
static func iga(word: String) -> String:
	if word == "":
		return word
	var c: int = word.unicode_at(word.length() - 1)
	if c >= 0xAC00 and c <= 0xD7A3 and (c - 0xAC00) % 28 != 0:
		return word + "이"
	return word + "가"


static func char_line(id: String) -> String:
	return String(CHAR_LINE.get(id, ""))
