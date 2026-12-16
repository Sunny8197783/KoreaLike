// 각궁 시위 놓기(M7 fx_cast, 최종 감사에서 추가): 붙어 선 귀신에게 쏘면 화살 몸이 0~1프레임만 보여서
// '활을 골랐더니 이게 나간다'가 안 읽혔다 → 손(활 끝)에서 0f 금 시위 초승달이 튕기고, 쏜 방향으로 황백 빛살이 뻗어
// 화살이 날아간 길을 1~4프레임 남긴다. 깃 조각(한지) 두 장이 양옆으로 떨어진다.
// 줄(16 방향) = 쏜 방향. 원점 = 손(hand_point). 6프레임 30fps.
// 6색: 먹 #1a1a1a · 짙은 적 #8c1f22 · 적 #c8322d · 황 #e8b931 · 황백 #fff1b8 · 한지 #e9dcc0(화살 시트와 같은 6색).
import { hex, lerp, rand, ease } from "../../vendor/pixelfx/src/core/index.js";
import { Grid, flat, dirv, star } from "./sinkal_lib.js";

const C = {
  OUT: hex("#1a1a1a"), RD: hex("#8c1f22"), R: hex("#c8322d"), Y: hex("#e8b931"), W: hex("#fff1b8"), H: hex("#e9dcc0"),
};
const FPS = 30, N = 6;

export const meta = {
  name: "Gakgung release (M7)", desc: "Bowstring snap at the hand: a hot gold string crescent behind the hand, a forward white-gold light streak along the shot line that retracts from the back, red speed lines and two falling fletching chips.",
  tags: ["nk2", "cast", "weapon_red", "one-shot"], size: [96, 96], origin: [48, 48], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { seed: 3, angle: 0 },
};

export function draw(p, t, o) {
  flat(p);
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const a = o.angle || 0, F = dirv(a), S = [-F[1], F[0]], seed = o.seed;
  const g = new Grid();
  const at = (u, v) => [F[0] * u + S[0] * v, F[1] * u + S[1] * v];
  const side1 = () => {   // 빛살 그늘을 놓을 옆 한 칸(화면 아래쪽 옆)
    const dn = S[1] >= 0 ? S : [-S[0], -S[1]];
    return Math.abs(dn[0]) >= Math.abs(dn[1]) ? [Math.sign(dn[0]), 0] : [0, Math.sign(dn[1])];
  };
  // ① 빛살: 앞끝이 빠르게 나가고 뒤끝이 따라와 걷힌다. 0~1f 는 2px(황백 심 + 황/짙은 적 그늘), 그 뒤 1px.
  const head = [20, 30, 36, 40, 42, 0][f], tail = [2, 7, 16, 26, 34, 0][f];
  if (head - tail > 1) {
    const [x0, y0] = at(tail, 0), [x1, y1] = at(head, 0);
    const col = (u) => (f <= 1 ? (u > 0.15 ? C.W : C.Y) : f === 2 ? (u > 0.5 ? C.Y : C.R) : u > 0.6 ? C.R : C.RD);
    const cells = g.stroke([[x0, y0], [x1, y1]], col, f <= 2);
    if (f <= 1) {
      const [ox, oy] = side1();
      cells.forEach(([x, y], i) => {
        const u = i / Math.max(1, cells.length - 1);
        if (u > 0.08 && u < 0.92) g.under(x + ox, y + oy, f === 0 ? C.Y : C.RD, true);
        // 0f: 손 가까운 절반은 반대편에도 황 한 줄 → 3px 혜성 머리(빛살이 손에서 터져 나가는 느낌)
        if (f === 0 && u > 0.1 && u < 0.55) g.under(x - ox, y - oy, C.Y, true);
      });
    }
    // 빛살 끝 화살촉 섬광(0~1f): 날아간 방향을 끝에서 한 번 더 찍는다
    if (f <= 1) star(g, x1, y1, f === 0 ? 2 : 1, C.W, C.Y, false);
  }
  // ② 시위 초승달: 손 뒤 u=−2 에서 옆으로 ±7px, 앞으로 볼록. 0f 황백 2px, 1f 황 1px, 2f 짙은 적 조각.
  if (f <= 2) {
    const R = [8, 7, 5][f], bow = [3, 2, 1][f];
    const pts = [];
    for (let k = 0; k <= 12; k++) {
      const v = -R + (2 * R * k) / 12;
      const u = -2 + bow * (1 - (v / R) * (v / R));
      pts.push(at(u, v));
    }
    const cc = f === 0 ? C.W : f === 1 ? C.Y : C.RD;
    g.stroke(pts, (u) => (f === 2 && Math.abs(u - 0.5) < 0.2 ? 0 : cc), f <= 1, true);
    if (f === 0) g.stroke(pts.map(([x, y]) => [x - F[0], y - F[1]]), C.Y, true, true);
  }
  // ③ 번쩍: 0f 손에 4갈래 별
  if (f === 0) star(g, 0, 0, 3, C.W, C.Y, false);
  // ④ 붉은 속도선 두 줄: 빛살 양옆으로 앞으로 쏘아지고 뒤부터 걷힌다(1~4f)
  for (const sd of [-1, 1]) {
    const h2 = [0, 14, 22, 28, 31, 0][f], t2 = [0, 4, 9, 17, 25, 0][f];
    if (h2 - t2 < 3) continue;
    const off = sd * (3 + f * 0.5);
    const [x0, y0] = at(t2, off), [x1, y1] = at(h2, off);
    g.stroke([[x0, y0], [x1, y1]], (u) => (u > 0.65 && f <= 2 ? C.R : C.RD), false);
  }
  // ⑤ 깃 조각(한지 2px): 손 앞에서 양옆으로 떨어진다(1~5f)
  for (let i = 0; i < 2; i++) {
    const k = f - 1;
    if (k < 0 || k >= 4) continue;
    const sd = i ? 1 : -1, e = ease.outQuad((k + 1) / 5);
    const [x, y] = at(lerp(4, 7, rand(seed, i, 1)) + e * 5, sd * (4 + e * 6));
    const xi = Math.round(x), yi = Math.round(y + k * 0.8);
    // 2px 조각(가로·세로 번갈아 = 팔랑임) — 1px 점은 외톨이로 보였다
    g.set(xi, yi, C.H, true);
    g.set(xi + (k % 2 ? 0 : 1), yi + (k % 2 ? 1 : 0), C.H, true);
  }
  g.outline(C.OUT);
  g.flush(p);
}
