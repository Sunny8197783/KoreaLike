// 넋신칼 던짐(결합 fx_cast, M7 재제작): 신칼 던짐의 큰 형 — 칼 네 자루가 손에서 부채꼴로 떠나는 순간.
// 0f 손에 큰 황백 별 + 금 고리 조각 → 앞쪽 부채꼴(±18°)로 빛줄 네 가닥이 쏘아지고(가운데 둘 길게) 뒤부터 걷힌다,
// 던지는 팔의 붉은 초승달(금 테)이 뒤-위에서 앞으로 넘어오고, 오린 넋꽃·한지 조각이 양옆으로 흩날린다.
// 줄(16 방향) = 던진 방향. 원점 = 손. 7프레임 30fps.
// 6색: 먹 외곽 · 적 · 황 · 황백 · 한지 · 한지 그늘.
import { lerp, rand, ease, TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C, Grid, flat, dirv, star, chip, flower } from "./union_neoksinkal_lib.js";

const FPS = 30, N = 7;

export const meta = {
  name: "Neoksinkal cast (M7)",
  desc: "Four-knife release at the hand: big hot star and gold ring shards, four light streaks fanning forward and retracting, a red gold-rimmed throwing crescent, cut-paper flowers and hanji chips flung sideways.",
  tags: ["nk2", "cast", "union", "one-shot"], size: [80, 80], origin: [40, 40], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { seed: 19, angle: 0 },
};

export function draw(p, t, o) {
  flat(p);
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const a = o.angle || 0, F = dirv(a), S = [-F[1], F[0]], seed = o.seed;
  const g = new Grid();
  const at = (u, v) => [F[0] * u + S[0] * v, F[1] * u + S[1] * v];
  // ① 빛줄 네 가닥: 부채꼴(−18°, −6°, +6°, +18°), 가운데 둘이 길다. 앞끝이 빠르게 나가고 뒤끝이 따라와 걷힌다
  const fan = [-18, -6, 6, 18];
  fan.forEach((deg, j) => {
    const mid = j === 1 || j === 2;
    const head = (mid ? [13, 22, 29, 34, 36, 37, 0] : [9, 16, 22, 26, 28, 0, 0])[f];
    const tail = (mid ? [2, 6, 13, 21, 28, 33, 0] : [2, 5, 11, 18, 24, 0, 0])[f];
    if (head - tail <= 1) return;
    const D = dirv(a + (deg * Math.PI) / 180), Sd = [-D[1], D[0]];
    const cells = g.stroke([[D[0] * tail, D[1] * tail], [D[0] * head, D[1] * head]],
      (u) => (f <= 1 ? (u > 0.3 ? C.YH : C.Y) : u > 0.65 ? (mid ? C.Y : C.R) : C.R), false);
    if (mid && f <= 2) {
      const ox = Math.abs(Sd[0]) >= Math.abs(Sd[1]) ? Math.sign(Sd[0]) : 0, oy = ox ? 0 : Math.sign(Sd[1]);
      const s = j === 1 ? -1 : 1;
      cells.forEach(([x, y], i) => { const u = i / Math.max(1, cells.length - 1); if (u > 0.15 && u < 0.8) g.under(x + ox * s, y + oy * s, f === 0 ? C.Y : C.R, false); });
    }
  });
  // ② 번쩍: 0f 큰 별 + 금 고리 조각 넷, 1f 작은 별 + 벌어진 붉은 조각, 2f 꽃
  const ringArc = (R, c, segs, frac) => {
    for (let s2 = 0; s2 < segs; s2++) {
      const pts = [];
      for (let k2 = 0; k2 <= 8; k2++) { const an = a + Math.PI / 4 + ((s2 + 0.5 - frac / 2 + (frac * k2) / 8) / segs) * TAU; pts.push([Math.cos(an) * R, Math.sin(an) * R]); }
      g.stroke(pts, c, false, true);
    }
  };
  if (f === 0) { star(g, 0, 0, 5, C.YH, C.Y); ringArc(7, C.Y, 4, 0.45); }
  else if (f === 1) { star(g, 0, 0, 3, C.YH, C.Y); ringArc(10, C.R, 4, 0.3); }
  else if (f === 2) flower(g, 0, 0, 2);
  // ③ 던지는 팔의 호: 뒤-위에서 앞으로 넘어오는 붉은 초승달(금 테), 꼬리부터 걷힌다(0~2f)
  if (f <= 2) {
    const up = S[1] <= 0 ? S : [-S[0], -S[1]];
    const R = 12, ph0 = [0.15, 0.45, 0.75][f];
    const M = 56;
    for (let i = 0; i <= M; i++) {
      const u = ph0 + (1 - ph0) * (i / M);
      const phi = Math.PI * (1 - u) * 0.95;
      const rel = (u - ph0) / (1 - ph0);
      const w = Math.max(1, (f === 0 ? 4 : 3) * Math.sin(Math.PI * Math.min(1, rel * 1.1)));
      for (let k2 = 0; k2 < w; k2 += 0.5) {
        const rr = R - k2;
        const x = F[0] * Math.cos(phi) * rr + up[0] * Math.sin(phi) * rr * 0.75;
        const y = F[1] * Math.cos(phi) * rr + up[1] * Math.sin(phi) * rr * 0.75;
        g.under(x, y, k2 < 0.9 && rel > 0.4 ? (f === 0 ? C.YH : C.Y) : C.R, false);
      }
    }
  }
  // ④ 넋꽃·한지 조각: 손 앞에서 양옆으로 흩날린다
  for (let i = 0; i < 6; i++) {
    const t0 = 1 + (i % 2), life = 4 + Math.floor(rand(seed, i, 1) * 2);
    const k = f - t0;
    if (k < 0 || k >= life) continue;
    const sd = i % 2 ? 1 : -1, u0 = lerp(4, 11, rand(seed, i, 2)), sp = lerp(2.4, 3.8, rand(seed, i, 3));
    const e = ease.outQuad((k + 1) / (life + 1));
    const [x, y] = at(u0 + e * 7, sd * (3 + e * sp * 3.2));
    if (i < 2) flower(g, x, y + k * 0.7, (i + k) % 2);
    else chip(g, x, y + k * 0.7, true, C.H, C.HD, (i + k) % 2 === 1);
  }
  g.outline(C.OUT);
  g.flush(p);
}
