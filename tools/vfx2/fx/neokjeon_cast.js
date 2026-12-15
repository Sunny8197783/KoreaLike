// 넋전 띄우기(M7): 넋전을 띄우는 순간 공전 궤도 전체가 한 번 보인다 — 실제 공전 반경 r 에 백 고리가 번쩍(먹 받침 두 겹) →
// 고리가 손에 손잡은 작은 종이 인형 줄(줄넋전)로 바뀌어 궤도 방향(시계)으로 살짝 돌며 팔랑이다 → 떠오르며 하나 건너 하나씩 사라진다.
// '넋전이 이 원을 따라 돈다'를 처음 보는 사람도 한 번에 안다. 원샷 7f @16fps. 피벗 = 공전 중심(무당 몸 중심 = 넋전이 도는 원의 중심).
// 크기 사다리 r = 공전 반경(px, 도량 곱한 실제 값). 6색: 먹 · 한지 2 · 백 2 · 적.
import { TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C } from "./neokjeon_common.js";

const FPS = 16, N = 7;
const A0 = -Math.PI / 2;

export const meta = {
  name: "Neokjeon cast (M7)",
  desc: "The whole orbit path flashes as a white ring, turns into a chain of hand-holding cut-paper dolls that turns a little the way the dolls will orbit, then lifts and scatters as paper chips.",
  tags: ["nk2", "orbit", "weapon_white", "paper", "one-shot"], size: [200, 200], origin: [100, 100], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { r: 76, seed: 51 },
};

const pad = (r) => 12;
export function frame(o) {
  const R = Math.round(o.r) + pad(o.r);
  return { size: [R * 2, R * 2], origin: [R, R] };
}

// 작은 종이 인형(7x9): 둥근 머리 · 목 · 벌린 팔과 늘어진 소매 · 접힌 금 · A자 치마 · 오린 술. 'b' = 소매를 접어 올린 꼴(팔랑).
const MINI = {
  a: ["..WWS..", "..WWS..", "...F...", "WWWFSSS", "W.WFS.S", "..WFS..", ".WWFSS.", "WWWFSSS", "W.W.S.S"],
  b: ["..WWS..", "..WWS..", "W..F..S", "WWWFSSS", "..WFS..", "..WFS..", ".WWFSS.", "WWWFSSS", ".W.W.S."],
};
const MH = 9, MW = 7, MCY = 4;

export function draw(p, t, o) {
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const r = o.r, seed = o.seed || 51;
  const RR = Math.round(r) + pad(r);
  const S = RR * 2;
  const c = new Int32Array(S * S);
  const set = (x, y, col) => { x = Math.round(x) + RR; y = Math.round(y) + RR; if (x >= 0 && y >= 0 && x < S && y < S) c[y * S + x] = col; };
  const get = (x, y) => { x = Math.round(x) + RR; y = Math.round(y) + RR; return x >= 0 && y >= 0 && x < S && y < S ? c[y * S + x] : 0; };

  // ① 고리: f0 백 실선 + 안팎 먹 받침(뜨거운 첫 프레임 = 판정 범위 전체), f1~2 인형 사이 실(백 → 한지 점선)
  if (f <= 3) {
    for (let y = -RR; y < RR; y++) for (let x = -RR; x < RR; x++) {
      const d = Math.hypot(x + 0.5, y + 0.5) - r;
      if (d < -2.5 || d > 1.5) continue;
      if (f === 0) {
        if (d > -0.5 && d <= 0.5) set(x, y, C.W);
        else if (d > -1.5 && d <= -0.5) set(x, y, C.S);
        else set(x, y, C.OUT);
      } else if (d > -0.5 && d <= 0.5) {
        const k = Math.floor(((Math.atan2(y + 0.5, x + 0.5) + Math.PI) / TAU) * r * TAU);
        if (f === 1) set(x, y, C.S);
        else if (f === 2 ? k % 3 !== 2 : k % 4 === 0) set(x, y, C.D);
      }
    }
  }
  // ② 줄넋전: 궤도 둘레 14px 마다 작은 종이 인형(팔 벌려 옆 인형과 실로 이어짐). 시계 방향으로 조금씩 돈다.
  const n = Math.max(16, Math.round((TAU * r) / 16));
  const spin = 0.018 * f;
  if (f >= 1 && f <= 6) {
    const rise = [0, 0, 0, -1, -2, -4, -6][f];
    const dolls = [];
    for (let k = 0; k < n; k++) {
      const a = A0 + (k / n) * TAU + spin;
      const x = Math.round(Math.cos(a) * r), y = Math.round(Math.sin(a) * r) + rise;
      if (f === 5 && k % 2) continue;              // 사라짐은 개수로: f5 반 · f6 넷에 하나(점 먼지로 부수지 않는다)
      if (f === 6 && k % 4) continue;
      const spr = MINI[(f + k) % 2 === 0 ? "a" : "b"];
      dolls.push([x, y, spr]);
    }
    // 인형 몸 + 먹 테(인형 둘레만: 실 위에 덮는다)
    const mask = new Set();
    for (const [x, y, spr] of dolls) spr.forEach((row, j) => [...row].forEach((ch, i) => {
      if (ch === ".") return;
      const col = ch === "W" ? C.W : ch === "S" ? C.S : C.D;
      const X = x + i - 3, Y = y + j - MCY;
      set(X, Y, f >= 4 && ch === "W" ? C.S : f >= 6 && ch === "S" ? C.D : col);
      mask.add(X * 4096 + Y);
    }));
    for (const key of mask) {
      const X = Math.floor(key / 4096), Y = key - X * 4096;
      for (const [ax, ay] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) if (!mask.has((X + ax) * 4096 + Y + ay)) set(X + ax, Y + ay, C.OUT);
    }
    // 붉은 고름 점: 큰 궤도에서 네 인형마다 하나
    if (f <= 3) for (let k = 0; k < dolls.length; k += 4) { const [x, y, spr] = dolls[k]; set(x - 1, y - MCY + 4, C.R); }
  }
  for (let k = 0; k < S * S; k++) if (c[k]) p.px((k % S) - RR, ((k / S) | 0) - RR, c[k]);
}

