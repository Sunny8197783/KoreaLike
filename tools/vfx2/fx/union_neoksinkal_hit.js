// 넋신칼 적중(결합 fx_hit, M7 재제작): 신칼 적중(비스듬한 베기 한 줄)의 큰 형 — 엇갈린 베기 두 줄(X) + 가운데 겹꽃 번쩍.
// 0f 황백 X 베기(앞 줄 길고 굵게, 뒷 줄 짧게) + 가운데 별 → 1~2f 줄이 금·적으로 식으며 두 동강으로 벌어지고,
// 금 불꽃이 진행 방향 앞쪽 부채꼴로 튀고, 3f~ 오린 한지 꽃·조각이 떨어진다(백: 풀리는 넋).
// 줄(16 방향) = 칼의 진행 방향. 원점 = 맞은 점(귀신 몸 가운데). 7프레임 30fps.
// 6색: 먹 외곽 · 적 · 황 · 황백 · 한지 · 한지 그늘.
import { lerp, rand, ease } from "../../vendor/pixelfx/src/core/index.js";
import { C, Grid, flat, dirv, star, chip, flower } from "./union_neoksinkal_lib.js";

const FPS = 30, N = 7;

export const meta = {
  name: "Neoksinkal hit (M7)",
  desc: "Crossed slash on the struck ghost: a hot X cut and star, cooling gold-red and splitting apart, gold sparks fanning forward, red-hearted cut-paper flowers and hanji chips falling.",
  tags: ["nk2", "hit", "union", "one-shot"], size: [56, 56], origin: [28, 28], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { seed: 13, angle: 0 },
};

export function draw(p, t, o) {
  flat(p);
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const a = o.angle || 0, F = dirv(a), seed = o.seed;
  const g = new Grid();
  // ① 엇갈린 베기 두 줄: 앞 줄 = 진행 방향에서 시계로 58°, 뒷 줄 = 반시계로 40°(짧게)
  const cuts = [
    { ca: a + (58 * Math.PI) / 180, L: [14, 15, 13, 10, 7, 0, 0][f], thick: true },
    { ca: a - (40 * Math.PI) / 180, L: [9, 10, 9, 7, 5, 0, 0][f], thick: false },
  ];
  const gap = [0, 0, 1.5, 3, 4.5, 0, 0][f], sep = [0, 0.6, 1.2, 1.9, 2.4, 0, 0][f];
  for (const cu of cuts) {
    if (cu.L <= 0) continue;
    const D = dirv(cu.ca), Nn = [-D[1], D[0]];
    for (const sd of [-1, 1]) {
      const x0 = D[0] * sd * gap + Nn[0] * sd * sep, y0 = D[1] * sd * gap + Nn[1] * sd * sep;
      const x1 = x0 + D[0] * sd * cu.L, y1 = y0 + D[1] * sd * cu.L;
      g.stroke([[x0, y0], [x1, y1]], (u) => {
        if (f === 0) return u < 0.8 ? C.YH : C.Y;
        if (f === 1) return u < 0.45 ? C.YH : u < 0.8 ? C.Y : C.R;
        return u < 0.35 && f <= 2 ? C.Y : C.R;
      }, f >= 1);
      if (cu.thick && f <= 2) {
        const ox = Math.abs(Nn[0]) >= Math.abs(Nn[1]) ? Math.sign(Nn[0]) : 0, oy = ox ? 0 : Math.sign(Nn[1]);
        const cells = g.stroke([[x0, y0], [x0 + D[0] * sd * (cu.L - 4), y0 + D[1] * sd * (cu.L - 4)]], 0);
        for (const [x, y] of cells) g.under(x + ox, y + oy, f === 0 ? C.Y : C.R, true);
      }
    }
  }
  if (f === 0) star(g, 0, 0, 4, C.YH, C.YH);
  if (f === 1) star(g, 0, 0, 2, C.YH, C.Y);
  if (f === 2) flower(g, 0, 0, 2);
  // ② 불꽃: 진행 방향 앞쪽 ±60° 부채꼴(8가닥), 머리 금·꼬리 적
  for (let i = 0; i < 8; i++) {
    const ang = a + (rand(seed, i, 1) - 0.5) * 2.1, sp = lerp(11, 19, rand(seed, i, 2));
    const life = 3 + (i % 3 === 0 ? 1 : 0);
    if (f >= life + 1) continue;
    const e = ease.outCubic(f / life), d1 = 3 + e * sp, d0 = Math.max(2, d1 - lerp(5, 2, f / life));
    const dir = dirv(ang);
    g.stroke([[dir[0] * d0, dir[1] * d0], [dir[0] * d1, dir[1] * d1 + f * 0.5]], (u) => (u > 0.6 ? (f <= 1 ? C.YH : C.Y) : C.R), false);
  }
  // ③ 넋꽃·한지 조각: 베인 자리에서 떨어진다(뒤로 갈수록 아래로)
  for (let i = 0; i < 6; i++) {
    const t0 = 2 + (i % 2);
    const k = f - t0;
    if (k < 0 || k > 3) continue;
    const ang = a + Math.PI * 0.5 + (i - 2.5) * 0.9 + rand(seed, i, 4) * 0.4;
    const base = 6 + rand(seed, i, 5) * 5 + k * 1.6;
    const x = Math.cos(ang) * base + F[0] * k, y = Math.sin(ang) * base + k * k * 0.9;
    if (i % 3 === 0) flower(g, x, y, (i + k) % 2);
    else chip(g, x, y, true, C.H, C.HD, (i + k) % 2 === 1);
  }
  g.outline(C.OUT);
  g.flush(p);
}
