// 넋꽃비 띄우기(진화, M7): 진화한 넋전이 처음 뜨는 순간 공전 궤도 전체가 한 번 보인다 — 실제 공전 반경 r 에 백 두 줄 + 금 한 줄 고리가 번쩍
// (먹 받침) → 고리가 '줄넋전 + 넋꽃' 화환(손잡은 작은 종이 인형 사이사이 산호빛 종이꽃, 금 실)으로 바뀌어 시계 방향으로 살짝 돌고 →
// 꽃이 터져 꽃잎이 원 바깥·아래로 흩날리고 인형은 떠오르며 하나 건너 하나씩 사라진다. 기본 넋전 띄우기(흰 고리 → 줄넋전)의 진화판:
// 고리가 두껍고 금빛이며 꽃이 함께 핀다. 원샷 9f @16fps. 피벗 = 공전 중심(render_origin + (0,-12), 넋전이 도는 원의 중심).
// 크기 사다리 r = 공전 반경(px, 도량·진화 단계 곱한 실제 값). 6색: 먹 · 한지 · 백 2 · 금 · 꽃.
import { C, grid, outline, blit, petal, miniFlower, glint, ring, rand, TAU } from "./evo_neokkkotbi_lib.js";

const FPS = 16, N = 9;
const A0 = -Math.PI / 2;

export const meta = {
  name: "Neokkkotbi cast (M7 evo)",
  desc: "The whole orbit flashes as a thick white-and-gold ring, becomes a garland of hand-holding paper dolls with coral paper flowers between them on a gold thread, turns a little clockwise, then the flowers burst into drifting petals while the dolls lift and thin out.",
  tags: ["nkb", "evolution", "orbit", "weapon_white", "paper", "flower", "one-shot"], size: [312, 312], origin: [156, 156], duration: N / FPS, loop: false, fps: FPS, bg: "dark",
  options: { r: 144, seed: 61 },
};

const pad = 16;
export function frame(o) {
  const R = Math.round(o.r) + pad;
  return { size: [R * 2, R * 2], origin: [R, R] };
}

// 작은 종이 인형(7x9, 넋전 띄우기와 같은 꼴): W 빛 · S 그늘 · F 접힌 금(한지). 'b' = 소매를 접어 올린 꼴(팔랑).
const MINI = {
  a: ["..WWS..", "..WWS..", "...F...", "WWWFSSS", "W.WFS.S", "..WFS..", ".WWFSS.", "WWWFSSS", "W.W.S.S"],
  b: ["..WWS..", "..WWS..", "W..F..S", "WWWFSSS", "..WFS..", "..WFS..", ".WWFSS.", "WWWFSSS", ".W.W.S."],
};
const MCY = 4;

export function draw(p, t, o) {
  const f = Math.floor(t * FPS + 1e-6);
  if (f >= N) return;
  const r = o.r, seed = o.seed || 61;
  const RR = Math.round(r) + pad;
  const g = grid(RR + 2), late = grid(RR + 2);

  // ① 고리: f0 백 두 줄 + 안쪽 금(먹 받침은 외곽선) = 공전 판정 원 전체 · f1 금 + 백 · f2 금 실선 · f3 금 점선(화환 실)
  if (f === 0) ring(g, 0, 0, r, -2.5, 0.5, (d) => (d > -1.5 ? C.W : C.G));
  else if (f <= 4) ring(g, 0, 0, r, f === 1 ? -1.5 : -0.5, 0.5, (d, a) => {
    if (f === 1) return d > -0.5 ? C.G : C.W;
    if (f === 2) return C.G;
    const k = Math.floor(((a + Math.PI) / TAU) * r * TAU);
    return (f === 3 ? k % 3 !== 2 : k % 5 === 0) ? C.G : 0;
  });

  // ② 화환: 궤도 둘레 22px 마다 [인형, 꽃] 한 쌍. 시계 방향으로 조금씩 돈다.
  const n = Math.max(12, Math.round((TAU * r) / 22));
  const spin = 0.014 * f;
  if (f >= 1) {
    const rise = [0, 0, 0, 0, -1, -2, -4, -6, -8][f];
    const dolls = [];
    for (let k = 0; k < n; k++) {
      const a = A0 + (k / n) * TAU + spin;
      if (f >= 6 && k % 2) continue;                       // 사라짐은 개수로: f6 반 · f8 넷에 하나
      if (f >= 8 && k % 4) continue;
      dolls.push([Math.round(Math.cos(a) * r), Math.round(Math.sin(a) * r) + rise, MINI[(f + k) % 2 === 0 ? "a" : "b"], k]);
    }
    for (const [x, y, spr] of dolls) spr.forEach((row, j) => [...row].forEach((ch, i) => {
      if (ch === ".") return;
      const col = ch === "W" ? (f >= 5 ? C.S : C.W) : ch === "S" ? (f >= 7 ? C.D : C.S) : C.D;
      g.set(x + i - 3, y + j - MCY, col);
    }));
    // 붉은(꽃) 고름 점 · 금 머리꽃: 인형마다(진화 표시)
    if (f <= 5) for (const [x, y] of dolls) { g.set(x - 1, y - MCY + 4, C.F); g.set(x - 1, y - MCY - 1, C.G); }

    // 꽃: 인형 사이(반 칸 돌린 자리). f1~3 5칸 꽃 → f4 4칸 → f5 터짐(꽃잎 5장이 바깥·아래로) → f6~8 꽃잎 흩날림
    for (let k = 0; k < n; k++) {
      const a = A0 + ((k + 0.5) / n) * TAU + spin;
      const cx = Math.cos(a) * r, cy = Math.sin(a) * r;
      if (f <= 4) { miniFlower(g, cx, cy, f <= 3 ? 5 : 4); continue; }
      const q = f - 4;                                       // 1..4
      for (let i = 0; i < 3; i++) {
        if (q >= 3 && (i + k) % 2) continue;
        const b = a + (i - 1) * 0.9 + (rand(seed, k, i) - 0.5) * 0.5;
        const dd = q * (2.2 + rand(seed, k, i + 5) * 1.6);
        const x = cx + Math.cos(b) * dd, y = cy + Math.sin(b) * dd + q * q * 0.8;
        petal(q <= 2 ? g : late, x - 1, y - 1, q === 1 ? 3 : q === 2 ? 2 : q === 3 ? 1 : 0, k + i + q, false);
      }
    }
  }
  outline(g, C.OUT);
  // 금 반짝: f1~4 화환 위 몇 군데
  if (f >= 1 && f <= 5) {
    const ng = Math.max(4, Math.round(n / 3));
    for (let i = 0; i < ng; i++) {
      if ((f + i) % 2) continue;
      const a = A0 + rand(seed, i, 40) * TAU;
      const dd = r + (rand(seed, i, 41) - 0.5) * 10;
      glint(late, Math.cos(a) * dd, Math.sin(a) * dd - 3, f >= 4);
    }
  }
  blit(p, g);
  blit(p, late);
}
