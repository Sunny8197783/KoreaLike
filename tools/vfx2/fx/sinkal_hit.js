// 신칼 적중(M7 fx_hit): 칼이 귀신을 베고 지나가는 자국. 0f 황백 베기 줄(진행 방향에 비스듬) + 가운데 번쩍 →
// 줄이 붉게 식으며 두 동강으로 벌어지고, 금 불꽃이 진행 방향 앞쪽 부채꼴로 튀며, 오린 한지 조각이 떨어진다.
// 줄(16 방향) = 칼의 진행 방향. 원점 = 맞은 점. 5프레임 30fps.
import { clamp, lerp, rand, ease, TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C, Grid, flat, dirv, star, chip } from "./sinkal_lib.js";

const FPS = 30, N = 5;

export const meta = {
  name: "Sinkal hit (M7)", desc: "Slash mark across the struck ghost: hot diagonal cut and flash, cooling red and splitting, gold sparks fanning forward, hanji chips falling.",
  tags: ["nk2", "hit", "weapon_red", "one-shot"], size: [44, 44], origin: [22, 22], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { seed: 9, angle: 0 },
};

export function draw(p, t, o) {
  flat(p);
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const a = o.angle || 0, F = dirv(a), seed = o.seed;
  const g = new Grid();
  // ① 베기 줄: 진행 방향에서 시계로 62° 기운 줄(칼이 돌며 지나가니 비스듬히)
  const ca = a + (62 * Math.PI) / 180, D = dirv(ca), Nn = [-D[1], D[0]];
  const L = [11, 12, 10, 8, 6, 0][f], gap = [0, 0, 1.5, 2.8, 4, 0][f], sep = [0, 0.6, 1.2, 1.8, 2.2, 0][f];
  if (L > 0) {
    for (const sd of [-1, 1]) {
      const x0 = D[0] * sd * gap + Nn[0] * sd * sep, y0 = D[1] * sd * gap + Nn[1] * sd * sep;
      const x1 = x0 + D[0] * sd * L, y1 = y0 + D[1] * sd * L;
      g.stroke([[x0, y0], [x1, y1]], (u) => {
        if (f === 0) return u < 0.75 ? C.YH : C.Y;
        if (f === 1) return u < 0.4 ? C.YH : u < 0.8 ? C.Y : C.R;
        return u < 0.3 && f <= 2 ? C.Y : C.R;
      }, f >= 1);
      // 0~1f: 줄 굵게(옆 한 칸)
      if (f <= 1) {
        const ox = Math.abs(Nn[0]) >= Math.abs(Nn[1]) ? Math.sign(Nn[0]) : 0, oy = ox ? 0 : Math.sign(Nn[1]);
        const cells = g.stroke([[x0, y0], [x0 + D[0] * sd * (L - 3), y0 + D[1] * sd * (L - 3)]], 0);
        for (const [x, y] of cells) g.under(x + ox, y + oy, f === 0 ? C.Y : C.R, true);
      }
    }
  }
  if (f === 0) star(g, 0, 0, 3, C.YH, C.YH);
  if (f === 1) star(g, 0, 0, 1, C.YH, C.Y);
  // ② 불꽃: 진행 방향 앞쪽 ±55° 부채꼴, 길이는 속도, 머리 금·꼬리 적
  for (let i = 0; i < 6; i++) {
    const ang = a + (rand(seed, i, 1) - 0.5) * 1.9, sp = lerp(9, 16, rand(seed, i, 2));
    const life = 3 + (i % 2);
    if (f >= life + 1) continue;
    const e = ease.outCubic(f / life), d1 = 2 + e * sp, d0 = Math.max(1, d1 - lerp(4, 2, f / life));
    const dir = dirv(ang);
    g.stroke([[dir[0] * d0, dir[1] * d0], [dir[0] * d1, dir[1] * d1 + f * 0.4]], (u) => (u > 0.6 ? (f <= 1 ? C.YH : C.Y) : C.R), false);
  }
  // ③ 한지 조각: 칼에 베여 떨어진 종이 — 줄 양 끝에서 떨어진다
  for (let i = 0; i < 4; i++) {
    const t0 = 1 + (i % 2);
    const k = f - t0;
    if (k < 0 || k > 3 - (i % 2)) continue;
    const sd = i < 2 ? 1 : -1;
    const base = 4 + rand(seed, i, 4) * 4;
    const x = D[0] * sd * base + Nn[0] * (rand(seed, i, 5) - 0.5) * 6 + F[0] * k * 1.2;
    const y = D[1] * sd * base + Nn[1] * (rand(seed, i, 5) - 0.5) * 6 + F[1] * k * 1.2 + k * k * 0.8;
    chip(g, x, y, true, C.H, C.HD, (i + k) % 2 === 1);
  }
  g.outline(C.OUT);
  g.flush(p);
}
