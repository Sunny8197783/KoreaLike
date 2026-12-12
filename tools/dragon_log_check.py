#!/usr/bin/env python
"""흑룡 판 로그 검사(재설계 M4 통합, docs/redesign/05 §7.9 로그 형식). tools/godot_check.sh --dragon · 기본 단계의 용 짧은 판이 부른다.

사용: python tools/dragon_log_check.py <로그> [--phases=123] [--need-kill=1]
  --phases=123   싸움 페이즈가 이 순서로 모두 나와야 한다(기본 1 = 첫 페이즈만 있으면 됨, 순서는 늘 오름차순이어야 함)
  --quiet-max=초  (M5 반복 2) 싸움 측정 줄 "fight_stats danger pN … quiet=Xs" 의 P1·P2 X 가 이 값 이하 — 안전하게 서서 때리는 틈이 다시 생기지 않게
  --need-kill=1  용 처치 → 연출 끝 → run_finished victory=true ending=dragon_ascend 까지 가야 한다(기본 1)
판정(어긋나면 "ERROR: dragon …" 줄 — godot_check 오류 집계에 잡힌다):
  1) 소환 줄 [dragon] mm:ss spawn … segs=18
  2) 등장 단계 1→2→3→4 순서, "entrance done … dragon_dmg=0"(등장 중 용 피해 0). 처치가 등장 중이면(디버그) 건너뜀
  3) 모든 "pattern … tele=X" 의 X 가 0.80–1.20초
  4) 요약 줄 concurrent_max ≤ 2, tele_min ≥ 0.80, tele_max ≤ 1.20
  5) "phase=N hp=" 줄의 N 이 1, 2, 3 오름차순(빠짐 없이)이고 --phases 를 다 담는다
  6) died → "sequence done bt=X by=cine"(X ≤ 10) → [autotest] run_finished victory=true … ending=dragon_ascend,
     died 부터 stage_finished 까지 게임 시각 ≤ 10초
  7) (M4 반복 2) "finish bt=X by=beats cine=Y" 의 X 가 death.total_beats(데이터) ~ +0.05, Y ≤ X. Y 가 '-' 면 WARN
마지막에 한 줄 요약 "[dragon_check] …" 을 찍는다. 종료 코드 0 = 통과, 1 = 실패.
"""
import json
import os
import re
import sys


def secs(mmss: str) -> int:
    m, s = mmss.split(":")
    return int(m) * 60 + int(s)


def main() -> int:
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    path = sys.argv[1]
    opts = dict(a[2:].split("=", 1) for a in sys.argv[2:] if a.startswith("--") and "=" in a)
    need_ph = [int(c) for c in opts.get("phases", "1")]
    need_kill = opts.get("need-kill", "1") != "0"
    with open(path, encoding="utf-8", errors="replace") as f:
        lines = [ln.rstrip("\r\n") for ln in f]
    errs = []
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "boss_heukryong.json"), encoding="utf-8") as f:
        tb = float(json.load(f)["death"]["total_beats"])
    dr = [ln for ln in lines if ln.startswith("[dragon] ")]
    spawn = [ln for ln in dr if re.match(r"^\[dragon\] \d+:\d\d spawn h=\d+ hp=\d+ segs=18", ln)]
    if not spawn:
        errs.append("no spawn line")
    stages = [int(m.group(1)) for ln in dr for m in [re.match(r"^\[dragon\] \d+:\d\d entrance stage=(\d)", ln)] if m]
    died = [ln for ln in dr if re.match(r"^\[dragon\] \d+:\d\d died ", ln)]
    ent_done = [m for ln in dr for m in [re.search(r"entrance done hits=(\d+) dmg=(\d+) dragon_dmg=(\d+)", ln)] if m]
    killed_in_entrance = bool(died) and stages[-1:] != [4] and 4 not in stages
    if not killed_in_entrance:
        if stages[:4] != [1, 2, 3, 4]:
            errs.append("entrance stages %s (want 1,2,3,4)" % stages)
        if not ent_done:
            errs.append("no 'entrance done' line")
        elif int(ent_done[0].group(3)) != 0:
            errs.append("entrance dragon damage %s (want 0)" % ent_done[0].group(3))
    teles = [float(m.group(1)) for ln in dr for m in [re.search(r" pattern \S+ (?:step=\S+ )?tele=([\d.]+)", ln)] if m]
    bad = [t for t in teles if t < 0.795 or t > 1.205]
    if bad:
        errs.append("telegraph out of 0.8-1.2s: %s" % bad[:8])
    summ = [m for ln in dr for m in [re.search(r"concurrent_max=(\d+) tele_min=([\d.]+) tele_max=([\d.]+) tg_max=(\d+)", ln)] if m]
    if summ:
        cm, tmin, tmax, tg = int(summ[-1].group(1)), float(summ[-1].group(2)), float(summ[-1].group(3)), int(summ[-1].group(4))
        if cm > 2:
            errs.append("concurrent_max=%d (want <= 2)" % cm)
        if teles and (tmin < 0.795 or tmax > 1.205):
            errs.append("summary tele_min/max %.2f/%.2f" % (tmin, tmax))
        if tg > 40:
            errs.append("tg_max=%d (budget 40)" % tg)
    elif died:
        errs.append("no summary line (concurrent_max)")
    phases = [int(m.group(1)) for ln in dr for m in [re.match(r"^\[dragon\] \d+:\d\d phase=(\d) hp=", ln)] if m]
    if phases and phases != list(range(1, len(phases) + 1)):
        errs.append("phase order %s (want 1,2,3 in order)" % phases)
    for p in need_ph:
        if p not in phases:
            errs.append("phase %d never reached (got %s)" % (p, phases))
    qmax = float(opts.get("quiet-max", "0"))
    if qmax > 0.0:
        dg = {int(m.group(1)): float(m.group(2)) for ln in dr for m in [re.search(r"fight_stats danger p(\d) .*?\bquiet=([\d.]+)s", ln)] if m}
        for p in (1, 2):
            if p not in dg:
                errs.append("no 'fight_stats danger p%d' line" % p)
            elif dg[p] > qmax:
                errs.append("P%d quiet gap %.2fs (want <= %.1f)" % (p, dg[p], qmax))
    gap = -1
    seq = [m for ln in dr for m in [re.search(r"sequence done bt=([\d.]+) by=(\w+)", ln)] if m]
    fin = [ln for ln in lines if ln.startswith("[autotest] run_finished")]
    if need_kill:
        if not died:
            errs.append("dragon never died")
        if not seq:
            errs.append("no 'sequence done' line")
        else:
            bt, by = float(seq[0].group(1)), seq[0].group(2)
            if bt > 10.0 + 0.05:
                errs.append("sequence done at bt=%.2f (> 10s)" % bt)
            if by != "cine":
                errs.append("sequence ended by %s (cinematics did not send dragon_sequence_done)" % by)
        # M4 반복 2(B-3): 판 마침은 박 시계 death.total_beats(M5 반복 2: 8.0, 데이터에서 읽는다)에서 시뮬이 정한다 → "finish bt=X by=beats cine=Y|-".
        # X 는 total_beats 이상 +0.05 이하, cine '-' = 연출이 total_beats 안에 끝 신호를 못 보냄(경고 — 위 'sequence done' 요구가 실패로 잡는다)
        fl = [m for ln in dr for m in [re.search(r" finish bt=([\d.]+) by=(\w+) cine=(\S+)", ln)] if m]
        if fl:
            fbt, fby, fcine = float(fl[0].group(1)), fl[0].group(2), fl[0].group(3)
            if fby != "beats" or fbt < tb - 0.005 or fbt > tb + 0.055:
                errs.append("finish bt=%.2f by=%s (want %.2f..+0.05 by=beats)" % (fbt, fby, tb))
            if fcine == "-":
                print("WARN: dragon finish cine=- (cinematics did not end within total_beats)")
            elif float(fcine) > fbt + 0.005:
                errs.append("cinematics ended at bt=%s after finish bt=%.2f" % (fcine, fbt))
        elif died:
            errs.append("no 'finish bt=' line")
        if not fin or "victory=true" not in fin[-1] or "ending=dragon_ascend" not in fin[-1]:
            errs.append("run did not finish victory=true ending=dragon_ascend (%s)" % (fin[-1] if fin else "no run_finished"))
        sf = [ln for ln in lines if re.match(r"^\[waves\] \d+:\d\d stage_finished", ln)]
        if died and sf:
            gap = secs(sf[-1].split()[1]) - secs(died[0].split()[1])
            if gap > 10:
                errs.append("died -> stage_finished took %ds game time (> 10s)" % gap)
    rend = re.findall(r"\[dragon\] perf render=([\d.]+)/([\d.]+)", "\n".join(dr))
    sim = re.findall(r"\[dragon\] perf total sim=([\d.]+)/([\d.]+)", "\n".join(dr))
    cine = re.findall(r"\[dragon\] perf cine=([\d.]+)/([\d.]+)(?: death=([\d.]+)/([\d.]+))?", "\n".join(dr))
    dmg = [ln for ln in dr if " died " in ln or " left reason=" in ln]
    print("[dragon_check] %s patterns=%d tele=%s..%s phases=%s died=%s seq=%s gap=%ss fin=%s sim=%s render=%s cine=%s | %s" % (
        "OK" if not errs else "FAIL", len(teles), min(teles) if teles else "-", max(teles) if teles else "-", phases,
        died[0].split()[1] if died else "-", ("%s/%s" % (seq[0].group(1), seq[0].group(2))) if seq else "-", gap,
        (fin[-1].split(" ", 2)[-1] if fin else "-"), "/".join(sim[-1]) if sim else "-", "/".join(rend[-1]) if rend else "-",
        "/".join(x for x in cine[-1] if x) if cine else "-", (dmg[0].split(" ", 2)[-1] if dmg else "")))
    for e in errs:
        print("ERROR: dragon %s" % e)
    return 1 if errs else 0


if __name__ == "__main__":
    sys.exit(main())
