// 파진창(破陣槍) 찌르기(M7, 장창 진화): 판정 길이 × 판정 폭(0.8u = 26px)을 다 채우는 금빛 창 + 나선 창기 + 창끝 파진 물결.
// 길이 o.len = 실제 판정 길이(크기 사다리), 16 방향. 피벗 = 판정 선분 가운데(손 쪽 끝 −len/2, 창끝 +len/2).
// 0f: 판정 띠 전체(길이 × 26px)를 채운 황백 섬광(금 테) + 그 안에 먹 그림자 창 — 장창보다 두 배 넓은 띠가 '진화'를 말한다.
// 1f: 금빛 큰 날 · 금장 고리 붉은 자루 · 두 겹 상모 술 / 띠를 감아 도는 두 가닥 나선 창기 / 판정 끝의 두 겹 활 물결 / 큰 별빛.
// 2f: 나선이 앞쪽만 남고, 물결이 끊어지며, 창끝 양옆으로 금·주홍 조각.
// 3f: 창이 손 쪽으로 빠지며 식고, 창끝 근처에 나선 끄트러기만.
// 6색: 외곽 #1a1a1a · 적 3단(#8c1f22 #c8322d #e4604f) · 금 #e8b931 · 황백 #fff1b8.
import { C, spear, lance, helix, bow, tipStar, clamp, rand, lerp } from "./evo_pajinchang_lib.js";
import { ink } from "../../vendor/pixelfx/src/fx/korean/_g1.js";

const FPS = 30, N = 4, GAP = 9, MARGIN = 24;

export const meta = {
  name: "Pajinchang thrust (M7 evolution)",
  desc: "Evolved long-spear thrust drawn at the true hit length and the doubled hit width: a gold-rimmed hot lance flash fills the whole band, then a gold-bladed red spear with gold collar bands and a double sangmo tassel, two spiral spear-qi ribbons winding the band and a double bow wave at the hit end.",
  tags: ["nk2", "melee", "weapon_red", "thrust", "spear", "evolution", "one-shot", "directional"],
  size: [254, 254], origin: [127, 127], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { len: 206, w: 26, seed: 17 },
};

export function frame(o) {
  const H = Math.ceil(o.len / 2) + MARGIN;
  return { size: [H * 2, H * 2], origin: [H, H] };
}

export function draw(p, t, o) {
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const L = o.len, W = o.w, seed = o.seed, ang = o.angle || 0;
  const B = -L / 2, T = L / 2, back = B + GAP;
  const HL = Math.round(clamp(L * 0.17, 32, 48)), BM = 5.6;
  const hw = Math.floor(W / 2) - 1;                     // 띠 안쪽 가장자리 줄(판정 반폭 13 → 12)
  if (f === 0) {
    ink(p, () => lance(p, back, T, W), C.OUT);
    spear(p, T, back + 2, HL, BM, "shadow", 0.35, seed);
    return;
  }
  const pull = [0, 0, 0, 0.2][f];
  const tip = Math.round(T - (T - back) * pull);
  const mode = f === 1 ? "lit" : f === 2 ? "norm" : "cool";
  const span = T - back;
  const lam = clamp(L * 0.24, 40, 64);
  // ① 판정 폭 가장자리 속도선(금 1px) — 띠 두 변이 어디까지인지(f1 길게 → f3 끝만)
  {
    const seg = [[0.22, 0.93], [0.5, 0.95], [0.8, 0.97]][f - 1];
    const x0 = back + span * seg[0], x1 = back + span * seg[1];
    for (const side of [-1, 1]) {
      const y = 0.5 + side * (hw + 1);
      p.line(x0, y, x1, y, f === 1 ? (u) => (u > 0.75 ? C.YH : C.G) : f === 2 ? C.G : (u) => (u > 0.5 ? C.G : C.RD));
    }
  }
  // ② 나선 창기(뒤쪽 조각) — 창 뒤로 지나가는 부분은 어두운 적
  const hx0 = back + span * [0.12, 0.42, 0.7][f - 1], hx1 = T - 5;
  const ph = [0, 0.9, 1.8][f - 1];
  const A = hw - 1;
  if (f <= 2) helix(p, hx0, hx1, A, lam, ph, "back", () => C.RD);
  // ③ 창 본체(먹 외곽)
  ink(p, () => spear(p, tip, back, HL, BM, mode, f === 1 ? 1 : f === 2 ? 0.8 : 0.45, seed), C.OUT);
  // ④ 나선 창기(앞쪽 조각) — 금, 앞으로 갈수록 황백
  if (f === 1) helix(p, hx0, hx1, A, lam, ph, "front", (u) => (u > 0.62 ? C.YH : C.G));
  else if (f === 2) helix(p, hx0, hx1, A, lam, ph, "front", (u) => (u > 0.7 ? C.G : C.R));
  // ⑤ 창끝 파진 물결: 판정 끝에서 띠 폭 전체를 가르는 두 겹 활(바깥 황백 · 안 금). 끝 = 판정 끝.
  if (f <= 2) {
    const R1 = hw + 7, R2 = hw + 2;
    const deg1 = (Math.asin(Math.min(1, (hw + 1) / R1)) * 180) / Math.PI;
    const deg2 = (Math.asin(Math.min(1, (hw - 2) / R2)) * 180) / Math.PI;
    if (f === 1) {
      // 바깥 활: 2px 띠(가운데 황백 · 양 끝 금), 끝이 판정 끝에 닿는다
      const h1 = (deg1 * Math.PI) / 180;
      p.arc(T - R1, 0.5, R1 + 0.5, 2, -h1, h1, (u, v) => (v > 0.5 && Math.abs(u - 0.5) < 0.32 ? C.YH : C.G));
      bow(p, T - 6 - R2, R2, deg2, () => C.G);
    } else {
      bow(p, T - R1 - 1, R1, deg1, () => C.G, (u) => Math.abs(u - 0.5) < 0.12 || Math.abs(u - 0.5) > 0.42);
    }
  }
  // ⑥ 창끝 별빛
  if (f === 2) tipStar(p, tip - 1, 0.6, ang, 0);
  else if (f === 1) p.line(tip - 6, 0.5, tip, 0.5, C.YH);
  // ⑦ 조각: 창끝 양옆으로 튀는 2px 금·주홍 — 앞으로 번지지 않게 옆으로만
  if (f === 2) {
    const k = 1;
    for (let i = 0; i < 6; i++) {
      const side = i % 2 ? 1 : -1, a = side * lerp(0.9, 1.45, rand(seed, i, 0));
      const d = lerp(7, 12, rand(seed, i, 1)) * k, bx = tip - 4 - (i >> 1) * 6;
      if (f === 3 && i >= 4) continue;
      const x = bx + Math.cos(a) * d, y = 0.5 + Math.sin(a) * d;
      p.line(x - Math.cos(a) * 1.4, y - Math.sin(a) * 1.4, x, y, f === 3 ? C.RD : i < 2 ? C.YH : i < 4 ? C.G : C.RH);
    }
  }
}
