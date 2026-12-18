#!/usr/bin/env bash
# 신령의 무대(재설계 M6, docs/redesign/09 §3) 헤드리스 검사: 여섯 신령의 무대가 열리고 걷히는지, 소리가 평소로 돌아오는지.
#   1) 여섯 신령 × 이기는 판(--trial-at=62): [arena] warm/open/close, [amb] arena on/off + 평소 바탕(pitch 1.00),
#      [music] trial stem on/off, 무대 비용(프레임 평균 µs) 상한
#   2) 진 시험(바리공주, 시험 6초): close result=fail, 신령 악기가 남지 않음(kept=false), 바탕이 평소로
#   3) 시험 도중 판이 끝남(바리공주, 72초 사망): [arena] run ended mid-trial, 악기 거둠, 결과 화면 바탕 pitch 1.00
#   모든 판: 스크립트·셰이더·파싱 오류 0.
# 사용:
#   bash tools/check_arena.sh
#   GODOT=/path/to/godot PROJ=/abs/game OUT=/abs/out TAG=mytag bash tools/check_arena.sh
#   (TAG = 로그 이름·프로필 이름 앞머리. 동시에 돌릴 때 서로 다르게. JOBS = 동시에 띄우는 Godot 수 1..3, 기본 3.)
# 출력: 실패마다 "ERROR: ..." 한 줄, 모두 통과하면 마지막 줄 "arena_check OK". 종료 코드 0 = 통과, 1 = 실패.
# Godot 는 한 번에 3개까지만 띄운다. 프로필 파일은 이 검사가 만든 이름만 정확히 지운다.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT="${GODOT:-/c/Users/김태양/Desktop/Godot_v4.7.2-stable_win64_console.exe}"
PROJ="${PROJ:-$ROOT/game}"
OUT="${OUT:-$PROJ/captures/arena_check}"
TAG="${TAG:-arena_chk}"
TAG="${TAG//[^A-Za-z0-9_]/_}"
JOBS="${JOBS:-3}"; [ "$JOBS" -ge 1 ] 2>/dev/null || JOBS=3; [ "$JOBS" -le 3 ] || JOBS=3
COST_MAX_US="${COST_MAX_US:-400}"     # 무대 노드 + 바닥 값 넣기, 프레임 평균 상한(µs) — 재 본 값 30~65
mkdir -p "$OUT"
[ -d "$PROJ/captures" ] && touch "$PROJ/captures/.gdignore"
UDG="${APPDATA:-$HOME/AppData/Roaming}/Godot/app_userdata/넋길- 해원굿"
DEITIES="sansin yongwang chilseong janggun barigongju jeseok_daegam"
ERRPAT="SCRIPT ERROR|SHADER ERROR|Parse Error|ERROR:|Failed to load|Invalid call|Cannot call|Attempt to call|Nonexistent function|Identifier .* not declared"
FAIL=0

if [ ! -x "$GODOT" ] && ! command -v "$GODOT" >/dev/null 2>&1; then
	echo "ERROR: Godot not found: $GODOT"
	exit 1
fi

# 판 하나: run <이름> <신령> [추가 인자...]  → $OUT/<TAG>_<이름>.log
run() {
	local name="$1" d="$2"; shift 2
	local prof="${TAG}_$name"
	local log="$OUT/${TAG}_$name.log"
	rm -f "$UDG/save_profile_$prof.json" "$UDG/save_profile_$prof.json.bak"
	timeout 900 "$GODOT" --headless --path "$PROJ" --fixed-fps 60 --quit-after 120000 -- --autotest --seed=2 --bot-pick=pair --speed=10 \
		--result-hold=1.0 --profile="$prof" --st-deity="deity_$d" --trial-at=62 \
		"--q-set=waves_stage1:stage_trial.enabled=true${EXTRA_QS:+;$EXTRA_QS}" "$@" > "$log" 2>&1   # 기획 2026-12: 신령의 시험은 데이터로 꺼 두었다 — 이 점검에서만 켠다
	echo "$?" > "$log.exit"
	rm -f "$UDG/save_profile_$prof.json" "$UDG/save_profile_$prof.json.bak"
}

err() { echo "ERROR: $*"; FAIL=1; }

# 공통: 종료 코드·오류 줄·데우기·열림
common() {
	local name="$1" d="$2" log="$OUT/${TAG}_$1.log"
	local ex; ex=$(cat "$log.exit" 2>/dev/null || echo "?")
	[ "$ex" = "0" ] || err "$name: godot exit code $ex ($log)"
	local ne; ne=$(grep -cE "$ERRPAT" "$log")
	if [ "$ne" -ne 0 ]; then
		err "$name: $ne error line(s) in $log"
		grep -E "$ERRPAT" "$log" | sort | uniq -c | sort -rn | head -5 | sed 's/^/    /'
	fi
	grep -q "^\[arena\] warm deity=deity_$d " "$log" || err "$name: no [arena] warm line for deity_$d"
	grep -q "^\[arena\] open deity=deity_$d " "$log" || err "$name: arena for deity_$d never opened"
	grep -qE "^\[amb\] .* arena on deity_$d amb=amb_" "$log" || err "$name: arena ambience bed did not start for deity_$d"
	grep -qE "^\[music\] .* trial stem on deity_$d s=[0-9]" "$log" || err "$name: deity stem did not start for deity_$d"
}

# 무대가 걷힌 뒤 바탕이 평소(pitch 1.00)로 돌아왔는가: 'arena off' 다음 줄들에 pitch=1.00 바탕
amb_back() {
	local name="$1" d="$2" log="$OUT/${TAG}_$1.log"
	grep -qE "^\[amb\] .* arena off deity_$d " "$log" || { err "$name: arena ambience never stopped for deity_$d"; return; }
	awk -v d="deity_$d" 'index($0, "arena off " d) { off = 1; next } off && /^\[amb\] .* bed -> .* pitch=1\.00/ { ok = 1 } END { exit ok ? 0 : 1 }' "$log" \
		|| err "$name: ambience did not return to the normal bed (pitch 1.00) after the arena"
}

cost() {
	local name="$1" log="$OUT/${TAG}_$1.log"
	local avg; avg=$(grep -oE "^\[arena\] close .* cost_us avg=[0-9]+" "$log" | grep -oE "[0-9]+$" | head -1)
	[ -n "$avg" ] || return
	[ "$avg" -le "$COST_MAX_US" ] || err "$name: arena cost avg ${avg}us/frame > ${COST_MAX_US}us"
}

echo "== arena check: GODOT=$GODOT PROJ=$PROJ OUT=$OUT TAG=$TAG"
jobs_n=0
pool() { run "$@" & jobs_n=$((jobs_n + 1)); if [ $((jobs_n % JOBS)) -eq 0 ]; then wait; fi; }
for d in $DEITIES; do
	pool "win_$d" "$d" --quit-at=160   # 시험 규칙(M6 T): 큰 일 기다림 ≤20초 + 예고 3초 + 싸움 25–45초 + 카드 → 닫힘이 100초를 넘는다
done
EXTRA_QS="waves_stage1:stage_trial.duration_sec=6" pool "fail_barigongju" barigongju --quit-at=100
pool "end_barigongju" barigongju --quit-at=110 --autotest-die=72   # 시험 무대는 0:66 께 열린다 — 싸움이 끝나기 전에 쓰러뜨린다
wait

for d in $DEITIES; do
	n="win_$d"; log="$OUT/${TAG}_$n.log"
	common "$n" "$d"
	line=$(grep -m1 -E "^\[arena\] close deity=deity_$d result=(win|fail) " "$log")
	if [ -z "$line" ]; then err "$n: arena for deity_$d never closed"
	else echo "  $d: $(grep -m1 "^\[arena\] open deity=deity_$d " "$log" | sed 's/^\[arena\] //; s/ t=.*//') | ${line#\[arena\] }"; fi
	grep -qE "^\[music\] .* trial stem off deity_$d winner=" "$log" || err "$n: deity stem never stopped for deity_$d"
	amb_back "$n" "$d"
	cost "$n"
done

n="fail_barigongju"; log="$OUT/${TAG}_$n.log"
common "$n" barigongju
grep -qE "^\[arena\] close deity=deity_barigongju result=fail " "$log" || err "$n: failed trial did not close the arena as result=fail"
grep -qE "^\[music\] .* trial stem off deity_barigongju winner=none kept=false" "$log" || err "$n: failed trial left the deity stem in the band"
amb_back "$n" barigongju
grep -m1 "^\[arena\] close" "$log" | sed 's/^\[arena\] /  fail: /'

n="end_barigongju"; log="$OUT/${TAG}_$n.log"
common "$n" barigongju
grep -q "^\[arena\] run ended mid-trial deity=deity_barigongju" "$log" || err "$n: run did not end during the open arena (no 'run ended mid-trial' line)"
grep -qE "^\[music\] .* trial stem off \(run ended\)" "$log" || err "$n: deity stem not cleared when the run ended mid-trial"
awk '/^\[autotest\] run_finished/ { f = 1; next } f && /^\[amb\] .* bed .* pitch=1\.00 \(state/ { ok = 1 } END { exit ok ? 0 : 1 }' "$log" \
	|| err "$n: result-screen ambience is not the normal bed (pitch 1.00)"
grep -m1 "^\[arena\] run ended" "$log" | sed 's/^\[arena\] /  end: /'

if [ "$FAIL" -ne 0 ]; then
	echo "arena_check FAILED (logs: $OUT)"
	exit 1
fi
echo "arena_check OK"
