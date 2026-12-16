// 넋꽃비 접촉(진화, M7): 꽃 핀 넋전이 귀신을 스칠 때 '사각' — 흰 종이꽃 봉오리가 금 테로 번쩍(금 별 팔) → 산호빛 종이꽃이 활짝 →
// 꽃잎 여섯이 둥글게 튀었다가 뒤집히며 가라앉는다. 기본 넋전 접촉(오린 종이 별 + 종이 조각)의 진화판: 별 대신 꽃, 조각 대신 꽃잎, 금 심.
// 원샷 7f @20fps. 피벗 = 접촉점. 6색: 먹 · 한지 · 백 2 · 금 · 꽃.
import { C, grid, outline, blit, unrotate, flower, petal, glint, rand, TAU } from "./evo_neokkkotbi_lib.js";

const FPS = 20, N = 7;

export const meta = {
  name: "Neokkkotbi hit (M7 evo)",
  desc: "A white paper bud flashes gold-rimmed with gold star arms, snaps open into a coral paper flower, and six petals burst out in a ring, flip and settle.",
  tags: ["nkb", "evolution", "impact", "weapon_white", "paper", "flower", "one-shot"], size: [40, 40], origin: [20, 20], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { seed: 33 },
};

export function draw(p, t, o) {
  unrotate(p);
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const seed = o.seed || 33;
  const g = grid(20), late = grid(20);

  // ① 꽃: f0 흰 봉오리(금 테) → f1 활짝(반지름 6) → f2 그대로 돌며 → f3 오그라듦
  const fl = [{ rad: 4.2, hot: true, open: 0 }, { rad: 6, open: 1 }, { rad: 6, open: 1 }, { rad: 4, open: 0.8 }][f];
  if (fl) flower(g, 0, 0, fl.rad, { spin: 0.2 * f, hot: fl.hot, open: fl.open });

  // ② 꽃잎 여섯: f2 부터(f1 은 꽃만 활짝) 둥글게 튀어 나가며 뒤집히고 작아지며 살짝 가라앉는다
  if (f >= 2) {
    for (let i = 0; i < 6; i++) {
      const a = (i / 6) * TAU + 0.3 + (rand(seed, i, 1) - 0.5) * 0.5;
      const q = f / (N - 1);
      const dist = 8 + 9 * (1 - (1 - q) * (1 - q)) * (0.8 + rand(seed, i, 2) * 0.4);
      const x = Math.cos(a) * dist - 1, y = Math.sin(a) * dist * 0.85 + q * q * 5 - 1;
      const sz = f <= 2 ? 3 : f <= 4 ? 2 : (i % 2 ? -1 : 0);
      if (sz < 0) continue;
      petal(sz >= 2 ? g : late, x, y, sz, f + i, false);
    }
  }
  outline(g, C.OUT);
  // ③ 금 별 팔: f0 가로·세로 5칸(꽃 둘레 바깥). f2~4 금 반짝 하나.
  if (f === 0) {
    const L = 9;
    for (let k = 5; k <= L; k++) for (const [ux, uy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) late.set(ux * k, uy * k, k >= L - 1 ? C.G : C.W);
  }
  if (f >= 2 && f <= 4) glint(late, f === 3 ? 6 : -6, -7 + f, f === 4);
  blit(p, g);
  blit(p, late);
}
