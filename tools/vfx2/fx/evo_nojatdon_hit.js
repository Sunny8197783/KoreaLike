// 노잣돈 맞음(진화 M7, fx_hit): 지전의 '팅'(엽전이 튀며 돌고 종이가 찢겨 흩날림) — 진화라 흰 번쩍 엽전이 더 크고,
// 여덟 갈래 빛 + 퍼지는 흰 고리 한 겹(해원 빛)이 더해지고, 조각 다섯.
// 0f 흰 엽전(구멍 hk) + 긴 네 갈래·짧은 네 대각 빛 → 1~3f 고리 r6→11 퍼지며 식고 점선, 엽전 튀어 오르며 돌기 → 5~6f 끝 반짝 → 끝.
// 원샷 9f @20fps. 피벗 = 맞은 자리. 6색: hk + hw 넷 + bk.
import { rand, ease, lerp } from "../../vendor/pixelfx/src/core/index.js";
import { C, grid, outline, blit, unrotate, evoBill, coin, twinkle } from "./evo_nojatdon_lib.js";

const FPS = 20, N = 9, R = 18;

export const meta = {
  name: "Nojatdon hit (evo M7)", desc: "Evolved coin 'ting': a white-hot square-holed coin over an eight-ray flash, a white release ring rolling out, the coin popping up and spinning while five paper scraps tear away and flutter down.",
  tags: ["nk2", "impact", "weapon_white", "paper", "evolution", "one-shot"], size: [R * 2, R * 2], origin: [R, R], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { seed: 9 },
};

function ring(g, rad, col, gap, f) {
  for (let iy = -R; iy < R; iy++) for (let ix = -R; ix < R; ix++) {
    const x = ix + 0.5, y = (iy + 0.5) / 0.8, rr = Math.hypot(x, y);     // 바닥 쪽으로 납작(0.8)
    if (Math.abs(rr - rad) > 0.55) continue;
    if (gap && Math.floor((Math.atan2(y, x) + Math.PI) * rad / 2 + f) % gap === 0) continue;
    g.under(ix, iy, col);
  }
}

export function draw(p, t, o) {
  const seed = o.seed;
  unrotate(p);
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const g = grid(R);
  // ① 찢긴 종이 조각 다섯
  for (let k = 0; k < 5; k++) {
    const t0 = 0.02 + k * 0.01, u = (t - t0) / (N / FPS - t0);
    if (u < 0 || u >= 1) continue;
    if (u > 0.72 && (f + k) % 2) continue;
    const a = [0.3, Math.PI - 0.3, Math.PI + 0.5, -0.5, Math.PI / 2 + 0.2][k] + (rand(seed, k, 1) - 0.5) * 0.3;
    const rr = 3 + lerp(9, 13, rand(seed, k, 2)) * ease.outCubic(Math.min(1, u * 1.6));
    const x = Math.cos(a) * rr, y = Math.sin(a) * rr * 0.8 + 7 * Math.max(0, u - 0.3) ** 1.6;
    const s = Math.cos((u * 3 + k * 0.4) * Math.PI), sz = u < 0.5 ? 1 : 0.8;
    evoBill(g, x, y, a + u * 3, 2.3 * sz, 1.5 * sz, s, 0, -1, 0, 0);
  }
  // ② 엽전: 0f 흰 번쩍(크게) → 튀어 오르며 돈다 → 6f 끝
  if (f <= 6) {
    const lift = [0, 2, 4, 6, 7, 7, 7][f];
    const cs = [1, 1, 0.55, 0.25, 0.6, 1, 1][f];
    const rad = [5.6, 5, 4.6, 4.6, 4.4, 4, 3.6][f];
    coin(g, 0, -lift, rad, cs, f === 0);
  }
  outline(g, C.OUT);
  // ③ 여덟 갈래 빛(0~2f, 엽전 뒤)
  if (f <= 2) {
    const L = [9, 6, 2][f], D = [5, 3, 0][f];
    for (let i = 1; i <= L; i++) {
      const c = i <= L * 0.45 ? C.W : C.YH;
      for (const [ax, ay] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) g.under(ax * (i + 4), ay * (i + 4), c);
    }
    for (let i = 1; i <= D; i++) for (const [ax, ay] of [[1, 1], [-1, 1], [1, -1], [-1, -1]]) g.under(ax * (i + 3), ay * (i + 3), i <= 2 ? C.YH : C.YL);
  }
  // ④ 해원 고리(1~4f): 흰 → 황백 → 황 점선 → 끝
  if (f >= 1 && f <= 4) {
    const rad = [0, 7, 9.5, 11.5, 13][f];
    ring(g, rad, [0, C.W, C.YH, C.YL, C.Y][f], f >= 3 ? 2 : 0, f);
  }
  // ⑤ 엽전 끝 반짝(5~7f)
  if (f >= 5 && f <= 7) {
    const x = -3, y = -7 - 3;
    if (f === 5) twinkle(g, x, y, 2, false); else if (f === 6) twinkle(g, x, y, 1, false); else g.set(x, y, C.YH);
  }
  blit(p, g);
}
