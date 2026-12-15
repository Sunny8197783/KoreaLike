// 넋전 접촉(M7): 종이 인형이 귀신을 스칠 때 '사각' — 오린 종이 별(전지 오림 꽃) 이 하얗게 번쩍이고 가운데 붉은 점,
// 오린 종이 조각 여섯이 둥글게 튀었다가 뒤집히며 가라앉는다. 원샷 6f @20fps. 피벗 = 접촉점(공전체 판정 원 중심).
// 6색: 먹 #1a1a1a · 한지 #857154 #b29d76 · 백 #d6cfc1 #f2ece0 · 적 #c8322d.
import { TAU, rand } from "../../vendor/pixelfx/src/core/index.js";
import { C, grid, outline, blit, unrotate } from "./neokjeon_common.js";

const FPS = 20, N = 6;

export const meta = {
  name: "Neokjeon hit (M7)",
  desc: "A white cut-paper star snaps open with a red dot at its heart, six paper chips burst out in a ring, flip and settle.",
  tags: ["nk2", "impact", "weapon_white", "paper", "one-shot"], size: [34, 34], origin: [17, 17], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { seed: 31 },
};

export function draw(p, t, o) {
  unrotate(p);
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const g = grid(17);
  const seed = o.seed || 31;

  // ① 오린 종이 꽃(전지 오림): f0 마름모 한 장(대각 오림 금 + 네 구멍 + 붉은 심)이 번쩍 → f1~2 대각 금을 따라 네 꽃잎으로 갈라져 벌어진다
  const RR = 5;
  const open = [0, 2, 4, 0, 0, 0][f], shrink = [0, 0, 1, 0, 0, 0][f];
  if (f <= 2) {
    for (const [ux, uy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      for (let y = -RR; y <= RR; y++) for (let x = -RR; x <= RR; x++) {
        const along = x * ux + y * uy, cross = Math.abs(x * uy - y * ux);
        if (Math.abs(x) + Math.abs(y) > RR - shrink) continue;
        if (along <= cross) continue;                    // 대각 오림 금(꽃잎 사이 틈)
        if (f === 0 && along === 2 && cross === 0) continue;   // 꽃잎마다 오린 구멍
        let c = (ux < 0 || uy < 0) ? C.W : C.S;          // 왼쪽·위 꽃잎은 빛, 오른쪽·아래는 그늘
        if (along + cross >= RR - shrink) c = (ux < 0 || uy < 0) ? C.S : C.D;   // 꽃잎 끝단
        if (f === 0) c = along + cross >= RR ? C.S : C.W;  // 뜨거운 첫 장: 거의 다 백
        g.set(x + ux * open, y + uy * open, c);
      }
    }
    // 붉은 심: f0 마름모 가운데 십자, f1~2 점 하나
    g.set(0, 0, C.R);
    if (f === 0) { g.set(-1, 0, C.R); g.set(1, 0, C.R); g.set(0, -1, C.R); g.set(0, 1, C.R); }
    outline(g, C.OUT);
  }

  // ② 종이 조각 여섯: 둥글게 튀어 나가며 뒤집히고(앞 백 → 옆 → 뒤 한지) 작아지며 살짝 가라앉는다
  if (f >= 2) {
    for (let i = 0; i < 6; i++) {
      const a = (i / 6) * TAU + 0.5 + (rand(seed, i, 1) - 0.5) * 0.5;
      const q = (f - 1) / (N - 1);                      // 0..0.8
      const dist = 6 + 9 * (1 - (1 - q) * (1 - q)) * (0.8 + rand(seed, i, 2) * 0.4);
      const x = Math.round(Math.cos(a) * dist), y = Math.round(Math.sin(a) * dist * 0.85 + q * q * 5);
      const st = (f + i) % 3;
      if (f === 2) {                                      // 큰 조각 2x2 / 세모
        if (st === 0) { g.under(x, y, C.W); g.under(x + 1, y, C.W); g.under(x, y + 1, C.S); g.under(x + 1, y + 1, C.D); }
        else if (st === 1) { g.under(x, y, C.W); g.under(x + 1, y, C.S); g.under(x, y + 1, C.S); }
        else { g.under(x, y, C.S); g.under(x + 1, y, C.D); g.under(x, y + 1, C.D); }
      } else if (f <= 4) {                                // 2칸 → 옆면
        if (st === 2) { g.under(x, y, C.D); g.under(x, y + 1, C.DD); }
        else { g.under(x, y, C.W); g.under(x + 1, y, C.S); }
      } else if (i % 2 === 0) g.under(x, y, C.D);          // 마지막: 셋만 한 점
    }
  }
  blit(p, g);
}
