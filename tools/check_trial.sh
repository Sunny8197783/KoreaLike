#!/usr/bin/env bash
# 신령의 시험(스테이지 1, 재설계 M6 docs/redesign/09 §3) 헤드리스 검사.
#   여섯 신령 × 싸움 봇(이김, 위엄) · 모심 봇(이김, 가호) · 가만히 봇(시간이 다 되어 짐)
#   + 쓰러짐(피해를 크게 키워 '쓰러짐'으로 짐 → 체력 30%, 판은 이어짐, 부활을 쓰지 않음)
#   + 흑룡이 굿판 시계 10:00 에 온다(시험 동안 시계가 멈춤) + 같은 시드면 ×1 과 ×10 배속의 결과가 같다 + 오류 0.
# 사용: bash tools/check_trial.sh   (환경: GODOT, PROJ=<game 폴더>, OUT=<로그 폴더>, TAG=<프로필·로그 꼬리>, JOBS=동시 실행 수(기본 3))
# 끝 줄: 성공이면 "trial_check OK", 실패면 "ERROR: ..." 줄들과 종료 코드 1.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT="${GODOT:-/c/Users/김태양/Desktop/Godot_v4.7.2-stable_win64_console.exe}"
PROJ="${PROJ:-$ROOT/game}"
TAG="${TAG:-}"
OUT="${OUT:-$PROJ/captures/check_trial${TAG:+_$TAG}}"
JOBS="${JOBS:-3}"
mkdir -p "$OUT"
UDG="${APPDATA:-$HOME/AppData/Roaming}/Godot/app_userdata/넋길- 해원굿"
DEITIES="sansin yongwang chilseong janggun barigongju jeseok_daegam"
FAIL=0
err() { echo "ERROR: $*"; FAIL=1; }

# run1 <이름> <quit-at 초> [인자...] → $OUT/<이름>.log. 실행마다 새 프로필(끝나면 지운다).
run1() {
	local n="$1" q="$2"; shift 2
	local p="ct${TAG:+_$TAG}_$n"; p="${p//[^A-Za-z0-9_]/_}"
	rm -f "$UDG/save_profile_$p.json" "$UDG/save_profile_$p.json.bak"
	"$GODOT" --headless --path "$PROJ" --fixed-fps 60 --quit-after 400000 -- --autotest --quit-at="$q" --result-hold=1.0 --profile="$p" "$@" > "$OUT/$n.log" 2>&1
	rm -f "$UDG/save_profile_$p.json" "$UDG/save_profile_$p.json.bak"
}
# 동시에 JOBS 개까지
par() {
	while [ "$(jobs -rp | wc -l)" -ge "$JOBS" ]; do wait -n; done
	run1 "$@" &
}
line() { grep -hoE "stage_trial (win|fail) .*" "$OUT/$1.log" | head -1; }

echo "== trial_check: runs → $OUT"
for d in $DEITIES; do
	par "fight_$d" 215 --seed=1 --bot-pick=pair --speed=10 --st-deity="deity_$d" --bot-trial=fight
	par "task_$d" 215 --seed=1 --bot-pick=pair --speed=10 --st-deity="deity_$d" --bot-trial=task
	par "idle_$d" 215 --seed=1 --bot-pick=pair --speed=10 --st-deity="deity_$d" --bot-trial=idle
done
# 쓰러짐: 피하지 않는 가만히 봇 + 신령 피해 ×8
par down 215 --seed=2 --bot-pick=pair --speed=10 --st-deity=deity_janggun --bot-trial=idle --bot-react=9 --q-set="waves_stage1:stage_trial.dmg_mult=8"
# 흑룡이 10:00 에(시험 동안 굿판 시계가 멈춘다)
par dragon 640 --seed=2 --bot-pick=pair --speed=10 --st-deity=deity_sansin
# 결정론: ×1 과 ×10
par det1 200 --seed=3 --bot-pick=random --speed=1 --st-deity=deity_yongwang
par det10 200 --seed=3 --bot-pick=random --speed=10 --st-deity=deity_yongwang
wait

for d in $DEITIES; do
	l=$(line "fight_$d"); echo "fight $d | $l"
	echo "$l" | grep -q "^stage_trial win deity=deity_$d face=wieom" || err "fight_$d: 싸움 봇이 위엄으로 이기지 못함 ($l)"
	l=$(line "task_$d"); echo "task  $d | $l"
	echo "$l" | grep -q "^stage_trial win deity=deity_$d face=gaho" || err "task_$d: 모심 봇이 가호로 이기지 못함 ($l)"
	l=$(line "idle_$d"); echo "idle  $d | $l"
	echo "$l" | grep -q "^stage_trial fail deity=deity_$d why=timeout" || err "idle_$d: 가만히 봇이 시간이 다 되어 지지 않음 ($l)"
	grep -q "stage_trial done failed=" "$OUT/fight_$d.log" || err "fight_$d: 무대가 걷히지 않음(stage_trial done 없음)"
done
l=$(line down); echo "down  | $l"
# 남는 체력 = 최대 체력 × fail_hp_ratio(0.3) — 최대 체력이 바뀌어도 맞게 비율로 본다
hp_now=$(echo "$l" | sed -n 's/.* hp=\([0-9]*\)\/\([0-9]*\) .*/\1/p'); hp_max=$(echo "$l" | sed -n 's/.* hp=\([0-9]*\)\/\([0-9]*\) .*/\2/p')
if ! echo "$l" | grep -qE "^stage_trial fail .*why=down" || [ -z "$hp_max" ] || [ $(( hp_now * 10 - hp_max * 3 )) -gt 10 ] || [ $(( hp_max * 3 - hp_now * 10 )) -gt 10 ]; then
	err "down: 쓰러짐으로 지고 체력 30% 가 아님 ($l)"
fi
# 쓰러짐은 죽음이 아니다: 진 순간부터 무대가 걷힐 때까지 죽음·봇 되살림 줄이 없고, 판이 이어진다(그 뒤 30% 체력으로 귀신에게 지는 것은 보통 판)
if sed -n '/stage_trial fail/,/stage_trial done/p' "$OUT/down.log" | grep -qE "\[autotest\] (bot_revive|player_died)"; then err "down: 시험에서 쓰러질 때 죽음/되살림이 일어남"; fi
sed -n '/stage_trial done/,$p' "$OUT/down.log" | grep -q "^\[autotest\] t=" || err "down: 진 뒤 판이 이어지지 않음"
grep -q "stage_trial done failed=true" "$OUT/down.log" || err "down: 진 뒤 무대가 걷히지 않음"
grep -q "^\[waves\] 10:00 silence" "$OUT/dragon.log" || err "dragon: 굿판 시계 10:00 에 흑룡 정적이 오지 않음"
grep -qE "^\[waves\] 10:0[0-9] boss boss_heukryong" "$OUT/dragon.log" || err "dragon: 흑룡이 나오지 않음"
grep -q "stage_trial done" "$OUT/dragon.log" || err "dragon: 시험이 열리지 않음"
grep -hE "^\[waves\] 10:0[0-9] (silence|boss)|stage_trial done" "$OUT/dragon.log" | head -3
a=$(grep -hE "stage_trial (win|fail)|^\[trial\] resolve" "$OUT/det1.log" | head -2)
b=$(grep -hE "stage_trial (win|fail)|^\[trial\] resolve" "$OUT/det10.log" | head -2)
echo "det x1  | $(echo "$a" | head -1)"
echo "det x10 | $(echo "$b" | head -1)"
[ -n "$a" ] && [ "$a" == "$b" ] || err "determinism: ×1 과 ×10 결과가 다름"
bad=$(grep -lE "SCRIPT ERROR|Parse Error|^ERROR" "$OUT"/*.log 2>/dev/null)
if [ -n "$bad" ]; then
	for f in $bad; do err "$(basename "$f"): $(grep -hE "SCRIPT ERROR|Parse Error|^ERROR" "$f" | head -2 | tr '\n' ' ')"; done
fi
if [ "$FAIL" -ne 0 ]; then
	exit 1
fi
echo "trial_check OK"
