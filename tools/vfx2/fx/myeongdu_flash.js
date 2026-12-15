// 명두 거울 번쩍(M7): 빛줄기를 쏘는 순간 거울 자리에서 터지는 흰 빛. 원샷 6f, 1배, 피벗 = 거울 가운데.
// f0 흰 원 + 여덟 갈래 빛살(가로세로 길고 대각 짧게) — 거울이 '쏜다'는 첫 신호. f1~2 빛살이 늘어나며 가늘어지고 금 고리가 퍼진다.
// f3~5 고리가 점선으로 끊기고 끝에 별 티끌만 남아 꺼진다.
// 6색: #6a4a12 #a97c1b #e8b931 #f5d66b #fff1b8 #f2ece0.
import { rand, TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C } from "./myeongdu_common.js";

const FPS = 20, N = 6, END = N / FPS;
export const meta = {
  name: "Myeongdu mirror flash (M7)",
  desc: "White-hot muzzle flash at the brass mirror when it fires: a white disc with eight light rays (long cardinal, short diagonal), a gold ring that spreads and breaks into dots, star motes fading out.",
  tags: ["nk2", "flash", "weapon_white", "light", "one-shot"], size: [44, 44], origin: [22, 22], duration: END, loop: false, fps: FPS, bg: "dark",
  options: { seed: 9 },
};

export function draw(p, t, o) {
  if (t >= END - 1e-6) return;
  const f = Math.floor(t * FPS + 1e-6);
  const seed = o.seed || 9;
  const core = [5, 3.6, 2.2, 0, 0, 0][f];
  const ringR = [0, 8, 11.5, 14, 16, 0][f];
  const rayC = [14, 19, 0, 0, 0, 0][f];        // 가로세로 빛살 끝
  const ray0 = [0, 5, 0, 0, 0, 0][f];           // 빛살 시작(안쪽부터 비어 간다)
  const rayD = [9, 12, 0, 0, 0, 0][f];          // 대각 빛살 끝
  p.shade(-22, -22, 22, 22, (x0, y0) => {
    const x = x0 - 0.5, y = y0 - 0.5;            // 가운데 = 화소 중심
    const d = Math.hypot(x, y);
    // 가운데 원
    if (core > 0 && d < core) return d < core - 1.5 ? C.W : f === 0 ? C.YH : C.YL;
    if (f === 0 && core > 0 && d < core + 1) return C.Y;
    // 빛살(화면 축 십자 — 1px, 안쪽 굵게)
    const ax = Math.abs(x), ay = Math.abs(y);
    if (rayC && (ax < 0.6 || ay < 0.6)) {
      const r = Math.max(ax, ay);
      if (r >= ray0 && r <= rayC) {
        const u = (r - ray0) / Math.max(1, rayC - ray0);
        return u < 0.3 ? C.W : u < 0.65 ? C.YH : C.Y;
      }
    }
    if (rayC && f <= 1 && (ax < 1.6 && ay < 1.6) === false && (ax < 1.1 || ay < 1.1)) {
      const r = Math.max(ax, ay);
      if (r >= Math.max(ray0, core) && r <= rayC * 0.45) return C.Y;    // 빛살 뿌리 옆 금 테
    }
    if (rayD && Math.abs(ax - ay) < 0.6) {
      const r = ax * Math.SQRT2;
      if (r >= Math.max(core + 1, ray0 * 0.8) && r <= rayD) return r < rayD * 0.6 ? C.YH : C.Y;
    }
    // 퍼지는 고리
    if (ringR > 0 && Math.abs(d - ringR) < 0.6) {
      const g = Math.atan2(y, x) / TAU * 24 + f * 0.7;
      if (f <= 2) return Math.floor(g) % 6 === 0 ? C.YH : C.Y;
      if (f === 3) return Math.floor(g) % 3 === 0 ? C.GD : undefined;
      return Math.floor(g) % 4 === 0 ? C.D : undefined;
    }
  });
  // 별 티끌
  if (f >= 2) for (let i = 0; i < 6; i++) {
    const a = rand(seed, i, 1) * TAU, r = 8 + rand(seed, i, 2) * 6 + (f - 2) * 2.2;
    if (f === 5 && i % 2) continue;
    const x = Math.round(Math.cos(a) * r), y = Math.round(Math.sin(a) * r - (f - 2));
    const c = f <= 3 ? C.W : f === 4 ? C.YL : C.GD;
    p.px(x, y, c);
    if (f === 2 && i < 3) { p.px(x + 1, y, C.Y); p.px(x - 1, y, C.Y); p.px(x, y + 1, C.Y); p.px(x, y - 1, C.Y); }
  }
}
