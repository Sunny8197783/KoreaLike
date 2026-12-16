// 칠성명경검 꿰뚫음(결합 M7, fx_hit): 사인참사검 칼자국의 큰 형 — 붉은 칼자국(/)이 번쩍 그어지고(0f), 다음 프레임에 거울에 비친 듯
// 반대 사선(\)의 흰 빛 자국이 겹쳐 X 가 된다(1f). 교차점에 흰 별이 터지고 둘레에 작은 일곱 점 고리가 반짝, 이어 자국이 가운데부터 벌어지며 식는다.
// 관통이라 여러 마리가 동시에 맞는다 — 작게(31px), 짧게(0.29초), 방향 없음. 기점 = 맞은 자리(몸 가운데). 6색: 외곽 · 적 2단 · 금 · 황백 · 흰.
import { rand } from "../../vendor/pixelfx/src/core/index.js";
import { C, star, sevenAngles } from "./union_chilseong_myeonggyeonggeom_lib.js";

const FPS = 24, N = 7;
export const meta = {
  name: "Chilseong pierce hit (union M7)",
  desc: "A red slash flashes across the ghost, a mirrored white light slash crosses it into an X, a white star bursts at the crossing with a small ring of seven dots, then the cuts split from the middle and cool.",
  tags: ["nk2", "impact", "union", "one-shot"], size: [31, 31], origin: [15, 15], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { seed: 3 },
};

export function draw(p, t, o) {
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const seed = o.seed;
  // ① 붉은 칼자국(/): 0f 황백 심 + 먹 테, 1~2f 적, 3f~ 가운데가 벌어지며 식는다
  const L = [10, 11, 11, 10, 8, 6, 0][f];
  const split = f >= 3 ? f - 2 : 0;
  for (let s = -L; s <= L; s++) {
    if (!L || (split && Math.abs(s) <= split)) continue;
    const x = s, y = -s, edge = Math.abs(s) >= L - 1;
    if (f === 0) { p.px(x, y, C.YH); p.px(x + 1, y, edge ? C.Y : C.W); p.px(x, y + 1, C.Y); p.px(x - 1, y, C.OUT); p.px(x + 1, y + 1, C.OUT); }
    else if (f <= 2) { p.px(x, y, f === 1 && !edge ? C.Y : C.R); p.px(x + 1, y, C.R); p.px(x, y + 1, C.RD); p.px(x + 1, y + 1, C.OUT); }
    else { p.px(x, y, edge ? C.RD : C.R); p.px(x + 1, y + 1, C.OUT); }
  }
  // ② 거울 빛 자국(\): 1f 흰 심 + 황백, 2f 황백 + 금, 3~4f 금이 벌어지며 사라짐
  const M = [0, 9, 10, 9, 7, 0, 0][f];
  for (let s = -M; s <= M; s++) {
    if (!M || (f >= 3 && Math.abs(s) <= f - 2)) continue;
    const x = s, y = s;
    if (f === 1) { p.px(x, y, C.W); p.px(x + 1, y, C.YH); p.px(x - 1, y + 1, C.OUT); }
    else if (f === 2) { p.px(x, y, C.YH); p.px(x + 1, y, C.Y); }
    else p.px(x, y, C.Y);
  }
  // ③ 교차점 흰 별: 1f 큰 별(대각), 2f 중간, 3f 작게
  const arm = [0, 4, 3, 1, 0, 0, 0][f];
  if (arm) star(p, 0, -1, arm, C.W, C.W, C.YH, arm >= 3);
  // ④ 작은 일곱 점 고리(2~4f): 반지름 9 → 11, 흰 → 금
  if (f >= 2 && f <= 4) {
    const R = 8 + f;
    for (const a of sevenAngles(0.3)) p.px(Math.round(Math.cos(a) * R), Math.round(Math.sin(a) * R) - 1, f === 2 ? C.W : f === 3 ? C.YH : C.Y);
  }
  // ⑤ 붉은 부스러기(2~5f)
  for (let i = 0; i < 4; i++) {
    const q = f - 2;
    if (q < 0 || q > 3) continue;
    const sd = i % 2 ? 1 : -1, a = -Math.PI / 4 + (sd > 0 ? 0 : Math.PI) + (rand(seed, i, 1) - 0.5) * 1.1;
    const d = 7 + q * 2 + rand(seed, i, 2) * 2;
    p.px(Math.round(Math.cos(a) * d), Math.round(Math.sin(a) * d), q < 2 ? C.R : C.RD);
  }
}
