// 길베 천 끝(M7, 루프): 천의 두 끝에 붙는 박은 단 + 무명 올 술. 코드가 앞 끝 c + n·S 에 이 방향으로, 뒤 끝 c 에 반대 방향(+180°)으로 그린다.
// 원점 = 천 끝 모서리(중심선 위). 술은 진행 방향으로 2..12px 나와 살랑인다(판정 끝을 몇 px 넘을 뿐).
import { stepOf, squareFrame, eachPx, C, FPS, TLOOP } from "./gilbe_common.js";
import { rand } from "../../vendor/pixelfx/src/core/index.js";

const F = 11;
export const meta = {
  name: "Gilbe cloth end (M7)",
  desc: "End of the gilbe cloth: a sewn end hem and a fringe of loose cotton threads that sway in the loop.",
  tags: ["nk2", "zone", "weapon_white", "cloth", "loop", "directional"],
  size: [96, 96], origin: [48, 48], duration: TLOOP, loop: true, fps: FPS, bg: "dark",
  options: { w: 44, seed: 5 },
};

const reach = (w) => Math.hypot(F + 2, w / 2 + 3);
export function frame(o) { return squareFrame(reach(o.w)); }

export function draw(p, t, o) {
  const g = stepOf(o.angle || 0), R = reach(o.w) + 1, w = o.w, f = Math.round(t * FPS);
  const ph = (f / (TLOOP * FPS)) * Math.PI * 2;
  // 끝단: 1줄 접힌 그늘 + 1줄 볕
  eachPx(p, g, R, (s, v) => {
    const e = (w / 2 - Math.abs(v)) / g.m;
    if (s < 0 || s >= 2 * g.m) return;
    const shadowSide = v >= 0 ? g.plusShadow : g.minusShadow;
    if (e < 0) return e >= -1 && shadowSide ? C.K : undefined;
    return s < g.m ? C.D : C.W;
  });
  // 술: 가로 2화소마다 한 올. 길이 4..9, 끝이 ±1px 흔들린다(올마다 엇박).
  const hwV = Math.floor((w / 2) / g.m) - 1;
  const P = (s, v) => [s * g.ux - v * g.uy, s * g.uy + v * g.ux];
  for (let j = -hwV, k = 0; j <= hwV; j += 2, k++) {
    const v0 = j * g.m;
    const len = 4 + Math.floor(rand(o.seed, k, 1) * 5.99);
    const sway = Math.round(Math.sin(ph + k * 1.7 + rand(o.seed, k, 2) * 2) * 1.2);
    const s0 = 2 * g.m + 0.01;
    const a = P(s0, v0), b = P(s0 + len * 0.55, v0 + sway * g.m * 0.5), c = P(s0 + len, v0 + sway * g.m);
    const col = k % 3 === 1 ? C.M : C.H;
    p.line(a[0], a[1], b[0], b[1], col);
    p.line(b[0], b[1], c[0], c[1], col);
    if (len >= 7) p.px(c[0], c[1], C.S);                      // 긴 올 끝은 해진 듯 한 톤 어둡게
  }
}
