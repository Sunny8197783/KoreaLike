// 일월명두(日月明斗, 명두 진화) 빛줄기 — 판정 폭(o.w px) '꼬인 금줄 빛' 마디(tile)와 끝(tip). 32 방향, 1배.
// 마디 계약은 명두와 같다(myeongdu_common.js 머리말): 코드가 마디를 a + S_d·k + H_d 에 이어 붙이고 끝에 tip.
// 명두(곧은 흰 띠 + '>' 물결)보다 한 단계 큰 그림:
//  f0   : 판정 띠 전체가 흰 빛으로 번쩍 + 겹 테(바깥 금 줄 · 안쪽 밝은 금 줄 · 먹 받침) — 어디까지·얼마나 넓은지.
//  f1~2 : 띠 안이 해(금)·달(흰) 두 가닥이 꼬인 빛 밧줄이 되어 거울 → 끝으로 흘러간다(꼬임 마디가 앞으로 민다).
//         테 위에 별빛이 번갈아 튀어 나간다.
//  f3~4 : 밧줄이 풀려 해 가닥(금) · 달 가닥(흰) 두 줄이 서로 감기며 좁아진다. 판정 폭 자리엔 금 점선 테가 남는다.
//  f5~6 : 두 가닥이 마디마디 끊기며 식고, 빛 티끌만 남아 꺼진다.
// tip: 같은 밧줄이 둥글게 닫히고, 판정 끝 자리에 붉은 해(日) + 여덟 빛살(첫 4 프레임).
// 6색(allow_white) — 마디: #6a4a12 #a97c1b #e8b931 #f5d66b #fff1b8 #f2ece0 / 끝: #a97c1b 대신 붉은 해 #c8322d.
import { clamp, rand, TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C, seg, toScreen, pmod, starInk } from "./evo_irwol_myeongdu_lib.js";

const FPS = 20, N = 7, END = N / FPS;
const SH = 4;          // 프레임당 꼬임이 앞으로 가는 px

export const meta = {
  name: "Irwol Myeongdu beam (M7 evolution)",
  desc: "Evolved brass-mirror light beam segment at the true hit width: a white-hot full-width flash framed by a double gold rail, then a twisted rope of light (gold sun strand and white moon strand) flowing outward, unwinding into two braided strands inside a dotted gold outline of the hit width, breaking into dashes and motes. Tileable along a per-direction integer step; 'tip' part closes the rope and stamps a red sun with eight rays at the hit end.",
  tags: ["nk2", "beam", "weapon_white", "light", "one-shot", "directional", "tile", "evolution"],
  size: [72, 72], origin: [36, 36], duration: END, loop: false, fps: FPS, bg: "dark",
  options: { w: 30, part: "tile", seed: 7 },
};

const capOf = (hw) => Math.max(5, Math.round(hw * 0.8));
const sunArm = (hw) => Math.round(clamp(hw * 0.55 + 11, 14, 26));

export function frame(o) {
  const hw = o.w / 2;
  const R = o.part === "tip" ? Math.ceil(9 + Math.max(capOf(hw) + 2, sunArm(hw) + 3) + 2)
    : Math.ceil(9 + hw + 7);
  return { size: [R * 2, R * 2], origin: [R, R] };
}

// 프레임마다 띠 반폭 비율(밧줄 · 가닥 묶음)
const WF = [1, 1, 0.8, 0.5, 0.36, 0.24, 0.14];
const widthAt = (f, hm) => Math.max(1.5, hm * WF[Math.min(f, WF.length - 1)]);

/** 밧줄(f0~2) 안 한 점. u: 축 px, m: 옆(부축 칸, 부호), a=|m|, he: 이 프레임 반폭, L: |S|, k: 부축 보정.
 *  edge: 0 안, 1 바깥 테 줄, 2 먹 받침 */
function rope(u, m, a, f, he, L, k, edge) {
  if (edge === 2) return C.D;
  if (edge === 1) {
    if (f === 0) return C.Y;
    return pmod(u - f * SH, L) < 2 && f === 1 ? C.YL : C.Y;
  }
  const r = a / he;
  // 꼬인 밧줄: 비스듬한 꼬임 띠(주기 L), 띠 안 위치 v 로 결 · 마루 · 골
  const P = L;
  const q = m / he;                                    // −1..1 옆 위치
  const v = pmod(u + 0.8 * m * k * (1 - 0.4 * q * q) - f * SH, P) / P;   // 0..1 — 가운데가 불룩한 S 꼬임
  if (f === 0) {
    if (a >= he - 2 && he >= 6) return C.YL;          // 안쪽 둘째 테(겹 테 — 진화 표지)
    if (r < 0.3 || a < 1) return C.W;                  // 흰 심
    return v < 0.12 ? C.YL : v < 0.55 ? C.W : r < 0.7 ? C.W : C.YH;   // 흰 빛 속에 벌써 꼬임 결이 비친다
  }
  const side = r > 0.72 ? 1 : 0;                       // 가장자리로 갈수록 어둡다(둥근 밧줄)
  if (f === 1 || f === 2) {
    if (he >= 6 && a >= he - 2) return C.YL;           // 안쪽 둘째 테
    if (v < 0.1) return side ? C.GD : C.Y;             // 꼬임 골(가닥 사이 금 줄)
    if (v < 0.2) return side ? C.Y : C.YL;             // 골 옆 그늘
    if (v < 0.55) return side ? C.YL : (r < 0.45 ? C.W : C.YH);  // 해 가닥 마루(빛 받는 쪽)
    if (v < 0.62) return side ? C.Y : C.YL;            // 가닥 사이
    return side ? C.YL : (r < 0.35 ? C.YH : C.YL);     // 달 가닥(한 톤 낮게)
  }
}

/** 두 가닥(f3~6): 해 가닥(금) · 달 가닥(흰)이 서로 감긴다. ms: 해 가닥 중심(부축 칸) → 색 또는 undefined */
function strands(u, m, f, hm, L) {
  const A = hm * [0, 0, 0, 0.42, 0.3, 0.22, 0.14][f];
  const ph = TAU * pmod(u - f * SH, L) / L;
  const s = Math.sin(ph), cz = Math.cos(ph);
  const ms = A * s, mm = -A * s;
  const th = f <= 4 ? 1.1 : 0.6;                       // 가닥 반굵기(칸)
  const brk = f === 5 ? pmod(u - f * SH, L) < L * 0.55 : f === 6 ? pmod(u - f * SH, L) < 3 : true;
  if (!brk) return;
  const dS = Math.abs(m - ms), dM = Math.abs(m - mm);
  const sunFront = cz > 0;
  const onS = dS < th, onM = dM < th;
  if (onS && onM) return f <= 4 ? C.W : C.YH;          // 엇갈리는 자리 번쩍
  if (onS && (sunFront || !onM)) return f <= 3 ? (dS < 0.5 ? C.YL : C.Y) : f === 4 ? C.Y : f === 5 ? C.Y : C.GD;
  if (onM) return f <= 4 ? (dM < 0.5 ? C.W : C.YH) : f === 5 ? C.YH : C.YL;
}

export function draw(p, t, o) {
  if (t >= END - 1e-6) return;
  const f = Math.floor(t * FPS + 1e-6);
  const ang = o.angle || 0, G = seg(ang);
  const L = G.L, ux = G.ux, uy = G.uy, k = G.k;
  const hw = o.w / 2, hm = hw / k;
  const he = widthAt(f, hm);
  const tip = o.part === "tip";
  const cm = Math.max(2, capOf(hw) * Math.min(1, he / hm + 0.25));
  const [Hx, Hy] = G.H;
  const seed = o.seed || 7;
  const at = (u, m) => { const v = (m + 0.5) * k; return [-Hx + ux * u - uy * v, -Hy + uy * u + ux * v]; };
  const pc = (x, y) => [Math.floor(x) + 0.5, Math.floor(y) + 0.5];

  // 테에서 튀어 나가는 별빛(f1~4): 마디마다 두 개, 양옆 번갈아
  const sparks = [];
  if (!tip && f >= 1 && f <= 3) for (let i = 0; i < 2; i++) {
    const s = i ? -1 : 1, u0 = i ? L * 0.5 + 3 : 3;
    const out = [0, 0, 2, 4][f];
    const [x, y] = at(u0 + f * 1.5, s * (hm - 1 + out));
    sparks.push({ c: pc(x, y), arm: [0, 2, 1, 0][f] });
  }
  // 티끌(f4~6)
  const motes = [];
  if (!tip && f >= 4) for (let i = 0; i < 4; i++) {
    if (f === 6 && i > 1) continue;
    const s = i % 2 ? -1 : 1, u0 = pmod(rand(seed, i, 1) * L + i * 4, L);
    const age = f - 3 + rand(seed, i, 2) * 0.8;
    const m = s * (hm * (0.35 - 0.05 * age) + age * (1.2 + rand(seed, i, 3)));
    const [x, y] = at(u0 + age * 2, m);
    motes.push([...pc(x, y), f === 4 ? C.W : f === 5 ? C.YH : C.YL]);
  }

  const inside = (u, a) => (tip ? u >= 0 && (u / cm) ** 2 + (a / he) ** 2 < 1 : a < he);
  const coords = (qx, qy) => {
    const u = qx * ux + qy * uy, m = (qy * ux - qx * uy) / k - 0.5;
    return [u, Math.abs(m), m];
  };
  const R = p.w;
  const A0 = sunArm(hw);
  p.shade(-R, -R, R, R, (lx, ly) => {
    const [sx0, sy0] = toScreen(lx, ly, ang);
    const sx = Math.round(sx0 * 2) / 2, sy = Math.round(sy0 * 2) / 2;
    const qx = sx + Hx, qy = sy + Hy;
    const [u, a, m] = coords(qx, qy);
    const dot2 = Math.round(qx * 2) * G.S[0] + Math.round(qy * 2) * G.S[1], lim2 = 2 * (G.S[0] ** 2 + G.S[1] ** 2);
    // ── 끝: 붉은 해 + 여덟 빛살(f0~3) ──
    if (tip && f <= 3) {
      const [cx0, cy0] = at(0, 0);
      const [cx, cy] = pc(cx0, cy0);
      const dx = Math.round(sx - cx), dy = Math.round(sy - cy);
      const d = Math.hypot(dx, dy);
      const disc = [6.2, 5.6, 4.4, 2.8][f];
      if (d < disc) {
        if (f === 0) return d < disc - 2.2 ? C.W : C.YH;               // 첫 프레임: 흰 해
        if (d < disc - 1.2) return (dx === -1 && dy === -1) ? C.YH : C.R;   // 붉은 해 + 빛 한 점
        return C.Y;                                                     // 금 테
      }
      if (d < disc + 1 && f <= 2) return C.D;                           // 먹 받침
      const arm = [A0, Math.round(A0 * 0.85), Math.round(A0 * 0.55), Math.round(A0 * 0.3)][f];
      const r0 = [0, 3, 6, 8][f];                                        // 빛살 안쪽이 비어 간다(해에서 떨어져 나감)
      const ax = Math.abs(dx), ay = Math.abs(dy);
      const onCard = (ax === 0 || ay === 0) && ax + ay <= arm && ax + ay >= disc + r0;
      const darm = Math.round(arm * 0.62);
      const onDiag = ax === ay && ax <= darm && ax * 1.414 >= disc + r0 * 0.8;
      if (onCard || onDiag) {
        const q = onCard ? (ax + ay) / arm : ax / Math.max(1, darm);
        return q < 0.45 ? C.W : q < 0.75 ? C.YH : C.Y;
      }
      if (f <= 1) {
        // 빛살 옆 먹 받침(흰 띠 위에서도 읽히게)
        for (const [ex, ey] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
          const bx = Math.abs(dx + ex), by = Math.abs(dy + ey);
          if (((bx === 0 || by === 0) && bx + by <= arm && bx + by >= disc + r0) || (bx === by && bx <= darm && bx * 1.414 >= disc + r0 * 0.8)) return C.D;
        }
      }
      // 퍼지는 해 고리(f1~3)
      const ringR = [0, 10, 13.5, 16][f];
      if (ringR && Math.abs(d - ringR) < 0.6) {
        const g = Math.floor((Math.atan2(dy, dx) / TAU + 1) * 24 + f);
        if (f === 1) return g % 3 ? C.Y : C.YH;
        if (f === 2) return g % 2 ? C.Y : undefined;
        return g % 3 === 0 ? C.Y : undefined;
      }
    }
    if (!tip) {
      if (dot2 < 0 || dot2 >= lim2) return;
      for (const q of motes) if (Math.abs(sx - q[0]) < 0.5 && Math.abs(sy - q[1]) < 0.5) return q[2];
      for (const g of sparks) {
        const c = starInk(Math.round(sx - g.c[0]), Math.round(sy - g.c[1]), g.arm, 0, false);
        if (c) return c;
      }
    } else if (dot2 < 0) return;
    const nb = (fn) => [[1, 0], [-1, 0], [0, 1], [0, -1]].some(([dx, dy]) => fn(...coords(qx + dx, qy + dy)));
    let c;
    if (f <= 2) {
      let edge;
      if (inside(u, a)) {
        if (tip) edge = nb((eu, ea) => eu >= 0 && !inside(eu, ea)) ? 1 : 0;
        else edge = a >= he - 1 ? 1 : 0;
      } else {
        if (tip) { if (!nb((eu, ea) => inside(eu, ea))) return; }
        else if (a >= he + 1) {
          edge = -1;
        }
        if (edge !== -1) edge = 2;
      }
      if (edge >= 0) c = rope(u, m, a, f, he, L, k, edge);
    } else {
      if (!tip || u >= 0) c = strands(u, m, f, hm, L);
      if (tip && c && (u / Math.max(2, cm)) ** 2 + (a / (hm * 0.6)) ** 2 >= 1) c = undefined;
    }
    if (c) return tip && c === C.GD ? C.Y : c;
    // 판정 폭 점선 테(f2~4): 띠가 좁아져도 어디까지 닿았는지 남긴다
    if (!tip && f >= 2 && f <= 4 && a >= hm - 1 && a < hm) {
      const dsh = pmod(u + (m > 0 ? 0 : L / 4) - f * 2, L / 2);
      if (dsh < (f === 2 ? 5 : f === 3 ? 3 : 2)) return f === 2 ? C.Y : f === 3 ? C.GD : C.D;
    }
  });
}
