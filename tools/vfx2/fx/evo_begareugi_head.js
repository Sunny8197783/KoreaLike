// 베가르기 천 끝(M7, 루프): 금실로 박은 끝단 + 무명 올 술(끝마다 금 매듭) + 양 모서리 금 술 뭉치. 가운데 틈 자리는 술이 갈라져 금빛이 샌다.
// 코드가 앞 끝 c + n·S 에 이 방향으로, 뒤 끝 c 에 반대 방향(+180°)으로 그린다. 원점 = 천 끝 모서리(중심선 위).
import { stepOf, squareFrame, eachPx, C, FPS, TLOOP, tearHalf } from "./evo_begareugi_lib.js";
import { rand } from "../../vendor/pixelfx/src/core/index.js";

const F = 13;
export const meta = {
  name: "Begareugi cloth end (M7 evo)",
  desc: "End of the begareugi cloth: a gold-stitched end hem, a fringe of cotton threads with gold knots, heavy gold corner tassels, and gold light leaking from the split.",
  tags: ["nk2", "zone", "weapon_white", "cloth", "loop", "directional", "evolution"],
  size: [96, 96], origin: [48, 48], duration: TLOOP, loop: true, fps: FPS, bg: "dark",
  options: { w: 54, seed: 5 },
};

const reach = (w) => Math.hypot(F + 3, w / 2 + 5);
export function frame(o) { return squareFrame(reach(o.w)); }

export function draw(p, t, o) {
  const g = stepOf(o.angle || 0), R = reach(o.w) + 1, w = o.w, f = Math.round(t * FPS);
  const ph = (f / (TLOOP * FPS)) * Math.PI * 2;
  const th = tearHalf(g, 0, w);
  // 끝단: 짙은 금 1줄(접힌 그늘) + 금 1줄. 가운데 틈 자리는 비고 금빛.
  eachPx(p, g, R, (s, v) => {
    const e = (w / 2 - Math.abs(v)) / g.m, a = Math.abs(v) / g.m;
    if (s < 0 || s >= 2 * g.m) return;
    const shadowSide = v >= 0 ? g.plusShadow : g.minusShadow;
    if (e < 0) return e >= -1 && shadowSide ? C.K : undefined;
    if (a < th) return a < 1 ? C.W : C.Y;
    return s < g.m ? C.A : C.Y;
  });
  const P = (s, v) => [s * g.ux - v * g.uy, s * g.uy + v * g.ux];
  const s0 = 2 * g.m + 0.01;
  // 술: 올 사이 한 줄을 비운다(가로 2/m 간격 — 대각 방향에서도 올이 붙어 바둑판이 되지 않게). 틈 자리는 비움. 길이 4..8, 끝 ±1px 흔들림.
  const stp = 2 / g.m, K = Math.floor((w / 2 - 3 * g.m) / stp);
  for (let k = -K; k <= K; k++) {
    const v0 = k * stp;
    if (Math.abs(v0) / g.m < th + 1) continue;
    const kk = k + 40;
    const len = 4 + Math.floor(rand(o.seed, kk, 1) * 4.99);
    const sway = Math.round(Math.sin(ph + kk * 1.7 + rand(o.seed, kk, 2) * 2) * 1.2);
    const a = P(s0, v0), b = P(s0 + len * 0.55, v0 + sway * g.m * 0.5), c = P(s0 + len, v0 + sway * g.m);
    const col = kk % 3 === 1 ? C.S : C.H;
    p.line(a[0], a[1], b[0], b[1], col);
    p.line(b[0], b[1], c[0], c[1], col);
  }
  // 틈에서 새는 빛: 가운데 금 줄 2..5px + 흰 끝(맥동)
  const glow = 3 + Math.round(1.5 + 1.5 * Math.sin(ph * 2));
  for (const vv of [-0.5, 0.5]) {
    const a = P(s0, vv * g.m), c = P(s0 + glow, vv * g.m);
    p.line(a[0], a[1], c[0], c[1], C.Y);
    p.px(c[0], c[1], C.W);
  }
  // 모서리 금 술 뭉치: 매듭(금 2×2, 바깥 아래 짙은 금) + 올 세 가닥(길이 4..6, 살랑임, 가운데 올 끝 흰 반짝)
  for (const sd of [-1, 1]) {
    const v0 = sd * (w / 2 - 1.5 * g.m);
    for (const [ds, dv, col] of [[0, 0, C.Y], [1, 0, C.Y], [0, -sd, C.Y], [1, -sd, C.A]]) {
      const q = P(s0 + ds * g.m, v0 + dv * g.m);
      p.px(q[0], q[1], col);
    }
    for (let i = 0; i < 3; i++) {
      const len = 4 + i;
      const sway = Math.round(Math.sin(ph + sd * 1.3 + i * 0.9) * 1.2);
      const dv = (i === 0 ? 0 : i === 1 ? -sd : -2 * sd) * g.m * 0.5;
      const a = P(s0 + 2 * g.m, v0 + dv), b = P(s0 + 2 * g.m + len * 0.5, v0 + dv + sway * 0.5 * g.m), c = P(s0 + 2 * g.m + len, v0 + dv + sway * g.m);
      const col = i === 1 ? C.Y : C.A;
      p.line(a[0], a[1], b[0], b[1], col);
      p.line(b[0], b[1], c[0], c[1], col);
      if (i === 1) p.px(c[0], c[1], C.W);
    }
  }
}
