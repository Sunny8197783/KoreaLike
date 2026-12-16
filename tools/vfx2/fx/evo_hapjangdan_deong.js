// 합장단(合長短, 장구 진화) '덩'(M7): 장구 '덩'(janggu_deong.js) 의 조임줄 두 겹 고리를 세 겹 + 금 테로 키운 큰 판.
// 반경 o.r = 실제 판정 반경(크기 사다리, 판정 원 = 그림 끝). 덩·기덕·반격 파동 모두 이 시트를 제 반경으로 쓴다.
// 0f: 판정 원 전체가 흰 2px + 안쪽 금 1px 로 번쩍(어디까지) + 가운데 '덩' 북면(흰 4px 고리 + 금 살 12개)
// → 1~2f: 판정 원이 금·한지 점선으로 남고, 세 겹 띠(바깥 흰 앞머리 · 가운데 금 테 · 안쪽 한지)가
//   위 줄(한지 V 줄 + 붉은 부전, 가운데 금 못) · 아래 줄(금 엇줄)을 끌고 퍼진다. 띠 뒤로 장단 부호 '덩'(⦶) 고리가 따라온다.
// → 7f: 판정 원에 닿아 흰·금 3px 번쩍 + 동서남북·사이 8 곳 금 반짝 → 8~13f: 안쪽부터 걷혀 부호·마디가 마지막에 꺼진다.
import { clamp, rand, TAU, ease, lerp } from "../../vendor/pixelfx/src/core/index.js";
import { C, circ, solid, thick, dash, knot, deongGlyph, glint } from "./evo_hapjangdan_lib.js";

const FPS = 20, N = 14, EXP = 0.35;          // EXP = 장구 Lv8 expand(0.35초, 진화가 물려받는다): 7f 째에 판정 끝
const HIT = 7;

export const meta = {
  name: "Hapjangdan deong (evo, M7)",
  desc: "Evolved janggu downbeat: a triple sound band (white front, gold hoop, hanji inner) braided with two rows of drum lacing and red-and-gold tension knots, trailed by a ring of jangdan 'deong' glyphs, sweeps to the true hit radius after a full-range white-gold flash and a sun-ray drumhead burst; flashes gold on arrival and unties from the inside out.",
  tags: ["nk2", "weapon_white", "evolution", "sound", "pulse", "one-shot"], size: [380, 380], origin: [190, 190],
  duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { r: 180, seed: 11 },
};

const PAD = 6;
export function frame(o) {
  const R = Math.round(o.r) + PAD;
  return { size: [R * 2, R * 2], origin: [R, R] };
}

export function draw(p, t, o) {
  if (t >= N / FPS - 1e-6) return;
  const R = Math.round(o.r), seed = o.seed;
  const f = Math.floor(t * FPS + 1e-6);
  const u = clamp(t / EXP);
  const arrived = f >= HIT;
  const k = arrived ? clamp((f - HIT) / (N - 1 - HIT)) : 0;      // 0(닿은 프레임)..1(마지막)
  const r0 = Math.min(R * 0.2, 32);
  let rf = arrived ? R + (f === HIT ? 2 : 0) : lerp(r0, R, 1 - Math.pow(1 - u, 1.2));
  rf = Math.round(rf);
  const grow = clamp((rf - r0) / (R - r0));

  // ── ① 판정 원 예고: 0f 흰 2px(먹 테 안팎) + 안쪽 금 1px → 1f 금 긴 점선 + 한지 짧은 점선 → 2f 금 점선 → 3f 금 점
  if (f === 0) {
    thick(p, R, 2, C.W);
    circ(p, R + 1, solid(C.OUT));
    circ(p, R - 2, solid(C.OUT));
    const d = dash(R - 3, 10, 3);
    circ(p, R - 3, (a) => (d(a) ? C.G : 0));
  } else if (f === 1) {
    const d = dash(R, 10, 4), d2 = dash(R - 2, 3, 11, 7);
    circ(p, R, (a) => (d(a) ? C.G : 0));
    circ(p, R - 2, (a) => (d2(a) ? C.HL : 0));
  } else if (f === 2) {
    const d = dash(R, 4, 7);
    circ(p, R, (a) => (d(a) ? C.G : 0));
  }
  // 2~6f: 판정 끝 눈금(장구 테 눈금처럼 24 곳, 긴·짧은 박) — 앞머리가 어디까지 갈지 계속 보인다. 점 하나짜리 티끌 대신 2~3px 획.
  if (f >= 2 && f < HIT) {
    const nt = 24;
    for (let i = 0; i < nt; i++) {
      const a = (i / nt) * TAU + TAU / 48;
      const long = i % 3 === 0;
      if (!long && f >= 5) continue;
      const l = long ? 4 : 2;
      const ca = Math.cos(a), sa = Math.sin(a);
      const x0 = ca * (R - l + 1), y0 = sa * (R - l + 1), x1 = ca * R, y1 = sa * R;
      p.line(x0, y0 + 1, x1, y1 + 1, C.OUT);
      p.line(x0, y0, x1, y1, long && f <= 3 ? C.HL : C.G);
    }
  }

  // ── ② 가운데 '덩' 북면: 0f 흰 4px 고리 + 금 살 12개 → 1~2f 고리가 금 테로 벌어지고 살이 앞으로 날아 띠에 붙는다
  if (f <= 1) {
    const rc = Math.round(r0);
    if (f === 0) {
      thick(p, rc, 4, (v) => (v > 0.25 ? C.W : C.HL));
      circ(p, rc + 1, solid(C.OUT));
      circ(p, rc - 4, solid(C.OUT));
      circ(p, rc - 5, solid(C.G));
    } else {
      const d = dash(rc + 2, 4, 3);
      circ(p, rc + 2, (a) => (d(a) ? C.G : 0));
    }
    // 금 살 12개: 0f 북면에 붙어 뻗고, 1f 앞머리 바로 바깥으로 튀어 나간다(짧게 — 판정 끝을 넘지 않는다)
    const nr = 12;
    for (let i = 0; i < nr; i++) {
      const a = (i / nr) * TAU + TAU / 24;
      const l0 = f === 0 ? rc + 2 : rf + 3;
      const l1 = l0 + (f === 0 ? (i % 2 ? 7 : 11) : (i % 2 ? 4 : 6));
      const ca = Math.cos(a), sa = Math.sin(a);
      p.line(ca * l0, sa * l0 + 1, ca * l1, sa * l1 + 1, C.OUT);
      p.line(ca * l0, sa * l0, ca * l1, sa * l1, (uu) => (f === 0 && uu < 0.45 ? C.W : C.G));
    }
  }

  // ── ③ 세 겹 띠 기하
  const gF = Math.round(clamp(R * 0.075, 8, 18));                // 다 퍼졌을 때 고리 사이(위 칸 = 아래 칸)
  const g = Math.max(4, Math.round(gF * (0.45 + 0.55 * grow)));
  const ro = rf - 2;                                             // 바깥(앞머리) 안쪽 가장자리
  const rm = ro - g;                                             // 가운데 금 테
  const ri = rm - g;                                             // 안쪽 한지 고리
  const nV = Math.max(14, Math.round((TAU * R) / 20 / 2) * 2);  // 위 줄 꼭지 수(짝수)
  const twist = 0.07 * ease.outCubic(u) + (arrived ? 0.07 : 0);
  const th = (i) => twist + (i / nV) * TAU;
  const P = (i, r) => [Math.cos(th(i)) * r, Math.sin(th(i)) * r];
  const laceOn = (TAU * rm) / nV >= 7 && f >= 1;

  // 안쪽부터 걷힘: 아래 줄(금 엇줄) → 안쪽 고리 → 부호 → 위 줄 → 가운데 테 → 바깥
  const lowOn = !arrived || k < 0.25;
  const innerOn = !arrived || k < 0.4;
  const retract = arrived ? clamp((k - 0.3) / 0.5) : 0;

  // ── ④ 장단 부호 고리('덩' ⦶): 띠 뒤 안쪽에서 따라오는 금 부호 + 사이 한지 점
  if (f >= 2 && (!arrived || k < 0.6)) {
    const rg = Math.round(ri - 6 - g * 0.4);
    const nG = Math.max(8, Math.round((TAU * rg) / 30));
    if (rg > 16) {
      const sz = R >= 150 ? 2 : 1;
      for (let i = 0; i < nG; i++) {
        const a = -Math.PI / 2 + (i / nG) * TAU + twist * 0.5;
        const x = Math.cos(a) * rg, y = Math.sin(a) * rg;
        let s = sz;
        if (arrived && k > 0.3) s = sz - 1;
        if (arrived && k > 0.55) continue;
        if (f === 2) s = Math.min(s, 1);
        const col = C.G;
        const bar = f <= 3 || f === HIT ? C.W : C.HL;
        if (s >= 1) deongGlyph(p, x, y, s, col, s === 0 ? col : bar);
        // 부호 사이 한지 점 두 개(박자 칸)
        if (!arrived || k < 0.4) for (const q of [1 / 3, 2 / 3]) {
          const b = a + (q / nG) * TAU;
          p.px(Math.round(Math.cos(b) * rg), Math.round(Math.sin(b) * rg) + 1, C.OUT);
          p.px(Math.round(Math.cos(b) * rg), Math.round(Math.sin(b) * rg), C.HL);
        }
      }
    }
  }

  // ── ⑤ 줄: 위 줄(바깥 ↔ 가운데, 한지 Y 줄 + 부전) · 아래 줄(가운데 ↔ 안쪽, 금 엇줄 — 위 줄과 반 칸 엇갈림)
  if (laceOn) {
    const top = [], low = [];
    const rk = rm + 1 + (ro - rm - 1) * 0.4;
    for (let i = 1; i < nV; i += 2) {
      const [kx, ky] = P(i, rk);
      for (const j of [i - 1, i + 1]) {
        const [ox, oy] = P(j, ro);
        top.push([ox, oy, lerp(kx, ox, retract), lerp(ky, oy, retract)]);
      }
      if (!arrived || k < 0.3) { const [mx, my] = P(i, rm + 1); top.push([kx, ky, mx, my]); }
    }
    if (lowOn && ri > 10) {
      for (let i = 0; i < nV; i += 2) {
        const [ax, ay] = P(i, rm - 1);
        const [bx, by] = P(i - 1, ri + 1), [cx, cy] = P(i + 1, ri + 1);
        low.push([ax, ay, bx, by], [ax, ay, cx, cy]);
      }
    }
    if (retract < 0.8 && k < 0.85) {
      if (!arrived) for (const [ax, ay, bx, by] of top) p.line(ax, ay + 1, bx, by + 1, C.OUT);
      for (const [ax, ay, bx, by] of low) p.line(ax, ay + 1, bx, by + 1, C.OUT);
      const topCol = !arrived ? C.HL : k < 0.3 ? C.HL : C.G;
      for (const [ax, ay, bx, by] of low) p.line(ax, ay, bx, by, C.G);
      for (const [ax, ay, bx, by] of top) p.line(ax, ay, bx, by, topCol);
    }
  }

  // ── ⑥ 안쪽 한지 고리 · 가운데 금 테
  if (ri > 8) {
    if (!arrived) circ(p, ri, solid(f <= 2 ? C.W : C.HL));
    else if (innerOn) { const d = dash(ri, 5, 5, 3); circ(p, ri, (a) => (d(a) ? C.HL : 0)); }
  }
  if (rm > 8) {
    if (!arrived || k < 0.3) {
      thick(p, rm + 1, 2, (v) => (v > 0.5 ? C.G : C.G));
      circ(p, rm + 2, solid(C.OUT));
    } else if (k < 0.65) {
      const d = dash(rm, 7, 5, 1);
      circ(p, rm, (a) => (d(a) ? C.G : 0));
    }
  }

  // ── ⑦ 바깥 고리(앞머리)
  if (!arrived) {
    thick(p, rf, 2, (v) => (v > 0.5 ? C.W : C.HL));
    circ(p, rf + 1, solid(C.OUT));
    if (f <= 1) { thick(p, rf - 2, 2, C.W); }
  } else if (f === HIT) {
    thick(p, rf, 3, (v) => (v > 0.66 ? C.W : v > 0.33 ? C.G : C.W));
    circ(p, rf + 1, solid(C.OUT));
    circ(p, rf - 3, solid(C.OUT));
  } else {
    const half = (TAU / nV) * lerp(0.75, 0.3, clamp((k - 0.3) / 0.5));
    const on = (a) => {
      let d = (a - twist) / ((TAU / nV) * 2);
      d = Math.abs(d - Math.round(d)) * ((TAU / nV) * 2);
      return d <= half;
    };
    if (k < 0.3) thick(p, rf, 2, (v) => (v > 0.5 ? C.W : C.HL));
    else if (k < 0.85) circ(p, rf, (a) => (on(a) ? (k < 0.6 ? C.HL : C.G) : 0));
    else { const d = dash(rf, 6, 5, 2); circ(p, rf, (a) => (d(a) ? C.G : 0)); }
    circ(p, rf + 1, (a) => ((k < 0.3 || on(a)) && k < 0.85 ? C.OUT : 0));
  }

  // ── ⑧ 부전 마디(위 줄을 묶는 자리) — 진화: 가운데 금 못
  const kk = R >= 170 ? 3 : 2;
  if (laceOn && k < 0.9) {
    const rk = rm + 1 + (ro - rm - 1) * 0.4;
    for (let i = 1; i < nV; i += 2) {
      const a = th(i), rr = lerp(rk, ro - 1, retract);
      const hot = (!arrived && f <= 2) || f === HIT;
      const size = !arrived && f === 1 ? kk - 1 : k < 0.3 ? kk : k < 0.6 ? kk - 1 : 1;
      if (k >= 0.6) continue;
      knot(p, Math.cos(a) * rr, Math.sin(a) * rr, size, hot, k >= 0.6, size >= 2);
    }
  }

  // ── ⑨ 앞머리 금 반짝: 퍼지는 동안 몇 곳(시드)에서 반짝, 7f 에 8 방위 별 → 8~9f 작아짐
  if (!arrived && f >= 2) {
    const ng = 6;
    for (let i = 0; i < ng; i++) {
      const on = (i + f) % 3 === 0;
      if (!on) continue;
      const a = rand(seed * 31 + i) * TAU;
      glint(p, Math.cos(a) * (rf + 1), Math.sin(a) * (rf + 1), 2);
    }
  } else if (arrived && f <= HIT + 2) {
    const arm = f === HIT ? (R >= 140 ? 4 : 3) : f === HIT + 1 ? 2 : 1;
    for (let i = 0; i < 8; i++) {
      const a = (i / 8) * TAU + TAU / 16 + twist;
      glint(p, Math.cos(a) * R, Math.sin(a) * R, arm, f === HIT + 2 ? C.G : C.W);
    }
  }
}
