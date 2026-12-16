// 칠성명경검 반사 번쩍(결합 M7, 새 키 fx_reflect): 붉은 검기가 명경을 지나는 순간 거울이 흰 빛으로 터지고, 빛의 창끝이 꺾여 나가는 방향으로 뻗는다.
// "칼이 거울에 맞아 → 빛이 되어 꺾였다" 를 0.3초에 보여 준다. 0f 거울 자리 흰 원 + 금 고리 + 나가는 방향 흰 빛 창(30px) + 붉은 칼 조각이 튄다.
// 1f 빛 창이 늘며 가늘어지고 고리가 퍼지며 칠성 일곱 점이 고리 위에 켜진다, 2~5f 빛 창은 끊긴 토막으로 날아가고 별·고리가 점으로 꺼진다.
// 16 방향: 줄 = 반사 검기가 나가는 방향(+x). 피벗 = 거울 가운데. 6색: 적 어둠 · 적 · 놋쇠 · 금 · 황백 · 흰.
import { rand, TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C, rot, star, sevenAngles } from "./union_chilseong_myeonggyeonggeom_lib.js";

const FPS = 20, N = 6, END = N / FPS;
export const meta = {
  name: "Chilseong mirror reflect flash (union M7)",
  desc: "The mirror bursts white as the red sword-wave passes it: a white disc and gold ring at the mirror, a white light spear thrusting out in the new direction, red blade shards scattering, the seven stars blinking on the spreading ring, then spear segments fly off and everything dots out.",
  tags: ["nk2", "flash", "union", "light", "one-shot"], size: [121, 121], origin: [60, 60], duration: END, loop: false, fps: FPS, bg: "dark",
  options: { seed: 17 },
};

export function draw(p, t, o) {
  if (t >= END - 1e-6) return;
  const A = o.angle || 0, seed = o.seed;
  p.place(p.tx, p.ty, false, 0);
  const { toS } = rot(A);
  const f = Math.floor(t * FPS + 1e-6);

  // ① 붉은 칼 조각(0~3f): 들어온 붉은 검기가 거울에 깨져 뒤·옆으로 튄다(나가는 방향의 반대 반원)
  if (f <= 3) {
    for (let i = 0; i < 4; i++) {
      const a = Math.PI + (i - 1.5) * 0.62 + (rand(seed, i, 1) - 0.5) * 0.3;
      const d0 = 7 + f * (5 + rand(seed, i, 2) * 3), len = f === 0 ? 6 : f === 1 ? 5 : 3;
      const [ax, ay] = toS(Math.cos(a) * d0, Math.sin(a) * d0), [bx, by] = toS(Math.cos(a) * (d0 + len), Math.sin(a) * (d0 + len));
      p.line(ax, ay, bx, by, f <= 1 ? C.R : C.RD);
      if (f === 0) p.px(Math.round(bx), Math.round(by), C.Y);
    }
  }

  // ② 빛 창(0~1f 이어진 창, 2~4f 끊긴 토막이 날아간다)
  const L = [30, 46, 0, 0, 0, 0][f];
  if (L) {
    const W0 = f === 0 ? 2.6 : 1.6;
    p.shade(-60, -60, 60, 60, (x0, y0) => {
      const x = x0 - 0.5, y = y0 - 0.5;
      const lx = x * Math.cos(A) + y * Math.sin(A), ly = -x * Math.sin(A) + y * Math.cos(A);
      if (lx < 4 || lx > L) return;
      const u = (lx - 4) / (L - 4), w = W0 * (1 - u * 0.75);
      const a = Math.abs(ly);
      if (a < w * 0.45) return C.W;
      if (a < w) return u < 0.6 ? C.YH : C.Y;
      if (a < w + 1) return f === 0 && u < 0.5 ? C.Y : undefined;
    });
    const [tx, ty] = toS(L + 1, 0);
    star(p, tx, ty, f === 0 ? 3 : 2, C.W, C.W, C.YH);
  } else if (f <= 4) {
    for (let s = 0; s < 3; s++) {
      const a0 = 26 + (f - 2) * 14 + s * 9, len = 5 - (f - 2);
      const [ax, ay] = toS(a0, 0), [bx, by] = toS(a0 + len, 0);
      p.line(ax, ay, bx, by, s === 0 ? C.W : f === 4 ? C.GD : C.Y);
    }
  }

  // ③ 거울 자리 흰 원 + 고리
  p.shade(-24, -24, 24, 24, (x0, y0) => {
    const x = x0 - 0.5, y = y0 - 0.5, d = Math.hypot(x, y);
    const core = [7, 4.5, 2.5, 0, 0, 0][f];
    if (core && d < core) return d < core - 1.5 ? C.W : C.YH;
    const R = [9, 13, 16, 18, 19, 0][f];
    if (R && Math.abs(d - R) < 0.6) {
      const g = Math.floor((Math.atan2(y, x) / TAU) * 40 + 40 + f) % 5;
      if (f <= 1) return g === 0 ? C.YH : C.Y;
      if (f === 2) return g < 3 ? C.GD : undefined;
      return g === 0 ? C.GD : undefined;
    }
    if (f === 0 && d < 13 && (Math.abs(x) < 0.6 || Math.abs(y) < 0.6) && d >= core) return d < 10 ? C.W : C.YH;
  });

  // ④ 칠성 일곱 점: 고리 위에 1f 에 켜져 2~4f 에 점으로
  if (f >= 1 && f <= 4) {
    const R = [9, 13, 16, 18, 19, 0][f];
    for (const a of sevenAngles(0.2)) {
      const X = Math.round(Math.cos(a) * R), Y = Math.round(Math.sin(a) * R);
      if (f === 1) star(p, X, Y, 2, C.W, C.YH, C.Y);
      else if (f === 2) star(p, X, Y, 1, C.W, C.YH, C.YH);
      else p.px(X, Y, f === 3 ? C.YH : C.GD);
    }
  }
}
