// 명두 빛줄기(M7 재제작): 놋쇠 거울이 쏘는 판정 폭(o.w px) 금빛 빛줄기의 '마디'(타일)와 '끝'(tip). 32 방향, 1배.
// 길이가 레벨·도량으로 202~532px 라 마디(|S| ≈ 16px)를 코드가 이어 붙인다(myeongdu_common.js 머리말 참고).
// 무늬는 마디 축(S_d)을 따라 주기 |S_d| — 이어 붙이면 끊김 없는 한 줄기. 1px 줄은 부축 보정 단위(m)로 그려 대각선도 한 칸 굵기.
//  f0   : 판정 띠 전체가 흰 빛으로 번쩍(가운데 흰 · 황백, 가장자리 금 1px + 놋쇠 그늘 받침) — 어디까지·얼마나 넓은지 한눈에.
//  f1~2 : 심이 가늘어지고, 거울 → 끝 방향을 가리키는 '>' 빛 물결이 앞으로 흐른다. 두 가장자리 금 줄 위에 번갈아 별빛.
//  f3~6 : 가장자리 금 줄이 마디마디 끊기며 식고, 빛 티끌이 바깥으로 흩어지며 꺼진다.
// tip: 같은 무늬로 둥글게 닫히는 끝 + 판정 끝 자리에 큰 십자 별(첫 4 프레임).
// 6색(allow_white): 놋쇠 그늘 #6a4a12 · 놋쇠 #a97c1b · 금 #e8b931 · 밝은 금 #f5d66b · 황백 #fff1b8 · 흰 #f2ece0.
import { clamp, rand } from "../../vendor/pixelfx/src/core/index.js";
import { C, seg, toScreen, pmod } from "./myeongdu_common.js";

const FPS = 20, N = 7, END = N / FPS;
const SH = 6;          // 프레임당 물결이 앞으로 가는 px

export const meta = {
  name: "Myeongdu beam (M7)",
  desc: "Brass-mirror light beam segment at the true hit width: a white-hot full-width flash, then a narrowing white core with forward-pointing light chevrons flowing outward, gold edge rails with alternating star glints, rails breaking into dashes and motes drifting off. Tileable along a per-direction integer step; 'tip' part closes the beam with a round end and a big cross star at the hit end.",
  tags: ["nk2", "beam", "weapon_white", "light", "one-shot", "directional", "tile"],
  size: [64, 64], origin: [32, 32], duration: END, loop: false, fps: FPS, bg: "dark",
  options: { w: 21, part: "tile", seed: 5 },
};

const capOf = (hw) => Math.max(4, Math.round(hw * 0.75));
const starArm = (hw) => Math.round(clamp(hw * 0.7 + 6, 8, 20));

export function frame(o) {
  const hw = o.w / 2;
  const R = o.part === "tip" ? Math.ceil(9 + Math.max(capOf(hw) + 2, starArm(hw) + 2) + hw * 0.2 + 2)
    : Math.ceil(9 + hw + 5);
  return { size: [R * 2, R * 2], origin: [R, R] };
}

// 프레임마다 띠 반폭 비율: 판정 폭 전체(f0~1) → 심으로 좁아진다
const WF = [1, 1, 0.74, 0.5, 0.3, 0.13, 0.08];
export const widthAt = (f, hm) => Math.max(1, hm * WF[Math.min(f, WF.length - 1)]);

/** 마디 안 한 점(u: 축 따라 px, a: 옆으로 부축 칸 |m|, sgn: 옆 ±)의 빛줄기 색. he = 이 프레임 반폭(부축 칸), L = |S|.
 *  edge: 0 안, 1 가장자리 줄, 2 바깥 받침 */
function body(u, a, sgn, f, he, L, edge) {
  const sh = f * SH;
  const ph = pmod(u - sh, L);
  const chev = pmod(u + 0.6 * a - sh, L);          // '>' 물결(축에서 앞이 뾰족)
  if (edge === 2) {
    if (f <= 3) return C.D;
    return;
  }
  if (edge === 1) {
    if (f <= 1) return chev < 1.5 && f === 1 ? C.YL : C.Y;
    if (f <= 3) return C.Y;
    if (f === 4) return C.Y;
    if (f === 5) return ph < L * 0.6 ? C.Y : undefined;
    return ph < 3 ? C.GD : undefined;
  }
  // 안쪽
  const r = a / he;                                 // 0 축 … 1 가장자리
  if (f === 0) return r < 0.55 || a < 1 ? C.W : C.YH;
  if (f === 1) {
    if (a < 1 || r < 0.3) return chev < 1.2 && a >= 1 ? C.YH : C.W;
    if (r < 0.7) return chev < 1.2 ? C.YL : C.YH;
    return chev < 1.2 ? C.Y : C.YL;
  }
  if (f === 2) {
    if (a < 1 || r < 0.28) return chev < 1.2 && a >= 1 ? C.YH : C.W;
    if (r < 0.66) return chev < 1.2 ? C.YL : C.YH;
    return chev < 1.2 ? C.Y : C.YL;
  }
  if (f === 3) {
    if (a < 1) return C.W;
    return chev < 1.2 ? C.YL : C.YH;
  }
  if (f === 4) return a < 1 ? C.YH : chev < 1.2 ? C.Y : C.YL;
  if (f === 5) return ph < L * 0.6 ? C.YL : undefined;
  if (f === 6) return ph < 3 ? C.Y : undefined;
}

/** 별빛(화면 축 십자): (sx, sy) 화면 좌표 점이 중심 (cx, cy)(화소 중심) 별의 어디인지 → 색. ink: 별 둘레 놋쇠 그늘 받침(흰 띠 위에서도 보이게) */
function starAt(dx, dy, arm, diag) {
  if (dx === 0 && dy === 0) return C.W;
  if (dx === 0 || dy === 0) {
    const d = Math.abs(dx) + Math.abs(dy);
    if (d <= arm) return d <= Math.max(1, arm * 0.3) ? C.W : d <= arm * 0.65 ? C.YH : C.Y;
  }
  if (diag > 0 && Math.abs(dx) === Math.abs(dy) && Math.abs(dx) <= diag) return Math.abs(dx) === 1 ? C.YH : C.Y;
}
function star(sx, sy, cx, cy, arm, diag, ink = false) {
  const dx = Math.round(sx - cx), dy = Math.round(sy - cy);
  const c = starAt(dx, dy, arm, diag);
  if (c || !ink) return c;
  if (Math.abs(dx) + Math.abs(dy) > arm + 1) return;
  for (const [ex, ey] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) if (starAt(dx + ex, dy + ey, arm, diag)) return C.D;
}

export function draw(p, t, o) {
  if (t >= END - 1e-6) return;
  const f = Math.floor(t * FPS + 1e-6);
  const ang = o.angle || 0, G = seg(ang);
  const L = G.L, ux = G.ux, uy = G.uy, k = G.k;
  const hw = o.w / 2, hm = hw / k;                  // 반폭: 실제 px → 부축 칸
  const he = widthAt(f, hm);                        // 이 프레임 반폭(부축 칸)
  const tip = o.part === "tip";
  const cm = Math.max(2, capOf(hw) * he / hm);      // 끝 둥근 길이(축 px)
  const [Hx, Hy] = G.H;
  const seed = o.seed || 5;
  // 마디 좌표(u 축 따라, m 옆으로 부축 칸, 가운데 줄이 화소 중심을 지나게 0.5 민다) → 화면 좌표
  const at = (u, m) => { const v = (m + 0.5) * k; return [-Hx + ux * u - uy * v, -Hy + uy * u + ux * v]; };

  // 별빛 자리(마디 안 u, 옆 ±): 가장자리 줄 위, 두 옆에 번갈아
  const garm = f === 1 ? 2 : f === 2 || f === 3 ? 1 : 0;
  const gpos = !garm || tip ? [] : [{ u: 4, s: 1 }, { u: L / 2 + 4, s: -1 }].map((g) => {
    const [x, y] = at(g.u, g.s * (Math.ceil(he) - 1));
    return [Math.floor(x) + 0.5, Math.floor(y) + 0.5];
  });

  // 티끌: 마디마다 3 개, 좁아지는 띠 가장자리에서 바깥으로 흩어진다
  const motes = [];
  if (f >= 3 && !tip) for (let i = 0; i < 3; i++) {
    if (f >= 6 && i > 0) continue;
    const s = i % 2 ? -1 : 1, u0 = pmod(rand(seed, i, 1) * L + i * 5, L);
    const age = f - 2 + rand(seed, i, 2) * 0.8;
    const m = s * (hm * (0.55 - 0.08 * age) + age * (1.1 + rand(seed, i, 3)));
    const [x, y] = at(u0 + age * 2, m);
    motes.push([Math.floor(x) + 0.5, Math.floor(y) + 0.5, f <= 3 ? C.W : f <= 4 ? C.YH : C.YL]);
  }

  const inside = (u, a) => (tip ? u >= 0 && (u / cm) ** 2 + (a / he) ** 2 < 1 : a < he);
  const coords = (qx, qy) => {
    const u = qx * ux + qy * uy, m = (qy * ux - qx * uy) / k - 0.5;
    return [u, Math.abs(m), m >= 0 ? 1 : -1];
  };
  const R = p.w;   // 넉넉한 상자(화가가 캔버스로 자른다)
  p.shade(-R, -R, R, R, (lx, ly) => {
    const [sx0, sy0] = toScreen(lx, ly, ang);
    const sx = Math.round(sx0 * 2) / 2, sy = Math.round(sy0 * 2) / 2;   // 화소 중심(반 정수)으로 바로잡기 — 회전 부동소수 오차 제거
    const qx = sx + Hx, qy = sy + Hy;               // 마디 시작 기준
    const [u, a, sgn] = coords(qx, qy);
    // 마디 소속은 정수로 판정: 0 ≤ 2q·S < 2|S|² (경계가 화소 중심에 정확히 걸려도 구멍·겹침 없음)
    const dot2 = Math.round(qx * 2) * G.S[0] + Math.round(qy * 2) * G.S[1], lim2 = 2 * (G.S[0] ** 2 + G.S[1] ** 2);
    // 끝 별(판정 끝): tip 만, 첫 4 프레임 — 마디 경계 밖도 그린다(마지막 마디 위에 겹침)
    if (tip && f <= 3) {
      const A = starArm(hw);
      const arm = [A, Math.round(A * 0.7), Math.round(A * 0.4), 2][f];
      const [cx, cy] = at(0, 0);
      const c = star(sx, sy, Math.floor(cx) + 0.5, Math.floor(cy) + 0.5, arm, f <= 1 ? Math.max(2, Math.round(arm * 0.35)) : f === 2 ? 2 : 0, f <= 2);
      if (c) return c;
    }
    if (!tip) {
      if (dot2 < 0 || dot2 >= lim2) return;
      for (const q of motes) if (Math.abs(sx - q[0]) < 0.5 && Math.abs(sy - q[1]) < 0.5) return q[2];
      for (const g of gpos) { const c = star(sx, sy, g[0], g[1], garm, 0); if (c) return c; }
    } else if (dot2 < 0) return;
    const nb = (fn) => [[1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => fn(...coords(qx + dx, qy + dy)));
    let edge;
    if (inside(u, a)) {
      if (tip) edge = nb((eu, ea) => eu >= 0 && !inside(eu, ea)) ? 1 : 0;
      else edge = a >= he - 1 ? 1 : 0;
    } else {
      if (tip) { if (!nb((eu, ea) => inside(eu, ea))) return; }
      else if (a >= he + 1) return;
      edge = 2;
    }
    return body(u, a, sgn, f, he, L, edge);
  });
}
