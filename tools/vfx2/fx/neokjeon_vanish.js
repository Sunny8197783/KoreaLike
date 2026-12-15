// 넋전 소멸(M7): 지속이 끝난 넋전 한 장이 하얗게 번쩍 → 접힌 금을 따라 두 쪽으로 갈라져 벌어지며 떠오르고 →
// 오린 종이 조각들로 흩어져 팔랑이며 위로 날아가 사라진다(넋이 풀려 올라감). 원샷 8f @16fps.
// 피벗 = 인형 중심(공전체 판정 원 중심). 크기 사다리 r = 공전체 판정 반경(넋전 인형 시트와 같은 칸).
import { TAU, rand } from "../../vendor/pixelfx/src/core/index.js";
import { C, grid, outline, blit, unrotate, doll, dims } from "./neokjeon_common.js";

const FPS = 16, N = 8;

export const meta = {
  name: "Neokjeon vanish (M7)",
  desc: "The paper doll flashes white, tears in two along its fold, the halves drift apart and up, then shred into cut-paper chips that flutter upward and fade.",
  tags: ["nk2", "orbit", "weapon_white", "paper", "one-shot"], size: [48, 64], origin: [24, 40], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { r: 11, seed: 41 },
};

const RX = (r) => Math.ceil(r * 1.5) + 3, UP = (r) => Math.ceil(r * 2.4) + 3, DN = (r) => r + 3;

export function frame(o) {
  return { size: [RX(o.r) * 2, UP(o.r) + DN(o.r)], origin: [RX(o.r), UP(o.r)] };
}

export function draw(p, t, o) {
  unrotate(p);
  const r = o.r, seed = o.seed || 41;
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const R = Math.max(RX(r), UP(r)) + 2;
  const g = grid(R);

  if (f === 0) {                       // 번쩍: 인형 전체 백 + 먹 테(무리 위에서 '끝났다'가 보이게)
    doll(g, 0, 0, r, { tone: "white", flap: -2, holes: true, tie: true });
    outline(g, C.OUT);
  } else if (f <= 3) {                 // 두 쪽: 접힌 금을 따라 갈라져 벌어지며 떠오른다(오른쪽 반은 돌아 뒷면). f3 은 아랫도리가 조각으로 찢겨 나가 윗몸만
    const sp = [0, 1, 3, 5][f], up = [0, -1, -3, -6][f];
    const keepY = f === 3 ? dims(r).yw : 1e9;
    doll(g, 0, up, r, { half: -1, halfDx: sp, flap: f === 3 ? 0 : -2, tone: "paper", keepY });
    doll(g, 0, up + (f >= 2 ? 1 : 0), r, { half: 1, halfDx: sp, flap: f === 1 ? -1 : 1, tone: f >= 2 ? "back" : "paper", tie: false, keepY });
    outline(g, C.OUT);
  }

  // 오린 종이 조각: f2 부터 인형 자리에서 흩어져 위로 날린다(바깥으로 퍼지며 팔랑). 조각 수가 줄며 사라진다(한 점 먼지로 부서지지 않게).
  if (f >= 2) {
    const d = dims(r);
    const NC = Math.round(5 + r * 0.35);
    const q = (f - 2) / (N - 2);       // 0..0.83
    const sg = grid(R);
    for (let i = 0; i < NC; i++) {
      const a = -Math.PI / 2 + (rand(seed, i, 1) - 0.5) * 2.4;
      const x0 = (rand(seed, i, 2) - 0.5) * d.armL * 1.4, y0 = d.yw + rand(seed, i, 3) * (d.yb - d.yw);
      const sp = r * (0.45 + rand(seed, i, 4) * 0.6);
      const life = 0.6 + rand(seed, i, 5) * 0.4;
      if (q > life) continue;
      if (f === 2 && i % 3) continue;  // f2 은 몇 장만(반쪽 그림과 섞이지 않게)
      const k = 1 - (1 - q) * (1 - q);
      const x = Math.round(x0 + Math.cos(a) * sp * k + Math.sin(q * TAU * 1.5 + i) * 1.2);
      const y = Math.round(y0 + Math.sin(a) * sp * k - q * r * 1.1);
      const st = (f + i) % 4, ql = q / life;
      if (ql < 0.6) {                  // 큰 조각(세모·마름모)
        if (st === 0) { sg.set(x, y, C.W); sg.set(x + 1, y, C.W); sg.set(x, y + 1, C.S); sg.set(x + 1, y + 1, C.D); }
        else if (st === 1) { sg.set(x, y, C.W); sg.set(x, y + 1, C.S); sg.set(x + 1, y + 1, C.D); }
        else if (st === 2) { sg.set(x, y, C.S); sg.set(x + 1, y, C.D); sg.set(x, y + 1, C.D); }
        else { sg.set(x, y, C.W); sg.set(x + 1, y, C.S); }
      } else if (ql < 0.9) {
        if (st % 2 === 0) { sg.set(x, y, C.W); sg.set(x + 1, y, C.S); } else { sg.set(x, y, C.S); sg.set(x, y + 1, C.D); }
      } else sg.set(x, y, st < 2 ? C.S : C.D);
      // 붉은 고름 조각 하나: 끝까지 붉게 날아간다
      if (i === 0 && ql < 0.95) { sg.set(x, y, C.R); if (ql < 0.6) sg.set(x + 1, y, C.R); }
    }
    for (let k = 0; k < sg.c.length; k++) if (sg.c[k] && !g.c[k]) g.c[k] = sg.c[k];
  }
  // 캔버스(세로로 긴 사각형)에 맞춰 옮겨 그린다
  const W = RX(r);
  for (let k = 0; k < g.c.length; k++) {
    if (!g.c[k]) continue;
    const x = (k % g.S) - g.R, y = ((k / g.S) | 0) - g.R;
    if (x < -W || x >= W || y < -UP(r) || y >= DN(r)) continue;
    p.px(x, y, g.c[k]);
  }
}
