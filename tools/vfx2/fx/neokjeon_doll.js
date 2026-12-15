// 넋전 인형(M7 재제작): 한지를 접어 오린 종이 사람 한 장이 무당 둘레를 돈다. 팔(소매)이 펄럭이고 아래 오린 술이
// 진행 반대쪽으로 날리며, 지나온 자리에 오린 종이 조각이 팔랑이며 떨어진다(잔상). 가슴엔 붉은 고름 점.
// 루프 8f @12fps. 피벗 = 인형 중심 = 공전체 판정 원 중심. 크기 사다리 r = 공전체 판정 반경(px): 인형 + 외곽 ≈ 판정 지름.
// 16 방향(o.angle = 진행 방향): 인형은 늘 똑바로 서고(오린 종이 인형은 앞을 본다) 술·소매·종이 조각만 방향을 따른다.
import { TAU } from "../../vendor/pixelfx/src/core/index.js";
import { C, grid, outline, despeckle, blit, unrotate, doll } from "./neokjeon_common.js";

const FPS = 12, N = 8;

export const meta = {
  name: "Neokjeon doll (M7)",
  desc: "A folded-and-cut hanji paper person (neokjeon) with wide hanbok sleeves, an A-line skirt cut into a fringe, punched diamond holes and a red tie; sleeves flap, fringe streams back from the motion and cut-paper flecks tumble off behind it.",
  tags: ["nk2", "orbit", "weapon_white", "paper", "loop"], size: [48, 48], origin: [24, 24], duration: N / FPS, loop: true, fps: FPS, bg: "dark",
  options: { r: 11, seed: 21 },
};

const R_OF = (r) => Math.ceil(r * 1.9) + 2;

export function frame(o) {
  const R = R_OF(o.r);
  return { size: [R * 2, R * 2], origin: [R, R] };
}

const FLAP = [0, -1, -2, -2, -1, 0, 1, 1];          // 팔 끝 위아래(px)
const SWAY = [0, 0, 0.6, 0.6, 0, 0, -0.6, -0.6];   // 술 끝 흔들림(방향 날림에 더함, 합이 ±1px 를 넘지 않게 자른다)
const BOB = [0, 0, -1, -1, -1, 0, 0, 0];            // 몸 들썩

export function draw(p, t, o) {
  const th = o.angle || 0, r = o.r;
  unrotate(p);
  const f = Math.floor(t * FPS + 1e-6) % N;
  const R = R_OF(r);
  const g = grid(R);
  const dx = Math.cos(th), dy = Math.sin(th), nx = -dy, ny = dx;
  const by = BOB[f];

  // ① 인형: 술은 진행 반대쪽으로 날린다(가로 성분), 머리는 진행 쪽으로 1px 기운다
  const drag = -Math.sign(dx) * (Math.abs(dx) > 0.35 ? 1 : 0);   // 술 끝 1px 날림(1px 가닥이 체크무늬로 엉키지 않게 1px 까지만)
  doll(g, 0, by, r, {
    flap: FLAP[f] + (dy > 0.5 ? -1 : 0), flapR: f % 4 === 2 ? 1 : 0,
    sway: Math.max(-1, Math.min(1, drag + SWAY[f])), lean: Math.round(dx * 1.2),
    wave: null,
  });
  outline(g, C.OUT);

  // ② 종이 조각 잔상: 지나온 길(진행 반대) 위에 오린 종이 조각 3장이 줄지어 뒤로 흘러가며 뒤집히고(앞 백 / 뒤 한지) 작아진다.
  const NS = 3;
  for (let k = 0; k < NS; k++) {
    const u = ((f / N) + k / NS) % 1;
    const dist = r * 0.95 + u * r * 0.85;
    const side = (k % 2 ? 1 : -1) * (1 + u * r * 0.22) + Math.sin(u * TAU) * 1.0;
    const x = Math.round(-dx * dist + nx * side);
    const y = Math.round(-dy * dist + ny * side + by + u * 2.5);
    const st = (f + k * 3) % 4;             // 뒤집힘 4단: 앞면 넓게 → 옆(가늘게) → 뒷면 → 옆
    const big = u < 0.4 && r >= 11;
    if (u < 0.4) {                          // 큰 조각: 오린 세모(3칸) · 큰 칸은 4칸 마름모
      if (st === 0) { g.under(x, y, C.W); g.under(x + 1, y, C.W); g.under(x, y + 1, C.S); if (big) g.under(x - 1, y, C.S); }
      else if (st === 1) { g.under(x, y, C.W); g.under(x, y + 1, C.S); if (big) g.under(x + 1, y + 1, C.D); }
      else if (st === 2) { g.under(x, y, C.S); g.under(x + 1, y, C.D); g.under(x, y + 1, C.D); }
      else { g.under(x, y, C.W); g.under(x + 1, y + 1, C.S); g.under(x + 1, y, C.S); }
    } else if (u < 0.75) {                  // 작은 조각: 2칸
      if (st % 2 === 0) { g.under(x, y, C.W); g.under(x + 1, y, st ? C.D : C.S); }
      else { g.under(x, y, C.S); g.under(x, y + 1, C.D); }
    } else g.under(x, y, st < 2 ? C.S : C.D);   // 마지막: 한 점
  }
  blit(p, g);
}
