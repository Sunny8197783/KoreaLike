// 일월명두 거울 번쩍(M7 진화): 빛줄기를 쏘는 순간 거울 자리에서 해가 떠오르듯 터지는 빛. 원샷 6f, 1배, 피벗 = 거울 가운데.
// 명두 번쩍(흰 원 + 여덟 빛살)의 큰 형: f0 흰 해 원반 + 열두 갈래 빛살(가로세로 길고 · 대각 · 사이 짧게) + 먹 받침,
// f1 원반이 붉은 해로 식고 금 테 · 겹 고리가 퍼지며 빛살이 바깥으로 떨어져 나간다,
// f2~3 고리가 끊긴 금 호로 넓어지고 해가 작아진다, f4~5 호가 놋쇠로 식고 별 티끌만 남아 꺼진다.
// 6색: #6a4a12 #a97c1b #e8b931 #fff1b8 #f2ece0 #c8322d.
import { rand, TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C } from "./evo_irwol_myeongdu_lib.js";

const FPS = 20, N = 6, END = N / FPS;
export const meta = {
  name: "Irwol Myeongdu mirror flash (M7 evolution)",
  desc: "A sun rising out of the mirror as it fires: a white-hot disc with twelve rays (long cardinal, medium diagonal, short in-between) on a brass ink backing, cooling to a red sun with a gold rim while a double gold ring spreads and the rays fly outward, then broken gold arcs and star motes fading out.",
  tags: ["nk2", "flash", "weapon_white", "light", "one-shot", "evolution"], size: [60, 60], origin: [30, 30], duration: END, loop: false, fps: FPS, bg: "dark",
  options: { seed: 11 },
};

/** 빛살: (x, y) 화소 중심 좌표 → 0 아님 / 1 안쪽 / 2 바깥쪽 */
function ray(ax, ay, r0, rc, rd, rm) {
  const r = Math.max(ax, ay);
  if ((ax < 0.6 || ay < 0.6) && r >= r0 && r <= rc) return (r - r0) / Math.max(1, rc - r0) < 0.4 ? 1 : 2;
  if (Math.abs(ax - ay) < 0.6) { const q = ax * Math.SQRT2; if (q >= r0 && q <= rd) return (q - r0) / Math.max(1, rd - r0) < 0.4 ? 1 : 2; }
  // 사이 빛살(22.5° — 가로 2 : 세로 1 꼴, 계단 1px)
  if (rm > 0) {
    const big = Math.max(ax, ay), small = Math.min(ax, ay);
    if (Math.abs(small - big * 0.414) < 0.5) { const q = Math.hypot(ax, ay); if (q >= r0 && q <= rm) return 2; }
  }
  return 0;
}

export function draw(p, t, o) {
  if (t >= END - 1e-6) return;
  const f = Math.floor(t * FPS + 1e-6);
  const seed = o.seed || 11;
  const disc = [6.5, 5, 3.6, 2.4, 0, 0][f];
  const ringA = [0, 9, 13, 17, 20, 0][f];
  const ringB = [0, 6.5, 10, 0, 0, 0][f];
  const r0 = [0, 6, 11, 0, 0, 0][f];
  const rc = [21, 25, 27, 0, 0, 0][f];
  const rd = [14, 18, 20, 0, 0, 0][f];
  const rm = [0, 12, 0, 0, 0, 0][f];
  const col = (x, y) => {
    const d = Math.hypot(x, y), ax = Math.abs(x), ay = Math.abs(y);
    if (disc > 0 && d < disc) {
      if (f === 0) return d < disc - 2 ? C.W : C.YH;
      if (d < disc - 1.2) return (Math.round(x) === -1 && Math.round(y) === -1) ? C.YH : C.R;
      return C.Y;
    }
    if (rc) {
      const k = ray(ax, ay, Math.max(r0, disc + 1), rc, rd, rm);
      if (k) return k === 1 ? C.W : f === 0 ? C.YH : C.Y;
    }
    const g = Math.atan2(y, x) / TAU * 24;
    if (ringA > 0 && Math.abs(d - ringA) < 0.6) {
      if (f <= 1) return Math.floor(g + 0.5) % 4 === 0 ? C.YH : C.Y;
      if (f === 2) return Math.floor(g + 0.3) % 3 !== 2 ? C.Y : undefined;
      if (f === 3) return Math.floor(g + 0.6) % 3 === 0 ? C.GD : undefined;
      return Math.floor(g + 0.9) % 4 === 0 ? C.D : undefined;
    }
    if (ringB > 0 && Math.abs(d - ringB) < 0.6) return f === 1 ? C.YH : Math.floor(g * 0.5) % 2 ? C.Y : undefined;
  };
  p.shade(-30, -30, 30, 30, (x0, y0) => {
    const x = x0 - 0.5, y = y0 - 0.5;
    const c = col(x, y);
    if (c) return c;
    if (f <= 1) {                                          // 해 원반 둘레만 먹 받침(빛살에는 받침을 두지 않는다 — 갈색 얼룩)
      const d = Math.hypot(x, y);
      if (disc > 0 && d >= disc && d < disc + 1) return C.D;
    }
  });
  // 별 티끌
  if (f >= 2) for (let i = 0; i < 8; i++) {
    if (f === 5 && i % 2) continue;
    const a = rand(seed, i, 1) * TAU, r = 10 + rand(seed, i, 2) * 8 + (f - 2) * 2.6;
    const x = Math.round(Math.cos(a) * r), y = Math.round(Math.sin(a) * r - (f - 2));
    const c = f <= 3 ? C.W : f === 4 ? C.YH : C.GD;
    p.px(x, y, c);
    if (f === 2 && i < 4) { p.px(x + 1, y, C.Y); p.px(x - 1, y, C.Y); p.px(x, y + 1, C.Y); p.px(x, y - 1, C.Y); }
  }
}
