// 넋꽃비 넋전(진화, M7): 넋전과 같은 오린 종이 인형이 머리에 산호빛 종이꽃(지화) 화관을 쓰고, 소매 끝·치마 단에 금 테를 두르고,
// 뒤로 금빛 꽃 무리(판정 원 반경의 금 호 여섯 토막이 천천히 돈다)를 이고 돈다. 지나온 자리에는 종이 조각 대신 꽃잎이 팔랑이며 떨어진다.
// 기본 넋전(흰 인형 + 붉은 점 + 종이 조각)을 그대로 알아보되 '꽃 핀 금빛 넋전' = 진화. 루프 8f @12fps.
// 피벗 = 인형 중심 = 공전체 판정 원 중심. 크기 사다리 r = 공전체 판정 반경(px). 16 방향(o.angle = 진행 방향): 인형은 똑바로 서고
// 술·기울기·꽃잎 꼬리만 방향을 따른다. 6색: 먹 · 한지 · 백 2 · 금 · 꽃.
import { C, grid, outline, blit, unrotate, doll, dims, remapDoll, petal, miniFlower, glint, TAU } from "./evo_neokkkotbi_lib.js";

const FPS = 12, N = 8;

export const meta = {
  name: "Neokkkotbi doll (M7 evo)",
  desc: "The cut-paper neokjeon doll, evolved: a coral paper-flower crown, gold-trimmed sleeves and hem, a slowly turning gold halo of six arcs at its hit radius, and a trail of tumbling flower petals instead of paper chips.",
  tags: ["nkb", "evolution", "orbit", "weapon_white", "paper", "flower", "loop"], size: [56, 56], origin: [28, 28], duration: N / FPS, loop: true, fps: FPS, bg: "dark",
  options: { r: 13, seed: 23 },
};

const R_OF = (r) => Math.ceil(r * 2.1) + 3;

export function frame(o) {
  const R = R_OF(o.r);
  return { size: [R * 2, R * 2], origin: [R, R] };
}

const FLAP = [0, -1, -2, -2, -1, 0, 1, 1];
const SWAY = [0, 0, 0.6, 0.6, 0, 0, -0.6, -0.6];
const BOB = [0, 0, -1, -1, -1, 0, 0, 0];

export function draw(p, t, o) {
  const th = o.angle || 0, r = o.r;
  unrotate(p);
  const f = Math.floor(t * FPS + 1e-6) % N;
  const R = R_OF(r);
  const g = grid(R), back = grid(R), late = grid(R);
  const dx = Math.cos(th), dy = Math.sin(th), nx = -dy, ny = dx;
  const by = BOB[f];

  // ① 금 후광(뒤): 판정 원 반경 r 에 금 호 여섯 토막(호마다 가운데 백 한 칸), 진행 방향으로 한 프레임에 1/48 바퀴 돈다.
  const rot = (f / N) * (TAU / 6);
  for (let y = -r - 2; y <= r + 2; y++) for (let x = -r - 2; x <= r + 2; x++) {
    const d = Math.hypot(x + 0.5, y + 0.5) - r;
    if (d < -0.5 || d > 0.5) continue;
    let a = Math.atan2(y + 0.5, x + 0.5) - rot;
    a = ((a % (TAU / 6)) + TAU / 6) % (TAU / 6);                 // 토막 안 위치
    const u = a / (TAU / 6);
    if (u > 0.62) continue;                                       // 틈
    back.set(x, y + by, Math.abs(u - 0.31) < 0.09 ? C.W : C.G);
  }

  // ② 인형(넋전 그대로, 색만 진화 6색): 술은 진행 반대쪽으로, 머리는 진행 쪽으로 기운다
  const drag = -Math.sign(dx) * (Math.abs(dx) > 0.35 ? 1 : 0);
  const lean = Math.round(dx * 1.2);
  const d = doll(g, 0, by, r, {
    flap: FLAP[f] + (dy > 0.5 ? -1 : 0), flapR: f % 4 === 2 ? 1 : 0,
    sway: Math.max(-1, Math.min(1, drag + SWAY[f])), lean,
  });
  remapDoll(g);
  // 금 테: 치마 아랫단 줄 · 소매 끝단 · 허리띠
  for (let x = -d.sw; x <= d.sw; x++) if (g.get(x, d.yk + by)) g.set(x, d.yk + by, C.G);
  for (let x = -d.tw; x <= d.tw; x++) if (g.get(x, d.yw + by) && x !== 0) g.set(x, d.yw + by, x < 0 ? C.G : C.D);
  for (const sx of [-1, 1]) for (let ax = d.armL - 1; ax <= d.armL; ax++) for (let y = d.ys - 3; y <= d.ys + d.th + d.sleeve + 3; y++) {
    const X = sx * ax;
    if (g.get(X, y + by) && (ax === d.armL || y > d.ys + d.th + d.sleeve - 2)) g.set(X, y + by, C.G);
  }
  // 화관: 머리 뒤에서 솟은 종이꽃 — 왼쪽 위 큰 꽃(5칸)·오른쪽 작은 꽃(3칸). 머리 칸은 덮지 않는다(under) → 머리 둥근 꼴이 남는다.
  const hx = lean, hy = d.T + by;
  const hr = Math.max(2, Math.round(d.hR));
  miniFlower(g, hx - hr, hy - 1, r >= 13 ? 5 : 4, true);
  miniFlower(g, hx + hr + 1, hy, 3, true);
  outline(g, C.OUT);

  // ③ 꽃잎 꼬리: 지나온 길 위에 꽃잎 5장이 줄지어 뒤로 흘러가며 뒤집히고(앞면 꽃 → 뒷면 백) 작아진다 + 금 반짝 하나.
  const NS = 5;
  const trail = grid(R);
  for (let k = 0; k < NS; k++) {
    const u = ((f / N) + k / NS) % 1;
    const dist = r * 0.95 + u * r * 1.1;
    const side = (k % 2 ? 1 : -1) * (1.5 + u * r * 0.25) + Math.sin(u * TAU) * 1.2;
    const x = -dx * dist + nx * side - 1;
    const y = -dy * dist + ny * side + by + u * 3 - 1;
    const st = f + k * 3;
    if (u < 0.55) petal(trail, x, y, 3, st, false);
    else if (u < 0.8) petal(trail, x, y, 2, st, false);
    else petal(late, x + 0.5, y, 0, st, false);
  }
  outline(trail, C.OUT);
  if (f % 4 === 1) {
    glint(late, -dx * r * 1.4 + nx * 3, -dy * r * 1.4 + ny * 3 + by - 2, f === 5);
  }
  // 겹치기: 후광(뒤) → 꽃잎 꼬리 → 인형 → 작은 꽃잎·반짝(인형 위는 덮지 않는다)
  const out = grid(R);
  for (const L of [back, trail, g]) for (let k = 0; k < L.S * L.S; k++) if (L.c[k]) out.c[k] = L.c[k];
  for (let k = 0; k < late.S * late.S; k++) if (late.c[k] && !g.c[k]) out.c[k] = late.c[k];
  blit(p, out);
}
