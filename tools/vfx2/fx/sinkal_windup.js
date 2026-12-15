// 신칼 선딜(M7): 손에 쥔 칼을 던질 쪽 반대 위로 젖힌다 → 날 끝에 금빛이 모인다 → 번쩍(던지기 직전).
// 줄(16 방향) = 던질 방향. 원점 = 손(칼자루 가운데). 술은 아래로 늘어져 흔들린다. 3프레임 30fps(선딜 0.1초).
import { clamp, lerp, TAU, ease } from "../../vendor/pixelfx/src/core/index.js";
import { C, Grid, flat, dirv, knife, strand, star } from "./sinkal_lib.js";

const FPS = 30, N = 3, R = 11;

export const meta = {
  name: "Sinkal windup (M7)", desc: "Knife cocked back and up over the throwing hand, gold gathering to the tip, a flash on the last frame.",
  tags: ["nk2", "windup", "weapon_red", "one-shot"], size: [56, 56], origin: [28, 28], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { seed: 2, angle: 0 },
};

export function draw(p, t, o) {
  flat(p);
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const a = o.angle || 0, F = dirv(a);
  // 뒤(−F) + 위(−y) 쪽으로 젖힌 날 방향. 프레임마다 더 젖힌다.
  const back = [-F[0], -F[1] - 1.1];
  const b0 = Math.atan2(back[1], back[0]);
  const turn = F[0] >= 0 ? -1 : 1;                       // 머리 위로 넘어가는 쪽
  const beta = b0 + turn * [0.0, 0.28, 0.42][f];
  const B = dirv(beta), Lh = clamp(Math.round(R * 0.42), 4, 8);
  const cx = B[0] * Lh * 0.55, cy = B[1] * Lh * 0.55;     // 손(원점) = 자루 가운데
  const g = new Grid();
  const kn = new Grid();
  const k = knife(kn, cx, cy, R, beta, { edgeSign: -turn, glint: f === 1 ? 0.75 : -1, hot: false });
  // 술: 자루 끝에서 아래로 늘어지며 살짝 뒤로
  const down = [-F[0] * 0.9, 0.8].map((v, i, arr) => v / Math.hypot(arr[0], arr[1]));
  const S = [-down[1], down[0]];
  strand(g, k.root, k.out, down, S, 14, 3.0, 1.8, f * 1.6, { waves: 1.4, wide: 0.45 });
  strand(g, k.root, k.out, down, S, 11, -1.5, 1.4, f * 1.6 + 2, { waves: 1.6, wide: 0.4 });
  for (const e of kn.m.values()) g.set(e.x, e.y, e.c, true);
  g.outline(C.OUT);
  // 모이는 금빛: 칼끝 둘레에서 안으로 들어오는 짧은 획(1f) → 칼끝 번쩍(2f)
  const tx = cx + B[0] * (R - 0.6), ty = cy + B[1] * (R - 0.6);
  if (f === 1) {
    for (let i = 0; i < 4; i++) {
      const ang = beta + (i - 1.5) * 0.9, d0 = 7, d1 = 4;
      const x0 = tx + Math.cos(ang) * d0, y0 = ty + Math.sin(ang) * d0, x1 = tx + Math.cos(ang) * d1, y1 = ty + Math.sin(ang) * d1;
      g.stroke([[x0, y0], [x1, y1]], (u) => (u > 0.5 ? C.YH : C.Y), false, true);
    }
  }
  if (f === 2) star(g, tx, ty, 3, C.YH, C.Y);
  g.flush(p);
}
