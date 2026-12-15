#!/usr/bin/env bash
# 첫 판 수업 검사(재설계 M6, docs/redesign/09 §2 · game/ui/lesson/). 소유: L. 따로 돌리거나 godot_check.sh 에서 부른다.
# 환경 변수: GODOT(실행 파일) PROJ(game 폴더) OUT(로그 폴더) TAG(프로필·로그 이름 꼬리, 동시 실행용) PFX(프로필 이름 앞, 기본 gc_)
# 판 셋(헤드리스, 시드 1 pair ×10 — 수업 때는 시뮬 틱으로 정해져 배속과 무관하다):
#   A) 새 프로필 첫 판 0:00~5:40(--lessons --lesson-log --ui-save=1): 차례·한 번에 하나·카드/용 연출 중 없음·
#      굿판 시계는 걷기·흰 길 해 보기 동안만 멈춤·흰 길 해 보기 성공·제목 14자·한 줄 22자·오류 0
#   B) 같은 프로필 둘째 판 0:00~1:30: 첫 판에 본 수업은 다시 나오지 않는다
#   C) 길잡이 끔(--ui-guide=0) 새 프로필: 수업이 하나도 없다
# 실패하면 "ERROR: lessons …" 줄, 통과하면 마지막 줄 "lessons_check OK".
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT="${GODOT:-/c/Users/김태양/Desktop/Godot_v4.7.2-stable_win64_console.exe}"
PROJ="${PROJ:-$ROOT/game}"
OUT="${OUT:-$ROOT/game/captures}"
TAG="${TAG:-}"
mkdir -p "$OUT"
PY="$(command -v python || command -v python3 || echo python)"
UDG="${APPDATA:-$HOME/AppData/Roaming}/Godot/app_userdata/넋길- 해원굿"
PT="${TAG:+_$TAG}"; PT="${PT//[^A-Za-z0-9_]/_}"
PFX="${PFX:-gc_}"
P1="${PFX}lessons$PT"
P2="${PFX}lessons_off$PT"
clean() { rm -f "$UDG/save_profile_$1.json" "$UDG/save_profile_$1.json.bak"; }
clean "$P1"; clean "$P2"
LA="$OUT/lessons_a$PT.log"; LB="$OUT/lessons_b$PT.log"; LC="$OUT/lessons_c$PT.log"
go() { local log="$1"; shift; "$GODOT" --headless --path "$PROJ" --fixed-fps 60 --quit-after 200000 -- --autotest --seed=1 --bot-pick=pair \
	--speed=10 --result-hold=0.5 "$@" > "$log" 2>&1; }
echo "+ lessons A (first run, 0:00-5:40)"
go "$LA" --quit-at=400 --lessons --lesson-log --ui-save=1 "--profile=$P1"
echo "+ lessons B (same profile, second run, 0:00-1:30)"
go "$LB" --quit-at=90 --lessons --lesson-log --ui-save=1 "--profile=$P1"
echo "+ lessons C (guide off)"
go "$LC" --quit-at=60 --lessons --lesson-log --ui-guide=0 "--profile=$P2"
clean "$P1"; clean "$P2"
"$PY" - "$LA" "$LB" "$LC" "$ROOT/data/waves_stage1.json" <<'PYEOF'
import json, re, sys
la, lb, lc, data = sys.argv[1:5]
err = []
def rd(p):
    with open(p, encoding="utf-8", errors="replace") as f:
        return [x.rstrip("\r\n") for x in f]
A, B, C = rd(la), rd(lb), rd(lc)
for name, L in (("A", A), ("B", B), ("C", C)):
    bad = [x for x in L if re.search(r"SCRIPT ERROR|Parse Error|SHADER ERROR|^ERROR|^\s*ERROR:", x)]
    for x in bad[:5]:
        err.append("run %s engine error: %s" % (name, x.strip()[:160]))
W = json.load(open(data, encoding="utf-8"))
for e in W["lessons"]["list"]:
    for k in ("title_ko", "done_title_ko"):
        if len(e.get(k, "")) > 14:
            err.append("title over 14: %s %s" % (e["id"], e[k]))
    for k in ("text_ko", "text_alt_ko", "done_text_ko"):
        if len(e.get(k, "")) > 22:
            err.append("line over 22: %s %s" % (e["id"], e[k]))
R = re.compile(r"^\[lesson\] id=(\w+) state=(\w+) stage=([\d.]+) fight=([\d.]+) tick=(\d+) .* hold=(\d) lane=(\d) cards=(\d) trial=(\d+) dragon=(\d)")
def events(L):
    out = []
    for x in L:
        m = R.match(x)
        if m:
            out.append((m.group(1), m.group(2), float(m.group(3)), float(m.group(4)), int(m.group(5)), int(m.group(6)), int(m.group(8)), int(m.group(10))))
    return out
EA = events(A)
if not any(x.startswith("[lesson] plan") for x in A):
    err.append("run A: no lesson plan (lessons did not start)")
# 한 번에 하나: start → end 사이에 다른 start 가 없다(카드 수업은 카드 화면 안 — 같은 규칙)
cur = None
shown = []
for (i, st, sg, fg, tk, hold, cards, drag) in EA:
    if st == "start":
        if cur is not None:
            err.append("two lessons at once: %s started while %s open (stage %.1f)" % (i, cur, sg))
        cur = i
        shown.append(i)
        if i != "card" and cards:
            err.append("lesson %s started while a level card was open (stage %.1f)" % (i, sg))
        if drag:
            err.append("lesson %s started during the dragon entrance (stage %.1f)" % (i, sg))
    elif st == "end":
        if cur != i:
            err.append("lesson end without start: %s" % i)
        cur = None
    elif st == "show" and i != "card" and cards:
        err.append("lesson %s shown over a level card" % i)
    # 굿판 시계는 해 보기(걷기·흰 길)에서만 멈춘다
    if hold and i not in ("move", "ring"):
        err.append("stage clock held during lesson %s (%s)" % (i, st))
if cur is not None and not any("[lesson] abort" in x for x in A):
    pass  # 판이 끝날 때 열려 있던 수업(quit) — 허용
need_order = ["move", "orb", "card", "ring", "chest", "swarm"]
for i in need_order:
    if i not in shown:
        err.append("run A: lesson %s never shown (shown: %s)" % (i, ",".join(shown)))
if shown and shown[0] != "move":
    err.append("run A: first lesson is %s, not move" % shown[0])
pos = {i: shown.index(i) for i in shown}
for a, b in (("move", "orb"), ("orb", "ring"), ("ring", "chest"), ("chest", "swarm")):
    if a in pos and b in pos and pos[a] > pos[b]:
        err.append("run A: order %s before %s" % (b, a))
st_of = {i: sg for (i, st, sg, *_r) in EA if st == "start"}
if "ring" in st_of and st_of["ring"] < 46.0:
    err.append("run A: ring lesson before the 0:45 mother line (%.1f)" % st_of["ring"])
if "swarm" in st_of and not (114.0 <= st_of["swarm"] <= 120.0):
    err.append("run A: swarm lesson not between warning and swarm (%.1f)" % st_of["swarm"])
if not any(re.match(r"^\[lesson\] ring ok freed=\d+", x) for x in A):
    err.append("run A: ring practice did not succeed")
# 수업 사이: 앞 수업 끝 ~ 다음 시작이 데이터 간격보다 짧지 않다(카드 수업은 레벨업 화면 안이라 따로 멈추지 않아 빼고, 위험 수업은 각자 gap)
gaps = {e["id"]: float(e.get("gap_sec", W["lessons"].get("min_gap_sec", 4.0))) for e in W["lessons"]["list"]}
# 같은 틱에 줄에 선 것은 한 멈춤에 쪽을 넘겨 보인다(앞 수업 end 와 같은 틱의 start = 같은 멈춤) — 간격을 보지 않는다
last_end = None
last_end_tick = -1
for (i, st, sg, fg, tk, *_r) in EA:
    if st == "start" and i != "card" and tk != last_end_tick and last_end is not None and fg - last_end < gaps.get(i, 4.0) - 0.05:
        err.append("lesson %s only %.2fs after the previous one (gap %.1f)" % (i, fg - last_end, gaps.get(i, 4.0)))
    if st == "end":
        last_end = fg
        last_end_tick = tk
# 둘째 판: 첫 판에 본 것은 다시 없다
EB = events(B)
again = sorted({i for (i, st, *_r) in EB if st == "start" and i in shown})
if again:
    err.append("run B repeated lessons seen in run A: %s" % ",".join(again))
if not any("[lesson]" in x for x in B) and not any("[autotest]" in x for x in B):
    err.append("run B did not run")
# 길잡이 끔: 수업 없음
if any(x.startswith("[lesson]") for x in C):
    err.append("run C (guide off) still showed lessons")
if not any("[autotest]" in x for x in C):
    err.append("run C did not run")
for e in err:
    print("ERROR: lessons " + e)
print("[lessons_check] shown=%s ring=%s second=%d guide_off=%d" % (",".join(shown),
    "ok" if any("ring ok" in x for x in A) else "no", len([1 for x in EB if x[1] == "start"]), len([1 for x in C if x.startswith("[lesson]")])))
if not err:
    print("lessons_check OK")
sys.exit(1 if err else 0)
PYEOF
