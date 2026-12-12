extends RefCounted
## 연습 굿판 문구(design/17 §5.3). 소유: tutorial_run.
## 규칙: 목표 줄 1줄(24자 안팎), 보조 줄 최대 2줄("\n"), 한 번에 새 이름 하나. 캐논 용어(design/01) 그대로.
## {gilbe} = 길베 초(combat_core.gilbe.duration_base → GilbeTrail.duration()), {sumyeong} = 영가 수명(stat_neok_sumyeong).
## 하드코딩 수치를 쓰지 않게 디렉터가 format 으로 채운다.

const L4: String = "막히면 Esc → 이 단계 건너뛰기"

## 폰(터치)일 때 키보드 안내를 터치 안내로 바꾼다(autoload/touch_ui.gd).
const TOUCH_SWAP: Dictionary = {
	"막히면 Esc → 이 단계 건너뛰기": "막히면 오른쪽 위 ‖ → 이 단계 건너뛰기",
	"WASD·방향키 / 왼쪽 스틱 — 하는 일은 걷기 하나뿐입니다": "화면을 누른 채 끌면 걷습니다 — 하는 일은 걷기 하나뿐입니다",
	"키를 누르고 있으면 무당이 걷습니다": "화면을 누른 채 손가락을 끌면 무당이 걷습니다",
	"Enter / A 로 넘깁니다": "화면을 탭해 넘깁니다",
	"Enter / A 다음": "탭하면 다음",
}


static func touchify(s: String) -> String:
	return String(TOUCH_SWAP.get(s, s)) if TouchUi.touch_mode else s


## 단계 문구. 시험·성난 귀신의 마침 줄은 스테이지 깃발(waves_stage1.trials_enabled·wongwi_return_enabled)에 맞춰
## 그때그때 만든다 — 예전엔 '첫 굿판에는 오지 않습니다'가 글로 박혀 있어 깃발을 켜면 거짓말이 됐다(재설계 M5 반복 2 S).
static var STEPS: Dictionary:
	get:
		return _steps()


static func _steps() -> Dictionary:
	var out: Dictionary = RAW.duplicate()               # 얕은 사본(단계 사전 둘만 바꿔 끼운다). 단계가 바뀔 때만 불린다
	var tr: Dictionary = (RAW[&"trial"] as Dictionary).duplicate()
	tr["after"] = AFTER_TRIAL_ON if _flag("trials_enabled") else AFTER_TRIAL_OFF
	out[&"trial"] = tr
	var sal: Dictionary = (RAW[&"sal"] as Dictionary).duplicate()
	sal["after"] = AFTER_SAL_ON if _flag("wongwi_return_enabled") else AFTER_SAL_OFF
	out[&"sal"] = sal
	return out


static func _flag(key: String) -> bool:
	var v: Variant = Data.get_value("waves_stage1", key, true)
	return bool(v) if v != null else true


const AFTER_TRIAL_ON: String = "신령의 시험은 ◆ 싸워 이기거나 ○ 모셔 드리거나 — 굿판에서도 이렇게 옵니다"
const AFTER_TRIAL_OFF: String = "신령의 시험은 ◆ 싸워 이기거나 ○ 모셔 드리거나. 첫 굿판에는 오지 않습니다"
const AFTER_SAL_ON: String = "원한이 쌓이면 굿판에도 성난 귀신이 옵니다 — 베어도 풀어 줘도 끝까지 갈 수 있습니다"
const AFTER_SAL_OFF: String = "성난 귀신은 첫 굿판에는 오지 않습니다 — 베어도 풀어 줘도 끝까지 갈 수 있습니다"

const RAW: Dictionary = {
	&"move": {
		"goal": "걸어 보세요",
		"sub": "WASD·방향키 / 왼쪽 스틱 — 하는 일은 걷기 하나뿐입니다",
		"help": {1: "키를 누르고 있으면 무당이 걷습니다"},
		"label": "걷기", "hanja": "",
		"after": "걸은 자리에 흰 길이 남습니다",
	},
	&"beat": {
		"goal": "귀신 쪽으로 걸어가세요 — 무기는 저절로 칩니다",
		"sub": "◆ 붉은 칼이 박자마다 날아갑니다.\n위 '연습' 글자 옆 ◆ 깜박임이 박자입니다",
		"help": {1: "화살표 쪽 귀신에게 다가가세요", 2: "귀신을 곁에 다시 불렀습니다 — 가만히 있어도 칩니다",
			3: "조금만 더 — 셋을 처치하면 됩니다"},
		"label": "◆ 처치", "hanja": "퇴치",
		"after": "처치한 귀신은 구슬을 남깁니다 — 가까이 가면 빨려 옵니다",
	},
	&"cut": {
		"goal": "붉은 칼로 쳐 보세요 — 흰 테두리가 생길 때까지",
		"sub": "약해진 귀신은 얼굴이 돌아오고 흰 테두리가 생깁니다.\n흰 테두리 = 이제 풀어 줄 수 있다",
		"help": {1: "귀신 곁에 서 있으면 칼이 저절로 칩니다", 2: "귀신을 곁에 다시 불렀습니다",
			3: "흰 테두리 둘이면 됩니다"},
		"label": "흰 테두리", "hanja": "",
		"after": "흰 테두리 귀신은 붉은 칼로 없앨 수 없습니다 — 풀어 줘야 합니다",
	},
	&"ring": {
		"goal": "흰 길로 흰 테두리 무리를 한 바퀴 감싸세요",
		"sub": "걸어온 자리에 흰 길이 {gilbe}초 남습니다.\n처음 밟은 흰 길로 돌아오면 한 바퀴가 닫힙니다",
		"help": {1: "점을 차례로 밟아 동그랗게 걸어 보세요", 2: "흰 점을 따라 한 바퀴 걸어 보세요",
			3: "작은 바퀴라도 닫으면 됩니다"},
		"label": "○ 한꺼번에 풀림", "hanja": "길닦음",
		"after": "풀린 넋은 넋 동무가 되어 뒤를 따릅니다",
	},
	&"white": {
		"goal": "흰 테두리 귀신 곁으로 걸어가세요 — 방울이 풀어 줍니다",
		"sub": "○ 흰 무기는 흰 테두리 귀신을 풀어 줍니다.\n방울 소리는 몸 둘레에 닿습니다",
		"help": {1: "점선 원 안에 흰 테두리 귀신이 들도록 서 보세요", 2: "흰 테두리 귀신을 곁에 불렀습니다",
			3: "둘을 풀어 주면 됩니다"},
		"label": "○ 풀어 줌", "hanja": "해원",
		"after": "붉은 무기로 베고, 흰 무기로 풉니다",
	},
	&"yeongga": {
		"goal": "곁을 따라 걷는 넋들 — 넋 동무입니다",
		"sub": "넋 동무는 {sumyeong}초 함께 걸으며 곁의 귀신을 막아 줍니다.\n그리고 저승길로 떠납니다",
		"help": {1: "흰 테두리 귀신을 곁에 불렀습니다 — 방울로 풀어 보세요", 3: "넋 동무를 잠시 지켜보세요"},
		"label": "넋 동무", "hanja": "영가",
		"after": "넋 동무가 많으면 대신 맞아 주기도 합니다",
	},
	&"jeomji": {
		"goal": "구슬을 주우세요",
		"sub": "구슬이 차면 새 힘 고르기 — 카드 하나를 고릅니다",
		"open_goal": "◆ 붉은 = 베어 처치 · ○ 흰 = 풀어 줌 — 하나를 고르세요",
		"open_sub": "카드 맨 아래 '진화 짝'을 함께 키우면 무기가 진화합니다",
		"help": {1: "화살표 쪽 구슬로 걸어가세요", 2: "구슬을 모두 끌어왔습니다"},
		"label": "새 힘 고르기", "hanja": "점지",
		"after": "무기 칸은 여섯. 붉은 것과 흰 것을 고루 채우세요",
	},
	&"trial": {
		"goal": "곧 신령의 시험이 옵니다",
		"sub": "신령 둘이 원으로 내려옵니다",
		"descend_goal": "두 원 중 하나로 걸어 들어가세요",
		"descend_sub": "들어가는 원이 곧 선택입니다 — 모실 신령을 고릅니다",
		"trial_goal": "◆ 큰 신령 곁에서 싸우기 · ○ 안내판 과제로 모시기",
		"trial_sub": "먼저 찬 쪽의 힘을 받습니다 — ◆ 싸움 또는 ○ 모심",
		"trial_alt": ["큰 신령 곁에 서면 무기가 저절로 칩니다", "위 안내판의 과제를 따라 해 보세요"],
		"jeomji_goal": "신령의 힘을 하나 고르세요",
		"jeomji_sub": "받은 힘은 이번 판 끝까지 갑니다",
		"after_goal": "신령의 힘을 받았습니다",
		"label_wieom": "◆ 싸워 이김", "hanja_wieom": "위엄",
		"label_gaho": "○ 모셔 드림", "hanja_gaho": "가호",
		"label": "◆ 싸워 이김", "hanja": "위엄",
		# 재설계 M5 O: 스테이지 1(흑룡 판)은 시련이 꺼져 있다 — '실전에서는 네 번 옵니다'는 틀린 약속이라 뺐다
		"after": "",                     # _steps() 가 깃발에 맞춰 채운다
	},
	&"sal": {
		"goal": "귀신 무리를 붉은 칼로 처치하세요",
		"sub": "처치한 자리에 검은 원한 알갱이가 남습니다.\n원한이 쌓이면 성난 귀신이 됩니다",
		"b_goal": "성난 귀신이 돌아왔습니다 — 처치하거나 풀어 주세요",
		"b_sub": "베기는 빠르지만, 원한이 쌓이면 성난 귀신으로 돌아옵니다.\n알갱이를 밟아 거두거나, 흰 길로 감싸 씻을 수 있습니다",
		"help": {1: "화살표 쪽 성난 귀신에게 다가가세요", 3: "성난 귀신이 물러갔습니다"},
		"label": "원한 · 성난 귀신", "hanja": "살 · 원귀",
		# 재설계 M5 O: 스테이지 1 은 성난 귀신(원귀 회귀)·기운 바가 꺼져 있다(waves_stage1.wongwi_return_enabled) — 옛 '20:00 역려의 얼굴' 줄을 바꿈
		"after": "",                     # _steps() 가 깃발에 맞춰 채운다
	},
	&"settle": {
		"goal": "굿의 끝 — 얻은 것과 신당",
		"sub": "Enter / A 로 넘깁니다",
		"help": {},
		"label": "얻은 것 · 신당", "hanja": "",
		"after": "",
	},
}

## 정산 단계 멈춤 카드(design/17 §5.3 단계 10). sfx 는 쪽을 넘길 때 HUD 가 울릴 소리(선택 키).
## 재설계 M5 O: 첫 쪽 = 실전의 끝(10분 → 흑룡 → 어머니의 넋, docs/redesign/03 §0). 시각·이름은 판 데이터(waves_stage1)에서.
## 옛 첫 쪽(20분 → 역병 귀신 역려 → 저승사자)은 스테이지 1 이야기가 아니다.
static func settle_card() -> Dictionary:
	var bt: float = Data.num("waves_stage1", "boss_time_sec", 600.0)
	var bn: String = String(Data.get_value("waves_stage1", "boss.name_ko", UiCopy.BOSS_NAME))
	return {
		"pages": [
			{"title": "%s — 어머니의 넋을 삼킨 용" % bn,
				"lines": ["%d분을 버티면 %s 다시 내려옵니다." % [int(roundf(bt / 60.0)), UiCopy.iga(bn)],
					"%s 쓰러뜨려 풀어 보내면 어머니의 넋이 돌아옵니다." % UiCopy.eul(bn),
					"쓰러져도 얻은 것은 남습니다."],
				"image": "res://ui/art/intro/intro_jeoseunggil.png", "sfx": "sfx_dragon_roar_far"},
			{"title": "신당",
				"lines": ["풀어 준 넋은 공덕으로, 모은 엽전은 그대로 신당에 남습니다.",
					"신당에서 힘을 키우고 새 무기·새 무당을 열어 다음 굿을 엽니다."],
				"image": "res://ui/art/intro/intro_sindang.png", "sfx": "sfx_ui_nav"},
		],
		"confirm": "Enter / A 다음",
	}
