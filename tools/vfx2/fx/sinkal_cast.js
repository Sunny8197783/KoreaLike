// 신칼 던짐(M7 fx_cast): 손에서 칼이 떠나는 순간. 0f 황백 번쩍 + 앞으로 뻗는 빛줄 →
// 붉은 속도선 두 줄이 앞으로 쏘아지며 뒤부터 걷히고, 오린 한지 조각이 양옆으로 흩날린다.
// 줄(16 방향) = 던진 방향. 원점 = 손. 6프레임 30fps.
import { clamp, lerp, rand, ease, TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C, Grid, flat, dirv, star, chip } from "./sinkal_lib.js";

const FPS = 30, N = 6;

export const meta = {
  name: "Sinkal cast (M7)", desc: "Release flash at the hand: hot cross, a forward light streak, two red speed lines shooting ahead and retracting, hanji chips flung sideways.",
  tags: ["nk2", "cast", "weapon_red", "one-shot"], size: [64, 64], origin: [32, 32], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { seed: 5, angle: 0 },
};

export function draw(p, t, o) {
  flat(p);
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const a = o.angle || 0, F = dirv(a), S = [-F[1], F[0]], seed = o.seed;
  const g = new Grid();
  const at = (u, v) => [F[0] * u + S[0] * v, F[1] * u + S[1] * v];
  // ① 빛줄(가운데, 0~2f 는 2px): 앞끝이 빠르게 나가고 뒤끝이 따라와 걷힌다
  const head = [12, 19, 25, 29, 31, 0][f], tail = [1, 5, 12, 19, 26, 0][f];
  if (head - tail > 1) {
    const [x0, y0] = at(tail, 0), [x1, y1] = at(head, 0);
    const cells = g.stroke([[x0, y0], [x1, y1]], (u) => (f <= 1 ? (u > 0.25 ? C.YH : C.Y) : u > 0.6 ? C.Y : C.R), false);
    if (f <= 2) {
      const ox = Math.abs(S[0]) >= Math.abs(S[1]) ? Math.sign(S[0]) : 0, oy = ox ? 0 : Math.sign(S[1]);
      cells.forEach(([x, y], i) => { const u = i / Math.max(1, cells.length - 1); if (u > 0.1 && u < 0.85) g.under(x + ox, y + oy, f === 0 ? C.Y : C.R, false); });
    }
  }
  // ② 붉은 속도선 두 줄: 옆으로 벌어지며 앞으로
  for (const sd of [-1, 1]) {
    const h2 = [7, 15, 21, 25, 27, 0][f], t2 = [2, 4, 10, 17, 23, 0][f];
    if (h2 - t2 < 2) continue;
    const off = sd * (3.2 + f * 0.7);
    const [x0, y0] = at(t2, off), [x1, y1] = at(h2, off + sd * 1.5);
    g.stroke([[x0, y0], [x1, y1]], (u) => (u > 0.7 && f <= 2 ? C.Y : C.R), false);
  }
  // ③ 번쩍: 0f 큰 십자 + 황 고리, 1f 작은 십자 + 넓어진 붉은 고리 조각 넷
  const ringArc = (R, c, segs, frac) => {
    for (let s2 = 0; s2 < segs; s2++) {
      const pts = [];
      for (let k2 = 0; k2 <= 8; k2++) { const an = a + ((s2 + 0.5 - frac / 2 + (frac * k2) / 8) / segs) * TAU; pts.push([Math.cos(an) * R, Math.sin(an) * R]); }
      g.stroke(pts, c, false, true);
    }
  };
  if (f === 0) star(g, 0, 0, 4, C.YH, C.Y);
  else if (f === 1) star(g, 0, 0, 2, C.Y, C.R);
  // ⑤ 던지는 팔의 호: 뒤-위에서 앞으로 넘어오는 붉은 초승달(금 테), 꼬리부터 걷힌다(0~2f)
  if (f <= 2) {
    const up = S[1] <= 0 ? S : [-S[0], -S[1]];          // 화면 위쪽 옆
    const R = 9, ph0 = [0.15, 0.45, 0.75][f];            // 꼬리 위치(0 = 뒤, 1 = 앞)
    const M = 40;
    for (let i = 0; i <= M; i++) {
      const u = ph0 + (1 - ph0) * (i / M);
      const phi = Math.PI * (1 - u) * 0.95;
      const rel = (u - ph0) / (1 - ph0);
      const w = Math.max(1, (f === 0 ? 3 : 2) * Math.sin(Math.PI * Math.min(1, rel * 1.1)));
      for (let k2 = 0; k2 < w; k2 += 0.5) {
        const rr = R - k2;
        const x = F[0] * Math.cos(phi) * rr + up[0] * Math.sin(phi) * rr * 0.75;
        const y = F[1] * Math.cos(phi) * rr + up[1] * Math.sin(phi) * rr * 0.75;
        g.under(x, y, k2 < 0.9 && rel > 0.4 ? (f === 0 ? C.YH : C.Y) : C.R, false);
      }
    }
  }
  // ④ 한지 조각: 손 앞에서 양옆으로
  for (let i = 0; i < 5; i++) {
    const t0 = 1 + (i % 2), life = 3 + Math.floor(rand(seed, i, 1) * 2);
    const k = f - t0;
    if (k < 0 || k >= life) continue;
    const sd = i % 2 ? 1 : -1, u0 = lerp(3, 9, rand(seed, i, 2)), sp = lerp(2.2, 3.6, rand(seed, i, 3));
    const e = ease.outQuad((k + 1) / (life + 1));
    const [x, y] = at(u0 + e * 6, sd * (2 + e * sp * 3));
    chip(g, x, y + k * 0.6, true, C.H, C.HD, (i + k) % 2 === 1);
  }
  g.outline(C.OUT);   // 조각·줄 둘레는 ink:false 라 외곽이 붙지 않는다(빛은 외곽 없이)
  g.flush(p);
}
